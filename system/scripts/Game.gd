extends Node
## ข้อมูลกลางของเกม (Autoload ชื่อ "Game"): ค่าคงที่ บัญชีผู้ใช้ ความคืบหน้า และของในตัวผู้เล่น

const MAT_NAMES := ["เศษเหล็ก", "แบตเตอรี่", "สายไฟ", "วงจร", "แกนพลังงาน", "โลหะผสม", "คริสตัลพลังงาน", "น้ำยาหล่อเย็น", "เลนส์เลเซอร์"]
const MAT_COLORS := [Color("9e9e9e"), Color("ffeb3b"), Color("ff7043"), Color("4caf50"), Color("00e5ff"), Color("b0bec5"), Color("e040fb"), Color("40c4ff"), Color("ffffff")]
const WEAPON_NAMES := ["มือเปล่า", "กระบองไฟฟ้า", "ปืนพลังงาน", "ดาบ Cyber", "ปืนเลเซอร์", "ค้อนพลังงาน"]
const WEAPON_SHORT := ["มือ", "กระบอง", "ปืน", "ดาบ", "เลเซอร์", "ค้อน"]
const WEAPON_COLORS := [Color("cccccc"), Color("ffd21a"), Color("00e5ff"), Color("ff2030"), Color("ff40ff"), Color("ff8a00")]
## [ชื่อ, วัสดุ 9 ชนิด, ชนิดของที่ได้, รหัส]
const RECIPES := [
	["กระบองไฟฟ้า", [3, 1, 0, 0, 0, 0, 0, 0, 0], "weapon", 1],
	["ปืนพลังงาน (+15 กระสุน)", [2, 1, 2, 1, 0, 0, 0, 0, 0], "weapon", 2],
	["ระเบิด EMP", [1, 2, 1, 1, 0, 0, 0, 0, 0], "emp", 0],
	["ดาบ Cyber", [3, 0, 0, 2, 1, 0, 0, 0, 0], "weapon", 3],
	["ปืนเลเซอร์ ทะลุหลายเป้า (+20 กระสุน)", [0, 0, 0, 2, 1, 2, 0, 0, 2], "weapon", 4],
	["ค้อนพลังงาน (หนักมาก)", [4, 0, 0, 0, 0, 3, 2, 0, 0], "weapon", 5],
	["ระเบิดพลาสมา x2 (กด G)", [0, 2, 0, 0, 0, 0, 2, 1, 0], "gren", 0],
	["เกราะนาโน +60", [0, 0, 0, 1, 0, 2, 0, 2, 0], "armor", 0],
	["กระสุนพลังงาน +20", [0, 2, 0, 0, 0, 0, 1, 0, 0], "ammo", 0],
]
const CITY_NAMES := ["Sequence City", "Decision City", "Loop City", "AI King Core"]
const CITY_TOPICS := ["การเขียนโปรแกรมแบบตามลำดับ", "การเขียนโปรแกรมแบบเลือกทำ (if / else)", "การเขียนโปรแกรมแบบทำซ้ำ (loop)", "ด่านสุดท้าย: เผชิญหน้า AI King"]
## ชนิดหุ่นยนต์: พลังชีวิต ความเร็ว ดาเมจ ระยะมองเห็น ขนาด
const BOTS := [
	{"name": "Security Bot", "hp": 40.0, "sp": 3.0, "dm": 6.0, "rg": 16.0, "s": 1.0},
	{"name": "Hunter Bot", "hp": 50.0, "sp": 6.2, "dm": 9.0, "rg": 26.0, "s": 0.85},
	{"name": "Combat Bot", "hp": 100.0, "sp": 3.8, "dm": 15.0, "rg": 20.0, "s": 0.95},
	{"name": "BOSS AI", "hp": 350.0, "sp": 3.0, "dm": 25.0, "rg": 30.0, "s": 1.7},
	{"name": "AI KING", "hp": 700.0, "sp": 3.2, "dm": 35.0, "rg": 40.0, "s": 2.4},
]
## รหัสผ่านแอดมินเก็บเป็นค่าแฮช (sha256 ของ "qs:" + รหัส) เปลี่ยนรหัสได้โดยแทนค่าแฮชนี้
const ADMIN_HASH := "635efe0ca8c6d2812aa202dd744cef0c3c68ca28dfbcf435e93c071c643c48da"

signal stats_changed

var user := ""
var save_key := ""   # ชื่อไฟล์เซฟในเครื่อง (บัญชี Supabase ใช้ user id)
var admin := false
var save := {"u": 0, "exp": 0, "st": [0, 0, 0, 0], "ch": 0}

## ตัวละครที่เลือกเล่นได้ (โมเดลอยู่ใน assets/models)
const CHARACTERS := [
	{"model": "kru_daw", "name": "ครูดาว", "role": "สายกราฟิก UX/UI", "desc": "ครูฟิรดาว เอี่ยมวัน ครูใจดีสายกราฟิก ออกแบบได้ทุกอย่าง ตั้งแต่โปสเตอร์จนถึงแผนหนีจากเมือง AI", "color": Color("b388ff"),
		"skill": {"name": "LUNAR REAVER", "cd": 10, "desc": "หมุนตัวฟันรอบทิศ ดาเมจ 75 (ถือกระบอง/ดาบ/ค้อน แรงขึ้น 1.5 เท่า) และผลักหุ่นยนต์รอบตัวกระเด็น"}},
	{"model": "kru_oat", "name": "ครูโอ๊ต", "role": "สาย Coding", "desc": "ครูชลธิต ขุนดำ โปรแกรมเมอร์ใจดีที่ซ่อมได้ทุกอย่าง ขอแค่มีกาแฟกับโค้ด", "color": Color("ffc93c"),
		"skill": {"name": "SYSTEM OVERRIDE", "cd": 16, "desc": "ปล่อยคลื่นแฮกรัศมี 18 ม. หุ่นยนต์ทุกตัวในระยะหยุดทำงาน 5.5 วินาที (บอสหยุด 2.5 วินาที)"}},
	{"model": "kru_aod", "name": "ครูอ๊อด", "role": "สายฮาร์ดแวร์", "desc": "ครูคอมสอนสนุก เชี่ยวชาญฮาร์ดแวร์และเครือข่าย ประกอบเครื่องจักรจากเศษหุ่นยนต์ได้สบาย", "color": Color("ff7a1a"),
		"skill": {"name": "SENTINEL TURRET", "cd": 22, "desc": "วางป้อมปืนเลเซอร์ข้างหน้า ยิงหุ่นยนต์ในระยะ 20 ม. อัตโนมัติ 12 วินาที"}},
	{"model": "kru_toon", "name": "ครูตูน", "role": "Web Design & AI", "desc": "ครูระวีพรรณ จิตต์มนัส ครูใจดีสายเว็บและ AI รักสุขภาพ วิ่งไวไม่มีใครตามทัน", "color": Color("4aa3ff"),
		"skill": {"name": "PHANTOM DASH", "cd": 8, "desc": "พุ่งไปข้างหน้าเร็วมาก ไม่โดนดาเมจระหว่างพุ่ง แล้ววิ่งเร็วขึ้น 35% นาน 4.5 วินาที"}},
]

func char_index() -> int:
	return clampi(int(save.get("ch", 0)), 0, CHARACTERS.size() - 1)

func char_model() -> String:
	return CHARACTERS[char_index()]["model"]
var quests := {}
var is_touch := false
var sens := 1.0
var low_quality := false
var ui_font: Font

# ---- สถานะระหว่างเล่น ----
var hp := 100.0
var mats := [0, 0, 0, 0, 0, 0, 0, 0, 0]
var weapons := [true, false, false, false, false, false]
var cur_weapon := 0
var ammo := 0
var emp := 0
var gren := 0
var armor := 0.0
var med := 1
var xp := 0
var run := {"wr": 0, "dead": 0}

func _ready() -> void:
	is_touch = DisplayServer.is_touchscreen_available()
	low_quality = is_touch or OS.has_feature("web")
	_setup_input()
	_setup_font()
	quests = JSON.parse_string(FileAccess.get_file_as_string("res://system/data/quests.json"))

func _setup_input() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"jump": KEY_SPACE, "sprint": KEY_SHIFT, "interact": KEY_E, "use_item": KEY_Q,
		"grenade": KEY_G, "flashlight": KEY_F, "skill": KEY_R, "map": KEY_M, "inventory": KEY_TAB, "equipment": KEY_C, "use_emp": KEY_Z, "use_med": KEY_X, "use_armor": KEY_V,
		"pause": KEY_ESCAPE, "admin_refill": KEY_H,
		"weapon_1": KEY_1, "weapon_2": KEY_2, "weapon_3": KEY_3, "weapon_4": KEY_4, "weapon_5": KEY_5, "weapon_6": KEY_6, "take_key": KEY_7,
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[a]
		InputMap.action_add_event(a, ev)
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mb)

func _setup_font() -> void:
	## บนเครื่องใช้ฟอนต์ระบบก่อน ถ้าไม่มีจึงใช้ฟอนต์ที่แนบมา ส่วนบนเว็บใช้ฟอนต์ที่แนบมาเสมอ (เบราว์เซอร์ไม่มีฟอนต์ระบบให้เกม)
	ui_font = _font(["Leelawadee UI", "Tahoma", "Noto Sans Thai", "Sarabun", "sans-serif"], "res://assets/fonts/Sarabun-Regular.ttf")
	ThemeDB.fallback_font = ui_font
	ThemeDB.fallback_font_size = 18
	if OS.has_feature("web"):
		# ตัวอักษรละตินใช้ฟอนต์ธีมเดิม ส่วนไทยและสัญลักษณ์ใช้ฟอนต์ที่แนบมา
		var th := FontVariation.new()
		th.base_font = ThemeDB.get_default_theme().default_font
		th.fallbacks = [load("res://assets/fonts/Sarabun-Regular.ttf"), load("res://assets/fonts/NotoSansSymbols2-Regular.ttf")] as Array[Font]
		ThemeDB.get_default_theme().default_font = th

func mono_font() -> Font:
	return _font(["Consolas", "Menlo", "DejaVu Sans Mono", "Courier New", "monospace"], "res://assets/fonts/JetBrainsMono.ttf")

func _font(system_names: Array, bundled: String) -> Font:
	var chain: Array[Font] = [load("res://assets/fonts/Sarabun-Regular.ttf"), load("res://assets/fonts/NotoSansSymbols2-Regular.ttf")]
	if OS.has_feature("web"):
		var v := FontVariation.new()
		v.base_font = load(bundled)
		v.fallbacks = chain
		return v
	var f := SystemFont.new()
	f.font_names = PackedStringArray(system_names)
	f.allow_system_fallback = true
	f.fallbacks = chain
	return f

# ---------------- บัญชีผู้ใช้ ----------------
# ถ้าตั้งค่า Supabase แล้ว (system/data/supabase.json) จะใช้บัญชีบนคลาวด์ผ่าน Supabase.gd
# ฟังก์ชันด้านล่าง (login/register/reset_password) เป็นบัญชีในเครื่อง ใช้เมื่อยังไม่ได้ตั้งค่า และบัญชี admin
func sha(p: String) -> String:
	return ("qs:" + p).sha256_text()

func _users() -> Dictionary:
	if not FileAccess.file_exists("user://users.json"):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string("user://users.json"))
	return d if d is Dictionary else {}

func _write_users(d: Dictionary) -> void:
	var f := FileAccess.open("user://users.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d))

func login(name: String, pw: String) -> String:
	name = name.strip_edges()
	if name == "" or pw == "":
		return "กรอกชื่อผู้ใช้และรหัสผ่านก่อน"
	if name.to_lower() == "admin":
		if sha(pw) != ADMIN_HASH:
			return "รหัสผ่านผู้ดูแลไม่ถูกต้อง"
		enter("admin", true)
		return ""
	var us := _users()
	if us.has(name):
		if us[name] != sha(pw):
			return "รหัสผ่านไม่ถูกต้อง"
	else:
		us[name] = sha(pw)
		_write_users(us)
	enter(name, false)
	return ""

func register(name: String, pw: String, pw2: String) -> String:
	name = name.strip_edges()
	if name == "":
		return "กรอกชื่อผู้ใช้"
	if name.to_lower() == "admin":
		return "ชื่อนี้ถูกสงวนไว้"
	var us := _users()
	if us.has(name):
		return "ชื่อนี้ถูกใช้แล้ว"
	if pw.length() < 4:
		return "รหัสผ่านอย่างน้อย 4 ตัวอักษร"
	if pw != pw2:
		return "รหัสผ่านไม่ตรงกัน"
	us[name] = sha(pw)
	_write_users(us)
	return ""

func reset_password(name: String, pw: String) -> String:
	name = name.strip_edges()
	if name.to_lower() == "admin":
		return "ไม่สามารถรีเซ็ตบัญชีผู้ดูแลได้"
	var us := _users()
	if not us.has(name):
		return "ไม่พบชื่อผู้ใช้นี้"
	if pw.length() < 4:
		return "รหัสผ่านอย่างน้อย 4 ตัวอักษร"
	us[name] = sha(pw)
	_write_users(us)
	return ""

func enter(name: String, adm: bool) -> void:
	user = name
	save_key = name
	admin = adm
	save = {"u": 0, "exp": 0, "st": [0, 0, 0, 0], "ch": 0}
	var p := "user://save_%s.json" % name.uri_encode()
	if FileAccess.file_exists(p):
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary:
			save = d
	if adm:
		save["u"] = 3
	xp = int(save.get("exp", 0))

## เข้าเกมด้วยบัญชี Supabase: เลือกเซฟที่คืบหน้ากว่าระหว่างบนคลาวด์กับที่แคชไว้ในเครื่อง
func enter_cloud(name: String, cloud_save) -> void:
	enter("sb_" + Supabase.user_id, false)
	user = name
	var local: Dictionary = save
	if cloud_save is Dictionary and _progress(cloud_save) >= _progress(local):
		save = cloud_save
		for k in ["u", "exp", "ch"]:
			save[k] = int(save.get(k, 0))
		if not (save.get("st") is Array) or (save["st"] as Array).size() < 4:
			save["st"] = [0, 0, 0, 0]
	xp = int(save.get("exp", 0))
	persist()

func _progress(s: Dictionary) -> int:
	var st := 0
	if s.get("st") is Array:
		for v in s["st"]:
			st += int(v)
	return int(s.get("u", 0)) * 100000 + st * 10000 + int(s.get("exp", 0))

func persist() -> void:
	save["exp"] = xp
	var f := FileAccess.open("user://save_%s.json" % save_key.uri_encode(), FileAccess.WRITE)
	f.store_string(JSON.stringify(save))
	if not admin and Supabase.logged_in():
		Supabase.queue_save(save)

# ---------------- สถานะระหว่างเล่น ----------------
func begin_run() -> void:
	hp = 100.0
	run = {"wr": 0, "dead": 0}
	if admin:
		admin_kit()
	stats_changed.emit()

func admin_kit() -> void:
	weapons = [true, true, true, true, true, true]
	for i in 9:
		mats[i] = maxi(mats[i], 99)
	ammo = maxi(ammo, 999)
	emp = maxi(emp, 20)
	gren = maxi(gren, 20)
	armor = 100.0
	med = maxi(med, 20)
	hp = 100.0
	stats_changed.emit()

func can_craft(i: int) -> bool:
	var c: Array = RECIPES[i][1]
	for j in 9:
		if mats[j] < c[j]:
			return false
	return true

func craft(i: int) -> void:
	var r: Array = RECIPES[i]
	var c: Array = r[1]
	for j in 9:
		mats[j] -= c[j]
	match r[2]:
		"weapon":
			weapons[r[3]] = true
			cur_weapon = r[3]
			if r[3] == 2:
				ammo += 15
			if r[3] == 4:
				ammo += 20
		"emp":
			emp += 1
		"gren":
			gren += 2
		"armor":
			armor = minf(100.0, armor + 60.0)
		"ammo":
			ammo += 20
	stats_changed.emit()

func stars() -> int:
	var s := 1
	if run["wr"] <= 8:
		s += 1
	if run["dead"] == 0:
		s += 1
	return s

func record_stars(city: int, n: int) -> void:
	var st: Array = save["st"]
	st[city] = maxi(int(st[city]), n)
	persist()

func total_stars() -> int:
	var t := 0
	for v in save["st"]:
		t += int(v)
	return t
