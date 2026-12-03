<div align="center">

<img src="App/Assets.xcassets/BrandIcon.imageset/BrandIcon.png" width="128" height="128" alt="小浣熊阅读" />

# 小浣熊阅读

**搜书快一点，读书舒服一点。**

一款优先兼容阅读书源的 iOS 阅读器

![iOS 15+](https://img.shields.io/badge/iOS-15%2B-315C50)
![Swift](https://img.shields.io/badge/Swift-F05138?logo=swift&logoColor=white)
[![GPL v3](https://img.shields.io/badge/License-GPL%20v3-blue)](LICENSE)
[![TestFlight 公测](https://img.shields.io/badge/TestFlight-Beta-0D96F6?logo=apple&logoColor=white)](https://testflight.apple.com/join/RSmhQ9Xn)

[下载安装](#下载安装) · [主要功能](#主要功能) · [应用截图](#应用截图) · [书源说明](#书源说明) · [问题反馈](https://github.com/Aminark/legado-ios/issues)

</div>

小浣熊阅读是一款 iOS 阅读器，由 [Aminark](https://github.com/Aminark) 维护，优先兼容阅读书源。希望从导入书源、搜索书籍到打开阅读，都能方便、顺手一些。

项目仍在边用边改，书源兼容和阅读体验会继续完善。

**小浣熊阅读不提供书源或在线书库。** 书源需由用户自行从网络公开分享获取，或自行编写后导入；也可以直接阅读本地 TXT / EPUB。

## 下载安装

支持 **iOS / iPadOS 15.0 及以上**。

### TestFlight 公测（推荐）

**[点击加入小浣熊阅读 TestFlight 公测](https://testflight.apple.com/join/RSmhQ9Xn)**

1. 在 iPhone 或 iPad 上安装 Apple 官方的 [TestFlight](https://apps.apple.com/app/testflight/id899247664)。
2. 使用同一台设备打开上方公测链接，按页面提示接受邀请并安装「小浣熊阅读」。
3. 后续可在 TestFlight 中获取测试版更新，也欢迎通过 TestFlight 或 [GitHub Issues](https://github.com/Aminark/legado-ios/issues) 反馈问题。

通过 TestFlight 安装无需自行签名。

### IPA 与源码安装

**IPA 下载见 [GitHub Releases](https://github.com/Aminark/legado-ios/releases)，需要自行签名安装。** 请下载附件中的 `.ipa` 文件；`Source code` 是源码压缩包。

- **自行签名安装**：使用自己的签名工具安装 IPA。免费 Apple 账号自签的描述文件有效期通常为 7 天，到期需要重新签名安装，见 [Apple 说明](https://developer.apple.com/help/account/basics/about-your-developer-account#enable-a-personal-team-in-xcode)。
- **巨魔安装**：已支持 [TrollStore](https://github.com/opa334/TrollStore) 的设备可自行尝试安装，具体系统兼容范围以 TrollStore 项目说明为准。
- **源码构建**：有 macOS 和 Xcode 的朋友也可以自行编译，见 [开发指南](docs/DEVELOPMENT.md)。

这个项目主要是自己使用和分享，没有盈利计划。

## 主要功能

| 功能 | 说明 |
| --- | --- |
| 阅读书源 | 支持 JSON、文件、URL 和二维码导入，以及书源分组、编辑和调试 |
| 快速搜书 | 多书源并发搜索，结果陆续展示；重复搜索可先显示有效缓存，同书多源合并 |
| 书架管理 | 列表、网格、分组、章节更新、换源和本机阅读进度 |
| 阅读排版 | 字号、间距、边距、日夜主题、滚动与分页阅读、目录和书签 |
| 本地 TXT / EPUB | TXT 自定义目录规则；EPUB 2/3 原书排版、封面、内嵌图表、目录与续读 |
| 语音朗读 | 系统朗读、HTTP TTS 配置、小米 MiMo 与 Microsoft Edge 渠道 |
| 阅读工具 | 替换净化、阅读记录、时长统计和缓存管理 |
| RSS 订阅 | 订阅源管理与内容阅读 |

搜书速度是我比较在意的部分，目前做了并发调度、有效书源优先和结果缓存等优化。实际体验仍会受到网络和书源网站响应的影响。

兼容阅读书源不代表所有书源都能直接使用。复杂 JavaScript、登录、验证码和 WebView 规则仍可能存在平台差异，遇到问题欢迎反馈。

## 应用截图

<table>
  <tr>
    <td align="center"><strong>书架</strong><br /><a href="docs/images/bookshelf.png"><img src="docs/images/bookshelf.png" width="230" alt="小浣熊阅读书架" /></a></td>
    <td align="center"><strong>搜书</strong><br /><a href="docs/images/search.png"><img src="docs/images/search.png" width="230" alt="小浣熊阅读搜索结果与缓存展示" /></a></td>
    <td align="center"><strong>书源管理</strong><br /><a href="docs/images/sources.png"><img src="docs/images/sources.png" width="230" alt="小浣熊阅读书源管理" /></a></td>
  </tr>
  <tr>
    <td align="center"><strong>日间阅读</strong><br /><a href="docs/images/reader.png"><img src="docs/images/reader.png" width="230" alt="小浣熊阅读纸色主题" /></a></td>
    <td align="center"><strong>夜间阅读</strong><br /><a href="docs/images/reader-dark.png"><img src="docs/images/reader-dark.png" width="230" alt="小浣熊阅读夜间主题" /></a></td>
    <td align="center"><strong>我的</strong><br /><a href="docs/images/profile.png"><img src="docs/images/profile.png" width="230" alt="小浣熊阅读个人中心" /></a></td>
  </tr>
</table>

<details>
<summary>查看更多截图：发现、阅读统计、关于</summary>

<table>
  <tr>
    <td align="center"><strong>发现</strong><br /><a href="docs/images/explore.png"><img src="docs/images/explore.png" width="230" alt="小浣熊阅读发现页面" /></a></td>
    <td align="center"><strong>阅读统计</strong><br /><a href="docs/images/statistics.png"><img src="docs/images/statistics.png" width="230" alt="小浣熊阅读统计页面" /></a></td>
    <td align="center"><strong>关于</strong><br /><a href="docs/images/about.png"><img src="docs/images/about.png" width="230" alt="小浣熊阅读关于页面" /></a></td>
  </tr>
</table>

</details>

截图使用演示书籍、书源和正文，点击可查看大图。

## 开始使用

1. 自行准备你有权使用的阅读书源，安装后进入「我的 → 书源管理」导入。
2. 在书架点击搜索，输入书名或作者，打开书籍详情后开始阅读。
3. 将书籍加入书架，方便下次继续阅读；也可以从书架直接导入本地 TXT 或 EPUB。

4. 在阅读页调整排版、主题、书签和朗读设置。

主题规则：「我的 → 外观」控制书架等应用页面的明暗；「阅读设置 → 阅读背景」控制普通正文和 EPUB 原排版，并同步阅读菜单、弹窗的明暗。应用使用黑夜模式时，阅读器仍可单独选择亮色主题；「微信读书」使用浅绿色底色。墨水屏模式统一使用黑字白底。

小米 MiMo 听书：进入「我的 → 在线朗读 → 新建 → 小米 MiMo 渠道」，填写按量付费 API Key、选择音色后保存，可点击「保存并试听」验证。随后在阅读页的朗读设置中选择「小米 MiMo」。渠道已内置官方接口和 `mimo-v2.5-tts` 模型，输出 WAV 音频。密钥仅存于设备 Keychain，不随配置导出，导入到其他设备后需重新填写。接口协议参见 [MiMo 官方文档](https://mimo.mi.com/docs/zh-CN/quick-start/usage-guide/audio/speech-synthesis-v2.5)。

Microsoft Edge 听书：进入「我的 → 在线朗读 → 新建 → Microsoft Edge 渠道」，从官方音色列表选择声线后保存，可点击「保存并试听」验证。随后在阅读页的朗读设置中选择「Microsoft Edge」。渠道按 [edge-tts](https://github.com/rany2/edge-tts) 的 WebSocket 协议合成 24kHz MP3，无需密钥。开启「阅读设置 → 在线听书缓存 → 跟随音频翻页」后，会按实际朗读位置同步页面，同一份缓存跨多页时也会跟页；播放中开启开关立即生效。

连续缓存：进入「阅读设置 → 在线听书缓存」，设置提前缓存 1～8 份，默认提前 3 份。所有在线渠道共用句末分段、串行合成、磁盘缓存和播放队列。MiMo 没有提供文字时间轴，因此以阅读页长度为目标，将分界顺延到完整句末，跨页句子只合成一次；开启「跟随音频翻页」后，在句子音频切换时更新页面，跨页句子会读完后再翻页。其他在线渠道可按字数（100～5000 字）、半章或整章确定目标长度，分界同样顺延到句末，默认每份 1000 字。Edge 协议内的请求也优先按句子装入，只有单句超过协议的 4096 字节上限时才必须拆分。已生成的后续音频会提前排入同一个播放器自动衔接，在播放期间继续加载后续章节、补足缓存窗口。缓存设置在下次开始听书时生效，停止听书会取消生成并清理本次临时文件。生成未收听的正文也可能计费；关闭「跟随音频翻页」（默认）会保留当前画面。

后台准备：首次音频尚未生成或缓存耗尽时，听书队列会提前向 iOS 申请完成准备的后台时间。音频真正开始播放后结束该申请，由后台音频模式维持播放。iOS 提供的准备时间有限；耗尽时会暂停并显示原因，保留正文和已生成缓存，回到前台可继续播放，不会跳过尚未朗读的内容。

Fish Audio 听书：进入「我的 → 在线朗读 → 新建 → Fish Audio 渠道」，填写 Fish API Key。模型默认是 `s3-pro-free`，可以手动填写其他 Fish 模型。音色 ID 对应 Fish 的 `reference_id`，留空使用服务默认音色。保存并试听后，在阅读设置中选择 Fish Audio；开启「跟随音频翻页」即可使用合成返回的文字时间轴。密钥保存在本机 Keychain，导出配置不含密钥。[Fish 时间轴接口](https://docs.fish.audio/api-reference/endpoint/openapi-v1/text-to-speech-stream-with-timestamps)

EPUB 听书：在原书排版页底部点击「听书」，会从当前可见正文进入听书文字页并自动播放。返回原排版时恢复到刚听到的正文位置，两种阅读方式共用章内进度。

导航与听书：CarPlay 导航播报或来电中断时暂停听书，系统允许恢复后从原位置续播，保留播放器和已生成的缓存。中断期间手动暂停、停止或断开输出设备后不会自动续播。「阅读设置 → 与其他音频混播」控制是否与其他媒体混播，不能忽略系统中断。

渠道自动切换：进入「我的 → 在线朗读 → 更多 → 渠道自动切换」，打开开关并选择、排列备用渠道。优先使用阅读页选中的渠道，失败后尝试备用渠道；每 60 秒用下一份尚未入队的真实正文探测失败的高优先级渠道，恢复后从未入队的缓存切回。已经交给播放器的音频保持原来的文件和顺序。全部渠道不可用时等待重试，暂停或停止后不继续探测。恢复探测可能产生接口费用，试听始终只调用指定渠道。

本地电子书保存在 App 数据目录中，覆盖安装后会按相对位置重新定位，保留原书籍标识和进度。若卸载 App、清除数据或改变签名后的应用身份，原文件未保留在当前 App 数据目录中，则需重新导入。

EPUB 导入入口：书架 → 更多 → 本地书，或「我的 → 文件管理 → 导入 TXT / EPUB」。自 v0.1.13 起使用 Readium 显示无 DRM EPUB 2/3，保留原书 XHTML、CSS、SVG 封面、内嵌插图和表格，支持目录、书签、翻页／滚动、主题与字号设置，并保存原排版阅读位置。已导入但缺封面的书会自动尝试补回封面；原有朗读和文字工具可从 EPUB 阅读菜单「文字阅读与朗读」进入。

应用支持 `legado://` 规则导入链接。来源网站改版或停止服务时，书源规则可能需要更新。

## 书源说明

小浣熊阅读仅提供书源解析、书籍管理和阅读功能，**不提供、内置或分发网络书源**。用户使用的书源来自网络公开分享，或由用户自行编写、导入。

在线书籍正文、封面、简介及订阅内容由书源对应的第三方网站提供，版权归原作者或合法权利人所有。网络公开分享、书源可导入或内容可访问，不代表已获得内容授权。

请自行核实书源和内容的来源，在获得授权或法律允许的范围内使用，遵守来源网站的使用规则，支持正版阅读。第三方网站或书源失效时，需要更新规则或更换来源。

## 为什么做这个

我之前一直用香色闺阁看书，也用得挺习惯。不过在自己的使用过程中，搜书等待时间一直让我比较难受。后来能用的书源越来越少，就想着干脆自己折腾一个。

最开始只是打算自己用：搜书快一点，导入书源方便一点，找到书以后能舒舒服服地看下去。

后来就这样边写边用、缺什么补什么，慢慢成了现在的小浣熊阅读。既然可能还有朋友有同样的需求，就把它开源出来，欢迎一起折腾。

## 反馈与贡献

遇到问题或有功能建议，欢迎提交 [Issue](https://github.com/Aminark/legado-ios/issues)。反馈时请附上应用版本、系统版本、设备和复现步骤；书源问题尽量提供最小规则。

请先去掉日志和规则中的账号、Cookie、Token 等个人信息。欢迎提交代码、兼容用例和文档改进，具体见 [贡献指南](CONTRIBUTING.md)。

## 开源许可

本项目采用 **GNU GPL v3**，详见 [LICENSE](LICENSE)。

第三方材料的版权与许可见 [第三方声明](THIRD_PARTY_NOTICES.md)。

请遵守书源网站的使用规则和内容授权，支持正版阅读。

## 🔗 友情链接

[LINUX DO](https://linux.do/) —— 真诚分享、友好讨论的技术社区，本项目的交流与反馈也发布于此
