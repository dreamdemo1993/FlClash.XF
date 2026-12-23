<div align="center">

<img src="assets/images/icon.png" alt="FlClash.XF" width="88">

# FlClash.XF

基于 FlClash 与 Concord 内核的 Android 独立 fork，专注个性化首页与更简洁的 arm64-v8a 发布。

[English](README.md) · **简体中文**

[![Release](https://img.shields.io/github/v/release/dreamdemo1993/FlClash.XF?style=flat-square&label=release)](https://github.com/dreamdemo1993/FlClash.XF/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/dreamdemo1993/FlClash.XF/total?style=flat-square&logo=github)](https://github.com/dreamdemo1993/FlClash.XF/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/dreamdemo1993/FlClash.XF/build.yaml?style=flat-square&label=build)](https://github.com/dreamdemo1993/FlClash.XF/actions/workflows/build.yaml)
[![License](https://img.shields.io/github/license/dreamdemo1993/FlClash.XF?style=flat-square)](LICENSE)

[下载](#下载) · [XF 的不同](#flclashxf-的不同) · [从源码构建](#从源码构建) · [致谢与上游](#致谢与上游)

</div>

> **FlClash.XF 是独立的 fork 项目。** 它不由上游 FlClash 官方维护，与上游没有隶属关系，也不代表上游官方。FlClash 官方有自己的应用、Release 和支持渠道。

FlClash.XF 当前跟随上游 **FlClash v0.9.7** 代码基线，版本格式为 `xf.<上游版本>.<fork 构建序号>`。

## FlClash.XF 的不同

- **可个性化的首页。** 首页是默认页面，可选择并裁剪展示图、添加一句文案与作者，或保留内置插画。首页卡片复用仪表盘的启动按钮。
- **专注 Android。** 只发布 Android `arm64-v8a`；不提供 Windows、macOS、Linux、iOS 或其他 Android ABI 的构建。
- **独立的应用身份。** 桌面与系统显示名为 **FlClash.XF**，正式包名为 `com.follow.clash.xf`；Debug 开发包使用 `com.follow.clash.xf.dev` 和独立的 Debug 标签。
- **独立的 XF 发布。** 版本采用 `xf.<上游>.<构建号>`，更新检查指向本仓库，每次发布同时提供 APK 与 `SHA256SUMS`；应用安装更新前会校验文件摘要。
- **首页数据可备份。** 文案、作者与自定义封面保存在应用私有目录中。完整备份会包含首页设置和当前封面，旧版首页设置首次启动时自动迁移。
- **精简的 Android 打包。** 发布工作流只保留 `version → android-arm64 → release`，正式包使用固定的发布签名，发布前会核对签名证书指纹。

## 下载

从 [GitHub Releases](https://github.com/dreamdemo1993/FlClash.XF/releases/latest) 获取最新 APK。

| 文件 | 用途 |
| --- | --- |
| `FlClash-xf.<version>-android-arm64.apk` | Android 64 位 ARM 设备（`arm64-v8a`）的安装包 |
| `FlClash-xf.<version>-SHA256SUMS` | APK 的 SHA-256 校验文件，也供应用内自动更新使用 |

- **系统要求：** Android `arm64-v8a`；不提供 `armv7`、`x86` 或 `x86_64` 安装包。
- **包名：** `com.follow.clash.xf`，不能覆盖安装官方 FlClash。
- **更新：** 新版本必须使用同一发布密钥签名。`xf.0.9.7.5` 之前的构建使用临时测试签名；如果 Android 提示签名冲突，请先备份数据再卸载重装。
- **校验：** 下载后可用 PowerShell 比较 APK 的 SHA-256 与校验文件第一列：

```powershell
Get-FileHash .\FlClash-xf.0.9.7.5-android-arm64.apk -Algorithm SHA256
Get-Content .\FlClash-xf.0.9.7.5-SHA256SUMS
```

## 从源码构建

需要 [Flutter](https://docs.flutter.dev/get-started/install) 3.50.3、[Go](https://go.dev/dl/) 1.27.3，通过 rustup 安装的 [Rust](https://rustup.rs/)，以及带 NDK r28c 的 Android SDK。锁定版本见 [`.github/workflows/build.yaml`](.github/workflows/build.yaml)。

```bash
git clone --recursive https://github.com/dreamdemo1993/FlClash.XF.git
cd FlClash.XF
flutter pub get

# Debug 开发构建，包名带 .dev
flutter run

# 正式构建，需要固定的发布签名配置
dart tool/package.dart android --arch arm64 --env stable -v
```

构建产物位于 `dist/`。正式 `.xf` 包必须配置签名 keystore 和签名属性，缺少时构建直接失败，不会回退到 Debug 签名。签名、版本号、首页数据和合并上游的维护规则见 [XF_GUIDE.md](XF_GUIDE.md)。

推送 `xf.*` 标签会触发发布；手动 `workflow_dispatch` 只构建带正式签名的 Android 产物，不创建 GitHub Release：

```text
Version → Android arm64-v8a（编译、ABI/校验和/包名/签名检查）→ Release（APK + SHA256SUMS）
```

## 问题与支持

- 本 fork 的问题与功能建议：[FlClash.XF Issues](https://github.com/dreamdemo1993/FlClash.XF/issues)。
- 上游 FlClash：[仓库](https://github.com/concord-net/FlClash)、[Releases](https://github.com/concord-net/FlClash/releases)。
- 上游 Telegram 频道：[t.me/FlClash](https://t.me/FlClash)。该频道属于上游社区，不是本 fork 的官方支持渠道。

反馈问题时请附上 XF 版本、Android 版本、设备型号和相关日志。请勿在 Issue 中发布代理账号密码、订阅链接或签名密钥。

## 致谢与上游

FlClash.XF 建立在 FlClash 及其背后的人与项目之上：

- **[FlClash](https://github.com/concord-net/FlClash)**：原版多平台代理客户端，也是本 fork 的源码来源。感谢上游作者和所有 [FlClash 贡献者](https://github.com/concord-net/FlClash/graphs/contributors)。上游关于页将应用图标设计归功于 **June2** 和 **Arue**。
- **[Concord](https://github.com/concord-net/concord)**：提供规则路由、代理组、TUN 以及 Rust/Go 原生组件的内核。FlClash.XF 固定使用上游基线对应的 Concord 提交。
- **[prism_ui](https://github.com/chen08209/prism_ui)**：FlClash 与本 fork 使用的界面组件库和视觉基础。
- 上游 README 和关于页还列有上游打包维护者与其他贡献者，他们的工作同样包含在这个 fork 中。

`FlClash.XF` 名称、首页功能、仅 Android 的打包、XF 发布流程及相关 fork 修改由本仓库单独维护；启动图标、启动页图标和应用内图标与上游保持同步。`flclash://` scheme、`FlClash` User-Agent 标识、WebDAV 备份目录以及 Helper/Core 文件名等协议与兼容标识有意保持与上游一致。

## 许可证

FlClash.XF 与 FlClash 一样按 [GNU General Public License v3.0（GPL-3.0）](LICENSE) 发布。原始代码的版权归上游作者和贡献者所有，fork 修改保持相同许可证；完整条款见 [LICENSE](LICENSE)。

*本 README 和应用内关于页由 FlClash.XF 维护。上游文档、下载与公告请使用上方致谢与上游中的链接。*
