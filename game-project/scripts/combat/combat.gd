class_name Combat
extends RefCounted
## 戦闘の計算（仕様：docs 04_combat_design.md）。画面に依存しない純粋な計算だけを置く。

## ダメージ = max(1, 攻撃 − 防御)。クリティカル時は倍率をかけて四捨五入。
static func calc_damage(attack: int, defense: int, is_crit: bool = false, crit_multiplier: float = 1.5) -> int:
	var base: int = maxi(1, attack - defense)
	if is_crit:
		return maxi(1, roundi(base * crit_multiplier))
	return base


## クリティカル判定。乱数は外から渡す（テストで固定できるように）。
static func roll_crit(rng: RandomNumberGenerator, chance: float) -> bool:
	return rng.randf() < chance


## 敵の攻撃力の振れ幅（min〜max）から1回分を決める。
static func roll_enemy_attack(rng: RandomNumberGenerator, attack_min: int, attack_max: int) -> int:
	if attack_max <= attack_min:
		return attack_min
	return rng.randi_range(attack_min, attack_max)


## フロアごとの倍率をかけた値（四捨五入、最低1）。floor_index は0始まり、範囲外は端に丸める。
static func scale_for_floor(value: int, floor_index: int, multipliers: Array) -> int:
	if multipliers.is_empty():
		return value
	var i: int = clampi(floor_index, 0, multipliers.size() - 1)
	return maxi(1, roundi(value * float(multipliers[i])))
