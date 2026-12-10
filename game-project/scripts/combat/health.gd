class_name Health
extends RefCounted
## HPと無敵時間。被弾後・ステップ中は一定時間ダメージを受けない。

var max_hp: int
var hp: int
var hit_invulnerability: float
var _invuln_left: float = 0.0


func _init(max_hp_: int, hit_invulnerability_: float = 0.0) -> void:
	max_hp = maxi(1, max_hp_)
	hp = max_hp
	hit_invulnerability = maxf(0.0, hit_invulnerability_)


func tick(delta: float) -> void:
	_invuln_left = maxf(0.0, _invuln_left - delta)


func is_dead() -> bool:
	return hp <= 0


func is_invulnerable() -> bool:
	return _invuln_left > 0.0


## 実際に受けたダメージを返す（無敵中・死亡後は0）。
func take_damage(amount: int) -> int:
	if is_dead() or is_invulnerable() or amount <= 0:
		return 0
	var dealt: int = mini(amount, hp)
	hp -= dealt
	_invuln_left = hit_invulnerability
	return dealt


## ステップ等で無敵を付与。今より短い無敵で上書きはしない。
func grant_invulnerability(seconds: float) -> void:
	_invuln_left = maxf(_invuln_left, seconds)


## 実際に回復した量を返す。死亡後は回復しない。
func heal(amount: int) -> int:
	if is_dead() or amount <= 0:
		return 0
	var healed: int = mini(amount, max_hp - hp)
	hp += healed
	return healed


func increase_max_hp(amount: int, also_heal: bool = true) -> void:
	if amount <= 0:
		return
	max_hp += amount
	if also_heal and not is_dead():
		hp += amount
