# iOS Android与鸿蒙适配差异

以接入相机为例，分别检查宿主入口、权限声明、运行时授权、插件实现及真机发布包。鸿蒙章节按 HarmonyOS NEXT 原生宿主整理；具体插件支持范围要结合项目采用的 Flutter 鸿蒙适配版本核对。

| 适配点 | iOS | Android | HarmonyOS NEXT |
| --- | --- | --- | --- |
| 宿主与页面 | UIViewController、FlutterViewController | Activity 或 Fragment | UIAbility、ArkUI 页面 |
| 权限声明入口 | Info.plist 用途说明 | AndroidManifest.xml | module.json5 的 requestPermissions |
| 插件实现 | Swift 或 Objective-C | Kotlin 或 Java | 核对是否提供兼容的 ohos 端实现 |
| 打包验证 | Xcode 归档、签名与 IPA | Gradle 构建、签名与 APK/AAB | DevEco Studio、Hvigor、签名与 HAP |
