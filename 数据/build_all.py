# -*- coding: utf-8 -*-
"""一键重建全部数据：流日、校验版流日、月运、年运。

个人参数统一来自 `bazi_profile.json`（可用 LIURI_PROFILE 覆盖）；
日期窗口默认从今天起约 5 年（至少 1850 天），可用 LIURI_START / LIURI_END 覆盖。
"""
import datetime
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bazi_profile as bp
import fortune_engine as fe
import fortune_text as ft


def _env_date(name):
    raw = os.environ.get(name)
    if not raw:
        return None
    try:
        return datetime.date.fromisoformat(raw.strip())
    except ValueError:
        raise SystemExit('%s 需要 ISO 日期（如 2026-12-05），实际：%r' % (name, raw))


def default_window():
    start = _env_date('LIURI_START') or datetime.date.today()
    end = _env_date('LIURI_END')
    if end is None:
        # 默认覆盖到第 5 个自然年末；若不足 1850 天，顺延到满 1850 天。
        end = datetime.date(start.year + 5, 12, 31)
        min_end = start + datetime.timedelta(days=1849)
        if end < min_end:
            end = min_end
    if end < start:
        raise SystemExit('结束日期早于开始日期：%s < %s' % (end, start))
    return start, end


def year_note(ygz, cycles):
    for name in cycles:
        if fe.PROFILE.luck_cycle_ganzhi(name) == ygz:
            return '流年与%s伏吟（岁运并临）' % name
    return ''


def write_json(name, payload):
    path = os.path.join(HERE, name)
    with open(path, 'w', encoding='utf-8') as fh:
        json.dump(payload, fh, ensure_ascii=False, indent=1)
    return path


def main():
    START, END = default_window()
    days = fe.build(START, END)
    for _d in days:
        _d['advice'] = ft.day_aura(_d)
        _d['dimensions'] = ft.day_dimensions(_d)

    meta = {
        'use_god_source': bp.PROFILE.use_god_source,
        'use_god': bp.PROFILE.use_god or '',
        'use_god_reason': bp.PROFILE.use_god_reason,
        'use_god_auto': bp.PROFILE.data.get('_use_god_auto') or None,
        'generated_at': datetime.datetime.now().isoformat(timespec='seconds'),
        'window': {'start': START.isoformat(), 'end': END.isoformat(), 'days': len(days)},
    }
    # 元信息统一放在 `_meta`，业务数据仍在 days / months / years 下。
    write_json('daily_fortune_5y.json', {'_meta': meta, 'days': days})
    write_json('daily_fortune_data_v2.json', {'_meta': meta, 'days': days[:62]})

    months = {}
    years = {}
    for x in days:
        months.setdefault((x['year_gz'], x['month_gz']), []).append(x)
        years.setdefault(x['year_gz'], []).append(x)

    mrow = []
    for (ygz, mgz), xs in months.items():
        scs = [x['score'] for x in xs]
        avg = round(sum(scs) / len(scs), 2)
        rels = fe.relations(mgz[1])
        mrow.append(dict(month_gz=mgz, key=ygz + '-' + mgz, year_gz=ygz,
                         start=xs[0]['date'], end=xs[-1]['date'], days=len(xs),
                         avg_score=avg, max_score=max(scs), min_score=min(scs),
                         good_days=[x['date'] for x in xs if x['score'] >= 4.5],
                         bad_days=[x['date'] for x in xs if x['score'] <= 2.0],
                         month_relations=rels, level=fe.level_of(avg),
                         summary=ft.month_detail(mgz, rels, avg, fe.level_of(avg),
                                                 sum(1 for s in scs if s >= 4.5),
                                                 sum(1 for s in scs if s <= 2.0)),
                         dimensions=ft.month_dimensions(mgz, rels, fe.level_of(avg))))
    write_json('monthly_fortune_5y.json', {'_meta': meta, 'months': mrow})

    yrow = []
    for ygz, xs in years.items():
        scs = [x['score'] for x in xs]
        avg = round(sum(scs) / len(scs), 2)
        cyc = sorted({fe.luck_cycle(datetime.date.fromisoformat(x['date'])) for x in xs})
        rels = fe.relations(ygz[1])
        y = dict(year_gz=ygz, start=xs[0]['date'], end=xs[-1]['date'], days=len(xs), avg_score=avg,
                 max_score=max(scs), min_score=min(scs),
                 good_count=sum(1 for s in scs if s >= 4.5),
                 bad_count=sum(1 for s in scs if s <= 2.0),
                 year_relations=rels, luck_cycles=cyc)
        note = year_note(ygz, cyc)
        y['summary'] = ft.year_detail(ygz, rels, avg, fe.level_of(avg), y['good_count'], y['bad_count'], cyc, note)
        y['dimensions'] = ft.year_dimensions(ygz, rels, fe.level_of(avg))
        yrow.append(y)
    write_json('yearly_fortune_5y.json', {'_meta': meta, 'years': yrow})
    print('days', len(days), 'months', len(mrow), 'years', len(yrow),
          'window', START.isoformat(), '~', END.isoformat())
    print('use_god=%s use_god_source=%s' % (bp.PROFILE.use_god or '-', bp.PROFILE.use_god_source))
    if bp.PROFILE.use_god_reason:
        print('use_god_reason=%s' % bp.PROFILE.use_god_reason)


if __name__ == '__main__':
    main()
