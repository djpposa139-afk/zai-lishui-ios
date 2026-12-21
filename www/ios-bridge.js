// 在溧水 iOS 桥（Capacitor 原生壳与 PWA 共用同一份，与安卓 ZaiLishuiNative 同名同步接口）
//
// - 原生壳：Capacitor 注入 window.Capacitor，本地插件 ZlsSpeechCaptions
//   （ios/App/App/ZlsSpeechCaptionsPlugin.swift，系统 Speech 框架）。
// - PWA / Safari：无 Capacitor，全部如实降级，不假装可用。
// - 字幕默认关闭、不抢麦：只有 localStorage zls-ios-speech=1（真机验证开关，
//   window.__zlsSetIosSpeech(true) 可开）且原生插件存在时，startCaptions /
//   startAiCaptions 才真正调原生；否则返回 false，网页按原逻辑提示降级。
// - 更新：iOS 禁止自更新，绝不下安卓 APK。拦截网页更新弹窗，改为提示走
//   TestFlight / App Store（链接未配置时如实说暂未开放）；PWA 提示刷新。
//   startUpdateDownload 恒返回 true 阻止网页回退下载 APK。
// - 相机/相册/定位：不拦截网页 input capture / accept 与 navigator.geolocation，
//   WKWebView/Safari 走系统选择器（PHPicker 多选）与系统授权弹窗，权限文案在
//   Info.plist（原生）/ Safari 站点权限（PWA）。桥只补 openSettings 跳系统设置。
(function () {
  "use strict";
  var APP_VERSION = "1.0.77";
  var APP_BUILD = 94;
  // 上架/内测链接开通后填这里（TestFlight 优先）；空 = 如实提示暂未开放，不给假链接
  var TESTFLIGHT_URL = "";
  var APP_STORE_URL = "";

  function cap() { return window.Capacitor || null; }
  function isNative() {
    var c = cap();
    try { return !!(c && c.isNativePlatform && c.isNativePlatform()); } catch (e) { return false; }
  }
  function speechPlugin() {
    var c = cap();
    return (c && c.Plugins && c.Plugins.ZlsSpeechCaptions) || null;
  }
  function speechEnabled() {
    if (window.__zlsIosSpeechEnabled === true) return true;
    try { return localStorage.getItem("zls-ios-speech") === "1"; } catch (e) { return false; }
  }
  window.__zlsSetIosSpeech = function (on) {
    try { localStorage.setItem("zls-ios-speech", on ? "1" : "0"); } catch (e) {}
    if (!on) stopNative();
    return speechEnabled();
  };

  var listenersBound = false;
  var runningMode = "";
  function bindListeners(plugin) {
    if (listenersBound || !plugin.addListener) return;
    listenersBound = true;
    plugin.addListener("caption", function (ev) {
      if (!ev || !ev.text) return;
      if (ev.mode === "ai") {
        if (window.__zlsAiCaption) window.__zlsAiCaption(ev.text, !!ev.isFinal);
      } else if (window.__zailishuiCaption) {
        window.__zailishuiCaption(ev.text, !!ev.isFinal);
      }
    });
    plugin.addListener("captionError", function (ev) {
      runningMode = "";
      if (ev && ev.mode !== "ai" && window.__zlsCaptionError) {
        window.__zlsCaptionError(ev.code || 5);
      }
    });
    plugin.addListener("captionStatus", function (ev) {
      if (ev && ev.mode !== "ai" && window.__zlsCaptionStatus) {
        window.__zlsCaptionStatus(ev.status || "listening");
      }
    });
  }
  function startNative(mode, plain) {
    if (!speechEnabled()) return false;
    var plugin = speechPlugin();
    if (!plugin) return false;
    bindListeners(plugin);
    runningMode = mode;
    try {
      var p = plugin.start({ mode: mode, plain: !!plain });
      if (p && p.catch) p.catch(function () {
        runningMode = "";
        if (mode !== "ai" && window.__zlsCaptionError) window.__zlsCaptionError(9);
      });
    } catch (e) { runningMode = ""; return false; }
    return true;
  }
  function stopNative(mode) {
    if (mode && runningMode && runningMode !== mode) return;
    runningMode = "";
    var plugin = speechPlugin();
    if (plugin && plugin.stop) { try { plugin.stop(); } catch (e) {} }
  }

  function updateUrl() { return TESTFLIGHT_URL || APP_STORE_URL || ""; }
  function showUpdatePrompt(info) {
    var ver = (info && info.version) || "";
    var old = document.getElementById("zls-ios-update");
    if (old) old.remove();
    var wrap = document.createElement("div");
    wrap.id = "zls-ios-update";
    wrap.style.cssText = "position:fixed;inset:0;z-index:2147483000;background:rgba(0,0,0,.45);" +
      "display:flex;align-items:center;justify-content:center;padding:24px;box-sizing:border-box";
    var card = document.createElement("div");
    card.style.cssText = "background:#fff;color:#1a1a1a;border-radius:16px;padding:22px;" +
      "max-width:340px;width:100%;box-sizing:border-box;font-family:-apple-system,sans-serif";
    var title = document.createElement("div");
    title.textContent = "有新版本" + (ver ? " " + ver : "");
    title.style.cssText = "font-size:18px;font-weight:600;margin-bottom:10px";
    var body = document.createElement("div");
    body.style.cssText = "font-size:15px;line-height:1.6;color:#444;margin-bottom:18px";
    var btn = document.createElement("button");
    btn.style.cssText = "width:100%;padding:13px;border:0;border-radius:12px;background:#07c160;" +
      "color:#fff;font-size:16px;margin-bottom:10px";
    var cancel = document.createElement("button");
    cancel.textContent = "知道了";
    cancel.style.cssText = "width:100%;padding:13px;border:0;border-radius:12px;background:#f2f2f2;" +
      "color:#1a1a1a;font-size:16px";
    cancel.onclick = function () { wrap.remove(); };
    if (!isNative()) {
      body.textContent = "网页版不用下载安装包，刷新一下就是最新版。";
      btn.textContent = "立即刷新";
      btn.onclick = function () { location.reload(); };
    } else if (updateUrl()) {
      body.textContent = "苹果版请通过" + (TESTFLIGHT_URL ? " TestFlight " : " App Store ") +
        "更新，不用下载安装包。";
      btn.textContent = TESTFLIGHT_URL ? "去 TestFlight 更新" : "去 App Store 更新";
      btn.onclick = function () { window.open(updateUrl(), "_blank"); wrap.remove(); };
    } else {
      body.textContent = "苹果版更新请通过 TestFlight 或 App Store，暂未开放下载，" +
        "当前版本可以继续正常使用。";
      btn.style.display = "none";
    }
    card.appendChild(title); card.appendChild(body);
    card.appendChild(btn); card.appendChild(cancel);
    wrap.appendChild(card);
    (document.body || document.documentElement).appendChild(wrap);
  }
  try {
    var realOpenUpdate = null;
    Object.defineProperty(window, "__zlsOpenUpdate", {
      configurable: true,
      enumerable: true,
      get: function () {
        return function (info) { showUpdatePrompt(info || {}); };
      },
      set: function (fn) { realOpenUpdate = fn; }
    });
    window.__zlsIosRealOpenUpdate = function () { return realOpenUpdate; };
  } catch (e) {}

  window.ZaiLishuiNative = window.ZaiLishuiNative || {
    getAppVersion: function () { return APP_VERSION; },
    getAppBuild: function () { return APP_BUILD; },
    openUrl: function (u) {
      if (/^https:\/\//.test(String(u || ""))) { window.open(u, "_blank"); return true; }
      return false;
    },
    startUpdateDownload: function () {
      showUpdatePrompt({});
      if (window.__zlsUpdateProgress) {
        window.__zlsUpdateProgress(0, 0, 0, "error",
          isNative() ? "苹果版请通过TestFlight或App Store更新" : "网页版刷新即可更新", "ios");
      }
      return true;
    },
    cancelUpdateDownload: function () {},
    clearMediaCache: function () {
      if (window.caches) {
        caches.keys().then(function (ks) {
          ks.forEach(function (k) { caches.delete(k); });
        }).catch(function () {});
      }
      return "已清理网页缓存";
    },
    getMediaCacheStats: function () { return "{}"; },
    startCaptions: function () { return startNative("room", false); },
    startCaptionsPlain: function () { return startNative("room", true); },
    stopCaptions: function () { stopNative("room"); },
    startAiCaptions: function () { return startNative("ai", false); },
    stopAiCaptions: function () { stopNative("ai"); },
    getKeepAliveStatus: function () {
      return JSON.stringify({
        brand: "Apple", manufacturer: "Apple", model: "iPhone",
        notificationGranted: true, batteryUnrestricted: true
      });
    },
    openSettings: function () {
      var plugin = speechPlugin();
      if (isNative() && plugin && plugin.openAppSettings) {
        try { plugin.openAppSettings(); return true; } catch (e) { return false; }
      }
      return false;
    },
    getPlatformInfo: function () {
      return JSON.stringify({
        platform: isNative() ? "ios-native" : "ios-pwa",
        version: APP_VERSION, build: APP_BUILD,
        speechEnabled: speechEnabled(),
        speechPlugin: !!speechPlugin(),
        updateUrlConfigured: !!updateUrl()
      });
    }
  };
})();
