# 排障：屏幕录制权限已打开，但 sniplite 仍提示需要权限

## 现象

系统设置 → 隐私与安全性 → 录屏与系统录音 里，sniplite 的开关已经打开，但按 F1 仍然弹出：

> 需要屏幕录制权限

## 原因

macOS 的屏幕录制权限不是只认 Bundle ID，而是绑定到 App 的**代码签名**。

sniplite 默认使用 ad-hoc 签名：

```yaml
CODE_SIGN_IDENTITY: "-"
```

ad-hoc 签名的 designated requirement 是 **CDHash**：

```text
designated => cdhash H"be743fb2..."
```

这意味着：

1. 每次重新 build，CDHash 都会变，macOS 会把它当成一个新的 App；
2. Debug 构建和 Release 构建的 CDHash 不同，开关可能只对其中一个生效；
3. 权限在进程启动时读取，**打开开关后必须完全退出 App 再重新启动**；
4. 如果 App 不在列表里，`CGRequestScreenCaptureAccess()` 不一定会再次弹窗，需要手动用 `+` 添加。

## 快速修复

1. 完全退出 sniplite：

   ```sh
   pkill -x Sniplite
   ```

2. 固定使用一个 App 副本，推荐放到 `/Applications`：

   ```sh
   cp -R dist/dmg/Sniplite.app /Applications/
   xattr -dr com.apple.quarantine /Applications/Sniplite.app
   ```

3. 重置旧授权：

   ```sh
   tccutil reset ScreenCapture com.sniplite.mac
   ```

4. 打开「系统设置 → 隐私与安全性 → 录屏与系统录音」：
   - 如果列表里没有 sniplite，点左下角 `+`，选择 `/Applications/Sniplite.app`；
   - 把开关打开。

5. 启动 App，按 F1 触发截图；如果系统弹窗，点「允许」。

6. **完全退出 sniplite，再重新打开**。

> MacBook 上 F1 默认是亮度键，需要按 `fn + F1`；或者在 系统设置 → 键盘 → 键盘快捷键 → 功能键 中打开「将 F1、F2 等键用作标准功能键」。

## 让权限在重新 build 后仍然保留

### 方案 A：本地开发使用稳定证书签名

如果机器上已有可用的 code signing 证书，例如 `MKB Local Sign`：

```sh
codesign --force --deep --sign "MKB Local Sign" /Applications/Sniplite.app
```

检查 designated requirement：

```sh
codesign -dr - /Applications/Sniplite.app
```

应该看到类似：

```text
designated => identifier "com.sniplite.mac" and certificate root = H"b893..."
```

而不是 `cdhash H"..."`。这样重新编译后，只要仍用同一张证书签名，TCC 授权就会继续匹配。

### 方案 B：Debug 构建也使用稳定证书

```sh
xcodebuild -project Sniplite.xcodeproj -scheme Sniplite \
  -configuration Debug -derivedDataPath build \
  -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="MKB Local Sign" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGNING_REQUIRED=YES build

codesign --force --deep --sign "MKB Local Sign" \
  build/Build/Products/Debug/Sniplite.app
```

把 `MKB Local Sign` 换成你自己的证书名称。不要把个人证书名称提交到公开仓库的 `project.yml`。

## 验证是否真的可用

1. 菜单栏 sniplite 图标 → 截屏，屏幕上应出现选区遮罩；
2. 拖选一块区域；
3. 剪贴板里应该出现 PNG/TIFF 图片，而不是只停留在权限提示。

## 说明

- `/Applications/Sniplite.app` 适合本机日常使用，使用稳定证书签名后权限可保留。
- GitHub Release 里的安装包仍然是 ad-hoc 签名，其他用户首次运行仍需要授权一次；每次覆盖安装新版本也可能需要重新授权。
- 要做长期稳定的自动更新，最终仍建议使用 Apple Developer ID 签名并公证。
