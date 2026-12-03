import Foundation
import CryptoKit

public enum HttpTTSServiceError: Error, LocalizedError, Sendable {
    case emptyText
    case invalidContentType(expected: String, actual: String, body: String)
    case textResponse(contentType: String, body: String)

    public var errorDescription: String? {
        switch self {
        case .emptyText:
            "朗读文本为空"
        case .invalidContentType(let expected, let actual, let body):
            "TTS 返回类型不匹配（期望 \(expected)，实际 \(actual)）：\(body)"
        case .textResponse(_, let body):
            body
        }
    }
}

public struct HttpTTSAudio: Codable, Sendable {
    public var data: Data
    public var contentType: String?
    public var finalURL: URL
    /// 与音频同时缓存的真实文字时间轴，未提供时间点的渠道保留空列表。
    public var speechBoundaries: [HttpTTSSpeechBoundary]

    /// 音频和可选的文字时间轴共同传递，位置以本次请求原文的 UTF-16 索引为准。
    public init(data: Data, contentType: String?, finalURL: URL, speechBoundaries: [HttpTTSSpeechBoundary] = []) {
        self.data = data
        self.contentType = contentType
        self.finalURL = finalURL
        self.speechBoundaries = speechBoundaries
    }
}

public struct HttpTTSAudioStream: Sendable {
    public var contentType: String?
    public var finalURL: URL
    public var expectedContentLength: Int64?
    public var chunks: AsyncThrowingStream<Data, Error>
    public var isIncremental: Bool

    public init(
        contentType: String?,
        finalURL: URL,
        expectedContentLength: Int64?,
        chunks: AsyncThrowingStream<Data, Error>,
        isIncremental: Bool
    ) {
        self.contentType = contentType
        self.finalURL = finalURL
        self.expectedContentLength = expectedContentLength
        self.chunks = chunks
        self.isIncremental = isIncremental
    }
}

/// 正常听书复用音频缓存，配置试听则强制请求以验证当前密钥。
public enum HttpTTSCachePolicy: Sendable {
    case useCache
    case reload
}

public actor HttpTTSAudioCache {
    public static let shared = HttpTTSAudioCache()
    private let directory: URL
    private let maximumBytes: Int64

    public init(directory: URL? = nil, maximumBytes: Int64 = 128 * 1_024 * 1_024) {
        self.directory = directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Legado/httpTTS_cache", isDirectory: true)
        self.maximumBytes = maximumBytes
    }

    public func data(for key: String) -> Data? {
        let url = directory.appendingPathComponent(key + ".audio")
        guard let data = try? Data(contentsOf: url) else { return nil }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        return data
    }

    public func store(_ data: Data, for key: String) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: directory.appendingPathComponent(key + ".audio"), options: .atomic)
            trimIfNeeded()
        } catch { }
    }

    public func clear() { try? FileManager.default.removeItem(at: directory) }

    private func trimIfNeeded() {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else { return }
        var entries: [(URL, Int64, Date)] = files.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true else { return nil }
            return (url, Int64(values.fileSize ?? 0), values.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(Int64(0)) { $0 + $1.1 }
        guard total > maximumBytes else { return }
        entries.sort { $0.2 < $1.2 }
        for entry in entries where total > maximumBytes {
            try? FileManager.default.removeItem(at: entry.0)
            total -= entry.1
        }
    }
}

public actor HttpTTSService {
    private let urlBuilder: LegadoURLBuilder
    private let networkPolicy: SourceNetworkPolicy
    private let transport: any HTTPTransport
    private let cache: HttpTTSAudioCache
    private let miMoService: MiMoTTSService
    private let edgeService: EdgeTTSService
    private let fishService: FishTTSService

    /// 注入网络、缓存和密钥读取方式，使渠道请求可独立验证。
    public init(
        urlBuilder: LegadoURLBuilder = .init(),
        networkPolicy: SourceNetworkPolicy = .shared,
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        cache: HttpTTSAudioCache = .shared,
        miMoAPIKey: @escaping @Sendable (Int64) throws -> String? = { try TTSKeychain.mimo.load(engineID: $0) },
        fishAPIKey: @escaping @Sendable (Int64) throws -> String? = { try TTSKeychain.fish.load(engineID: $0) }
    ) {
        self.init(
            urlBuilder: urlBuilder,
            networkPolicy: networkPolicy,
            transport: transport,
            cache: cache,
            miMoAPIKey: miMoAPIKey,
            fishAPIKey: fishAPIKey,
            edgeWebSocket: URLSessionEdgeTTSWebSocketConnecting(),
            edgeClock: .shared
        )
    }

    /// 测试可替换 Edge WebSocket 与时钟，不把内部传输类型放进公开初始化入口。
    init(
        urlBuilder: LegadoURLBuilder = .init(),
        networkPolicy: SourceNetworkPolicy = .shared,
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        cache: HttpTTSAudioCache = .shared,
        miMoAPIKey: @escaping @Sendable (Int64) throws -> String? = { try TTSKeychain.mimo.load(engineID: $0) },
        fishAPIKey: @escaping @Sendable (Int64) throws -> String? = { try TTSKeychain.fish.load(engineID: $0) },
        edgeWebSocket: any EdgeTTSWebSocketConnecting,
        edgeClock: EdgeTTSClock = .shared
    ) {
        self.urlBuilder = urlBuilder
        self.networkPolicy = networkPolicy
        self.transport = transport
        self.cache = cache
        self.miMoService = MiMoTTSService(transport: transport, apiKey: miMoAPIKey)
        self.edgeService = EdgeTTSService(transport: transport, webSocket: edgeWebSocket, clock: edgeClock)
        self.fishService = FishTTSService(transport: transport, apiKey: fishAPIKey)
    }

    /// 按配置渠道合成可播放音频，试听时跳过已有缓存以验证实际请求。
    public func audio(engine: HttpTTS, text: String, speechRate: Int, cachePolicy: HttpTTSCachePolicy = .useCache, maximumAttempts: Int = 6, timeout: TimeInterval = 300) async throws -> HttpTTSAudio {
        // 带时间轴的渠道保留段首空白，使返回位置始终对应缓存的原始正文。
        let storesTimeline = engine.edge != nil || engine.fish != nil
        let text = storesTimeline ? text : text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw HttpTTSServiceError.emptyText }
        let source = engine.bookSourceAdapter
        let cacheKey = try Self.cacheKey(engine: engine, text: text, speechRate: speechRate)
        if case .useCache = cachePolicy, let data = await cache.data(for: cacheKey) {
            if storesTimeline {
                return try PropertyListDecoder().decode(HttpTTSAudio.self, from: data)
            }
            return .init(data: data, contentType: engine.contentType, finalURL: cacheURL(engine: engine))
        }
        // MiMo 返回 JSON 包装的音频，由渠道协议解析后再缓存实际 WAV 数据。
        if let configuration = engine.mimo {
            let audio = try await miMoService.audio(engineID: engine.id, configuration: configuration, text: text, timeout: timeout)
            await cache.store(audio.data, for: cacheKey)
            return audio
        }
        if let configuration = engine.edge {
            let audio = try await edgeService.audio(configuration: configuration, text: text, timeout: timeout)
            // MP3 和文字时间轴作为一个缓存条目保存，读取缓存也能同步翻页。
            await cache.store(try PropertyListEncoder().encode(audio), for: cacheKey)
            return audio
        }
        if let configuration = engine.fish {
            let audio = try await fishService.audio(engineID: engine.id, configuration: configuration, text: text, timeout: timeout)
            // Fish 缓存同时保留音频和时间轴，读缓存时也能跟随正文翻页。
            await cache.store(try PropertyListEncoder().encode(audio), for: cacheKey)
            return audio
        }
        let context = URLTemplateContext(
            key: text,
            variables: [
                "speakText": text,
                "speakSpeed": String(speechRate)
            ],
            source: source
        )
        var lastError: Error = HttpTTSServiceError.emptyText
        for attempt in 0..<maximumAttempts {
            try Task.checkCancellation()
            do {
                var prepared = try urlBuilder.prepare(
                    engine.url,
                    context: context,
                    defaultHeaders: try BookSourceHeaderResolver().resolve(source)
                )
                // 自动切换请求由渠道状态机安排重试，不叠加规则内的网络重试次数。
                if maximumAttempts == 1 { prepared.retry = 0 }
                var response = try await networkPolicy.execute(
                    prepared,
                    source: source,
                    transport: transport,
                    timeout: timeout
                )
                if try evaluateLoginCheckIfNeeded(engine: engine, source: source, response: response) {
                    var rebuilt = try urlBuilder.prepare(
                        engine.url,
                        context: context,
                        defaultHeaders: try BookSourceHeaderResolver().resolve(source)
                    )
                    if maximumAttempts == 1 { rebuilt.retry = 0 }
                    response = try await networkPolicy.execute(
                        rebuilt,
                        source: source,
                        transport: transport,
                        timeout: timeout
                    )
                }
                let contentType = response.headers.first {
                    $0.key.caseInsensitiveCompare("Content-Type") == .orderedSame
                }?.value.components(separatedBy: ";").first?.trimmingCharacters(in: .whitespacesAndNewlines)
                try validateContentType(engine: engine, response: response, contentType: contentType)
                await cache.store(response.data, for: cacheKey)
                return .init(data: response.data, contentType: contentType, finalURL: response.finalURL)
            } catch is CancellationError {
                throw CancellationError()
            } catch HTTPClientError.statusResponse(let response) {
                if try evaluateLoginCheckIfNeeded(engine: engine, source: source, response: response) {
                    var rebuilt = try urlBuilder.prepare(
                        engine.url,
                        context: context,
                        defaultHeaders: try BookSourceHeaderResolver().resolve(source)
                    )
                    if maximumAttempts == 1 { rebuilt.retry = 0 }
                    let recovered = try await networkPolicy.execute(
                        rebuilt,
                        source: source,
                        transport: transport,
                        timeout: timeout
                    )
                    let contentType = Self.contentType(from: recovered.headers)
                    try validateContentType(engine: engine, response: recovered, contentType: contentType)
                    await cache.store(recovered.data, for: cacheKey)
                    return .init(data: recovered.data, contentType: contentType, finalURL: recovered.finalURL)
                }
                lastError = HTTPClientError.statusResponse(response)
                if attempt + 1 == maximumAttempts { throw lastError }
            } catch let error as RuleEngineError {
                throw error
            } catch {
                lastError = error
                if attempt + 1 == maximumAttempts { throw error }
            }
        }
        throw lastError
    }

    /// 返回渠道定义的音频传输方式，MiMo / Edge 使用完整音频，其余 HTTP 渠道保留流式协议。
    public func audioStream(engine: HttpTTS, text: String, speechRate: Int, cachePolicy: HttpTTSCachePolicy = .useCache) async throws -> HttpTTSAudioStream {
        // MiMo 与 Edge 渠道使用完整音频，通用流式开关不改变渠道协议。
        if engine.mimo != nil || engine.edge != nil || engine.fish != nil {
            let value = try await audio(engine: engine, text: text, speechRate: speechRate, cachePolicy: cachePolicy)
            return Self.bufferedStream(data: value.data, contentType: value.contentType, finalURL: value.finalURL)
        }
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw HttpTTSServiceError.emptyText }
        let cacheKey = try Self.cacheKey(engine: engine, text: text, speechRate: speechRate)
        if case .useCache = cachePolicy, let data = await cache.data(for: cacheKey) {
            return Self.bufferedStream(
                data: data,
                contentType: engine.contentType,
                finalURL: cacheURL(engine: engine)
            )
        }
        let requiresBufferedValidation = engine.loginCheckJs?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        guard !requiresBufferedValidation,
              let streamingTransport = transport as? any StreamingHTTPTransport else {
            let value = try await audio(engine: engine, text: text, speechRate: speechRate, cachePolicy: cachePolicy)
            return Self.bufferedStream(data: value.data, contentType: value.contentType, finalURL: value.finalURL)
        }
        let source = engine.bookSourceAdapter
        let context = URLTemplateContext(
            key: text,
            variables: ["speakText": text, "speakSpeed": String(speechRate)],
            source: source
        )
        let prepared = try urlBuilder.prepare(
            engine.url,
            context: context,
            defaultHeaders: try BookSourceHeaderResolver().resolve(source)
        )
        if prepared.bodyJavaScript != nil || prepared.responseType != nil || prepared.proxy != nil || prepared.useWebView {
            let value = try await audio(engine: engine, text: text, speechRate: speechRate, cachePolicy: cachePolicy)
            return Self.bufferedStream(data: value.data, contentType: value.contentType, finalURL: value.finalURL)
        }
        let response = try await networkPolicy.executeStream(
            prepared,
            source: source,
            transport: streamingTransport,
            timeout: 300
        )
        let contentType = Self.contentType(from: response.headers)
        try validateStreamContentType(engine: engine, contentType: contentType)
        let upstream = response.chunks
        let cache = self.cache
        let cachedChunks = AsyncThrowingStream<Data, Error> { continuation in
            let task = Task {
                var complete = Data()
                if let length = response.expectedContentLength, length > 0, length <= Int64(Int.max) {
                    complete.reserveCapacity(Int(length))
                }
                do {
                    for try await chunk in upstream {
                        try Task.checkCancellation()
                        complete.append(chunk)
                        continuation.yield(chunk)
                    }
                    await cache.store(complete, for: cacheKey)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
        return .init(
            contentType: contentType,
            finalURL: response.finalURL,
            expectedContentLength: response.expectedContentLength,
            chunks: cachedChunks,
            isIncremental: true
        )
    }

    /// 拉取 Edge 官方音色列表，供渠道编辑页选择。
    public func edgeVoices() async throws -> [EdgeTTSVoice] {
        try await edgeService.voices()
    }

    /// 只使用影响实际合成的配置生成缓存标识，避免重复付费合成相同内容。
    private static func cacheKey(engine: HttpTTS, text: String, speechRate: Int) throws -> String {
        // MiMo 只按实际合成参数区分缓存，保存时间和通用语速不会改变合成内容。
        struct MiMoCacheInput: Encodable {
            let engineID: Int64
            let configuration: MiMoTTSConfiguration
            let model = MiMoTTSConfiguration.model
            let text: String
        }
        struct EdgeCacheInput: Encodable {
            /// 句末分帧会改变合成音频和时间轴，不能复用旧版本按字节截断的 Edge 缓存。
            let formatVersion = 3
            let engineID: Int64
            let configuration: EdgeTTSConfiguration
            let text: String
        }
        struct CacheInput: Encodable {
            let engine: HttpTTS
            let text: String
            let speechRate: Int
        }
        // 模型或音色变化会生成不同的音频，Fish 缓存按实际请求配置和原文区分。
        struct FishCacheInput: Encodable {
            let engineID: Int64
            let configuration: FishTTSConfiguration
            let text: String
        }
        // 通用 HTTP 引擎可能通过 Header 或脚本选择音色，因此保留完整配置参与缓存。
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data: Data
        if let configuration = engine.mimo {
            data = try encoder.encode(MiMoCacheInput(engineID: engine.id, configuration: configuration, text: text))
        } else if let configuration = engine.edge {
            data = try encoder.encode(EdgeCacheInput(engineID: engine.id, configuration: configuration, text: text))
        } else if let configuration = engine.fish {
            data = try encoder.encode(FishCacheInput(engineID: engine.id, configuration: configuration, text: text))
        } else {
            data = try encoder.encode(CacheInput(engine: engine, text: text, speechRate: speechRate))
        }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func bufferedStream(data: Data, contentType: String?, finalURL: URL) -> HttpTTSAudioStream {
        .init(
            contentType: contentType,
            finalURL: finalURL,
            expectedContentLength: Int64(data.count),
            chunks: AsyncThrowingStream { continuation in
                continuation.yield(data)
                continuation.finish()
            },
            isIncremental: false
        )
    }

    private static func contentType(from headers: [String: String]) -> String? {
        headers.first { $0.key.caseInsensitiveCompare("Content-Type") == .orderedSame }?
            .value.components(separatedBy: ";").first?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func cacheURL(engine: HttpTTS) -> URL {
        URL(string: engine.url.components(separatedBy: ",").first ?? "")
            ?? URL(fileURLWithPath: "/httpTTS-cache")
    }

    private func evaluateLoginCheckIfNeeded(engine: HttpTTS, source: BookSource, response: HTTPResponse) throws -> Bool {
        guard let script = engine.loginCheckJs?.trimmingCharacters(in: .whitespacesAndNewlines),
              !script.isEmpty else { return false }
        let headers = response.headers.mapValues(JSONValue.string)
        let input = JSONValue.object([
            "code": .number(Double(response.statusCode)),
            "body": .string(response.decodedText),
            "headers": .object(headers),
            "url": .string(response.finalURL.absoluteString)
        ])
        let wrapped = """
            (function () {
              var raw = result;
              var rebuildRequest = false;
              function header(name) {
                var wanted = String(name).toLowerCase();
                for (var key in raw.headers) if (key.toLowerCase() === wanted) return raw.headers[key];
                return null;
              }
              result = {
                code: function () { return raw.code; },
                statusCode: function () { return raw.code; },
                body: function () { return { string: function () { return raw.body; } }; },
                header: header,
                headers: function () { return { get: header }; },
                url: function () { return { toString: function () { return raw.url; } }; }
              };
              java.getHeaderMap = function () {
                return { putAll: function () {}, put: function () {} };
              };
              java.getResponse = function () { rebuildRequest = true; return result; };
              java.initUrl = function () { rebuildRequest = true; return result; };
              java.ruleUrl = raw.url;
              (function () {
                \(script)
              })();
              return { rebuildRequest: rebuildRequest };
            })()
            """
        let result = try JavaScriptRuleEvaluator().evaluate(
            script: wrapped,
            result: input,
            executionContext: .init(
                variables: ["speakSpeed": "", "speakText": ""],
                baseURL: response.finalURL.absoluteString,
                source: source
            )
        )
        if case .object(let object) = result.value,
           case .bool(let requested)? = object["rebuildRequest"] {
            return requested
        }
        return false
    }

    private func validateContentType(engine: HttpTTS, response: HTTPResponse, contentType: String?) throws {
        guard let contentType, !contentType.isEmpty else { return }
        if contentType == "application/json" || contentType.hasPrefix("text/") {
            throw HttpTTSServiceError.textResponse(contentType: contentType, body: response.decodedText)
        }
        guard let expected = engine.contentType?.trimmingCharacters(in: .whitespacesAndNewlines),
              !expected.isEmpty else { return }
        let expression = try NSRegularExpression(pattern: expected)
        let range = NSRange(contentType.startIndex..., in: contentType)
        guard expression.firstMatch(in: contentType, range: range) != nil else {
            throw HttpTTSServiceError.invalidContentType(
                expected: expected,
                actual: contentType,
                body: response.decodedText
            )
        }
    }

    private func validateStreamContentType(engine: HttpTTS, contentType: String?) throws {
        guard let contentType, !contentType.isEmpty else { return }
        if contentType == "application/json" || contentType.hasPrefix("text/") {
            throw HttpTTSServiceError.textResponse(contentType: contentType, body: "TTS 返回了文本响应")
        }
        guard let expected = engine.contentType?.trimmingCharacters(in: .whitespacesAndNewlines),
              !expected.isEmpty else { return }
        let expression = try NSRegularExpression(pattern: expected)
        let range = NSRange(contentType.startIndex..., in: contentType)
        guard expression.firstMatch(in: contentType, range: range) != nil else {
            throw HttpTTSServiceError.invalidContentType(expected: expected, actual: contentType, body: "")
        }
    }
}

public extension HttpTTS {
    var sourceKey: String { "httpTts:\(id)" }

    var bookSourceAdapter: BookSource {
        var source = BookSource(bookSourceUrl: sourceKey, bookSourceName: name)
        source.concurrentRate = concurrentRate
        source.loginUrl = loginUrl
        source.loginUi = loginUi
        source.header = header
        source.jsLib = jsLib
        source.enabledCookieJar = enabledCookieJar
        source.loginCheckJs = loginCheckJs
        source.lastUpdateTime = lastUpdateTime
        return source
    }
}
