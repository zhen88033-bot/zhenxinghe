extends RefCounted
## 可选童年实物活动证据。一天每种活动最多记一次，三天形成早期兴趣。
const KINDS := ["感官","归筐","学词","拼图","合作"]
const LABEL := {"感官":"观察探索","归筐":"动手整理","学词":"语言表达","拼图":"形状构造","合作":"合作游戏"}
const SKILLS := {"感官":"理科","归筐":"手艺","学词":"语文","拼图":"数学","合作":"社交"}
static func fresh() -> Dictionary: return {"counts":{},"days":{},"interests":[],"words":[]}
static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	var b: Dictionary=raw
	for key in ["counts","days"]:
		if not b.get(key,{}) is Dictionary: return false
		for k in b.get(key,{}):
			var v: Variant=b[key][k]
			if k not in KINDS or not v is int or v<0 or v>1000000: return false
	var interests: Variant=b.get("interests",[])
	if not interests is Array or interests.size()>KINDS.size(): return false
	var seen: Array=[]
	for x in interests:
		if x not in LABEL.values() or x in seen: return false
		seen.append(x)
	var words: Variant=b.get("words",[])
	if not words is Array or words.size()>16: return false
	seen.clear()
	for x in words:
		if not x is String or x.length()<1 or x.length()>8 or x in seen: return false
		seen.append(x)
	return true
static func read(s: Dictionary) -> Dictionary:
	var raw:Variant=s.get("early_play",{})
	return fresh().merged(raw,true) if raw is Dictionary else fresh()
static func record(s: Dictionary,k: String,day: int,word := "") -> bool:
	if k not in KINDS or day<0 or day>1000000: return false
	var b: Dictionary=read(s)
	if not valid(b): return false
	if b.days.get(k,-1)>=day: return false
	b.days[k]=day
	b.counts[k]=mini(1000000,b.counts.get(k,0)+1)
	if s.has("skills") and s.skills.has(SKILLS[k]): s.skills[SKILLS[k]]=minf(100.0,s.skills[SKILLS[k]]+.35)
	if k=="学词" and not word.is_empty() and word.length()<=8 and word not in b.words and b.words.size()<16: b.words.append(word)
	if b.counts[k]>=3 and LABEL[k] not in b.interests: b.interests.append(LABEL[k])
	s["early_play"]=b
	return true
