class_name RunPlanner
extends RefCounted
## 1ランの部屋構成と敵配置を決める（仕様：docs 04/05/08）。
## ・各部屋に「予算」があり、敵のコスト（enemies.json の cost）の合計が予算以内になる。
## ・位置は格子点＋少しのズレで決めるので、重ならず、プレイヤーの開始位置から離れる。
## ・同じ seed なら必ず同じ結果（Array.shuffle はグローバル乱数を使うため、自前でシャッフル）。
## ・最後の部屋はボス部屋。floors_to_use=2 なら試作品用の4部屋ラン。

static func validate(layout: Dictionary, enemies: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var room: Variant = layout.get("room")
	if typeof(room) != TYPE_DICTIONARY:
		errors.append("room 設定がありません")
		return errors
	for key in ["width", "height", "margin", "jitter", "grid_step", "player_start", "min_player_distance", "min_enemy_distance", "max_enemies", "boss_position"]:
		if not room.has(key):
			errors.append("room に '%s' がありません" % key)
	if not errors.is_empty():
		return errors
	if room["grid_step"] - 2.0 * room["jitter"] < room["min_enemy_distance"]:
		errors.append("grid_step − 2×jitter が min_enemy_distance 未満です（敵が重なる恐れ）")
	if _grid_slots(room).size() < int(room["max_enemies"]):
		errors.append("部屋の格子点が max_enemies より少ないです")
	var floors: Variant = layout.get("floors")
	if typeof(floors) != TYPE_ARRAY or floors.is_empty():
		errors.append("floors が空です")
		return errors
	for fi in floors.size():
		var f: Dictionary = floors[fi]
		var allowed: Array = f.get("allowed", [])
		var min_cost: int = 1_000_000
		if allowed.is_empty():
			errors.append("フロア%d の allowed が空です" % (fi + 1))
		for id in allowed:
			if not enemies.has(id):
				errors.append("フロア%d：未知の敵 '%s'" % [fi + 1, str(id)])
			elif int(enemies[id].get("cost", 0)) < 1:
				errors.append("フロア%d：敵 '%s' の cost が1未満です" % [fi + 1, str(id)])
			else:
				min_cost = mini(min_cost, int(enemies[id]["cost"]))
		var budgets: Array = f.get("room_budgets", [])
		if budgets.is_empty():
			errors.append("フロア%d の room_budgets が空です" % (fi + 1))
		for b in budgets:
			if min_cost < 1_000_000 and int(b) < min_cost:
				errors.append("フロア%d：予算 %d では敵を1体も置けません" % [fi + 1, int(b)])
	if not enemies.has(layout.get("boss", "")):
		errors.append("ボス '%s' が enemies.json にありません" % str(layout.get("boss", "")))
	return errors


## 戻り値：部屋の配列。各要素 {"floor","room","type"("combat"|"boss"),"budget","enemies":[{"id","x","y"}]}
static func generate(rng: RandomNumberGenerator, layout: Dictionary, enemies: Dictionary, floors_to_use: int = 2) -> Array[Dictionary]:
	var room: Dictionary = layout["room"]
	var floors: Array = layout["floors"]
	var n_floors: int = clampi(floors_to_use, 1, floors.size())
	var rooms: Array[Dictionary] = []
	for fi in n_floors:
		var budgets: Array = floors[fi]["room_budgets"]
		for ri in budgets.size():
			var is_last: bool = (fi == n_floors - 1 and ri == budgets.size() - 1)
			if is_last:
				rooms.append(_boss_room(fi, ri, int(budgets[ri]), layout))
			else:
				rooms.append(_combat_room(rng, fi, ri, int(budgets[ri]), floors[fi]["allowed"], enemies, room))
	return rooms


static func _boss_room(fi: int, ri: int, budget: int, layout: Dictionary) -> Dictionary:
	var pos: Dictionary = layout["room"]["boss_position"]
	return {
		"floor": fi, "room": ri, "type": "boss", "budget": budget,
		"enemies": [{"id": layout["boss"], "x": float(pos["x"]), "y": float(pos["y"])}],
	}


static func _combat_room(rng: RandomNumberGenerator, fi: int, ri: int, budget: int, allowed: Array, enemies: Dictionary, room: Dictionary) -> Dictionary:
	var picked: Array[String] = []
	var remaining: int = budget
	var max_n: int = int(room["max_enemies"])
	while picked.size() < max_n:
		var candidates: Array[String] = []
		for id in allowed:
			if int(enemies[id]["cost"]) <= remaining:
				candidates.append(id)
		if candidates.is_empty():
			break
		var id: String = candidates[rng.randi_range(0, candidates.size() - 1)]
		picked.append(id)
		remaining -= int(enemies[id]["cost"])
	var slots: Array[Vector2] = _grid_slots(room)
	_shuffle(rng, slots)
	var jitter: float = float(room["jitter"])
	var placed: Array[Dictionary] = []
	for i in picked.size():
		var s: Vector2 = slots[i]
		placed.append({
			"id": picked[i],
			"x": s.x + rng.randf_range(-jitter, jitter),
			"y": s.y + rng.randf_range(-jitter, jitter),
		})
	return {"floor": fi, "room": ri, "type": "combat", "budget": budget, "enemies": placed}


## 部屋の中で敵を置ける格子点（ズレを加えても壁・プレイヤー開始位置に近づきすぎない範囲）
static func _grid_slots(room: Dictionary) -> Array[Vector2]:
	var slots: Array[Vector2] = []
	var inset: float = float(room["margin"]) + float(room["jitter"])
	var step: float = float(room["grid_step"])
	var start := Vector2(room["player_start"]["x"], room["player_start"]["y"])
	var min_dist: float = float(room["min_player_distance"]) + float(room["jitter"]) * 1.5
	var x: float = inset
	while x <= float(room["width"]) - inset:
		var y: float = inset
		while y <= float(room["height"]) - inset:
			if Vector2(x, y).distance_to(start) >= min_dist:
				slots.append(Vector2(x, y))
			y += step
		x += step
	return slots


## Fisher–Yates。渡された rng だけを使うので再現性がある。
static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
