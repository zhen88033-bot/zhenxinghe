extends RefCounted
## 可选存档字段 trade.railway：新旧存档独立验证，不依赖场景脚本。
const FARES := [16,8]
static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true
	if raw.size()!=4 or not raw.get("origin") is int or not raw.get("track") is int or not raw.get("fare") is int: return false
	if raw.origin not in [0,1] or raw.track not in [0,1]: return false
	if raw.fare not in [0,FARES[raw.track]]: return false
	return raw.get("state") in ["paid","checked","aboard","used"]
