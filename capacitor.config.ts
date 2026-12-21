import type { CapacitorConfig } from "@capacitor/cli";
// 在溧水 iOS 原生可安装包（Capacitor）。Bundle ID 上架前在苹果开发者后台注册同名 App ID。
const config: CapacitorConfig = {
  appId: "org.dpdns.zailishui.app",
  appName: "在溧水",
  webDir: "www",
  ios: { contentInset: "always", allowsLinkPreview: false },
};
export default config;
