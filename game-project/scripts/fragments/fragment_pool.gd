class_name FragmentPool
extends RefCounted
## 記憶の欠片の抽選と、データの検証。

const RARITY_WEIGHTS: Dictionary = {"N": 70.0, "R": 25.0, "SR": 5.0}
const VALID_OPS: Array[String] = ["add", "mul"]


## データの問題を日本語メッセージで返す（空なら問題なし）。
static func validate(db: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if db.is_empty():
		errors.append("fragments.json が空です")
	for id in db:
		var f: Variant = db[id]
		if typeof(f) != TYPE_DICTIONARY:
			errors.append("欠片 '%s' の形式が不正です" % id)
			continue
		for key in ["name", "rarity", "description", "effects"]:
			if not f.has(key):
				errors.append("欠片 '%s' に '%s' がありません" % [id, key])
		if f.has("rarity") and not RARITY_WEIGHTS.has(f["rarity"]):
			errors.append("欠片 '%s' のレア度 '%s' は不正です（N/R/SR）" % [id, str(f["rarity"])])
		if f.has("effects"):
			if typeof(f["effects"]) != TYPE_ARRAY or f["effects"].is_empty():
				errors.append("欠片 '%s' の effects が空です" % id)
			else:
				for eff in f["effects"]:
					if typeof(eff) != TYPE_DICTIONARY or not (eff.has("stat") and eff.has("op") and eff.has("value")):
						errors.append("欠片 '%s' の効果の形式が不正です" % id)
						continue
					if not StatBuilder.KNOWN_STATS.has(eff["stat"]):
						errors.append("欠片 '%s' の未知のステータス '%s'" % [id, str(eff["stat"])])
					if not VALID_OPS.has(eff["op"]):
						errors.append("欠片 '%s' の未知の演算 '%s'" % [id, str(eff["op"])])
	return errors


## 提示する欠片のIDを count 個選ぶ（重複なし）。
## ・取得済みの unique な欠片は出ない。
## ・レア度は RARITY_WEIGHTS の重みで選び、候補が無いレア度は除外して再計算。
## ・候補が count 個に満たなければ、ある分だけ返す。
static func draw(rng: RandomNumberGenerator, db: Dictionary, owned_ids: Array, count: int = 3) -> Array[String]:
	var by_rarity: Dictionary = {}
	for id in db:
		var f: Dictionary = db[id]
		if f.get("unique", false) and owned_ids.has(id):
			continue
		var r: String = f.get("rarity", "N")
		if not RARITY_WEIGHTS.has(r):
			continue
		if not by_rarity.has(r):
			by_rarity[r] = []
		by_rarity[r].append(id)
	var result: Array[String] = []
	while result.size() < count:
		var total: float = 0.0
		for r in by_rarity:
			if not by_rarity[r].is_empty():
				total += RARITY_WEIGHTS[r]
		if total <= 0.0:
			break
		var roll: float = rng.randf() * total
		var chosen_rarity: String = ""
		for r in RARITY_WEIGHTS:  # 順序を固定（N, R, SR）
			if by_rarity.has(r) and not by_rarity[r].is_empty():
				chosen_rarity = r
				roll -= RARITY_WEIGHTS[r]
				if roll < 0.0:
					break
		var pool: Array = by_rarity[chosen_rarity]
		var idx: int = rng.randi_range(0, pool.size() - 1)
		result.append(pool[idx])
		pool.remove_at(idx)
	return result
