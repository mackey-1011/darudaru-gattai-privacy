class_name SaveData
extends RefCounted
## セーブデータの形・検証・修復（仕様：docs 05_progression_design.md の「セーブデータ」）。
## どんな壊れ方をしたデータでも sanitize() を通せば安全な形に直る。

const CURRENT_VERSION: int = 1
const MAX_LIGHT_DUST: int = 999_999_999
const MAX_UPGRADE_LEVEL: int = 99
const MAX_GALLERY: int = 200
const DEFAULT_MAX_ECHOES: int = 3  # 永続強化「エコー保存枠」で増える
const MAX_STRING_LEN: int = 64


static func default_data() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"light_dust": 0,
		"upgrades": {},
		"unlocked_fragments": [],
		"echoes": [],
		"gallery": [],
		"settings": default_settings(),
	}


static func default_settings() -> Dictionary:
	return {
		"bgm_volume": 0.8,
		"se_volume": 0.8,
		"vibration": true,
		"screen_shake": true,
		"stick_sensitivity": 1.0,
	}


## 数値かどうか（JSONを通ると整数も小数になるため、両方を受け付ける）
static func _is_num(v: Variant) -> bool:
	return (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and is_finite(float(v))


static func _to_int(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not _is_num(v):
		return fallback
	return clampi(roundi(float(v)), lo, hi)


static func _to_float(v: Variant, lo: float, hi: float, fallback: float) -> float:
	if not _is_num(v):
		return fallback
	return clampf(float(v), lo, hi)


## 壊れた/古い/欠けたデータを、安全な最新形式に直して返す。元の辞書は変更しない。
static func sanitize(input: Variant, max_echoes: int = DEFAULT_MAX_ECHOES) -> Dictionary:
	var out: Dictionary = default_data()
	if typeof(input) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = input

	out["light_dust"] = _to_int(d.get("light_dust"), 0, MAX_LIGHT_DUST, 0)

	var upgrades: Variant = d.get("upgrades")
	if typeof(upgrades) == TYPE_DICTIONARY:
		for key in upgrades:
			if typeof(key) == TYPE_STRING and key.length() > 0 and key.length() <= MAX_STRING_LEN:
				var lv: int = _to_int(upgrades[key], 0, MAX_UPGRADE_LEVEL, 0)
				if lv > 0:
					out["upgrades"][key] = lv

	var frags: Variant = d.get("unlocked_fragments")
	if typeof(frags) == TYPE_ARRAY:
		for id in frags:
			if typeof(id) == TYPE_STRING and id.length() > 0 and id.length() <= MAX_STRING_LEN \
					and not out["unlocked_fragments"].has(id):
				out["unlocked_fragments"].append(id)

	var echoes: Variant = d.get("echoes")
	if typeof(echoes) == TYPE_ARRAY:
		var valid: Array = []
		for e in echoes:
			if _is_valid_echo(e):
				valid.append(e)
		var keep: int = maxi(0, max_echoes)
		if valid.size() > keep:
			valid = valid.slice(valid.size() - keep)  # 新しいものを残す（末尾が最新）
		out["echoes"] = valid

	var gallery: Variant = d.get("gallery")
	if typeof(gallery) == TYPE_ARRAY:
		var entries: Array = []
		for g in gallery:
			if typeof(g) != TYPE_DICTIONARY:
				continue
			var cause: Variant = g.get("cause", "")
			entries.append({
				"room": _to_int(g.get("room"), 0, 999, 0),
				"floor": _to_int(g.get("floor"), 0, 99, 0),
				"cause": cause.substr(0, MAX_STRING_LEN) if typeof(cause) == TYPE_STRING else "",
			})
		if entries.size() > MAX_GALLERY:
			entries = entries.slice(entries.size() - MAX_GALLERY)
		out["gallery"] = entries

	var s: Variant = d.get("settings")
	if typeof(s) == TYPE_DICTIONARY:
		var def: Dictionary = default_settings()
		out["settings"]["bgm_volume"] = _to_float(s.get("bgm_volume"), 0.0, 1.0, def["bgm_volume"])
		out["settings"]["se_volume"] = _to_float(s.get("se_volume"), 0.0, 1.0, def["se_volume"])
		out["settings"]["stick_sensitivity"] = _to_float(s.get("stick_sensitivity"), 0.5, 2.0, def["stick_sensitivity"])
		out["settings"]["vibration"] = s["vibration"] if typeof(s.get("vibration")) == TYPE_BOOL else def["vibration"]
		out["settings"]["screen_shake"] = s["screen_shake"] if typeof(s.get("screen_shake")) == TYPE_BOOL else def["screen_shake"]
	return out


static func _is_valid_echo(e: Variant) -> bool:
	if typeof(e) != TYPE_DICTIONARY:
		return false
	var samples: Variant = e.get("samples")
	if typeof(samples) != TYPE_ARRAY or samples.size() > EchoRecorder.MAX_SAMPLES:
		return false  # 巨大なデータでセーブが膨らむのを防ぐ
	return EchoPlayer.new().load_data(e)
