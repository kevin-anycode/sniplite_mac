<p align="center">
  <img src="./assets/readme/hero.svg" width="100%" alt="sniplite for macOS — a native screenshot, annotation, pin, OCR and screen recording tool. Press F1 to capture.">
</p>

<p align="center">
  <a href="https://github.com/kevin-anycode/sniplite_mac/releases/latest/download/Sniplite-macOS-universal.dmg"><img src="https://img.shields.io/badge/Download-.dmg-1A8CFF?style=for-the-badge&logo=apple&logoColor=white&labelColor=0B0F14" alt="Download the DMG"></a>
  <a href="https://github.com/kevin-anycode/sniplite_mac/releases/latest/download/Sniplite-macOS-universal.zip"><img src="https://img.shields.io/badge/Download-.zip-2B3445?style=for-the-badge&logo=github&logoColor=white&labelColor=0B0F14" alt="Download the ZIP"></a>
</p>

<p align="center"><sub>Universal binary · Apple Silicon + Intel · macOS 14+ · MIT · <a href="https://gitee.com/kevin-anycode/sniplite_mac">Gitee 镜像</a></sub></p>

<p align="center">
  <a href="https://github.com/kevin-anycode/sniplite_mac/releases/latest"><img src="https://img.shields.io/github/v/release/kevin-anycode/sniplite_mac?style=flat-square&color=1A8CFF&label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-1A8CFF?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift and SwiftUI">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-MIT-43A047?style=flat-square" alt="MIT license"></a>
  <a href="https://github.com/kevin-anycode/sniplite_mac/releases"><img src="https://img.shields.io/github/downloads/kevin-anycode/sniplite_mac/total?style=flat-square&color=FFD166" alt="Downloads"></a>
</p>

**按下 F1，截下屏幕。然后标注它、贴住它、读出它的文字、把它滚成一张长图，或者录下来。**

*A native macOS screenshot, annotation, pin, OCR, scrolling-capture and recording tool.*

sniplite for macOS 是 [sniplite](https://github.com/MrTangLuyao/sniplite) 的原生 macOS 重写版。原版是 Windows 上用汇编和 C 写的小工具；这一版用 **Swift + SwiftUI + AppKit** 重写，不套壳、不依赖 Windows 程序。

它不是只有“截屏 + 贴图”两个按钮。选区完成之后，工具栏、属性栏、标注、OCR、长截图和录屏都已经在同一块画布上。

## 先看真实界面

<a href="./assets/readme/capture-select.png"><img src="./assets/readme/capture-select.png" width="100%" alt="选择窗口：放大镜显示像素与颜色，悬停窗口自动高亮"></a>
<p align="center"><sub>悬停自动识别窗口，滚轮切换；放大镜显示像素坐标与颜色。</sub></p>

<a href="./assets/readme/capture-edit.png"><img src="./assets/readme/capture-edit.png" width="100%" alt="标注编辑器：矩形、箭头、文字、序号、颜色、线宽与撤销都在选区下方"></a>
<p align="center"><sub>选区下方就是完整编辑器：12 种工具、颜色盘、线宽、填充、撤销/重做。</sub></p>

<details>
<summary><strong>更多界面：OCR、录屏、设置</strong></summary>
<br>

<table>
<tr>
<td width="50%"><img src="./assets/readme/ocr.png" alt="OCR 面板：识别文字和表格，可复制为纯文本或 Markdown"></td>
<td width="50%"><img src="./assets/readme/settings.png" alt="sniplite 设置窗口：语言、外观、启动、贴图、快捷键、录屏和 OCR"></td>
</tr>
<tr>
<td><sub>Vision 离线 OCR：文字、表格、Markdown。</sub></td>
<td><sub>设置：8 种语言、快捷键、录屏、OCR、权限。</sub></td>
</tr>
</table>

<p align="center"><img src="./assets/readme/recording.png" width="100%" alt="录屏栏：MP4/GIF、帧率、声音、指针、点击高亮、倒计时、开始与取消"></p>
<p align="center"><sub>录屏栏：格式、帧率、声音、指针、点击高亮、倒计时。</sub></p>
</details>

## 截完之后

- **F1 就绪** — 冻结全部显示器，拖拽选区或点击窗口，选完直接进入编辑。
- **完整标注** — 矩形、椭圆、直线、箭头、画笔、记号笔、马赛克、文字、序号、聚光灯、放大镜；撤销/重做、拖拽移动、调整选区。
- **贴图** — 把截图或剪贴板图片钉在最上层。滚轮缩放、`⌃`+滚轮调透明度、双击关闭、Space 直接编辑。
- **离线 OCR** — 用 macOS 内置的 Vision 识别文字；表格按列拆分，可复制成 TSV 或 Markdown。无需下载额外模型。
- **长截图** — 自动滚动页面、检测重叠、逐帧拼接；可暂停、手动滚、随时完成。
- **录屏** — MP4（H.264）或 GIF；系统声音/麦克风、鼠标指针、点击高亮、3 秒倒计时、暂停、录制边框。
- **取色器** — 全屏放大镜，点击复制 `#RRGGBB` 或 `R, G, B`，Shift 切换。
- **8 种语言** — 简体中文、繁體中文、English、日本語、한국어、Français、Deutsch、Español。
- **无广告，无遥测。** 快捷键、文件名模板、保存目录、调色盘、开机启动都能改。

## 从 F1 到成品

<p align="center">
  <img src="./assets/readme/pipeline.svg" width="100%" alt="四步流程：截取、选择、标注、输出到剪贴板/文件/贴图/OCR/长截图/录屏">
</p>

截屏使用 `ScreenCaptureKit`；编辑器和标注由 Core Graphics/AppKit 绘制；OCR 使用 Vision；长截图通过重叠检测拼接；录屏使用 ScreenCaptureKit + AVFoundation。没有后台服务，没有上传。

## 下载与安装

**推荐直接下载 DMG：** 打开后把 `Sniplite.app` 拖进 `Applications`。
也可以下载 ZIP 解压到任意位置。

**GitHub Releases：**

- [Sniplite-macOS-universal.dmg](https://github.com/kevin-anycode/sniplite_mac/releases/latest/download/Sniplite-macOS-universal.dmg)
- [Sniplite-macOS-universal.zip](https://github.com/kevin-anycode/sniplite_mac/releases/latest/download/Sniplite-macOS-universal.zip)
- [SHA256SUMS.txt](https://github.com/kevin-anycode/sniplite_mac/releases/latest/download/SHA256SUMS.txt)

**Gitee 镜像（国内下载更快）：**

- [Sniplite-macOS-universal.dmg](https://gitee.com/kevin-anycode/sniplite_mac/releases/download/v1.0.0/Sniplite-macOS-universal.dmg)
- [Sniplite-macOS-universal.zip](https://gitee.com/kevin-anycode/sniplite_mac/releases/download/v1.0.0/Sniplite-macOS-universal.zip)
- [SHA256SUMS.txt](https://gitee.com/kevin-anycode/sniplite_mac/releases/download/v1.0.0/SHA256SUMS.txt)

**源码仓库：** [GitHub](https://github.com/kevin-anycode/sniplite_mac) · [Gitee 镜像](https://gitee.com/kevin-anycode/sniplite_mac)

> 两个仓库的 v1.0.0 安装包内容一致，可任选线路下载。

下载后可以校验：

```sh
shasum -a 256 -c SHA256SUMS.txt
```

> **关于首次打开**
>
> App 使用 ad-hoc 签名，**没有经过 Apple 公证**。macOS 可能会提示“无法验证开发者”。这是开源项目没有 Apple Developer ID 的正常现象，不是安装包损坏。
>
> 1. 在 Finder 里右键 `Sniplite.app` → **打开** → 再点一次 **打开**。
> 2. 如果系统只给“移到废纸篓”，去 **系统设置 → 隐私与安全性**，在下方点 **仍要打开**。
> 3. 也可以在终端执行：
>
> ```sh
> xattr -dr com.apple.quarantine /Applications/Sniplite.app
> ```
>
> 代码和构建脚本都在仓库里，你也可以直接自己编译。

### 第一次运行要开权限

1. **屏幕录制**：第一次截屏时 macOS 会请求。允许后重启 sniplite。
2. **辅助功能**（可选）：识别界面元素、录屏时高亮鼠标点击。
3. **麦克风**（可选）：录屏时录入你的声音。

权限都在 **设置 → 高级 → 权限** 里能看到状态。屏幕录制权限在系统设置 **隐私与安全性 → 屏幕录制** 里管理。

## 常用快捷键

| 快捷键 | 操作 |
| --- | --- |
| `F1` | 截屏 |
| `⇧F1` | 快速截屏：鼠标所在屏幕直接存到保存目录 |
| `F3` | 贴图剪贴板里的图片或文字 |
| `⇧F3` | 隐藏/显示所有贴图 |
| `F4` | 截屏并识别文字 |
| `⇧F4` | 截屏并复制文字 |
| `⌃⇧R` | 录屏 |
| `⌘,` | 设置 |

<details>
<summary><strong>选区里的快捷键</strong></summary>

| 快捷键 | 操作 |
| --- | --- |
| `↩` / `⌘C` | 复制 |
| `⌘S` | 保存 |
| `⌘T` | 贴图 |
| `⌘O` | 识别文字 |
| `⇧⌘C` | 复制文字 |
| `⌘L` | 长截图 |
| `⌘R` | 输入位置和大小 / 预设尺寸 |
| `⌃⇧R` | 录屏栏 |
| `⌃⇧G` | GIF 录屏栏 |
| `⌘Z` / `⇧⌘Z` | 撤销 / 重做 |
| `⌘1` … `⌘9` | 矩形、椭圆、直线、箭头、画笔、记号笔、马赛克、文字、序号 |
| `C` | 复制鼠标下的颜色（选择阶段） |
| 方向键 / `WASD` | 移动 1 像素；按住 `⇧` 移动 10 像素 |
| `Esc` | 取消 / 离开编辑 |
| 右键 | 离开编辑 |
| 中键 | 贴图 |
| 滚轮 | 切换鼠标下的窗口 |

</details>

## 设置

- 配置文件：`~/Library/Application Support/sniplite/config.json`
- 默认保存到桌面，可改保存位置、文件名格式、应用名前缀。
- 「复制或贴图时同时保存」可以给每次输出留一份文件。
- 录屏有独立的保存目录和格式设置。
- 贴图默认置顶、允许贴文字、开机启动都能在常规页改。
- 支持 8 种界面语言和 8 色调色盘。

## 和 Windows 原版有什么不同

| | 原版 sniplite | 这个 macOS 版 |
| --- | --- | --- |
| 实现 | x86-64 汇编 + C | Swift + SwiftUI + AppKit |
| 截屏 | DXGI / GDI | ScreenCaptureKit |
| OCR | PaddleOCR 可选模块 | 系统 Vision，内置离线 |
| 录屏 | MP4 / WMV / GIF | MP4（H.264）/ GIF；WMV 是 Windows 编码，macOS 不支持 |
| 长图 | 自动滚动 + 拼接 | 自动滚动 + 拼接；结果进入结果窗口，可再“Edit image”标注 |
| 安装 | EXE / 便携版 | 通用 DMG / ZIP；ad-hoc 签名，未公证 |
| 更新 | 应用内检查 GitHub Release | 从本仓库 Releases 手动下载 |

这是**功能对齐**的 macOS 实现，不是逐像素复刻 Windows 界面。原版的视觉语言、工具栏顺序、快捷键习惯和语言文本被尽量保留；具体绘制换成原生 AppKit/SwiftUI。

## 自己构建

需要 macOS 14+、Xcode 16+、[xcodegen](https://github.com/yonaskolb/XcodeGen)。

```sh
brew install xcodegen
./build.sh
```

或者：

```sh
xcodegen generate
xcodebuild -project Sniplite.xcodeproj -scheme Sniplite -configuration Release build
```

<details>
<summary><strong>测试与工程结构</strong></summary>

```sh
./Tests/run-tests.sh
```

测试覆盖文件名模板、像素采样、长截图拼接和标注渲染。

```text
Sniplite/
  App/        菜单栏 App、环境、CLI、托盘菜单
  Capture/    ScreenCaptureKit、遮罩层、选区、放大镜、工具栏
  Editor/     标注模型、渲染器、图片结果窗口
  Pin/        浮动贴图窗口（图片/文字）
  OCR/        Vision 识别与结果面板
  LongCapture/长截图控制器与拼接器
  Recording/  ScreenCaptureKit 录屏、MP4/GIF、录制栏
  Picker/     全屏取色器
  Settings/   SwiftUI 设置窗口与快捷键录制
  Support/    本地化、配置、图片工具、设计系统
Tests/        无头核心测试
assets/readme/README 视觉素材
```

</details>

## 赞助支持

如果 sniplite 对你有帮助，欢迎点个 **Star ⭐**。赞赏完全自愿，你的支持是持续更新的动力。

<p align="center">
  <a href="https://ifdian.net/a/anycode"><img src="assets/sponsor/wechat-qr.png" width="300" alt="微信赞赏码，点击前往爱发电"></a>
</p>
<p align="center"><sub>微信赞赏码 · 也可以点击图片前往 <a href="https://ifdian.net/a/anycode">爱发电</a></sub></p>

## 致谢

- 原项目 [sniplite](https://github.com/MrTangLuyao/sniplite)，MIT，作者 MrTangLuyao 与贡献者：功能设定、交互、视觉语言和语言文本的来源。
- Apple 框架：ScreenCaptureKit、Vision、AVFoundation、AppKit、SwiftUI、Core Graphics。
- README 中的截图来自本机运行的真实界面；桌面部分使用合成素材，不包含任何私人屏幕内容。

## License

[MIT](./LICENSE)。原 sniplite 的 MIT 许可与版权声明同样保留在 [LICENSE](./LICENSE) 的致谢说明中。
