extends SceneTree
## 自動テスト。実行：godot --headless -s tests/run_tests.gd
## 終了コード 0=全合格 / 1=失敗あり

const Recorder := preload("res://scripts/echo/echo_recorder.gd")
const Player := preload("res://scripts/echo/echo_player.gd")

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
