// 在溧水 iOS 原生壳桥：与安卓 ZaiLishuiNative 同名同步接口。
// 真做：版本/开链接/清网页缓存。降级如实：iOS 禁止自更新（拦截安卓APK下载回退，
// 提示走TestFlight/App Store）；离线字幕暂无（原生Speech框架待真机验证抢麦共存）；
// 相册不定义走系统选择器（PHPicker微信式多选）；保活返回Apple语义抑制安卓引导弹窗。
window.ZaiLishuiNative = window.ZaiLishuiNative || {
  getAppVersion: function () { return "1.0.77"; },
  openUrl: function (u) { if (/^https:\/\//.test(u)) { window.open(u, "_blank"); return true; } return false; },
  startUpdateDownload: function () {
    if (window.__zlsUpdateProgress) window.__zlsUpdateProgress(0, 0, 0, "error", "苹果版请通过TestFlight或App Store更新", "ios");
    return true;
  },
  cancelUpdateDownload: function () {},
  clearMediaCache: function () {
    if (window.caches) { caches.keys().then(function (ks) { ks.forEach(function (k) { caches.delete(k); }); }); }
    return "已清理网页缓存";
  },
  getMediaCacheStats: function () { return "{}"; },
  startCaptions: function () { return false; },
  startCaptionsPlain: function () { return false; },
  stopCaptions: function () {},
  startAiCaptions: function () { return false; },
  stopAiCaptions: function () {},
  getKeepAliveStatus: function () {
    return JSON.stringify({ brand: "Apple", manufacturer: "Apple", model: "iPhone", notificationGranted: true, batteryUnrestricted: true });
  },
  openSettings: function () { return false; }
};
