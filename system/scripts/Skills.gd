class_name Skills
extends Node
## สกิลประจำตัวละคร (กด R หรือปุ่ม "สกิล" บนจอสัมผัส) — แต่ละตัวมีคูลดาวน์ของตัวเอง
##  0 ครูดาว LUNAR REAVER   : หมุนฟันรอบตัว ทำดาเมจแรงและผลักหุ่นยนต์ออกไป
##  1 ครูโอ๊ต SYSTEM OVERRIDE: ปล่อยคลื่นแฮก หุ่นยนต์รอบตัวหยุดทำงาน
##  2 ครูอ๊อด SENTINEL TURRET: วางป้อมปืนที่ยิงหุ่นยนต์ใกล้ ๆ อัตโนมัติ
##  3 ครูตูน PHANTOM DASH    : พุ่งไปข้างหน้า ไม่โดนดาเมจระหว่างพุ่ง แล้ววิ่งเร็วขึ้นชั่วคราว

var level
var cd := 0.0
var invuln := 0.0
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var boost_t := 0.0
var turret: Node3D
var turret_t := 0.0
var turret_fire := 0.0

func info() -> Dictionary:
	return Game.CHARACTERS[Game.char_index()]["skill"]

func max_cd() -> float:
	return float(info()["cd"])

func ready_ratio() -> float:
	return 1.0 - clampf(cd / max_cd(), 0.0, 1.0)

func speed_mul() -> float:
	return 1.35 if boost_t > 0.0 else 1.0

func use() -> bool:
	if level == null or level.finished or level.player == null:
		return false
	if cd > 0.0:
		level.hud.toast("สกิลยังไม่พร้อม (อีก %.0f วินาที)" % ceilf(cd))
		return false
	match Game.char_index():
		0:
			_whirlwind()
		1:
			_hack()
		2:
			_turret()
		3:
			_dash()
	cd = max_cd()
	level.hud.toast("สกิล: " + String(info()["name"]))
	return true

func _process(delta: float) -> void:
	if level == null or level.ui_open:
		return
	cd = maxf(0.0, cd - delta)
	invuln = maxf(0.0, invuln - delta)
	boost_t = maxf(0.0, boost_t - delta)
	if dash_t > 0.0:
		dash_t -= delta
		if Engine.get_process_frames() % 2 == 0:
			_afterimage()
	if turret != null:
		turret_t -= delta
		_turret_update(delta)
		if turret_t <= 0.0:
			_explode_turret()

func _robots_near(p: Vector3, r: float) -> Array:
	var out: Array = []
	for rb in level.robots:
		if is_instance_valid(rb) and not rb.dead and rb.global_position.distance_to(p) < r:
			out.append(rb)
	return out

# ---------- ครูดาว: LUNAR REAVER ----------
func _whirlwind() -> void:
	var pl = level.player
	var pp: Vector3 = pl.global_position
	var melee := Game.cur_weapon in [1, 3, 5]
	var dmg := 75.0 * (1.5 if melee else 1.0)
	pl.on_attack()
	var tw: Tween = pl.create_tween()
	tw.tween_property(pl.model, "rotation:y", pl.model.rotation.y + TAU, 0.45)
	# ใบมีดแสง 3 ชั้น หมุนรอบตัวคนละความสูงและมุมเอียง + คลื่นกระแทกพื้น + ฝุ่น + ประกายไฟ
	var gold := Color("ffc53d")
	var base: float = pl.model.rotation.y
	VFX.slash_arc(level, pp + Vector3(0, 1.0, 0), gold, 1.2, 5.2, base, TAU * 0.95, 0.12, 0.4, -TAU * 0.35)
	VFX.slash_arc(level, pp + Vector3(0, 1.35, 0), Color("ffffff"), 1.6, 4.4, base + 1.0, TAU * 0.8, -0.2, 0.32, -TAU * 0.3)
	VFX.slash_arc(level, pp + Vector3(0, 0.65, 0), Color("ff7a1a"), 1.0, 4.8, base - 0.8, TAU * 0.7, 0.28, 0.45, -TAU * 0.4)
	VFX.shockwave(level, pp, gold, 6.5, 0.45, 0.3)
	VFX.dust_ring(level, pp, Color(0.65, 0.58, 0.48, 0.55), 3.0)
	VFX.sparks(level, pp + Vector3(0, 1.0, 0), gold, 40, 11.0, 0.55, 0.07, -6.0, Vector3.UP, 100.0)
	VFX.flash(level, pp + Vector3(0, 1.5, 0), gold, 4.0, 9.0, 0.4)
	pl.shake(0.5)
	for rb in _robots_near(pp, 5.5):
		rb.take_damage(round(dmg))
		VFX.sparks(level, rb.global_position + Vector3(0, rb.bar_h * 0.5, 0), Color("ffd27a"), 18, 8.0, 0.45, 0.06, -9.0, (rb.global_position - pp).normalized() + Vector3.UP * 0.4, 45.0)
		var away: Vector3 = rb.global_position - pp
		away.y = 0.0
		if away.length() > 0.05:
			away = away.normalized()
			for s in [2.5, 1.5, 0.8]:
				var np: Vector3 = rb.global_position + away * s
				if not level.hit(np.x, np.z, 0.6):
					np.y = level.ground_at(np.x, np.z, rb.global_position.y) + 0.1
					rb.global_position = np
					break

# ---------- ครูโอ๊ต: SYSTEM OVERRIDE ----------
func _hack() -> void:
	var pp: Vector3 = level.player.global_position
	# โดมโฮโลแกรมเส้นสแกน 2 ชั้น + คลื่นพื้น + อนุภาคข้อมูลลอยขึ้น + สายฟ้าวิ่งไปหาหุ่นยนต์แต่ละตัว
	VFX.dome(level, pp, Color("00e5ff"), 18.0, 0.8, 14.0)
	VFX.dome(level, pp, Color("e040fb"), 11.0, 0.55, 0.0)
	VFX.shockwave(level, pp, Color("e040fb"), 18.0, 0.7, 0.06)
	VFX.sparks(level, pp + Vector3(0, 0.3, 0), Color("00e5ff"), 60, 4.0, 1.2, 0.05, 2.5, Vector3.UP, 70.0)
	VFX.flash(level, pp + Vector3(0, 2.0, 0), Color("b040ff"), 3.5, 16.0, 0.6)
	level.player.shake(0.25)
	var hand: Vector3 = pp + Vector3(0, 1.4, 0)
	var n := 0
	for rb in _robots_near(pp, 18.0):
		var st := 2.5 if rb.kind >= 3 else 5.5
		rb.stun_for(st)
		rb.take_damage(15.0)
		level.dmg_text(rb.top_pos() + Vector3(0, 0.4, 0), "HACKED", 1)
		VFX.lightning(level, hand, rb.global_position + Vector3(0, rb.bar_h * 0.55, 0), Color("c060ff"), 0.4, 0.6)
		VFX.attach_static(rb, Color("00e5ff"), rb.bar_h - 0.3, st)
		n += 1
	if n == 0:
		level.hud.toast("ไม่มีหุ่นยนต์ในระยะแฮก")

# ---------- ครูอ๊อด: SENTINEL TURRET ----------
func _turret() -> void:
	if turret != null:
		_explode_turret()
	var pl = level.player
	var f: Vector3 = pl.forward()
	var p: Vector3 = pl.global_position + f * 1.8
	if level.hit(p.x, p.z, 0.5):
		p = pl.global_position
	p.y = level.ground_at(p.x, p.z, pl.global_position.y)
	turret = Node3D.new()
	level.add_child(turret)
	turret.global_position = p
	var body := Models.mat(Color("4a5560"), 0.7, 0.35)
	var dark := Models.mat(Color("1e2228"), 0.6, 0.5)
	var gl := Models.glow(Color("76ff03"), 3.0)
	Models.cyl(turret, 0.42, 0.55, 0.25, Vector3(0, 0.12, 0), dark)
	for a in 3:
		var ang := a * TAU / 3.0
		Models.box(turret, Vector3(0.1, 0.08, 0.7), Vector3(sin(ang) * 0.45, 0.05, cos(ang) * 0.45), dark, Vector3(0, ang, 0))
	Models.cyl(turret, 0.12, 0.16, 0.55, Vector3(0, 0.5, 0), body)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.85, 0)
	turret.add_child(head)
	Models.box(head, Vector3(0.5, 0.3, 0.55), Vector3.ZERO, body)
	Models.cyl(head, 0.05, 0.05, 0.7, Vector3(0.1, 0.02, 0.55), dark, Vector3(PI / 2, 0, 0))
	Models.cyl(head, 0.05, 0.05, 0.7, Vector3(-0.1, 0.02, 0.55), dark, Vector3(PI / 2, 0, 0))
	Models.box(head, Vector3(0.3, 0.06, 0.02), Vector3(0, 0.08, 0.28), gl)
	Models.sph(turret, 0.06, Vector3(0, 1.08, -0.2), gl)
	# ป้อมปืนตกลงมาจากฟ้าตามลำแสง แล้วกระแทกพื้น
	var land := turret.global_position
	turret.global_position = land + Vector3(0, 7.0, 0)
	VFX.pillar(level, land, Color("76ff03"), 14.0, 0.7, 0.7)
	var tw := turret.create_tween()
	tw.tween_property(turret, "global_position", land, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var on_land := func():
		VFX.shockwave(level, land, Color("76ff03"), 4.0, 0.4, 0.3)
		VFX.dust_ring(level, land, Color(0.6, 0.6, 0.55, 0.6), 1.8)
		VFX.sparks(level, land + Vector3(0, 0.2, 0), Color("b2ff59"), 30, 6.0, 0.5, 0.05, -12.0, Vector3.UP, 75.0)
		VFX.flash(level, land + Vector3(0, 1.0, 0), Color("76ff03"), 5.0, 6.0, 0.35)
		level.player.shake(0.3)
	tw.tween_callback(on_land)
	turret_t = 12.0
	turret_fire = 0.5

func _turret_update(delta: float) -> void:
	var head: Node3D = turret.get_node("Head")
	var tp := turret.global_position + Vector3(0, 0.9, 0)
	var best = null
	var bd := 20.0
	for rb in _robots_near(tp, 20.0):
		var d: float = rb.global_position.distance_to(tp)
		if d < bd and level.los(tp, rb.global_position + Vector3(0, 1.0, 0)):
			bd = d
			best = rb
	if best == null:
		head.rotation.y += delta * 0.8
		return
	var to: Vector3 = best.global_position - turret.global_position
	head.rotation.y = lerp_angle(head.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 10.0))
	turret_fire -= delta
	if turret_fire <= 0.0:
		turret_fire = 0.45
		var aim: Vector3 = best.global_position + Vector3(0, best.bar_h * 0.45, 0)
		var muzzle := head.global_position + head.global_transform.basis.z * 0.92
		VFX.beam(level, muzzle, aim, Color("76ff03"), 0.045, 0.16)
		VFX.flash(level, muzzle, Color("76ff03"), 3.0, 4.0, 0.12)
		VFX.sparks(level, aim, Color("b2ff59"), 12, 5.0, 0.35, 0.05, -8.0, (muzzle - aim).normalized(), 60.0)
		head.position.z = -0.08
		head.create_tween().tween_property(head, "position:z", 0.0, 0.2)
		best.take_damage(14.0)

func _explode_turret() -> void:
	if turret == null:
		return
	var tp := turret.global_position + Vector3(0, 0.8, 0)
	level._explosion(tp, Color("76ff03"), 3.0)
	VFX.sparks(level, tp, Color("b2ff59"), 36, 9.0, 0.7, 0.07, -12.0)
	VFX.shockwave(level, turret.global_position, Color("76ff03"), 3.5, 0.35)
	turret.queue_free()
	turret = null

# ---------- ครูตูน: PHANTOM DASH ----------
func _dash() -> void:
	var pl = level.player
	var iv: Vector2 = level.move_input()
	var f: Vector3 = pl.forward()
	var r := Vector3(cos(pl.yaw), 0.0, -sin(pl.yaw))
	var d := r * iv.x + f * (-iv.y)
	dash_dir = d.normalized() if d.length() > 0.2 else f
	dash_t = 0.28
	invuln = 0.6
	boost_t = 4.5
	var pp: Vector3 = pl.global_position
	VFX.shockwave(level, pp, Color("ffb300"), 3.0, 0.3, 0.35)
	VFX.dust_ring(level, pp, Color(0.65, 0.58, 0.48, 0.55), 1.4)
	VFX.sparks(level, pp + Vector3(0, 0.9, 0), Color("ffd54f"), 26, 7.0, 0.4, 0.05, 0.0, -dash_dir, 25.0)
	VFX.flash(level, pp + Vector3(0, 1.0, 0), Color("ffb300"), 4.0, 6.0, 0.3)
	pl.shake(0.2)

func _afterimage() -> void:
	var pl = level.player
	var pp: Vector3 = pl.global_position
	# เงาร่างแบบโฮโลแกรม (fresnel) ทิ้งไว้ตามทาง + เส้นความเร็ว
	var m := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.75
	m.mesh = cap
	var mt := VFX.fresnel_mat(Color("ffb300"), 10.0, 1.6, 0.08)
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(m)
	m.global_position = pp + Vector3(0, 0.9, 0)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(0.5, 1.05, 0.5), 0.35)
	tw.parallel().tween_method(func(x: float): mt.set_shader_parameter("fade", x), 1.0, 0.0, 0.35)
	tw.tween_callback(m.queue_free)
	for k in 3:
		var o := Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 1.7), randf_range(-0.4, 0.4))
		VFX.beam(level, pp + o, pp + o - dash_dir * randf_range(2.0, 3.5), Color("ffd54f"), 0.015, 0.2)
