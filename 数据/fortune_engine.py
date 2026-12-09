# -*- coding: utf-8 -*-
"""流日引擎：排盘 + 评分 + 关系 / 神煞。

所有个人参数（四柱、日主、喜忌、大运、交运日）都来自 `bazi_profile.json`，
评分口径 = 十神基数(日干) + 日支调候(喜忌) + 刑冲合害(原局/流月/流年)
         + 流年微调 + 流月冲合 + 大运微调。
"""
import datetime
import math
from itertools import combinations

import bazi_profile as bp

GAN = bp.GAN
ZHI = bp.ZHI
PROFILE = bp.PROFILE
CHART = PROFILE.chart            # 地支 -> 柱位标签（按年/月/日/时）
BRANCHES = PROFILE.branch_set
DAY_STEM = PROFILE.day_stem

# 十神 → 基数（与具体天干无关，按日主与目标天干的生克阴阳推导十神后查表）
TEN_BASE = {'正财': 4.7, '偏财': 4.6, '食神': 4.5, '伤官': 4.2, '正官': 3.3,
            '七杀': 3.0, '比肩': 2.8, '劫财': 2.6, '偏印': 2.4, '正印': 2.3}

CHONG = [('子', '午'), ('丑', '未'), ('寅', '申'), ('卯', '酉'), ('辰', '戌'), ('巳', '亥')]
LIUHE = [('子', '丑'), ('寅', '亥'), ('卯', '戌'), ('辰', '酉'), ('巳', '申'), ('午', '未')]
HAI = [('子', '未'), ('丑', '午'), ('寅', '巳'), ('卯', '辰'), ('申', '亥'), ('酉', '戌')]
PO = [('子', '酉'), ('丑', '辰'), ('寅', '亥'), ('卯', '午'), ('巳', '申'), ('未', '戌')]
HALF_PAIRS = {frozenset(('申','子')):'水', frozenset(('子','辰')):'水',
              frozenset(('寅','午')):'火', frozenset(('午','戌')):'火',
              frozenset(('亥','卯')):'木', frozenset(('卯','未')):'木',
              frozenset(('巳','酉')):'金', frozenset(('酉','丑')):'金'}

SANHE = {'申子辰': '水', '寅午戌': '火', '亥卯未': '木', '巳酉丑': '金'}
SANHUI = {'寅卯辰': '木', '巳午未': '火', '申酉戌': '金', '亥子丑': '水'}
XINGSAN = [{'寅', '巳', '申'}, {'丑', '戌', '未'}]

TERM_C = {'小寒': 5.4055, '立春': 3.87, '惊蛰': 5.63, '清明': 4.81, '立夏': 5.52, '芒种': 5.678,
          '小暑': 7.108, '立秋': 7.5, '白露': 7.646, '寒露': 8.318, '立冬': 7.438, '大雪': 7.18}
TERM_MONTH = {'小寒': 1, '立春': 2, '惊蛰': 3, '清明': 4, '立夏': 5, '芒种': 6,
              '小暑': 7, '立秋': 8, '白露': 9, '寒露': 10, '立冬': 11, '大雪': 12}
TERM_ZHI = {'立春': '寅', '惊蛰': '卯', '清明': '辰', '立夏': '巳', '芒种': '午', '小暑': '未',
            '立秋': '申', '白露': '酉', '寒露': '戌', '立冬': '亥', '大雪': '子', '小寒': '丑'}


def ten_god(stem):
    """该天干相对日主的十神。"""
    return PROFILE.ten_god_of(stem)


TEN = {stem: ten_god(stem) for stem in GAN}


def hidden_of(branch):
    """日支藏干及其相对日主的十神，按本气 → 中气 → 余气排序。"""
    return [{'stem': stem, 'ten_god': ten_god(stem)} for stem in bp.hidden_stems(branch)]

# 原局里的忌神支（由 avoid 推导），用于“冲去忌神从轻”。
JI = {b for b in ZHI if PROFILE.branch_stance(b) == 'avoid'}
HE_ELEM = {frozenset(('子', '丑')): '土', frozenset(('寅', '亥')): '木', frozenset(('卯', '戌')): '火',
           frozenset(('辰', '酉')): '金', frozenset(('巳', '申')): '水', frozenset(('午', '未')): '火'}

def pair(a, b, group):
    return frozenset((a, b)) in {frozenset(x) for x in group}


# 原局中“双土库相冲”的组合（如两支均为辰戌丑未且相冲），开库起伏大。
CORE_CLASHES = {
    ''.join(sorted((a, b), key=ZHI.index)) + '冲'
    for a, b in combinations(BRANCHES, 2)
    if pair(a, b, CHONG) and a in bp.STORAGE and b in bp.STORAGE
}


def term_day(year, tm):
    y = year % 100
    day = math.floor(y * 0.2422 + TERM_C[tm]) - math.floor(y / 4)
    return datetime.date(year, TERM_MONTH[tm], day)


def jdn_pillar(d):
    a, m, dd = d.year, d.month, d.day
    if m <= 2:
        a -= 1
        m += 12
    A = a // 100
    B = 2 - A + A // 4
    j = int(365.25 * (a + 4716)) + int(30.6001 * (m + 1)) + dd + B - 1524
    i = (j + 49) % 60
    return GAN[i % 10] + ZHI[i % 12]


def year_gz(d):
    y_eff = d.year
    if d < term_day(d.year, '立春'):
        y_eff -= 1
    i = (y_eff - 1984) % 60
    return GAN[i % 10] + ZHI[i % 12]


def month_gz(d):
    bounds = []
    for yy in (d.year - 1, d.year, d.year + 1):
        for tm in TERM_C:
            bounds.append((term_day(yy, tm), tm))
    bounds.sort()
    last = None
    for b in bounds:
        if b[0] <= d:
            last = b
    mz = TERM_ZHI[last[1]]
    yg = year_gz(last[0])
    order = ['寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥', '子', '丑']
    start = {'甲': 2, '己': 2, '乙': 4, '庚': 4, '丙': 6, '辛': 6,
             '丁': 8, '壬': 8, '戊': 0, '癸': 0}[yg[0]]
    return GAN[(start + order.index(mz)) % 10] + mz, yg


def relations(branch, month_zhi=None, year_zhi=None):
    """流日地支与原局（以及传入的流月/流年支）的刑冲合害破、三合三会。"""
    rels = []
    for z, label in CHART.items():
        if branch == z:
            rels.append('伏吟' + z + label)
        a, b = (branch, z) if ZHI.index(branch) <= ZHI.index(z) else (z, branch)
        if pair(branch, z, CHONG):
            rels.append(f'{a}{b}冲')
        if pair(branch, z, LIUHE):
            rels.append(f'{a}{b}合')
        if pair(branch, z, HAI):
            rels.append(f'{a}{b}害')
        if pair(branch, z, PO):
            rels.append(f'{a}{b}破')
    for trio in XINGSAN:
        if branch in trio and trio <= (BRANCHES | {branch}):
            rels.append(''.join(sorted(trio, key=ZHI.index)) + '三刑')
    if branch in {'辰', '午', '酉', '亥'} and branch in CHART:
        rels.append(branch + branch + '自刑')
    for tri, el in SANHE.items():
        if branch in tri and set(tri) - {branch} <= BRANCHES:
            rels.append(f'{tri}三合{el}局')
    full_elems = set()
    for tri, el in SANHE.items():
        if branch in tri and set(tri) - {branch} <= BRANCHES:
            full_elems.add(el)
    for z in CHART:
        key = frozenset((branch, z))
        if branch != z and key in HALF_PAIRS and HALF_PAIRS[key] not in full_elems:
            a, b = (branch, z) if ZHI.index(branch) <= ZHI.index(z) else (z, branch)
            rels.append(f'{a}{b}半合{HALF_PAIRS[key]}局')
    for tri, el in SANHUI.items():
        if branch in tri and set(tri) - {branch} <= BRANCHES:
            rels.append(f'{tri}三会{el}局')
    if month_zhi:
        if pair(branch, month_zhi, CHONG):
            rels.append(f'{branch}{month_zhi}冲·月令')
        if pair(branch, month_zhi, LIUHE):
            rels.append(f'{branch}{month_zhi}合·月令')
    if year_zhi:
        if pair(branch, year_zhi, CHONG):
            rels.append(f'{branch}{year_zhi}冲·流年')
        if pair(branch, year_zhi, LIUHE):
            rels.append(f'{branch}{year_zhi}合·流年')
    seen = set()
    out = []
    for x in rels:
        if x not in seen:
            seen.add(x)
            out.append(x)
    return out


def _sanhe_adj(element):
    return bp.SANHE_ADJ[PROFILE.elem_stance(element)]


def _sanhui_adj(element):
    return bp.SANHUI_ADJ[PROFILE.elem_stance(element)]


def rel_adjust(rels):
    s = 0.0
    j = ' '.join(rels)
    for tri, el in SANHE.items():
        if f'{tri}三合{el}局' in j:
            s += _sanhe_adj(el)
    for tri, el in SANHUI.items():
        if f'{tri}三会{el}局' in j:
            s += _sanhui_adj(el)
    for x in rels:
        if '半合' in x and x.endswith('局'):
            el = x[-2]
            s += bp.HALF_ADJ[PROFILE.elem_stance(el)]
    # 冲：冲去忌神从轻
    for x in rels:
        if x.endswith('冲'):
            target = [c for c in x if c in ZHI]
            s -= 0.15 if any(c in JI for c in target[1:]) else 0.30
        elif x.endswith('合'):
            p = tuple(c for c in x if c in ZHI)[:2]
            s += PROFILE.liuhe_adj(HE_ELEM.get(frozenset(p), ''))
        elif x.endswith('害'):
            s -= 0.30
        elif x.endswith('破'):
            s -= 0.15
    s -= 0.30 * ('三刑' in j)
    if any(k in j for k in CORE_CLASHES):
        s -= 0.15  # 双库相冲，开库起伏大（原局核心冲）
    if '伏吟' in j:
        s -= 0.10
    if '自刑' in j:
        s -= 0.10
    return s


def luck_cycle(d):
    return PROFILE.luck_cycle_name(d)


def level_of(sc):
    if sc >= 4.5:
        return '大顺'
    if sc >= 4.0:
        return '顺遂'
    if sc >= 3.5:
        return '小顺'
    if sc >= 3.0:
        return '平稳'
    if sc >= 2.5:
        return '需蓄力'
    if sc >= 2.0:
        return '宜收敛'
    return '起伏大'


ADV = {
    '七杀': '七杀当值：硬仗与压力临门，可攻坚拍板，忌急躁硬碰。',
    '正官': '正官临日：流程、上级与机构之事占主导，宜走正式手续。',
    '偏印': '偏印透出：脑子快但易内耗，忌情绪化拍板与垫资。',
    '正印': '正印临日：宜学习复盘、见长辈贵人，防拖延。',
    '比肩': '比肩当值：同辈与合伙人事多，账要算清，防被分利。',
    '劫财': '劫财临日：人情与利益易纠缠，钱财往来留字据。',
    '食神': '食神坐镇：手艺与判断最值钱，适合谈结构、做交易。',
    '伤官': '伤官透出：洞察与表达锋利，适合谈判输出，防口舌。',
    '偏财': '偏财临日：信息差与机会流动快，适合布局、联络金主。',
    '正财': '正财合身：进账与回款信号强，适合收钱结算、落合同。',
}


def element_phrase(element):
    """按五档描述某个五行成势的吉凶（不写死具体五行）。"""
    stance = PROFILE.elem_stance(element)
    if stance == 'use':
        return f'{element}气为用神，最合命局，宜借势把关键的事推进。'
    if stance == 'favor':
        return f'{element}气成势，正合喜用，宜借力推进。'
    if stance == 'avoid':
        return f'{element}气偏旺，正犯忌讳，宜收敛守成。'
    if stance == 'chou':
        return f'{element}气为仇神，易生牵制，按节奏走、别硬推。'
    return f'{element}气成形，事情被推着走，按节奏来。'


def advice_of(stem, rels):
    t = ADV[ten_god(stem)]
    j = ' '.join(rels)
    for tri, el in SANHE.items():
        if f'{tri}三合{el}局' in j:
            t += ' ' + element_phrase(el)
    for tri, el in SANHUI.items():
        if f'{tri}三会{el}局' in j:
            t += ' ' + element_phrase(el)
    if '三刑' in j:
        t += ' 三刑齐动，重要签约宜顺延。'
    if '冲' in j:
        t += ' 有冲，注意奔波与临时变动。'
    if '害' in j:
        t += ' 带害，防背后摩擦，少说多听。'
    if '伏吟' in j:
        t += ' 伏吟，旧事叠加，宜稳守。'
    return t


def _branch_taken(rels, branch):
    """用神地支是否被冲走或六合走；三合 / 三会成局不算“合走”。"""
    for r in rels:
        if branch not in r:
            continue
        if '冲' in r:
            return True
        if r.endswith('合') or r.endswith('合·月令') or r.endswith('合·流年'):
            return True
    return False


def use_god_state(stem, branch, rels):
    """当日用神状态：到位 / 受制 / 平；未配置 use_god 时返回空串，App 不显示标签。"""
    if not PROFILE.use_god:
        return ''
    stem_stance = PROFILE.stem_stance(stem)
    branch_stance = PROFILE.branch_stance(branch)

    # 用神出现在日干/日支，且没有被冲合走、也没有被忌神当值压住。
    branch_ok = branch_stance == 'use' and not _branch_taken(rels, branch) and stem_stance != 'avoid'
    stem_ok = stem_stance == 'use' and branch_stance != 'avoid'
    if branch_ok or stem_ok:
        return '到位'
    # 用神出现过但被冲合，或日干/日支是忌神，都算受制。
    if branch_stance == 'use' or stem_stance == 'use':
        return '受制'
    if stem_stance == 'avoid' or branch_stance == 'avoid':
        return '受制'
    return '平'


def score_day(d):
    p = jdn_pillar(d)
    stem, branch = p[0], p[1]
    mgz, ygz = month_gz(d)
    mz = mgz[1]
    yz = ygz[1]
    rels = relations(branch, mz, yz)
    s = TEN_BASE[ten_god(stem)] + PROFILE.branch_adj(branch) + rel_adjust(rels)
    s += PROFILE.year_stem_adj(ygz[0]) + PROFILE.year_branch_adj(yz)
    s += PROFILE.luck_adjust(luck_cycle(d))
    j = ' '.join(rels)
    if '冲·月令' in j:
        s -= 0.10
    if '合·月令' in j:
        s += 0.10
    if pair(branch, mz, PO):
        s -= 0.10
    if pair(branch, mz, HAI):
        s -= 0.10
    mrels = ' '.join(relations(mz))
    for tri, el in SANHE.items():
        if f'{tri}三合{el}局' in mrels:
            s += bp.MONTH_SANHE_ADJ[PROFILE.elem_stance(el)]
    for tri, el in SANHUI.items():
        if f'{tri}三会{el}局' in mrels:
            s += bp.MONTH_SANHUI_ADJ[PROFILE.elem_stance(el)]
    s = max(1.0, min(5.0, round(s, 1)))
    return dict(date=d.isoformat(), weekday='星期' + '一二三四五六日'[d.weekday()],
                year_gz=ygz, month_gz=mgz, ganzhi=p, stem_ten_god=ten_god(stem), branch_relations=rels,
                hidden=hidden_of(branch),
                interaction=f'{ten_god(stem)}坐{branch}（{"、".join(rels) if rels else "无特殊刑冲"}）',
                level=level_of(s), score=s, tag=ten_god(stem), use_god_state=use_god_state(stem, branch, rels),
                advice=advice_of(stem, rels))


def build(start, end):
    out = []
    d = start
    while d <= end:
        out.append(score_day(d))
        d += datetime.timedelta(days=1)
    return out


# ===== 神煞（按日主 / 年支 / 日支动态推导） =====

# 天乙贵人：以日主天干查
TIANYI = {'甲': {'丑', '未'}, '戊': {'丑', '未'}, '庚': {'丑', '未'},
          '乙': {'子', '申'}, '己': {'子', '申'},
          '丙': {'亥', '酉'}, '丁': {'亥', '酉'},
          '壬': {'卯', '巳'}, '癸': {'卯', '巳'},
          '辛': {'寅', '午'}}
# 文昌：以日主天干查
WENCHANG = {'甲': '巳', '乙': '午', '丙': '申', '戊': '申', '丁': '酉', '己': '酉',
            '庚': '亥', '辛': '子', '壬': '寅', '癸': '卯'}
# 桃花 / 驿马：以年支或日支（三合局）查
TAOHUA = {'申子辰': '酉', '寅午戌': '卯', '巳酉丑': '午', '亥卯未': '子'}
YIMA = {'申子辰': '寅', '寅午戌': '申', '巳酉丑': '亥', '亥卯未': '巳'}


def _group_branches(base):
    for tri, target in TAOHUA.items():
        if base in tri:
            return tri
    return ''


def shensha(branch):
    """该地支日相对本命盘的的神煞列表。"""
    out = []
    if branch in TIANYI.get(DAY_STEM, set()):
        out.append('天乙贵人')
    groups = {_group_branches(PROFILE.pillars['year'][1]), _group_branches(PROFILE.pillars['day'][1])}
    if any(g and branch == TAOHUA[g] for g in groups):
        out.append('桃花')
    if any(g and branch == YIMA[g] for g in groups):
        out.append('驿马')
    if WENCHANG.get(DAY_STEM) == branch:
        out.append('文昌')
    return out
