# -*- coding: utf-8 -*-
"""命盘配置加载与五行推导。

所有个人参数（四柱、日主、喜忌、大运、交运日）都只从
`数据/bazi_profile.json` 读取；可用环境变量 ``LIURI_PROFILE`` 覆盖路径。
本模块不保存、也不打印任何真实命盘。
"""
import datetime
import json
import os
import re

GAN = '甲乙丙丁戊己庚辛壬癸'
ZHI = '子丑寅卯辰巳午未申酉戌亥'

GAN_ELEM = dict(zip(GAN, '木木火火土土金金水水'))
EL = {'寅': '木', '卯': '木', '巳': '火', '午': '火', '辰': '土', '戌': '土',
      '丑': '土', '未': '土', '申': '金', '酉': '金', '亥': '水', '子': '水'}

SHENG = {'木': '火', '火': '土', '土': '金', '金': '水', '水': '木'}  # 我生
KE = {'木': '土', '火': '金', '土': '水', '金': '木', '水': '火'}      # 我克

DRY_EARTH = {'未', '戌'}   # 燥土
WET_EARTH = {'辰', '丑'}   # 湿土
STORAGE = {'辰', '戌', '丑', '未'}

# 标准藏干（按本气 → 中气 → 余气排序）。子午卯酉四正只藏本气，四库藏三干。
HIDDEN = {
    '子': ('癸',),
    '丑': ('己', '癸', '辛'),
    '寅': ('甲', '丙', '戊'),
    '卯': ('乙',),
    '辰': ('戊', '乙', '癸'),
    '巳': ('丙', '庚', '戊'),
    '午': ('丁', '己'),
    '未': ('己', '丁', '乙'),
    '申': ('庚', '壬', '戊'),
    '酉': ('辛',),
    '戌': ('戊', '辛', '丁'),
    '亥': ('壬', '甲'),
}


def hidden_stems(branch):
    """地支藏干，按本气 → 中气 → 余气顺序返回元组。"""
    return HIDDEN[branch]


TEN_GROUP = {'比肩': '比劫', '劫财': '比劫', '食神': '食伤', '伤官': '食伤',
             '偏财': '财', '正财': '财', '七杀': '官杀', '正官': '官杀',
             '偏印': '印', '正印': '印'}

# v3 五档：用神 use > 喜神 favor > 忌神 avoid > 仇神 chou > 中性 neutral。
# 用神按整表最高一档计（日支 +0.45，约 1.5 倍喜神的常见量级），保证用神始终强于同表喜神；
# 仇神约为忌神的一半，避免过度惩罚。未配置 use_god / chou 时行为与 v2 一致。
BRANCH_MAG = {'财': 0.3, '食伤': 0.2, '印': 0.4, '比劫': 0.3, '官杀': 0.1}          # 喜神
BRANCH_USE_MAG = 0.45                                                               # 用神
BRANCH_CHOU_MAG = {'财': 0.15, '食伤': 0.10, '印': 0.20, '比劫': 0.15, '官杀': 0.05}  # 仇神约 0.5x
BRANCH_NEUTRAL = -0.1

# 流年干微调：用神 > 喜神 > 忌神 > 仇神。
STEM_ADJ_USE = 0.15
STEM_ADJ_FAVOR = {'财': 0.10, '食伤': 0.05, '印': 0.05, '官杀': 0.05, '比劫': 0.05}
STEM_ADJ_AVOID = {'财': -0.10, '食伤': -0.05, '印': -0.10, '官杀': -0.05, '比劫': -0.05}
STEM_ADJ_CHOU = {'财': -0.05, '食伤': -0.03, '印': -0.05, '官杀': -0.03, '比劫': -0.03}
# 中性五行：正官留 0，七杀与比劫略偏保守。
STEM_ADJ_NEUTRAL = {'财': 0.0, '食伤': 0.0, '印': 0.0, '官杀': 0.0, '比劫': -0.05}

# 流年支微调：量级约为日支调候的一半。
YEAR_BRANCH_MAG = {'财': 0.20, '食伤': 0.05, '印': 0.20, '比劫': 0.15, '官杀': 0.05}
YEAR_BRANCH_USE = 0.30
YEAR_BRANCH_CHOU = {'财': 0.10, '食伤': 0.03, '印': 0.10, '比劫': 0.08, '官杀': 0.03}
YEAR_BRANCH_NEUTRAL = -0.05

# 三合 / 三会成局的加减，符号由五档决定。
SANHE_ADJ = {'use': 1.35, 'favor': 0.9, 'avoid': -1.0, 'chou': -0.6, 'neutral': -0.3}
SANHUI_ADJ = {'use': 0.75, 'favor': 0.5, 'avoid': -0.8, 'chou': -0.5, 'neutral': -0.3}
MONTH_SANHE_ADJ = {'use': 0.23, 'favor': 0.15, 'avoid': -0.15, 'chou': -0.09, 'neutral': -0.10}
MONTH_SANHUI_ADJ = {'use': 0.15, 'favor': 0.10, 'avoid': -0.10, 'chou': -0.06, 'neutral': -0.10}
HALF_ADJ = {'use': 0.30, 'favor': 0.20, 'avoid': -0.20, 'chou': -0.12, 'neutral': -0.05}
LIUHE_ADJ = {'use': 0.30, 'favor': 0.20, 'avoid': -0.10, 'chou': -0.06, 'neutral': 0.05}
# 六合化出的中性五行里，木气偏活、土气偏滞。
LIUHE_NEUTRAL_NEGATIVE = {'土'}


def profile_path():
    """命盘配置路径：LIURI_PROFILE 优先，否则用脚本同目录的 bazi_profile.json。"""
    env = os.environ.get('LIURI_PROFILE')
    if env:
        return os.path.abspath(os.path.expanduser(env))
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bazi_profile.json')


def load_profile(path=None):
    p = path or profile_path()
    if not os.path.isfile(p):
        raise SystemExit(
            '未找到命盘配置：%s\n'
            '请先 `cp 数据/bazi_profile.example.json 数据/bazi_profile.json`，'
            '再按自己的四柱 / 日主 / 喜忌 / 大运填写（也可用 LIURI_PROFILE 指定路径）。' % p)
    with open(p, 'r', encoding='utf-8') as fh:
        data = json.load(fh)
    if not isinstance(data, dict):
        raise SystemExit('命盘配置必须是 JSON 对象：%s' % p)
    return data


def _pillar(data, key):
    pillars = data.get('pillars') or {}
    gz = str(pillars.get(key, '')).strip()
    if len(gz) != 2 or gz[0] not in GAN or gz[1] not in ZHI:
        raise SystemExit('命盘配置 pillars.%s 需要“天干+地支”两字，实际：%r' % (key, gz))
    return gz


def _elements(values):
    out = set()
    for v in values or []:
        v = str(v).strip()
        if v:
            out.add(v)
    unknown = {v for v in out if v not in ('金', '木', '水', '火', '土', '燥土', '湿土')}
    if unknown:
        raise SystemExit('喜忌里出现未知五行：%s' % '、'.join(sorted(unknown)))
    return out


def _single_element(value, field):
    """可选的单个五行：空值返回 None，写法仍按 `_elements` 的规则校验。"""
    if value is None:
        return None
    text = str(value).strip()
    if not text:
        return None
    _elements([text])
    return text


def auto_use_god(data):
    """缺 `use_god` 时调用 `suggest_use_god` 自动取用。

    显式写了 `use_god` 的配置一律以配置为准（v3 行为不变）；只补缺失字段，
    已显式给出的 favor / avoid / chou 不会被覆盖。返回补全后的 data。
    """
    data = data if isinstance(data, dict) else {}
    if not str(data.get('use_god') or '').strip():
        import suggest_use_god as suggest
        result = suggest.recommend(data)
        data['use_god'] = result['use_god']
        for key in ('favor', 'avoid', 'chou'):
            if not data.get(key):
                data[key] = result[key]
        data['_use_god_source'] = 'auto'
        data['_use_god_reason'] = result['reason']
        data['_use_god_auto'] = result
    else:
        data.setdefault('_use_god_source', 'manual')
    return data


class Profile(object):
    """把 bazi_profile.json 解析成引擎直接可用的结构。"""

    def __init__(self, data, path=None):
        data = auto_use_god(data)
        self.data = data
        self.path = path or profile_path()
        self.raw = data
        self.name = str(data.get('name') or '流日')
        self.gender = str(data.get('gender') or '')
        self.pillars = {k: _pillar(data, k) for k in ('year', 'month', 'day', 'hour')}
        self.year_gz = self.pillars['year']
        self.month_gz = self.pillars['month']
        self.day_gz = self.pillars['day']
        self.hour_gz = self.pillars['hour']

        self.day_master = str(data.get('day_master') or '').strip()
        dm_stem = self.day_master[:1]
        if dm_stem not in GAN:
            dm_stem = self.day_gz[0]
        elif dm_stem != self.day_gz[0]:
            raise SystemExit('day_master（%s）与日柱（%s）天干不一致' % (self.day_master, self.day_gz))
        self.day_stem = dm_stem
        self.day_elem = GAN_ELEM[dm_stem]
        self.day_yang = GAN.index(dm_stem) % 2 == 0

        # v3 可选字段：缺省时不报错，直接回退到 v2 的 favor / avoid 两档。
        self.use_god = _single_element(data.get('use_god'), 'use_god')
        self.use_god_source = str(data.get('_use_god_source') or 'manual')
        self.use_god_reason = str(data.get('_use_god_reason') or '')
        self.favor = _elements(data.get('favor'))
        self.avoid = _elements(data.get('avoid'))
        self.chou = _elements(data.get('chou'))
        if not (self.use_god or self.favor or self.avoid or self.chou):
            raise SystemExit('命盘配置至少需要 use_god / favor / avoid / chou 之一，用于推导调候与喜忌')

        # 四柱地支（按年 / 月 / 日 / 时顺序），同一地支重复时保留首次位置。
        self.branches = []
        self.chart = {}
        for key, label in (('year', '年支'), ('month', '月支'), ('day', '日支'), ('hour', '时支')):
            b = self.pillars[key][1]
            if b not in self.chart:
                self.branches.append(b)
            self.chart[b] = label
        self.branch_set = set(self.chart)

        self.luck_cycles = self._parse_luck_cycles(data)
        self.luck_cycle_switch = self._parse_date(data.get('luck_cycle_switch')) if data.get('luck_cycle_switch') else None

    # ---- 五行 / 十神推导 ----

    def ten_god_of(self, other_stem):
        """按日主与目标天干的五行生克 + 阴阳推导十神。"""
        de, oe = self.day_elem, GAN_ELEM[other_stem]
        same = (GAN.index(self.day_stem) % 2) == (GAN.index(other_stem) % 2)
        if oe == de:
            return '比肩' if same else '劫财'
        if SHENG[de] == oe:
            return '食神' if same else '伤官'
        if KE[de] == oe:
            return '偏财' if same else '正财'
        if KE[oe] == de:
            return '七杀' if same else '正官'
        return '偏印' if same else '正印'

    def group_of(self, ten):
        return TEN_GROUP[ten]

    def elem_group(self, other_elem):
        de = self.day_elem
        if other_elem == de:
            return '比劫'
        if SHENG[de] == other_elem:
            return '食伤'
        if KE[de] == other_elem:
            return '财'
        if KE[other_elem] == de:
            return '官杀'
        return '印'

    def stem_stance(self, stem):
        return self.elem_stance(GAN_ELEM[stem])

    def elem_stance(self, el):
        """五行相对五档的立场；土区分“燥土 / 湿土”。

        优先级：use > favor > avoid > chou > neutral。use_god / chou
        缺省时只会返回 favor / avoid / neutral，与 v2 完全一致。
        """
        el = str(el).strip()
        if el in ('燥土', '湿土'):
            candidates = (el, '土')
        else:
            candidates = (el,)
        if self.use_god in candidates:
            return 'use'
        if any(c in self.favor for c in candidates):
            return 'favor'
        if any(c in self.avoid for c in candidates):
            return 'avoid'
        if any(c in self.chou for c in candidates):
            return 'chou'
        return 'neutral'

    def branch_stance(self, branch):
        el = EL[branch]
        if el == '土':
            return self.elem_stance('燥土' if branch in DRY_EARTH else '湿土')
        return self.elem_stance(el)

    def branch_adj(self, branch):
        group = self.elem_group(EL[branch])
        stance = self.branch_stance(branch)
        if stance == 'use':
            return BRANCH_USE_MAG
        if stance == 'chou':
            return -BRANCH_CHOU_MAG[group]
        if stance == 'neutral':
            return BRANCH_NEUTRAL
        mag = BRANCH_MAG[group]
        return mag if stance == 'favor' else -mag

    def year_stem_adj(self, stem):
        ten = self.ten_god_of(stem)
        group = self.group_of(ten)
        stance = self.stem_stance(stem)
        if stance == 'use':
            return STEM_ADJ_USE
        if stance == 'favor':
            return STEM_ADJ_FAVOR[group]
        if stance == 'avoid':
            return STEM_ADJ_AVOID[group]
        if stance == 'chou':
            return STEM_ADJ_CHOU[group]
        if group == '官杀' and ten == '七杀':
            return -0.05
        return STEM_ADJ_NEUTRAL[group]

    def year_branch_adj(self, branch):
        group = self.elem_group(EL[branch])
        stance = self.branch_stance(branch)
        if stance == 'use':
            return YEAR_BRANCH_USE
        if stance == 'chou':
            return -YEAR_BRANCH_CHOU[group]
        if stance == 'neutral':
            return YEAR_BRANCH_NEUTRAL
        mag = YEAR_BRANCH_MAG[group]
        return mag if stance == 'favor' else -mag

    def liuhe_adj(self, element):
        stance = self.elem_stance(element)
        if stance == 'neutral' and element in LIUHE_NEUTRAL_NEGATIVE:
            return LIUHE_ADJ['avoid']
        return LIUHE_ADJ[stance]

    # ---- 大运 ----

    @staticmethod
    def _parse_date(value):
        if isinstance(value, datetime.date):
            return value
        text = str(value).strip()
        try:
            return datetime.date.fromisoformat(text)
        except ValueError:
            return None

    @staticmethod
    def _range_tokens(text):
        out = []
        pattern = r'(\d{4})(?:[-/.](\d{1,2})(?:[-/.](\d{1,2}))?)?(?!\d)'
        for m in re.finditer(pattern, str(text)):
            y = int(m.group(1))
            mo = int(m.group(2)) if m.group(2) else None
            d = int(m.group(3)) if m.group(3) else None
            if mo is not None and not 1 <= mo <= 12:
                # “2020-2029”里的连字符是年份区间，不是月份。
                mo = None
                d = None
            if d is not None and not 1 <= d <= 31:
                d = None
            out.append((y, mo, d))
        return out

    def _parse_luck_cycles(self, data):
        raw = data.get('luck_cycles') or []
        cycles = []
        for item in raw:
            if isinstance(item, str):
                name, text = item, item
            else:
                name = str(item.get('name') or '')
                text = str(item.get('range') or name)
            tokens = self._range_tokens(text)
            start = None
            end = None
            if tokens:
                y, mo, d = tokens[0]
                start = datetime.date(y, mo or 1, d or 1)
            if len(tokens) >= 2:
                y, mo, d = tokens[1]
                if mo is None and d is None:
                    # “2020–2029”这类只写年份：边界取到下一年的 1 月 1 日。
                    end = datetime.date(y + 1, 1, 1)
                else:
                    end = datetime.date(y, mo or 1, d or 1)
            cycles.append({'name': name, 'start': start, 'end': end, 'range': text})

        switch = self._parse_date(data.get('luck_cycle_switch'))
        if switch:
            if len(cycles) >= 2:
                cycles[1]['start'] = switch
            elif cycles:
                cycles[0]['start'] = cycles[0]['start'] or switch

        for i, cyc in enumerate(cycles):
            if cyc['start'] is None:
                cyc['start'] = cycles[i - 1]['end'] if i else datetime.date(1900, 1, 1)
        # 用后一段的起点补齐前一段的终点，保证首尾相接。
        for i in range(len(cycles) - 1):
            cycles[i]['end'] = cycles[i + 1]['start']
        if cycles:
            cycles[-1]['end'] = None
        return cycles

    def luck_cycle_name(self, day):
        for cyc in self.luck_cycles:
            start, end = cyc['start'], cyc['end']
            if start is not None and day < start:
                continue
            if end is not None and day >= end:
                continue
            return cyc['name']
        if self.luck_cycles:
            return self.luck_cycles[0]['name']
        return ''

    def luck_cycle_ganzhi(self, name):
        for ch in str(name):
            if ch in GAN:
                stem = ch
                for ch2 in str(name)[str(name).index(ch) + 1:]:
                    if ch2 in ZHI:
                        return stem + ch2
                return stem
        return ''

    def luck_adjust(self, name):
        """大运地支主导十年走势：用支 +0.08、喜支 +0.05、忌支 −0.03、仇支 −0.02，中性看天干。"""
        gz = self.luck_cycle_ganzhi(name)
        if len(gz) != 2:
            return 0.0
        branch_stance = self.branch_stance(gz[1])
        if branch_stance == 'use':
            return 0.08
        if branch_stance == 'favor':
            return 0.05
        if branch_stance == 'avoid':
            return -0.03
        if branch_stance == 'chou':
            return -0.02
        stem_stance = self.stem_stance(gz[0])
        if stem_stance == 'use':
            return 0.045
        if stem_stance == 'favor':
            return 0.03
        if stem_stance == 'avoid':
            return -0.03
        if stem_stance == 'chou':
            return -0.02
        return 0.0


_loaded = load_profile()
PROFILE = Profile(_loaded)
