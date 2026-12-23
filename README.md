# 同行 · 旅行记录

一个以本地保存为主的中国旅行记录 APP。首版面向 Android，可扩展 Windows 桌面版。项目不运行自有服务端。

## 构建

Flutter SDK 和 Android SDK 位于 `.tools/f` 与 `.tools/a`。Gradle 与 Dart 依赖缓存位于 `.cache/gradle` 与 `.cache/pub`，构建材料留在当前项目目录。

在 PowerShell 中执行以下构建命令：

```powershell
$env:ANDROID_HOME = "$PWD\.tools\a"
$env:ANDROID_SDK_ROOT = "$PWD\.tools\a"
$env:PUB_CACHE = "$PWD\.cache\pub"
$env:GRADLE_USER_HOME = "$PWD\.cache\gradle"
& .\.tools\f\bin\flutter.bat pub get
& .\.tools\f\bin\flutter.bat analyze
& .\.tools\f\bin\flutter.bat build apk --release
```

Gradle Wrapper 使用华为云镜像以适配当前网络环境。APK 输出到 `build\app\outputs\flutter-apk\app-release.apk`。Windows 桌面版可运行 `flutter build windows`。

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
