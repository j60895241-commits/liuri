# 流日 · 私人八字流日（macOS）

把**你自己的八字**做成一个常驻桌面的 macOS App + 小组件：每天一眼看到今天的运势，
还能提前看明天、扫一眼未来一周的走势；数据由本机生成，**完全离线**，不上传任何东西。

> 命理内容只是梳理思路的参考框架，不替代现实决策。
> 示例命盘：1995-11-15 申时（乙亥 丁亥 庚戌 甲申，庚金）。四柱经独立排盘核对，示例数据由引擎按该盘生成。节气按日级近似，交节当天前后可能差一天。


## 特点

- **按你的命盘算**：填入四柱、喜忌、大运，本机用儒略日严格计算日柱与节气，生成未来 5 年（约 1850 天）的流日数据；
- **四维解读**：事业 / 财运 / 健康 / 感情，每一维点明是「日干支 / 流月 / 流年」在起作用；
- **一眼看走势**：未来 7 天走势图 + 明日预览 + 单日详情（可回看任意一天）；
- **离线 & 私密**：所有数据只在本机，无网络请求；界面与分包里不出现你的四柱；
- **可调口径**：个人参数只来自 `数据/bazi_profile.json`；十神、调候、喜忌加减与神煞都由配置动态推导，权重可改 `数据/bazi_profile.py` 与 `docs/SCORING.md`；
- 原生 SwiftUI + WidgetKit，深色金融终端风。

## 截图

| App | 小组件（小 / 中） | 单日详情 |
|---|---|---|
| ![app](docs/screenshots/preview_app.png) | ![small](docs/screenshots/preview_small.png) ![medium](docs/screenshots/preview_medium.png) | ![detail](docs/screenshots/preview_detail_sheet.png) |

## 快速开始

需要 macOS 14+、Xcode 15+、Python 3。

```bash
# 1. 配置你自己的命盘
cp 数据/bazi_profile.example.json 数据/bazi_profile.json
#    编辑 数据/bazi_profile.json：四柱、日主、喜/忌、大运（fields 见文件内说明）

# 2. 生成五年数据（默认今天起约 5 年）
cd 数据 && python3 build_all.py && cd ..
#    可选：LIURI_START=2026-12-05 LIURI_END=2031-12-31 指定窗口，
#          LIURI_PROFILE=/path/to/profile.json 指定命盘配置

# 3. 构建 App（产物在 输出/流日.app）
cd app && ./scripts/build.sh && cd ..

# 4. 安装并打开
ditto "输出/流日.app" "/Applications/流日.app"
open "/Applications/流日.app"
```

添加桌面小组件：右键桌面 →「编辑小组件」→ 搜索「流日」→ 拖小号或中号到桌面。

## 目录结构

```
数据/
  bazi_profile.py        命盘配置加载 + 十神 / 喜忌 / 大运推导
  fortune_engine.py      排盘 + 评分引擎（儒略日、节气、十神、刑冲合害）
  fortune_text.py        日/月/年文案生成（四维）
  build_all.py           一键生成 daily/monthly/yearly JSON
  bazi_profile.example.json
app/
  DailyFortune.xcodeproj SwiftUI App + WidgetKit Extension
  DailyFortune/          主窗口：今日 / 明日预览 / 7 天走势 / 四维 / 本月 / 本年 / 单日详情
  DailyFortuneWidget/    小号 & 中号小组件
  scripts/build.sh       一键构建（生成数据、图标、xcodebuild、预览）
docs/
  SCORING.md             评分口径与权重
  PROMPT.md              交给 AI 复刻同款插件的提示词
```

## 自定义

- **换命盘**：只改 `数据/bazi_profile.json`，重跑 `build_all.py`；
- **换权重**：改 `数据/bazi_profile.py` 里的基数/加减，或 `docs/SCORING.md` 对照；
- **换皮肤**：颜色集中在 `app/Shared/FortuneTheme.swift`。

## 隐私

- 不联网、不收集数据、不上报；
- 四柱等命理参数只存在于 `数据/bazi_profile.json`（已在 `.gitignore` 中，不会被提交）；
- 分发构建产物时不要把 `数据/` 或 App 内的资源 JSON 一起发出去。

## License

[MIT](LICENSE)
