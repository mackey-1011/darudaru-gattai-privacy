class_name EchoPlayer
extends RefCounted
## エコー再生：EchoRecorder.export() のデータを時間に沿って再生する。
## 位置はサンプル間を補間するので、動きがカクつかない。

var _samples: Array = []
var _interval: float = 0.1
var _time: float = 0.0


## 読み込み。壊れた/不正なデータなら false を返し、何も変更しない。
func load_data(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if data.get("version", -1) != EchoRecorder.FORMAT_VERSION:
		return false
	var rate: Variant = data.get("sample_rate", 0)
	if (typeof(rate) != TYPE_INT and typeof(rate) != TYPE_FLOAT) or rate <= 0:
		return false
	var samples: Variant = data.get("samples", null)
	if typeof(samples) != TYPE_ARRAY or samples.is_empty():
		return false
	for s in samples:
		if typeof(s) != TYPE_DICTIONARY:
			return false
		for key in ["x", "y"]:
			var v: Variant = s.get(key, null)
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
				return false
		if typeof(s.get("attack", null)) != TYPE_BOOL:
			return false
	_samples = samples
	_interval = 1.0 / float(rate)
	_time = 0.0
	return true


func advance(delta: float) -> void:
	_time = minf(_time + delta, duration())


func duration() -> float:
	if _samples.is_empty():
		return 0.0
	return (_samples.size() - 1) * _interval


func is_finished() -> bool:
	return _samples.is_empty() or _time >= duration()


func position() -> Vector2:
	if _samples.is_empty():
		return Vector2.ZERO
	var idx: int = mini(int(_time / _interval), _samples.size() - 1)
	var cur: Dictionary = _samples[idx]
	var p0 := Vector2(cur["x"], cur["y"])
	if idx >= _samples.size() - 1:
		return p0
	var nxt: Dictionary = _samples[idx + 1]
	var frac: float = (_time - idx * _interval) / _interval
	return p0.lerp(Vector2(nxt["x"], nxt["y"]), clampf(frac, 0.0, 1.0))


## 現在の区間で攻撃していたか（再生側はこれを見て自動攻撃を撃つ）
func is_attacking() -> bool:
	if _samples.is_empty():
		return false
	var idx: int = mini(int(_time / _interval), _samples.size() - 1)
	return _samples[idx]["attack"]
