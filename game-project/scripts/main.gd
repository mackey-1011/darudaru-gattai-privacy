extends Node2D
## 起動確認用のメインシーン。実行して「Godot環境OK」がコンソールに出れば成功。

func _ready() -> void:
	print("Godot環境OK: ", Engine.get_version_info().string)
