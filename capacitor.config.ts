import type { CapacitorConfig } from "@capacitor/cli";
// 在溧水 iOS 原生可安装包（Capacitor）。Bundle ID 上架前在苹果开发者后台注册同名 App ID。
// 本地原生插件 ZlsSpeechCaptions（系统 Speech 字幕桥）在 ios/App/App/ 下，
// 由 ZlsMainViewController 注册，不走 npm 插件、不花钱。
// 相机/相册/定位/麦克风/语音识别权限文案与后台 audio/voip 在 Info.plist。
const config: CapacitorConfig = {
  appId: "org.dpdns.zailishui.app",
  appName: "在溧水",
  webDir: "www",
  backgroundColor: "#ffffff",
  // 来源域名与安卓壳一致，网页据此走本地App数据分支（Supabase直连），勿改
  server: { hostname: "app.zailishui.local", iosScheme: "https" },
  ios: { contentInset: "always", allowsLinkPreview: false },
};
export default config;
