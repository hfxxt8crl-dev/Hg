#!/bin/sh
# 一键建仓库并推送到 GitHub (需要已登录 gh)
set -e
NAME="${1:-dolphy-ios}"
cd "$(dirname "$0")/.."
[ -d .git ] || git init -q
git add -A
git -c user.name="Dolphy Bot" -c user.email="bot@dolphy.local" commit -qm "Dolphy iOS port 2.8 (full)" || true
gh repo create "$NAME" --private --source=. --remote=origin --push
echo "[+] 已推送. 打开 Actions 页面即可看到 iOS Build 工作流"
