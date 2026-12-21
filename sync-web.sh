#!/bin/bash
# 同步正式版网页到 iOS 工程：优先用安卓 APK 内 assets/index.html（与线上同版），
# 无 APK 时回退 ts-spaces 构建目录。同步后 cap sync 并注入 iOS 桥脚本标签。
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
f='ios/App/App/public/index.html'; s=open(f,encoding='utf-8').read()
if 'ios-bridge.js' not in s:
    s=s.replace('</head>','<script src="ios-bridge.js"></script></head>',1)
    open(f,'w',encoding='utf-8').write(s)
print('iOS 桥已注入')
PY
