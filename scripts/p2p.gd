class_name P2P
extends Node
## Прямое соединение через интернет без своего сервера.
## 1) STUN: узнаём, как наш UDP-порт виден снаружи.
## 2) MQTT-брокер: по коду комнаты обмениваемся адресами. Всё зашифровано ключом из кода,
##    брокер видит только случайную тему и нечитаемые байты.
## 3) Обе стороны шлют пакеты навстречу друг другу, роутеры пропускают ответ — дальше играем напрямую.
## 4) Если у кого-то строгая сеть (мобильный интернет: на каждый адрес новый случайный порт), порт подбираем:
##    строгая сторона открывает SWARM сокетов, вторая стреляет по случайным портам, совпадение находится за секунды.
## 5) Есть IPv6 у обоих — идём по нему, там подмены портов нет вообще.

const STUN := [["stun.cloudflare.com", 3478], ["stun.nextcloud.com", 3478], ["stun.sipgate.net", 3478]]
const BROKERS := ["broker.emqx.io", "public-mqtt-broker.bevywise.com", "broker.hivemq.com", "test.mosquitto.org"]
const PUNCH_TIME := 12.0
const SWARM := 256           # сокетов у строгой стороны
const SPRAY_RATE := 320.0    # выстрелов в секунду по случайным портам

signal host_changed

var gen := 0                 # растёт при каждом старте/остановке, чтобы старые корутины умирали
var code := ""
var links: Array = []        # соединения с брокерами
var stun_addrs: Array = []   # [ip, порт] серверов STUN
var info := {}               # результат stun()
var extra: Array = []        # дополнительные адреса хоста (UPnP)
var hosting := false
var busy := ""               # почему хост сейчас не пускает
var enet: ENetConnection = null
var punch := {}              # "ip:port" -> [ip, port, до какого времени]
var punch_t := 0.0
var keep_t := 0.0
var inbox: Array = []        # расшифрованные ответы (для гостя)
var front6: PacketPeerUDP = null  # вход хоста по IPv6
var fronts: Array = []       # сокеты, через которые пришли гости в обход основного порта
var routes := {}             # "ip|порт" -> {back, front, ip, port, t}: пересылка в основной порт
var guests := {}             # адреса, приславшие верно зашифрованный запрос
var swarm: Array = []        # открытые сокеты, пока подбираем порт для строгой сети хоста
var swarm_to := ["", 0]
var swarm_t := 0.0
var swarm_end := 0.0
var spray_ip := ""           # по чьим портам стреляем
var spray_end := 0.0
var spray_acc := 0.0
var spray_left := 0
var _key: PackedByteArray
var _mac: PackedByteArray
var _topic := ""


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func stop() -> void:
	gen += 1
	hosting = false
	enet = null
	punch.clear()
	inbox.clear()
	extra.clear()
	for u in fronts + swarm:
		u.close()
	for r in routes.values():
		r.back.close()
	fronts.clear()
	swarm.clear()
	routes.clear()
	guests.clear()
	front6 = null
	spray_end = 0.0
	for l in links:
		l.close()
	links.clear()


func set_code(c: String) -> void:
	code = c
	_key = ("key|" + c).sha256_buffer()
	_mac = ("mac|" + c).sha256_buffer()
	_topic = "asciiraid/" + ("topic|" + c).sha256_text().left(32)


func online() -> bool:
	for l in links:
		if l.ready:
			return true
	return false


## Телефон рвёт соединения свёрнутой игры: при возврате сразу звоним заново
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		for l in links:
			l.close()
			l.closed = false
			l._dial()


func _process(dt: float) -> void:
	var was := online()
	for l in links:
		l.poll()
		for payload in l.take():
			var m := _open(payload)
			if not m.is_empty():
				_on_message(m)
	if was != online():
		nlog("online %s" % online())
		host_changed.emit()
	if not hosting or enet == null:
		return
	_pump()
	_spray(dt)
	punch_t -= dt
	if punch_t <= 0.0:
		punch_t = 0.2
		for k in punch.keys():
			var p: Array = punch[k]
			if now() > p[2]:
				punch.erase(k)
			else:
				if p[0].contains(":"):
					if front6:
						front6.set_dest_address(p[0], p[1])
						front6.put_packet(PackedByteArray([0]))
				else:
					enet.socket_send(p[0], p[1], PackedByteArray([0]))
	# не даём роутеру забыть про наш порт
	keep_t -= dt
	if keep_t <= 0.0:
		keep_t = 10.0
		for a in stun_addrs:
			enet.socket_send(a[0], a[1], _stun_request())


# ------------------------------------------------------------------ обходные входы хоста

## Пересылает пакеты гостей, пришедших не на основной порт, в игровой сервер и обратно
func _pump() -> void:
	if not swarm.is_empty():
		if now() > swarm_end:
			_drop_swarm(null)
		else:
			if now() > swarm_t:
				swarm_t = now() + 1.0
				_fire(swarm)
			for u in swarm:
				if u.get_available_packet_count() > 0:
					u.get_packet()
					if u.get_packet_ip() == swarm_to[0]:
						nlog("swarm hit")
						_drop_swarm(u)
						break
	for f in fronts:
		for k in 200:
			if f.get_available_packet_count() == 0:
				break
			var b: PackedByteArray = f.get_packet()
			var ip: String = f.get_packet_ip()
			var port: int = f.get_packet_port()
			if b.size() < 2 or not guests.has(ip):
				continue
			var key := "%s|%d" % [ip, port]
			if not routes.has(key):
				if routes.size() >= 8:
					continue
				var u := PacketPeerUDP.new()
				if u.bind(0, info.bind) != OK:
					continue
				u.set_dest_address(info.bind, info.port)
				routes[key] = {"back": u, "front": f, "ip": ip, "port": port, "t": 0.0}
			routes[key].t = now()
			routes[key].back.put_packet(b)
	for key in routes.keys():
		var r: Dictionary = routes[key]
		if now() - r.t > 40.0:
			r.back.close()
			routes.erase(key)
			continue
		while r.back.get_available_packet_count() > 0:
			var b: PackedByteArray = r.back.get_packet()
			r.front.set_dest_address(r.ip, r.port)
			r.front.put_packet(b)


## Гость пришёл через обходной вход? Его локальный адрес — не признак домашней сети
func is_forwarded(port: int) -> bool:
	for r in routes.values():
		if r.back.get_local_port() == port:
			return true
	return false


static func _open_swarm(bind: String, ip: String, port: int) -> Array:
	var out := []
	for i in SWARM:
		var u := PacketPeerUDP.new()
		if u.bind(0, bind) == OK:
			u.set_dest_address(ip, port)
			out.append(u)
	return out


static func _fire(list: Array) -> void:
	for u in list:
		u.put_packet(PackedByteArray([0]))


func _drop_swarm(keep: PacketPeerUDP) -> void:
	for u in swarm:
		if u != keep:
			u.close()
	swarm.clear()
	if keep:
		fronts.append(keep)


func _spray(dt: float) -> void:
	if now() > spray_end or spray_left <= 0:
		return
	spray_acc += minf(dt, 0.1) * SPRAY_RATE
	while spray_acc >= 1.0 and spray_left > 0:
		spray_acc -= 1.0
		spray_left -= 1
		enet.socket_send(spray_ip, randi_range(1024, 65535), PackedByteArray([0]))


## Гость в строгой сети: открывает много портов и ждёт, в какой попадёт хост. Возвращает свой порт или 0
func find_mine(host_ip: String, port: int, nonce: String) -> int:
	var g := gen
	var list := _open_swarm(info.bind, host_ip, port)
	var end := now() + 11.0
	var next := 0.0
	var res := 0
	while now() < end and g == gen and res == 0:
		if now() > next:
			next = now() + 1.0
			_fire(list)
			nudge(nonce, "a")
		await get_tree().process_frame
		for u in list:
			if u.get_available_packet_count() > 0:
				u.get_packet()
				if u.get_packet_ip() == host_ip:
					res = u.get_local_port()
					break
	for u in list:
		u.close()
	return res


## Хост в строгой сети: стреляем по его портам, пока один из открытых не ответит. Возвращает порт хоста или 0
func find_his(host_ip: String, nonce: String) -> int:
	var g := gen
	var u := PacketPeerUDP.new()
	if u.bind(info.port, info.bind) != OK:
		return 0
	var end := now() + 11.0
	var next := 0.0
	var acc := 0.0
	var was := now()
	var res := 0
	while now() < end and g == gen and res == 0:
		if now() > next:
			next = now() + 1.0
			nudge(nonce, "b")
		acc += minf(now() - was, 0.1) * SPRAY_RATE
		was = now()
		while acc >= 1.0:
			acc -= 1.0
			u.set_dest_address(host_ip, randi_range(1024, 65535))
			u.put_packet(PackedByteArray([0]))
		await get_tree().process_frame
		while u.get_available_packet_count() > 0 and res == 0:
			u.get_packet()
			if u.get_packet_ip() == host_ip:
				res = u.get_packet_port()
	if res != 0:
		# ответить в найденный порт: хост поймёт, какой сокет сработал
		for k in 3:
			u.set_dest_address(host_ip, res)
			u.put_packet(PackedByteArray([0]))
	u.close()
	return res


## Свои настоящие адреса IPv6 (2000::/3), без туннелей VPN
static func global6() -> String:
	for itf in IP.get_local_interfaces():
		var nm := (str(itf.name) + " " + str(itf.friendly)).to_lower()
		var skip := false
		for bad in ["tun", "tap", "vpn", "xray", "wireguard", "wg", "hamachi", "docker", "teredo", "isatap", "6to4"]:
			skip = skip or nm.contains(bad)
		if skip:
			continue
		for ip in itf.addresses:
			if is_global6(ip):
				return ip
	return ""


static func is_global6(ip: String) -> bool:
	return ip.count(":") >= 2 and ip.is_valid_ip_address() and ip.length() < 46 and ip.get_slice(":", 0).length() == 4 and (ip[0] == "2" or ip[0] == "3") \
		and not ip.begins_with("2002:") and not ip.to_lower().begins_with("2001:0:")


# ------------------------------------------------------------------ STUN

static func _stun_request() -> PackedByteArray:
	var b := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42])
	for i in 12:
		b.append(randi() & 255)
	return b


static func parse_stun(b: PackedByteArray) -> Array:
	if b.size() < 20 or b[0] != 1 or b[1] != 1:
		return []
	var magic := [0x21, 0x12, 0xA4, 0x42]
	var o := 20
	while o + 4 <= b.size():
		var type := b[o] * 256 + b[o + 1]
		var length := b[o + 2] * 256 + b[o + 3]
		if type == 0x0020 and length >= 8 and o + 12 <= b.size() and b[o + 5] == 1:
			var port := (b[o + 6] * 256 + b[o + 7]) ^ 0x2112
			return ["%d.%d.%d.%d" % [b[o + 8] ^ magic[0], b[o + 9] ^ magic[1], b[o + 10] ^ magic[2], b[o + 11] ^ magic[3]], port]
		o += 4 + length + (4 - length % 4) % 4
	return []


func nlog(m: String) -> void:
	if Net.debug.has("netlog"):
		print("[net %.1f] %s" % [now(), m])


func _resolve(names: Array, timeout: float, found := Callable()) -> Dictionary:
	var ids := {}
	var out := {}
	for n in names:
		ids[n] = IP.resolve_hostname_queue_item(n, IP.TYPE_IPV4)
	var end := now() + timeout
	while not ids.is_empty() and now() < end:
		for n in ids.keys():
			var id: int = ids[n]
			var st := IP.get_resolve_item_status(id) if id >= 0 else IP.RESOLVER_STATUS_ERROR
			if st == IP.RESOLVER_STATUS_WAITING:
				continue
			if st == IP.RESOLVER_STATUS_DONE:
				var ip := IP.get_resolve_item_address(id)
				if ip != "":
					out[n] = ip
					if found.is_valid():
						found.call(n, ip)
			if id >= 0:
				IP.erase_resolve_item(id)
			ids.erase(n)
		if not ids.is_empty():
			await get_tree().process_frame
	for n in ids:
		if ids[n] >= 0:
			IP.erase_resolve_item(ids[n])
	return out


## Локальные адреса: домашняя сеть первой, туннели VPN последними
static func local_ips() -> Array:
	var out := []
	for itf in IP.get_local_interfaces():
		var nm := (str(itf.name) + " " + str(itf.friendly)).to_lower()
		var pen := 0
		for bad in ["tun", "tap", "vpn", "xray", "wireguard", "vethernet", "virtual", "hamachi", "docker", "veth", "virbr", "br-"]:
			if nm.contains(bad):
				pen = 10
		if nm.contains("rmnet") or nm.contains("ccmni") or nm.contains("clat"):
			pen = 5  # мобильный интернет: после Wi-Fi, но раньше VPN
		for ip in itf.addresses:
			if ip.count(".") != 3 or ip.begins_with("127.") or ip.begins_with("169.254."):
				continue
			out.append([pen + (0 if ip.begins_with("192.168.") else 1), ip])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(x): return x[1])


## С какого своего адреса звонить на локальный адрес ip: если есть адаптер в той же подсети, то с него
static func bind_for(ip: String, def: String) -> String:
	if Net.is_private_ip(ip) and def.get_slice(".", 0) + "." + def.get_slice(".", 1) != ip.get_slice(".", 0) + "." + ip.get_slice(".", 1):
		for l in local_ips():
			if l.get_slice(".", 0) == ip.get_slice(".", 0) and l.get_slice(".", 1) == ip.get_slice(".", 1):
				return l
	return def


## Как наш порт виден снаружи: {bind, port, ip, ext, stable}. ip == "" — STUN не ответил.
func stun(port: int) -> Dictionary:
	var g := gen
	var locals := local_ips()
	var res := {"bind": locals[0] if not locals.is_empty() else "*", "port": port, "ip": "", "ext": 0, "stable": false}
	var servers: Array = STUN
	if Net.debug.has("testnet"):
		servers = Array(Net.debug.testnet.split(",")).map(func(x): return [x, 3478])
	var names := await _resolve(servers.map(func(x): return x[0]), 3.0)
	if g != gen:
		return res
	stun_addrs = []
	for x in servers:
		if names.has(x[0]):
			stun_addrs.append([names[x[0]], x[1]])
	var socks: Array = []
	for ip in locals:
		var u := PacketPeerUDP.new()
		if u.bind(port, ip) == OK:
			socks.append({"u": u, "ip": ip, "got": {}})
	var start := now()
	var next := start
	while now() - start < 2.5 and not stun_addrs.is_empty() and not socks.is_empty():
		if now() >= next:
			next = now() + 0.4
			for sk in socks:
				for a in stun_addrs:
					sk.u.set_dest_address(a[0], a[1])
					sk.u.put_packet(_stun_request())
		await get_tree().process_frame
		if g != gen:
			break
		for sk in socks:
			while sk.u.get_available_packet_count() > 0:
				var r := parse_stun(sk.u.get_packet())
				if not r.is_empty():
					sk.got[sk.u.get_packet_ip()] = r
		if socks[0].got.size() >= mini(2, stun_addrs.size()) and now() - start > 0.5:
			break
	for sk in socks:
		if res.ip == "" and not sk.got.is_empty():
			# берём самый частый ответ; если ответы разные — NAT симметричный
			var votes := {}
			for r in sk.got.values():
				var k: String = "%s:%d" % r
				votes[k] = votes.get(k, 0) + 1
			var best: String = votes.keys()[0]
			for k in votes:
				if votes[k] > votes[best]:
					best = k
			res.ip = best.get_slice(":", 0)
			res.ext = int(best.get_slice(":", 1))
			res.stable = votes.size() == 1 or votes[best] >= 2
			res.bind = sk.ip
			res.port = sk.u.get_local_port()
	if res.port == 0 and not socks.is_empty():
		res.port = socks[0].u.get_local_port()
	for sk in socks:
		sk.u.close()
	return res


func candidates() -> Array:
	var c := []
	if info.get("ip", "") != "":
		c.append([info.ip, info.ext])
	c.append_array(extra)
	if info.get("bind", "*") != "*":
		c.append([info.bind, info.port])
	return c


# ------------------------------------------------------------------ шифрование

func _seal(m: Dictionary) -> PackedByteArray:
	var data := JSON.stringify(m).to_utf8_buffer()
	var pad := 16 - data.size() % 16
	for i in pad:
		data.append(pad)
	var iv := Crypto.new().generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key, iv)
	var body := iv + aes.update(data)
	aes.finish()
	return body + Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _mac, body)


func _open(b: PackedByteArray) -> Dictionary:
	if b.size() < 64 or b.size() > 2048 or b.size() % 16 != 0:
		return {}
	var body := b.slice(0, b.size() - 32)
	var crypto := Crypto.new()
	if not crypto.constant_time_compare(crypto.hmac_digest(HashingContext.HASH_SHA256, _mac, body), b.slice(b.size() - 32)):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key, body.slice(0, 16))
	var data := aes.update(body.slice(16))
	aes.finish()
	var pad := data[data.size() - 1]
	if pad < 1 or pad > 16:
		return {}
	var m = JSON.parse_string(data.slice(0, data.size() - pad).get_string_from_utf8())
	return m if m is Dictionary else {}


static func clean_cands(list) -> Array:
	var out := []
	if list is Array:
		for c in list.slice(0, 5):
			if c is Array and c.size() == 2 and str(c[0]).is_valid_ip_address() and str(c[0]).count(".") == 3 and int(c[1]) > 0 and int(c[1]) < 65536:
				out.append([str(c[0]), int(c[1])])
	return out


# ------------------------------------------------------------------ обмен адресами

func _connect_brokers(sub_topic: String) -> void:
	var g := gen
	# к каждому брокеру звоним сразу, как узнали его адрес, не дожидаясь остальных
	await _resolve([Net.debug.testnet.get_slice(",", 0)] if Net.debug.has("testnet") else BROKERS, 8.0, func(b: String, ip: String):
		if g == gen:
			nlog("broker " + b)
			links.append(Mqtt.new(ip, sub_topic)))


func _publish(topic: String, m: Dictionary) -> void:
	var data := _seal(m)
	for l in links:
		l.publish(topic, data)


func start_host(conn: ENetConnection) -> void:
	enet = conn
	hosting = true
	var my6 := global6()
	if my6 != "" and info.get("bind", "*") != "*":
		front6 = PacketPeerUDP.new()
		if front6.bind(0, my6) == OK:
			fronts.append(front6)
			info.six = [my6, front6.get_local_port()]
		else:
			front6 = null
	_connect_brokers(_topic + "/h")


func _on_message(m: Dictionary) -> void:
	nlog("message")
	if not hosting:
		inbox.append(m)
		return
	var nonce := str(m.get("n", ""))
	if nonce.length() != 16 or not nonce.is_valid_hex_number() or not Net.allow(0, "mqtt", 10.0):
		return
	if busy == "":
		for c in clean_cands(m.get("c")):
			if not Net.is_private_ip(c[0]) and punch.size() < 12:
				punch["%s:%d" % c] = [c[0], c[1], now() + PUNCH_TIME]
		punch_t = 0.0
		var six = m.get("six")
		if six is Array and six.size() == 2 and is_global6(str(six[0])) and int(six[1]) > 0 and int(six[1]) < 65536 and punch.size() < 12:
			guests[str(six[0])] = true
			punch["%s|%d" % [str(six[0]), int(six[1])]] = [str(six[0]), int(six[1]), now() + PUNCH_TIME]
		_help_strict(str(m.get("k", "")), clean_cands(m.get("c")))
	_publish(_topic + "/g/" + nonce, {"c": candidates(), "six": info.get("six", []), "st": info.get("stable", false), "busy": busy, "v": Net.VERSION})


## Гость просит помочь подобрать порт. Просить может только тот, кто знает код
func _help_strict(kind: String, cands: Array) -> void:
	if cands.is_empty() or Net.is_private_ip(cands[0][0]) or info.get("bind", "*") == "*":
		return
	if kind == "a" and now() > spray_end:
		spray_ip = cands[0][0]
		spray_end = now() + 11.0
		spray_left = 3600
		nlog("spray")
	elif kind == "b" and swarm.is_empty() and fronts.size() < 8:
		guests[cands[0][0]] = true
		swarm_to = cands[0]
		swarm = _open_swarm(info.bind, cands[0][0], cands[0][1])
		swarm_t = 0.0
		swarm_end = now() + 11.0
		nlog("swarm %d" % swarm.size())


## Гость: спрашивает адреса хоста. Возвращает {"c": [...]} или {"err": текст}
func ask_host(nonce: String) -> Dictionary:
	var g := gen
	_connect_brokers(_topic + "/g/" + nonce)
	var end := now() + 25.0
	var next := 0.0
	while now() < end:
		if online() and now() >= next:
			next = now() + 1.0
			nlog("ask")
			nudge(nonce)
		await get_tree().process_frame
		if g != gen:
			return {"err": ""}
		if not inbox.is_empty():
			var m: Dictionary = inbox.pop_front()
			if int(m.get("v", 0)) != Net.VERSION:
				return {"err": "У хоста другая версия игры. Поставьте одинаковую из папки dist."}
			if str(m.get("busy", "")) != "":
				return {"err": str(m.busy).left(80)}
			var six = m.get("six")
			var good: bool = six is Array and six.size() == 2 and is_global6(str(six[0])) and int(six[1]) > 0 and int(six[1]) < 65536
			return {"c": clean_cands(m.get("c")), "st": m.get("st") == true, "six": [str(six[0]), int(six[1])] if good else []}
	if not online():
		return {"err": "Нет связи с сервисом обмена адресами. Проверь интернет."}
	return {"err": "Комната не найдена: хост закрыл игру или код устарел."}


## Гость во время попытки соединения просит хоста продолжать слать пакеты навстречу
func nudge(nonce: String, kind := "") -> void:
	_publish(_topic + "/h", {"n": nonce, "c": candidates(), "six": info.get("six", []), "k": kind})


# ------------------------------------------------------------------ минимальный клиент MQTT 3.1.1 (QoS 0)

class Mqtt:
	var ip: String
	var sub: String
	var tcp: StreamPeerTCP
	var buf := PackedByteArray()
	var got: Array = []
	var ready := false
	var hello := false
	var t_ping := 0.0
	var t_retry := 0.0
	var t_start := 0.0
	var closed := false

	func _init(ip_: String, sub_: String) -> void:
		ip = ip_
		sub = sub_
		_dial()

	func _dial() -> void:
		tcp = StreamPeerTCP.new()
		buf.clear()
		ready = false
		hello = false
		t_start = P2P.now()
		tcp.connect_to_host(ip, 1883)

	func close() -> void:
		closed = true
		ready = false
		tcp.disconnect_from_host()

	static func _str(s: String) -> PackedByteArray:
		var b := s.to_utf8_buffer()
		return PackedByteArray([b.size() >> 8, b.size() & 255]) + b

	func _send(head: int, body: PackedByteArray) -> void:
		var h := PackedByteArray([head])
		var n := body.size()
		while true:
			var x := n & 127
			n >>= 7
			h.append(x | 128 if n > 0 else x)
			if n == 0:
				break
		tcp.put_data(h + body)

	func publish(topic: String, data: PackedByteArray) -> void:
		if ready:
			_send(0x30, _str(topic) + data)

	func take() -> Array:
		var r := got
		got = []
		return r

	func poll() -> void:
		if closed:
			return
		tcp.poll()
		var st := tcp.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTING and P2P.now() - t_start < 6.0:
			return
		if st == StreamPeerTCP.STATUS_CONNECTED and not hello:
			tcp.set_no_delay(true)
		if st != StreamPeerTCP.STATUS_CONNECTED:
			ready = false
			if t_retry == 0.0:
				tcp.disconnect_from_host()
				t_retry = P2P.now() + 1.0
			elif P2P.now() > t_retry:
				t_retry = 0.0
				_dial()
			return
		if not hello:
			hello = true
			t_ping = P2P.now() + 25.0
			var id := "ar" + Crypto.new().generate_random_bytes(8).hex_encode()
			_send(0x10, _str("MQTT") + PackedByteArray([4, 2, 0, 60]) + _str(id))
		if ready and P2P.now() > t_ping:
			t_ping = P2P.now() + 25.0
			_send(0xC0, PackedByteArray())
		var n := tcp.get_available_bytes()
		if n > 0:
			buf.append_array(tcp.get_data(n)[1])
		if buf.size() > 65536:
			tcp.disconnect_from_host()
			return
		while _parse():
			pass

	func _parse() -> bool:
		if buf.size() < 2:
			return false
		var length := 0
		var i := 1
		var shift := 0
		while true:
			if i >= buf.size():
				return false
			length |= (buf[i] & 127) << shift
			shift += 7
			i += 1
			if buf[i - 1] < 128:
				break
			if shift > 21:
				tcp.disconnect_from_host()
				buf.clear()
				return false
		if buf.size() < i + length:
			return false
		var type := buf[0] >> 4
		var body := buf.slice(i, i + length)
		buf = buf.slice(i + length)
		match type:
			2:
				if body.size() >= 2 and body[1] == 0:
					_send(0x82, PackedByteArray([0, 1]) + _str(sub) + PackedByteArray([0]))
				else:
					tcp.disconnect_from_host()
			9:
				ready = body.size() >= 3 and body[2] < 128
				Net.p2p.nlog("ready " + ip.sha256_text().left(4))
			3:
				if body.size() > 2:
					var tl := body[0] * 256 + body[1]
					if body.size() >= 2 + tl and got.size() < 32:
						got.append(body.slice(2 + tl))
		return true
