# 在溧水 iOS 原生可安装包（Capacitor 工程，已准备）

路线：Capacitor 把同一份正式版界面打进原生 iOS App，可安装、可上 TestFlight/App Store，不是网页版。

## 已准备好
- `capacitor.config.ts`：Bundle ID `org.dpdns.zailishui.app`、应用名「在溧水」、刘海安全区 `contentInset: always`
- `package.json`：Capacitor 6 依赖与脚本
- `sync-web.sh`：同步正式版网页到 `www/`+原生壳+PWA，注入桥并校验版本/plist/JS
- `ios/App/App/Info.plist`：相机/相册/定位/麦克风/语音识别中文权限、后台 audio+voip
- `ios/App/App/ZlsSpeechCaptionsPlugin.swift`：系统 Speech 字幕桥（默认关闭，待真机验证）
- `www/ios-bridge.js`：原生/PWA 共用桥（字幕开关、更新走 TestFlight/App Store）
- `iOS-真机验证清单.md`：出包后逐项真机测
- `icon-source.webp`：应用图标源图（在溧水 logo，Xcode 里生成 1024 图标）

## 还差的（本环境做不了，如实标注）
最终 IPA / TestFlight 必须有：① 苹果开发者账号（年费 99 美元）② 一台 Mac + Xcode 签名构建。
本环境没有 Mac 和开发者账号，**没有产出可安装 IPA，不假装已产出**。

## 在 Mac 上的下一步（清单）
1. `npm install && bash sync-web.sh`（Xcode 工程已生成，勿重复 cap add）
2. 权限与后台模式已在 `ios/App/App/Info.plist`，无需再合并
3. Xcode 打开 `ios/App/App.xcworkspace`，Signing 选开发者团队，Bundle ID 与后台 App ID 一致
4. 图标：用 icon-source 生成 1024×1024 PNG 放进 AppIcon；启动屏用 logo 居中白底
5. 真机 Run 验证：登录、语音房上麦（麦克风权限）、键盘顶起、安全区
6. Product → Archive → Distribute → TestFlight，先内测再提交审核
7. 国内上架还需 ICP 备案号等材料，与安卓上架一起准备
