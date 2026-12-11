class_name Upgrades
extends RefCounted
## 拠点での永続強化（仕様：docs 05_progression_design.md）。
## 次の段階のコスト = 基礎コスト × (購入後の段階)。例：灯の強化 20, 40, 60, …
## 購入は入力データを書き換えず、新しいデータを返す（失敗時は元のまま）。

const PLAYER_STATS: Array[String] = ["hp", "attack", "move_speed"]
const META_DEFAULTS: Dictionary = {"fragment_choices": 3, "rerolls": 0, "echo_slots": 3}
const MODES: Array[String] = ["add", "pct"]


static func validate(db: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if db.is_empty():
		errors.append("upgrades.json が空です")
	for id in db:
		var u: Variant = db[id]
		if typeof(u) != TYPE_DICTIONARY:
			errors.append("強化 '%s' の形式が不正です" % id)
			continue
		for key in ["name", "max_level", "base_cost", "effects"]:
			if not u.has(key):
				errors.append("強化 '%s' に '%s' がありません" % [id, key])
		if u.has("max_level") and u["max_level"] < 1:
			errors.append("強化 '%s' の max_level は1以上にしてください" % id)
		if u.has("base_cost") and u["base_cost"] < 1:
			errors.append("強化 '%s' の base_cost は1以上にしてください" % id)
		if u.has("effects"):
			if typeof(u["effects"]) != TYPE_ARRAY or u["effects"].is_empty():
				errors.append("強化 '%s' の effects が空です" % id)
				continue
			for eff in u["effects"]:
				if typeof(eff) != TYPE_DICTIONARY or not (eff.has("stat") and eff.has("mode") and eff.has("per_level")):
					errors.append("強化 '%s' の効果の形式が不正です" % id)
					continue
				if not (PLAYER_STATS.has(eff["stat"]) or META_DEFAULTS.has(eff["stat"])):
					errors.append("強化 '%s' の未知のステータス '%s'" % [id, str(eff["stat"])])
				if not MODES.has(eff["mode"]):
					errors.append("強化 '%s' の未知のmode '%s'" % [id, str(eff["mode"])])
	return errors


## セーブ上の段階を、データ上の上限に収めた値（データ変更で上限が下がっても壊れない）。
static func level_of(levels: Dictionary, id: String, db: Dictionary) -> int:
	if not db.has(id):
		return 0
	var raw: Variant = levels.get(id, 0)
	if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
		return 0
	return clampi(roundi(float(raw)), 0, int(db[id]["max_level"]))


## 次の段階を買うコスト。最大段階・未知の強化は -1。
static func next_cost(db: Dictionary, id: String, current_level: int) -> int:
	if not db.has(id):
		return -1
	var u: Dictionary = db[id]
	if current_level < 0 or current_level >= int(u["max_level"]):
		return -1
	return int(u["base_cost"]) * (current_level + 1)


## 購入。戻り値：{"ok": bool, "reason": String, "cost": int, "data": Dictionary}
## reason：""=成功 / unknown=存在しない強化 / max_level=最大 / not_enough_dust=光塵不足
static func buy(db: Dictionary, save: Dictionary, id: String) -> Dictionary:
	var result := {"ok": false, "reason": "", "cost": 0, "data": save}
	if not db.has(id):
		result["reason"] = "unknown"
		return result
	var levels_v: Variant = save.get("upgrades", {})
	var levels: Dictionary = levels_v if typeof(levels_v) == TYPE_DICTIONARY else {}
	var lv: int = level_of(levels, id, db)
	var cost: int = next_cost(db, id, lv)
	if cost < 0:
		result["reason"] = "max_level"
		return result
	var dust_v: Variant = save.get("light_dust", 0)
	var dust: int = roundi(float(dust_v)) if (typeof(dust_v) == TYPE_INT or typeof(dust_v) == TYPE_FLOAT) else 0
	if dust < cost:
		result["reason"] = "not_enough_dust"
		result["cost"] = cost
		return result
	var out: Dictionary = save.duplicate(true)
	out["light_dust"] = dust - cost
	if not out.has("upgrades") or typeof(out["upgrades"]) != TYPE_DICTIONARY:
		out["upgrades"] = {}
	out["upgrades"][id] = lv + 1
	result["ok"] = true
	result["cost"] = cost
	result["data"] = out
	return result


## 強化を反映する。player は player.json の辞書。
## 戻り値：{"player": 調整後のplayer辞書, "fragment_choices", "rerolls", "echo_slots"}
static func apply(player: Dictionary, levels: Dictionary, db: Dictionary) -> Dictionary:
	var p: Dictionary = player.duplicate(true)
	var meta: Dictionary = META_DEFAULTS.duplicate()
	for id in db:
		var lv: int = level_of(levels, id, db)
		if lv == 0:
			continue
		for eff in db[id]["effects"]:
			var stat: String = eff["stat"]
			var amount: float = float(eff["per_level"]) * lv
			if eff["mode"] == "add":
				if p.has(stat):
					p[stat] = p[stat] + amount
				elif meta.has(stat):
					meta[stat] = meta[stat] + amount
			elif eff["mode"] == "pct" and p.has(stat):
				p[stat] = p[stat] * (1.0 + amount)
	p["hp"] = roundi(p["hp"])
	p["attack"] = roundi(p["attack"])
	for k in meta:
		meta[k] = roundi(meta[k])
	return {"player": p, "fragment_choices": meta["fragment_choices"], "rerolls": meta["rerolls"], "echo_slots": meta["echo_slots"]}
