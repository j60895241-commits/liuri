# 流日 Liuri · 八字日运 macOS App（四柱 / 流日 / 十神 / 大运）

把**你自己的八字**做成一个常驻桌面的 macOS App + 小组件：**像看天气预报一样看自己的运势**——今天一眼、明天预览、未来一周走势，再往下是流月、流年。
填入**四柱**（年柱/月柱/日柱/时柱）、**日主**、**用神/喜神/忌神/仇神**、**大运**，本机用儒略日严格排盘，生成未来 5 年（约 1850 天）的**流日**数据；支持**十神**、**刑冲合害**、**半合**、**三合三会**、**天乙贵人/桃花/文昌/驿马**等神煞，以及**流年 / 流月**。

> **完全离线 · 无账号 · 不上传任何数据**，命盘只在你自己的电脑上。

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Platform: macOS 14+](https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey)
[![Release](https://img.shields.io/github/v/release/j60895241-commits/liuri)](https://github.com/j60895241-commits/liuri/releases)

## 截图

| App 首页 | 反馈记录 | 小组件（小 / 中） | 单日详情 |
|---|---|---|---|
| ![app](docs/screenshots/preview_app.png) | ![feedback](docs/screenshots/preview_feedback_sheet.png) | ![small](docs/screenshots/preview_small.png) ![medium](docs/screenshots/preview_medium.png) | ![detail](docs/screenshots/preview_detail_sheet.png) |

## 为什么用它（和常见「八字排盘 / 算命 App」的区别）

| | 流日 Liuri | 在线算命 / 排盘网站 | 通用黄历 App |
|---|---|---|---|
| **隐私** | 完全离线、无账号、不上传 | 数据要上云 | 部分要登录 |
| **个人化** | 按你自己的四柱、喜忌、大运算 | 通用模板 | 看通用宜忌 |
| **时间跨度** | 未来 5 年逐日 + 月运 + 年运 | 单次查询 | 当天 |
| **可视化** | 7 天走势、明日预览、单日详情 | 文字堆砌 | 日历格子 |
| **可调** | 评分权重开源可改，可按体感校准 | 黑盒 | 不可调 |
| **形态** | 原生 macOS App + 桌面小组件 | 网页 | 网页/小程序 |
| **开源** | MIT，随便改、可自建 | 闭源 | 闭源 |

## 它能算什么

- **流日**：未来约 1850 天，每天一支日柱，含十神、日支藏干及其十神、与原局的刑冲合害 / 半合 / 三合三会、评分与四维解读；
- **流月**：按节气分月（约 61 个月），每月干支、均分、发力日 / 避坑日与月运总结；
- **流年**：6 个流年（含大运交接），每年干支、大运、均分、大吉 / 避坑天数与年运总结；
- **原局**：四柱、日主、用神 / 喜神 / 忌神 / 仇神、大运与交运日，全部来自配置文件，换人即换盘；
- **用神分层与用神状态**：评分按「用神 > 喜神 > 忌神 > 仇神」四层加权，首页与单日详情标注当天的「用神到位 / 用神受制 / 用神平」；
- **用神自动取用**：配置里不写 `use_god` 时，按「调候优先 + 扶抑校验」自动推荐，并把 `use_god_source`（auto / manual）写进生成数据元信息；
- **神煞**：天乙贵人、桃花、文昌、驿马按日主 / 年支 / 日支动态判断；
- **大运流年联动**：流年干、流年支、大运参与每日评分与文案。

具体功能：

- **今日**：干支、十神、评级、分数（1–5）、四维解读（事业 / 财运 / 健康 / 感情）、当日建议；
- **明日预览**：明天的干支、评级、分数和一条最该注意的提醒；
- **未来 7 天走势**：折线图 + 逐日条目，一眼看出哪几天走高、哪几天走低；
- **单日详情**：点任意一天回看——十神、四维全文、所属流月/流年；
- **本月 / 本年概况**：月运、年运均分、发力日/避坑日、大运与流年；
- **准 / 不准反馈**：今日卡片底部一键记录体感，本机 JSONL 存储，菜单「反馈记录…」查看最近 30 条并导出；
- **每日通知**：每天本地 09:00 推送今日干支 / 评级 / 分数 / 用神状态与明日预告；明日是避坑日 / 库动日 / 发力日时加一行特别提醒；页脚开关默认开，并显示下一次提醒时间（见 [NOTIFY.md](docs/NOTIFY.md)）；
- **桌面小组件**：小号（今日）、中号（一周走势）；
- **按本机时间自动换日**（跨 00:00、改系统时间、换时区都会刷新）。

## 快速开始

需要 macOS 14+、Xcode 15+、Python 3。

```bash
# 1. 用自己的命盘
cp 数据/bazi_profile.example.json 数据/bazi_profile.json
#    编辑 数据/bazi_profile.json：四柱、日主、喜/忌、大运（文件内有说明）

# 2. 生成五年流日数据
cd 数据 && python3 build_all.py && cd ..

# 3. 构建 App（产物：输出/流日.app）
cd app && ./scripts/build.sh && cd ..

# 4. 安装
ditto "输出/流日.app" "/Applications/流日.app"
open "/Applications/流日.app"
```

添加桌面小组件：右键桌面 →「编辑小组件」→ 搜索「流日」→ 拖小号或中号到桌面。

> 想先看效果？[Release 页面](https://github.com/j60895241-commits/liuri/releases) 有一个用**示例命盘**构建的 demo App，下载解压、右键打开即可。
> 示例命盘：1995-11-15 申时（乙亥 丁亥 庚戌 甲申，庚金），四柱经独立排盘核对。节气按日级近似，交节当天前后可能差一天。

## 目录结构

```
数据/
  bazi_profile.example.json  命盘配置示例
  bazi_profile.py            配置加载 + 十神/喜忌推导
  fortune_engine.py          排盘与评分引擎（儒略日、节气、十神、刑冲合害、半合、神煞）
  fortune_text.py            日/月/年文案（四维）
  build_all.py               一键生成 daily/monthly/yearly JSON
app/
  DailyFortune.xcodeproj     SwiftUI App + WidgetKit Extension
  DailyFortune/              今日 / 明日预览 / 7 天走势 / 四维 / 本月 / 本年 / 单日详情
  DailyFortuneWidget/        小号 & 中号小组件
  scripts/build.sh           一键构建（数据、图标、xcodebuild、预览）
docs/
  ENGINE.md                  引擎说明（流日/流月/流年）
  SCORING.md                 评分口径与权重
  FEEDBACK.md                准 / 不准反馈的存储、导出与校准方式
  NOTIFY.md                  每日通知的权限、调度、内容与重要日规则
  PROMPT.md                  交给 AI 复刻同款插件的提示词
```

## 自定义

- **换命盘**：只改 `数据/bazi_profile.json`，重跑 `build_all.py`；
- **换权重**：`数据/fortune_engine.py` 里的基数/加减，或对照 `docs/SCORING.md`；
- **换皮肤**：颜色集中在 `app/Shared/FortuneTheme.swift`；
- **用 AI 复刻**：`docs/PROMPT.md` 是一份可直接丢给 Cursor / Claude Code / Codex 的提示词。

## 隐私

- 不联网、不收集、不上报；
- App 内的「准 / 不准」反馈只写入本机 `~/Library/Application Support/Liuri/feedback.jsonl`，可在菜单「反馈记录…」查看、导出或再点一次取消，不会上传，也不会进入仓库；
- 每日通知只用本机流日数据在系统 `UserNotifications` 中预排未来 7 天，开关与下一次提醒时间存在本机，不联网、不上传；是否授权由 macOS 系统设置决定；
- 四柱等命理参数只存在于 `数据/bazi_profile.json`（已在 `.gitignore`），不会被提交；
- 分发构建产物时不要把 `数据/` 或 App 内的资源 JSON 一起发出去。

## FAQ

**Q：和「黄历 / 老黄历」有什么区别？**
A：黄历给的是通用宜忌；流日按**你自己的四柱与喜忌**算个人化的流日、流月、流年。

**Q：需要联网或注册吗？**
A：不需要，完全离线，没有账号系统。

**Q：支持哪些命盘？**
A：任意四柱——引擎不写死命盘，读配置推导十神、刑冲合害与喜忌。

**Q：能改成菜单栏常驻吗？**
A：可以，SwiftUI 的 `MenuBarExtra` 即可，欢迎 PR。

## 关键词

八字 / 四柱 / 排盘 / 日运 / 流日 / 运势 / 命理 / 干支 / 天干地支 / 十神 / 大运 / 流年 / 流月 / 喜用神 / 黄历 / 神煞 / 桃花 / 天乙贵人 / macOS / SwiftUI / 桌面小组件 / 离线 / 隐私 / 开源

📖 English: [README.en.md](README.en.md)

## License

[MIT](LICENSE)
