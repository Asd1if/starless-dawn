extends Node
## Сеть и лобби (автозагрузка "Net"). Сервер авторитетный: хост считает игру, клиенты шлют ввод.

signal lobby_updated
signal game_start(cfg: Dictionary)
signal to_lobby
signal failed(msg: String)
signal join_status(msg: String)

const DEFAULT_PORT := 24565
const VERSION := 8            # растёт, когда меняются правила обмена: разные версии не соединяем
const MAX_PLAYERS := 4
const SCORES_PATH := "user://scores.json"
const PROFILE_PATH := "user://profile.json"
const B32 := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"  # без I, L, O, U — чтобы не путать при вводе

var players := {}          # id -> {"name": String, "color": int}
var mode := "coop"         # "coop" | "pvp"
var seed_ := 0
var planet := 0            # планета старта
var my_name := "Космонавт"
var my_color := 6
var in_game := false
var mode_now := "coop"     # режим идущей игры
var connected := false     # в комнате (хост или клиент)
var is_solo := false
var debug := {}            # флаги из командной строки
var my_helmet := 0
var my_look := {"visor": 0, "pattern": 0, "pack": 0, "gun": 0, "rocket": 0, "trail": 0, "ship": 0}
var trying := {}           # что примеряют в меню наведением мыши: {слот: номер}
var profile := {"kills": 0, "best": 0, "bosses": 0, "revives": 0, "games": 0, "home": 0, "planet": 0, "helmet": 0, "look": {}, "name": "Космонавт", "color": 6}
var room_code := ""        # код приглашения (16 символов)
var room_status := ""      # что с доступом из интернета
var room_ok := false       # код работает через интернет
var p2p: P2P
var joining := false       # идёт подбор адреса, ошибки отдельных попыток не показываем
var join_code := ""         # по какому коду входим
var hello_of := {}         # гость -> случайный вопрос, на который он должен ответить (хост)
var hello_t := {}          # гость -> до какого времени ждём ответ
var rate := {}             # "кто|что" -> [остаток, время]: ограничение частоты сообщений
var upnp_gen := 0
var upnp_threads: Array = []
var mapped_port := 0
var keys := {}             # гость -> его постоянный ключ у этого хоста: по нему узнаём вернувшихся
var session = null         # идущая игра (game.gd) у хоста
var loaded := {}           # сохранённая кампания, которую сейчас запускаем
var retry_to := ""         # куда возвращаемся после обрыва
var retry_end := 0.0
var retry_gen := 0
var home_planet := -1      # что было выбрано до загрузки сохранения
var join_addr := ""        # что ввели при входе: код или адрес


func _ready() -> void:
	randomize()
	seed_ = randi() % 1000000
	_load_profile()
	p2p = P2P.new()
	add_child(p2p)
	p2p.host_changed.connect(_update_room)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func():
		if not joining:
			_fail("Не удалось подключиться к серверу"))
	multiplayer.server_disconnected.connect(_lost)


## Создать комнату. Перед запуском сервера узнаём внешний адрес порта (STUN), поэтому await.
func host(port: int) -> String:
	stop_retry()
	var picked := seed_   # карту могли выбрать заранее
	leave()
	seed_ = picked
	keys = {1: _my_key(str(profile.hostid))}
	var lan_only := debug.has("lan")
	var g := p2p.gen
	if not lan_only:
		p2p.info = await p2p.stun(port)
		if g != p2p.gen:
			return ""
	var peer := ENetMultiplayerPeer.new()
	if not lan_only and p2p.info.ip != "":
		peer.set_bind_ip(p2p.info.bind)  # в обход VPN-туннеля, иначе прямого соединения не будет
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return "Не удалось создать сервер на порту %d (занят?)" % port
	multiplayer.multiplayer_peer = peer
	is_solo = false
	in_game = false
	connected = true
	players = {1: _my_info()}
	room_code = make_code()
	(multiplayer as SceneMultiplayer).server_relay = false  # гости не могут писать друг другу мимо хоста
	p2p.set_code(room_code)
	if not lan_only:
		p2p.start_host(peer.host)
		_open_port(port)
	_update_room()
	return ""


func _update_room() -> void:
	if not connected or is_solo or not multiplayer.is_server():
		return
	var has_ip: bool = p2p.info.get("ip", "") != ""
	room_ok = p2p.online() and (has_ip or not p2p.extra.is_empty())
	if debug.has("lan"):
		room_status = "Локальный режим: подключение по IP %s" % lan_ip()
	elif not p2p.online():
		room_status = "Подключаю комнату к интернету..."
	elif not room_ok:
		room_status = "Внешний адрес не определился: код сработает только в твоей сети."
	elif p2p.info.get("stable", false) or not p2p.extra.is_empty():
		room_status = "Комната в сети. Кидай код другу."
	else:
		room_status = "Комната в сети. У тебя строгая сеть: войдут почти все, но подключение дольше."
	lobby_updated.emit()


func join(ip: String, port: int, bind := "", local_port := 0) -> String:
	if ip.begins_with("127.") and not debug.has("auto"):
		ip = lan_ip()
	var peer := ENetMultiplayerPeer.new()
	if bind != "" and bind != "*":
		peer.set_bind_ip(bind)
	var err := peer.create_client(ip, port, 0, 0, 0, local_port)
	if err != OK:
		return "Ошибка подключения к %s:%d" % [ip, port]
	multiplayer.multiplayer_peer = peer
	is_solo = false
	in_game = false
	players = {}
	return ""


## Связь с хостом оборвалась посреди кооператива: пробуем вернуться сами
func _lost() -> void:
	if in_game and mode_now == "coop" and join_addr != "":
		retry_to = join_addr
		retry_end = Time.get_ticks_msec() / 1000.0 + 75.0
	_fail("Хост отключился")


func stop_retry() -> void:
	retry_to = ""
	retry_gen += 1


func _again() -> void:
	retry_gen += 1
	var g := retry_gen
	await get_tree().create_timer(2.5).timeout
	if g != retry_gen or retry_to == "" or connected or joining:
		return
	var err := join_text(retry_to, true)
	if err != "":
		_fail(err)


## Подключение по коду XXXX-XXXX-XXXX-XXXX или по IP[:порт]
func join_text(text: String, again := false) -> String:
	if not again:
		stop_retry()
	var s := text.strip_edges()
	if s == "":
		return "Введи код комнаты"
	if joining:
		return "Уже подключаюсь..."
	join_addr = s
	var c := normalize_code(s)
	if c != "":
		leave()
		_join_code(c)
		return ""
	var parts := s.split(":")
	if parts[0].is_valid_ip_address():
		join_code = ""
		if again:
			leave()
		return join(parts[0], int(parts[1]) if parts.size() > 1 else DEFAULT_PORT)
	return "Код неверный: проверь, все ли 16 символов на месте"


func _join_code(c: String) -> void:
	joining = true
	p2p.set_code(c)
	join_code = c
	var g := p2p.gen
	join_status.emit("Узнаю свой адрес...")
	p2p.info = await p2p.stun(0)
	if g != p2p.gen:
		joining = false
		return
	var my6 := P2P.global6()
	if my6 != "":
		p2p.info.six = [my6, randi_range(20000, 60000)]
	join_status.emit("Ищу комнату...")
	var nonce := Crypto.new().generate_random_bytes(8).hex_encode()
	var r: Dictionary = await p2p.ask_host(nonce)
	if g != p2p.gen:
		joining = false
		return
	if r.has("err"):
		joining = false
		_fail(r.err)
		return
	# свой адрес совпал с адресом хоста — мы за одним роутером, сначала пробуем локальную сеть
	var pub := []
	var lan := []
	var same: bool = p2p.info.ip == ""
	for a in r.c:
		if is_private_ip(a[0]):
			lan.append(a)
		else:
			pub.append(a)
			same = same or a[0] == p2p.info.ip
	if debug.has("nolan"):
		lan = []
	var order: Array = lan + pub if same or pub.is_empty() else pub
	# [адрес, порт, свой адрес, свой порт, сколько ждать, способ]
	var strict: bool = not p2p.info.get("stable", false) or not r.st
	var ways := []
	for a in order:
		ways.append([a[0], a[1], P2P.bind_for(a[0], p2p.info.bind), p2p.info.port, 4.0 if is_private_ip(a[0]) else (5.0 if strict else 10.0), ""])
	if my6 != "" and not r.six.is_empty():
		ways.insert(lan.size() if same else 0, [r.six[0], r.six[1], my6, p2p.info.six[1], 5.0, ""])
	if not pub.is_empty() and p2p.info.ip != "":
		if not p2p.info.stable and r.st:
			ways.append([pub[0][0], pub[0][1], p2p.info.bind, 0, 8.0, "a"])
		elif p2p.info.stable and not r.st:
			ways.append([pub[0][0], 0, p2p.info.bind, p2p.info.port, 8.0, "b"])
	if not (same or pub.is_empty()):
		# из-за VPN внешние адреса различаются и у соседей по одной сети: пробуем и местный адрес
		for a in lan:
			var mine := P2P.bind_for(a[0], "")
			if mine != "":
				ways.append([a[0], a[1], mine, p2p.info.port, 4.0, ""])
	for w in ways:
		join_status.emit("Соединяюсь напрямую..." if w[5] == "" else "Строгая сеть, подбираю порт...")
		if w[5] == "a":
			w[3] = await p2p.find_mine(w[0], w[1], nonce)
		elif w[5] == "b":
			w[1] = await p2p.find_his(w[0], nonce)
		if g != p2p.gen:
			joining = false
			return
		if w[1] == 0 or (w[5] == "a" and w[3] == 0):
			continue
		if join(w[0], w[1], w[2], w[3]) != "":
			continue
		var peer := multiplayer.multiplayer_peer
		var end := P2P.now() + float(w[4])
		var next := P2P.now() + 1.5
		while P2P.now() < end and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
			await get_tree().process_frame
			if g != p2p.gen:
				joining = false
				return
			if P2P.now() > next:
				next = P2P.now() + 1.5
				p2p.nudge(nonce)
		if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			joining = false
			p2p.nlog("connected via %s" % (("strict-" + w[5]) if w[5] != "" else ("IPv6" if w[0].contains(":") else ("LAN" if is_private_ip(w[0]) else "public"))))
			p2p.stop()
			return
		peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		await get_tree().process_frame
	joining = false
	_fail("Комната найдена, но соединиться не вышло: похоже, у вас обоих строгая сеть. Пусть комнату создаст тот, кто сидит с домашнего интернета.")


## Случайный код: 14 символов + 2 контрольных. Адресов внутри нет.
static func make_code() -> String:
	var s := ""
	for b in Crypto.new().generate_random_bytes(14):
		s += B32[b & 31]
	return _dashes(s + _check(s))


static func _check(s: String) -> String:
	var c := 0xA5C1
	for i in s.length():
		c = (c * 31 + B32.find(s[i]) + i) % 65521
	return B32[c & 31] + B32[(c >> 5) & 31]


static func _dashes(s: String) -> String:
	return "%s-%s-%s-%s" % [s.substr(0, 4), s.substr(4, 4), s.substr(8, 4), s.substr(12, 4)]


## Приводит введённый код к виду XXXX-XXXX-XXXX-XXXX; "" — код неверный
static func normalize_code(text: String) -> String:
	var s := ""
	for ch in text.to_upper():
		if ch == "O":
			ch = "0"
		elif ch == "I" or ch == "L":
			ch = "1"
		if ch in ["-", " ", "\n", "\r", "\t"]:
			continue
		if B32.find(ch) < 0:
			return ""
		s += ch
	if s.length() != 16 or _check(s.left(14)) != s.right(2):
		return ""
	return _dashes(s)


## Ответ на вопрос хоста. Сам код по сети не ходит: подслушанный ответ второй раз не подойдёт
static func proof(c: String, nonce: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, ("join|" + c).sha256_buffer(), nonce)


## Точно домашняя сеть. В отличие от is_private_ip не верит ни IPv6, ни адресам провайдера
static func is_home_ip(ip: String) -> bool:
	var o := ip.trim_prefix("::ffff:").split(".")
	if o.size() != 4:
		return false
	var a := int(o[0])
	var b := int(o[1])
	return a == 10 or a == 127 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31)


## Не больше per_sec сообщений в секунду от одного игрока, лишние отбрасываем
func allow(id: int, what: String, per_sec: float) -> bool:
	var k := "%d|%s" % [id, what]
	var t := Time.get_ticks_msec() / 1000.0
	var q: Array = rate.get(k, [per_sec, t])
	var left := minf(per_sec, float(q[0]) + (t - float(q[1])) * per_sec)
	rate[k] = [maxf(0.0, left - 1.0), t]
	return left >= 1.0


## Имя из сети: без переводов строк, невидимых и переворачивающих текст символов
static func clean_name(s: String) -> String:
	var out := ""
	for ch in s.left(64):
		var u := ch.unicode_at(0)
		if u < 32 or (u >= 0x7F and u < 0xA0) or (u >= 0x200B and u <= 0x200F) or (u >= 0x2028 and u <= 0x202E) or (u >= 0x2060 and u <= 0x206F) or u == 0xFEFF:
			continue
		out += ch
	return out.strip_edges().left(16)


## Гость проверяет и то, что прислал хост: чужая сборка могла прислать что угодно
static func clean_players(p: Dictionary) -> Dictionary:
	var out := {}
	for id in p:
		var q = p[id]
		if not (id is int and q is Dictionary) or out.size() >= MAX_PLAYERS:
			continue
		out[id] = {"name": clean_name(str(q.get("name", ""))), "color": _int(q.get("color"), 15), "helmet": _int(q.get("helmet"), Defs.HELMETS.size() - 1), "look": _int(q.get("look"), Defs.LOOK_MASK)}
	return out


static func _int(v, top: int) -> int:
	return clampi(int(v), 0, top) if v is int or v is float else 0


static func is_private_ip(ip: String) -> bool:
	var o := ip.split(".")
	if o.size() != 4:
		return true
	var a := int(o[0])
	var b := int(o[1])
	if a == 192 and b == 0:
		return true  # адрес-заглушка мобильных сетей на IPv6
	return a == 10 or a == 127 or a == 0 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) \
		or (a == 169 and b == 254) or (a == 100 and b >= 64 and b <= 127)


static func lan_ip() -> String:
	var l := P2P.local_ips()
	return l[0] if not l.is_empty() else "127.0.0.1"


## Если роутер умеет UPnP, просим открыть порт: так подключатся даже те, у кого сложный NAT.
## Долго, поэтому в отдельном потоке.
func _open_port(port: int) -> void:
	upnp_gen += 1
	var th := Thread.new()
	upnp_threads.append(th)
	UPNP.new()  # класс должен впервые создаваться в главном потоке
	th.start(_upnp_work.bind(upnp_gen, port))


func _upnp_work(gen: int, port: int) -> void:
	var u := UPNP.new()
	u.discover_multicast_if = lan_ip()  # иначе при включённом VPN роутер ищется не в той сети
	var ip := ""
	var ok := false
	if u.discover(2500, 2) == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		ip = u.query_external_address()
		ok = u.add_port_mapping(port, port, "Dom za 4 planety", "UDP", 43200) == UPNP.UPNP_RESULT_SUCCESS
		if not ok:
			ok = u.add_port_mapping(port, port, "Dom za 4 planety", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS
	call_deferred("_port_done", gen, port, ip, ok)


func _port_done(gen: int, port: int, ip: String, ok: bool) -> void:
	if ok:
		mapped_port = port
	if gen != upnp_gen or not connected:
		_close_port()
		return
	if ok and ip != "" and not is_private_ip(ip):
		p2p.extra = [[ip, port]]
		_update_room()


func _close_port() -> void:
	if mapped_port == 0:
		return
	var port := mapped_port
	mapped_port = 0
	var th := Thread.new()
	upnp_threads.append(th)
	th.start(func():
		var u := UPNP.new()
		u.discover_multicast_if = lan_ip()
		if u.discover(2000, 2) == UPNP.UPNP_RESULT_SUCCESS:
			u.delete_port_mapping(port, "UDP"))


func _exit_tree() -> void:
	_close_port()
	for th in upnp_threads:
		th.wait_to_finish()


func _my_info() -> Dictionary:
	return {"name": my_name, "color": my_color, "helmet": my_helmet, "look": Defs.pack_look(my_look)}


func solo(start := true) -> void:
	stop_retry()
	keys = {1: _my_key(str(profile.hostid))}
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_solo = true
	connected = true
	players = {1: _my_info()}
	mode = "coop"
	if start:
		start_game()


## Продолжить сохранённую кампанию. false — файл испорчен
func continue_game(alone: bool) -> bool:
	var d := Saves.read(alone)
	if d.is_empty():
		return false
	if alone:
		solo(false)
	for id in hello_t.keys():
		_kick(id)
	home_planet = planet if home_planet < 0 else home_planet
	seed_ = _int(d.get("seed"), 999999)
	planet = _int(d.get("planet"), Defs.PLANETS.size() - 1)
	mode = "coop"
	loaded = d.state
	in_game = true
	_update_busy()
	rpc("begin", {"seed": seed_, "mode": mode, "players": players, "planet": planet, "map": d.map, "ship": d.get("ship") is bool and d.ship})
	return true


## Свой постоянный ключ у этого хоста. Сам секрет никуда не уходит, у разных хостов ключи разные
func _my_key(host_id: String) -> String:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, str(profile.token).to_utf8_buffer(), host_id.to_utf8_buffer()).hex_encode().left(32)


func leave() -> void:
	p2p.stop()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	in_game = false
	connected = false
	is_solo = false
	upnp_gen += 1
	room_code = ""
	room_status = ""
	room_ok = false
	keys = {}
	_new_world()
	_close_port()
	lobby_updated.emit()


## Каждая новая игра — новый мир, а планета возвращается к выбранной
func _new_world() -> void:
	if not debug.has("seed"):
		seed_ = randi() % 1000000
	if home_planet >= 0:
		planet = home_planet
		home_planet = -1


func is_host() -> bool:
	return multiplayer.is_server()


func _fail(msg: String) -> void:
	leave()
	if retry_to != "":
		if Time.get_ticks_msec() / 1000.0 < retry_end:
			failed.emit("Связь потеряна. Возвращаю в игру, подожди...")
			_again()
			return
		stop_retry()
		msg = "Вернуться не вышло. Если хост ещё играет, нажми «Вернуться в игру»."
	failed.emit(msg)


func _on_connected() -> void:
	_timeouts(1)  # дальше ждём от хоста hello


@rpc("authority", "reliable")
func hello(ver: int, nonce: PackedByteArray, host_id: String) -> void:
	if connected or nonce.size() != 32 or host_id.length() > 64:
		return
	if ver != VERSION:
		_fail("У хоста другая версия игры. Нужна одинаковая.")
		return
	connected = true
	rpc_id(1, "register", my_name, my_color, my_helmet, Defs.pack_look(my_look), proof(join_code, nonce), VERSION, _my_key(host_id))


## Обрыв замечаем за 6–15 секунд, а не за полминуты
func _timeouts(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and enet.get_peer(id):
		enet.get_peer(id).set_timeout(32, 6000, 15000)


@rpc("authority", "reliable")
func refuse(msg: String) -> void:
	if not multiplayer.is_server():
		stop_retry()
		_fail(msg.left(120))


func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server():
		return
	_timeouts(id)
	if in_game and (mode != "coop" or session == null):
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	hello_of[id] = Crypto.new().generate_random_bytes(32)
	hello_t[id] = Time.get_ticks_msec() / 1000.0 + 6.0
	rpc_id(id, "hello", VERSION, hello_of[id], str(profile.hostid))


## Кто подключился и молчит, не занимает место в комнате
func _process(_dt: float) -> void:
	for id in hello_t.keys():
		if Time.get_ticks_msec() / 1000.0 > float(hello_t[id]):
			_kick(id)


func _kick(id: int) -> void:
	hello_t.erase(id)
	hello_of.erase(id)
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.is_server() and multiplayer.get_peers().has(id):
		multiplayer.multiplayer_peer.disconnect_peer(id)


func _on_peer_disconnected(id: int) -> void:
	hello_t.erase(id)
	hello_of.erase(id)
	for k in rate.keys():
		if k.begins_with("%d|" % id):
			rate.erase(k)
	if multiplayer.is_server():
		players.erase(id)
		keys.erase(id)
		if not in_game:
			_broadcast()


@rpc("any_peer", "reliable")
func register(pname: String, color: int, helmet: int, look: int, answer: PackedByteArray, ver: int, key: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or not hello_of.has(id):
		return
	var nonce: PackedByteArray = hello_of[id]
	hello_of.erase(id)
	# без кода пускаем только из домашней сети и только когда комнаты нет в интернете
	var home := (debug.has("lan") or not p2p.online()) and is_home_ip(enet.get_peer(id).get_remote_address()) and not p2p.is_forwarded(enet.get_peer(id).get_remote_port())
	if ver != VERSION or (players.size() >= MAX_PLAYERS and not in_game) or not (home or Crypto.new().constant_time_compare(proof(room_code, nonce), answer)):
		_kick(id)
		return
	if key.length() != 32 or not key.is_valid_hex_number():
		key = ""
	if in_game:
		if session == null or key == "" or not session.can_return(key):
			rpc_id(id, "refuse", "Игра уже идёт. Вернуться может только тот, кто в ней был.")
			hello_t[id] = Time.get_ticks_msec() / 1000.0 + 1.0
			return
		hello_t.erase(id)
		session.take_back(id, key)
		return
	hello_t.erase(id)
	keys[id] = "" if keys.values().has(key) else key
	pname = clean_name(pname)
	if pname == "":
		pname = "Космонавт %d" % (players.size() + 1)
	players[id] = {"name": pname, "color": _free_color(clampi(color, 0, 15), id), "helmet": clampi(helmet, 0, Defs.HELMETS.size() - 1), "look": look & Defs.LOOK_MASK}
	_broadcast()


func _update_busy() -> void:
	p2p.busy = ("" if mode == "coop" else "Идёт PvP-игра, дождись, пока вернутся в лобби.") if in_game else ("В комнате уже 4 игрока." if players.size() >= MAX_PLAYERS else "")


func _free_color(c: int, id: int) -> int:
	for k in 16:
		var cc := (c + k) % 16
		var taken := false
		for pid in players:
			if pid != id and players[pid].color == cc:
				taken = true
		if not taken:
			return cc
	return c


func color_taken(c: int) -> bool:
	var me := multiplayer.get_unique_id()
	for pid in players:
		if pid != me and players[pid].color == c:
			return true
	return false


func request_color(c: int) -> void:
	my_color = c
	if not connected:
		lobby_updated.emit()
		return
	if multiplayer.is_server():
		_apply_color(1, c)
	else:
		rpc_id(1, "set_color", c)


@rpc("any_peer", "reliable")
func set_color(c: int) -> void:
	if multiplayer.is_server() and allow(multiplayer.get_remote_sender_id(), "lobby", 12.0):
		_apply_color(multiplayer.get_remote_sender_id(), clampi(c, 0, 15))


func _apply_color(id: int, c: int) -> void:
	if not players.has(id):
		return
	for pid in players:
		if pid != id and players[pid].color == c:
			return
	players[id].color = c
	_broadcast()


## Варианты слота: шлемы живут в своём списке, остальное в LOOK
func options(slot: String) -> Array:
	return Defs.HELMETS if slot == "helmet" else Defs.LOOK[slot]


func look_open(slot: String, i: int) -> bool:
	var req: Array = options(slot)[i].req
	return req[0] == "" or int(profile.get(req[0], 0)) >= int(req[1])


func chosen(slot: String) -> int:
	return my_helmet if slot == "helmet" else int(my_look[slot])


func request_look(slot: String, i: int) -> void:
	if not look_open(slot, i):
		return
	if slot == "helmet":
		request_helmet(i)
		return
	my_look[slot] = i
	var v := Defs.pack_look(my_look)
	if not connected:
		lobby_updated.emit()
	elif multiplayer.is_server():
		_apply_look(1, v)
	else:
		rpc_id(1, "set_look", v)
		lobby_updated.emit()


@rpc("any_peer", "reliable")
func set_look(v: int) -> void:
	if multiplayer.is_server() and allow(multiplayer.get_remote_sender_id(), "lobby", 12.0):
		_apply_look(multiplayer.get_remote_sender_id(), v)


func _apply_look(id: int, v: int) -> void:
	if players.has(id):
		players[id].look = v & Defs.LOOK_MASK
		_broadcast()


func helmet_open(i: int) -> bool:
	var req: Array = Defs.HELMETS[i].req
	return req[0] == "" or int(profile.get(req[0], 0)) >= int(req[1])


func request_helmet(i: int) -> void:
	if not helmet_open(i):
		return
	my_helmet = i
	if not connected:
		lobby_updated.emit()
	elif multiplayer.is_server():
		_apply_helmet(1, i)
	else:
		rpc_id(1, "set_helmet", i)
		lobby_updated.emit()


@rpc("any_peer", "reliable")
func set_helmet(i: int) -> void:
	if multiplayer.is_server() and allow(multiplayer.get_remote_sender_id(), "lobby", 12.0):
		_apply_helmet(multiplayer.get_remote_sender_id(), i)


func _apply_helmet(id: int, i: int) -> void:
	if players.has(id):
		players[id].helmet = clampi(i, 0, Defs.HELMETS.size() - 1)
		_broadcast()


func set_mode(m: String) -> void:
	if multiplayer.is_server():
		mode = m
		_broadcast()


func set_seed(s: int) -> void:
	seed_ = s
	if connected and multiplayer.is_server() and not is_solo:
		_broadcast()
	else:
		lobby_updated.emit()


func _broadcast() -> void:
	_update_busy()
	rpc("sync_lobby", players, mode, seed_, planet)


@rpc("authority", "call_local", "reliable")
func sync_lobby(p: Dictionary, m: String, s: int, pn: int) -> void:
	planet = clampi(pn, 0, Defs.PLANETS.size() - 1)
	players = clean_players(p)
	mode = "pvp" if m == "pvp" else "coop"
	seed_ = s
	var me := multiplayer.get_unique_id()
	if players.has(me):
		my_color = players[me].color
	lobby_updated.emit()


func start_game() -> void:
	if not multiplayer.is_server():
		return
	for id in hello_t.keys():
		_kick(id)
	in_game = true
	_update_busy()
	if debug.has("ship"):
		# --ship=N: сразу на корабль после планеты N
		var h := Ship.fresh(int(debug.ship))
		h.got[int(debug.ship)] = 1
		if debug.has("built"):
			h.lvl[int(debug.ship)] = 1
		board_ship(int(debug.ship), {"hull": h})
		return
	rpc("begin", _with_map({"seed": seed_, "mode": mode, "players": players, "planet": planet if mode == "coop" else 0}))


## Карту считает хост, остальным она приходит готовой
func _with_map(cfg: Dictionary) -> Dictionary:
	if is_solo:
		return cfg
	var w := WorldGen.overworld(WorldGen.wid(int(cfg.seed), int(cfg.planet)))
	var bs := []
	for i in w.hatches.size():
		bs.append(WorldGen.bunker(int(cfg.seed) + int(cfg.planet) * 7, i, int(cfg.planet)))
	cfg.map = WorldGen.pack(w, bs)
	return cfg


## Перелёт: новая карта, снаряжение и навыки остаются
func next_planet(n: int, carry: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	seed_ = (seed_ * 31 + 17) % 1000000
	rpc("begin", _with_map({"seed": seed_, "mode": mode, "players": players, "planet": n, "carry": carry}))


## Перелёт: ходим по палубе «Зари», строим её и выбираем курс
func board_ship(n: int, carry: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var d := Ship.build(carry.hull, n)
	rpc("begin", {"seed": seed_, "mode": mode, "players": players, "planet": n, "carry": carry, "ship": true, "map": WorldGen.pack(d[0], [d[1]])})


func set_planet(i: int) -> void:
	planet = i
	set_seed(seed_)


@rpc("authority", "call_local", "reliable")
func begin(cfg: Dictionary) -> void:
	if not is_host():
		cfg.players = clean_players(cfg.players) if cfg.get("players") is Dictionary else {}
		cfg.seed = _int(cfg.get("seed"), 999999)
		cfg.planet = _int(cfg.get("planet"), Defs.PLANETS.size() - 1)
		cfg.mode = "pvp" if str(cfg.get("mode")) == "pvp" else "coop"
		cfg.ship = cfg.get("ship") is bool and cfg.ship
		if not cfg.players.has(multiplayer.get_unique_id()) or not WorldGen.packed_ok(cfg.get("map")):
			_fail("Хост прислал испорченную карту.")
			return
	in_game = true
	mode_now = cfg.mode
	stop_retry()
	if not is_host() and cfg.mode == "coop" and join_addr != "":
		profile["back"] = {"to": join_addr, "t": int(Time.get_unix_time_from_system())}
		save_profile()
	var pn := int(cfg.get("planet", 0))
	if pn > int(profile.get("planet", 0)):
		profile.planet = pn
		save_profile()
	game_start.emit(cfg)


func back_to_lobby() -> void:
	if not multiplayer.is_server():
		return
	if is_solo:
		ret_lobby()
		return
	rpc("ret_lobby")


@rpc("authority", "call_local", "reliable")
func ret_lobby() -> void:
	in_game = false
	if is_solo:
		connected = false
		is_solo = false
		players = {}
	profile.erase("back")
	if multiplayer.is_server():
		_new_world()
	to_lobby.emit()
	if multiplayer.is_server() and connected:
		_broadcast()


## Есть ли куда вернуться после обрыва или вылета (два часа)
func back_to() -> String:
	var b = profile.get("back")
	if b is Dictionary and Time.get_unix_time_from_system() - float(b.get("t", 0)) < 7200.0:
		return str(b.get("to", ""))
	return ""


# ---------- профиль и достижения ----------

func _load_profile() -> void:
	if FileAccess.file_exists(PROFILE_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
		if data is Dictionary:
			profile.merge(data, true)
	for k in ["token", "hostid"]:
		if not (profile.get(k) is String) or profile[k].length() != 48:
			profile[k] = Crypto.new().generate_random_bytes(24).hex_encode()
	my_name = str(profile.name)
	my_color = clampi(int(profile.color), 0, 15)
	my_helmet = clampi(int(profile.helmet), 0, Defs.HELMETS.size() - 1)
	if not helmet_open(my_helmet):
		my_helmet = 0
	if profile.look is Dictionary:
		for k in my_look:
			var i := clampi(int(profile.look.get(k, 0)), 0, Defs.LOOK[k].size() - 1)
			my_look[k] = i if look_open(k, i) else 0


func save_profile() -> void:
	if _is_test():
		return
	profile.name = my_name
	profile.color = my_color
	profile.helmet = my_helmet
	profile.look = my_look.duplicate()
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(profile))


## Отладочные запуски (бот, выданное оружие и т.п.) не портят рекорды
func _is_test() -> bool:
	for k in ["bot", "play", "ship", "give", "night", "day", "bunker", "at", "shot", "name"]:
		if debug.has(k):
			return true
	return false


## Записывает итоги игры, возвращает названия только что открытых шлемов
func finish_game(entry: Dictionary, bosses: int, revives: int) -> Array:
	var was := []
	for slot in ["helmet"] + Defs.LOOK_SLOTS:
		for i in options(slot).size():
			was.append(look_open(slot, i))
	profile.games = int(profile.games) + 1
	if entry.get("home", false):
		profile.home = 1
	entry.erase("home")
	profile.kills = int(profile.kills) + int(entry.kills)
	profile.best = maxi(int(profile.best), int(entry.nights))
	profile.bosses = int(profile.bosses) + bosses
	profile.revives = int(profile.revives) + revives
	var opened := []
	var n := 0
	for slot in ["helmet"] + Defs.LOOK_SLOTS:
		for i in options(slot).size():
			if look_open(slot, i) and not was[n]:
				opened.append(options(slot)[i].name)
			n += 1
	if not _is_test():
		save_profile()
		add_score(entry)
	return opened


# ---------- рекорды ----------

func load_scores() -> Array:
	if not FileAccess.file_exists(SCORES_PATH):
		return []
	var f := FileAccess.open(SCORES_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	return data if data is Array else []


func add_score(entry: Dictionary) -> void:
	var arr := load_scores()
	arr.append(entry)
	arr.sort_custom(func(a, b): return a.nights > b.nights or (a.nights == b.nights and a.kills > b.kills))
	arr = arr.slice(0, 10)
	var f := FileAccess.open(SCORES_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(arr))
