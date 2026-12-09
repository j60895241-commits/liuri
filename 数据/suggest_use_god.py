# -*- coding: utf-8 -*-
"""用神自动取用：调候优先 + 扶抑校验。

当命盘配置里没有显式 `use_god` 时，`bazi_profile.load_profile()` 会调用
本模块给出推荐，再交给评分引擎。规则：

1. **调候优先**：按月支季节先给候选——
   冬（亥子丑）→ 火暖局，夏（巳午未）→ 水润局，春（寅卯辰）→ 金修木，
   秋（申酉戌）→ 火炼金 / 水通关（金日主取火，其余取水）；
2. **扶抑校验**：按天干 + 藏干（月令加权）统计日主同党（比劫 + 印）与
   异党（食伤 + 财 + 官杀）的力量。身弱取印比，身强取财官食伤；
3. **冲突处理**：调候与扶抑取向不同时以调候为准，并在 `reason` 里说明理由。

输出 `use_god` / `favor`（生用神）/ `avoid`（克用神）/ `chou`（生忌神），
以及一句 `reason`。本模块不读写文件，也不依赖 `Profile`，可以单独调用。
"""

GAN = '甲乙丙丁戊己庚辛壬癸'
ZHI = '子丑寅卯辰巳午未申酉戌亥'
GAN_ELEM = dict(zip(GAN, '木木火火土土金金水水'))
ELEMENTS = ('木', '火', '土', '金', '水')

SHENG = {'木': '火', '火': '土', '土': '金', '金': '水', '水': '木'}  # 我生
KE = {'木': '土', '火': '金', '土': '水', '金': '木', '水': '火'}      # 我克

SEASON = {'寅': '春', '卯': '春', '辰': '春',
          '巳': '夏', '午': '夏', '未': '夏',
          '申': '秋', '酉': '秋', '戌': '秋',
          '亥': '冬', '子': '冬', '丑': '冬'}

CLIMATE_DESC = {
    '冬': '金寒水冷，喜火暖局',
    '夏': '火炎土燥，喜水润局',
    '春': '木气方盛，得金则成器',
    '秋': '金气当令，喜火炼金',
}

# 柱位权重：月令最重，日支次之。
POSITION_WEIGHT = {'year': 1.0, 'month': 2.0, 'day': 1.2, 'hour': 1.0}
# 藏干权重：本气 / 中气 / 余气。
HIDDEN_WEIGHT = (1.0, 0.5, 0.3)


def _bp():
    """延迟导入 bazi_profile，复用同一份干支 / 藏干表，避免重复维护。"""
    import bazi_profile
    return bazi_profile


def _pillars(data):
    raw = data.get('pillars') or {}
    out = {}
    for key in ('year', 'month', 'day', 'hour'):
        gz = str(raw.get(key, '')).strip()
        if len(gz) != 2 or gz[0] not in GAN or gz[1] not in ZHI:
            raise SystemExit('命盘配置 pillars.%s 需要“天干+地支”两字，实际：%r' % (key, gz))
        out[key] = gz
    return out


def _day_stem(data, pillars):
    master = str(data.get('day_master') or '').strip()
    stem = master[:1]
    if stem not in GAN:
        stem = pillars['day'][0]
    elif stem != pillars['day'][0]:
        raise SystemExit('day_master（%s）与日柱（%s）天干不一致' % (master, pillars['day']))
    return stem, GAN_ELEM[stem]


def _group(day_elem, other_elem):
    """目标五行相对日主的十神组。"""
    if other_elem == day_elem:
        return '比劫'
    if SHENG[day_elem] == other_elem:
        return '食伤'
    if KE[day_elem] == other_elem:
        return '财'
    if KE[other_elem] == day_elem:
        return '官杀'
    return '印'


def balances(data):
    """统计同党 / 异党力量，返回 (同党, 异党, 身强/身弱)。"""
    bp = _bp()
    pillars = _pillars(data)
    day_stem, day_elem = _day_stem(data, pillars)
    same = 0.0
    other = 0.0

    # 日主本身算一份比劫。
    same += 1.0

    # 其余三干。
    for key in ('year', 'month', 'hour'):
        stem = pillars[key][0]
        weight = 1.0
        group = _group(day_elem, bp.GAN_ELEM[stem])
        if group in ('比劫', '印'):
            same += weight
        else:
            other += weight

    # 四支藏干，按月令 / 日支加权。
    for key, gz in pillars.items():
        branch = gz[1]
        pos = POSITION_WEIGHT[key]
        for i, stem in enumerate(bp.HIDDEN[branch]):
            weight = pos * HIDDEN_WEIGHT[min(i, len(HIDDEN_WEIGHT) - 1)]
            group = _group(day_elem, bp.GAN_ELEM[stem])
            if group in ('比劫', '印'):
                same += weight
            else:
                other += weight

    strength = '身强' if same >= other else '身弱'
    return same, other, strength


def _group_scores(data):
    """各十神组的加权力量，用于身强时挑最有力的一层。"""
    bp = _bp()
    pillars = _pillars(data)
    _day_stem_value, day_elem = _day_stem(data, pillars)
    scores = {'比劫': 1.0, '印': 0.0, '食伤': 0.0, '财': 0.0, '官杀': 0.0}
    for key in ('year', 'month', 'hour'):
        group = _group(day_elem, bp.GAN_ELEM[pillars[key][0]])
        scores[group] += 1.0
    for key, gz in pillars.items():
        branch = gz[1]
        pos = POSITION_WEIGHT[key]
        for i, stem in enumerate(bp.HIDDEN[branch]):
            weight = pos * HIDDEN_WEIGHT[min(i, len(HIDDEN_WEIGHT) - 1)]
            scores[_group(day_elem, bp.GAN_ELEM[stem])] += weight
    return scores


def _climate_candidate(day_elem, month_branch):
    """调候候选五行 + 季节说明。"""
    season = SEASON[month_branch]
    if season == '春':
        return '金', season, '春木方盛，得金则成器'
    if season == '夏':
        return '水', season, '火炎土燥，喜水润局'
    if season == '冬':
        return '火', season, '金寒水冷，喜火暖局'
    # 秋：金旺，金日主喜火炼金，其余日主用水通关。
    if day_elem == '金':
        return '火', season, '秋金当令，喜火炼金'
    return '水', season, '金旺木凋，得水通关'


def _balance_candidate(day_elem, strength, scores, day_stem):
    """扶抑取向：身弱取印 / 比，身强取财 / 官杀 / 食伤里最有力的一层。"""
    if strength == '身弱':
        help_elem = next(el for el in ELEMENTS if SHENG[el] == day_elem)  # 印
        if scores['比劫'] > scores['印']:
            return day_elem, '比劫'
        return help_elem, '印'
    # 身强：财、官杀、食伤中取全局力量最大的一层；并列时按 官杀 > 财 > 食伤。
    order = ('官杀', '财', '食伤')
    best = max(order, key=lambda g: (scores[g], -order.index(g)))
    elem = {'财': KE[day_elem], '食伤': SHENG[day_elem],
            '官杀': next(el for el in ELEMENTS if KE[el] == day_elem)}[best]
    return elem, best


def _support(use_god):
    """用神配套：生用神（喜神）、克用神（忌神）、生忌神（仇神）。"""
    favor = next(el for el in ELEMENTS if SHENG[el] == use_god)
    avoid = next(el for el in ELEMENTS if KE[el] == use_god)
    chou = next(el for el in ELEMENTS if SHENG[el] == avoid)
    return favor, avoid, chou


def recommend(data):
    """给出一副命盘的自动用神推荐。

    返回 dict：use_god / favor / avoid / chou / reason / climate / balance /
    strength / same / other。字段可直接合并进命盘配置。
    """
    pillars = _pillars(data)
    day_stem, day_elem = _day_stem(data, pillars)
    month_branch = pillars['month'][1]
    same, other, strength = balances(data)
    scores = _group_scores(data)

    climate, season, climate_note = _climate_candidate(day_elem, month_branch)
    balance, balance_group = _balance_candidate(day_elem, strength, scores, day_stem)

    conflict = climate != balance
    use_god = climate if conflict else balance
    favor, avoid, chou = _support(use_god)

    reason = '%s%s生于%s月（%s），%s，调候首取%s' % (
        day_stem, day_elem, month_branch, season, climate_note, climate)
    reason += '；同党 %.2f、异党 %.2f，判为%s，扶抑倾向取%s（%s）' % (
        same, other, strength, balance, balance_group)
    if conflict:
        reason += '。两者取向冲突，按“调候优先”取%s，扶抑的%s只作参考' % (climate, balance)
    else:
        reason += '，调候与扶抑一致'

    return {
        'use_god': use_god,
        'favor': [favor],
        'avoid': [avoid],
        'chou': [chou],
        'reason': reason + '。',
        'climate': climate,
        'climate_season': season,
        'balance': balance,
        'balance_group': balance_group,
        'strength': strength,
        'same': round(same, 3),
        'other': round(other, 3),
    }


if __name__ == '__main__':
    import json
    import sys
    if len(sys.argv) > 1:
        with open(sys.argv[1], 'r', encoding='utf-8') as fh:
            payload = json.load(fh)
    else:
        import bazi_profile
        payload = bazi_profile.load_profile()
    result = recommend(payload)
    print(json.dumps(result, ensure_ascii=False, indent=1))
