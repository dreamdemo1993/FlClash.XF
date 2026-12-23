# FlClash.XF 自定义维护说明

当前基线：上游 FlClash v0.9.7；最近正式发布为 `xf.0.9.7.5`。

## 保留的自定义范围

- 默认首页 `PageLabel.home`、首页导航与 `lib/views/home/`。
- 首页卡片、默认插画、裁剪和文案设置。
- 安装包名 `com.follow.clash.xf` 与显示名称；应用图标与上游同步。
- 仅构建 Android arm64-v8a APK。
- XF 版本规则、独立仓库更新和发布流程。

## 不应被上游合并覆盖的位置

- `lib/views/home/`、`lib/common/home_setting.dart`、首页 ARB/l10n 键。
- `lib/views/navigation.dart`、`lib/providers/app.dart` 中的首页默认值。
- `lib/common/release_version.dart`、`lib/common/release_asset.dart`、`lib/common/app_update.dart`。
- `lib/common/constant.dart` 的 `repository` 和 `packageName`。
- `android/app/build.gradle.kts`、`android/common/.../Components.kt`、`AndroidManifest.xml` 的包名与显示名称。
- `.github/workflows/build.yaml`、`tool/package.dart`、`tool/src/package/`。
- `assets/images/home_default.jpg`、首页资源；启动图标、启动页图标、Android TV 图标和应用内图标保持上游版本，不要用自定义图标覆盖。

## 显示名与兼容标识

用户可见名称为 `appDisplayName = 'FlClash.XF'`：关于页、窗口标题、错误页、
关于页文案、Android `app_name`、通知渠道和 Debug 标签都使用它。

`appName = 'FlClash'` 是兼容标识，不要全局替换：它仍用于 `FlClash` User-Agent、
WebDAV 根目录、TUN 设备默认名、Helper/Core 文件名、桌面自启动 ID 和证书模块名。
桌面入口协议标识、备份与日志文件名也保持原值，避免破坏已有数据。

README 与关于页必须同时写明：

- 本仓库 `dreamdemo1993/FlClash.XF` 是独立 fork，不是上游官方版本。
- 原项目 `concord-net/FlClash`、贡献者、`concord-net/concord`、`chen08209/prism_ui`。
- 上游 Telegram/t.me 频道仅属于上游社区，不作为本 fork 的官方支持承诺。
- 上游图标设计贡献者 June2、Arue 按上游关于页标注为“应用图标设计”。

## 首页数据与备份

首页设置保存在应用数据目录的 `home/setting.json`，图片保存在
`home/covers/home_cover_*.jpg`。设置文件只保存相对文件名，不保存设备绝对路径。
旧版 SharedPreferences 的 `home_setting` 与根目录 `home_cover_*` 会在首次加载时迁移。

设置写入先写临时文件再替换正式文件。图片保存先写新图片、保存设置成功后才更新
内存状态并删除旧图片。读取失败不会触发清理；清理仅限 `home/covers/` 中不再引用的
`home_cover_*` 文件。

完整备份（`RestoreOption.all`）会包含首页设置与当前引用的封面，恢复时先校验，
旧备份没有首页文件时保持现有首页不变。仅恢复配置不会覆盖首页。

## 文案输入

宽度单位为半角列：中文、常见 Emoji 和全角符号占 2，英文占 1。一句话上限 36，
作者上限 16。按字素簇截断，不拆分 Emoji；输入法组合期间不强制截断。
右侧计数器与上限使用同一单位。

## 选图与导出

预览最长边 2048 px；用户确认后按原图尺寸、可见区域和 12 MP 解码预算重新解码，
再输出 1080×1979 JPEG。不会把 2048 预览直接放大当最终图片。
屏幕尺寸变化会保持裁剪中心。Android 进程回收后的选图结果通过
`retrieveLostData` 恢复。

## 版本、签名与发布

展示版本：`xf.<上游版本>.<XF 编译序号>`，例如 `xf.0.9.7.2`。
只接受 `xf.*` 新标签；旧 `v*` 标签只保留给历史版本解析和更新排序。
Android 构建基础 `versionCode = 2090000000 + GITHUB_RUN_NUMBER`，始终高于历史
日期版本号；Flutter `--split-per-abi` 会给 arm64-v8a APK 再加固定的 `2000` 偏移，
因此 APK 实际 `versionCode = 2090000000 + GITHUB_RUN_NUMBER + 2000`。
每次标签发布必须产生更大的 run number，实际值不能超过 2100000000。

正式发布必须配置全部签名 Secrets：`KEYSTORE`、`KEY_ALIAS`、`STORE_PASSWORD`、
`KEY_PASSWORD`。缺少任意一个会失败，不会退回 Debug 签名。Debug 开发构建使用
`com.follow.clash.xf.dev`；正式 `.xf` 构建必须使用固定 keystore。
发布工作流固定核对正式证书 SHA-256：`4f1e2ed2ea0302dcb4da06a9dc7db039e296499429b8b15436e847dc8e5f38d5`。

发布流程：版本检查 → 签名检查 → arm64 构建 → ABI/校验和/包名/签名检查 →
同时上传 APK 与 `*-SHA256SUMS` 到 GitHub Release。应用内更新需要两者，不能只传 APK。

如果已安装的旧版本使用 Debug 签名，不能直接换成正式签名覆盖；先保留旧 APK 的签名
信息并制定迁移/重装备份方案，再启用正式签名。

## 合并上游后的检查

1. 首页仍是默认页，导航顺序与 `test/views/navigation_test.dart` 一致。
2. 首页保存失败不删除旧图，损坏设置不触发清理，旧设置/封面迁移成功。
3. 启动按钮仍复用仪表盘 `BloomStartToggle` 与现有运行/暂停 Provider。
4. 包名和显示名称未被覆盖，启动/启动页/应用内图标与本地上游基线一致；仅生成 `arm64-v8a`。
5. XF 标签排序、版本显示、UA、自动更新附件名与校验文件仍匹配。
6. 运行 `flutter pub get`、`flutter analyze --no-fatal-infos` 和首页/备份/更新/打包测试。
7. 上传前核对 `apksigner verify` 与 `aapt dump badging` 结果，并确认 Release 同时有
   APK 和校验文件。

## 更新渠道

XF 当前只发布正式标签，设置页不再显示“预览版”入口，更新动作固定检查 stable。
上游的 `UpdateChannel.pre` 解析与 `newestOfAllReleases` 保留用于兼容旧配置和公共接口，
不要为精简而删除上游共享代码。
