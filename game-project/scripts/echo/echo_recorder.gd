class_name EchoRecorder
extends RefCounted
## エコー記録：直前 MAX_SECONDS 秒間の位置と攻撃を SAMPLE_INTERVAL 秒ごとに保存する。
## 毎フレーム tick() を呼ぶだけでよい。死亡時に export() で保存用データを得る。

const SAMPLE_INTERVAL: float = 0.1  # 10サンプル/秒
const MAX_SECONDS: float = 15.0
const MAX_SAMPLES: int = int(MAX_SECONDS / SAMPLE_INTERVAL)  # 150
const FORMAT_VERSION: int = 1

var _samples: Array[Dictionary] = []
var _accum: float = 0.0
var _clock: float = 0.0
var _attack_pending: bool = false


func tick(delta: float, pos: Vector2, attacking: bool) -> void:
	if attacking:
		_attack_pending = true
	_accum += delta
	# 1フレームが長い場合も、取りこぼさずサンプルを打つ
	while _accum >= SAMPLE_INTERVAL:
		_accum -= SAMPLE_INTERVAL
		_clock += SAMPLE_INTERVAL
		_samples.append({"t": _clock, "x": pos.x, "y": pos.y, "attack": _attack_pending})
		_attack_pending = false
		if _samples.size() > MAX_SAMPLES:
			_samples.pop_front()


func sample_count() -> int:
	return _samples.size()


func clear() -> void:
	_samples.clear()
	_accum = 0.0
	_clock = 0.0
	_attack_pending = false


## 保存用データ（JSON化可能）。時刻は先頭を0に揃える。
func export() -> Dictionary:
	var out: Array = []
	if not _samples.is_empty():
		var t0: float = _samples[0]["t"]
		for s in _samples:
			out.append({
				"t": snappedf(s["t"] - t0, 0.001),
				"x": s["x"], "y": s["y"], "attack": s["attack"],
			})
	return {"version": FORMAT_VERSION, "sample_rate": int(1.0 / SAMPLE_INTERVAL), "samples": out}
