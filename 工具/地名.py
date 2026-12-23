"""真实地名换成虚拟地名。词表在 工具/数据/地名词表.txt，左边真名，右边虚拟名。

    python 工具/地名.py 检查      看站名、村名有没有漏换、撞名
    python 工具/地名.py 对照表    重写 真实地名对照.md

新加内容要写地名时用虚拟名；想知道某处照着哪里做的，查 真实地名对照.md。
"""
import json, pathlib, re, sys

sys.stdout.reconfigure(encoding="utf8")
ROOT = pathlib.Path(__file__).parent.parent
TABLE = ROOT / "工具/数据/地名词表.txt"
PAIRS = ROOT / "工具/数据/地名对照.json"

def load():
    tiers, now = {}, None
    for line in TABLE.read_text("utf8").splitlines():
        line = line.strip()
        if not line or line[0] == "#": continue
        if line[0] == "【": now = tiers.setdefault(line.strip("【】"), {}); continue
        a, _, b = line.partition(" ")
        now.setdefault(a, b or a)
    return tiers

T = load()
KEEP = {k: k for k in T["保留"]}
COMMON = {**T["通用"], **KEEP}
WORDS = {**T["站村"], **KEEP, **T["通用"]}
NAMES = {**T["村字"], **WORDS}

def swapper(table):
    pat = re.compile("|".join(map(re.escape, sorted(table, key=len, reverse=True))))
    return lambda s: pat.sub(lambda m: table[m[0]], s)

common = swapper(COMMON)    # 脚本、场景、说明里的任何文字
village = swapper(NAMES)    # 村名：先按词，剩下的逐字
# 像村名的站：某某营、某某窑子、某某沟村委会……
LIKE = re.compile(r"[一-龥]{1,5}(营|窑|窑子|沟|沟门|沟子|庄|村|夭|夭子|营子|湾|梁|滩|板|岱|台|坝|沙梁|石兔|洼|洼子|房|素|太|齐|力半|忽洞)(新村)?(村委会|村委|村)?(东|西|南|北)?(口|停车场|公交场站|文化广场)?(\(.*\))?")

def stops(villages):
    """公交站名、地铁站名的换法。villages 是村名表 {真: 虚}，站名里带着村名的跟村子换成一样"""
    roots = {}
    for a, b in villages.items():
        if not a: continue
        cut = 1 if a[-1] in "村镇乡" else 0
        if len(a) - cut >= 2 and b[len(b) - cut:] == a[len(a) - cut:]: roots[a[:len(a) - cut]] = b[:len(b) - cut]
    words = swapper({**{a: b for a, b in roots.items() if len(a) > 2}, **WORDS})
    def swap(name):
        new = roots.get(name) or words(name)
        return village(name) if new == name and LIKE.fullmatch(name) else new
    return swap

def pairs():
    return json.loads(PAIRS.read_text("utf8"))

GD = '''extends RefCounted
## 旧存档里记着换名以前的真实地名，读档时换成现在的虚拟地名。由 工具/地名.py 对照表 生成，不要手改。
const NEW := {
%s}

## 字符串、数组、字典里的地名都换，其他东西原样返回
static func fix(v: Variant) -> Variant:
	if v is String: return _swap(v)
	if v is Array:
		if v.is_typed(): return v
		return v.map(fix)
	if v is Dictionary:
		var r := {}
		for k in v: r[fix(k)] = fix(v[k])
		return r
	return v

static var _first := {}  # 首字 -> 以它开头的真名，长的在前

static func _swap(s: String) -> String:
	if _first.is_empty():
		for a: String in NEW: _first.get_or_add(a[0], []).append(a)
	var r := ""
	var i := 0
	while i < s.length():
		var hit := ""
		for a: String in _first.get(s[i], []):
			if s.substr(i, a.length()) == a:
				hit = a
				break
		r += NEW[hit] if hit else s[i]
		i += maxi(1, hit.length())
	return r
'''

if __name__ == "__main__":
    data = pairs() if PAIRS.exists() else {}
    if sys.argv[1:] == ["对照表"]:
        out = ["# 真实地名对照", "", "游戏里的地名都是虚拟的，这里记着每个名字原来照着哪里。由 `python 工具/地名.py 对照表` 生成，新名字先补进 `工具/数据/地名词表.txt` 再生成。", "",
               "学校的真名另记在 `工具/公交数据.py` 开头的 ROOTS 里。", "", "## 城市、街道、地标", "", "| 真实 | 游戏里 |", "|---|---|"]
        out += [f"| {a} | {b} |" for a, b in T["通用"].items()]
        for title, table in data.items():
            out += ["", "## " + title, "", "| 真实 | 游戏里 |", "|---|---|"] + [f"| {a} | {b} |" for a, b in table.items() if a != b]
        (ROOT / "真实地名对照.md").write_text("\n".join(out) + "\n", "utf8", newline="\n")
        rows = "".join(f'\t"{a}": "{b}",\n' for a, b in sorted(COMMON.items(), key=lambda q: -len(q[0])) if a != b or swapper(T["通用"])(a) != a)
        (ROOT / "脚本/旧地名.gd").write_text(GD % rows, "utf8", newline="\n")
    else:
        for title, table in data.items():
            back = {}
            for a, b in table.items(): back.setdefault(b, []).append(a)
            print(title, len(table), "撞名", [v for v in back.values() if len(v) > 1])
            print("没换", " ".join(a for a, b in table.items() if a == b))
