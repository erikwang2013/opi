#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""全国地名、政务与机构名称词库（gen_extra_phrases 的追加层）。

来源：xiangyuecn/AreaCity-JsSpider-StatsGov（MIT）的四级区划 CSV（省市区乡镇，
带拼音）。数据是简体的，pinyin 列按字空格分隔；本模块补上行政区后缀的拼音，
并对全国地名常见的多音字做统一校正（都/朝/什/藏/地/曾/厦/堡/涌/行/乐/六合等）。

政企机构名分两部分：
- `data/raw/org_terms.tsv`：项目自撰的通用机构名（人民政府/公安局/人民法院/…）；
- 由省/市/县三级区划名与机构后缀组合出的名称（北京市人民政府、XX县公安局…），
  只取 10 个省级、10 个地级、4 个县级常用后缀。

层序：作为 gen_extra_phrases 的**批量段尾**追加（低于 simp 与既有批量层），
不改既有排序门禁。逐条校验拼音音节（pinyin.rs SYLLABLES），不合法直接 FATAL。
"""
import csv
import hashlib
import io
import urllib.request
from pathlib import Path

from hanzi_freq import is_cjk

ROOT = Path(__file__).resolve().parent.parent
ORG_TSV = ROOT / "data" / "raw" / "org_terms.tsv"
ORG_ROWS = 232

PLACE_COMMIT = "c6c6e35bea3066d674efe2cded189dc57a86e7d8"
PLACE_URL = (
    "https://raw.githubusercontent.com/xiangyuecn/AreaCity-JsSpider-StatsGov/"
    f"{PLACE_COMMIT}/src/%E9%87%87%E9%9B%86%E5%88%B0%E7%9A%84%E6%95%B0%E6%8D%AE/"
    "ok_data_level4.csv"
)
PLACE_SHA256 = "2bdaeef67fd6e4ade5aa8fba6b5fd2e72f140bb5691da7c42b67d32fe35e1001"
PLACE_ROWS = 42826

SKIP_WORDS = {"国外"}
SKIP_PROVINCES = {"国外", "台湾省", "香港特别行政区", "澳门特别行政区"}

# 行政区后缀 = 民族名 + 行政级别；先按最长片段贪心切分（如「彝族苗族乡」）。
ETH = {
    "瑶族": "yaozu", "回族": "huizu", "满族": "manzu", "彝族": "yizu",
    "苗族": "miaozu", "蒙古族": "mengguzu", "畲族": "shezu", "藏族": "zangzu",
    "土家族": "tujiazu", "朝鲜族": "chaoxianzu", "布依族": "buyizu",
    "哈萨克族": "hasakezu", "侗族": "dongzu", "白族": "baizu",
    "傈僳族": "lisuzu", "水族": "shuizu", "黎族": "lizu", "壮族": "zhuangzu",
    "羌族": "qiangzu", "傣族": "daizu", "哈尼族": "hanizu", "门巴族": "menbazu",
    "塔吉克族": "tajikezu", "达斡尔族": "dawoerzu", "赫哲族": "hezhezu",
    "维吾尔族": "weiwuerzu", "佤族": "wazu", "拉祜族": "lahuzu",
    "阿昌族": "achangzu", "珞巴族": "luobazu", "纳西族": "naxizu",
    "仡佬族": "gelaozu", "布朗族": "bulangzu", "土族": "tuzu",
    "撒拉族": "salazu", "柯尔克孜族": "keerkezizu", "鄂温克族": "ewenkezu",
    "鄂伦春族": "elunchunzu", "仫佬族": "mulaozu", "毛南族": "maonanzu",
    "锡伯族": "xibozu", "俄罗斯族": "eluosizu", "塔塔尔族": "tataerzu",
    "乌孜别克族": "wuzibiekezu", "基诺族": "jinuozu", "德昂族": "deangzu",
    "独龙族": "dulongzu", "怒族": "nuzu", "普米族": "pumizu",
    "裕固族": "yuguzu", "保安族": "baoanzu", "东乡族": "dongxiangzu",
    "景颇族": "jingpozu",
}
TAIL = {
    "街道": "jiedao", "民族乡": "minzuxiang", "自治县": "zizhixian",
    "自治州": "zizhizhou", "自治旗": "zizhiqi", "特别行政区": "tebiexingzhengqu",
    "自治区": "zizhiqu", "地区": "diqu", "林区": "linqu", "乡": "xiang",
    "镇": "zhen", "县": "xian", "区": "qu", "市": "shi", "省": "sheng",
    "盟": "meng", "旗": "qi", "": "",
}
SPECIAL_SUFFIX = {
    "鄂温克民族乡": "ewenkeminzuxiang",
    "达斡尔鄂温克民族乡": "dawoerewenkeminzuxiang",
    "朝鲜民族乡": "chaoxianminzuxiang",
    "达斡尔民族乡": "dawoerminzuxiang",
    "鄂伦春民族乡": "elunchunminzuxiang",
    "各族自治县": "gezuzizhixian",
    "门巴民族乡": "menbaminzuxiang",
    "珞巴民族乡": "luobaminzuxiang",
    "维吾尔自治区": "weiwuerzizhiqu",
    "布依乡": "buyixiang",
    "哈萨克自治县": "hasakezizhixian",
    "蒙古自治州": "mengguzizhizhou",
    "柯尔克孜自治州": "keerkezi zizhizhou".replace(" ", ""),
    "塔吉克自治县": "tajikezizhixian",
    "哈萨克自治州": "hasakezizhizhou",
    "锡伯自治县": "xibozizhixian",
    "蒙古自治县": "mengguzizhixian",
}

# 全国地名统一读法（只列在区划名里稳定偏离通用读音的字）。
CHAR_FIX = {
    "都": "du", "朝": "chao", "什": "shi", "藏": "zang", "地": "di",
    "曾": "zeng", "厦": "xia", "柏": "bai", "咀": "zui", "褚": "chu",
    "翟": "zhai", "莞": "guan", "莎": "sha", "仔": "zai", "朴": "pu",
    "沌": "zhuan", "露": "lu", "栅": "zha",
}
# 前缀级多音：民乐（lè）、大王（dà wáng）、通什（tōng zà，海南旧称）。
PREFIX_FIX = {
    "民乐": ("min", "le"),
    "大王": ("da", "wang"),
    "通什": ("tong", "za"),
}
# 个别地名的县级/镇级读法（含 rime-ice/当地区划高频异读）。
WORD_FIX = {
    "六十八团长丰镇": "liushibatuanchangfengzhen",
    "长毛岭乡": "changmaolingxiang",
    "黄陂镇": ("huangpizhen", "huangbeizhen"),
    "六合彝族乡": "liuheyizuxiang",
    "六合街道": ("luhejiedao", "liuhejiedao"),
    "六合镇": ("luhezhen", "liuhezhen"),
    "重固镇": "chongguzhen",
    "罗布泊镇": "luobupozhen",
    "谢家堡乡": "xiejiapuxiang",
    "高家堡乡": "gaojiapuxiang",
    "隆家堡乡": "longjiapuxiang",
    "吴家堡街道": "wujiapuxiang",
    "河西堡镇": "hexibuzhen",
    "堡镇": "buzhen",
    "红寺堡区": "hongsibuqu",
    "吴堡县": "wubuxian",
    "东涌镇": "dongchongzhen",
    "葵涌街道": "kuichongjiedao",
    "麻涌镇": "machongzhen",
    "大涌镇": "dachongzhen",
    "铁涌镇": "tiechongzhen",
    "霞涌街道": "xiachongjiedao",
    "徐行镇": "xuhangzhen",
    "庄行镇": "zhuanghangzhen",
    "高行镇": "gaohangzhen",
    "杨行镇": "yanghangzhen",
    "庙行镇": "miaohangzhen",
    "殷行街道": "yinhangjiedao",
    "竹行街道": "zhuhangjiedao",
    "大柳行镇": "daliuhangzhen",
    "柳行街道": "liuhangjiedao",
    "中行镇": "zhonghangzhen",
    "闵行区": "minhangqu",
    "大栅栏街道": "dashilanjiedao",
    "大栅栏": "dashilan",
    "峒河街道": "donghejiedao",
    "浒湾镇": "xuwanzhen",
    "解州镇": "haizhouzhen",
    "贲红镇": "benhongzhen",
    "溱潼镇": "qintongzhen",
    "东峤镇": "dongjiaozhen",
    "太姥山镇": "taimushanzhen",
    "召陵区": "shaolingqu",
    "召陵镇": "shaolingzhen",
    "涴市镇": "yuanshizhen",
    "隽水镇": "juanshuizhen",
    "南调街道": "nandiaojiedao",
    "浰源镇": "lianyuanzhen",
    "校椅镇": "xiaoyizhen",
    "六硍镇": "liukenzhen",
    "蔈草镇": "piaocaozhen",
    "茜草街道": "qiancaojiedao",
    "咯尔乡": "geerxiang",
    "大磏镇": "daqianzhen",
    "畹町镇": "wandingzhen",
    "枹罕镇": "fuhanzhen",
    "癿藏镇": "biezangzhen",
}

PROVINCE_AG = [
    ("人民政府", "renminzhengfu"), ("公安厅", "gonganting"),
    ("高级人民法院", "gaojirenminfayuan"), ("人民检察院", "renminjianchayuan"),
    ("人民医院", "renminyiyuan"), ("教育厅", "jiaoyuting"),
    ("财政厅", "caizhengting"), ("税务局", "shuiwuju"),
    ("市场监督管理局", "shichangjianduguanliju"),
    ("人力资源和社会保障厅", "renliziyuanheshehuibaozhangting"),
]
MUNICIPALITY_AG = [
    ("人民政府", "renminzhengfu"), ("公安局", "gonganju"),
    ("高级人民法院", "gaojirenminfayuan"), ("人民检察院", "renminjianchayuan"),
    ("人民医院", "renminyiyuan"), ("教育委员会", "jiaoyuweiyuanhui"),
    ("财政局", "caizhengju"), ("税务局", "shuiwuju"),
    ("市场监督管理局", "shichangjianduguanliju"),
    ("人力资源和社会保障局", "renliziyuanheshehuibaozhangju"),
]
PREFECTURE_AG = [
    ("公安局", "gonganju"), ("中级人民法院", "zhongjirenminfayuan"),
    ("人民检察院", "renminjianchayuan"), ("人民医院", "renminyiyuan"),
    ("教育局", "jiaoyuju"), ("财政局", "caizhengju"), ("税务局", "shuiwuju"),
    ("市场监督管理局", "shichangjianduguanliju"),
    ("人力资源和社会保障局", "renliziyuanheshehuibaozhangju"),
]
COUNTY_AG = [
    ("人民政府", "renminzhengfu"), ("公安局", "gonganju"),
    ("人民医院", "renminyiyuan"), ("教育局", "jiaoyuju"),
]
MUNICIPALITIES = {"北京市", "天津市", "上海市", "重庆市"}
COUNTY_ENDINGS = ("县", "区", "市", "旗", "自治县", "自治旗", "林区", "特区")

T_FINE, T_TOWN, T_ORG, T_COMPOSITE = 1800, 1500, 2000, 1300
# 2027-01-02：区划短名（去掉 省/市/区/县/街道/镇/乡 后缀，如 西丽街道 → 西丽）
# 补进地名层；用户输入的很多地名是不带行政后缀的短名。频档最低，不挤常用词。
T_BARE = 1200


def _fetch() -> str:
    with urllib.request.urlopen(PLACE_URL, timeout=180) as r:
        data = r.read()
    got = hashlib.sha256(data).hexdigest()
    if got != PLACE_SHA256:
        raise RuntimeError(f"区划 CSV 摘要不符：期望 {PLACE_SHA256}，实得 {got}")
    return data.decode("utf-8-sig")


def _suffix_py(s: str) -> str:
    if s in SPECIAL_SUFFIX:
        return SPECIAL_SUFFIX[s]
    if not s:
        return ""
    out, i = [], 0
    tokens = sorted([k for k in list(ETH) + list(TAIL) if k], key=len, reverse=True)
    while i < len(s):
        for tok in tokens:
            if s.startswith(tok, i):
                out.append(ETH.get(tok) or TAIL[tok])
                i += len(tok)
                break
        else:
            raise RuntimeError(f"未知行政区后缀片段：{s!r} @ {i}")
    return "".join(out)


def _name_py(name: str, raw_py: str) -> list[str]:
    toks = raw_py.split()
    if len(toks) != len(name):
        raise RuntimeError(f"拼音与字不对齐：{name!r} -> {raw_py!r}")
    out = []
    for ch, tok in zip(name, toks):
        t = {"lue": "lve", "nue": "nve"}.get(tok, tok)
        out.append(CHAR_FIX.get(ch, t))
    for prefix, fixed in PREFIX_FIX.items():
        if name.startswith(prefix):
            out[: len(prefix)] = fixed
    return out


def _load_rows() -> list[dict]:
    text = _fetch()
    rows = list(csv.DictReader(io.StringIO(text)))
    if len(rows) != PLACE_ROWS:
        raise RuntimeError(f"区划 CSV 行数 {len(rows)} != pin {PLACE_ROWS}")
    return rows


def _org_rows() -> list[tuple[str, str]]:
    rows = []
    for i, line in enumerate(ORG_TSV.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        cols = line.split("\t")
        if len(cols) != 2:
            raise RuntimeError(f"{ORG_TSV.name}:{i} 列数 != 2")
        rows.append((cols[0], cols[1]))
    if len(rows) != ORG_ROWS:
        raise RuntimeError(f"{ORG_TSV.name} 行数 {len(rows)} != pin {ORG_ROWS}")
    return rows


def load_terms(syls: set, is_trad, key_ok, counter) -> list[tuple[str, str, int]]:
    """→ [(word, pinyin, freq_tier)]，供 gen_extra_phrases 的 prep_curated 校验。"""
    rows = _load_rows()
    by_id = {r["id"]: r for r in rows}

    def province_of(r: dict) -> str:
        cur = r
        seen = set()
        while cur["pid"] != "0" and cur["pid"] in by_id and cur["id"] not in seen:
            seen.add(cur["id"])
            cur = by_id[cur["pid"]]
        return cur["ext_name"]

    place_py: dict[str, set[str]] = {}
    bare_py: dict[str, set[str]] = {}
    word_freq: dict[str, int] = {}
    root_of: dict[str, str] = {}
    for r in rows:
        word, name = r["ext_name"], r["name"]
        if word in SKIP_WORDS or not word or not all(is_cjk(c) for c in word):
            counter["skip"] += 1
            continue
        if any(is_trad(c) for c in word):
            counter["trad"] += 1
            continue
        suffix = word[len(name):]
        pinyins = ["".join(_name_py(name, r["pinyin"])) + _suffix_py(suffix)]
        fix = WORD_FIX.get(word)
        if fix is not None:
            pinyins = [fix] if isinstance(fix, str) else list(fix)
        for py in pinyins:
            if not key_ok(py, syls):
                raise RuntimeError(f"地名拼音非法（不在 SYLLABLES）：{word!r} -> {py!r}")
            place_py.setdefault(word, set()).add(py)
        # 短名（不带行政后缀）：2–12 字纯汉字，读音按 name 逐字注音；WORD_FIX 若给
        # 了多读（如 六合街道），短名取第一读。
        bare = name.strip()
        if (suffix and bare and bare != word and 2 <= len(bare) <= 12
                and all(is_cjk(c) for c in bare) and not any(is_trad(c) for c in bare)
                and bare not in SKIP_WORDS):
            bare_py_for_word = "".join(_name_py(name, r["pinyin"]))
            if key_ok(bare_py_for_word, syls):
                bare_py.setdefault(bare, set()).add(bare_py_for_word)
        word_freq[word] = T_FINE if r["deep"] in ("0", "1", "2") else T_TOWN
        root_of[word] = province_of(r)

    out: list[tuple[str, str, int]] = []
    for word in sorted(place_py):
        for py in sorted(place_py[word]):
            out.append((word, py, word_freq[word]))
    for word in sorted(bare_py):
        for py in sorted(bare_py[word]):
            out.append((word, py, T_BARE))

    orgs = _org_rows()
    for word, py in orgs:
        if not all(is_cjk(c) for c in word) or any(is_trad(c) for c in word):
            raise RuntimeError(f"机构词含非法字形：{word!r}")
        if not key_ok(py, syls):
            raise RuntimeError(f"机构词拼音非法：{word!r} -> {py!r}")
        out.append((word, py, T_ORG))

    # 政企组合名：省/直辖市/地级/县级，只用上表里对应级别的常用后缀。
    nodes: dict[str, str] = {}
    for r in rows:
        word, deep = r["ext_name"], r["deep"]
        if word in SKIP_WORDS or root_of.get(word) in SKIP_PROVINCES:
            continue
        if deep == "0" or word in MUNICIPALITIES:
            level = "municipal" if word in MUNICIPALITIES else "province"
        elif deep == "1":
            level = "county" if word.endswith(("县", "旗", "自治县", "自治旗")) else "prefecture"
        elif deep == "2" and word.endswith(COUNTY_ENDINGS):
            level = "county"
        else:
            continue
        prev = nodes.get(word)
        rank = {"municipal": 0, "province": 1, "prefecture": 2, "county": 3}
        if prev is None or rank[level] < rank[prev]:
            nodes[word] = level

    for word, level in nodes.items():
        pys = place_py.get(word)
        if not pys:
            continue
        base = sorted(pys)[0]
        if level == "municipal":
            agencies = MUNICIPALITY_AG
        elif level == "province":
            agencies = PROVINCE_AG
        elif level == "prefecture":
            first = ("行政公署", "xingzhenggongshu") if word.endswith(("地区", "盟")) \
                else ("人民政府", "renminzhengfu")
            agencies = [first] + PREFECTURE_AG
        else:
            agencies = COUNTY_AG
        for suffix, apy in agencies:
            full, fpy = word + suffix, base + apy
            if not key_ok(fpy, syls):
                raise RuntimeError(f"组合名拼音非法：{full!r} -> {fpy!r}")
            out.append((full, fpy, T_COMPOSITE))
    return out

# 2026-12-31：全国村名/自然地理/景区名胜/古称别称/神话传说/人名影视游戏赛事等扩展层。
# 文件格式 `word\tpinyin`（人工/脚本已注音；gen_village_terms / 数据生成脚本产出）。
EXTRA_TERMS = (
    ("村镇地名", "village_terms.tsv", 1600),
    ("自然地名", "geo_terms.tsv", 1700),
    ("景区名胜", "scenic_terms.tsv", 1700),
    ("神话传说", "legend_terms.tsv", 1700),
    ("谚语俗语", "proverb_terms.tsv", 1750),
    ("河南话", "dialect_terms.tsv", 1750),
    ("康熙河南话", "kangxi_dialect_terms.tsv", 1760),
    ("影视游戏人名", "name_terms.tsv", 1650),
)
EXTRA_TERMS_MAX_LEN = 64


def parse_extra_terms(path, tier) -> list[tuple[str, str, int]]:
    """读 `word\\tpinyin` 两列表 → [(word, pinyin, tier)]；格式坏即 FATAL。"""
    if not path.is_file():
        raise RuntimeError(f"缺少扩展词表 {path} —— 先运行数据生成脚本")
    rows: list[tuple[str, str, int]] = []
    for i, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        cols = line.split("\t")
        if len(cols) != 2 or not cols[0] or not cols[1]:
            raise RuntimeError(f"{path.name}:{i} 不是 word\\tpinyin 两列：{line[:40]!r}")
        rows.append((cols[0], cols[1], tier))
    return rows
