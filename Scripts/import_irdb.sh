#!/bin/sh
# 把 Android 工程里的 Flipper-IRDB 资源复制成 iOS bundle 资源
set -e
SRC="${1:-../dfsrc/df-App/app/src/main/assets/Flipper-IRDB-main}"
DST="$(dirname "$0")/../Dolphy/Resources/IRDB"
[ -d "$SRC" ] || { echo "找不到 IRDB 源目录: $SRC"; exit 2; }
mkdir -p "$DST"
rsync -a --delete "$SRC"/ "$DST"/
echo "[+] IRDB 已同步: $(find "$DST" -name '*.ir' | wc -l) 个 .ir 文件"
