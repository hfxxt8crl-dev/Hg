#!/bin/bash
set -euo pipefail

# Fetch a pinned, prebuilt CPython iOS XCFramework from BeeWare.
# No arbitrary package code is downloaded at app runtime.
TAG="3.13-b20"
REPO="beeware/Python-Apple-support"
DEST="Vendor/Python"
mkdir -p "$DEST"

python3 - "$TAG" "$REPO" "$DEST" <<'PY'
import json, os, pathlib, shutil, subprocess, sys, tarfile, tempfile, urllib.request

tag, repo, destination = sys.argv[1:]
api = f"https://api.github.com/repos/{repo}/releases/tags/{tag}"
request = urllib.request.Request(api, headers={"Accept": "application/vnd.github+json", "User-Agent": "Dolphy-iOS-build"})
with urllib.request.urlopen(request, timeout=60) as response:
    release = json.load(response)
assets = release.get("assets", [])
choices = [a for a in assets if "ios" in a["name"].lower() and (a["name"].endswith(".tar.gz") or a["name"].endswith(".tgz"))]
if len(choices) != 1:
    names = ", ".join(a["name"] for a in assets)
    raise SystemExit(f"Expected exactly one iOS support archive in {tag}; found {len(choices)}. Release assets: {names}")
asset = choices[0]
archive = pathlib.Path(tempfile.gettempdir()) / asset["name"]
req = urllib.request.Request(asset["browser_download_url"], headers={"User-Agent": "Dolphy-iOS-build"})
with urllib.request.urlopen(req, timeout=180) as response, archive.open("wb") as output:
    shutil.copyfileobj(response, output)
root = pathlib.Path(tempfile.mkdtemp(prefix="dolphy-python-"))
with tarfile.open(archive, "r:gz") as bundle:
    bundle.extractall(root, filter="data")
frameworks = list(root.rglob("Python.xcframework"))
if len(frameworks) != 1:
    raise SystemExit(f"Expected one Python.xcframework; found {len(frameworks)}")
shutil.rmtree(destination, ignore_errors=True)
pathlib.Path(destination).mkdir(parents=True, exist_ok=True)
shutil.copytree(frameworks[0], pathlib.Path(destination) / "Python.xcframework")
print(f"Installed CPython framework from {asset['name']}")
PY
