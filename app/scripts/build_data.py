#!/usr/bin/env python3
"""把 数据/ 下的五年运势 JSON 精简为 App / Widget 资源。

- 原始数据只读，不修改。
- fortune_data.json 同时写入 App 与 Widget 两个 bundle，字段完全一致。
- fortune_advice.json、fortune_dimensions.json、monthly_yearly.json 只给容器 App 使用。
- fortune_data.json 刻意不带宽文本维度，控制体积；四维单独落在 fortune_dimensions.json。
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "数据"
APP_RES = ROOT / "app" / "DailyFortune" / "Resources"
WIDGET_RES = ROOT / "app" / "DailyFortuneWidget" / "Resources"

# branch_relations 只包含日支与原局/流月/流年的关系标签，没有四柱本身；
# App 用它识别「库动日」（辰戌冲 / 辰辰自刑 / 辰酉合），通知内容完全在本机生成。
DAY_FIELDS = ("date", "ganzhi", "score", "level", "tag", "month_gz", "use_god_state", "hidden", "branch_relations")
DIMENSION_FIELDS = ("career", "money", "health", "love")


def read_json(name: str):
    with (DATA_DIR / name).open("r", encoding="utf-8") as fh:
        return json.load(fh)


def rows_of(payload, key: str):
    """生成的 JSON 统一带 `_meta`；兼容旧版直接输出数组的格式。"""
    if isinstance(payload, dict):
        return payload.get(key, [])
    return payload


def write_json(path: Path, payload) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    path.write_text(text + "\n", encoding="utf-8")
    print(f"wrote {path.relative_to(ROOT)}  {path.stat().st_size:,} bytes")


def dimensions_of(row: dict) -> dict:
    """四维统一成固定键，缺字段补空串，保证 App 端可以稳定解码。"""
    raw = row.get("dimensions") or {}
    return {key: str(raw.get(key, "")) for key in DIMENSION_FIELDS}


def level_for_average(score: float) -> str:
    if score >= 4.5:
        return "大顺"
    if score >= 4.0:
        return "顺遂"
    if score >= 3.5:
        return "小顺"
    if score >= 3.0:
        return "平稳"
    if score >= 2.5:
        return "需蓄力"
    if score >= 2.0:
        return "宜收敛"
    return "起伏大"


def main() -> None:
    daily = rows_of(read_json("daily_fortune_5y.json"), "days")
    monthly = rows_of(read_json("monthly_fortune_5y.json"), "months")
    yearly = rows_of(read_json("yearly_fortune_5y.json"), "years")

    slim_days = []
    for row in daily:
        slim = {key: row[key] for key in DAY_FIELDS if key in row}
        slim.setdefault("branch_relations", [])
        slim_days.append(slim)

    # 组件与 App 共用同一份精简流日数据
    write_json(APP_RES / "fortune_data.json", slim_days)
    write_json(WIDGET_RES / "fortune_data.json", slim_days)

    # 容器 App 额外需要的一行建议，按日期索引
    advice = {row["date"]: row.get("advice", "") for row in daily if row.get("advice")}
    write_json(APP_RES / "fortune_advice.json", advice)

    # 四维文本单独成文件，只给容器 App；Widget 不读、也不增加体积。
    dimensions = {row["date"]: dimensions_of(row) for row in daily}
    empty_dimensions = [
        row["date"] for row in daily
        if not all(dimensions[row["date"]][key].strip() for key in DIMENSION_FIELDS)
    ]
    assert not empty_dimensions, f"流日四维存在空字段：{empty_dimensions[:5]}"
    write_json(APP_RES / "fortune_dimensions.json", dimensions)

    # 月运：新版数据按 (year_gz, month_gz) 双键聚合，key 即「年-月」。
    # 保留 start/end 供 App 按日期区间匹配；同时保留 key/year_gz 作为双键回退。
    months = [
        {
            "key": row["key"],
            "month_gz": row["month_gz"],
            "year_gz": row["year_gz"],
            "start": row["start"],
            "end": row["end"],
            "days": row["days"],
            "good_days": row["good_days"],
            "bad_days": row["bad_days"],
            "avg_score": row["avg_score"],
            "level": row["level"],
            "summary": row["summary"],
            "dimensions": dimensions_of(row),
        }
        for row in monthly
    ]

    # 月运数量随命盘与日期窗口变化（默认约 60+ 个月），只要求 key 唯一。
    assert len({row["key"] for row in months}) == len(months), "月运 key 必须唯一"
    assert len({(row["year_gz"], row["month_gz"]) for row in months}) == len(months), "年-月双键必须唯一"

    # 年运：保留起止日期用于匹配当前流年，等级由均分按同一口径推导。
    years = [
        {
            "year_gz": row["year_gz"],
            "start": row["start"],
            "end": row["end"],
            "avg_score": row["avg_score"],
            "level": level_for_average(float(row["avg_score"])),
            "good_count": row["good_count"],
            "bad_count": row["bad_count"],
            "year_relations": row.get("year_relations", []),
            "luck_cycles": row.get("luck_cycles", []),
            "summary": row["summary"],
            "dimensions": dimensions_of(row),
        }
        for row in yearly
    ]

    # 隐私：不把原局（四柱/喜忌）打进 App / Widget bundle。
    write_json(
        APP_RES / "monthly_yearly.json",
        {"months": months, "years": years},
    )

    assert all(set(month["dimensions"]) == set(DIMENSION_FIELDS) for month in months)
    assert all(set(year["dimensions"]) == set(DIMENSION_FIELDS) for year in years)

    print(
        f"days={len(slim_days)} dimensions={len(dimensions)} "
        f"months={len(months)} years={len(years)}"
    )


if __name__ == "__main__":
    main()
