# 反馈闭环：记录「准 / 不准」

> 对应 App 今日卡片底部的两个小按钮。目标是先积累**本机、可比对**的体感样本，
> 为后续权重校准提供依据；这一阶段只采集，不自动改评分。

## 互动

- 位置：今日 Hero 卡最底部一行「今天准吗」，右侧两个胶囊按钮「准」「不准」，
  字号、描边、底色与十神 / 用神标签一致，不抢主信息。
- 点一下按钮即写入一条反馈；按钮变为实心选中态。
- 同一天再点同一个按钮 = 取消（该天记录删除，按钮回到未选中）。
- 点另一个按钮 = 改选；同一天始终只保留最新结论，不会堆叠多行。
- 今天没有数据时按钮区显示「暂无今日数据」，不写文件。
- 入口：菜单栏 App 菜单 →「反馈记录…」，打开 sheet 查看最近 30 条与总数。

## 存储

- 路径：`~/Library/Application Support/Liuri/feedback.jsonl`
  （App 沙箱通过 `temporary-exception.files.home-relative-path.read-write`
  指向真实用户目录，而不是容器目录）。
- 格式：JSON Lines，一行一个对象，UTF-8，按 `created_at` 升序。
- 字段：

  | 字段 | 类型 | 说明 |
  |---|---|---|
  | `date` | string | 流日日期，`YYYY-MM-DD` |
  | `ganzhi` | string | 当天日柱干支，如 `丁巳` |
  | `level` | string | 当天评级，如 `顺遂` / `需蓄力` |
  | `score` | number | 当天评分 1.0–5.0 |
  | `use_god_state` | string \| null | 当天用神状态：`到位` / `受制` / `平`；旧数据可能为 `null` |
  | `verdict` | string | `准` 或 `不准` |
  | `created_at` | string | 反馈写入时间，ISO 8601（UTC） |

- 示例：

  ```json
  {"created_at":"2026-12-09T15:04:05Z","date":"2026-12-09","ganzhi":"丁巳","level":"顺遂","score":4.1,"use_god_state":"到位","verdict":"准"}
  ```

- 导出：反馈记录 sheet 里「导出 JSONL」用 `NSSavePanel` 选择保存位置，
  默认文件名 `liuri-feedback.jsonl`，导出全部记录（不限 30 条）。
- 删除：逐条再点一次取消；也可以直接退出 App 后删除该 JSONL 文件。

## 隐私

- 反馈只在本机生成和读取，没有网络请求，也不进仓库（`.gitignore` 已忽略 `feedback.jsonl`）。
- 记录里只有日期、干支、评级、分数、用神状态和「准 / 不准」，
  不含姓名、四柱原局、出生时间或任何可定位到个人的信息。
- 是否把导出的 JSONL 交给别人 / 用于校准，完全由你自己决定。

## 如何用于校准

反馈是「体感标签」，不是新的命理依据。后续脚本可以：

1. 按 `level` 分档统计「准」的比例，检查某一档是否系统性偏高 / 偏低；
2. 按 `use_god_state` 分组，检查「用神到位 / 受制 / 平」的解释力；
3. 结合 `score` 与 `verdict` 找出边界（例如 3.5 分附近最易出现分歧）；
4. 只对**稳定偏差**微调 `数据/fortune_engine.py` 的加减项，并回写 `docs/SCORING.md` 的口径。

样本少时不做自动调参，避免过拟合；具体口径见 [SCORING.md](SCORING.md) 第 11 节。
