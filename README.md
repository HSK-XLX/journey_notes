# 同行 · 旅行记录

一个以本地保存为主的中国旅行记录 APP。首版面向 Android，可扩展 Windows 桌面版。项目不运行自有服务端。

## 构建

本仓库使用项目内独立的 SDK 副本：Flutter SDK 位于 `.tools\f`，Android SDK 位于 `.tools\a`，不与其他项目共用，也不得指向其它项目（例如语音记账项目）的 `.tools`。Gradle 与 Dart 依赖缓存位于本项目的 `.cache\gradle` 与 `.cache\pub`，构建材料留在当前项目目录。`.tools/`、`.cache/` 与 `android/local.properties` 已被 `.gitignore` 忽略，不随仓库提交。

全局 Flutter 配置 `%APPDATA%\.flutter_settings` 不再固定 `android-sdk`（当前为 `{}`）。该配置的优先级高于 `ANDROID_HOME` 与 `ANDROID_SDK_ROOT`，请不要再写入其它项目的 SDK 路径。本仓库的脚本只在当前进程内设置环境变量，不会修改全局配置。

首次构建或 SDK 位置变化后，在仓库根目录运行：

```powershell
powershell -ExecutionPolicy Bypass -File tool\setup_local_sdk.ps1
```

脚本会检查 `.tools\f\bin\flutter.bat` 与 `.tools\a` 是否存在，把 `android\local.properties` 中的 `flutter.sdk`、`sdk.dir` 重写为本仓库 `.tools` 的路径（保留其它配置项），再在进程内把 `ANDROID_HOME`、`ANDROID_SDK_ROOT` 指向 `.tools\a`，把 `PUB_CACHE`、`GRADLE_USER_HOME` 指向 `.cache\pub`、`.cache\gradle`，并用项目内 Flutter 执行 `flutter pub get`。脚本可重复运行。

日常 Flutter 命令请使用仓库内的包装脚本，它在当前进程设置上述环境变量后把参数原样转发给 `.tools\f\bin\flutter.bat`：

```powershell
powershell -ExecutionPolicy Bypass -File tool\flutter.ps1 analyze
powershell -ExecutionPolicy Bypass -File tool\flutter.ps1 build apk --release
```

Gradle Wrapper 使用华为云镜像以适配当前网络环境。APK 输出到 `build\app\outputs\flutter-apk\app-release.apk`。Windows 桌面版可运行 `powershell -ExecutionPolicy Bypass -File tool\flutter.ps1 build windows`。

## 功能

- 首页地图默认显示中国，支持城市搜索、地图拖动和缩放，也会标出已记录城市。
- 城市记录可从设备选择照片与视频，复制到 APP 私有目录并在本地 SQLite 建立索引。
- 个人页保存 QQ 号并展示有记录的城市。QQ 号只存本机，不执行 QQ 登录。
- “导出到 QQ”把媒体副本写入系统相册的 `Pictures/同行/城市名`。之后在 QQ 空间「我的相册」新建或选择城市相册，选取导出媒体并确认上传。APP 只表示已导出，不会误报 QQ 已上传。
- 系统分享可把本地照片和视频交给 Android 分享面板。Windows 可导出到用户选择的目录。
- 删除旅行记录前会确认。删除时清理 APP 私有目录中的媒体，已导出系统相册的副本保留。

## 地图与本地数据

城市搜索包含常用国内旅行城市，也可手动在线搜索其他地点。在线补充搜索会把城市名称发送给 OpenStreetMap。地图瓦片由 OpenStreetMap 在线加载并显示来源标注，因此地图和在线搜索需要网络，旅行索引和媒体仍保存在本机。

卸载 APP 或清除应用数据会移除私有目录里的原始媒体和记录。QQ 空间上传由用户手动完成。APP 不创建多人共享或同步。
