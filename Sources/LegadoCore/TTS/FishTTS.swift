import Foundation

/// 保存用户指定的 Fish 模型和音色，音色编号留空时使用服务默认音色。
public struct FishTTSConfiguration: Codable, Hashable, Sendable {
    public static let defaultModel = "s3-pro-free"
    public static let endpoint = URL(string: "https://api.fish.audio/v1/tts/stream/with-timestamp")!
    public var model: String
    public var referenceID: String?

    /// 新建渠道默认使用免费模型，已保存的自定义模型按原值发送。
    public init(model: String = Self.defaultModel, referenceID: String? = nil) {
        self.model = model
        self.referenceID = referenceID
    }
}

public extension HttpTTS {
    /// 创建能在统一听书队列中同时播放音频和跟随原文位置的 Fish 渠道。
    static func fishEngine() -> HttpTTS {
        var engine = HttpTTS(name: "Fish Audio", url: FishTTSConfiguration.endpoint.absoluteString)
        engine.fish = FishTTSConfiguration()
        engine.contentType = "audio/mpeg"
        return engine
    }
}

/// 保留配置、服务端和时间轴错误，让听书界面显示失败的具体原因。
enum FishTTSError: LocalizedError {
    case missingAPIKey
    case invalidModel
    case keychain(Int32)
    case api(status: Int, body: String)
    case invalidStream
    case missingAudio
    case invalidAlignment

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: "请先在 Fish Audio 渠道填写 API Key"
        case .invalidModel: "Fish Audio 模型名必须由英文字母、数字、点、连字符或下划线组成"
        case .keychain(let status): "Fish Audio 密钥存储失败（Keychain \(status)）"
        case .api(let status, let body): "Fish Audio 请求失败（HTTP \(status)）：\(body)"
        case .invalidStream: "Fish Audio 未返回有效的音频事件流"
        case .missingAudio: "Fish Audio 未返回音频"
        case .invalidAlignment: "Fish Audio 返回的时间轴无法对应原文"
        }
    }
}

/// 将 Fish 官方的 SSE 合成响应解码为现有队列使用的 MP3 和 UTF-16 时间轴。
struct FishTTSService: Sendable {
    let transport: any HTTPTransport
    let apiKey: @Sendable (Int64) throws -> String?

    /// 按用户指定的模型发起一次合成，保留 HTTP 状态及响应正文。
    func audio(engineID: Int64, configuration: FishTTSConfiguration, text: String, timeout: TimeInterval) async throws -> HttpTTSAudio {
        guard let key = try apiKey(engineID), !key.isEmpty else { throw FishTTSError.missingAPIKey }
        let modelCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")
        guard !configuration.model.isEmpty, configuration.model.unicodeScalars.allSatisfy(modelCharacters.contains) else {
            throw FishTTSError.invalidModel
        }
        var request = URLRequest(url: FishTTSConfiguration.endpoint, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue(configuration.model, forHTTPHeaderField: "model")
        request.httpBody = try JSONEncoder().encode(Request(text: text, referenceID: configuration.referenceID))

        let response: HTTPResponse
        do {
            response = try await transport.data(for: request)
        } catch HTTPClientError.statusResponse(let failure) {
            try Task.checkCancellation()
            throw FishTTSError.api(status: failure.statusCode, body: failure.decodedText)
        }
        try Task.checkCancellation()
        guard (200...299).contains(response.statusCode) else {
            throw FishTTSError.api(status: response.statusCode, body: response.decodedText)
        }
        let stream = try FishTTSStream(data: response.data, text: text)
        return .init(data: stream.audio, contentType: "audio/mpeg", finalURL: response.finalURL, speechBoundaries: stream.boundaries)
    }

    /// 关闭服务端文字归一化，让词时间轴尽可能沿用提交的原文。
    private struct Request: Encodable {
        let text: String
        let referenceID: String?
        let format = "mp3"
        let normalize = false

        enum CodingKeys: String, CodingKey {
            case text, format, normalize
            case referenceID = "reference_id"
        }
    }
}

/// 音频按事件到达顺序拼接，同一文本块重复返回的时间轴只保留最后一份快照。
struct FishTTSStream {
    let audio: Data
    let boundaries: [HttpTTSSpeechBoundary]

    /// 按 SSE 空行提交事件，兼容协议定义的换行形式和多行 data 字段。
    init(data: Data, text: String) throws {
        guard let stream = String(data: data, encoding: .utf8) else { throw FishTTSError.invalidStream }
        var audio = Data()
        var snapshots: [Int: Event] = [:]
        var fields: [Substring] = []
        let decoder = JSONDecoder()
        for line in stream.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r" || $0 == "\r\n" }) {
            if line.isEmpty {
                if fields.isEmpty { continue }
                try Task.checkCancellation()
                let event = try decoder.decode(Event.self, from: Data(fields.joined(separator: "\n").utf8))
                audio.append(event.audio)
                if !event.content.isEmpty,
                   event.alignment != nil || snapshots[event.sequence]?.alignment == nil {
                    snapshots[event.sequence] = event.withoutAudio()
                }
                fields.removeAll(keepingCapacity: true)
            } else if line.hasPrefix("data:") {
                let value = line.dropFirst(5)
                fields.append(value.first == " " ? value.dropFirst() : value)
            }
        }
        guard fields.isEmpty else { throw FishTTSError.invalidStream }
        guard !audio.isEmpty else { throw FishTTSError.missingAudio }
        self.audio = audio
        boundaries = try Self.align(snapshots.values.sorted { $0.sequence < $1.sequence }, to: text)
    }

    /// 在每个原文块内从左向右匹配词段，重复文字按出现次序定位，时间使用服务端提供的起点。
    private static func align(_ snapshots: [Event], to text: String) throws -> [HttpTTSSpeechBoundary] {
        // 服务允许整段只有音频。没有词边界时，播放器只使用实际音频段的起止位置。
        guard snapshots.contains(where: { !($0.alignment?.segments.isEmpty ?? true) }) else { return [] }
        let source = text as NSString
        var cursor = 0
        var boundaries: [HttpTTSSpeechBoundary] = []
        for snapshot in snapshots {
            let chunk = source.range(of: snapshot.content, options: .literal,
                                     range: NSRange(location: cursor, length: source.length - cursor))
            guard chunk.location != NSNotFound else { throw FishTTSError.invalidAlignment }
            cursor = NSMaxRange(chunk)
            guard let alignment = snapshot.alignment else { continue }
            var wordStart = chunk.location
            for segment in alignment.segments {
                let range = source.range(of: segment.text, options: .literal,
                                         range: NSRange(location: wordStart, length: cursor - wordStart))
                let seconds = snapshot.offset + segment.start
                guard range.location != NSNotFound, seconds >= 0,
                      let ticks = Int64(exactly: (seconds * 10_000_000).rounded()) else {
                    throw FishTTSError.invalidAlignment
                }
                boundaries.append(.init(offsetTicks: ticks, range: range))
                wordStart = NSMaxRange(range)
            }
        }
        return boundaries.sorted { ($0.offsetTicks, $0.range.location) < ($1.offsetTicks, $1.range.location) }
    }

    /// 每个事件包含一段音频及其所属文本块的累计对齐数据。
    private struct Event: Decodable {
        let audio: Data
        let content: String
        let sequence: Int
        let offset: Double
        let alignment: Alignment?

        enum CodingKeys: String, CodingKey {
            case audio = "audio_base64"
            case sequence = "chunk_seq"
            case offset = "chunk_audio_offset_sec"
            case content, alignment
        }

        /// 缓存时间轴时释放已拼接的音频块，避免同时保留两份音频数据。
        func withoutAudio() -> Self {
            Self(audio: Data(), content: content, sequence: sequence, offset: offset, alignment: alignment)
        }
    }

    private struct Alignment: Decodable {
        let segments: [Segment]
    }

    private struct Segment: Decodable {
        let text: String
        let start: Double
    }
}
