extends Node
## Автообновление через выпуски GitHub: описание выпуска подписано, файл качается в фоне,
## сверяется с подписью и заменяет игру только по кнопке в меню.

const MAX_FILE := 400 * 1024 * 1024

var state := ""          # "", "load", "ready", "page", "fail"
var info := {}           # проверенное описание выпуска
var http: HTTPRequest
var exe := ""            # файл игры, который будет заменён


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in 4:
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false


## Разбирает version.json; пустой словарь — подделка, мусор или не новее нашей версии
static func parse(raw: PackedByteArray, key_pem: String, mine: String, os: String) -> Dictionary:
	if raw.size() > 65536:
		return {}
	var j := JSON.new()
	if j.parse(raw.get_string_from_utf8()) != OK or not (j.data is Dictionary):
		return {}
	var text = j.data.get("data")
	var sig = j.data.get("sig")
	if not (text is String and sig is String):
		return {}
	var key := CryptoKey.new()
	if key.load_from_string(key_pem, true) != OK:
		return {}
	var hash := (text as String).sha256_buffer()
	if not Crypto.new().verify(HashingContext.HASH_SHA256, hash, Marshalls.base64_to_raw(sig), key):
		return {}
	if j.parse(text) != OK or not (j.data is Dictionary):
		return {}
	var d: Dictionary = j.data
	var f = d.get("files", {}).get(os) if d.get("files") is Dictionary else null
	if not (d.get("version") is String) or not newer(d.version, mine) or not (f is Dictionary):
		return {}
	if not (f.get("name") is String and f.get("sha256") is String) or not (f.name as String).is_valid_filename():
		return {}
	var size := int(f.get("size", 0))
	if size <= 0 or size > MAX_FILE:
		return {}
	return {"version": d.version, "name": f.name, "sha256": (f.sha256 as String).to_lower(), "size": size}


func _base() -> String:
	return "https://github.com/%s/releases/latest/download/" % UpdateCfg.REPO


func _ready() -> void:
	if OS.is_debug_build() or UpdateCfg.REPO == "" or UpdateCfg.KEY == "" or DisplayServer.get_name() == "headless":
		return
	exe = OS.get_environment("APPIMAGE") if OS.get_name() == "Linux" else OS.get_executable_path()
	if exe != "" and OS.get_name() != "Android":
		_clean()
	http = HTTPRequest.new()
	http.use_threads = true
	http.timeout = 20.0
	http.body_size_limit = 65536
	add_child(http)
	http.request_completed.connect(_got_info, CONNECT_ONE_SHOT)
	http.request(_base() + "version.json")


## Прошлая версия остаётся рядом как .old: убираем её, когда новая уже запустилась
func _clean() -> void:
	for i in 10:
		if not FileAccess.file_exists(exe + ".old") or DirAccess.remove_absolute(exe + ".old") == OK:
			return
		await get_tree().create_timer(1.0).timeout


func _got_info(res: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if res != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	info = parse(body, UpdateCfg.KEY, version(), OS.get_name().to_lower())
	if info.is_empty():
		return
	if OS.get_name() == "Android" or exe == "":
		state = "page"
		return
	# проверяем, что в папку игры вообще можно писать
	var f := FileAccess.open(exe + ".new", FileAccess.WRITE)
	if f == null:
		state = "page"
		return
	f.close()
	state = "load"
	http.timeout = 0.0
	http.body_size_limit = int(info.size)
	http.download_file = exe + ".new"
	http.request_completed.connect(_got_file, CONNECT_ONE_SHOT)
	if http.request(_base() + str(info.name).uri_encode()) != OK:
		_fail()


func _got_file(res: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	http.download_file = ""
	if res != HTTPRequest.RESULT_SUCCESS or code != 200 or not _good():
		_fail()
		return
	state = "ready"


func _good() -> bool:
	return FileAccess.get_sha256(exe + ".new") == str(info.sha256)


func _fail() -> void:
	state = "fail"
	DirAccess.remove_absolute(exe + ".new")


func progress() -> int:
	return clampi(int(100.0 * http.get_downloaded_bytes() / float(info.size)), 0, 100) if state == "load" else 0


## Надпись для кнопки в меню; пусто — показывать нечего
func label() -> String:
	match state:
		"load": return "Качаю обновление %s: %d%%" % [info.version, progress()]
		"ready": return "Обновить до %s и перезапустить" % info.version
		"page", "fail": return "Скачать версию %s" % info.version
	return ""


func press() -> String:
	if state == "page" or state == "fail":
		OS.shell_open("https://github.com/%s/releases/latest" % UpdateCfg.REPO)
		return ""
	if state != "ready":
		return ""
	if not _good():
		_fail()
		return "Файл обновления повреждён. Скачай его вручную."
	if FileAccess.file_exists(exe + ".old"):
		DirAccess.remove_absolute(exe + ".old")
	if DirAccess.rename_absolute(exe, exe + ".old") != OK:
		state = "page"
		return "Не получилось заменить файл игры. Скачай новую версию вручную."
	if DirAccess.rename_absolute(exe + ".new", exe) != OK:
		DirAccess.rename_absolute(exe + ".old", exe)
		state = "page"
		return "Не получилось заменить файл игры. Скачай новую версию вручную."
	if OS.get_name() == "Linux":
		FileAccess.set_unix_permissions(exe, 0x1ED)   # rwxr-xr-x
	if OS.create_process(exe, []) <= 0:
		return "Обновление готово. Запусти игру заново."
	get_tree().quit()
	return ""
