class_name Models
extends RefCounted
## ตัวสร้างโมเดล 3D จากรูปทรงพื้นฐาน (ตัวละคร หุ่นยนต์ อาวุธ เศษชิ้นส่วน) ไม่ต้องใช้ไฟล์โมเดลภายนอก
## ถ้ามีไฟล์ .glb ของตัวละครหรือหุ่นยนต์จริง ให้เปลี่ยนฟังก์ชัน survivor() / robot() ไปโหลดไฟล์แทน

static func mat(c: Color, metal: float = 0.2, rough: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

static func glow(c: Color, energy: float = 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.75)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

static func _add(p: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi

static func box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _add(p, b, pos, m, rot)

static func sph(p: Node3D, r: float, pos: Vector3, m: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	var mi := _add(p, s, pos, m, Vector3.ZERO)
	mi.scale = scl
	return mi

static func cyl(p: Node3D, rt: float, rb: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, seg: int = 14) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return _add(p, c, pos, m, rot)

static func tor(p: Node3D, ri: float, ro: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = ri
	t.outer_radius = ro
	t.rings = 24
	t.ring_segments = 8
	return _add(p, t, pos, m, rot)

static func pivot(p: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	p.add_child(n)
	return n

# ======================= เศษชิ้นส่วน (วัสดุสร้างอาวุธ 9 ชนิด) =======================
static func pickup(t: int) -> Node3D:
	var n := Node3D.new()
	var p2 := PI / 2.0
	var k15 := mat(Color("15171a"), .4, .6)
	match t:
		0:
			var a := mat(Color("8a929c"), .85, .4)
			var sh := mat(Color("5a6068"), .7, .5)
			cyl(n, .19, .19, .08, Vector3.ZERO, a, Vector3(p2, 0, 0), 14)
			cyl(n, .07, .07, .1, Vector3.ZERO, k15, Vector3(p2, 0, 0), 10)
			for i in 8:
				var an := float(i) / 8.0 * TAU
				box(n, Vector3(.07, .08, .08), Vector3(cos(an) * .22, sin(an) * .22, 0), a, Vector3(0, 0, an))
			box(n, Vector3(.38, .05, .22), Vector3(.12, -.2, .08), sh, Vector3(.3, .4, .2))
			box(n, Vector3(.26, .04, .2), Vector3(-.18, .14, -.1), sh, Vector3(-.2, -.5, .6))
		1:
			var gy := glow(Color("ffe066"), 2.0)
			cyl(n, .13, .13, .38, Vector3.ZERO, mat(Color("f4c20d"), .3, .5))
			cyl(n, .135, .135, .06, Vector3(0, .1, 0), k15)
			cyl(n, .05, .05, .07, Vector3(0, .225, 0), mat(Color("c0c8d0"), .9, .3), Vector3.ZERO, 10)
			box(n, Vector3(.04, .15, .02), Vector3(0, .04, .13), gy, Vector3(0, 0, .5))
			box(n, Vector3(.04, .12, .02), Vector3(.03, -.05, .13), gy, Vector3(0, 0, -.5))
		2:
			var org := mat(Color("ff7a1a"), .2, .6)
			cyl(n, .22, .22, .04, Vector3(0, 0, .13), k15, Vector3(p2, 0, 0), 16)
			cyl(n, .22, .22, .04, Vector3(0, 0, -.13), k15, Vector3(p2, 0, 0), 16)
			cyl(n, .1, .1, .24, Vector3.ZERO, mat(Color("9aa2ac"), .8, .4), Vector3(p2, 0, 0), 12)
			for i in 6:
				tor(n, .11, .19, Vector3(0, 0, -.1 + i * .04), org)
			cyl(n, .02, .02, .32, Vector3(.2, -.16, .1), org, Vector3(0, 0, 1.0), 6)
		3:
			var gd := mat(Color("d4af37"), .9, .3)
			box(n, Vector3(.5, .04, .38), Vector3.ZERO, mat(Color("1a7a3a"), .2, .6))
			box(n, Vector3(.14, .05, .14), Vector3(-.08, .045, 0), k15)
			box(n, Vector3(.1, .04, .08), Vector3(.14, .04, .08), k15)
			box(n, Vector3(.3, .006, .012), Vector3(0, .022, -.12), glow(Color("55ff8a"), 1.8))
			for i in 6:
				box(n, Vector3(.03, .012, .03), Vector3(-.2 + i * .07, .022, .15), gd)
			cyl(n, .04, .04, .1, Vector3(.15, .09, -.1), mat(Color("889098"), .8, .4), Vector3.ZERO, 8)
			n.rotation = Vector3(.9, 0, .2)
		4:
			var ar := mat(Color("9aa4b2"), .85, .3)
			sph(n, .16, Vector3.ZERO, glow(Color("00e5ff"), 3.2))
			tor(n, .2, .24, Vector3.ZERO, ar)
			tor(n, .2, .24, Vector3.ZERO, ar, Vector3(p2, 0, 0))
			tor(n, .2, .24, Vector3.ZERO, ar, Vector3(0, 0, p2))
			cyl(n, .08, .1, .05, Vector3(0, -.27, 0), k15, Vector3.ZERO, 10)
		5:
			cyl(n, .14, .17, .5, Vector3(0, -.09, 0), mat(Color("aab4c0"), .95, .25), Vector3(0, 0, p2), 6)
			cyl(n, .12, .15, .44, Vector3(.02, .1, .03), mat(Color("6f8aa6"), .9, .3), Vector3(0, .3, p2), 6)
			box(n, Vector3(.3, .012, .02), Vector3(0, -.09, .15), glow(Color("66ccff"), 1.8))
		6:
			var ec := glow(Color("e040fb"), 2.6)
			cyl(n, 0.0, .09, .45, Vector3(0, .12, 0), ec, Vector3.ZERO, 6)
			cyl(n, 0.0, .07, .32, Vector3(.12, 0, .05), ec, Vector3(0, 0, -.5), 6)
			cyl(n, 0.0, .07, .3, Vector3(-.12, .02, -.03), ec, Vector3(0, 0, .55), 6)
			cyl(n, 0.0, .06, .28, Vector3(.04, -.02, -.12), ec, Vector3(-.5, 0, 0), 6)
			sph(n, .12, Vector3(0, -.2, 0), mat(Color("2a2530"), .5, .7), Vector3(1.3, .5, 1))
		7:
			var cap := mat(Color("c0c8d0"), .9, .3)
			cyl(n, .085, .085, .3, Vector3.ZERO, glow(Color("40c4ff"), 2.2), Vector3.ZERO, 12)
			cyl(n, .075, .075, .07, Vector3(0, .2, 0), cap, Vector3.ZERO, 10)
			cyl(n, .09, .09, .05, Vector3(0, -.19, 0), cap, Vector3.ZERO, 10)
			var gm := mat(Color(0.68, 0.91, 1.0, 0.3), .1, .1)
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cyl(n, .105, .105, .4, Vector3.ZERO, gm, Vector3.ZERO, 12)
			n.rotation = Vector3(.15, 0, .25)
		_:
			tor(n, .17, .23, Vector3.ZERO, mat(Color("aab4c0"), .9, .3))
			cyl(n, .18, .18, .03, Vector3.ZERO, glow(Color("cff6ff"), 1.8), Vector3(p2, 0, 0), 20)
			box(n, Vector3(.3, .04, .1), Vector3(0, -.28, 0), k15)
	n.scale = Vector3.ONE * 1.35
	return n

## แสงวงแหวนและลำแสงใต้เศษชิ้นส่วน ให้มองเห็นจากไกล
static func pickup_fx(c: Color) -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := tor(n, .42, .55, Vector3.ZERO, m)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m2: StandardMaterial3D = m.duplicate()
	m2.albedo_color = Color(c.r, c.g, c.b, 0.18)
	var beam := cyl(n, .06, .06, 2.6, Vector3(0, 1.3, 0), m2, Vector3.ZERO, 8)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## วัสดุไม่รับแสง ใช้กับเอฟเฟกต์ (ระเบิด ลำแสง)
static func fx_mat(c: Color, alpha: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m

# =================== โมเดล .glb ที่มีโครงกระดูกและอนิเมชัน (assets/models) ===================
const LOOP_ANIMS := ["Idle", "Walk", "Run", "IdleGun", "WalkGun", "RunGun", "Wave"]
static var _scene_cache := {}

## ปรับวัสดุจากไฟล์ glTF: ใช้สีจุดยอด (เงา AO ที่อบไว้) และให้ส่วนเรืองแสงสว่างขึ้น
static func fix_imported(n: Node) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s)
				if m is BaseMaterial3D:
					var bm: BaseMaterial3D = m
					bm.vertex_color_use_as_albedo = true
					bm.vertex_color_is_srgb = true
					if bm.emission_enabled:
						bm.emission_energy_multiplier = maxf(bm.emission_energy_multiplier, 3.0)
					match bm.resource_name:
						"skin":
							# ผิวโปร่งแสงเล็กน้อย (แสงทะลุผิวบริเวณหู จมูก) + ขอบรับแสงนุ่ม
							bm.subsurf_scatter_enabled = not Game.low_quality
							bm.subsurf_scatter_strength = 0.35
							bm.subsurf_scatter_skin_mode = true
							bm.rim_enabled = true
							bm.rim = 0.25
							bm.rim_tint = 0.6
							bm.roughness = 0.52
						"eye", "iris", "pupil":
							bm.roughness = 0.06
							bm.metallic_specular = 0.8
						"hair":
							bm.roughness = 0.6
							bm.metallic_specular = 0.6
							bm.rim_enabled = true
							bm.rim = 0.2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if n is AnimationPlayer:
		var ap: AnimationPlayer = n
		for an in ap.get_animation_list():
			ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR if an in LOOP_ANIMS else Animation.LOOP_NONE
	for c in n.get_children():
		fix_imported(c)

static func load_model(name: String) -> Node3D:
	if not _scene_cache.has(name):
		_scene_cache[name] = load("res://assets/models/%s.glb" % name)
	var inst: Node3D = (_scene_cache[name] as PackedScene).instantiate()
	fix_imported(inst)
	return inst

## ส่วนสูงของแต่ละตัวละคร (เทียบกับโครงมาตรฐาน)
const BODY_SCALE := {"kru_daw": 0.95, "kru_oat": 1.0, "kru_aod": 1.04, "kru_toon": 1.0, "survivor": 1.05, "hero_f": 0.95, "npc_a": 1.0, "npc_b": 0.98, "civ_1": 0.96, "civ_2": 1.02, "civ_3": 0.93, "civ_4": 1.04, "civ_5": 0.92, "civ_6": 1.03}

## สร้างตัวละครพร้อมอนิเมชัน: คืนค่า {root, anim, skel}
static func actor(name: String) -> Dictionary:
	var inst := load_model(name)
	inst.scale = Vector3.ONE * float(BODY_SCALE.get(name, 1.0))
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	if ap != null:
		if ap.has_animation("Wave"):
			_rebuild_wave(ap.get_animation("Wave"))
		ap.playback_default_blend_time = 0.15
		ap.play("Idle")
		ap.seek(randf() * 2.0, true)
	return {"root": inst, "anim": ap, "skel": sk}

## ท่าโบกมือใหม่: ยกแขนขวาเฉียงขึ้นข้างลำตัว งอศอกให้แขนท่อนล่างตั้งขึ้น แล้วโบกซ้าย-ขวา 3 ครั้งต่อรอบ
## (ข้อมือโบกตามช้ากว่าเล็กน้อย ลำตัวและศีรษะเอียงรับจังหวะ) เขียนทับคีย์ของท่าเดิมในไฟล์ .glb ตอนโหลด
## มุมใช้แบบเดียวกับตัวสร้างโมเดล: q = qy * qx * qz, ท่าพัก = ไม่หมุน
static func _wave_euler(bone: String, t: float, d: float):
	var p := TAU * t / (d / 3.0)
	match bone:
		"UpperArm_R":
			return Vector3(-0.3 + 0.03 * sin(p), 0.0, -1.35 - 0.05 * sin(p))
		"LowerArm_R":
			return Vector3(-0.15, 0.0, -1.1 - 0.42 * sin(p))
		"Hand_R":
			return Vector3(0.0, 0.0, -0.3 * sin(p - 0.7))
		"Head":
			return Vector3(0.04, -0.12, -0.06 - 0.03 * sin(p))
		"Chest":
			return Vector3(-0.02, -0.05, 0.04 + 0.02 * sin(p))
	return null

static func _rebuild_wave(a: Animation) -> void:
	if a.has_meta("qs_wave"):
		return
	a.set_meta("qs_wave", true)
	var d := a.length
	var n := roundi(d * 30.0)
	for ti in a.get_track_count():
		if a.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := String(a.track_get_path(ti).get_concatenated_subnames())
		if _wave_euler(bone, 0.0, d) == null:
			continue
		while a.track_get_key_count(ti) > 0:
			a.track_remove_key(ti, 0)
		for i in n + 1:
			var t := d * i / n
			var e: Vector3 = _wave_euler(bone, t, d)
			var q := Quaternion(Vector3.UP, e.y) * Quaternion(Vector3.RIGHT, e.x) * Quaternion(Vector3(0, 0, 1), e.z)
			a.rotation_track_insert_key(ti, t, q)

## ตำแหน่ง/การหมุนของอาวุธในมือขวา (อาวุธชี้ไปทาง +Z ของตัวเอง, ด้ามที่จุดกำเนิด)
static func hand_transform(i: int) -> Transform3D:
	var gun := i == 2 or i == 4
	var b := Basis()
	if gun:
		# ลำกล้องชี้ไปตามนิ้ว (-Y ของกระดูกมือ) ด้านบนปืนหันไปข้างหน้า
		b = Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	else:
		# ใบมีด/หัวค้อนชี้ไปข้างหน้า (+Z) ด้ามตั้งฉากกับกำปั้น
		b = Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)).rotated(Vector3(1, 0, 0), 0.45)
	return Transform3D(b, Vector3(0.0, -0.075, 0.012))

## ถือกุญแจในมือ (แทนอาวุธ) ก้านกุญแจตั้งขึ้น (+y) ให้เห็นชัดในมือ
static func attach_key(actor_d: Dictionary, old: Node3D = null) -> Node3D:
	if old != null and is_instance_valid(old):
		old.queue_free()
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Hand_R"
	(actor_d["skel"] as Skeleton3D).add_child(ba)
	var k := Node3D.new()
	k.transform = hand_transform(1)
	ba.add_child(k)
	var gold := glow(Color("ffc62e"), 1.6)
	tor(k, 0.07, 0.12, Vector3(0, 0.0, 0), gold, Vector3(PI / 2, 0, 0))
	cyl(k, 0.026, 0.026, 0.42, Vector3(0, 0.31, 0), gold)
	box(k, Vector3(0.12, 0.04, 0.035), Vector3(0.07, 0.48, 0), gold)
	box(k, Vector3(0.09, 0.04, 0.035), Vector3(0.055, 0.39, 0), gold)
	return ba

## ถืออาวุธในมือ (ผูกกับกระดูก Hand_R)
static func attach_weapon(actor_d: Dictionary, i: int, old: Node3D = null) -> Node3D:
	if old != null and is_instance_valid(old):
		old.queue_free()
	if i <= 0:
		return null
	var sk: Skeleton3D = actor_d["skel"]
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Hand_R"
	sk.add_child(ba)
	var w := load_model("weapon_%d" % i)
	w.transform = hand_transform(i)
	ba.add_child(w)
	return ba
