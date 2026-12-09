# -*- coding: utf-8 -*-
"""把日/月/年运势写成完整描述（3–6 句），供 App 显示。

文案不写死性别、喜忌或具体命盘：五行吉凶一律按 profile 的 favor/avoid 推导，
神煞按日主天干与年支/日支动态计算。
"""
import hashlib

import bazi_profile as bp
import fortune_engine as fe

STEM_THEME = {
    '七杀': ["七杀临日，压力与硬仗直接顶到面前", "七杀当值，节奏被外部推着走"],
    '正官': ["正官临日，流程、审批与上级的事占主导", "正官坐日，规矩和体面比效率更要紧"],
    '偏印': ["偏印透出，脑子转得快但也容易想多", "偏印临日，心神不容易静下来"],
    '正印': ["正印临日，适合学习、复盘与见长辈", "正印坐日，宜稳不宜急，先把手上的事收口"],
    '比肩': ["比肩当值，同辈与合伙人的往来变多", "比肩坐日，资源和机会得靠自己扛起来"],
    '劫财': ["劫财临日，人情与利益容易搅在一起", "劫财当值，钱和人情都要多留一道手"],
    '食神': ["食神坐镇，手艺和判断是今天最值钱的东西", "食神临日，思路清楚、落地顺手"],
    '伤官': ["伤官透出，表达和洞察都很锋利", "伤官坐日，容易一针见血，也容易得罪人"],
    '偏财': ["偏财临日，信息差和机会流动得快", "偏财当值，适合布局和联络资源"],
    '正财': ["正财合身，进账与回款的信号比较明确", "正财坐日，适合谈钱、结算、落合同"],
}
CAREER = {
    '官杀': "事业上适合谈条件、直面难缠的事，但别把话说死",
    '印': "事业上适合走流程、补文书，忌越权抢跑",
    '食伤': "事业上输出与谈判都顺，适合把方案推下去",
    '财': "事业上资源与人脉活跃，适合联络和布局",
    '比劫': "事业上团队与同辈往来多，先把利益边界划清",
}


def group_of(ten):
    return fe.PROFILE.group_of(ten)


def pick(date, n, salt=""):
    h = int(hashlib.md5((date + salt).encode()).hexdigest(), 16)
    return n[h % len(n)]


def element_line(element, favor, avoid, neutral):
    """按五档在“用 / 喜 / 忌 / 仇 / 中性”措辞里选一句。"""
    stance = fe.PROFILE.elem_stance(element)
    if stance == 'use':
        return f"{element}气为用神，最合命局，适合借势推进"
    if stance == 'favor':
        return favor
    if stance == 'avoid':
        return avoid
    if stance == 'chou':
        return f"{element}气为仇神，略有牵制，别硬推"
    return neutral


def _is_storage_clash(rel):
    if not rel.endswith('冲'):
        return False
    zhis = [c for c in rel if c in fe.ZHI]
    return len(zhis) >= 2 and all(z in bp.STORAGE for z in zhis)


def rel_sentences(rels):
    out = []
    for r in rels:
        if r.startswith('伏吟'):
            out.append("同类的事容易重复出现，旧事重提")
        elif '三刑' in r:
            out.append("三刑齐动，合作与签约容易生变")
        elif _is_storage_clash(r):
            out.append("双库相冲，钱进钱出都大，赚到先落袋")
        elif r.endswith('冲·月令'):
            out.append("与月令相冲，节奏容易被外部打乱")
        elif r.endswith('冲·流年'):
            out.append("与流年相冲，计划容易临时改道")
        elif r.endswith('合·月令'):
            out.append("与月令相合，做事容易找到人接应")
        elif '三合' in r or '三会' in r:
            el = r[-2] if r.endswith('局') else ''
            out.append(element_line(el,
                                    f"{el}局汇聚，气场顺手，适合推进",
                                    f"{el}局成势，偏燥偏耗，别硬扛",
                                    f"{el}局成形，事情被推着走"))
        elif r.endswith('冲'):
            out.append("奔波与临时变动偏多，行程留点缓冲")
        elif r.endswith('合'):
            out.append("人际之间容易搭上线，适合沟通和引荐")
        elif r.endswith('害'):
            out.append("暗处的小摩擦和误会不会少")
        elif r.endswith('破'):
            out.append("小破耗难免，别在细节上省过头")
    seen = set()
    res = []
    for s in out:
        if s not in seen:
            seen.add(s)
            res.append(s)
    return res[:2]


def money(d, rels):
    j = ' '.join(rels)
    ten = d['stem_ten_god']
    if any(_is_storage_clash(r) for r in rels):
        return "财库被冲开，大进大出，赚到先落袋"
    is_wealth_ju = False
    for r in rels:
        if '三合' in r or '三会' in r:
            el = r[-2] if r.endswith('局') else ''
            if fe.PROFILE.elem_group(el) == '财':
                is_wealth_ju = True
    if group_of(ten) == '财' or is_wealth_ju:
        return "进账与回款信号较明确，适合收钱和结算"
    if group_of(ten) == '比劫':
        return "分利与开销偏多，大额支出先缓一缓"
    return "收支平稳，按自己的节奏走"


ORGAN = {'木': '肝胆与筋骨', '火': '心血管、睡眠与眼睛', '土': '脾胃与消化', '金': '肺、呼吸道与皮肤', '水': '肾、泌尿与腰'}


def health(day_branch, rels):
    el = bp.EL[day_branch]
    stance = fe.PROFILE.branch_stance(day_branch)
    if stance == 'use':
        return f"{el}气为用神，状态最顺，{ORGAN[el]}仍要保养"
    if stance == 'avoid':
        return f"{el}气偏旺且为忌，留意{ORGAN[el]}，少透支"
    if stance == 'favor':
        return f"{el}气为喜，状态相对顺，{ORGAN[el]}仍要保养"
    if stance == 'chou':
        return f"{el}气为仇神，略有牵制，留意{ORGAN[el]}"
    if any(r.endswith('冲') or r.endswith('害') for r in rels):
        return "奔波应酬偏多，注意颈肩和肠胃"
    return "状态平稳，别熬夜就行"


def love(rels):
    j = ' '.join(rels)
    if any(r.endswith('合·月令') or r.endswith('合·流年') for r in rels):
        return "关系里容易有人主动靠近，适合把话说开"
    if '冲' in j or '害' in j:
        return "容易因小事起摩擦，少说多听"
    return "感情平平，顺其自然"


def day_detail(d):
    date = d['date']
    ten = d['stem_ten_god']
    br = d['ganzhi'][1]
    rels = d['branch_relations']
    st = pick(date, STEM_THEME[ten], 'stem')
    rels_s = rel_sentences(rels)
    parts = [st + "。"]
    if rels_s:
        parts.append("；".join(rels_s) + "。")
    parts.append(CAREER[group_of(ten)] + "；")
    parts.append(money(d, rels) + "。")
    parts.append("健康上，" + health(br, rels) + "；感情上，" + love(rels) + "。")
    return "".join(parts)


MONTH_THEME = {
    '七杀': '官杀当令，压力与规则并行。',
    '正官': '官杀当令，流程与机构的事偏多。',
    '偏印': '印星当令，认知抬升但落地偏慢。',
    '正印': '印星当令，适合蓄力与复盘。',
    '比肩': '比劫当令，合作与分利的事多。',
    '劫财': '劫财当令，人情与利益容易纠缠。',
    '食神': '食伤当令，手艺与判断最值钱。',
    '伤官': '食伤当令，表达锋利、宜谈判输出。',
    '偏财': '财星当令，进财与回款机会多。',
    '正财': '财星当令，收入与资源主动靠近。',
}


def month_detail(mgz, rels, avg, level, good, bad):
    ten = fe.ten_god(mgz[0])
    br = mgz[1]
    s = "%s月，%s当令" % (mgz, ten)
    if rels:
        s += "，与命局%s" % '、'.join(rels)
    s += "。"
    s += "月均 %s（%s），%d 个发力日、%d 个避坑日。" % (avg, level, good, bad)
    if level in ('大顺', '顺遂', '小顺'):
        s += "整体偏顺，适合把重要的事往前推：签约、谈判、收款都挑发力日做。"
    elif level in ('需蓄力', '宜收敛', '起伏大'):
        s += "整体偏紧，宜守不宜攻，先保住现金流和身体，别在这段时间做大额垫资。"
    else:
        s += "节奏平稳，按既定计划推进即可，注意作息与账目。"
    stance = fe.PROFILE.branch_stance(br)
    if stance == 'use':
        s += "当月地支为用神，是相对最顺手的时候。"
    elif stance == 'avoid':
        s += "当月地支为忌，多留意作息与节奏，别硬撑。"
    elif stance == 'favor':
        s += "当月地支为喜，是相对顺手的时候。"
    elif stance == 'chou':
        s += "当月地支为仇神，略有牵制，按节奏来。"
    return s


YEAR_EXTRA = {
    '七杀': '事业上适合借势攻坚，忌硬碰硬。',
    '正官': '事业上宜走正式流程、维护关系。',
    '偏印': '事业上宜蓄势与打磨，忌盲目扩张。',
    '正印': '适合学习、复盘与养能量。',
    '比肩': '合作与分利的事多，账要算清。',
    '劫财': '人情与利益纠缠，防被分利。',
    '食神': '手艺与判断变现最顺，适合推进与收钱。',
    '伤官': '表达与洞察锋利，宜谈判输出。',
    '偏财': '进财与回款机会多，落袋为安。',
    '正财': '收入与资源主动靠近，注意留存率。',
}


def year_detail(ygz, rels, avg, level, good, bad, cycles, note):
    ten = fe.ten_god(ygz[0])
    s = "%s年，%s当值。" % (ygz, ten)
    s += YEAR_EXTRA[ten]
    if rels:
        s += "与命局%s。" % '、'.join(rels)
    s += "大运：%s%s。" % ('、'.join(cycles), ('，' + note) if note else '')
    s += "全年均分 %s（%s），%d 个大顺日、%d 个避坑日。" % (avg, level, good, bad)
    if level in ('顺遂', '小顺'):
        s += "整体偏顺，适合把重要布局往前推，关键节点敢下注但别上满杠杆。"
    elif level in ('宜收敛', '起伏大', '需蓄力'):
        s += "整体偏紧，宜守成、清账、养身体，重大决策多留一手。"
    else:
        s += "节奏平稳，按计划推进即可。"
    s += "财运上守住留存率，健康上把睡眠和脾胃放在前面，感情上少消耗、多同频。"
    return s


# ===== 四维（事业 / 财运 / 健康 / 感情），点明干支、流月、流年的影响 =====

def _has(rels, *keys):
    j = ' '.join(rels)
    return any(k in j for k in keys)


def _shensha(branch):
    return fe.shensha(branch)


def _career(d):
    ten = d['stem_ten_god']
    gz = d['ganzhi']
    rels = d['branch_relations']
    br = gz[1]
    role = {
        '七杀': '七杀当值，指标与硬仗压在面前，适合谈条件、直面难缠的事，但别把话说死',
        '正官': '正官当值，规则、审批与上级的事占主导，适合走正式流程、维护关系',
        '偏印': '偏印当值，脑子快但容易内耗，适合推演方案，重要决定先放一放',
        '正印': '正印当值，宜打磨方案、补文书、做复盘，别急着抢跑',
        '比肩': '比肩当值，团队与同辈的事多，先把分工和利益边界说清',
        '劫财': '劫财当值，合作里容易掺进人情和利益，先小人后君子',
        '食神': '食神当值，输出、交付与谈判都顺，适合把方案推下去',
        '伤官': '伤官当值，表达与洞察都锋利，适合谈判输出，但防口舌',
        '偏财': '偏财当值，商务与合作机会走动多，适合联络资源、谈分成',
        '正财': '正财当值，适合谈结算、落合同，把口头的事写成字据',
    }[ten]
    s = "%s日，%s。" % (gz, role)
    ctx = []
    if _has(rels, '冲·月令'):
        ctx.append("今日与流月%s相冲，节奏容易被临时打乱，重要安排留缓冲" % d['month_gz'][1])
    elif _has(rels, '冲·流年'):
        ctx.append("今日与流年%s相冲，计划容易改道，别把话说绝" % d['year_gz'][1])
    if _has(rels, '合·月令'):
        ctx.append("与流月相合，做事容易找到人接应")
    ss = _shensha(br)
    if '文昌' in ss:
        ctx.append("%s为文昌日，写材料、做方案、学习效率高" % br)
    if '驿马' in ss:
        ctx.append("%s为驿马日，外出与跑动的事偏多" % br)
    for r in rels:
        if '三合' in r or '三会' in r:
            el = r[-2] if r.endswith('局') else ''
            ctx.insert(0, element_line(el,
                                        f"命局{el}气成局，节奏顺手，适合借势推进",
                                        f"命局{el}气成局，偏燥偏耗，推进时注意体力",
                                        f"命局{el}气成局，事情被推着走，按节奏来"))
            break
    if ctx:
        s += "；".join(ctx) + "。"
    return s


def _money(d):
    ten = d['stem_ten_god']
    rels = d['branch_relations']
    mgz = d['month_gz']
    ygz = d['year_gz']
    if any(_is_storage_clash(r) for r in rels):
        s = "双库相冲，钱进钱出都大，赚到先落袋，别急着再投。"
    elif group_of(ten) == '财':
        s = "%s临日，进账、回款与报价的信号比较明确，适合收钱和结算。" % ten
    elif group_of(ten) == '比劫':
        s = "比劫临日，分利与开销偏多，大额支出先缓一缓，钱要算清。"
    else:
        s = "今日不是财星主导，收支以稳为主，按既定预算走。"
    extra = []
    mz = mgz[1]
    m_stance = fe.PROFILE.branch_stance(mz)
    if m_stance == 'use':
        extra.append("流月%s气为用神，财路和现金流最顺" % bp.EL[mz])
    elif m_stance == 'favor':
        extra.append("流月%s气为喜，财路和现金流相对活络" % bp.EL[mz])
    elif m_stance == 'avoid':
        extra.append("流月%s气为忌，耗财和冲动消费要防" % bp.EL[mz])
    elif m_stance == 'chou':
        extra.append("流月%s气为仇神，开销上多留一道手" % bp.EL[mz])
    yz = ygz[1]
    y_stance = fe.PROFILE.branch_stance(yz)
    if y_stance == 'use':
        extra.append("流年%s气为用神，适合把资源往回收" % bp.EL[yz])
    elif y_stance == 'favor':
        extra.append("流年%s气为喜，适合把资源往回收" % bp.EL[yz])
    elif y_stance == 'avoid':
        extra.append("流年%s气为忌，回款节奏可能偏慢" % bp.EL[yz])
    elif y_stance == 'chou':
        extra.append("流年%s气为仇神，回款别催得太急" % bp.EL[yz])
    if extra:
        s += "；".join(extra) + "。"
    return s


def _health(d):
    br = d['ganzhi'][1]
    el = bp.EL[br]
    rels = d['branch_relations']
    stance = fe.PROFILE.branch_stance(br)
    if stance == 'use':
        s = "日支%s属%s且为用神，状态最顺，%s仍别透支。" % (br, el, ORGAN[el])
    elif stance == 'avoid':
        s = "日支%s属%s且为忌，今天多留意%s。" % (br, el, ORGAN[el])
    elif stance == 'favor':
        s = "日支%s属%s且为喜，状态相对顺，%s仍别透支。" % (br, el, ORGAN[el])
    elif stance == 'chou':
        s = "日支%s属%s且为仇神，稍有牵制，留意%s。" % (br, el, ORGAN[el])
    else:
        s = "日支%s属%s，今天多留意%s。" % (br, el, ORGAN[el])
    if any(r.endswith('冲') or r.endswith('刑') or r.endswith('害') for r in rels):
        s += "有冲刑，奔波与筋骨劳损要当心，别硬扛。"
    yz = d['year_gz'][1]
    y_stance = fe.PROFILE.branch_stance(yz)
    if y_stance == 'use':
        s += "流年%s气为用神，身体状态最稳，仍注意别过度消耗。" % bp.EL[yz]
    elif y_stance == 'avoid':
        s += "流年%s气为忌，作息和情绪都容易上头，少熬夜。" % bp.EL[yz]
    elif y_stance == 'favor':
        s += "流年%s气为喜，身体状态相对稳，注意别过度消耗。" % bp.EL[yz]
    elif y_stance == 'chou':
        s += "流年%s气为仇神，作息上多留一点余量。" % bp.EL[yz]
    return s


def _love(d):
    br = d['ganzhi'][1]
    rels = d['branch_relations']
    ss = _shensha(br)
    parts = []
    if any(r.endswith('合·月令') or r.endswith('合·流年') for r in rels):
        parts.append("日支与流月/流年相合，关系里容易有人主动靠近，适合把话说开")
    elif '害' in ' '.join(rels) or any(r.endswith('冲') and '月令' not in r and '流年' not in r for r in rels):
        parts.append("日支受冲或受害，容易因小事起摩擦，少说多听")
    elif any(r.startswith('伏吟') for r in rels):
        parts.append("日支伏吟，旧事旧人容易被重新提起，别翻旧账")
    else:
        parts.append("感情平平，顺其自然，别为小情绪消耗能量")
    if '桃花' in ss:
        parts.append("%s为桃花日，社交场合容易遇到聊得来的人" % br)
    if '天乙贵人' in ss:
        parts.append("%s为天乙贵人日，遇事容易有人帮一把" % br)
    return "；".join(parts) + "。"


def day_dimensions(d):
    return {
        'career': _career(d),
        'money': _money(d),
        'health': _health(d),
        'love': _love(d),
    }


def month_dimensions(mgz, rels, level):
    ten = fe.ten_god(mgz[0])
    mz = mgz[1]
    role = {
        '七杀': '压力与硬仗偏多，适合攻坚，别硬碰',
        '正官': '流程与机构的事多，走正式手续更顺',
        '偏印': '认知抬升但落地偏慢，宜蓄势',
        '正印': '适合复盘养能量，防拖延',
        '比肩': '合作与分利的事多，账要算清',
        '劫财': '人情与利益易纠缠，防被分利',
        '食神': '手艺与判断值钱，推进最顺',
        '伤官': '表达锋利宜谈判，防口舌',
        '偏财': '进财机会多，落袋为安',
        '正财': '收入与资源主动靠近，注意留存',
    }[ten]
    stance = fe.PROFILE.branch_stance(mz)
    if stance == 'use':
        money = "财路最顺"
    elif stance == 'favor':
        money = "财路偏旺"
    elif stance == 'avoid':
        money = "偏紧、宜控支出"
    elif stance == 'chou':
        money = "略有牵制、宜控支出"
    else:
        money = "收支平稳"
    el = bp.EL[mz]
    if stance == 'use':
        health = "%s气为用神，状态最顺，%s仍要保养" % (el, ORGAN[el])
    elif stance == 'avoid':
        health = "%s气为忌，留意%s" % (el, ORGAN[el])
    elif stance == 'favor':
        health = "%s气为喜，状态相对稳，%s仍要保养" % (el, ORGAN[el])
    elif stance == 'chou':
        health = "%s气为仇神，稍有牵制，留意%s" % (el, ORGAN[el])
    else:
        health = "作息规律即可"
    love = "有人主动靠近，适合沟通" if any('合' in r for r in rels) else (
        "容易起摩擦，少说多听" if any(k in ' '.join(rels) for k in ('冲', '刑', '害')) else "感情平稳")
    return {
        'career': "%s月，%s当令，%s；%s。" % (mgz, ten, role, '节奏偏紧' if level in ('宜收敛', '起伏大', '需蓄力') else '整体可推进'),
        'money': "%s。月内把大额支出和收款都排在发力日。" % money,
        'health': "%s。" % health,
        'love': "%s。" % love,
    }


def year_dimensions(ygz, rels, level):
    ten = fe.ten_god(ygz[0])
    role = {
        '七杀': '压力与机会并存，借势攻坚',
        '正官': '规则与流程之年，走正式路径',
        '偏印': '认知抬升、落地偏慢，宜蓄势',
        '正印': '养能量、做复盘的一年',
        '比肩': '合作分利多，账要算清',
        '劫财': '人情利益纠缠，防被分利',
        '食神': '手艺变现、财路打开',
        '伤官': '表达与谈判锋利，防口舌',
        '偏财': '进财机会多，落袋为安',
        '正财': '收入主动靠近，注意留存',
    }[ten]
    return {
        'career': "%s年%s当值，%s。" % (ygz, ten, role),
        'money': "全年守住留存率，%s。" % ('适合把利润落袋、少上杠杆' if level in ('宜收敛', '起伏大', '需蓄力') else '可适度放大，但别满仓'),
        'health': "把睡眠和脾胃放在前面，%s。" % ('少熬夜、少硬扛' if level in ('宜收敛', '起伏大', '需蓄力') else '保持规律即可'),
        'love': "少消耗、多同频，重要关系上多一点耐心。",
    }


def hidden_sentence(d):
    """点出日支藏干里的财星 / 用神，例如「辰中藏癸，财星入库」。"""
    branch = d['ganzhi'][1]
    items = d.get('hidden') or fe.hidden_of(branch)
    use_part = None
    wealth_part = None
    for item in items:
        ten = item['ten_god']
        group = group_of(ten)
        if fe.PROFILE.stem_stance(item['stem']) == 'use':
            use_part = f"{branch}中藏{item['stem']}，用神暗藏"
        elif group == '财' and wealth_part is None:
            where = '财星入库' if branch in bp.STORAGE else '财星暗藏'
            wealth_part = f"{branch}中藏{item['stem']}，{where}"
    parts = []
    for part in (use_part, wealth_part):
        if part and part not in parts:
            parts.append(part)
    return "；".join(parts[:2])


def day_aura(d):
    ten = d['stem_ten_god']
    rels = d['branch_relations']
    st = pick(d['date'], STEM_THEME[ten], 'stem')
    rs = rel_sentences(rels)
    s = st + "。"
    if rs:
        s += "；".join(rs) + "。"
    hs = hidden_sentence(d)
    if hs:
        s += hs + "。"
    return s
