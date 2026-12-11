extends SceneTree
## 自動テスト。実行：godot --headless -s tests/run_tests.gd
## 終了コード 0=全合格 / 1=失敗あり

const Recorder := preload("res://scripts/echo/echo_recorder.gd")
const Player := preload("res://scripts/echo/echo_player.gd")
const CombatCalc := preload("res://scripts/combat/combat.gd")
const HealthC := preload("res://scripts/combat/health.gd")
const Loader := preload("res://scripts/data_loader.gd")
const Stats := preload("res://scripts/fragments/stat_builder.gd")
const Pool := preload("res://scripts/fragments/fragment_pool.gd")
const SD := preload("res://scripts/save/save_data.gd")
const SM := preload("res://scripts/save/save_manager.gd")
const Upg := preload("res://scripts/progression/upgrades.gd")
const Planner := preload("res://scripts/dungeon/run_planner.gd")

var _pass: int = 0
var _fail: int = 0
var _ended: int = 0  # 最後まで実行できたテスト関数の数（途中で落ちたら足りなくなる）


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
	test_fragment_data()
	test_stat_builder()
	test_stat_clamps()
	test_fragment_draw()
	test_fragment_draw_edge()
	test_save_sanitize()
	test_save_sanitize_limits()
	test_save_roundtrip()
	test_save_recovery()
	test_save_failures()
	test_upgrade_data_and_cost()
	test_upgrade_buy()
	test_upgrade_apply()
	test_run_layout_data()
	test_run_generation()
	test_run_property()
	var expected: int = 0
	for m in get_method_list():
		if str(m["name"]).begins_with("test_"):
			expected += 1
	if _ended != expected:
		_fail += 1
		print("  FAIL テスト関数 %d 個のうち %d 個しか最後まで実行されていません（スクリプトエラーの可能性）" % [expected, _ended])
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
	_ended += 1


func test_recorder_window_limit() -> void:
	print("[記録 15秒制限]")
	var r = _record(400)
	_check("最大150サンプルで頭打ち", r.sample_count() == Recorder.MAX_SAMPLES)
	var d: Dictionary = r.export()
	# 最後のサンプルは最後のフレーム(399)の位置
	_check("最新の位置が残っている", is_equal_approx(d["samples"][-1]["x"], 3990.0))
	_check("古い位置は捨てられた", d["samples"][0]["x"] > 0.0)
	_ended += 1


func test_recorder_attack_not_lost() -> void:
	print("[記録 攻撃フラグ]")
	var r = Recorder.new()
	# 0.04秒だけ攻撃し、サンプル打刻の前に終わる → 取りこぼさない
	r.tick(0.04, Vector2.ZERO, true)
	r.tick(0.06, Vector2.ZERO, false)
	var d: Dictionary = r.export()
	_check("サンプル1つ", d["samples"].size() == 1)
	_check("短い攻撃も記録される", d["samples"][0]["attack"] == true)
	_ended += 1


func test_recorder_long_frame() -> void:
	print("[記録 長いフレーム]")
	var r = Recorder.new()
	r.tick(0.35, Vector2(1, 1), false)  # ラグ想定
	_check("0.35秒で3サンプル", r.sample_count() == 3)
	_ended += 1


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
	_ended += 1


func test_player_roundtrip_json() -> void:
	print("[JSON保存→復元]")
	var r = _record(30)
	var json_text: String = JSON.stringify(r.export())
	var parsed: Variant = JSON.parse_string(json_text)
	var p = Player.new()
	_check("JSONから復元できる", p.load_data(parsed))
	_check("再生時間が一致", is_equal_approx(p.duration(), 2.9))
	_ended += 1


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
	_ended += 1


func test_damage() -> void:
	print("[ダメージ計算]")
	_check("10-0=10", CombatCalc.calc_damage(10, 0) == 10)
	_check("防御で減る 10-4=6", CombatCalc.calc_damage(10, 4) == 6)
	_check("防御が高くても最低1", CombatCalc.calc_damage(10, 50) == 1)
	_check("クリティカルx1.5=15", CombatCalc.calc_damage(10, 0, true) == 15)
	_check("クリティカルも最低1", CombatCalc.calc_damage(1, 99, true) >= 1)
	_check("攻撃0でも最低1", CombatCalc.calc_damage(0, 0) == 1)
	_ended += 1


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
	_ended += 1


func test_floor_scaling() -> void:
	print("[フロア倍率]")
	var m: Array = [1.0, 1.2, 1.45, 1.75]
	_check("1階は等倍", CombatCalc.scale_for_floor(20, 0, m) == 20)
	_check("2階 20→24", CombatCalc.scale_for_floor(20, 1, m) == 24)
	_check("4階 60→105", CombatCalc.scale_for_floor(60, 3, m) == 105)
	_check("範囲外は最終階の倍率", CombatCalc.scale_for_floor(20, 99, m) == 35)
	_check("負の階も先頭に丸める", CombatCalc.scale_for_floor(20, -3, m) == 20)
	_check("倍率表が空なら等倍", CombatCalc.scale_for_floor(20, 2, []) == 20)
	_ended += 1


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
	_ended += 1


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
	_ended += 1


func test_data_validation() -> void:
	print("[データ検証の異常系]")
	_check("必須キー不足を検出", not Loader.validate_player({"hp": 100}).is_empty())
	_check("hp<=0を検出", not Loader.validate_player({"hp": 0, "attack": 1, "defense": 0, "attack_interval": 1, "attack_range": 1, "move_speed": 1}).is_empty())
	_check("敵の空データを検出", not Loader.validate_enemies({}).is_empty())
	_check("min>maxを検出", not Loader.validate_enemies({"x": {"name": "x", "hp": 5, "attack_min": 9, "attack_max": 3, "defense": 0}}).is_empty())
	_check("敵の形式不正を検出", not Loader.validate_enemies({"x": 5}).is_empty())
	_ended += 1


func _player() -> Dictionary:
	return Loader.load_json("res://data/player.json")


func _frags() -> Dictionary:
	return Loader.load_json("res://data/fragments.json")


func test_fragment_data() -> void:
	print("[欠片データ]")
	var db: Dictionary = _frags()
	_check("fragments.json 検証OK", Pool.validate(db).is_empty())
	_check("12種ある", db.size() == 12)
	var counts := {"N": 0, "R": 0, "SR": 0}
	for id in db:
		counts[db[id]["rarity"]] += 1
	_check("N5 / R5 / SR2", counts["N"] == 5 and counts["R"] == 5 and counts["SR"] == 2)
	_check("SRは全てunique", db["guard"]["unique"] and db["resonance"]["unique"])
	_check("空データを検出", not Pool.validate({}).is_empty())
	_check("不正レア度を検出", not Pool.validate({"x": {"name": "x", "rarity": "SSR", "description": "", "effects": [{"stat": "attack", "op": "add", "value": 1}]}}).is_empty())
	_check("未知ステータスを検出", not Pool.validate({"x": {"name": "x", "rarity": "N", "description": "", "effects": [{"stat": "foo", "op": "add", "value": 1}]}}).is_empty())
	_check("未知の演算を検出", not Pool.validate({"x": {"name": "x", "rarity": "N", "description": "", "effects": [{"stat": "attack", "op": "pow", "value": 1}]}}).is_empty())
	_check("効果が空を検出", not Pool.validate({"x": {"name": "x", "rarity": "N", "description": "", "effects": []}}).is_empty())
	_ended += 1


func test_stat_builder() -> void:
	print("[欠片のステータス反映]")
	var p: Dictionary = _player()
	var db: Dictionary = _frags()
	var base: Dictionary = Stats.build(p, [], db)
	_check("欠片なし：HP100/攻撃10/間隔0.6", base["max_hp"] == 100 and base["attack"] == 10 and is_equal_approx(base["attack_interval"], 0.6))
	_check("欠片なし：エコー1体・威力50%", base["echo_count"] == 1 and is_equal_approx(base["echo_damage_mult"], 0.5))
	_check("鋭い記憶：攻撃13", Stats.build(p, ["sharp"], db)["attack"] == 13)
	_check("鋭い記憶x2：攻撃16", Stats.build(p, ["sharp", "sharp"], db)["attack"] == 16)
	_check("速い記憶：間隔0.54", is_equal_approx(Stats.build(p, ["swift"], db)["attack_interval"], 0.54))
	_check("速い記憶x2：0.486", is_equal_approx(Stats.build(p, ["swift", "swift"], db)["attack_interval"], 0.486))
	_check("堅い記憶：HP120", Stats.build(p, ["sturdy"], db)["max_hp"] == 120)
	_check("軽い記憶：速度121", is_equal_approx(Stats.build(p, ["light"], db)["move_speed"], 121.0))
	_check("遠い記憶：射程110", Stats.build(p, ["distant"], db)["attack_range"] == 110)
	_check("癒しの記憶：クリア回復8", Stats.build(p, ["healing"], db)["heal_on_clear"] == 8)
	_check("閃光の記憶：CT4.5", is_equal_approx(Stats.build(p, ["flash"], db)["flash_cooldown"], 4.5))
	_check("影の記憶：ステップ後+30%", is_equal_approx(Stats.build(p, ["shadow"], db)["post_step_bonus"], 0.3))
	_check("連鎖の記憶：追加弾10%", is_equal_approx(Stats.build(p, ["chain"], db)["extra_shot_chance"], 0.1))
	_check("残響の記憶：エコー威力75%", is_equal_approx(Stats.build(p, ["resonant_dmg"], db)["echo_damage_mult"], 0.75))
	_check("守りの記憶：盾1回", Stats.build(p, ["guard"], db)["shield_charges"] == 1)
	_check("共鳴の記憶：エコー2体", Stats.build(p, ["resonance"], db)["echo_count"] == 2)
	var combo: Dictionary = Stats.build(p, ["sharp", "swift", "sturdy"], db)
	_check("複数同時：攻撃13・間隔0.54・HP120", combo["attack"] == 13 and is_equal_approx(combo["attack_interval"], 0.54) and combo["max_hp"] == 120)
	var a: Dictionary = Stats.build(p, ["sharp", "swift"], db)
	var b: Dictionary = Stats.build(p, ["swift", "sharp"], db)
	_check("取得順に依存しない", a == b)
	var unk: Dictionary = Stats.build(p, ["nonexistent", "sharp"], db)
	_check("未知のIDは無視して他は反映", unk["attack"] == 13)
	var custom := {"a": {"effects": [{"stat": "attack", "op": "add", "value": 10}]}, "m": {"effects": [{"stat": "attack", "op": "mul", "value": 2.0}]}}
	_check("(基本+加算)×乗算 = (10+10)×2 = 40", Stats.build(p, ["m", "a"], custom)["attack"] == 40)
	_ended += 1


func test_stat_clamps() -> void:
	print("[ステータスの上下限]")
	var p: Dictionary = _player()
	var db: Dictionary = _frags()
	var many_swift: Array = []
	var many_flash: Array = []
	var many_chain: Array = []
	for i in 30:
		many_swift.append("swift")
		many_flash.append("flash")
		many_chain.append("chain")
	_check("攻撃間隔は0.15秒より短くならない", is_equal_approx(Stats.build(p, many_swift, db)["attack_interval"], 0.15))
	_check("閃光CTは1秒より短くならない", is_equal_approx(Stats.build(p, many_flash, db)["flash_cooldown"], 1.0))
	_check("追加弾確率は100%まで", is_equal_approx(Stats.build(p, many_chain, db)["extra_shot_chance"], 1.0))
	_ended += 1


func test_fragment_draw() -> void:
	print("[3択の抽選]")
	var db: Dictionary = _frags()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var all_ok: bool = true
	var first_counts := {"N": 0, "R": 0, "SR": 0}
	for i in 10000:
		var r: Array[String] = Pool.draw(rng, db, [], 3)
		if r.size() != 3 or r[0] == r[1] or r[0] == r[2] or r[1] == r[2]:
			all_ok = false
		first_counts[db[r[0]]["rarity"]] += 1
	_check("常に3つ・重複なし（1万回）", all_ok)
	_check("1つ目の出現率 N 約70%（67〜73%）", first_counts["N"] >= 6700 and first_counts["N"] <= 7300)
	_check("1つ目の出現率 R 約25%（22〜28%）", first_counts["R"] >= 2200 and first_counts["R"] <= 2800)
	_check("1つ目の出現率 SR 約5%（3.5〜6.5%）", first_counts["SR"] >= 350 and first_counts["SR"] <= 650)
	var seeded_a := RandomNumberGenerator.new()
	var seeded_b := RandomNumberGenerator.new()
	seeded_a.seed = 7
	seeded_b.seed = 7
	_check("同じシードなら同じ結果", Pool.draw(seeded_a, db, [], 3) == Pool.draw(seeded_b, db, [], 3))
	_check("4択（記憶の目）も重複なし", Pool.draw(rng, db, [], 4).size() == 4)
	_ended += 1


func test_fragment_draw_edge() -> void:
	print("[抽選の境界]")
	var db: Dictionary = _frags()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var never_owned: bool = true
	for i in 3000:
		var r: Array[String] = Pool.draw(rng, db, ["guard", "resonance"], 3)
		if r.has("guard") or r.has("resonance"):
			never_owned = false
	_check("取得済みのuniqueは出ない", never_owned)
	var can_dupe: bool = false
	for i in 500:
		if Pool.draw(rng, db, ["sharp"], 3).has("sharp"):
			can_dupe = true
	_check("通常の欠片は取得済みでも再び出る", can_dupe)
	var tiny := {"a": db["sharp"], "b": db["swift"]}
	_check("候補が少なければある分だけ", Pool.draw(rng, tiny, [], 3).size() == 2)
	_check("空データなら空", Pool.draw(rng, {}, [], 3).is_empty())
	var only_unique := {"g": db["guard"]}
	_check("全てが取得済みuniqueなら空", Pool.draw(rng, only_unique, ["g"], 3).is_empty())
	var only_n := {"a": db["sharp"], "b": db["swift"], "c": db["sturdy"]}
	_check("Nだけでも抽選できる（レア度の候補なしを飛ばす）", Pool.draw(rng, only_n, [], 3).size() == 3)
	_check("count=0なら空", Pool.draw(rng, db, [], 0).is_empty())
	_ended += 1


const SAVE_DIR := "user://test_save"
const SAVE_PATH := "user://test_save/save.json"


func _fresh_dir() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	SM.delete_all(SAVE_PATH)


func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _echo(n: int, x0: float = 0.0) -> Dictionary:
	var r = Recorder.new()
	for i in n:
		r.tick(0.1, Vector2(x0 + i, 0), false)
	return r.export()


func _sample_save() -> Dictionary:
	var d: Dictionary = SD.default_data()
	d["light_dust"] = 250
	d["upgrades"] = {"hp": 3, "attack": 2}
	d["unlocked_fragments"] = ["sharp", "guard"]
	d["echoes"] = [_echo(20)]
	d["gallery"] = [{"room": 3, "floor": 1, "cause": "lost_guard"}]
	d["settings"]["bgm_volume"] = 0.5
	return d


func test_save_sanitize() -> void:
	print("[セーブ修復：形の異常]")
	_check("初期データはそのまま有効（冪等）", SD.sanitize(SD.default_data()) == SD.default_data())
	_check("辞書でない入力は初期データ", SD.sanitize("abc") == SD.default_data() and SD.sanitize(null) == SD.default_data() and SD.sanitize(5) == SD.default_data())
	_check("空辞書は初期データ", SD.sanitize({}) == SD.default_data())
	var s: Dictionary = SD.sanitize({"light_dust": -50})
	_check("負の光塵は0", s["light_dust"] == 0)
	_check("小数の光塵は整数に（JSON由来）", SD.sanitize({"light_dust": 12.0})["light_dust"] == 12 and typeof(SD.sanitize({"light_dust": 12.0})["light_dust"]) == TYPE_INT)
	_check("文字列の光塵は0", SD.sanitize({"light_dust": "999"})["light_dust"] == 0)
	_check("NaN・無限大は0", SD.sanitize({"light_dust": NAN})["light_dust"] == 0 and SD.sanitize({"light_dust": INF})["light_dust"] == 0)
	_check("光塵の上限", SD.sanitize({"light_dust": 9e15})["light_dust"] == SD.MAX_LIGHT_DUST)
	var u: Dictionary = SD.sanitize({"upgrades": {"hp": 3, "bad": "x", "zero": 0, "neg": -2, "big": 5000, 7: 1}})["upgrades"]
	_check("強化：正常値は残る", u.get("hp") == 3)
	_check("強化：不正値・0・負は除去", not u.has("bad") and not u.has("zero") and not u.has("neg"))
	_check("強化：上限99", u.get("big") == SD.MAX_UPGRADE_LEVEL)
	_check("強化：文字列でないキーは除去", not u.has(7))
	var fr: Array = SD.sanitize({"unlocked_fragments": ["a", "a", 5, "", "b", null]})["unlocked_fragments"]
	_check("欠片：重複・非文字列・空を除去", fr == ["a", "b"])
	_check("欠片が配列でなければ空", SD.sanitize({"unlocked_fragments": "x"})["unlocked_fragments"] == [])
	var unknown: Dictionary = SD.sanitize({"hack": 1, "light_dust": 5})
	_check("未知のキーは捨てる", not unknown.has("hack") and unknown["light_dust"] == 5)
	var src: Dictionary = {"light_dust": -1}
	SD.sanitize(src)
	_check("入力は書き換えない", src["light_dust"] == -1)
	var st: Dictionary = SD.sanitize({"settings": {"bgm_volume": 5, "se_volume": -1, "stick_sensitivity": 99, "vibration": "yes", "screen_shake": false}})["settings"]
	_check("音量は0〜1に収める", st["bgm_volume"] == 1.0 and st["se_volume"] == 0.0)
	_check("感度は0.5〜2.0", st["stick_sensitivity"] == 2.0)
	_check("型違いの設定は既定値", st["vibration"] == true)
	_check("正しい設定は保持", st["screen_shake"] == false)
	_check("設定が欠けても既定値", SD.sanitize({"settings": 5})["settings"] == SD.default_settings())
	_ended += 1


func test_save_sanitize_limits() -> void:
	print("[セーブ修復：エコー・図鑑]")
	var e1: Dictionary = _echo(10, 1.0)
	var e2: Dictionary = _echo(10, 2.0)
	var e3: Dictionary = _echo(10, 3.0)
	var e4: Dictionary = _echo(10, 4.0)
	var out: Array = SD.sanitize({"echoes": [e1, e2, e3, e4]})["echoes"]
	_check("エコーは最新3体まで", out.size() == 3)
	_check("古いものから捨てる（e1が消えe4が残る）", out[0]["samples"][0]["x"] == 2.0 and out[2]["samples"][0]["x"] == 4.0)
	_check("保存枠を増やせば残る（4体）", SD.sanitize({"echoes": [e1, e2, e3, e4]}, 4)["echoes"].size() == 4)
	_check("保存枠0なら空", SD.sanitize({"echoes": [e1]}, 0)["echoes"].is_empty())
	var mixed: Array = SD.sanitize({"echoes": [e1, {"version": 1}, "x", null, e2]})["echoes"]
	_check("壊れたエコーだけ除去", mixed.size() == 2)
	var huge: Dictionary = _echo(10)
	for i in 500:
		huge["samples"].append({"t": 99.0, "x": 0.0, "y": 0.0, "attack": false})
	_check("巨大なエコーは拒否", SD.sanitize({"echoes": [huge]})["echoes"].is_empty())
	var g: Array = []
	for i in 250:
		g.append({"room": i % 5, "floor": 0, "cause": "c%d" % i})
	var gl: Array = SD.sanitize({"gallery": g})["gallery"]
	_check("図鑑は200件まで・新しいものを残す", gl.size() == 200 and gl[199]["cause"] == "c249" and gl[0]["cause"] == "c50")
	var gbad: Array = SD.sanitize({"gallery": [{"room": "x", "cause": 5}, "bad", {"room": 3, "cause": "ok"}]})["gallery"]
	_check("図鑑：文字列でない原因は空、型違いのroomは0、辞書以外は除去", gbad.size() == 2 and gbad[0]["cause"] == "" and gbad[0]["room"] == 0 and gbad[1]["room"] == 3)
	var longc: String = "あ".repeat(500)
	_check("長すぎる文字列は切り詰める", SD.sanitize({"gallery": [{"cause": longc}]})["gallery"][0]["cause"].length() == SD.MAX_STRING_LEN)
	_ended += 1


func test_save_roundtrip() -> void:
	print("[セーブ保存→読込]")
	_fresh_dir()
	var r: Dictionary = SM.load_game(SAVE_PATH)
	_check("ファイルが無ければ new・初期データ", r["status"] == "new" and r["data"] == SD.default_data())
	var d: Dictionary = _sample_save()
	_check("保存成功", SM.save_game(SAVE_PATH, d))
	_check("一時ファイルが残らない", not FileAccess.file_exists(SAVE_PATH + SM.TMP_SUFFIX))
	var l: Dictionary = SM.load_game(SAVE_PATH)
	_check("読込 status=ok", l["status"] == "ok")
	_check("光塵・強化・欠片が一致", l["data"]["light_dust"] == 250 and l["data"]["upgrades"] == {"hp": 3, "attack": 2} and l["data"]["unlocked_fragments"] == ["sharp", "guard"])
	_check("設定・図鑑が一致", l["data"]["settings"]["bgm_volume"] == 0.5 and l["data"]["gallery"][0]["cause"] == "lost_guard")
	_check("エコーが再生できる形で復元", l["data"]["echoes"].size() == 1 and Player.new().load_data(l["data"]["echoes"][0]))
	_check("保存→読込→保存→読込で不変", SM.save_game(SAVE_PATH, l["data"]) and SM.load_game(SAVE_PATH)["data"] == l["data"])
	_check("2回保存するとバックアップが作られる", FileAccess.file_exists(SAVE_PATH + SM.BAK_SUFFIX))
	var dirty: Dictionary = _sample_save()
	dirty["light_dust"] = -999
	SM.save_game(SAVE_PATH, dirty)
	_check("不正な値は保存前に修復される", SM.load_game(SAVE_PATH)["data"]["light_dust"] == 0)
	SM.delete_all(SAVE_PATH)
	_ended += 1


func test_save_recovery() -> void:
	print("[セーブ破損からの復旧]")
	_fresh_dir()
	var a: Dictionary = _sample_save()
	a["light_dust"] = 100
	var b: Dictionary = _sample_save()
	b["light_dust"] = 200
	SM.save_game(SAVE_PATH, a)
	SM.save_game(SAVE_PATH, b)
	_check("最新は200", SM.load_game(SAVE_PATH)["data"]["light_dust"] == 200)
	_write_text(SAVE_PATH, "{\"version\": 1, \"light_dust\": 9")  # 途中で切れたJSON
	var r: Dictionary = SM.load_game(SAVE_PATH)
	_check("途中で切れた本番→バックアップ(100)から復元", r["status"] == "backup" and r["data"]["light_dust"] == 100)
	_write_text(SAVE_PATH, "")
	_check("空ファイル→バックアップから復元", SM.load_game(SAVE_PATH)["status"] == "backup")
	_write_text(SAVE_PATH, "これはJSONではない")
	_check("文字化け→バックアップから復元", SM.load_game(SAVE_PATH)["status"] == "backup")
	_write_text(SAVE_PATH, "[1,2,3]")
	_check("配列JSON→バックアップから復元", SM.load_game(SAVE_PATH)["status"] == "backup")
	_write_text(SAVE_PATH, "{\"light_dust\": 5}")
	_check("バージョン無し→不正扱いでバックアップ", SM.load_game(SAVE_PATH)["status"] == "backup")
	# 壊れた本番でバックアップを潰さない
	SM.save_game(SAVE_PATH, b)
	_write_text(SAVE_PATH, "壊れた")
	SM.save_game(SAVE_PATH, b)
	var after: Dictionary = SM.load_game(SAVE_PATH)
	_check("壊れた本番の上に保存しても復旧できる", after["status"] == "ok" and after["data"]["light_dust"] == 200)
	_check("バックアップは正常なまま", SM._read_valid(SAVE_PATH + SM.BAK_SUFFIX).ok)
	# 両方壊れた
	_write_text(SAVE_PATH, "x")
	_write_text(SAVE_PATH + SM.BAK_SUFFIX, "y")
	var both: Dictionary = SM.load_game(SAVE_PATH)
	_check("両方壊れたら reset・初期データ（クラッシュしない）", both["status"] == "reset" and both["data"] == SD.default_data())
	# 本番だけ消えた
	SM.delete_all(SAVE_PATH)
	SM.save_game(SAVE_PATH, a)
	SM.save_game(SAVE_PATH, b)
	DirAccess.remove_absolute(SAVE_PATH)
	_check("本番だけ消えてもバックアップから復元", SM.load_game(SAVE_PATH)["status"] == "backup")
	# 新しいバージョン
	SM.delete_all(SAVE_PATH)
	_write_text(SAVE_PATH, JSON.stringify({"version": 99, "light_dust": 5}))
	var newer: Dictionary = SM.load_game(SAVE_PATH)
	_check("新しい版のデータは too_new（上書き注意）", newer["status"] == "too_new" and newer["data"] == SD.default_data())
	_check("読み込みだけでは元ファイルを変更しない", JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))["version"] == 99)
	SM.delete_all(SAVE_PATH)
	_ended += 1


func test_save_failures() -> void:
	print("[セーブ失敗時の安全性]")
	_check("書き込めない場所でも false を返し落ちない", not SM.save_game("user://no_such_dir_xyz/save.json", SD.default_data()))
	_check("失敗しても一時ファイルを残さない", not FileAccess.file_exists("user://no_such_dir_xyz/save.json.tmp"))
	_fresh_dir()
	var d: Dictionary = _sample_save()
	for i in 20:
		d["light_dust"] = i * 10
		SM.save_game(SAVE_PATH, d)
	_check("連続20回保存しても最新が読める", SM.load_game(SAVE_PATH)["data"]["light_dust"] == 190)
	_check("連続保存後もバックアップは正常", SM._read_valid(SAVE_PATH + SM.BAK_SUFFIX).ok)
	SM.delete_all(SAVE_PATH)
	DirAccess.remove_absolute(SAVE_DIR)
	_check("後片付け完了", not DirAccess.dir_exists_absolute(SAVE_DIR))
	_ended += 1


func _upgrades() -> Dictionary:
	return Loader.load_json("res://data/upgrades.json")


func test_upgrade_data_and_cost() -> void:
	print("[永続強化：データとコスト]")
	var db: Dictionary = _upgrades()
	_check("upgrades.json 検証OK", Upg.validate(db).is_empty())
	_check("6種ある", db.size() == 6)
	_check("灯の強化 0→1 は20", Upg.next_cost(db, "hp", 0) == 20)
	_check("灯の強化 1→2 は40", Upg.next_cost(db, "hp", 1) == 40)
	_check("灯の強化 9→10 は200", Upg.next_cost(db, "hp", 9) == 200)
	_check("灯の強化 最大到達後は購入不可(-1)", Upg.next_cost(db, "hp", 10) == -1)
	var total: int = 0
	for lv in 10:
		total += Upg.next_cost(db, "hp", lv)
	_check("灯の強化を最大まで買う総額は1100", total == 1100)
	_check("記憶の目は300", Upg.next_cost(db, "fragment_eyes", 0) == 300 and Upg.next_cost(db, "fragment_eyes", 1) == -1)
	_check("選び直し 100/200/300", Upg.next_cost(db, "reroll", 0) == 100 and Upg.next_cost(db, "reroll", 2) == 300)
	_check("未知の強化は-1", Upg.next_cost(db, "zzz", 0) == -1)
	_check("負の段階は-1", Upg.next_cost(db, "hp", -1) == -1)
	_check("空データを検出", not Upg.validate({}).is_empty())
	_check("max_level 0 を検出", not Upg.validate({"x": {"name": "x", "max_level": 0, "base_cost": 5, "effects": [{"stat": "hp", "mode": "add", "per_level": 1}]}}).is_empty())
	_check("未知ステータスを検出", not Upg.validate({"x": {"name": "x", "max_level": 1, "base_cost": 5, "effects": [{"stat": "foo", "mode": "add", "per_level": 1}]}}).is_empty())
	_check("未知modeを検出", not Upg.validate({"x": {"name": "x", "max_level": 1, "base_cost": 5, "effects": [{"stat": "hp", "mode": "pow", "per_level": 1}]}}).is_empty())
	_check("コスト0を検出", not Upg.validate({"x": {"name": "x", "max_level": 1, "base_cost": 0, "effects": [{"stat": "hp", "mode": "add", "per_level": 1}]}}).is_empty())
	_ended += 1


func test_upgrade_buy() -> void:
	print("[永続強化：購入]")
	var db: Dictionary = _upgrades()
	var save: Dictionary = SD.default_data()
	save["light_dust"] = 100
	var r: Dictionary = Upg.buy(db, save, "hp")
	_check("購入成功", r["ok"] and r["cost"] == 20)
	_check("光塵が減る 100→80", r["data"]["light_dust"] == 80)
	_check("段階が上がる", r["data"]["upgrades"]["hp"] == 1)
	_check("元のデータは書き換えない", save["light_dust"] == 100 and save["upgrades"].is_empty())
	var r2: Dictionary = Upg.buy(db, r["data"], "hp")
	_check("2段階目は40", r2["ok"] and r2["cost"] == 40 and r2["data"]["light_dust"] == 40)
	var poor: Dictionary = Upg.buy(db, SD.default_data(), "attack")
	_check("光塵不足は失敗・理由つき", not poor["ok"] and poor["reason"] == "not_enough_dust" and poor["cost"] == 25)
	_check("失敗時はデータ不変", poor["data"] == SD.default_data())
	var exact: Dictionary = SD.default_data()
	exact["light_dust"] = 25
	var e: Dictionary = Upg.buy(db, exact, "attack")
	_check("ちょうどの光塵で買える（残り0）", e["ok"] and e["data"]["light_dust"] == 0)
	_check("未知の強化は unknown", Upg.buy(db, save, "zzz")["reason"] == "unknown")
	var rich: Dictionary = SD.default_data()
	rich["light_dust"] = 5000
	var cur: Dictionary = rich
	var bought: int = 0
	for i in 20:
		var br: Dictionary = Upg.buy(db, cur, "fragment_eyes")
		if br["ok"]:
			bought += 1
			cur = br["data"]
	_check("最大段階1の強化は1回しか買えない", bought == 1 and cur["light_dust"] == 4700)
	_check("最大後の理由は max_level", Upg.buy(db, cur, "fragment_eyes")["reason"] == "max_level")
	var cur2: Dictionary = rich
	var spent: int = 0
	for i in 15:
		var br2: Dictionary = Upg.buy(db, cur2, "hp")
		if br2["ok"]:
			spent += br2["cost"]
			cur2 = br2["data"]
	_check("灯の強化は10段階で止まり、総額1100", cur2["upgrades"]["hp"] == 10 and spent == 1100 and cur2["light_dust"] == 5000 - 1100)
	var bad: Dictionary = {"light_dust": 100, "upgrades": "壊れた"}
	var rb: Dictionary = Upg.buy(db, bad, "hp")
	_check("壊れた強化欄でも落ちず購入できる", rb["ok"] and rb["data"]["upgrades"]["hp"] == 1)
	SM.delete_all("user://upg_test.json")
	_fresh_dir()
	SM.save_game(SAVE_PATH, r2["data"])
	var back: Dictionary = SM.load_game(SAVE_PATH)["data"]
	_check("購入結果が保存→読込で保たれる", back["upgrades"]["hp"] == 2 and back["light_dust"] == 40)
	SM.delete_all(SAVE_PATH)
	DirAccess.remove_absolute(SAVE_DIR)
	_ended += 1


func test_upgrade_apply() -> void:
	print("[永続強化：ステータス反映]")
	var db: Dictionary = _upgrades()
	var p: Dictionary = _player()
	var none: Dictionary = Upg.apply(p, {}, db)
	_check("強化なし：基本どおり・3択・再抽選0・エコー3", none["player"]["hp"] == 100 and none["fragment_choices"] == 3 and none["rerolls"] == 0 and none["echo_slots"] == 3)
	_check("灯の強化3段階：HP115", Upg.apply(p, {"hp": 3}, db)["player"]["hp"] == 115)
	_check("刃の強化2段階：攻撃12", Upg.apply(p, {"attack": 2}, db)["player"]["attack"] == 12)
	_check("足の強化5段階：速度121", is_equal_approx(Upg.apply(p, {"speed": 5}, db)["player"]["move_speed"], 121.0))
	_check("記憶の目：4択", Upg.apply(p, {"fragment_eyes": 1}, db)["fragment_choices"] == 4)
	_check("選び直し3段階：3回", Upg.apply(p, {"reroll": 3}, db)["rerolls"] == 3)
	_check("エコー保存枠2段階：5体", Upg.apply(p, {"echo_slots": 2}, db)["echo_slots"] == 5)
	_check("上限超えのセーブ値は上限に丸める（hp 50→10段階=150）", Upg.apply(p, {"hp": 50}, db)["player"]["hp"] == 150)
	_check("未知の強化・不正な値は無視", Upg.apply(p, {"zzz": 3, "hp": "x"}, db)["player"]["hp"] == 100)
	_check("入力のplayer辞書は書き換えない", p["hp"] == 100 and p["attack"] == 10)
	var up: Dictionary = Upg.apply(p, {"hp": 2, "attack": 1}, db)
	var final: Dictionary = Stats.build(up["player"], ["sharp"], _frags())
	_check("強化＋欠片が合算（攻撃10+1+3=14、HP110）", final["attack"] == 14 and final["max_hp"] == 110)
	_check("保存枠が保存の上限に反映される", SD.sanitize({"echoes": [_echo(10), _echo(10), _echo(10), _echo(10), _echo(10)]}, Upg.apply(p, {"echo_slots": 2}, db)["echo_slots"])["echoes"].size() == 5)
	_ended += 1


func _layout() -> Dictionary:
	return Loader.load_json("res://data/run_layout.json")


func _enemies() -> Dictionary:
	return Loader.load_json("res://data/enemies.json")


func _gen(seed_value: int, floors: int = 2) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return Planner.generate(rng, _layout(), _enemies(), floors)


func test_run_layout_data() -> void:
	print("[ラン構成：データ検証]")
	var lay: Dictionary = _layout()
	var en: Dictionary = _enemies()
	_check("run_layout.json 検証OK", Planner.validate(lay, en).is_empty())
	_check("敵データ検証もOK（cost追加後）", Loader.validate_enemies(en).is_empty())
	_check("敵コスト 1/2/3、ボスは0", en["lost_drop"]["cost"] == 1 and en["lost_shade"]["cost"] == 2 and en["lost_guard"]["cost"] == 3 and en["boss_tide"]["cost"] == 0)
	_check("フロア4つ・予算が右肩上がり", lay["floors"].size() == 4 and lay["floors"][0]["room_budgets"][0] < lay["floors"][3]["room_budgets"][1])
	var bad_enemy: Dictionary = lay.duplicate(true)
	bad_enemy["floors"][0]["allowed"] = ["ghost"]
	_check("未知の敵を検出", not Planner.validate(bad_enemy, en).is_empty())
	var bad_budget: Dictionary = lay.duplicate(true)
	bad_budget["floors"][0]["room_budgets"] = [0]
	_check("敵を置けない予算を検出", not Planner.validate(bad_budget, en).is_empty())
	var bad_boss: Dictionary = lay.duplicate(true)
	bad_boss["boss"] = "nobody"
	_check("未知のボスを検出", not Planner.validate(bad_boss, en).is_empty())
	var overlap: Dictionary = lay.duplicate(true)
	overlap["room"]["grid_step"] = 40
	_check("敵が重なる設定を検出", not Planner.validate(overlap, en).is_empty())
	var tiny: Dictionary = lay.duplicate(true)
	tiny["room"]["width"] = 100
	tiny["room"]["height"] = 100
	_check("部屋が狭すぎる設定を検出", not Planner.validate(tiny, en).is_empty())
	_check("roomが無いデータを検出", not Planner.validate({}, en).is_empty())
	var free_enemy: Dictionary = en.duplicate(true)
	free_enemy["lost_drop"]["cost"] = 0
	_check("cost0の敵を検出", not Planner.validate(lay, free_enemy).is_empty())
	_ended += 1


func test_run_generation() -> void:
	print("[ラン構成：生成]")
	var a: Array[Dictionary] = _gen(42)
	_check("試作品（2フロア）は4部屋", a.size() == 4)
	_check("最後の部屋はボス", a[3]["type"] == "boss" and a[3]["enemies"].size() == 1 and a[3]["enemies"][0]["id"] == "boss_tide")
	_check("ボス以外は戦闘部屋", a[0]["type"] == "combat" and a[1]["type"] == "combat" and a[2]["type"] == "combat")
	_check("フロア番号が順に並ぶ", a[0]["floor"] == 0 and a[1]["floor"] == 0 and a[2]["floor"] == 1 and a[3]["floor"] == 1)
	_check("フル構成（4フロア）は8部屋・最後がボス", _gen(42, 4).size() == 8 and _gen(42, 4)[7]["type"] == "boss")
	_check("1フロアなら2部屋・ボス1", _gen(42, 1).size() == 2 and _gen(42, 1)[1]["type"] == "boss")
	_check("フロア数が範囲外でも安全（0→1、99→4）", _gen(1, 0).size() == 2 and _gen(1, 99).size() == 8)
	_check("同じシードなら完全に同じ", _gen(777) == _gen(777))
	var differs: bool = false
	for s in range(1, 30):
		if _gen(s) != _gen(s + 1000):
			differs = true
	_check("シードが違えば結果が変わる", differs)
	var drop_only: bool = true
	for s in 200:
		for e in _gen(s)[0]["enemies"]:
			if e["id"] == "lost_guard":
				drop_only = false
	_check("1フロア目にはロスト・ガードが出ない", drop_only)
	var guard_seen: bool = false
	for s in 200:
		for e in _gen(s)[2]["enemies"]:
			if e["id"] == "lost_guard":
				guard_seen = true
	_check("2フロア目ではロスト・ガードが出る", guard_seen)
	var layout: Dictionary = _layout()
	var no_leak: bool = true
	var before: String = JSON.stringify(layout)
	var rng := RandomNumberGenerator.new()
	Planner.generate(rng, layout, _enemies(), 4)
	_check("入力データを書き換えない", JSON.stringify(layout) == before)
	# グローバル乱数に依存しない（同じseedの間にグローバル乱数を動かしても同じ）
	var x1: Array[Dictionary] = _gen(5)
	randomize()
	var _burn: float = randf()
	_check("グローバル乱数の影響を受けない", _gen(5) == x1)
	_check("JSONに保存できる形", JSON.parse_string(JSON.stringify(_gen(3))) != null)
	_ended += 1


func test_run_property() -> void:
	print("[ラン構成：全シード検査（2000通り）]")
	var lay: Dictionary = _layout()
	var en: Dictionary = _enemies()
	var room: Dictionary = lay["room"]
	var start := Vector2(room["player_start"]["x"], room["player_start"]["y"])
	var bad_budget: int = 0
	var bad_empty: int = 0
	var bad_count: int = 0
	var bad_bounds: int = 0
	var bad_player: int = 0
	var bad_overlap: int = 0
	var bad_unused: int = 0
	var total_rooms: int = 0
	for s in 2000:
		var floors: int = 1 + (s % 4)
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var run: Array[Dictionary] = Planner.generate(rng, lay, en, floors)
		for r in run:
			total_rooms += 1
			if r["type"] != "combat":
				continue
			var cost: int = 0
			var min_allowed: int = 1000
			for id in lay["floors"][r["floor"]]["allowed"]:
				min_allowed = mini(min_allowed, int(en[id]["cost"]))
			for e in r["enemies"]:
				cost += int(en[e["id"]]["cost"])
			if cost > r["budget"]:
				bad_budget += 1
			if r["enemies"].is_empty():
				bad_empty += 1
			if r["enemies"].size() > int(room["max_enemies"]):
				bad_count += 1
			if r["budget"] - cost >= min_allowed and r["enemies"].size() < int(room["max_enemies"]):
				bad_unused += 1  # まだ置けるのに予算を余らせた
			for i in r["enemies"].size():
				var p := Vector2(r["enemies"][i]["x"], r["enemies"][i]["y"])
				if p.x < room["margin"] or p.x > room["width"] - room["margin"] or p.y < room["margin"] or p.y > room["height"] - room["margin"]:
					bad_bounds += 1
				if p.distance_to(start) < room["min_player_distance"]:
					bad_player += 1
				for j in range(i + 1, r["enemies"].size()):
					if p.distance_to(Vector2(r["enemies"][j]["x"], r["enemies"][j]["y"])) < room["min_enemy_distance"]:
						bad_overlap += 1
	_check("検査した部屋数が十分（5000以上）", total_rooms >= 5000)
	_check("敵コスト合計が予算を超えない", bad_budget == 0)
	_check("敵が0体の戦闘部屋がない", bad_empty == 0)
	_check("敵数が上限(8)以内", bad_count == 0)
	_check("置ける限り予算を使う", bad_unused == 0)
	_check("全ての敵が部屋の内側", bad_bounds == 0)
	_check("開始位置から140px以上離れている", bad_player == 0)
	_check("敵同士が36px以上離れている", bad_overlap == 0)
	_ended += 1
