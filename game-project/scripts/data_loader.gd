class_name DataLoader
extends RefCounted
## data/ のJSONを読み込む。失敗時は空の辞書を返し、エラーを出力する（ゲームを落とさない）。

const PLAYER_REQUIRED: Array[String] = ["hp", "attack", "defense", "attack_interval", "attack_range", "move_speed"]
const ENEMY_REQUIRED: Array[String] = ["name", "hp", "attack_min", "attack_max", "defense"]


static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("データファイルがありません: " + path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JSONの形式が不正です: " + path)
		return {}
	return parsed


## 必須キーの不足を日本語メッセージの配列で返す（空なら問題なし）。
static func validate_player(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in PLAYER_REQUIRED:
		if not d.has(key):
			errors.append("player.json に '%s' がありません" % key)
	if d.has("hp") and d["hp"] <= 0:
		errors.append("player.json の hp は1以上にしてください")
	return errors


static func validate_enemies(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if d.is_empty():
		errors.append("enemies.json が空です")
	for id in d:
		var e: Variant = d[id]
		if typeof(e) != TYPE_DICTIONARY:
			errors.append("敵 '%s' の形式が不正です" % id)
			continue
		for key in ENEMY_REQUIRED:
			if not e.has(key):
				errors.append("敵 '%s' に '%s' がありません" % [id, key])
		if e.has("hp") and e["hp"] <= 0:
			errors.append("敵 '%s' の hp は1以上にしてください" % id)
		if e.has("attack_min") and e.has("attack_max") and e["attack_min"] > e["attack_max"]:
			errors.append("敵 '%s' の attack_min が attack_max より大きいです" % id)
	return errors
