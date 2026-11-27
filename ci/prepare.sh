#!/usr/bin/env bash
# iOSForge prepare_script：构建前自动 xcodegen，确保 .xcodeproj 始终
# 引用最新 source（含 App 图标 Assets.xcassets）。
# iOSForge 不用 project.yml、不跑 xcodegen——这一步补上。
set -euo pipefail

# 定位源码目录（含 project.yml 的目录）。
# iOSForge 约定源码在 sources/<项目名>/，本工程 project.yml 即在其根。
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${IOSFORGE_PROJECT_DIR:-$SCRIPT_DIR/../sources/MotionTrack}"

if [ ! -f "$PROJECT_DIR/project.yml" ]; then
  echo "error: 在 $PROJECT_DIR 找不到 project.yml，请确认源码目录结构" >&2
  exit 1
fi

cd "$PROJECT_DIR"
echo "prepare: 在 $PROJECT_DIR 准备工程 ..."

# 确保 xcodegen 可用（GitHub macOS runner 默认未预装，联网安装）
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "prepare: xcodegen 未安装，尝试安装 ..."
  if command -v brew >/dev/null 2>&1; then
    brew install xcodegen
  elif command -v npm >/dev/null 2>&1; then
    npm install -g xcodegen
  else
    echo "error: 找不到 brew 或 npm，无法安装 xcodegen" >&2
    exit 1
  fi
fi

echo "prepare: 运行 xcodegen generate ..."
xcodegen generate
echo "prepare: 完成，已生成工程（project.yml 的 name = MotionTrack → MotionTrack.xcodeproj）"
