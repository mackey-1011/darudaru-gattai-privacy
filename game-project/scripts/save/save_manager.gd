class_name SaveManager
extends RefCounted
## セーブの読み書き。保存の途中で電源が落ちても、前回のデータが残るようにする。
##
## 保存手順：①一時ファイル(.tmp)に書く → ②書けたか読み戻して確認 →
##           ③今のセーブが正常なら .bak にコピー → ④.tmp を本番名に置き換える
## 読み込み：本番 → だめなら .bak → だめなら初期データ（理由を status で返す）
##
## status：ok=正常 / backup=バックアップから復元 / new=初回（ファイルなし）
##         reset=壊れていて初期化 / too_new=新しいバージョンのデータ（上書き注意）

const TMP_SUFFIX: String = ".tmp"
const BAK_SUFFIX: String = ".bak"


static func save_game(path: String, data: Dictionary, max_echoes: int = SaveData.DEFAULT_MAX_ECHOES) -> bool:
	var clean: Dictionary = SaveData.sanitize(data, max_echoes)
	var text: String = JSON.stringify(clean)
	var tmp: String = path + TMP_SUFFIX

	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("セーブ用ファイルを開けません: %s" % tmp)
		return false
	f.store_string(text)
	f.close()

	# 読み戻して、書いた内容が壊れていないか確認
	if FileAccess.get_file_as_string(tmp) != text:
		push_error("セーブの書き込み確認に失敗しました")
		DirAccess.remove_absolute(tmp)
		return false

	# 今のセーブが正常な場合だけバックアップにする（壊れたものでバックアップを潰さない）
	if FileAccess.file_exists(path) and _read_valid(path).ok:
		DirAccess.copy_absolute(path, path + BAK_SUFFIX)

	var err: int = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("セーブの確定に失敗しました (エラー%d)" % err)
		DirAccess.remove_absolute(tmp)
		return false
	return true


## 戻り値：{"data": Dictionary, "status": String}
static func load_game(path: String, max_echoes: int = SaveData.DEFAULT_MAX_ECHOES) -> Dictionary:
	var has_main: bool = FileAccess.file_exists(path)
	var has_bak: bool = FileAccess.file_exists(path + BAK_SUFFIX)
	if not has_main and not has_bak:
		return {"data": SaveData.default_data(), "status": "new"}

	var main: Dictionary = _read_valid(path, max_echoes)
	if main.ok:
		return {"data": main.data, "status": "ok"}
	var bak: Dictionary = _read_valid(path + BAK_SUFFIX, max_echoes)
	if bak.ok:
		push_warning("セーブが壊れていたため、バックアップから復元しました")
		return {"data": bak.data, "status": "backup"}
	if main.too_new or bak.too_new:
		return {"data": SaveData.default_data(), "status": "too_new"}
	push_error("セーブとバックアップの両方が壊れていたため、初期化しました")
	return {"data": SaveData.default_data(), "status": "reset"}


## テストや「データ削除」用。本番・バックアップ・一時ファイルを全て消す。
static func delete_all(path: String) -> void:
	for p in [path, path + BAK_SUFFIX, path + TMP_SUFFIX]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


static func _read_valid(path: String, max_echoes: int = SaveData.DEFAULT_MAX_ECHOES) -> Dictionary:
	var result := {"ok": false, "too_new": false, "data": {}}
	if not FileAccess.file_exists(path):
		return result
	# JSON.new().parse は、壊れたファイルでもエンジンのエラー出力を出さずに失敗を返せる
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return result
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return result
	var ver: Variant = parsed.get("version")
	if not SaveData._is_num(ver) or roundi(float(ver)) < 1:
		return result
	if roundi(float(ver)) > SaveData.CURRENT_VERSION:
		result.too_new = true
		return result
	result.ok = true
	result.data = SaveData.sanitize(parsed, max_echoes)
	return result
