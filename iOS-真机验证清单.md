# 在溧水 iOS 真机验证清单（1.0.77 / build 93，与安卓一致）

本机 Linux 无 Xcode，以下均**未编译、未真机验证**，云构建（GitHub Actions
macOS）或 Mac + Xcode 出包后按此清单逐项测。字幕默认关闭，不开开关不抢麦。

## 字幕桥（系统 Speech，ZlsSpeechCaptionsPlugin.swift）
开启方法：真机调试控制台执行 `__zlsSetIosSpeech(true)` 后重进语音房；
关闭：`__zlsSetIosSpeech(false)`。确认稳定前不要默认打开。
- [ ] 云构建编译通过（插件注册：ZlsMainViewController + storyboard customModule=App）
- [ ] 语音房上麦说话：对方听得到声音（WebRTC 不被打断）且公屏出实时字幕
      —— 最大不确定点：WKWebView getUserMedia 与 AVAudioEngine tap 同占输入
- [ ] 停顿约 1.5 秒字幕落句；连说超过 1 分钟字幕不断（50 秒任务轮换）
- [ ] 下麦/退房后字幕停、麦克风指示消失；AI 语音对话字幕（__zlsAiCaption）可用
- [ ] 首次开启弹麦克风+语音识别权限，文案中文；拒绝后提示不影响说话
- [ ] 切后台/锁屏/来电中断：通话与字幕行为如实记录，回前台能恢复
- [ ] 蓝牙耳机、听筒/扬声器切换时字幕与声音不崩
- [ ] 字幕关（默认）时进房上麦：无权限弹窗、无抢麦、只有降级提示

## 相机 / 相册 / 定位（系统选择器与授权，桥不拦截）
- [ ] 拍照发动态、拍视频：input capture 调起系统相机，权限文案中文
- [ ] 相册多选发图、换头像/房间背景：PHPicker 多选正常，HEIC 能上传
- [ ] 发送位置：定位授权弹窗中文，地图定位与附近列表正常
- [ ] 拒绝权限后：网页提示清楚，openSettings 能跳系统设置（原生壳）

## 后台音频 / 通话
- [ ] Info.plist UIBackgroundModes = audio + voip（已核对）
- [ ] 语音房/通话切后台、锁屏：声音是否保持（WKWebView 可能被系统挂麦，如实记录）
- [ ] 上架审核注意：voip 后台模式无 PushKit 来电推送时可能被问用途，备好说明

## 更新提示
- [ ] 有新版时弹「苹果版请通过 TestFlight 或 App Store 更新」，绝不下安卓 APK
- [ ] TestFlight/App Store 链接开通后填 www/ios-bridge.js 的
      TESTFLIGHT_URL / APP_STORE_URL，再跑 sync-web.sh
- [ ] PWA 有新版提示刷新，刷新后是最新网页（SW 缓存名含桥哈希自动更新）

## PWA
- [ ] pwa/ 已同步 1.0.77 网页 + ios-bridge.js，部署 /app/ 时需连
      ios-bridge.js 一起上传并加 Worker 白名单（见 IOS-路线-2026-12-22.md）
- [ ] Safari 添加到主屏幕全屏打开；相机/相册/定位走 Safari 站点权限
