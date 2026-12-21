# 在溧水 iOS 与安卓 1.0.77 功能对照表（2026-12-22）

基准：安卓 1.0.77/build 93。iOS 网页与安卓 APK 内网页同一份，差异只在原生桥与苹果平台能力。未做 iPhone 真机验证前不算定版。

| 功能 | iOS 现状 | 说明/限制 |
|---|---|---|
| 登录短信 | 一致 | 同网页同服务端；PWA 未加主屏幕时登录态可能被系统清，需重登 |
| 语音房上麦 | 前台一致（待真机） | WKWebView WebRTC + 腾讯 TURN 同路；切后台/锁屏麦克风被系统挂断 |
| 语音房字幕 | 已补原生 Speech 桥，默认关 | 系统 SFSpeechRecognizer zh-CN，`__zlsSetIosSpeech(true)` 开启；与 WebRTC 抢麦须真机验证后才默认开；看别人字幕正常 |
| 好友语音/视频 | 前台一致（待真机） | 后台/锁屏中断；不在前台接不到系统级来电，正式版需 CallKit+PushKit（开发者账号） |
| 聊天媒体 | 一致 | 发送/加密/离线缓存同网页 |
| 相机/相册/位置 | 基本一致 | 系统相机/PHPicker 多选/定位授权；相册非安卓应用内绿色发送层，HEIC 需真机抽测 |
| AI 助手文字/播报 | 一致 | 同接口同 TTS |
| AI 助手听话 | 同字幕桥，默认关 | 开启后走系统识别；关时如实降级打字 |
| 积分/邀请/反馈 | 一致 | 同 admin API；邀请链接 iPhone 落下载页，建议按 UA 分流到 /app/，正式版 Universal Links |
| 更新 | 已拦截 | 不下安卓 APK；原生版走 TestFlight/App Store（链接未开通占位），PWA 刷新更新 |
| 推送/保活 | 降级 | PWA 可加 Web Push（iOS 16.4+ 加主屏幕）；系统级推送/来电需 APNs+CallKit 开发者账号；Info.plist 已声明 audio+voip，正式提交前须补齐或删 voip 防审核拒 |
| 常用工具 | 一致 | 记工资/天气等同网页；蓝牙打印两边都缺（Web Bluetooth 不支持），iOS 正式版 CoreBluetooth 补 BLE，经典蓝牙 SPP 非 MFi 连不了 |
| 外卖/拼单 | 浏览一致，交易两边同断 | 发起/下单/付款先调 Ct 接口在安卓 1.0.77 本身大概率断，非 iOS 独有，须改 Supabase 直写优先 |

## 本次已修
- 来源域名对齐：Capacitor `server.hostname=app.zailishui.local, iosScheme=https`；PWA 构建替换判断为桥存在即本地 App 模式。修前 iOS 走错分支打 `./actions` 必 404、首页误报服务器未连上。
- 原生 Speech 字幕/AI 听话桥（Swift，默认关）、统一 JS 桥、PWA 同步最新网页+桥、更新拦截、权限与后台音频核对齐。

## 正式版才补得了（需 688 元/年开发者账号）
CallKit 系统来电、APNs 推送、Universal Links、TestFlight/App Store 分发。PWA 阶段如实降级，不假装可用。

## 待父级/真机
- PWA 重新部署：连 `pwa/ios-bridge.js` 一起上传并加 Worker 白名单（旧部署缺桥文件且会下 APK）。
- GitHub Actions 云构建验证 Swift 编译；真机按《iOS-真机验证清单.md》逐项测，字幕抢麦验证通过前保持默认关。
