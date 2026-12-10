extends SceneTree
## 自動テスト。実行：godot --headless -s tests/run_tests.gd
## 終了コード 0=全合格 / 1=失敗あり

const Recorder := preload("res://scripts/echo/echo_recorder.gd")
const Player := preload("res://scripts/echo/echo_player.gd")
const CombatCalc := preload("res://scripts/combat/combat.gd")
const HealthC := preload("res://scripts/combat/health.gd")
const Loader := preload("res://scripts/data_loader.gd")

var _pass: int = 0
var _fail: int = 0


func _check(name: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("  OK   ", name)
	else:
		_fail += 1
		print("  FAIL ", name)


func _init() -> void:
	test_recorder_basic()
	test_recorder_window_limit()
	test_recorder_attack_not_lost()
	test_recorder_long_frame()
	test_player_replay()
	test_player_roundtrip_json()
	test_player_invalid_data()
	test_damage()
	test_crit_and_rolls()
	test_floor_scaling()
	test_health()
	test_data_files()
	test_data_validation()
	print("結果: 合格 %d / 失敗 %d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _record(frames: int, delta: float = 0.1) -> RefCounted:
	var r = Recorder.new()
	for i in frames:
		r.tick(delta, Vector2(i * 10.0, 5.0), i % 5 == 0)
	return r


func test_recorder_basic() -> void:
	print("[記録 基本]")
	var r = _record(10)
	_check("10フレームで10サンプル", r.sample_count() == 10)
	var d: Dictionary = r.export()
	_check("先頭の時刻が0", is_equal_approx(d["samples"][0]["t"], 0.0))
	_check("サンプルレートは10", d["sample_rate"] == 10)


func test_recorder_window_limit() -> void:
	print("[記録 15秒制限]")
	var r = _record(400)
	_check("最大150サンプルで頭打ち", r.sample_count() == Recorder.MAX_SAMPLES)
	var d: Dictionary = r.export()
	# 最後のサンプルは最後のフレーム(399)の位置
	_check("最新の位置が残っている", is_equal_approx(d["samples"][-1]["x"], 3990.0))
	_check("古い位置は捨てられた", d["samples"][0]["x"] > 0.0)


func test_recorder_attack_not_lost() -> void:
	print("[記録 攻撃フラグ]")
	var r = Recorder.new()
	# 0.04秒だけ攻撃し、サンプル打刻の前に終わる → 取りこぼさない
	r.tick(0.04, Vector2.ZERO, true)
	r.tick(0.06, Vector2.ZERO, false)
	var d: Dictionary = r.export()
	_check("サンプル1つ", d["samples"].size() == 1)
	_check("短い攻撃も記録される", d["samples"][0]["attack"] == true)


func test_recorder_long_frame() -> void:
	print("[記録 長いフレーム]")
	var r = Recorder.new()
	r.tick(0.35, Vector2(1, 1), false)  # ラグ想定
	_check("0.35秒で3サンプル", r.sample_count() == 3)


func test_player_replay() -> void:
	print("[再生]")
	var r = Recorder.new()
	r.tick(0.1, Vector2(0, 0), false)
	r.tick(0.1, Vector2(100, 0), true)
	r.tick(0.1, Vector2(200, 0), false)
	var p = Player.new()
	_check("読み込み成功", p.load_data(r.export()))
	_check("再生時間0.2秒", is_equal_approx(p.duration(), 0.2))
	_check("開始位置", p.position().is_equal_approx(Vector2(0, 0)))
	p.advance(0.05)
	_check("区間の中間は補間される", p.position().is_equal_approx(Vector2(50, 0)))
	p.advance(0.05)
	_check("2サンプル目で攻撃中", p.is_attacking())
	p.advance(0.1)
	_check("終端位置", p.position().is_equal_approx(Vector2(200, 0)))
	_check("再生終了", p.is_finished())
	p.advance(5.0)
	_check("終了後も範囲外にならない", p.position().is_equal_approx(Vector2(200, 0)))


func test_player_roundtrip_json() -> void:
	print("[JSON保存→復元]")
	var r = _record(30)
	var json_text: String = JSON.stringify(r.export())
	var parsed: Variant = JSON.parse_string(json_text)
	var p = Player.new()
	_check("JSONから復元できる", p.load_data(parsed))
	_check("再生時間が一致", is_equal_approx(p.duration(), 2.9))


func test_player_invalid_data() -> void:
	print("[壊れたデータ]")
	var p = Player.new()
	_check("null拒否", not p.load_data(null))
	_check("空辞書拒否", not p.load_data({}))
	_check("バージョン違い拒否", not p.load_data({"version": 99, "sample_rate": 10, "samples": [{"x": 0, "y": 0, "attack": false}]}))
	_check("サンプル空拒否", not p.load_data({"version": 1, "sample_rate": 10, "samples": []}))
	_check("型の違うサンプル拒否", not p.load_data({"version": 1, "sample_rate": 10, "samples": [{"x": "a", "y": 0, "attack": false}]}))
	_check("レート0拒否", not p.load_data({"version": 1, "sample_rate": 0, "samples": [{"x": 0, "y": 0, "attack": false}]}))
	_check("失敗後も安全に動く", p.is_finished() and p.position() == Vector2.ZERO and not p.is_attacking())


func test_damage() -> void:
	print("[ダメージ計算]")
	_check("10-0=10", CombatCalc.calc_damage(10, 0) == 10)
	_check("防御で減る 10-4=6", CombatCalc.calc_damage(10, 4) == 6)
	_check("防御が高くても最低1", CombatCalc.calc_damage(10, 50) == 1)
	_check("クリティカルx1.5=15", CombatCalc.calc_damage(10, 0, true) == 15)
	_check("クリティカルも最低1", CombatCalc.calc_damage(1, 99, true) >= 1)
	_check("攻撃0でも最低1", CombatCalc.calc_damage(0, 0) == 1)


func test_crit_and_rolls() -> void:
	print("[乱数まわり]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var crits: int = 0
	for i in 10000:
		if CombatCalc.roll_crit(rng, 0.05):
			crits += 1
	_check("クリティカル率が約5%（4〜6%）", crits >= 400 and crits <= 600)
	_check("確率0なら絶対出ない", not CombatCalc.roll_crit(rng, 0.0))
	_check("確率1なら必ず出る", CombatCalc.roll_crit(rng, 1.0))
	var ok: bool = true
	for i in 200:
		var a: int = CombatCalc.roll_enemy_attack(rng, 10, 15)
		if a < 10 or a > 15:
			ok = false
	_check("敵攻撃は10〜15の範囲", ok)
	_check("min=maxなら固定", CombatCalc.roll_enemy_attack(rng, 8, 8) == 8)


func test_floor_scaling() -> void:
	print("[フロア倍率]")
	var m: Array = [1.0, 1.2, 1.45, 1.75]
	_check("1階は等倍", CombatCalc.scale_for_floor(20, 0, m) == 20)
	_check("2階 20→24", CombatCalc.scale_for_floor(20, 1, m) == 24)
	_check("4階 60→105", CombatCalc.scale_for_floor(60, 3, m) == 105)
	_check("範囲外は最終階の倍率", CombatCalc.scale_for_floor(20, 99, m) == 35)
	_check("負の階も先頭に丸める", CombatCalc.scale_for_floor(20, -3, m) == 20)
	_check("倍率表が空なら等倍", CombatCalc.scale_for_floor(20, 2, []) == 20)


func test_health() -> void:
	print("[HPと無敵]")
	var h = HealthC.new(100, 0.5)
	_check("初期HP100", h.hp == 100)
	_check("ダメージ10を受ける", h.take_damage(10) == 10 and h.hp == 90)
	_check("被弾直後は無敵（追撃0）", h.take_damage(10) == 0 and h.hp == 90)
	h.tick(0.3)
	_check("0.3秒後もまだ無敵", h.take_damage(10) == 0)
	h.tick(0.3)
	_check("0.6秒後は無敵切れ", h.take_damage(10) == 10 and h.hp == 80)
	var s = HealthC.new(50, 0.0)
	s.take_damage(10)
	_check("無敵0設定なら連続で当たる", s.take_damage(10) == 10 and s.hp == 30)
	s.grant_invulnerability(0.25)
	_check("ステップ無敵で被弾しない", s.take_damage(10) == 0)
	s.grant_invulnerability(0.1)
	s.tick(0.2)
	_check("短い付与で長い無敵を上書きしない", s.take_damage(10) == 0)
	s.tick(0.1)
	_check("無敵切れ後は被弾", s.take_damage(10) == 10)
	var d = HealthC.new(10, 0.0)
	_check("HPを超える分は切り捨て", d.take_damage(999) == 10 and d.hp == 0)
	_check("死亡判定", d.is_dead())
	_check("死亡後はダメージ0", d.take_damage(5) == 0)
	_check("死亡後は回復しない", d.heal(5) == 0 and d.hp == 0)
	var r = HealthC.new(100, 0.0)
	r.take_damage(30)
	_check("回復は上限まで（30のうち20だけ）", r.heal(20) == 20 and r.hp == 90)
	_check("上限を超えて回復しない", r.heal(50) == 10 and r.hp == 100)
	_check("負のダメージは無視", r.take_damage(-5) == 0 and r.hp == 100)
	r.increase_max_hp(20)
	_check("最大HP増加で現在HPも増える", r.max_hp == 120 and r.hp == 120)


func test_data_files() -> void:
	print("[実データ（data/*.json）]")
	var player: Dictionary = Loader.load_json("res://data/player.json")
	_check("player.json 読み込み", not player.is_empty())
	_check("player.json 検証OK", Loader.validate_player(player).is_empty())
	_check("仕様どおり HP100/攻撃10", player["hp"] == 100 and player["attack"] == 10)
	_check("ステップCT2秒・閃光CT6秒", player["step"]["cooldown"] == 2.0 and player["flash"]["cooldown"] == 6.0)
	var enemies: Dictionary = Loader.load_json("res://data/enemies.json")
	_check("enemies.json 検証OK", Loader.validate_enemies(enemies).is_empty())
	_check("敵は4種（3種+ボス）", enemies.size() == 4)
	_check("ボスHP400", enemies["boss_tide"]["hp"] == 400)
	var diff: Dictionary = Loader.load_json("res://data/difficulty.json")
	_check("フロア倍率は4階分", diff.get("floor_multipliers", []).size() == 4)
	_check("存在しないファイルは空を返す", Loader.load_json("res://data/none.json").is_empty())


func test_data_validation() -> void:
	print("[データ検証の異常系]")
	_check("必須キー不足を検出", not Loader.validate_player({"hp": 100}).is_empty())
	_check("hp<=0を検出", not Loader.validate_player({"hp": 0, "attack": 1, "defense": 0, "attack_interval": 1, "attack_range": 1, "move_speed": 1}).is_empty())
	_check("敵の空データを検出", not Loader.validate_enemies({}).is_empty())
	_check("min>maxを検出", not Loader.validate_enemies({"x": {"name": "x", "hp": 5, "attack_min": 9, "attack_max": 3, "defense": 0}}).is_empty())
	_check("敵の形式不正を検出", not Loader.validate_enemies({"x": 5}).is_empty())
