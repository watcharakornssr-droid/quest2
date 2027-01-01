class_name Level
extends Node3D
## ด่านเกม: ด่าน 1-3 = โถง + ตึกเควสมีลิฟต์ (NPC ชั้นละ 1 คน) + ประตูทางออก + ทางวิ่งไปประตูวาป
## ด่าน AI King = โถงเควส + ประตูใหญ่ + ห้องบอส (ไม่มีตึก)
## เศษชิ้นส่วน หุ่นยนต์ และระบบเควส ต่อสู้ คราฟต์

const ENV := [
	{"top": Color("2f6fb5"), "hor": Color("c4d9ee"), "sun": Vector3(.75, .4, .5), "sc": Color("fff0d8"), "amb": Color("bcd4f0"), "fog": 0.0035, "rim": Color("38d0ff")},
	{"top": Color("3b4f8f"), "hor": Color("f2a56e"), "sun": Vector3(.9, .28, .3), "sc": Color("ffc58a"), "amb": Color("e6b090"), "fog": 0.004, "rim": Color("ff7a30")},
	{"top": Color("2d2a70"), "hor": Color("e08cb4"), "sun": Vector3(.3, .22, .9), "sc": Color("ffb4d0"), "amb": Color("b8a0e0"), "fog": 0.004, "rim": Color("d04cff")},
	{"top": Color("150506"), "hor": Color("6a1414"), "sun": Vector3(.2, .8, .2), "sc": Color("ff7060"), "amb": Color("7a3030"), "fog": 0.012, "rim": Color("ff2020")},
]
const CELL := 16.0
const TOWER_COLORS := [Color("00e5ff"), Color("ff9100"), Color("e040fb"), Color("ff2a2a")]

var skills: Skills
var main
var city := 0
var player: Player
var hud: HUD
var sun: DirectionalLight3D
var ui_open := false
var cur_dialog: VBoxContainer
var cur_dialog_kind := ""

# ข้อมูลเมือง
var cols: Array = []
var grid := {}
var hm_x0 := 0.0
var hm_z0 := 0.0
var hm_cs := 2.0
var hm_n := 0
var hm := PackedFloat32Array()
var bounds: Array = [-45.0, -45.0, 45.0, 45.0]
var b0: Array = [-45.0, -45.0, 45.0, 45.0]
var map_zmax := 45.0
var gate := Vector2.ZERO
var gate_z := INF
var evac := Vector2.ZERO
var spawn_pos := Vector3.ZERO
var reach := PackedByteArray()
var r_nx := 0
var r_nz := 0

# สิ่งของในด่าน
var npcs: Array = []
var pickups: Array = []
var robots: Array = []
var respawns: Array = []    # หุ่นยนต์ที่ตายแล้วและรอเกิดใหม่: [ชนิด, เวลาที่เหลือ]
var door: Node3D
var door_body: StaticBody3D
var door_open := false
var door_t := 0.0
var door_y0 := 0.0
var door_h := 10.0
var door_mat: StandardMaterial3D
var gate_lights: Array = []
var beam: MeshInstance3D
var effects: Array = []
var stairs: Array = []
var stair_cells := {}   # ช่องตาราง 16 ม. → รายการบันไดที่ทับช่องนั้น (ค้นหาเร็ว)
var tower: QuestTower   # ตึกเควส (ด่าน AI King ไม่มี = null)
var cutscene := false   # กำลังเล่นคัทซีน (ลิฟต์ / เปิดตัวบอส) ห้ามรับปุ่ม
var lift_exit := -1     # ชั้นที่ผู้เล่นเพิ่งมาถึงและยังไม่เดินพ้นลิฟต์
var boss_met := false
var portal: Node3D
var sfx := {}

# สถานะ
var quests: Array = []      # คำถามของแต่ละชั้นในรอบนี้
var reserve: Array = []     # คำถามที่เหลือในคลัง ใช้แทนข้อที่ตอบผิด
var q_index := 0
var has_key := false
var shield := false
var finished := false
var atk_cd := 0.0
var joy := Vector2.ZERO
var touch_attack := false
var touch_jump := false
var touch_sprint := false
var flash_on := false
var qs := {}
var tick := 0.0
var hud_t := 0.0

func _ready() -> void:
	Game.begin_run()
	_build_env()
	_load_sfx()
	if city < 3:
		# ทุกรอบมีคำถามเติมโค้ดชุดเดิม 3 ข้อ + คำถามความรู้ 3 ข้อ
		var code: Array = (Game.quests["pools"][city] as Array).filter(func(q): return q.has("c"))
		var know: Array = (Game.quests["pools"][city] as Array).filter(func(q): return not q.has("c"))
		code.shuffle()
		know.shuffle()
		quests = code.slice(0, 3) + know.slice(0, 3)
		quests.shuffle()
		reserve = code.slice(3) + know.slice(3)
		reserve.shuffle()
	else:
		# ด่านบอส: คำถามบอสชุดเดิม 2 ข้อ + คำถามคละจากทั้ง 3 ด่าน 1 ข้อ
		var boss_q: Array = (Game.quests["king"] as Array).duplicate()
		boss_q.shuffle()
		reserve = []
		for p in Game.quests["pools"]:
			reserve.append_array(p)
		reserve.shuffle()
		quests = [reserve.pop_front(), boss_q[0], boss_q[1]]
		reserve.insert(randi() % reserve.size(), boss_q[2])
	_build_building()
	_flood()
	if city < 3:
		_place_tower()
	player = Player.new()
	player.level = self
	add_child(player)
	player.global_position = spawn_pos
	# เริ่มด่านหันหน้าไปทางตึกเควส / ประตูห้องบอส
	var to := tower_c - Vector2(spawn_pos.x, spawn_pos.z)
	player.yaw = atan2(-to.x, -to.y)
	player.model.rotation.y = player.yaw + PI
	skills = Skills.new()
	skills.level = self
	add_child(skills)
	hud = HUD.new()
	add_child(hud)
	hud.build(self)
	_spawn_npcs()
	for n in 54:
		var p := free_spot(1.0)
		add_pickup(p.x, p.y, n % 9)
	_spawn_robots()
	beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.6
	bm.bottom_radius = 0.6
	bm.height = 90.0
	bm.cap_top = false
	bm.cap_bottom = false
	beam.mesh = bm
	beam.material_override = Models.fx_mat(Color("76ff03"), 0.3)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	shield = city == 3
	flash_on = city >= 2
	hud.refresh()
	if city == 3:
		hud.toast("AI King Core — ทำเควสให้ครบเพื่อเปิดประตูไปสู้กับ AI King")
	else:
		hud.toast("%s — เข้าตึกเควสท้ายโถง ทำเควสแต่ละชั้นให้ถูกเพื่อเปิดลิฟต์" % Game.CITY_NAMES[city])
	if not Game.is_touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# =================== สภาพแวดล้อม (ท้องฟ้า แสง เงา หมอก) ===================
func _build_env() -> void:
	var e: Dictionary = ENV[city]
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = e["top"]
	sm.sky_horizon_color = e["hor"]
	sm.ground_horizon_color = e["hor"]
	sm.ground_bottom_color = e["top"].darkened(0.6)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = e["hor"]
	env.fog_density = e["fog"]
	env.fog_sky_affect = 0.3
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	if not Game.low_quality:
		env.ssao_enabled = true
		env.ssao_intensity = 1.6
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	var sd: Vector3 = e["sun"]
	sd = sd.normalized()
	sun.transform = Transform3D(Basis.looking_at(-sd, Vector3.UP), Vector3.ZERO)
	sun.light_color = e["sc"]
	sun.light_energy = 1.6
	# เบราว์เซอร์วาดฉากซ้ำเพื่อทำเงาไม่ไหว: โหมดประหยัดบนเว็บปิดเงา แต่คงความละเอียดเต็มและลบรอยหยักให้ภาพคม
	var web_low: bool = Game.low_quality and OS.has_feature("web")
	sun.shadow_enabled = not web_low
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = Viewport.MSAA_2X if Game.low_quality else Viewport.MSAA_4X
	sun.directional_shadow_max_distance = 90.0 if Game.low_quality else 140.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if Game.low_quality else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.transform = Transform3D(Basis.looking_at(Vector3(sd.x, -0.6, sd.z), Vector3.UP), Vector3.ZERO)
	rim.light_color = e["rim"]
	rim.light_energy = 0.5
	add_child(rim)

func _grid_add(i: int) -> void:
	var q: Array = cols[i]
	var r := Vector2(q[2], q[3]).length()
	for gx in range(floori((q[0] - r) / CELL), floori((q[0] + r) / CELL) + 1):
		for gz in range(floori((q[1] - r) / CELL), floori((q[1] + r) / CELL) + 1):
			var k := Vector2i(gx, gz)
			if not grid.has(k):
				grid[k] = []
			grid[k].append(i)

func cols_near(x: float, z: float, rad: float) -> Array:
	if rad > 5000.0:
		return cols
	var out: Array = []
	var seen := {}
	for gx in range(floori((x - rad) / CELL), floori((x + rad) / CELL) + 1):
		for gz in range(floori((z - rad) / CELL), floori((z + rad) / CELL) + 1):
			var k := Vector2i(gx, gz)
			if grid.has(k):
				for i in grid[k]:
					if not seen.has(i):
						seen[i] = true
						out.append(cols[i])
	return out

func _in_box(q: Array, x: float, z: float, r: float) -> bool:
	var dx: float = x - q[0]
	var dz: float = z - q[1]
	return absf(dx * q[4] - dz * q[5]) < q[2] + r and absf(-dx * q[5] - dz * q[4]) < q[3] + r

func hit(x: float, z: float, r: float) -> bool:
	if x < b0[0] + r or x > b0[2] - r or z < b0[1] + r or z > b0[3] - r:
		return true
	if tower != null and tower.wall_hit(x, z, r):
		return true
	# ประตูห้องบอสที่ยังปิดอยู่
	if city == 3 and not door_open and absf(z - ARENA_Z) < 0.6 + r and absf(x) < GATE_W + r:
		return true
	var k := Vector2i(floori(x / CELL), floori(z / CELL))
	for gx in range(k.x - 1, k.x + 2):
		for gz in range(k.y - 1, k.y + 2):
			var kk := Vector2i(gx, gz)
			if grid.has(kk):
				for i in grid[kk]:
					if _in_box(cols[i], x, z, r):
						return true
	return false

func gh(x: float, z: float) -> float:
	var h := _gh_ground(x, z)
	for si in _stairs_at(x, z):
		var s: Dictionary = stairs[si]
		var t: float = (x - s["bx"]) * s["ux"] + (z - s["bz"]) * s["uz"]
		if t < 0.0 or t > s["L"] + 2.6:
			continue
		var w: float = (x - s["bx"]) * s["uz"] - (z - s["bz"]) * s["ux"]
		if absf(w) <= s["w"] * 0.5:
			h = maxf(h, s["by"] + s["rise"] * minf(1.0, t / s["L"]))
	return h

## ความสูงพื้นที่คำนึงถึงชั้นของตึกเควส (ref_y = ความสูงปัจจุบันของสิ่งนั้น)
func ground_at(x: float, z: float, ref_y: float) -> float:
	if tower != null and tower.contains(x, z, -0.3):
		return tower.floor_under(ref_y)
	return gh(x, z)

## หมายเลขบันไดที่จุดนี้อยู่ (ขยายขอบเล็กน้อย) ใช้ตอนหาพื้นที่เดินถึง; -1 = ไม่ใช่บันได
func stair_id(x: float, z: float) -> int:
	for i in _stairs_at(x, z):
		var s: Dictionary = stairs[i]
		var t: float = (x - s["bx"]) * s["ux"] + (z - s["bz"]) * s["uz"]
		var w: float = (x - s["bx"]) * s["uz"] - (z - s["bz"]) * s["ux"]
		if t >= -1.5 and t <= s["L"] + 3.5 and absf(w) <= s["w"] * 0.5 + 0.6:
			return i
	return -1

func _gh_ground(x: float, z: float) -> float:
	if hm_n == 0:
		return 0.0
	var u := (x - hm_x0) / hm_cs
	var v := (z - hm_z0) / hm_cs
	var i := clampi(floori(u), 0, hm_n - 2)
	var j := clampi(floori(v), 0, hm_n - 2)
	var fu := clampf(u - i, 0.0, 1.0)
	var fv := clampf(v - j, 0.0, 1.0)
	var a := hm[i * hm_n + j]
	var b := hm[(i + 1) * hm_n + j]
	var c := hm[i * hm_n + j + 1]
	var d := hm[(i + 1) * hm_n + j + 1]
	return (a * (1 - fu) + b * fu) * (1 - fv) + (c * (1 - fu) + d * fu) * fv

func _find_spawn(cen: Vector2) -> void:
	var sp := cen
	var found := false
	var r := 0.0
	while r < 80.0 and not found:
		var a := 0.0
		while a < TAU:
			var x := cen.x + cos(a) * r
			var z := cen.y + sin(a) * r
			if not hit(x, z, 2.0):
				sp = Vector2(x, z)
				found = true
				break
			a += 0.5
		r += 3.0
	spawn_pos = Vector3(sp.x, gh(sp.x, sp.y) + 0.5, sp.y)

# =================== กำแพงเมืองและประตูกุญแจ ===================
func _wall_box(body: StaticBody3D, c: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = c
	body.add_child(cs)

# =================== บันไดตรงทางขึ้นชัน ===================
func _stairs_at(x: float, z: float) -> Array:
	return stair_cells.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), [])

# =================== ด่านแบบตึก: โถงชั้นล่าง (ต่อสู้/เก็บของ) + ตึกเควสทะลุหลังคา + ลานจอดอพยพหน้าตึก ===================
var HALL_H := 9.0                         # ความสูงโถงชั้นล่าง (ห้อง AI King สูงกว่า)
const HALL_HALF := [36.0, 40.0, 44.0, 44.0]
const ARENA_Z := 0.0                      # ผนังกั้นห้องบอส (ด่าน AI King): หลังผนังคือสนามสู้
const KING_POS := Vector2(0.0, -30.0)
const KING_SPOTS := [Vector2(-28.0, 24.0), Vector2(28.0, 22.0), Vector2(7.5, 7.0)]
const GATE_W := 4.0                       # ครึ่งความกว้างประตูทางออก
const GATE_H := 7.0
const YARD_W := 7.0                       # ครึ่งความกว้างทางวิ่งหน้าตึก
const YARD_L := 64.0                      # ความยาวทางวิ่งไปประตูวาป
const THEMES := [
	{"wall": Color("3c4652"), "floor": Color("6b7380"), "ceil": Color("2a3038"), "prop": Color("5a6a7a"), "prop2": Color("c8ccd2")},
	{"wall": Color("4a3e36"), "floor": Color("5e5650"), "ceil": Color("2c2622"), "prop": Color("7a5a3a"), "prop2": Color("ffb74d")},
	{"wall": Color("362f4a"), "floor": Color("4c4760"), "ceil": Color("221e30"), "prop": Color("3a3550"), "prop2": Color("b388ff")},
	{"wall": Color("3a1a1c"), "floor": Color("2a1416"), "ceil": Color("1a0a0b"), "prop": Color("5a2024"), "prop2": Color("ff5252")},
]

var hall_hx := 40.0
var hall_hz := 40.0
var tower_c := Vector2.ZERO
var _bt := {}       # SurfaceTool ต่อวัสดุ (รวมเป็นเมชเดียวต่อวัสดุ ประหยัดการวาด)
var _bm := {}
var _bcube: BoxMesh
var _bbody: StaticBody3D

func _bbox(mat: String, c: Vector3, size: Vector3, collide: bool = false) -> void:
	if mat != "":
		(_bt[mat] as SurfaceTool).append_from(_bcube, 0, Transform3D(Basis.from_scale(size), c))
	if collide:
		_wall_box(_bbody, c, size)

## สิ่งกีดขวางในโถง: ภาพ + ตัวชน + ข้อมูลการชนแบบ 2 มิติ (ใช้หาที่ว่าง/แผนที่ย่อ)
func _bprop(mat: String, x: float, z: float, w: float, d: float, h: float, y0: float = 0.0) -> void:
	_bbox(mat, Vector3(x, y0 + h / 2.0, z), Vector3(w, h, d), true)
	if y0 == 0.0:
		cols.append([x, z, w / 2.0, d / 2.0, 1.0, 0.0, h])
		_grid_add(cols.size() - 1)

func _build_building() -> void:
	var th: Dictionary = THEMES[city]
	var ac: Color = TOWER_COLORS[city]
	hall_hx = HALL_HALF[city]
	hall_hz = HALL_HALF[city]
	var hx := hall_hx
	var hz := hall_hz
	tower_c = Vector2(0.0, -hz + 16.0)
	if city == 3:
		HALL_H = 13.0
	_bcube = BoxMesh.new()
	_bcube.size = Vector3.ONE
	_bm = {
		"wall": Models.mat(th["wall"], 0.3, 0.75),
		"floor": Models.mat(th["floor"], 0.2, 0.6),
		"ceil": Models.mat(th["ceil"], 0.3, 0.8),
		"prop": Models.mat(th["prop"], 0.5, 0.5),
		"prop2": Models.mat(th["prop2"], 0.3, 0.6),
		"trim": Models.mat(Color("1b2026"), 0.6, 0.45),
		"glow": Models.glow(ac, 2.0),
		"line": Models.glow(ac, 0.45),
		"lamp": Models.glow(ac.lerp(Color.WHITE, 0.75), 1.6),
		"win": Models.glow(ac.lerp(Color("bfefff"), 0.5), 0.9),
	}
	for k in _bm:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_bt[k] = st
	_bbody = StaticBody3D.new()
	_bbody.collision_layer = 1
	add_child(_bbody)
	var has_gate := city < 3
	# ขอบเขต
	bounds = [-hx, -hz, hx, hz]
	b0 = [-hx + 0.8, -hz + 0.8, hx - 0.8, hz - 2.5]
	if has_gate:
		gate = Vector2(0.0, hz)
		gate_z = hz
		evac = Vector2(0.0, hz + YARD_L - 7.0)
		map_zmax = hz + YARD_L
	else:
		map_zmax = hz
	# พื้น (โถง + ทางวิ่งหน้าตึก) และเส้นเรืองแสงบนพื้น
	var zl := map_zmax + 2.0
	_bbox("floor", Vector3(0, -1.0, 0), Vector3(hx * 2.0 + 4.0, 2.0, hz * 2.0 + 4.0), true)
	if has_gate:
		_bbox("floor", Vector3(0, -1.0, (hz + 2.0 + zl) / 2.0), Vector3(YARD_W * 2.0 + 2.0, 2.0, zl - hz - 2.0), true)
	var gx := -hx + 8.0
	while gx < hx:
		_bbox("line", Vector3(gx, 0.012, 0), Vector3(0.06, 0.02, hz * 2.0), false)
		gx += 8.0
	var gz := -hz + 8.0
	while gz < hz:
		_bbox("line", Vector3(0, 0.012, gz), Vector3(hx * 2.0, 0.02, 0.06), false)
		gz += 8.0
	# ผนังรอบโถง (ตัวชนสูงมาก กันกระโดดข้าม) + เสาผนัง + แถบหน้าต่าง
	var T := 1.2
	var WH := HALL_H + 1.5
	_bbox("wall", Vector3(0, WH / 2.0, -hz - T / 2.0), Vector3(hx * 2.0 + T * 2.0, WH, T))
	_wall_box(_bbody, Vector3(0, 0, -hz - T / 2.0), Vector3(hx * 2.0 + T * 2.0, 400.0, T))
	for sx in [-1.0, 1.0]:
		_bbox("wall", Vector3(sx * (hx + T / 2.0), WH / 2.0, 0), Vector3(T, WH, hz * 2.0 + T * 2.0))
		_wall_box(_bbody, Vector3(sx * (hx + T / 2.0), 0, 0), Vector3(T, 400.0, hz * 2.0 + T * 2.0))
	if has_gate:
		var seg := hx - GATE_W
		for sx in [-1.0, 1.0]:
			_bbox("wall", Vector3(sx * (GATE_W + seg / 2.0), WH / 2.0, hz + T / 2.0), Vector3(seg, WH, T))
			_wall_box(_bbody, Vector3(sx * (GATE_W + seg / 2.0), 0, hz + T / 2.0), Vector3(seg, 400.0, T))
			# กรอบประตูเรืองแสง
			_bbox("glow", Vector3(sx * (GATE_W + 0.3), GATE_H / 2.0, hz + T / 2.0), Vector3(0.3, GATE_H, T + 0.3))
		_bbox("wall", Vector3(0, (GATE_H + WH) / 2.0, hz + T / 2.0), Vector3(GATE_W * 2.0, WH - GATE_H, T), true)
		_bbox("glow", Vector3(0, GATE_H + 0.15, hz + T / 2.0), Vector3(GATE_W * 2.0 + 0.9, 0.3, T + 0.3))
		_wall_box(_bbody, Vector3(0, GATE_H + 200.0, hz + T / 2.0), Vector3(GATE_W * 2.0, 400.0, T))
	else:
		_bbox("wall", Vector3(0, WH / 2.0, hz + T / 2.0), Vector3(hx * 2.0 + T * 2.0, WH, T))
		_wall_box(_bbody, Vector3(0, 0, hz + T / 2.0), Vector3(hx * 2.0 + T * 2.0, 400.0, T))
	# เสาและหน้าต่างด้านใน
	var p := -hx + 10.0
	while p < hx - 2.0:
		for sz in [-1.0, 1.0]:
			if sz > 0.0 and has_gate and absf(p) < GATE_W + 3.0:
				continue
			_bbox("trim", Vector3(p, HALL_H / 2.0, sz * (hz - 0.4)), Vector3(1.6, HALL_H, 0.8))
		p += 10.0
	p = -hz + 10.0
	while p < hz - 2.0:
		for sx in [-1.0, 1.0]:
			_bbox("trim", Vector3(sx * (hx - 0.4), HALL_H / 2.0, p), Vector3(0.8, HALL_H, 1.6))
		p += 10.0
	for sx in [-1.0, 1.0]:
		_bbox("win", Vector3(sx * (hx - 0.05), 4.6, 0), Vector3(0.1, 2.2, hz * 2.0 - 4.0))
		_bbox("glow", Vector3(sx * (hx - 0.1), 0.25, 0), Vector3(0.15, 0.12, hz * 2.0))
	_bbox("win", Vector3(0, 4.6, -hz + 0.05), Vector3(hx * 2.0 - 4.0, 2.2, 0.1))
	_bbox("glow", Vector3(0, 0.25, -hz + 0.1), Vector3(hx * 2.0, 0.12, 0.15))
	# ภายนอก: ขอบหลังคาเรืองแสงรอบตึก
	for sx in [-1.0, 1.0]:
		_bbox("glow", Vector3(sx * (hx + T + 0.1), WH - 0.2, 0), Vector3(0.25, 0.3, hz * 2.0 + T * 2.0))
	_bbox("glow", Vector3(0, WH - 0.2, -hz - T - 0.1), Vector3(hx * 2.0 + T * 2.0, 0.3, 0.25))
	_bbox("glow", Vector3(0, WH - 0.2, hz + T + 0.1), Vector3(hx * 2.0 + T * 2.0, 0.3, 0.25))
	# เพดาน (เว้นช่องให้ตึกเควสทะลุขึ้นไป) + โคมไฟ
	var th_ := 10.6
	var tz0 := tower_c.y - th_
	var tz1 := tower_c.y + th_
	if city == 3:
		_bbox("ceil", Vector3(0, HALL_H + 0.3, 0), Vector3(hx * 2.0, 0.6, hz * 2.0), true)
	else:
		_bbox("ceil", Vector3(0, HALL_H + 0.3, (tz1 + hz) / 2.0), Vector3(hx * 2.0, 0.6, hz - tz1), true)
		_bbox("ceil", Vector3(0, HALL_H + 0.3, (-hz + tz0) / 2.0), Vector3(hx * 2.0, 0.6, tz0 + hz), true)
		for sx in [-1.0, 1.0]:
			_bbox("ceil", Vector3(sx * (th_ + hx) / 2.0, HALL_H + 0.3, tower_c.y), Vector3(hx - th_, 0.6, th_ * 2.0), true)
	var lx := -hx + 10.0
	while lx < hx - 4.0:
		var lz := -hz + 10.0
		while lz < hz - 4.0:
			if city == 3 or not (absf(lx - tower_c.x) < th_ + 2.0 and absf(lz - tower_c.y) < th_ + 2.0):
				_bbox("lamp", Vector3(lx, HALL_H - 0.03, lz), Vector3(4.0, 0.08, 1.0))
			lz += 10.0
		lx += 10.0
	# ไฟในโถง (ไม่มีเงา ประหยัดเครื่อง)
	var lights := [Vector2(-hx * 0.5, -hz * 0.5), Vector2(hx * 0.5, -hz * 0.5), Vector2(-hx * 0.5, hz * 0.4), Vector2(hx * 0.5, hz * 0.4), Vector2(0, hz * 0.55), Vector2(0, 0)]
	for lp in lights:
		var l := OmniLight3D.new()
		l.light_color = ac.lerp(Color.WHITE, 0.7)
		l.light_energy = 1.4
		l.omni_range = hx * 0.75
		l.position = Vector3(lp.x, HALL_H - 1.2, lp.y)
		add_child(l)
	_build_props(th, has_gate)
	if has_gate:
		_build_yard()
	else:
		_build_arena()
	# รวมเมช
	for k in _bt:
		var mi := MeshInstance3D.new()
		mi.mesh = (_bt[k] as SurfaceTool).commit()
		mi.material_override = _bm[k]
		if k in ["glow", "line", "lamp", "win"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	spawn_pos = Vector3(0, 0.5, hz - 12.0)

## เสาโครงสร้าง + ของในโถงตามธีมด่าน (สำนักงาน / โรงงาน / ห้องแล็บ / แกน AI)
func _build_props(th: Dictionary, has_gate: bool) -> void:
	var hx := hall_hx
	var hz := hall_hz
	var placed: Array = []
	var blocked := func(x: float, z: float, r: float) -> bool:
		if city == 3:
			# เว้นแนวผนังกั้น จุดยืนบอส และรอบ NPC
			if absf(z - ARENA_Z) < 4.0 + r or Vector2(x, z).distance_to(KING_POS) < 9.0 + r:
				return true
			for k in KING_SPOTS:
				if Vector2(x, z).distance_to(k) < 4.0 + r:
					return true
		elif absf(x - tower_c.x) < 10.5 + r + 4.0 and absf(z - tower_c.y) < 10.5 + r + 4.0:
			return true
		if Vector2(x, z).distance_to(Vector2(0, hz - 12.0)) < 8.0 + r:
			return true
		if has_gate and absf(x) < GATE_W + 4.0 + r and z > hz - 14.0:
			return true
		# ทางเดินกลางจากจุดเกิดไปประตูตึกเควส
		if absf(x - tower_c.x) < 3.5 + r and z > tower_c.y:
			return true
		if absf(x) > hx - 3.0 - r or absf(z) > hz - 3.0 - r:
			return true
		for q in placed:
			if Vector2(x, z).distance_to(q[0]) < q[1] + r + 3.2:
				return true
		return false
	# เสาโครงสร้างเป็นตาราง
	var sx := -hx + 12.0
	while sx < hx - 6.0:
		var sz := -hz + 12.0
		while sz < hz - 6.0:
			if not blocked.call(sx, sz, 0.8):
				_bprop("trim", sx, sz, 1.6, 1.6, HALL_H)
				_bbox("glow", Vector3(sx, 1.2, sz), Vector3(1.7, 0.12, 1.7))
				placed.append([Vector2(sx, sz), 1.0])
			sz += 16.0
		sx += 16.0
	# ของตามธีม
	var tries := 0
	var made := 0
	var want := 26 + city * 2
	while made < want and tries < 600:
		tries += 1
		var x := randf_range(-hx + 4.0, hx - 4.0)
		var z := randf_range(-hz + 4.0, hz - 4.0)
		var kind := randi() % 3
		var w := 2.6
		var d := 1.2
		match city:
			0:   # สำนักงาน: โต๊ะทำงาน ตู้เอกสาร ฉากกั้น
				if kind == 0:
					w = 3.0; d = 1.4
				elif kind == 1:
					w = 1.2; d = 1.0
				else:
					w = 4.0; d = 0.3
			1:   # โรงงาน: ลังสินค้า เครื่องจักร ถัง
				if kind == 0:
					w = 2.0; d = 2.0
				elif kind == 1:
					w = 3.6; d = 2.4
				else:
					w = 1.6; d = 1.6
			2:   # ห้องแล็บ: ตู้เซิร์ฟเวอร์ โต๊ะแล็บ
				if kind == 0:
					w = 1.2; d = 3.6
				elif kind == 1:
					w = 3.2; d = 1.4
				else:
					w = 1.6; d = 1.6
			_:   # แกน AI: บล็อกพลังงาน
				w = randf_range(2.0, 4.0); d = randf_range(2.0, 4.0)
		if randf() < 0.5:
			var t := w
			w = d
			d = t
		var r := Vector2(w, d).length() / 2.0
		if blocked.call(x, z, r):
			continue
		placed.append([Vector2(x, z), r])
		made += 1
		match city:
			0:
				if kind == 0:
					_bprop("prop2", x, z, w, d, 0.9)
					_bbox("prop", Vector3(x, 1.15, z), Vector3(minf(w, d) * 0.5, 0.45, 0.08) if w > d else Vector3(0.08, 0.45, minf(w, d) * 0.5))
				elif kind == 1:
					_bprop("prop", x, z, w, d, 2.0)
				else:
					_bprop("prop", x, z, w, d, 1.8)
					_bbox("glow", Vector3(x, 1.85, z), Vector3(w + 0.05, 0.08, d + 0.05))
			1:
				if kind == 0:
					_bprop("prop", x, z, w, d, 2.0)
					if randf() < 0.5:
						_bbox("prop", Vector3(x, 2.8, z), Vector3(w * 0.8, 1.6, d * 0.8), true)
				elif kind == 1:
					_bprop("prop2", x, z, w, d, 2.6)
					_bbox("glow", Vector3(x, 2.0, z), Vector3(w + 0.05, 0.15, d + 0.05))
				else:
					_bprop("prop2", x, z, w, d, 2.2)
			2:
				if kind == 0:
					_bprop("prop", x, z, w, d, 2.6)
					_bbox("glow", Vector3(x, 1.7, z), Vector3(w + 0.06, 0.12, d + 0.06))
					_bbox("glow", Vector3(x, 0.9, z), Vector3(w + 0.06, 0.12, d + 0.06))
				elif kind == 1:
					_bprop("prop2", x, z, w, d, 1.0)
				else:
					_bprop("prop", x, z, w, d, 1.4)
					_bbox("glow", Vector3(x, 1.45, z), Vector3(w * 0.6, 0.1, d * 0.6))
			_:
				var h := randf_range(2.0, 5.0)
				_bprop("prop", x, z, w, d, h)
				_bbox("glow", Vector3(x, h + 0.05, z), Vector3(w * 0.7, 0.1, d * 0.7))

## ประตูใหญ่ที่เลื่อนลงพื้นเมื่อเปิด: ใช้ทั้งประตูทางออกและประตูห้องบอส
func _build_door(z: float, light_side: float) -> void:
	var gw := GATE_W
	door_h = GATE_H
	door = Node3D.new()
	add_child(door)
	door_y0 = 0.0
	door.position = Vector3(0, door_y0, z)
	var dmat := Models.mat(Color("151b24"), 0.8, 0.5)
	door_mat = Models.glow(Color("ff2040"), 1.8)
	Models.box(door, Vector3(gw * 2.0, door_h, 0.6), Vector3(0, door_h / 2.0, 0), dmat)
	for i in 3:
		Models.box(door, Vector3(gw * 2.0 - 1.0, 0.3, 0.7), Vector3(0, 1.4 + i * (door_h - 2.6) / 2.0, 0), door_mat)
	Models.cyl(door, 0.9, 0.9, 0.8, Vector3(0, door_h / 2.0, 0), door_mat, Vector3(PI / 2, 0, 0), 24)
	door_body = StaticBody3D.new()
	add_child(door_body)
	_wall_box(door_body, Vector3(0, 0, z), Vector3(gw * 2.0, 400.0, 1.2))
	for sx in [-1.0, 1.0]:
		var l := OmniLight3D.new()
		l.light_color = Color("ff2040")
		l.light_energy = 2.2
		l.omni_range = 16.0
		l.position = Vector3(sx * gw * 0.7, 5.5, z + light_side * 2.6)
		add_child(l)
		gate_lights.append(l)

func _open_door() -> void:
	door_open = true
	door_mat.emission = Color("00ff88")
	for l in gate_lights:
		l.light_color = Color("00ff88")
	door_body.collision_layer = 0
	for c in door_body.get_children():
		(c as CollisionShape3D).set_deferred("disabled", true)
	play_sfx("door")

## ด่าน AI King: ผนังกั้นกลางโถง + ประตูที่เปิดเมื่อทำเควสครบ
func _build_arena() -> void:
	gate = Vector2(0.0, ARENA_Z)
	var seg := hall_hx - GATE_W
	for sx in [-1.0, 1.0]:
		_bprop("wall", sx * (GATE_W + seg / 2.0), ARENA_Z, seg, 1.2, HALL_H)
		_bbox("glow", Vector3(sx * (GATE_W + 0.3), GATE_H / 2.0, ARENA_Z), Vector3(0.3, GATE_H, 1.5))
		_bbox("glow", Vector3(sx * (GATE_W + seg / 2.0), 0.3, ARENA_Z), Vector3(seg, 0.12, 1.3))
	_bbox("wall", Vector3(0, (GATE_H + HALL_H) / 2.0, ARENA_Z), Vector3(GATE_W * 2.0, HALL_H - GATE_H, 1.2), true)
	_bbox("glow", Vector3(0, GATE_H + 0.15, ARENA_Z), Vector3(GATE_W * 2.0 + 0.9, 0.3, 1.5))
	_build_door(ARENA_Z, 1.0)
	var sg := Label3D.new()
	sg.text = "AI KING"
	sg.font_size = 200
	sg.pixel_size = 0.012
	sg.outline_size = 28
	sg.modulate = Color("ff6a6a")
	sg.position = Vector3(0, GATE_H + 2.0, ARENA_Z + 0.75)
	add_child(sg)
	var al := OmniLight3D.new()
	al.light_color = Color("ff5040")
	al.light_energy = 2.6
	al.omni_range = 34.0
	al.position = Vector3(KING_POS.x, 9.0, KING_POS.y + 8.0)
	add_child(al)

## หน้าตึก: ประตูกุญแจ + ทางวิ่งตรงไปประตูวาป (จบด่าน)
func _build_yard() -> void:
	var hz := hall_hz
	var z1 := map_zmax
	var T := 1.0
	# รั้วสองข้างทาง (ตัวชนสูง กันเดินออกนอกทาง)
	for sx in [-1.0, 1.0]:
		_bbox("wall", Vector3(sx * (YARD_W + T / 2.0), 0.6, (hz + z1) / 2.0), Vector3(T, 1.2, z1 - hz))
		_bbox("glow", Vector3(sx * (YARD_W + T / 2.0), 1.25, (hz + z1) / 2.0), Vector3(T + 0.1, 0.12, z1 - hz))
		_wall_box(_bbody, Vector3(sx * (YARD_W + T / 2.0), 0, (hz + z1) / 2.0), Vector3(T, 400.0, z1 - hz))
	_bbox("wall", Vector3(0, 0.6, z1 + T / 2.0), Vector3(YARD_W * 2.0 + T * 2.0, 1.2, T))
	_bbox("glow", Vector3(0, 1.25, z1 + T / 2.0), Vector3(YARD_W * 2.0 + T * 2.0, 0.12, T + 0.1))
	_wall_box(_bbody, Vector3(0, 0, z1 + T / 2.0), Vector3(YARD_W * 2.0 + T * 2.0, 400.0, T))
	# ลู่วิ่ง: ขอบเรืองแสง + ลูกศรชี้ไปประตูวาป + เสาไฟ
	var z0 := hz + 2.0
	var ln := evac.y - z0
	_bbox("trim", Vector3(0, 0.02, z0 + ln / 2.0), Vector3(6.4, 0.04, ln))
	for sx in [-1.0, 1.0]:
		_bbox("glow", Vector3(sx * 3.3, 0.04, z0 + ln / 2.0), Vector3(0.16, 0.06, ln))
	var z := z0 + 3.0
	while z < evac.y - 5.0:
		# ลูกศร = ขั้นสี่เหลี่ยมไล่ความกว้าง ปลายแหลมชี้ไปทาง +z
		for i in 5:
			_bbox("lamp", Vector3(0, 0.05, z + i * 0.36), Vector3(2.7 - i * 0.6, 0.03, 0.26))
		z += 6.0
	z = z0 + 6.0
	while z < evac.y - 2.0:
		for sx in [-1.0, 1.0]:
			_bbox("trim", Vector3(sx * 5.6, 2.0, z), Vector3(0.22, 4.0, 0.22), true)
			_bbox("trim", Vector3(sx * 5.1, 3.95, z), Vector3(1.2, 0.14, 0.22))
			_bbox("lamp", Vector3(sx * 4.8, 3.85, z), Vector3(0.7, 0.08, 0.3))
		z += 12.0
	for k in 3:
		var pl := OmniLight3D.new()
		pl.light_color = Color("fff0d8")
		pl.light_energy = 1.6
		pl.omni_range = 16.0
		pl.position = Vector3(0, 4.5, z0 + ln * (k + 0.5) / 3.0)
		add_child(pl)
	_build_door(hz + 0.6, -1.0)
	_build_portal()

## ประตูวาป: วงแหวนตั้ง + แผ่นพลังงานหมุนวน
func _build_portal() -> void:
	portal = Node3D.new()
	portal.position = Vector3(evac.x, 0, evac.y)
	add_child(portal)
	var col := Color("35f0c0")
	_bbox("trim", Vector3(evac.x, 0.04, evac.y), Vector3(8.0, 0.08, 2.4))
	for sx in [-1.0, 1.0]:
		_bbox("trim", Vector3(evac.x + sx * 3.9, 2.0, evac.y), Vector3(0.9, 4.0, 1.4), true)
		_bbox("glow", Vector3(evac.x + sx * 3.9, 4.05, evac.y), Vector3(1.0, 0.12, 1.5))
	Models.tor(portal, 3.0, 3.45, Vector3(0, 3.3, 0), Models.glow(col, 3.0), Vector3(PI / 2, 0, 0))
	var disc := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(6.1, 6.1)
	disc.mesh = qm
	disc.position = Vector3(0, 3.3, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, shadows_disabled;
uniform vec3 col : source_color;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);
	float s = sin(a * 3.0 + d * 9.0 - TIME * 3.5) * 0.5 + 0.5;
	float s2 = sin(a * 5.0 - d * 14.0 + TIME * 2.2) * 0.5 + 0.5;
	ALBEDO = mix(col * 0.25, col * 1.8, s * 0.7 + s2 * 0.3) + vec3(1.0 - smoothstep(0.0, 0.45, d));
	ALPHA = (1.0 - smoothstep(0.94, 1.0, d)) * 0.92;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("col", col)
	disc.material_override = sm
	portal.add_child(disc)
	var lb := Label3D.new()
	lb.text = "ประตูวาป"
	lb.font_size = 120
	lb.pixel_size = 0.01
	lb.outline_size = 22
	lb.modulate = col.lerp(Color.WHITE, 0.4)
	lb.position = Vector3(0, 7.6, 0)
	lb.rotation.y = PI
	portal.add_child(lb)
	var el := OmniLight3D.new()
	el.light_color = col
	el.light_energy = 3.0
	el.omni_range = 20.0
	el.position = Vector3(0, 3.3, -3.0)
	portal.add_child(el)

# =================== เสียงและคัทซีน ===================
func _load_sfx() -> void:
	for k in {"ding": 0, "move": 0, "door": 0, "king": 0}:
		var ap := AudioStreamPlayer.new()
		ap.stream = load("res://assets/audio/%s.wav" % {"ding": "elevator_ding", "move": "elevator_move", "door": "elevator_door", "king": "king_voice"}[k])
		add_child(ap)
		sfx[k] = ap

func play_sfx(k: String) -> void:
	(sfx[k] as AudioStreamPlayer).play()

func _wait(t: float) -> Signal:
	var tw := create_tween()
	tw.tween_interval(t)
	return tw.finished

func _begin_cutscene() -> void:
	cutscene = true
	ui_open = true
	joy = Vector2.ZERO
	touch_attack = false
	player.halt()
	hud.boss_box.visible = false
	hud.prompt_lbl.text = ""

func _end_cutscene() -> void:
	cutscene = false
	ui_open = false

## ลิฟต์ของชั้นที่ผู้เล่นอยู่: เข้าไป = เดินทาง, เดินออกพ้นแล้ว = ปิดประตู
func _update_lift(pp: Vector3) -> void:
	if tower == null or not tower.contains(pp.x, pp.z):
		return
	var f := tower.floor_of(pp.y)
	if f > tower.floors:
		return
	if lift_exit == f and tower.clear_of_lift(pp):
		lift_exit = -1
		var go: bool = q_index > f and f < tower.floors and not has_key
		tower.lift_set(f, go, go)
		play_sfx("door")
	elif tower.lifts[f]["go"] and tower.in_lift(pp):
		_ride_lift(f)

func _ride_lift(from: int) -> void:
	var to := 0 if from == tower.floors else from + 1
	_begin_cutscene()
	tower.lift_set(from, false)
	play_sfx("door")
	await _wait(0.6)
	await hud.fade_black(true, 0.5, "%s ชั้น %d" % ["▼" if to < from else "▲", to + 1])
	play_sfx("move")
	# ย้ายผู้เล่นตอนจอดำ หันหน้าออกประตูลิฟต์
	player.place(tower.lift_spot(to), tower.lift_yaw())
	for r in robots:
		if is_instance_valid(r):
			r.chase = false
			r.lose = 0.0
	await _wait(2.0)
	play_sfx("ding")
	await _wait(0.9)
	await hud.fade_black(false, 0.4)
	lift_exit = to
	tower.lift_set(to, true)
	play_sfx("door")
	await _wait(0.6)
	_end_cutscene()
	if has_key:
		hud.toast("ถึงชั้น 1 แล้ว — ออกจากตึกไปไขประตูทางออก")
	else:
		hud.toast("ชั้น %d — คุยกับ NPC เพื่อทำเควส" % (to + 1))

func king() -> Robot:
	for r in robots:
		if is_instance_valid(r) and r.kind == 4 and not r.dead:
			return r
	return null

## เจอ AI King ครั้งแรก: กล้องจับที่บอส + เสียงพากย์ + คำบรรยาย แล้วเริ่มสู้
func _boss_intro(b: Robot) -> void:
	boss_met = true
	_begin_cutscene()
	var bp := b.global_position
	var to := player.global_position - bp
	to.y = 0.0
	to = to.normalized() if to.length() > 0.5 else Vector3(0, 0, 1)
	b.rotation.y = atan2(to.x, to.z)
	b.bar_root.visible = false
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	var look := bp + Vector3(0, 6.2, 0)
	var side := Vector3(to.z, 0, -to.x) * 2.5
	cam.look_at_from_position(bp + to * 14.0 + side + Vector3(0, 2.4, 0), look)
	cam.make_current()
	var end := bp + to * 10.5 + side * 0.4 + Vector3(0, 3.0, 0)
	var ln: float = (sfx["king"] as AudioStreamPlayer).stream.get_length()
	var tw := create_tween()
	tw.tween_method(func(k: float): cam.look_at_from_position(cam.position.lerp(end, k * 0.04), look), 0.0, 1.0, ln)
	hud.subtitle("AI KING", "“ในที่สุดก็มาแล้วสินะผู้รอดชีวิต”")
	play_sfx("king")
	await _wait(ln)
	hud.subtitle("", "")
	player.cam.make_current()
	cam.queue_free()
	b.asleep = false
	b.chase = true
	b.lose = 6.0
	_end_cutscene()

# =================== พื้นที่เดินถึงได้ (กันของ/หุ่นยนต์เกิดในที่ปิดตาย) ===================
func _flood() -> void:
	var cs := 2.0
	r_nx = ceili((b0[2] - b0[0]) / cs)
	r_nz = ceili((b0[3] - b0[1]) / cs)
	reach = PackedByteArray()
	reach.resize(r_nx * r_nz)
	reach.fill(0)
	var si := clampi(floori((spawn_pos.x - b0[0]) / cs), 0, r_nx - 1)
	var sj := clampi(floori((spawn_pos.z - b0[1]) / cs), 0, r_nz - 1)
	reach[si * r_nz + sj] = 1
	var q: Array = [Vector2i(si, sj)]
	var h := 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while h < q.size():
		var c: Vector2i = q[h]
		h += 1
		var ch := gh(b0[0] + (c.x + 0.5) * cs, b0[1] + (c.y + 0.5) * cs)
		for d in dirs:
			var a: int = c.x + d.x
			var b: int = c.y + d.y
			if a < 0 or b < 0 or a >= r_nx or b >= r_nz or reach[a * r_nz + b] == 1:
				continue
			var wx: float = b0[0] + (a + 0.5) * cs
			var wz: float = b0[1] + (b + 0.5) * cs
			var sa := stair_id(wx, wz)
			var on_stair: bool = sa >= 0 and sa == stair_id(b0[0] + (c.x + 0.5) * cs, b0[1] + (c.y + 0.5) * cs)
			if not on_stair and (hit(wx, wz, 1.2) or gh(wx, wz) - ch > 1.2):
				continue
			reach[a * r_nz + b] = 1
			q.append(Vector2i(a, b))

func reachable(x: float, z: float) -> bool:
	if r_nx == 0:
		return true
	var i := floori((x - b0[0]) / 2.0)
	var j := floori((z - b0[1]) / 2.0)
	return i >= 0 and j >= 0 and i < r_nx and j < r_nz and reach[i * r_nz + j] == 1

func free_spot(r: float, avoid: Array = [], md: float = 0.0, zmax: float = INF) -> Vector2:
	var zm: float = minf(zmax, b0[3] - 8.0)
	for i in 500:
		var x := randf_range(b0[0] + 6.0, b0[2] - 6.0)
		var z := randf_range(b0[1] + 6.0, zm)
		if hit(x, z, r) or not reachable(x, z) or stair_id(x, z) >= 0:
			continue
		if tower != null and tower.contains(x, z, 3.0):
			continue
		var ok := true
		for a in avoid:
			if Vector2(x, z).distance_to(a) < md:
				ok = false
				break
		if ok:
			return Vector2(x, z)
	return Vector2(spawn_pos.x, spawn_pos.z)

func los(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# =================== NPC / เศษชิ้นส่วน / หุ่นยนต์ ===================
# =================== ตึกเควส ===================
func _place_tower() -> void:
	var c := tower_c
	var sp := Vector2(spawn_pos.x, spawn_pos.z)
	var d := sp - c
	var yaw := roundf(atan2(-d.x, -d.y) / (PI / 2.0)) * (PI / 2.0)
	tower = QuestTower.new()
	add_child(tower)
	tower.build(c, 0.0, 10.0, quests.size() - 1, yaw, TOWER_COLORS[city], 0.0)

## NPC ชั้นละ 1 คน (ด่าน AI King ยืนอยู่ในโถง) แต่ละคนให้เควสตามลำดับ
func _spawn_npcs() -> void:
	# NPC มีโมเดลของตัวเอง 6 แบบ ไม่ซ้ำกันในด่านเดียว และไม่ซ้ำกับตัวละครที่เล่น
	var pool: Array = ["civ_1", "civ_2", "civ_3", "civ_4", "civ_5", "civ_6"]
	for i in quests.size():
		var p := tower.npc_spot(i) if tower != null else Vector3(KING_SPOTS[i].x, 0, KING_SPOTS[i].y)
		var s := Models.actor(pool[(i + city) % pool.size()])
		var m := Node3D.new()
		var r: Node3D = s["root"]
		m.add_child(r)
		var mk := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.3
		dm.height = 0.6
		dm.radial_segments = 4
		dm.rings = 1
		mk.mesh = dm
		mk.material_override = Models.glow(Color("ffeb3b"), 2.0)
		mk.position = Vector3(0, 2.8, 0)
		m.add_child(mk)
		m.position = p
		add_child(m)
		npcs.append({"x": p.x, "z": p.z, "y": p.y, "floor": i, "node": m, "mk": mk, "body": r, "anim": s["anim"]})
		AnimLOD.attach(s["anim"], m, 30.0)

func add_pickup(x: float, z: float, t: int, ref_y: float = INF) -> void:
	var gy := gh(x, z) if ref_y == INF else ground_at(x, z, ref_y)
	var m := Models.pickup(t)
	m.position = Vector3(x, gy + 0.9, z)
	add_child(m)
	var fx := Models.pickup_fx(Game.MAT_COLORS[t])
	if Game.low_quality:
		for g in m.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = 32.0
		for g in fx.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = 60.0
	fx.position = Vector3(x, gy + 0.06, z)
	add_child(fx)
	pickups.append({"x": x, "z": z, "gy": gy, "t": t, "node": m, "fx": fx, "ph": randf() * TAU})

func _add_robot(kind: int, p: Vector2) -> void:
	var r := Robot.new()
	add_child(r)
	r.setup(self, kind, p)
	robots.append(r)

const RESPAWN_T := [12.0, 15.0, 18.0, 45.0]   # วินาที ตามชนิดหุ่นยนต์ (AI King ไม่เกิดใหม่)
const MAX_PICKUPS := 90

## ตาย 1 ตัว เกิดใหม่ 1 ตัว (จำนวนในด่านไม่เกินตอนเริ่ม) ห่างจากผู้เล่นอย่างน้อย 26 ม.
func _update_respawns(delta: float) -> void:
	if ui_open or cutscene or finished:
		return
	for i in range(respawns.size() - 1, -1, -1):
		var e: Array = respawns[i]
		e[1] -= delta
		if e[1] > 0.0:
			continue
		var pp := Vector2(player.global_position.x, player.global_position.z)
		var p := free_spot(3.0 if e[0] == 3 else 2.0, [pp], 26.0)
		if p.distance_to(pp) < 20.0:
			e[1] = 2.0   # หาที่ว่างไกลพอไม่ได้ รอแล้วลองใหม่
			continue
		respawns.remove_at(i)
		_add_robot(e[0], p)

func _spawn_robots() -> void:
	var avoid: Array = [Vector2(spawn_pos.x, spawn_pos.z)]
	if city < 3:
		for n in 6 + city:
			_add_robot(0, free_spot(2.0, avoid, 26.0))
		for n in 3 + city:
			_add_robot(1, free_spot(2.0, avoid, 26.0))
			_add_robot(2, free_spot(2.0, avoid, 26.0))
		var p := free_spot(3.0)
		for t in 300:
			p = free_spot(3.0)
			if p.distance_to(gate) < 40.0 and p.distance_to(Vector2(spawn_pos.x, spawn_pos.z)) > 24.0:
				break
		_add_robot(3, p)
	else:
		_add_robot(4, KING_POS)
		var k := king()
		k.asleep = true
		k.rotation.y = 0.0
		for n in 5:
			_add_robot(1 if n % 2 == 1 else 2, free_spot(2.0, avoid, 30.0))
		for n in 4:
			_add_robot(0, free_spot(2.0, avoid, 25.0))

# =================== ลูปหลัก ===================
func move_input() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	v += Vector2(joy.x, joy.y)
	return v.limit_length(1.0)

func _process(delta: float) -> void:
	# การล็อกเมาส์ที่ค้างอยู่ในเบราว์เซอร์อาจมาถึงหลังเปิดหน้าต่างแล้ว: ปล่อยอีกครั้ง
	if cur_dialog != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player == null:
		return
	tick += delta
	atk_cd -= delta
	_update_respawns(delta)
	var pp := player.global_position
	# ไฟฉาย
	player.flash.light_energy = 3.4 if flash_on else 0.0
	# เงาตามผู้เล่น (ดวงอาทิตย์ไม่ต้องขยับ เพราะเป็นแสงขนาน)
	for pk in pickups:
		var n: Node3D = pk["node"]
		n.rotation.y += delta * 2.0
		n.position.y = pk["gy"] + 0.9 + sin(tick * 2.5 + pk["ph"]) * 0.15
	var tg = target()
	for i in npcs.size():
		var nd: Dictionary = npcs[i]
		var mk: MeshInstance3D = nd["mk"]
		mk.rotation.y += delta * 2.0
		mk.position.y = 2.8 + sin(tick * 2.5) * 0.15
		var active: bool = i == q_index
		(mk.material_override as StandardMaterial3D).emission = Color("76ff03") if active else Color("777777")
		var node: Node3D = nd["node"]
		node.rotation.y = atan2(pp.x - nd["x"], pp.z - nd["z"])
		# NPC ที่มีเควสโบกมือเรียกเมื่อผู้เล่นเข้าใกล้
		var ap: AnimationPlayer = nd["anim"]
		var want := "Wave" if active and absf(pp.y - nd["y"]) < 2.5 and Vector2(pp.x - nd["x"], pp.z - nd["z"]).length() < 14.0 else "Idle"
		if ap != null and ap.current_animation != want:
			ap.play(want, 0.3)
	if tg != null and tower != null and tower.contains(tg[0], tg[1]):
		# เป้าหมายอยู่ในตึก: ลำแสงพุ่งจากดาดฟ้า (ซ่อนตอนอยู่ในตึกแล้ว)
		beam.visible = not tower.contains(pp.x, pp.z)
		beam.position = Vector3(tower.cx, tower.roof_y() + 45.0, tower.cz)
	elif tg != null:
		# ซ่อนตอนใกล้เป้าหมาย ตอนคัทซีน และตอนสู้ AI King (ไม่ให้บังตัวบอส)
		beam.visible = not cutscene and not (city == 3 and door_open) and Vector2(tg[0] - pp.x, tg[1] - pp.z).length() > 8.0
		beam.position = Vector3(tg[0], gh(tg[0], tg[1]) + 45.0, tg[1])
	else:
		beam.visible = false
	# ประตูกำลังเปิด
	if door_open and door_t < 1.0:
		door_t = minf(1.0, door_t + delta / 1.6)
		var e := door_t * door_t * (3.0 - 2.0 * door_t)
		door.position.y = door_y0 - e * (door_h + 1.5)
	_update_effects(delta)
	if ui_open:
		return
	_update_lift(pp)
	if cutscene:
		return
	# วิ่งเข้าประตูวาป
	if door_open and city < 3 and not finished and absf(pp.x - evac.x) < 3.4 and pp.z > evac.y - 1.0:
		_stage_clear()
		return
	# เข้าห้องบอสครั้งแรก (หรือยิงบอสจากหน้าประตู)
	if city == 3 and door_open and not boss_met:
		var kb := king()
		if kb != null and (pp.z < ARENA_Z - 3.0 or kb.chase):
			_boss_intro(kb)
			return
	# หลอดบอส
	var boss: Robot = null
	for r in robots:
		if is_instance_valid(r) and r.kind >= 3 and not r.asleep and absf(r.global_position.y - pp.y) < 3.5 and (r.chase or Vector2(r.global_position.x - pp.x, r.global_position.z - pp.z).length() < 30.0):
			boss = r
			break
	hud.boss_box.visible = boss != null
	if boss != null:
		hud.boss_name.text = ("AI KING" if boss.kind == 4 else "BOSS AI") + (" · เกราะเปิดอยู่" if boss.kind == 4 and shield else "")
		hud.boss_bar.max_value = boss.mx
		hud.boss_bar.value = maxf(0.0, boss.hp)
	hud_t -= delta
	if hud_t <= 0.0:
		hud_t = 0.1
		_update_prompt()
		hud.refresh()
		_update_quest_hud()

func _update_quest_hud() -> void:
	var L := quests.size()
	var t := "[%s]\n" % Game.CITY_NAMES[city]
	for i in L:
		t += ("✓" if i < q_index else ("▶" if i == q_index else "○")) + (" ชั้น %d · เควส %d\n" % [i + 1, i + 1] if city < 3 else " เควส %d\n" % (i + 1))
	if city < 3:
		t += "✓ มีกุญแจแล้ว" if has_key else "ยังไม่มีกุญแจ"
	else:
		t += "✓ ประตูห้องบอสเปิดแล้ว" if door_open else "ประตูห้องบอสล็อกอยู่"
	hud.quest_lbl.text = t
	var tg = target()
	if tg != null:
		var pp := player.global_position
		var d := Vector2(tg[0], tg[1]).distance_to(Vector2(pp.x, pp.z))
		if tower != null and tower.contains(pp.x, pp.z) and tower.contains(tg[0], tg[1]):
			hud.obj.text = "เป้าหมาย: %s (คุณอยู่ชั้น %d)" % [tg[2], mini(tower.floor_of(pp.y), tower.floors) + 1]
		else:
			hud.obj.text = "เป้าหมาย: %s — %d ม." % [tg[2], int(d)]
	else:
		hud.obj.text = ""

func target():
	var L := quests.size()
	var pp := player.global_position
	if tower != null:
		# อยู่คนละชั้นกับเป้าหมาย: ชี้ไปที่ลิฟต์
		var pf := mini(tower.floor_of(pp.y), tower.floors) if tower.contains(pp.x, pp.z) else 0
		var want := q_index if q_index < L else 0
		if pf != want:
			var ls := tower.lift_spot(pf)
			return [ls.x, ls.z, "เข้าลิฟต์ไปชั้น %d" % (want + 1)]
	if q_index < L:
		var n: Dictionary = npcs[q_index]
		return [n["x"], n["z"], "NPC ตึกเควส ชั้น %d" % (n["floor"] + 1) if city < 3 else "NPC เควส %d" % (q_index + 1)]
	if city == 3:
		var b := king()
		if b == null:
			return null
		return [b.global_position.x, b.global_position.z, "AI King"]
	if door_open:
		return [evac.x, evac.y, "ประตูวาป"]
	return [gate.x, gate.y, "ประตูทางออก (E)"]

func _nearest_interactable() -> Array:
	var pp := Vector2(player.global_position.x, player.global_position.z)
	var best: Array = []
	var bd := 99.0
	var py := player.global_position.y
	for n in npcs:
		var d := pp.distance_to(Vector2(n["x"], n["z"]))
		if d < 3.5 and absf(py - n["y"]) < 2.2 and d - 1.5 < bd:
			bd = d - 1.5   # ให้คุยกับ NPC ก่อนเก็บของที่วางอยู่ใกล้ ๆ
			best = ["npc", n]
	for pk in pickups:
		var d := pp.distance_to(Vector2(pk["x"], pk["z"]))
		if d < 3.0 and absf(py - pk["gy"]) < 2.5 and d < bd:
			bd = d
			best = ["pick", pk]
	if gate_z != INF and not door_open:
		var d := pp.distance_to(gate)
		# มีกุญแจแล้ว: ประตูมาก่อนของที่ตกอยู่ใกล้ ๆ
		if d < 6.5 and (has_key or d < bd):
			best = ["gate", null]
	return best

func _update_prompt() -> void:
	var it := _nearest_interactable()
	var t := ""
	if it.size() > 0:
		match it[0]:
			"npc":
				t = "คุยกับ NPC (รับเควส)"
			"pick":
				t = "เก็บ " + Game.MAT_NAMES[it[1]["t"]]
			"gate":
				t = ("ไขประตูด้วยกุญแจ" if player.holding_key else "หยิบกุญแจมาไขประตู") if has_key else "ประตูล็อก — ต้องมีกุญแจ"
	hud.prompt_lbl.text = ("[ปุ่ม E] " if Game.is_touch else "กด E · ") + t if t != "" else ""

# =================== การกดปุ่ม ===================
func _unhandled_input(event: InputEvent) -> void:
	if cutscene:
		return
	if event.is_action_pressed("pause"):
		if ui_open:
			close_dialog()
		else:
			open_pause()
		return
	if event.is_action_pressed("inventory"):
		if cur_dialog_kind == "inv":
			close_dialog()
		elif not ui_open:
			open_inventory()
		return
	if event.is_action_pressed("equipment"):
		if cur_dialog_kind == "equip":
			close_dialog()
		elif not ui_open:
			open_equipment()
		return
	if event.is_action_pressed("map"):
		if cur_dialog_kind == "map":
			close_dialog()
		elif not ui_open:
			open_map()
		return
	if ui_open:
		return
	if event is InputEventMouseButton and event.pressed and not Game.is_touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("use_item"):
		use_item()
	elif event.is_action_pressed("use_emp"):
		use_accessory("emp")
	elif event.is_action_pressed("use_med"):
		use_accessory("med")
	elif event.is_action_pressed("use_armor"):
		use_accessory("armor")
	elif event.is_action_pressed("take_key"):
		take_key()
	elif event.is_action_pressed("grenade"):
		use_grenade()
	elif event.is_action_pressed("skill"):
		skills.use()
	elif event.is_action_pressed("flashlight"):
		toggle_flash()
	elif event.is_action_pressed("admin_refill"):
		admin_refill()
	else:
		for i in 6:
			if event.is_action_pressed("weapon_%d" % (i + 1)):
				select_weapon(i)

func select_weapon(i: int) -> void:
	if Game.weapons[i]:
		Game.cur_weapon = i
		player.set_weapon(i)
	else:
		hud.toast("ยังไม่มีอาวุธนี้ — สร้างใน Inventory (Tab)")

## หยิบกุญแจจากช่องมาถือ / เก็บกลับ (ปุ่ม 7 หรือแตะช่องกุญแจ)
func take_key() -> void:
	if ui_open:
		return
	if not has_key or door_open:
		hud.toast("ยังไม่มีกุญแจ — ทำเควสให้ครบทุกชั้น" if not has_key else "ใช้กุญแจไปแล้ว")
	elif player.holding_key:
		player.set_weapon(Game.cur_weapon)
		hud.toast("เก็บกุญแจ")
	else:
		player.hold_key()
		hud.toast("ถือกุญแจแล้ว — ไปที่ประตูทางออก กด E หรือคลิกซ้ายเพื่อไข")
	hud.refresh()

## ไขประตูทางออก (ถ้ายังไม่ได้ถือกุญแจ จะหยิบขึ้นมาให้ก่อน)
func unlock_exit() -> void:
	if not player.holding_key:
		player.hold_key()
	cutscene = true
	atk_cd = 0.6
	player.on_unlock()
	await _wait(0.55)
	cutscene = false
	_open_door()
	player.set_weapon(Game.cur_weapon)
	hud.set_key(false)
	b0[3] = evac.y + 10.0
	hud.toast("ประตูเปิดแล้ว! วิ่งตามทางไปที่ประตูวาป")

func toggle_flash() -> void:
	flash_on = not flash_on
	hud.toast("เปิดไฟฉาย" if flash_on else "ปิดไฟฉาย")

func admin_refill() -> void:
	if Game.admin:
		Game.admin_kit()
		player.set_weapon(Game.cur_weapon)
		hud.toast("แอดมิน: เติมของและพลังชีวิตครบทุกอย่างแล้ว")

func interact() -> void:
	if ui_open or cutscene:
		return
	var it := _nearest_interactable()
	if it.is_empty():
		hud.toast("ไม่มีสิ่งให้โต้ตอบใกล้ตัว")
		return
	match it[0]:
		"pick":
			var pk: Dictionary = it[1]
			(pk["node"] as Node).queue_free()
			(pk["fx"] as Node).queue_free()
			pickups.erase(pk)
			Game.mats[pk["t"]] += 1
			hud.toast("เก็บ " + Game.MAT_NAMES[pk["t"]])
		"gate":
			if not has_key:
				hud.toast("ประตูถูก AI ล็อกไว้ — ต้องมีกุญแจ (ทำเควสให้ครบ)")
			else:
				unlock_exit()
		"npc":
			var L := quests.size()
			var idx := npcs.find(it[1])
			if q_index >= L:
				hud.toast("ภารกิจที่นี่เสร็จแล้ว")
			elif idx != q_index:
				if idx < q_index:
					hud.toast("ทำเควสนี้แล้ว — " + ("ลิฟต์เปิดแล้ว ไปชั้นถัดไปได้เลย" if city < 3 else "ไปหา NPC เควส %d" % (q_index + 1)))
				else:
					hud.toast("ต้องทำเควส %d ก่อน" % (q_index + 1))
			else:
				open_quest()

# =================== การต่อสู้ ===================
func try_attack() -> void:
	if ui_open or cutscene or atk_cd > 0.0:
		return
	if player.holding_key and not door_open and Vector2(player.global_position.x, player.global_position.z).distance_to(gate) < 6.5:
		unlock_exit()
		return
	var w := Game.cur_weapon
	atk_cd = 0.9 if w == 5 else 0.45
	player.swing = 1.0
	player.on_attack()
	var f := player.forward()
	var pp := player.global_position
	if w == 2 or w == 4:
		if Game.ammo < 1:
			hud.toast("หมดกระสุน — สร้างเพิ่มใน Inventory (Tab)")
			return
		Game.ammo -= 1
		var hits: Array = []
		for r in robots:
			if not is_instance_valid(r) or r.dead:
				continue
			var d: Vector3 = r.global_position - pp
			var t: float = d.x * f.x + d.z * f.z
			var perp := absf(d.x * f.z - d.z * f.x)
			if t > 0.0 and t < (60.0 if w == 4 else 45.0) and perp < 0.9 * r.sc + 0.5:
				if los(pp + Vector3(0, 1.3, 0), r.global_position + Vector3(0, 1.3 * r.sc, 0)):
					hits.append([t, r])
		hits.sort_custom(func(a, b): return a[0] < b[0])
		var n := 3 if w == 4 else 1
		var end_t := 30.0
		if hits.size() > 0:
			end_t = hits[mini(n, hits.size()) - 1][0]
		_beam_fx(pp + Vector3(0, 1.3, 0) + f * 0.6, pp + Vector3(0, 1.3, 0) + f * end_t, Game.WEAPON_COLORS[w], 0.07 if w == 2 else 0.11)
		for i in mini(n, hits.size()):
			hits[i][1].take_damage(42.0 if w == 4 else 28.0)
		return
	var R: float = [2.6, 3.2, 0.0, 3.6, 0.0, 4.5][w]
	var D: float = [8.0, 22.0, 0.0, 45.0, 0.0, 80.0][w]
	_slash_fx(pp + Vector3(0, 1.2, 0) + f * 1.5, Game.WEAPON_COLORS[w])
	for r in robots.duplicate():
		if not is_instance_valid(r) or r.dead:
			continue
		var d: Vector3 = r.global_position - pp
		d.y = 0.0
		var dist: float = d.length()
		if dist < R + r.sc * 0.6 and (dist < 0.5 or d.normalized().dot(f) > 0.3):
			r.take_damage(D)

func use_grenade() -> void:
	if Game.gren < 1:
		hud.toast("ไม่มีระเบิดพลาสมา — สร้างใน Inventory (Tab)")
		return
	Game.gren -= 1
	var f := player.forward()
	var pp := player.global_position
	var d := 14.0
	for s in range(2, 15):
		if hit(pp.x + f.x * s, pp.z + f.z * s, 0.3):
			d = maxf(2.0, s - 1.0)
			break
	var gx := pp.x + f.x * d
	var gz := pp.z + f.z * d
	_explosion(Vector3(gx, gh(gx, gz) + 1.2, gz), Color("e040fb"), 10.0)
	for r in robots.duplicate():
		if is_instance_valid(r) and not r.dead:
			var dd := Vector2(r.global_position.x - gx, r.global_position.z - gz).length()
			if dd < 10.0:
				r.take_damage(round(120.0 * (1.0 - dd / 12.0)))
	hud.toast("ระเบิดพลาสมา!")

func use_item() -> void:
	var pp := player.global_position
	var near := false
	for r in robots:
		if is_instance_valid(r) and r.global_position.distance_to(pp) < 16.0:
			near = true
			break
	if Game.emp > 0 and near:
		use_emp()
	elif Game.med > 0 and Game.hp < 100.0:
		use_med()
	else:
		hud.toast("ไม่มีไอเทมที่ใช้ได้ตอนนี้")

func use_emp() -> void:
	if Game.emp < 1:
		hud.toast("ไม่มีระเบิด EMP — สร้างได้ในหน้าของ")
		return
	var pp := player.global_position
	Game.emp -= 1
	for r in robots:
		if is_instance_valid(r) and r.global_position.distance_to(pp) < 16.0:
			r.stun_for(3.0 if r.kind > 2 else 6.0)
	_explosion(pp + Vector3(0, 1, 0), Color("40c4ff"), 16.0)
	hud.toast("EMP! หุ่นยนต์รอบตัวหยุดทำงานชั่วคราว")

func use_med() -> void:
	if Game.med < 1:
		hud.toast("ไม่มีชุดปฐมพยาบาล — ทำเควสเพื่อรับเพิ่ม")
	elif Game.hp >= 100.0:
		hud.toast("HP เต็มอยู่แล้ว")
	else:
		Game.med -= 1
		Game.hp = minf(100.0, Game.hp + 40.0)
		hud.toast("ฟื้นฟู HP +40")

## สร้างเกราะนาโนจากวัสดุแล้วสวมทันที
func wear_armor() -> void:
	if Game.armor >= 100.0:
		hud.toast("เกราะเต็มอยู่แล้ว")
	elif not Game.can_craft(Equip.ARMOR_RECIPE):
		hud.toast("วัสดุไม่พอ — เกราะใช้ วงจร 1 · โลหะผสม 2 · น้ำยาหล่อเย็น 2")
	else:
		Game.craft(Equip.ARMOR_RECIPE)
		hud.toast("สวมเกราะนาโน +60")

## ปุ่มอุปกรณ์เสริม (บน HUD และในหน้าอุปกรณ์)
func use_accessory(kind: String) -> void:
	if ui_open or cutscene or finished:
		return
	match kind:
		"emp":
			use_emp()
		"med":
			use_med()
		"gren":
			use_grenade()
		"light":
			toggle_flash()
		"armor":
			wear_armor()
	hud.refresh()

func hurt_player(d: float) -> void:
	if finished:
		return
	if skills != null and skills.invuln > 0.0:
		return
	if Game.armor > 0.0:
		var a := minf(Game.armor, d * 0.7)
		Game.armor -= a
		d -= a
	if d > 0.5:
		dmg_text(player.global_position + Vector3(0, 2.2, 0), "-%d" % int(round(d)), 5)
	Game.hp -= d
	hud.flash_hurt()
	if d > 0.5:
		player.on_hurt()
	if Game.hp <= 0.0:
		Game.hp = 0.0
		player.on_dead()
		Game.run["dead"] += 1
		var vb := _dialog("ถูกหุ่นยนต์จับได้!", "dead")
		vb.add_child(UI.label("ลองใหม่อีกครั้ง ใช้ EMP หลบหลังตึก หรือสร้างอาวุธให้แข็งแกร่งขึ้น"))
		vb.add_child(UI.button("เริ่มเมืองนี้ใหม่", func(): main.start_level(city)))
		vb.add_child(UI.button("กลับหน้าเลือกด่าน", func(): main.show_select()))

func on_robot_died(r: Robot) -> void:
	robots.erase(r)
	var p := r.global_position
	_debris(p, r.sc)
	Game.xp += 100 if r.kind > 2 else 20
	if r.kind < 4:
		respawns.append([r.kind, RESPAWN_T[r.kind]])
	# ของบนพื้นเยอะแล้วไม่ดรอปเพิ่ม (หุ่นเกิดใหม่เรื่อย ๆ เกมจะช้า)
	if pickups.size() >= MAX_PICKUPS:
		pass
	elif r.kind > 2:
		var types := [4, 3, 5, 6, 8]
		for i in types.size():
			add_pickup(p.x + (i - 2) * 1.4, p.z + (i % 2) * 1.2, types[i], p.y)
	else:
		add_pickup(p.x, p.z, randi() % 9, p.y)
		if randf() < 0.6:
			add_pickup(p.x + 1.0, p.z + 0.8, randi() % 9, p.y)
	if Game.weapons[2] or Game.weapons[4]:
		Game.ammo += 3
	hud.toast("ทำลายหุ่นยนต์แล้ว")
	Game.persist()
	if r.kind == 4:
		finished = true
		Game.save["u"] = maxi(int(Game.save["u"]), 3)
		Game.save["won"] = true
		Game.record_stars(3, Game.stars())
		var vb := _dialog("ชนะ AI King!", "win")
		vb.add_child(UI.label("คุณใช้ความรู้ Sequence, Decision และ Loop เปิดประตูและทำลาย AI King ได้สำเร็จ มนุษย์หลุดพ้นจากโลกที่ถูก AI ครอบครองแล้ว"))
		vb.add_child(UI.label(_star_text(Game.stars()), 30, Color("ffc61a")))
		vb.add_child(UI.button("กลับหน้าเลือกด่าน", func(): main.show_select()))

func _star_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

func _stage_clear() -> void:
	finished = true
	var sr := Game.stars()
	Game.save["u"] = maxi(int(Game.save["u"]), city + 1)
	Game.record_stars(city, sr)
	var vb := _dialog("ผ่านด่าน %s!" % Game.CITY_NAMES[city], "clear")
	vb.add_child(UI.label(_star_text(sr), 34, Color("ffc61a")))
	vb.add_child(UI.label("หนีออกจากตึกได้สำเร็จ · EXP %d" % Game.xp))
	vb.add_child(UI.label("ดาว: ผ่านด่าน · ตอบผิดไม่เกิน 8 ครั้ง · ไม่ถูกจับเลย", 14, Color(1, 1, 1, 0.7)))
	var nxt := city + 1
	vb.add_child(UI.gold_button(("ไปเมืองถัดไป: " + Game.CITY_NAMES[nxt]) if nxt < 3 else "เผชิญหน้า AI King ▶", func(): main.start_level(nxt), 20))
	vb.add_child(UI.button("กลับหน้าเลือกด่าน", func(): main.show_select()))

# =================== เอฟเฟกต์ ===================
func dmg_text(pos: Vector3, txt: String, tier: int) -> void:
	var l := Label3D.new()
	l.text = txt
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.9)
	var sizes := [34, 42, 52, 64, 30, 42]
	var colors := [Color.WHITE, Color("ffd54f"), Color("ff9a2e"), Color("ff3d3d"), Color("7fe6ff"), Color("ff5a5a")]
	l.font_size = sizes[tier]
	l.modulate = colors[tier]
	l.position = pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	l.render_priority = 10
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.6, 0.95)
	tw.tween_property(l, "modulate:a", 0.0, 0.95).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(l.queue_free)

func _beam_fx(a: Vector3, b: Vector3, c: Color, w: float) -> void:
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	var ln := a.distance_to(b)
	bx.size = Vector3(w, w, ln)
	m.mesh = bx
	m.material_override = Models.fx_mat(c, 0.95)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = (a + b) / 2.0
	if ln > 0.01:
		m.look_at(b, Vector3.UP)
	effects.append({"n": m, "t": 0.12, "life": 0.12, "kind": "fade"})

func _slash_fx(p: Vector3, c: Color) -> void:
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(2.4, 0.25, 0.05)
	m.mesh = bx
	m.material_override = Models.fx_mat(c, 0.9)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = p
	m.rotation = Vector3(0, player.yaw, randf_range(-0.7, 0.7))
	effects.append({"n": m, "t": 0.16, "life": 0.16, "kind": "fade"})

func _explosion(p: Vector3, c: Color, size: float) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	m.mesh = sm
	m.material_override = Models.fx_mat(c, 0.7)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = p
	effects.append({"n": m, "t": 0.45, "life": 0.45, "kind": "boom", "sz": size})
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 6.0
	l.omni_range = size * 2.0
	add_child(l)
	l.global_position = p
	effects.append({"n": l, "t": 0.3, "life": 0.3, "kind": "light"})

func _debris(p: Vector3, s: float) -> void:
	var dm := Models.mat(Color("2b3038"), 0.8, 0.4)
	var em := Models.glow(Color("ff4a20"), 2.6)
	var n := mini(18, 9 + roundi(s * 4.0))
	for i in n:
		var m := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.16, 0.1, 0.22) * s * randf_range(0.7, 1.3)
		m.mesh = bx
		m.material_override = em if i % 4 == 0 else dm
		add_child(m)
		m.global_position = p + Vector3(randf_range(-.3, .3), randf_range(0.5, 1.5) * s, randf_range(-.3, .3))
		var a := randf() * TAU
		var sp := randf_range(2.0, 6.0) * (1.0 + s * 0.12)
		effects.append({"n": m, "t": 0.0, "life": randf_range(1.6, 2.6), "kind": "debris", "gy": p.y + 0.5, "v": Vector3(cos(a) * sp, randf_range(3, 8), sin(a) * sp), "rv": Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))})
	_explosion(p + Vector3(0, 1.2 * s, 0), Color("ff9a3a"), 2.5 + s * 1.2)

func _update_effects(delta: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[i]
		var n: Node3D = e["n"]
		match e["kind"]:
			"fade":
				e["t"] -= delta
				var mt := (n as MeshInstance3D).material_override as StandardMaterial3D
				mt.albedo_color.a = maxf(0.0, e["t"] / e["life"]) * 0.95
			"boom":
				e["t"] -= delta
				var k: float = 1.0 - e["t"] / e["life"]
				n.scale = Vector3.ONE * (1.0 + k * e["sz"])
				var mt2 := (n as MeshInstance3D).material_override as StandardMaterial3D
				mt2.albedo_color.a = maxf(0.0, e["t"] / e["life"]) * 0.7
			"light":
				e["t"] -= delta
				(n as OmniLight3D).light_energy = maxf(0.0, e["t"] / e["life"]) * 6.0
			"debris":
				e["t"] += delta
				var v: Vector3 = e["v"]
				v.y -= 18.0 * delta
				n.position += v * delta
				var g := ground_at(n.position.x, n.position.z, e["gy"]) + 0.05
				if n.position.y < g:
					n.position.y = g
					v.y *= -0.35
					v.x *= 0.6
					v.z *= 0.6
					var rv0: Vector3 = e["rv"]
					e["rv"] = rv0 * 0.6
				e["v"] = v
				var rv: Vector3 = e["rv"]
				n.rotation += rv * delta
				if e["t"] > e["life"] * 0.7:
					n.scale *= 0.93
				if e["t"] > e["life"]:
					e["t"] = -1.0
		var done: bool = (e["kind"] != "debris" and e["t"] <= 0.0) or (e["kind"] == "debris" and e["t"] < 0.0)
		if done:
			n.queue_free()
			effects.remove_at(i)

# =================== หน้าต่าง (เควส คลัง แผนที่ พัก) ===================
func _dialog(title: String, kind: String, width: float = 640.0) -> VBoxContainer:
	# ปิดหน้าต่างเก่าโดยไม่ล็อกเมาส์: บนเว็บการล็อกมาช้ากว่าคำสั่งปล่อย เมาส์จะหายในหน้าต่างใหม่
	if cur_dialog != null:
		UI.close_dialog(cur_dialog)
	ui_open = true
	cur_dialog_kind = kind
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	joy = Vector2.ZERO
	touch_attack = false
	cur_dialog = UI.dialog(hud.root, title, width)
	return cur_dialog

func close_dialog() -> void:
	if cur_dialog != null:
		UI.close_dialog(cur_dialog)
	cur_dialog = null
	cur_dialog_kind = ""
	ui_open = false
	if not Game.is_touch and not finished:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func open_pause() -> void:
	if ui_open:
		return
	var vb := _dialog("พักเกม", "pause", 420.0)
	vb.add_child(UI.button("▶ เล่นต่อ", close_dialog))
	vb.add_child(UI.button("Inventory / สร้างอาวุธ", func(): open_inventory()))
	vb.add_child(UI.button("ตั้งค่า", func(): UI.settings_dialog(hud.root)))
	vb.add_child(UI.button("กลับหน้าเลือกด่าน", func(): main.show_select()))

func open_inventory() -> void:
	var vb := _dialog("Inventory และโต๊ะสร้างอาวุธ", "inv", 700.0)
	var ms: Array = []
	for i in 9:
		ms.append("%s: %d" % [Game.MAT_NAMES[i], Game.mats[i]])
	vb.add_child(UI.label(" · ".join(PackedStringArray(ms)), 15))
	var ws: Array = []
	for i in 6:
		if Game.weapons[i]:
			ws.append(Game.WEAPON_NAMES[i])
	vb.add_child(UI.label("อาวุธ: %s\nEMP %d · ระเบิดพลาสมา %d · เกราะนาโน %d · ชุดปฐมพยาบาล %d · กระสุน %d · EXP %d" % [", ".join(PackedStringArray(ws)), Game.emp, Game.gren, int(Game.armor), Game.med, Game.ammo, Game.xp], 15))
	if has_key and not door_open:
		vb.add_child(UI.label("กุญแจ: กุญแจทางออก %s" % Game.CITY_NAMES[city], 15, Color("ffd54f")))
	vb.add_child(UI.label("สร้างอาวุธ / ไอเทม", 20, UI.CYAN))
	for i in Game.RECIPES.size():
		var r: Array = Game.RECIPES[i]
		var need: Array = []
		for j in 9:
			if r[1][j] > 0:
				need.append("%s ×%d" % [Game.MAT_NAMES[j], r[1][j]])
		var cb := func():
			Game.craft(i)
			player.set_weapon(Game.cur_weapon)
			hud.toast("สร้าง %s สำเร็จ" % r[0])
			open_inventory()
		var b := UI.button("%s  —  %s" % [r[0], ", ".join(PackedStringArray(need))], cb, 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not Game.can_craft(i)
		vb.add_child(b)
	vb.add_child(UI.button("ปิด (Tab)", close_dialog))

## หน้าอุปกรณ์ที่สวมใส่อยู่
func open_equipment() -> void:
	if ui_open and cur_dialog_kind != "equip":
		return
	var vb := _dialog("EQUIPMENT · อุปกรณ์ที่สวมใส่", "equip", 860.0)
	Equip.fill(vb, self)
	vb.add_child(UI.button("ปิด" if Game.is_touch else "ปิด (C)", close_dialog))

func open_map() -> void:
	if ui_open and cur_dialog_kind != "map":
		return
	var vb := _dialog("แผนที่ — %s" % Game.CITY_NAMES[city], "map", 560.0)
	var mm := HUD.MiniMap.new()
	mm.level = self
	mm.big = true
	mm.custom_minimum_size = Vector2(500, 500)
	vb.add_child(mm)
	vb.add_child(UI.label("สี่เหลี่ยมสี = ตึกเควส · เหลือง = NPC · แดง = หุ่นยนต์ · เขียว = เป้าหมาย · สีขาว = คุณ · จุดสี = เศษชิ้นส่วน", 13))
	vb.add_child(UI.button("ปิด (M)", close_dialog))

# =================== เควส (เลือกโค้ดที่ถูกใส่ลงช่องว่าง) ===================
func _fmt(v) -> String:
	if v is float:
		if is_equal_approx(v, roundf(v)) and absf(v) < 1e9:
			return str(int(roundf(v)))
		return str(v)
	if v is String:
		return "\"" + v.replace("\n", "\\n") + "\""
	if v is Array:
		var parts: Array = []
		for x in v:
			parts.append(_fmt(x))
		return "[" + ", ".join(PackedStringArray(parts)) + "]"
	return str(v)

func open_quest() -> void:
	var q: Dictionary = quests[q_index]
	var opts: Array = [q["sol"]]
	opts.append_array(q["wrong"])
	opts.shuffle()
	# จำจำนวนครั้งที่ตอบผิดของเควสนี้ไว้คิด EXP
	var wr := 0
	if qs.get("idx", -1) == q_index and not qs.get("done", false):
		wr = int(qs["wr"])
	qs = {"idx": q_index, "q": q, "opts": opts, "wr": wr, "done": false, "pick": ""}
	_draw_quest()

func _draw_quest() -> void:
	var q: Dictionary = qs["q"]
	var vb := _dialog("เควส %d/%d" % [q_index + 1, quests.size()], "quest", 700.0)
	vb.add_child(UI.label(q["q"], 20))
	# คำถามเติมโค้ดมี "c" ส่วนคำถามความรู้มีแค่ตัวเลือก
	if q.has("c"):
		var slot: String = qs["pick"] if qs["pick"] != "" else "  ?  "
		vb.add_child(UI.code_box(String(q["c"]).replace("___", "[" + slot + "]")))
	if qs["done"]:
		vb.add_child(UI.label("✓ ถูกต้อง! " + String(q.get("e", "คำตอบ: " + String(q["sol"]))), 18, Color("9dff9d")))
		vb.add_child(UI.gold_button("ต่อไป ▶", _quest_next, 20))
		return
	vb.add_child(UI.label("เลือกโค้ดที่ถูกต้องใส่ลงในช่อง [ ? ]" if q.has("c") else "เลือกคำตอบที่ถูกต้อง", 14, Color(1, 1, 1, 0.75)))
	var opts: Array = qs["opts"]
	for i in opts.size():
		var b := UI.button("%s.  %s" % [["ก", "ข", "ค", "ง"][i], opts[i]], func(): _pick_answer(i), 17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if q.has("c"):
			b.add_theme_font_override("font", Game.mono_font())
		vb.add_child(b)
	vb.add_child(UI.button("ปิด", close_dialog))

func _pick_answer(i: int) -> void:
	var q: Dictionary = qs["q"]
	var a: String = qs["opts"][i]
	if a == q["sol"]:
		qs["done"] = true
		qs["pick"] = a
		_draw_quest()
		return
	# ตอบผิด: เด้งออก และเปลี่ยนเป็นคำถามใหม่ (ข้อเดิมไปต่อท้ายคลัง จะวนกลับมาเมื่อข้ออื่นหมด)
	qs["wr"] += 1
	if not reserve.is_empty():
		quests[q_index] = reserve.pop_front()
		reserve.append(q)
	close_dialog()
	hud.toast("✗ ตอบผิด! เปลี่ยนคำถามแล้ว — %s E คุยกับ NPC เพื่อตอบข้อใหม่" % ("แตะปุ่ม" if Game.is_touch else "กด"))

func _quest_next() -> void:
	Game.run["wr"] += int(qs["wr"])
	var gain := maxi(15, 50 - int(qs["wr"]) * 4)
	Game.xp += gain
	Game.mats[randi() % 9] += 1
	Game.med += 1
	q_index += 1
	Game.persist()
	close_dialog()
	hud.toast("+%d EXP +วัสดุ +ชุดปฐมพยาบาล" % gain)
	if tower != null:
		# ตอบถูก: ลิฟต์ชั้นนี้เปิด (ชั้นบนสุดพาลงชั้น 1)
		var f := q_index - 1
		tower.lift_set(f, true, true)
		play_sfx("door")
		if q_index < quests.size():
			hud.toast("ลิฟต์เปิดแล้ว! เข้าลิฟต์ไปชั้น %d · +%d EXP" % [q_index + 1, gain])
	if q_index >= quests.size():
		if city == 3:
			shield = false
			_open_door()
			_flood()
			hud.toast("ประตูห้องบอสเปิดแล้ว! เข้าไปสู้กับ AI King")
		else:
			has_key = true
			hud.set_key(true)
			var vb := _dialog("ได้รับกุญแจ %s" % Game.CITY_NAMES[city], "key", 520.0)
			vb.add_child(UI.label("ทำเควสครบทุกชั้นแล้ว! กุญแจอยู่ในช่องเก็บของด้านล่าง เข้าลิฟต์ลงไปชั้น 1 ออกจากตึกไปที่ประตูทางออก กด 7 เพื่อหยิบกุญแจมาถือ แล้วกด E ไขประตู จากนั้นวิ่งไปที่ประตูวาป"))
			vb.add_child(UI.button("ไปต่อ", close_dialog))
