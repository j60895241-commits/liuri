#!/bin/bash
# 构建「流日」容器 App + WidgetKit Extension，并输出到仓库根目录的 输出/。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT="$(cd "$APP_DIR/.." && pwd)"
OUT_DIR="$ROOT/输出"
APP_NAME="流日.app"
DERIVED="${LIURI_DERIVED:-${TMPDIR:-/tmp}/liuri-xcodebuild}"
export LIURI_DERIVED="$DERIVED"
PRODUCT="$DERIVED/Build/Products/Release/DailyFortune.app"
ICON_DIR="$APP_DIR/DailyFortune/Assets.xcassets/AppIcon.appiconset"

echo "==> 生成精简数据"
python3 "$APP_DIR/scripts/build_data.py"

echo "==> 生成 App 图标"
swift "$APP_DIR/scripts/make_icon.swift" "$ICON_DIR/icon_1024.png"
sips -z 1024 1024 "$ICON_DIR/icon_1024.png" --out "$ICON_DIR/icon_1024.png" >/dev/null
for pair in "16 icon_16_1x" "32 icon_16_2x" "32 icon_32_1x" "64 icon_32_2x" \
            "128 icon_128_1x" "256 icon_128_2x" "256 icon_256_1x" "512 icon_256_2x" \
            "512 icon_512_1x"; do
    set -- $pair
    sips -z "$1" "$1" "$ICON_DIR/icon_1024.png" --out "$ICON_DIR/$2.png" >/dev/null
done

echo "==> xcodebuild Release (ad-hoc)"
xcodebuild \
    -project "$APP_DIR/DailyFortune.xcodeproj" \
    -scheme DailyFortune \
    -configuration Release \
    -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=YES \
    CODE_SIGNING_ALLOWED=YES \
    build

if [[ ! -d "$PRODUCT" ]]; then
    echo "构建产物不存在: $PRODUCT" >&2
    exit 1
fi

case "$OUT_DIR" in
    */输出) ;;
    *) echo "输出目录异常: $OUT_DIR" >&2; exit 1 ;;
esac
mkdir -p "$OUT_DIR"
rm -rf "$OUT_DIR/$APP_NAME"
ditto "$PRODUCT" "$OUT_DIR/$APP_NAME"

echo "==> 校验签名"
codesign --verify --deep --strict --verbose=2 "$OUT_DIR/$APP_NAME"

echo "==> 无头自检"
"$OUT_DIR/$APP_NAME/Contents/MacOS/DailyFortune" --selftest

echo "==> 通知自检"
"$OUT_DIR/$APP_NAME/Contents/MacOS/DailyFortune" --notify-selftest

echo "==> 渲染预览"
"$SCRIPT_DIR/render_previews.sh"

echo
echo "构建完成: $OUT_DIR/$APP_NAME"
du -sh "$OUT_DIR/$APP_NAME"
