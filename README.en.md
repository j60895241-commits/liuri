# Liuri (流日) — Bazi Daily Fortune for macOS

A native macOS app + desktop widget that turns **your own Bazi chart (Four Pillars)** into a daily fortune you can actually use: today at a glance, tomorrow preview, and a 7-day trend.

This is a personal, **fully offline** Chinese astrology (Bazi / 八字 / 四柱) fortune tool for macOS, built with SwiftUI + WidgetKit. Fill in your Four Pillars, day master, favorable elements, and luck cycles (大运); the engine computes day pillars with Julian-day astronomy, then generates daily/monthly/yearly fortune data for the next five years, including Ten Gods (十神), clashes/combinations (刑冲合害, 半合, 三合三会), and symbolic stars (天乙贵人 / 桃花 / 文昌 / 驿马).

## Why Liuri

- **Private by design** — no account, no network, nothing leaves your Mac.
- **Personalized** — driven by your own chart and favorable elements, not generic almanac rules.
- **5 years of data** — ~1850 daily entries plus monthly and yearly summaries.
- **Trend-first UI** — today hero, tomorrow preview, 7-day trend chart, and a tappable single-day detail view.
- **Daily notifications** — a local 09:00 notification with today’s pillar, level, score and use-god status plus tomorrow’s preview; it also warns when tomorrow is a caution, storage-moving or power day. Toggle in the footer (on by default) with the next reminder time.
- **Customizable** — scoring weights are plain Python and MIT-licensed; tune them to your own experience.
- **Native macOS** — SwiftUI app + WidgetKit widget (small / medium).

## Quick start

Requires macOS 14+, Xcode 15+, Python 3.

```bash
cp 数据/bazi_profile.example.json 数据/bazi_profile.json   # fill in your own pillars / elements
cd 数据 && python3 build_all.py && cd ..
cd app && ./scripts/build.sh && cd ..
ditto "输出/流日.app" "/Applications/流日.app" && open "/Applications/流日.app"
```

Then right-click the desktop → Edit Widgets → search “流日” to add the widget.

## Screenshots

![app](docs/screenshots/preview_app.png)

## Privacy

Everything runs offline: no account, no analytics, no network requests. The in-app “accurate / inaccurate”
feedback is stored only on your Mac at `~/Library/Application Support/Liuri/feedback.jsonl`; you can review
or export it from the “反馈记录…” menu item and remove it by toggling the same button again. It is never
uploaded and never committed to the repository. Daily notifications are generated from the same local
data and scheduled with the system `UserNotifications` framework for the next seven days; the toggle and
next-reminder time stay on your Mac, and nothing is uploaded.

## Keywords

bazi, four pillars, chinese astrology, daily fortune, fortune telling, lunar calendar, ganzhi, ten gods, luck cycle, macOS app, swiftui, widgetkit, desktop widget, offline, privacy, open source

## License

MIT
