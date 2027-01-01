class_name QuestTower
extends Node3D
## ตึกเควส: ตึกหลายชั้นที่สร้างจากโค้ด แต่ละชั้นมี NPC ให้เควส 1 ข้อ
## ขึ้นลงด้วยลิฟต์: ทำเควสชั้นนั้นถูก ลิฟต์จึงเปิดให้ไปชั้นถัดไป (Level เป็นคนสั่งเปิด/ปิด)
## พิกัดภายใน: ประตูอยู่ด้าน -z, ลิฟต์อยู่ผนัง +x, ตัวตึกกว้าง 2*half x 2*half, พื้นชั้น j สูง j*FH
## ชั้นภายในนับจาก 0 (ป้ายที่ผู้เล่นเห็น = j + 1)

const FH := 4.5          # ความสูงต่อชั้น
const SLAB := 0.4        # ความหนาพื้น
const WT := 0.5          # ความหนาผนัง
const DOOR_W := 2.2      # ครึ่งความกว้างประตู
const DOOR_H := 3.4
const LIFT_X := 6.7      # หน้าลิฟต์ (แกน x ภายใน)
const LIFT_W := 2.2      # ครึ่งความกว้างในตู้ลิฟต์
const LIFT_D := 1.1      # ครึ่งความกว้างช่องประตูลิฟต์
const LIFT_H := 2.7      # ความสูงช่องประตูลิฟต์

var half := 10.0
var floors := 5          # หมายเลขชั้นบนสุด (มีชั้น 0..floors ทุกชั้นมี NPC)
var lifts: Array = []    # ลิฟต์แต่ละชั้น: ประตู ตัวชน ป้าย และสถานะ
var accent := Color("00e5ff")
var cx := 0.0
var cz := 0.0
var base_y := 0.0

var _body: StaticBody3D
var _tools := {}
var _mats := {}
var _cube: BoxMesh

## สร้างตึก: center = จุดกลางบนพื้นโลก, door_yaw = มุมหมุน (ทวีคูณ 90°) ให้ประตูหันไปทางผู้เล่น
func build(center: Vector2, by: float, h: float, n_floors: int, door_yaw: float, col: Color, entry_drop: float) -> void:
	cx = center.x
	cz = center.y
	base_y = by
	half = h
	floors = n_floors
	accent = col
	position = Vector3(cx, base_y, cz)
	rotation.y = door_yaw
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	add_child(_body)
	_cube = BoxMesh.new()
	_cube.size = Vector3.ONE
	_mats = {
		"wall": Models.mat(Color("39424e"), 0.35, 0.7),
		"trim": Models.mat(Color("20262e"), 0.6, 0.45),
		"floor": Models.mat(Color("5d6672"), 0.15, 0.85),
		"stair": Models.mat(Color("8a929c"), 0.15, 0.8),
		"glow": Models.glow(col, 2.2),
		"win": Models.glow(col.lerp(Color("bfefff"), 0.5), 1.1),
		# ตกแต่งภายใน
		"panel": Models.mat(Color("cfc6b8"), 0.0, 0.8),
		"tile": Models.mat(Color("8d8780"), 0.1, 0.3),
		"grout": Models.mat(Color("4a4744"), 0.0, 0.9),
		"wood": Models.mat(Color("6b4630"), 0.0, 0.55),
		"metal": Models.mat(Color("2c3138"), 0.8, 0.35),
		"fabric": Models.mat(col.darkened(0.55).lerp(Color("4c4a55"), 0.45), 0.0, 0.95),
		"fabric2": Models.mat(Color("c8b89a"), 0.0, 0.9),
		"rug": Models.mat(col.darkened(0.72), 0.0, 1.0),
		"rug2": Models.mat(col.darkened(0.6).lerp(Color("3a3a40"), 0.4), 0.0, 1.0),
		"leaf": Models.mat(Color("2f7a3c"), 0.0, 0.8),
		"leaf2": Models.mat(Color("4a9a48"), 0.0, 0.8),
		"pot": Models.mat(Color("e6e1d6"), 0.0, 0.4),
		"paper": Models.mat(Color("e2ddd0"), 0.0, 0.9),
		"book1": Models.mat(Color("8e3a36"), 0.0, 0.8),
		"book2": Models.mat(Color("2f5a8a"), 0.0, 0.8),
		"lamp": Models.glow(col.lerp(Color.WHITE, 0.85), 1.4),
		"warm": Models.glow(Color("ffcf8a"), 1.6),
		"screen": Models.glow(col.lerp(Color.WHITE, 0.35), 1.3),
	}
	for k in _mats:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[k] = st
	var I := half - WT
	var top := (floors + 1) * FH
	# ฐานราก (ฝังลงดิน กันช่องว่างถ้าพื้นไม่เรียบ) = พื้นชั้นล่าง
	_box("floor", Vector3(0, -3.0, 0), Vector3(half * 2.0 + 0.6, 6.0, half * 2.0 + 0.6), true)
	# พื้นแต่ละชั้น + หลังคา
	for j in range(1, floors + 2):
		_slab(j, I)
	for j in floors + 1:
		_lift(j, I)
	_walls(I, top)
	_decor(I, top)
	_interior(I)
	if entry_drop > 0.1:
		_entry_ramp(entry_drop)
	for k in _tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (_tools[k] as SurfaceTool).commit()
		mi.material_override = _mats[k]
		if k in ["glow", "win", "lamp", "warm", "screen"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ---------------- ตัวช่วยสร้างกล่อง (ภาพรวมเป็นเมชเดียวต่อวัสดุ + ตัวชน) ----------------
func _box(mat: String, c: Vector3, size: Vector3, collide: bool = false, rot_x: float = 0.0) -> void:
	var b := Basis(Vector3.RIGHT, rot_x)
	if mat != "":
		(_tools[mat] as SurfaceTool).append_from(_cube, 0, Transform3D(b * Basis.from_scale(size), c))
	if collide:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = size
		cs.shape = bx
		cs.position = c
		cs.rotation.x = rot_x
		_body.add_child(cs)

func _slab(j: int, I: float) -> void:
	_box("floor", Vector3(0, j * FH - SLAB * 0.5, 0), Vector3(I * 2.0, SLAB, I * 2.0), true)

# ---------------- ลิฟต์ ----------------
func _lift(j: int, I: float) -> void:
	var y := j * FH
	var hgt := FH - SLAB
	var depth := I - LIFT_X
	var xc := LIFT_X + depth * 0.5
	var out_w := LIFT_W + 0.2
	# ผนังหน้า (เว้นช่องประตู) ผนังข้าง และเพดานตู้
	for s in [-1.0, 1.0]:
		var fw := out_w - LIFT_D
		_box("trim", Vector3(LIFT_X + 0.08, y + hgt * 0.5, s * (LIFT_D + fw * 0.5)), Vector3(0.16, hgt, fw), true)
		_box("metal", Vector3(xc, y + hgt * 0.5, s * (LIFT_W + 0.1)), Vector3(depth, hgt, 0.2), true)
		_box("glow", Vector3(LIFT_X - 0.02, y + LIFT_H * 0.5, s * (LIFT_D + 0.06)), Vector3(0.06, LIFT_H, 0.1))
		# ราวจับและแถบไฟในตู้
		_box("trim", Vector3(xc + 0.2, y + 1.0, s * (LIFT_W - 0.06)), Vector3(depth - 0.6, 0.07, 0.07))
		_box("glow", Vector3(I - 0.12, y + 1.4, s * (LIFT_W - 0.25)), Vector3(0.05, 2.4, 0.06))
	_box("trim", Vector3(LIFT_X + 0.08, y + (LIFT_H + hgt) * 0.5, 0), Vector3(0.16, hgt - LIFT_H, LIFT_D * 2.0), true)
	_box("glow", Vector3(LIFT_X - 0.02, y + LIFT_H + 0.05, 0), Vector3(0.06, 0.1, LIFT_D * 2.0 + 0.22))
	_box("metal", Vector3(I - 0.06, y + hgt * 0.5, 0), Vector3(0.06, hgt, LIFT_W * 2.0))
	_box("trim", Vector3(xc, y + 2.95, 0), Vector3(depth, 0.1, LIFT_W * 2.0), true)
	_box("lamp", Vector3(xc, y + 2.89, 0), Vector3(1.4, 0.03, 2.4))
	_box("rug2", Vector3(xc, y + 0.02, 0), Vector3(depth, 0.03, LIFT_W * 2.0))
	# แผงปุ่มข้างประตู
	_box("metal", Vector3(LIFT_X - 0.03, y + 1.25, LIFT_D + 0.6), Vector3(0.06, 0.5, 0.26))
	_box("screen", Vector3(LIFT_X - 0.07, y + 1.33, LIFT_D + 0.6), Vector3(0.03, 0.1, 0.1))
	# บานประตูเลื่อนสองบาน (ขยับได้ จึงแยกเมช)
	var door_mat := Models.mat(Color("8e98a4"), 0.75, 0.35)
	var panels: Array = []
	for s in [-1.0, 1.0]:
		var p := Models.box(self, Vector3(0.08, LIFT_H, LIFT_D), Vector3(LIFT_X + 0.24, y + LIFT_H * 0.5, s * LIFT_D * 0.5), door_mat)
		Models.box(p, Vector3(0.1, LIFT_H, 0.03), Vector3(0, 0, -s * (LIFT_D * 0.5 - 0.02)), _mats["trim"])
		panels.append(p)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.2, LIFT_H, LIFT_D * 2.0)
	cs.shape = bx
	cs.position = Vector3(LIFT_X + 0.2, y + LIFT_H * 0.5, 0)
	body.add_child(cs)
	# ป้ายสถานะเหนือประตู
	var lb := Label3D.new()
	lb.font_size = 72
	lb.pixel_size = 0.006
	lb.outline_size = 16
	lb.position = Vector3(LIFT_X - 0.06, y + 3.3, 0)
	lb.rotation.y = -PI / 2.0
	add_child(lb)
	lifts.append({"panels": panels, "shape": cs, "label": lb, "open": false, "go": false, "tw": null})
	_lift_sign(j)

func _lift_sign(j: int) -> void:
	var d: Dictionary = lifts[j]
	var lb: Label3D = d["label"]
	if d["go"]:
		lb.text = "▼ ลงชั้น 1" if j == floors else "▲ ไปชั้น %d" % (j + 2)
		lb.modulate = Color("76ff03")
	else:
		lb.text = "ลิฟต์ · ชั้น %d" % (j + 1) if d["open"] else "ลิฟต์ล็อก"
		lb.modulate = Color.WHITE if d["open"] else Color("ff5a5a")

## เปิด/ปิดประตูลิฟต์ชั้น j; go = เข้าไปแล้วลิฟต์พาไปชั้นถัดไป (false = เปิดให้เดินออกเท่านั้น)
func lift_set(j: int, open: bool, go: bool = false) -> void:
	var d: Dictionary = lifts[j]
	d["open"] = open
	d["go"] = go
	(d["shape"] as CollisionShape3D).set_deferred("disabled", open)
	if d["tw"] != null:
		(d["tw"] as Tween).kill()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		tw.tween_property(d["panels"][i], "position:z", s * LIFT_D * (1.48 if open else 0.5), 0.8)
	d["tw"] = tw
	_lift_sign(j)

## ผู้เล่นยืนอยู่ในตู้ลิฟต์เต็มตัวแล้วหรือยัง
func in_lift(p: Vector3) -> bool:
	var l := to_local(p)
	return l.x > LIFT_X + 0.9 and absf(l.z) < LIFT_W

## เดินพ้นหน้าลิฟต์แล้ว
func clear_of_lift(p: Vector3) -> bool:
	var l := to_local(p)
	return l.x < LIFT_X - 0.9 or absf(l.z) > LIFT_W + 0.8

func lift_spot(j: int) -> Vector3:
	return to_global(Vector3(LIFT_X + 1.3, j * FH + 0.05, 0))

## มุมหันของผู้เล่นเมื่อหันหน้าออกจากลิฟต์
func lift_yaw() -> float:
	var d := global_transform.basis * Vector3(-1, 0, 0)
	return atan2(-d.x, -d.z)

func _walls(I: float, top: float) -> void:
	var hgt := top + 1.4
	var yc := hgt * 0.5 - 0.5
	var full := half * 2.0
	# หลัง / ซ้าย / ขวา
	_box("wall", Vector3(0, yc, half - WT * 0.5), Vector3(full, hgt + 1.0, WT), true)
	_box("wall", Vector3(-half + WT * 0.5, yc, 0), Vector3(WT, hgt + 1.0, full), true)
	_box("wall", Vector3(half - WT * 0.5, yc, 0), Vector3(WT, hgt + 1.0, full), true)
	# หน้า (มีประตู)
	var side_w := half - DOOR_W
	for s in [-1.0, 1.0]:
		_box("wall", Vector3(s * (DOOR_W + side_w * 0.5), yc, -half + WT * 0.5), Vector3(side_w, hgt + 1.0, WT), true)
	var lin_h := hgt - 0.5 - DOOR_H
	_box("wall", Vector3(0, DOOR_H + lin_h * 0.5, -half + WT * 0.5), Vector3(DOOR_W * 2.0, lin_h, WT), true)
	# กรอบประตูเรืองแสง
	_box("glow", Vector3(0, DOOR_H + 0.1, -half - 0.02), Vector3(DOOR_W * 2.0 + 0.4, 0.2, 0.1))
	for s in [-1.0, 1.0]:
		_box("glow", Vector3(s * (DOOR_W + 0.1), DOOR_H * 0.5, -half - 0.02), Vector3(0.2, DOOR_H, 0.1))

func _decor(I: float, top: float) -> void:
	# แถบหน้าต่างเรืองแสงรอบตึกทุกชั้น + เส้นคั่นชั้น
	for j in range(0, floors + 1):
		var y := j * FH
		var wy := y + 2.4
		if j > 0:
			_strip_ring("trim", y - SLAB * 0.5, 0.5, 0.12)
		if j == 0:
			# ชั้นล่าง: เว้นตรงประตู
			for s in [-1.0, 1.0]:
				_box("win", Vector3(s * (DOOR_W + (half - DOOR_W) * 0.5 + 0.3), wy, -half - 0.04), Vector3(half - DOOR_W - 1.6, 1.0, 0.06))
			_box("win", Vector3(0, wy, half + 0.04), Vector3(half * 2.0 - 2.0, 1.0, 0.06))
			for s in [-1.0, 1.0]:
				_box("win", Vector3(s * (half + 0.04), wy, 0), Vector3(0.06, 1.0, half * 2.0 - 2.0))
		else:
			_strip_ring("win", wy, 1.2, 0.06, 1.0)
	# มุมตึกเรืองแสง
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box("glow", Vector3(sx * (half + 0.05), top * 0.5, sz * (half + 0.05)), Vector3(0.25, top + 1.4, 0.25))
	# ขอบดาดฟ้า
	_strip_ring("glow", top + 0.9, 0.2, 0.2)
	# ป้ายเสาอากาศบนหลังคา
	_box("trim", Vector3(0, top + 3.0, 0), Vector3(0.5, 6.0, 0.5), true)
	_box("glow", Vector3(0, top + 6.3, 0), Vector3(1.0, 0.6, 1.0))
	# ไฟภายในแต่ละชั้น
	for j in range(0, floors + 1):
		var l := OmniLight3D.new()
		l.light_color = accent.lerp(Color("fff4e6"), 0.88)
		l.light_energy = 1.25
		l.omni_range = half * 1.6
		l.shadow_enabled = false
		l.position = Vector3(0, j * FH + 3.4, 0)
		add_child(l)
		# ป้ายบอกชั้น บนผนังด้านหลัง
		var lb := Label3D.new()
		lb.text = "ชั้น 1 · ล็อบบี้" if j == 0 else "ชั้น %d / %d" % [j + 1, floors + 1]
		lb.font_size = 96
		lb.pixel_size = 0.01
		lb.outline_size = 18
		lb.modulate = accent.lerp(Color.WHITE, 0.4)
		lb.position = Vector3(0, j * FH + 3.3, half - WT - 0.05)
		lb.rotation.y = PI
		add_child(lb)
	# ป้ายหน้าตึก
	var sg := Label3D.new()
	sg.text = "QUEST TOWER\nตึกเควส"
	sg.font_size = 160
	sg.pixel_size = 0.012
	sg.outline_size = 24
	sg.modulate = accent.lerp(Color.WHITE, 0.3)
	sg.position = Vector3(0, DOOR_H + 1.6, -half - 0.1)
	sg.rotation.y = PI
	add_child(sg)
	var dl := OmniLight3D.new()
	dl.light_color = accent
	dl.light_energy = 2.0
	dl.omni_range = 10.0
	dl.position = Vector3(0, DOOR_H, -half - 2.0)
	add_child(dl)

func _strip_ring(mat: String, y: float, h: float, t: float, inset: float = 0.0) -> void:
	var o := half + t * 0.5 + 0.02
	var L := half * 2.0 - inset * 2.0
	_box(mat, Vector3(0, y, -o), Vector3(L, h, t))
	_box(mat, Vector3(0, y, o), Vector3(L, h, t))
	_box(mat, Vector3(-o, y, 0), Vector3(t, h, L))
	_box(mat, Vector3(o, y, 0), Vector3(t, h, L))

func _entry_ramp(drop: float) -> void:
	var L := maxf(2.5, drop / tan(deg_to_rad(24.0)))
	var ang := atan2(drop, L)
	var ln := sqrt(L * L + drop * drop)
	var zc := -half - L * 0.5
	_box("floor", Vector3(0, -drop * 0.5 - 0.15, zc), Vector3(DOOR_W * 2.0 + 1.0, 0.3, ln + 0.4), true, -ang)

# ---------------- ข้อมูลให้ Level ใช้ ----------------
func floor_height(j: int) -> float:
	return base_y + j * FH

## ชั้นที่ตำแหน่ง y นี้อยู่ (0 = ล็อบบี้ = ป้ายชั้น 1)
func floor_of(y: float) -> int:
	return clampi(floori((y - base_y + 0.6) / FH), 0, floors + 1)

## จุดยืนของ NPC ชั้น j (พิกัดโลก) อยู่กลางห้อง
func npc_spot(j: int) -> Vector3:
	return to_global(Vector3(0, j * FH, 1.5))

func contains(x: float, z: float, margin: float = 0.0) -> bool:
	return absf(x - cx) < half + margin and absf(z - cz) < half + margin

## ชนผนังตึก (ใช้กับการคำนวณแบบ 2D เช่น ผลักหุ่นยนต์ / วางป้อมปืน)
func wall_hit(x: float, z: float, r: float) -> bool:
	var dx := absf(x - cx)
	var dz := absf(z - cz)
	if dx > half + r or dz > half + r:
		return false
	return dx > half - WT - r or dz > half - WT - r

## ความสูงพื้นใต้ตำแหน่ง (x, z) โดยดูจากความสูงอ้างอิง ref_y (ใช้แทน gh ตอนอยู่ในตึก)
func floor_under(ref_y: float) -> float:
	return floor_height(clampi(floori((ref_y - base_y + 0.6) / FH), 0, floors))

func roof_y() -> float:
	return base_y + (floors + 1) * FH

# =================== ตกแต่งภายใน ===================
## พื้นที่ว่างของแต่ละชั้น (พิกัดภายใน I = 9.5):
## - ทางเดินกลาง |x| < 2.3 และรอบ NPC (0, 1.5) ต้องโล่ง
## - แถบหน้า (z < -6.5) / แถบหลัง (z > 6.5): ม้านั่ง หน้าต่าง ต้นไม้
## - ผนัง +x ช่วง |z| < 2.4 = ลิฟต์ (ด้านหน้าต้องโล่ง), ผนัง -x = มุมนั่งพัก
## ของตกแต่งออกแบบให้ "หันหน้า" ไปทาง -z แล้วหมุนเป็นทวีคูณ 90° (f: 0=-z, 1=+x, 2=+z, 3=-x)
const THEMES_IN := ["lounge", "office", "lab", "library", "meeting", "gallery"]

func _rot(v: Vector3, f: int) -> Vector3:
	match f % 4:
		1:
			return Vector3(-v.z, v.y, v.x)
		2:
			return Vector3(-v.x, v.y, -v.z)
		3:
			return Vector3(v.z, v.y, -v.x)
	return v

func _rsize(s: Vector3, f: int) -> Vector3:
	return Vector3(s.z, s.y, s.x) if f % 2 == 1 else s

## วางชิ้นส่วน: base = จุดกลางบนพื้นของเฟอร์นิเจอร์, off/size ในแกนของเฟอร์นิเจอร์
func _put(mat: String, base: Vector3, f: int, off: Vector3, size: Vector3, collide: bool = false) -> void:
	_box(mat, base + _rot(off, f), _rsize(size, f), collide)

func _interior(I: float) -> void:
	for j in range(0, floors + 1):
		var y := j * FH
		var ceil_y := (j + 1) * FH - SLAB
		var fz := 1.0 if j % 2 == 0 else -1.0
		_room_shell(j, y, ceil_y, I)
		_side_nook(y, I)
		if j == 0:
			_lobby(y, I)
		else:
			_free_band(y, I, 1.0)
			_free_band(y, I, -1.0)
			match THEMES_IN[(j - 1) % THEMES_IN.size()]:
				"lounge":
					_theme_lounge(y)
				"office":
					_theme_office(y)
				"lab":
					_theme_lab(y)
				"library":
					_theme_library(j, y)
				"meeting":
					_theme_meeting(y)
				_:
					_theme_gallery(y)
		# ไฟอุ่นเสริมชิดผนัง ให้แสงมีหลายโทน
		var l := OmniLight3D.new()
		l.light_color = Color("ffd2a0")
		l.light_energy = 0.9
		l.omni_range = 9.0
		l.shadow_enabled = false
		l.position = Vector3(0, y + 2.3, fz * (I - 2.0))
		add_child(l)

## ผนังสองโทน + บัวพื้น + เสาผนัง + เพดานมีคานและโคมไฟ
func _room_shell(j: int, y: float, ceil_y: float, I: float) -> void:
	var hgt := ceil_y - y
	for sz in [-1.0, 1.0]:
		var zf: float = sz * (I - 0.03)
		var door: bool = j == 0 and sz < 0.0
		var spans := [[-I, -DOOR_W - 0.3], [DOOR_W + 0.3, I]] if door else [[-I, I]]
		for sp in spans:
			var w: float = sp[1] - sp[0]
			var mx: float = (sp[0] + sp[1]) * 0.5
			_box("panel", Vector3(mx, y + 1.1 + (hgt - 1.1) * 0.5, zf), Vector3(w, hgt - 1.1, 0.04))
			_box("wood", Vector3(mx, y + 0.55, zf - sz * 0.01), Vector3(w, 1.1, 0.06))
			_box("trim", Vector3(mx, y + 1.12, zf - sz * 0.03), Vector3(w, 0.06, 0.1))
			_box("glow", Vector3(mx, y + 0.06, zf - sz * 0.04), Vector3(w, 0.04, 0.05))
		# เสาผนัง (ให้ผนังมีระยะลึกตื้น)
		for px in [-6.0, -3.2, 3.2, 6.0]:
			if door and absf(px) < DOOR_W + 0.6:
				continue
			_box("trim", Vector3(px, y + hgt * 0.5, sz * (I - 0.12)), Vector3(0.36, hgt, 0.24))
	for sx in [-1.0, 1.0]:
		_box("panel", Vector3(sx * (I - 0.03), y + hgt * 0.5, 0), Vector3(0.04, hgt, I * 2.0))
	# เพดาน: คานขวางเป็นช่อง ๆ + โคมไฟฝังเพดาน + ไฟซ่อนตามขอบหน้า/หลัง
	for bz in [-6.8, -2.3, 2.3, 6.8]:
		_box("trim", Vector3(0, ceil_y - 0.14, bz), Vector3(12.0, 0.28, 0.3))
	for bx in [-6.05, 6.05]:
		_box("trim", Vector3(bx, ceil_y - 0.14, 0), Vector3(0.3, 0.28, 13.6))
	for lx in [-3.6, 0.0, 3.6]:
		for lz in [-4.55, 0.0, 4.55]:
			_box("trim", Vector3(lx, ceil_y - 0.02, lz), Vector3(1.8, 0.04, 1.8))
			_box("lamp", Vector3(lx, ceil_y - 0.05, lz), Vector3(1.5, 0.03, 1.5))
	for sz in [-1.0, 1.0]:
		_box("glow", Vector3(0, ceil_y - 0.06, sz * (I - 0.3)), Vector3(I * 2.0 - 1.0, 0.04, 0.06))
	for lz in [-4.55, 0.0, 4.55]:
		for lx in [-7.8, 7.8]:
			if lx > 0.0 and lz == 0.0:
				continue   # ตู้ลิฟต์
			_box("trim", Vector3(lx, ceil_y - 0.02, lz), Vector3(1.8, 0.04, 1.8))
			_box("lamp", Vector3(lx, ceil_y - 0.05, lz), Vector3(1.5, 0.03, 1.5))
	# พื้นห้องปูกระเบื้อง + ร่องยาแนวทุก 1.5 ม.
	_box("tile", Vector3(0, y + 0.006, 0), Vector3(I * 2.0, 0.012, I * 2.0))
	var g := -I + 0.5
	while g < I:
		_box("grout", Vector3(g, y + 0.014, 0), Vector3(0.03, 0.006, I * 2.0))
		_box("grout", Vector3(0, y + 0.014, g), Vector3(I * 2.0, 0.006, 0.03))
		g += 1.5
	# พรมกลางห้อง ขอบเรืองแสง (ใต้ NPC)
	if j > 0:
		_rug(Vector3(0, y, 1.5), 3.6, 3.0)

func _rug(c: Vector3, w: float, d: float) -> void:
	_box("rug", c + Vector3(0, 0.012, 0), Vector3(w, 0.02, d))
	_box("rug2", c + Vector3(0, 0.016, 0), Vector3(w - 0.5, 0.02, d - 0.5))
	for s in [-1.0, 1.0]:
		_box("glow", c + Vector3(0, 0.025, s * (d * 0.5 - 0.1)), Vector3(w - 0.2, 0.012, 0.04))
		_box("glow", c + Vector3(s * (w * 0.5 - 0.1), 0.025, 0), Vector3(0.04, 0.012, d - 0.2))

## ผนังข้าง: มุมนั่งพักฝั่ง -x และต้นไม้ขนาบลิฟต์ฝั่ง +x
func _side_nook(y: float, I: float) -> void:
	var xw := -(I - 0.08)
	for wz in [-3.6, 3.6]:
		_box("trim", Vector3(xw, y + 2.15, wz), Vector3(0.06, 1.7, 2.6))
		_box("win", Vector3(xw + 0.03, y + 2.15, wz), Vector3(0.03, 1.5, 2.4))
		_box("trim", Vector3(xw + 0.05, y + 2.15, wz), Vector3(0.03, 0.05, 2.4))
		_bench(Vector3(-(I - 0.55), y, wz), 1, 2.4)
	_plant(Vector3(-(I - 0.6), y, 0), 1.2)
	for s in [-1.0, 1.0]:
		_plant(Vector3(I - 0.8, y, s * (LIFT_W + 1.0)), 1.2)

## แถบว่างชิดผนัง: หน้าต่างกระจกเรืองแสง ม้านั่ง กระถางต้นไม้
func _free_band(y: float, I: float, fz: float) -> void:
	var zw := fz * (I - 0.08)
	for wx in [-4.6, 4.6]:
		_box("trim", Vector3(wx, y + 2.15, zw), Vector3(2.6, 1.7, 0.06))
		_box("win", Vector3(wx, y + 2.15, zw - fz * 0.03), Vector3(2.4, 1.5, 0.03))
		for m in [-0.4, 0.4]:
			_box("trim", Vector3(wx + m, y + 2.15, zw - fz * 0.05), Vector3(0.05, 1.5, 0.03))
		_box("trim", Vector3(wx, y + 2.15, zw - fz * 0.05), Vector3(2.4, 0.05, 0.03))
	var f := 0 if fz > 0.0 else 2
	_bench(Vector3(0, y, fz * (I - 0.55)), f, 2.4)
	_plant(Vector3(-2.2, y, fz * (I - 0.6)), 1.0)
	_plant(Vector3(2.2, y, fz * (I - 0.6)), 1.0)
	_plant(Vector3(-8.6, y, fz * (I - 0.6)), 1.25)
	_plant(Vector3(8.6, y, fz * (I - 0.6)), 1.25)

# ---------------- เฟอร์นิเจอร์ (ชิ้นเดียวมีตัวชนกล่องเดียว) ----------------
func _plant(p: Vector3, s: float) -> void:
	_box("pot", p + Vector3(0, 0.25 * s, 0), Vector3(0.5, 0.5, 0.5) * s, true)
	_box("trim", p + Vector3(0, 0.51 * s, 0), Vector3(0.54, 0.04, 0.54) * s)
	_box("leaf", p + Vector3(0, 0.9 * s, 0), Vector3(0.85, 0.6, 0.85) * s)
	_box("leaf2", p + Vector3(0.06 * s, 1.32 * s, -0.04 * s), Vector3(0.62, 0.5, 0.62) * s)
	_box("leaf", p + Vector3(-0.04 * s, 1.68 * s, 0.03 * s), Vector3(0.36, 0.38, 0.36) * s)

func _bench(p: Vector3, f: int, ln: float) -> void:
	_put("wood", p, f, Vector3(0, 0.44, 0), Vector3(ln, 0.08, 0.5))
	for s in [-1.0, 1.0]:
		_put("trim", p, f, Vector3(s * (ln * 0.5 - 0.15), 0.2, 0), Vector3(0.1, 0.4, 0.45))
	_put("", p, f, Vector3(0, 0.25, 0), Vector3(ln, 0.5, 0.5), true)

func _sofa(p: Vector3, f: int, ln: float) -> void:
	_put("fabric", p, f, Vector3(0, 0.22, 0), Vector3(ln, 0.44, 0.9))
	_put("fabric2", p, f, Vector3(0, 0.5, -0.04), Vector3(ln - 0.5, 0.14, 0.72))
	_put("fabric", p, f, Vector3(0, 0.55, 0.34), Vector3(ln, 1.1, 0.22))
	for s in [-1.0, 1.0]:
		_put("fabric", p, f, Vector3(s * (ln * 0.5 - 0.12), 0.34, 0), Vector3(0.24, 0.68, 0.9))
	_put("trim", p, f, Vector3(0, 0.03, 0), Vector3(ln - 0.1, 0.06, 0.8))
	_put("", p, f, Vector3(0, 0.55, 0), Vector3(ln, 1.1, 0.9), true)

func _coffee_table(p: Vector3, f: int) -> void:
	_put("wood", p, f, Vector3(0, 0.42, 0), Vector3(1.4, 0.07, 0.7))
	_put("trim", p, f, Vector3(0, 0.2, 0), Vector3(1.1, 0.38, 0.45))
	_put("screen", p, f, Vector3(0.3, 0.48, 0.05), Vector3(0.3, 0.04, 0.2))
	_put("", p, f, Vector3(0, 0.23, 0), Vector3(1.4, 0.46, 0.7), true)

func _lamp(p: Vector3) -> void:
	_box("trim", p + Vector3(0, 0.03, 0), Vector3(0.36, 0.06, 0.36))
	_box("trim", p + Vector3(0, 0.85, 0), Vector3(0.06, 1.6, 0.06), true)
	_box("warm", p + Vector3(0, 1.7, 0), Vector3(0.42, 0.32, 0.42))

func _desk(p: Vector3, f: int) -> void:
	_put("wood", p, f, Vector3(0, 0.75, 0), Vector3(1.6, 0.06, 0.75))
	for s in [-1.0, 1.0]:
		_put("trim", p, f, Vector3(s * 0.75, 0.37, 0), Vector3(0.06, 0.74, 0.7))
	_put("trim", p, f, Vector3(0, 0.45, 0.33), Vector3(1.44, 0.5, 0.04))
	_put("trim", p, f, Vector3(0, 0.98, 0.22), Vector3(0.74, 0.44, 0.05))
	_put("screen", p, f, Vector3(0, 0.99, 0.19), Vector3(0.66, 0.36, 0.02))
	_put("trim", p, f, Vector3(0, 0.8, 0.24), Vector3(0.08, 0.12, 0.08))
	_put("paper", p, f, Vector3(-0.1, 0.79, -0.12), Vector3(0.45, 0.02, 0.16))
	_put("", p, f, Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 0.75), true)
	# เก้าอี้
	_put("fabric", p, f, Vector3(0, 0.48, -0.62), Vector3(0.5, 0.08, 0.5))
	_put("fabric", p, f, Vector3(0, 0.8, -0.86), Vector3(0.5, 0.56, 0.07))
	_put("trim", p, f, Vector3(0, 0.24, -0.62), Vector3(0.06, 0.46, 0.06))
	_put("trim", p, f, Vector3(0, 0.03, -0.62), Vector3(0.5, 0.05, 0.5))
	_put("", p, f, Vector3(0, 0.55, -0.68), Vector3(0.55, 1.1, 0.6), true)

func _rack(p: Vector3, f: int) -> void:
	_put("trim", p, f, Vector3(0, 1.05, 0), Vector3(0.8, 2.1, 0.9), true)
	_put("metal", p, f, Vector3(0, 1.05, -0.455), Vector3(0.7, 1.95, 0.02))
	for i in 8:
		var gl := "screen" if i % 3 != 1 else "glow"
		_put(gl, p, f, Vector3(-0.1 + (i % 2) * 0.18, 0.3 + i * 0.22, -0.47), Vector3(0.36 - (i % 2) * 0.2, 0.035, 0.02))
	_put("glow", p, f, Vector3(0, 2.12, 0), Vector3(0.82, 0.04, 0.92))

func _shelf(p: Vector3, f: int, ln: float, seed_n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	_put("wood", p, f, Vector3(0, 1.1, 0.18), Vector3(ln, 2.2, 0.06))
	for s in [-1.0, 1.0]:
		_put("wood", p, f, Vector3(s * (ln * 0.5 - 0.03), 1.1, 0), Vector3(0.06, 2.2, 0.42))
	for k in 5:
		var sy := 0.05 + k * 0.52
		_put("wood", p, f, Vector3(0, sy, 0), Vector3(ln, 0.05, 0.42))
		if k == 4:
			continue
		var x := -ln * 0.5 + 0.1
		while x < ln * 0.5 - 0.2:
			var bw := rng.randf_range(0.05, 0.11)
			var bh := rng.randf_range(0.28, 0.42)
			var m: String = ["book1", "book2", "paper", "book1", "fabric2"][rng.randi() % 5]
			if rng.randf() < 0.12:
				x += 0.15
				continue
			_put(m, p, f, Vector3(x + bw * 0.5, sy + 0.025 + bh * 0.5, 0.02), Vector3(bw, bh, 0.3))
			x += bw + 0.01
	_put("", p, f, Vector3(0, 1.1, 0), Vector3(ln, 2.2, 0.45), true)

func _round_table(p: Vector3, chairs: int) -> void:
	_box("wood", p + Vector3(0, 0.76, 0), Vector3(2.2, 0.07, 1.2))
	_box("trim", p + Vector3(0, 0.38, 0), Vector3(0.5, 0.74, 0.3))
	_box("screen", p + Vector3(0, 0.8, 0), Vector3(0.9, 0.02, 0.4))
	_box("", p + Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 1.2), true)
	for i in chairs:
		var sx := -0.7 + (i % 3) * 0.7
		var sz := -0.95 if i < 3 else 0.95
		var c := p + Vector3(sx, 0, sz)
		_box("fabric", c + Vector3(0, 0.46, 0), Vector3(0.48, 0.08, 0.48))
		_box("fabric", c + Vector3(0, 0.78, signf(sz) * 0.24), Vector3(0.48, 0.55, 0.07))
		_box("trim", c + Vector3(0, 0.23, 0), Vector3(0.06, 0.44, 0.06))

func _pedestal(p: Vector3, col: String) -> void:
	_box("trim", p + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6), true)
	_box("glow", p + Vector3(0, 1.02, 0), Vector3(0.62, 0.03, 0.62))
	_box(col, p + Vector3(0, 1.45, 0), Vector3(0.3, 0.3, 0.3))
	_box(col, p + Vector3(0, 1.45, 0), Vector3(0.1, 0.55, 0.1))

# ---------------- ธีมแต่ละชั้น (พื้นที่วาง: |x| 2.4–5.6, z -6.2..-1.8 และ 3.0..6.2) ----------------
func _theme_lounge(y: float) -> void:
	for s in [-1.0, 1.0]:
		_sofa(Vector3(s * 4.0, y, -5.6), 2, 2.6)
		_coffee_table(Vector3(s * 4.0, y, -3.9), 0)
		_sofa(Vector3(s * 4.0, y, -2.3), 0, 1.2)
		_lamp(Vector3(s * 5.6, y, -5.9))
		_sofa(Vector3(s * 4.2, y, 5.4), 0, 2.2)
		_plant(Vector3(s * 5.6, y, 3.4), 1.1)

func _theme_office(y: float) -> void:
	for s in [-1.0, 1.0]:
		_desk(Vector3(s * 3.3, y, -4.6), 2)
		_desk(Vector3(s * 5.1, y, -4.6), 2)
		_desk(Vector3(s * 3.3, y, 4.8), 0)
		_desk(Vector3(s * 5.1, y, 4.8), 0)
		_plant(Vector3(s * 4.2, y, -2.3), 0.9)

func _theme_lab(y: float) -> void:
	for s in [-1.0, 1.0]:
		for i in 4:
			_rack(Vector3(s * (2.9 + i * 0.85), y, -5.6), 2)
		for i in 4:
			_rack(Vector3(s * (2.9 + i * 0.85), y, 5.7), 0)
		_desk(Vector3(s * 4.2, y, -3.2), 2)

func _theme_library(j: int, y: float) -> void:
	for s in [-1.0, 1.0]:
		_shelf(Vector3(s * 4.0, y, -6.0), 2, 3.2, j * 10 + int(s + 2.0))
		_shelf(Vector3(s * 4.0, y, 5.9), 0, 3.2, j * 10 + int(s + 5.0))
		_round_table(Vector3(s * 4.0, y, -3.4), 4)
		_lamp(Vector3(s * 5.7, y, 3.6))

func _theme_meeting(y: float) -> void:
	for s in [-1.0, 1.0]:
		_round_table(Vector3(s * 4.0, y, -4.2), 6)
		_box("trim", Vector3(s * 4.0, y + 1.6, -6.25), Vector3(2.6, 1.5, 0.08), true)
		_box("screen", Vector3(s * 4.0, y + 1.6, -6.2), Vector3(2.4, 1.3, 0.02))
		_sofa(Vector3(s * 4.2, y, 5.4), 0, 2.2)
		_plant(Vector3(s * 5.6, y, 3.4), 1.1)

func _theme_gallery(y: float) -> void:
	for s in [-1.0, 1.0]:
		_pedestal(Vector3(s * 3.2, y, -4.8), "screen")
		_pedestal(Vector3(s * 5.0, y, -3.0), "glow")
		_pedestal(Vector3(s * 3.4, y, 4.6), "glow")
		_pedestal(Vector3(s * 5.0, y, 5.6), "screen")
	_bench(Vector3(-4.3, y, 0.3), 3, 1.8)

## ล็อบบี้: เคาน์เตอร์ต้อนรับ โลโก้เรืองแสง ต้นไม้ข้างประตู โซฟารอ
func _lobby(y: float, I: float) -> void:
	_box("wood", Vector3(0, y + 0.55, 4.6), Vector3(4.4, 1.1, 0.6), true)
	_box("panel", Vector3(0, y + 1.13, 4.65), Vector3(4.6, 0.06, 0.9))
	_box("glow", Vector3(0, y + 0.85, 4.28), Vector3(4.2, 0.05, 0.03))
	_box("wood", Vector3(-2.2, y + 0.55, 5.3), Vector3(0.6, 1.1, 1.4), true)
	_box("wood", Vector3(2.2, y + 0.55, 5.3), Vector3(0.6, 1.1, 1.4), true)
	_put("trim", Vector3(-0.8, y, 4.75), 2, Vector3(0, 1.32, 0), Vector3(0.6, 0.36, 0.04))
	_put("screen", Vector3(-0.8, y, 4.75), 2, Vector3(0, 1.32, 0.02), Vector3(0.54, 0.3, 0.02))
	# ป้ายโลโก้บนผนังหลัง (ใต้ป้ายชื่อชั้น)
	_box("trim", Vector3(0, y + 1.9, I - 0.1), Vector3(5.0, 1.2, 0.08))
	_box("glow", Vector3(0, y + 1.9, I - 0.15), Vector3(4.6, 0.06, 0.03))
	_box("glow", Vector3(0, y + 2.4, I - 0.15), Vector3(4.6, 0.06, 0.03))
	_box("screen", Vector3(0, y + 2.15, I - 0.15), Vector3(1.0, 0.36, 0.03))
	# ต้นไม้ข้างประตู + มุมห้อง
	_plant(Vector3(-3.3, y, -I + 0.6), 1.3)
	_plant(Vector3(-8.6, y, -I + 0.6), 1.3)
	_plant(Vector3(-8.6, y, I - 0.6), 1.3)
	_plant(Vector3(8.6, y, I - 0.6), 1.3)
	# โซฟารอ + โต๊ะ
	_sofa(Vector3(-4.8, y, -1.0), 1, 2.6)
	_coffee_table(Vector3(-3.2, y, -1.0), 1)
	_lamp(Vector3(-5.4, y, 1.0))
	# ลายวงกลมเรืองแสงกลางล็อบบี้
	_rug(Vector3(0, y, -1.5), 4.0, 4.0)
