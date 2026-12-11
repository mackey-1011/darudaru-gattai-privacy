class_name StatBuilder
extends RefCounted
## 基本ステータス（data/player.json）に、取得した記憶の欠片の効果を反映して最終ステータスを返す。
## 計算式：最終値 = (基本値 + 加算の合計) × 乗算の積。取得順に依存しない。

const INT_STATS: Array[String] = ["max_hp", "attack", "attack_range", "heal_on_clear", "shield_charges", "echo_count"]
const MIN_ATTACK_INTERVAL: float = 0.15
const MIN_FLASH_COOLDOWN: float = 1.0
const KNOWN_STATS: Array[String] = [
	"max_hp", "attack", "attack_interval", "attack_range", "move_speed", "flash_cooldown",
	"heal_on_clear", "post_step_bonus", "post_step_duration", "extra_shot_chance",
	"echo_damage_mult", "shield_charges", "echo_count",
]


## player.json から基本ステータスを作る。
static func base_stats(player: Dictionary) -> Dictionary:
	return {
		"max_hp": float(player["hp"]),
		"attack": float(player["attack"]),
		"attack_interval": float(player["attack_interval"]),
		"attack_range": float(player["attack_range"]),
		"move_speed": float(player["move_speed"]),
		"flash_cooldown": float(player.get("flash", {}).get("cooldown", 6.0)),
		"heal_on_clear": 0.0,
		"post_step_bonus": 0.0,
		"post_step_duration": 1.0,
		"extra_shot_chance": 0.0,
		"echo_damage_mult": 0.5,  # エコーは主人公の50%のダメージ（04仕様）
		"shield_charges": 0.0,
		"echo_count": 1.0,
	}


## fragment_ids は取得した欠片のID（同じIDが複数あれば重ねがけ）。未知のIDは無視する。
static func build(player: Dictionary, fragment_ids: Array, fragments_db: Dictionary) -> Dictionary:
	var stats: Dictionary = base_stats(player)
	var adds: Dictionary = {}
	var muls: Dictionary = {}
	for id in fragment_ids:
		if not fragments_db.has(id):
			push_warning("未知の欠片IDを無視しました: %s" % str(id))
			continue
		for eff in fragments_db[id]["effects"]:
			var stat: String = eff["stat"]
			if eff["op"] == "add":
				adds[stat] = adds.get(stat, 0.0) + float(eff["value"])
			elif eff["op"] == "mul":
				muls[stat] = muls.get(stat, 1.0) * float(eff["value"])
	for stat in stats:
		stats[stat] = (stats[stat] + adds.get(stat, 0.0)) * muls.get(stat, 1.0)
	stats["attack_interval"] = maxf(stats["attack_interval"], MIN_ATTACK_INTERVAL)
	stats["flash_cooldown"] = maxf(stats["flash_cooldown"], MIN_FLASH_COOLDOWN)
	stats["extra_shot_chance"] = clampf(stats["extra_shot_chance"], 0.0, 1.0)
	for stat in INT_STATS:
		stats[stat] = roundi(stats[stat])
	return stats
