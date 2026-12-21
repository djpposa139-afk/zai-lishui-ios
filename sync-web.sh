#!/bin/bash
# 同步正式版网页到 iOS 工程 + PWA：优先用安卓 APK 内 assets/index.html（与线上同版），
# 无 APK 时回退 ts-spaces 构建目录。同步后 cap sync、注入 iOS 桥、生成 PWA、本地校验。
# 注意：只同步网页，不发布安卓新版；版本号以 package.json 为准，须与安卓一致。
set -e
cd "$(dirname "$0")"
APK=$(ls -t "$HOME"/workspace/apk-build/zai-lishui-*.apk 2>/dev/null | head -1)
if [ -n "$APK" ]; then
  python3 - "$APK" <<'PY'
import zipfile,sys
z=zipfile.ZipFile(sys.argv[1])
open('www/index.html','wb').write(z.read('assets/index.html'))
print('已从 APK 同步网页:',sys.argv[1])
PY
else
  SRC="$HOME/workspace/ts-spaces/li-shui-gong-you/client/dist-cvm"
  cp -R "$SRC"/. www/
  echo "已同步 $SRC -> www/"
fi
npx cap sync ios
python3 - <<'PY'
import json, plistlib, re, shutil
# 1) 原生壳 public/index.html 注入桥
f='ios/App/App/public/index.html'; s=open(f,encoding='utf-8').read()
if 'ios-bridge.js' not in s:
    s=s.replace('</head>','<script src="ios-bridge.js"></script></head>',1)
    open(f,'w',encoding='utf-8').write(s)
print('iOS 桥已注入原生壳')
# 2) PWA 同步最新网页 + 同一份桥（不再用内嵌旧替身）
ver=json.load(open('package.json'))['version']
w=open('www/index.html',encoding='utf-8').read()
inject=('<link rel="manifest" href="manifest.webmanifest">'
 '<link rel="apple-touch-icon" href="icon-180.png">'
 '<script src="ios-bridge.js"></script>'
 '<script>if("serviceWorker" in navigator){window.addEventListener("load",function(){'
 'navigator.serviceWorker.register("sw.js").catch(function(){});});}</script>')
assert '</head>' in w
# PWA 来源判断对齐安卓：桥存在即本地App模式，避免走 ./actions 必404分支
w=w.replace('location.hostname==="app.zailishui.local"','(location.hostname==="app.zailishui.local"||!!window.ZaiLishuiNative)')
open('pwa/index.html','w',encoding='utf-8').write(w.replace('</head>',inject+'</head>',1))
shutil.copyfile('www/ios-bridge.js','pwa/ios-bridge.js')
sw=open('pwa/sw.js',encoding='utf-8').read()
import hashlib
bh=hashlib.md5(open('www/ios-bridge.js','rb').read()).hexdigest()[:8]
sw=re.sub(r'zls-pwa-[^"]+', 'zls-pwa-'+ver+'-'+bh, sw)
if 'ios-bridge.js' not in sw:
    sw=sw.replace('"icon-180.png"]','"icon-180.png","ios-bridge.js"]')
open('pwa/sw.js','w',encoding='utf-8').write(sw)
print('PWA 已同步网页+桥，缓存版本 zls-pwa-'+ver+'-'+bh)
# 3) 版本一致性：package.json / 桥 / Xcode 工程
bridge=open('www/ios-bridge.js',encoding='utf-8').read()
assert f'APP_VERSION = "{ver}"' in bridge, '桥版本号与 package.json 不一致'
pbx=open('ios/App/App.xcodeproj/project.pbxproj',encoding='utf-8').read()
assert f'MARKETING_VERSION = {ver};' in pbx, 'Xcode MARKETING_VERSION 不一致'
build=re.search(r'APP_BUILD = (\d+)',bridge).group(1)
assert f'CURRENT_PROJECT_VERSION = {build};' in pbx, 'Xcode build 号与桥不一致'
# 4) Info.plist 合法 + 权限/后台模式齐
d=plistlib.load(open('ios/App/App/Info.plist','rb'))
for k in ['NSCameraUsageDescription','NSPhotoLibraryUsageDescription',
          'NSPhotoLibraryAddUsageDescription','NSLocationWhenInUseUsageDescription',
          'NSMicrophoneUsageDescription','NSSpeechRecognitionUsageDescription']:
    assert d.get(k), 'Info.plist 缺 '+k
assert set(d.get('UIBackgroundModes',[]))>={'audio','voip'}, 'UIBackgroundModes 缺 audio/voip'
print(f'校验通过：版本 {ver} build {build}，Info.plist 权限与后台模式齐')
PY
node --check www/ios-bridge.js && node --check pwa/ios-bridge.js && echo "JS 语法校验通过"
