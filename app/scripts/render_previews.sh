#!/bin/bash
# 编译无头预览工具，渲染 small / medium / app 预览到 输出/预览/。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TOOL_DIR="${LIURI_DERIVED:-${TMPDIR:-/tmp}/liuri-xcodebuild}/preview_tool"
TOOL="$TOOL_DIR/render_preview"

mkdir -p "$TOOL_DIR"

xcrun swiftc -O -parse-as-library \
    "$APP_DIR/Shared/FortuneModels.swift" \
    "$APP_DIR/Shared/FortuneTheme.swift" \
    "$APP_DIR/Shared/FortuneScale.swift" \
    "$APP_DIR/DailyFortune/DailyFortuneAppData.swift" \
    "$APP_DIR/DailyFortune/ContentView.swift" \
    "$APP_DIR/DailyFortune/DayDetailView.swift" \
    "$APP_DIR/DailyFortune/FeedbackStore.swift" \
    "$APP_DIR/DailyFortune/FeedbackViews.swift" \
    "$APP_DIR/DailyFortune/NotificationScheduler.swift" \
    "$APP_DIR/DailyFortuneWidget/WidgetViews.swift" \
    "$APP_DIR/Tools/RenderPreview/main.swift" \
    -o "$TOOL"

cd "$APP_DIR"
"$TOOL"
