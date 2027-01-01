class_name Robot
extends CharacterBody3D
## หุ่นยนต์ศัตรู: ลาดตระเวน มองเห็นผู้เล่น ไล่ล่า โจมตี มีหลอดพลังชีวิตลอยเหนือหัว

var level
var kind := 0
var hp := 100.0
var mx := 100.0
var spd := 3.0
var dmg := 6.0
var sight := 16.0
var sc := 1.0
var chase := false
var lose := 0.0
var stun := 0.0
var cd := 0.0
var wp := Vector2.ZERO
var has_wp := false
var stuck_t := 0.0
var phase := 0.0
var atk := 0.0
var flash_t := 0.0
const MODEL_NAMES := ["robot_drone", "robot_hunter", "robot_combat", "robot_boss", "robot_king"]
const MODEL_TOP := [2.75, 2.75, 3.0, 3.65, 4.05]
var model: Node3D
var anim: AnimationPlayer
var cur_anim := ""
var action_t := 0.0
var bar_root: Node3D
var bar_fg: MeshInstance3D
var bar_fg_mesh: QuadMesh
var bar_w := 1.4
var bar_h := 3.0
var mat_list: Array = []
var mat_orig: Array = []
var moving := false
var dead := false
var asleep := false   # AI King ยืนรออยู่ในห้องจนกว่าผู้เล่นจะเข้าไป

func setup(lv, k: int, p: Vector2) -> void:
	level = lv
	kind = k
	var d: Dictionary = Game.BOTS[k]
	hp = d["hp"]
	if k == 3:
		hp += 150.0 * level.city
	mx = hp
	spd = d["sp"]
	dmg = d["dm"]
	sight = d["rg"]
	sc = d["s"]
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5 * sc + 0.1
	cap.height = maxf(cap.radius * 2.0 + 0.2, 2.4 * sc)
	cs.shape = cap
	cs.position = Vector3(0, cap.height / 2.0, 0)
	add_child(cs)
	var m := Models.actor(MODEL_NAMES[k])
	model = m["root"]
	model.scale = Vector3.ONE * sc
	add_child(model)
	anim = m["anim"]
	AnimLOD.attach(anim, self, 60.0)
	bar_h = float(MODEL_TOP[k]) * sc + 0.3
	bar_w = maxf(1.3, sc * 1.5)
	_build_bar()
	_collect(model)
	position = Vector3(p.x, level.gh(p.x, p.y) + 0.05, p.y)
	rotation.y = randf() * TAU

func _bar_mat(c: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.render_priority = prio
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _build_bar() -> void:
	bar_root = Node3D.new()
	bar_root.position = Vector3(0, bar_h, 0)
	add_child(bar_root)
	var bg := QuadMesh.new()
	bg.size = Vector2(bar_w + 0.12, 0.22)
	var a := MeshInstance3D.new()
	a.mesh = bg
	a.material_override = _bar_mat(Color(0, 0, 0, 0.72), 1)
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_root.add_child(a)
	bar_fg_mesh = QuadMesh.new()
	bar_fg_mesh.size = Vector2(bar_w, 0.13)
	bar_fg = MeshInstance3D.new()
	bar_fg.mesh = bar_fg_mesh
	bar_fg.material_override = _bar_mat(Color(0.3, 1.0, 0.42), 2)
	bar_fg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_root.add_child(bar_fg)

func _update_bar(dist: float) -> void:
	var r := clampf(hp / mx, 0.0, 1.0)
	bar_root.visible = dist < 90.0 and hp > 0.0 and absf(level.player.global_position.y - global_position.y) < 3.5   # คนละชั้นไม่ต้องโชว์
	var s := clampf(dist / 20.0, 1.0, 3.0)
	bar_root.scale = Vector3(s, s, s)
	bar_fg_mesh.size = Vector2(maxf(0.001, bar_w * r), 0.13)
	bar_fg_mesh.center_offset = Vector3(-bar_w * (1.0 - r) / 2.0, 0, 0.001)
	var c := Color(0.3, 1.0, 0.42)
	if r <= 0.3:
		c = Color(1.0, 0.3, 0.3)
	elif r <= 0.6:
		c = Color(1.0, 0.84, 0.3)
	(bar_fg.material_override as StandardMaterial3D).albedo_color = c

## วัสดุของแต่ละตัวต้องแยกกัน (ไม่งั้นกะพริบพร้อมกันทั้งเมือง)
func _collect(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi: MeshInstance3D = n
		for si in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(si)
			if src is StandardMaterial3D:
				var m: StandardMaterial3D = src.duplicate()
				mi.set_surface_override_material(si, m)
				mat_list.append(m)
				mat_orig.append([m.emission_enabled, m.emission, m.emission_energy_multiplier])
	for c in n.get_children():
		_collect(c)

func _tint(col: Color, energy: float) -> void:
	for m in mat_list:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy

func _untint() -> void:
	for i in mat_list.size():
		var o: Array = mat_orig[i]
		mat_list[i].emission_enabled = o[0]
		mat_list[i].emission = o[1]
		mat_list[i].emission_energy_multiplier = o[2]

func top_pos() -> Vector3:
	return global_position + Vector3(0, bar_h, 0)

func take_damage(d: float) -> void:
	if dead:
		return
	if kind == 4 and level.shield:
		level.dmg_text(top_pos(), "บล็อก!", 4)
		level.hud.toast("เกราะ AI King! ทำเควสให้ครบทั้ง 3 ข้อก่อน")
		return
	var dd := minf(d, maxf(0.0, hp))
	var tier := 0
	if dd >= 80.0:
		tier = 3
	elif dd >= 40.0:
		tier = 2
	elif dd >= 15.0:
		tier = 1
	level.dmg_text(top_pos(), str(int(round(dd))), tier)
	hp -= d
	chase = true
	lose = 4.0
	flash_t = 0.09
	_tint(Color(1, 1, 1), 0.8)
	if hp <= 0.0:
		dead = true
		level.on_robot_died(self)
		_die()
	elif action_t <= 0.0:
		_play("Hit", 0.05)
		action_t = 0.25

## ท่าล้ม แล้วค่อยหายไป
func _die() -> void:
	collision_layer = 0
	collision_mask = 0
	bar_root.visible = false
	_untint()
	cur_anim = ""
	_play("Death", 0.08)
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(model, "scale", Vector3.ONE * sc * 0.01, 0.35)
	tw.tween_callback(queue_free)

func _play(n: String, blend: float = -1.0, spd: float = 1.0) -> void:
	if anim == null:
		return
	anim.speed_scale = spd
	if n != cur_anim:
		cur_anim = n
		anim.play(n, blend)
		if blend < 0.1:
			anim.seek(0.0, true)

func stun_for(t: float) -> void:
	stun = t
	_tint(Color(0.2, 0.4, 1.0), 0.9)

func _physics_process(delta: float) -> void:
	if level == null or level.ui_open or dead:
		return
	if asleep:
		_animate(delta)
		return
	var pp: Vector3 = level.player.global_position
	var me := global_position
	var to := Vector2(pp.x - me.x, pp.z - me.z)
	var dist := to.length()
	_update_bar(dist)
	cd -= delta
	atk = maxf(0.0, atk - delta * 3.0)
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0 and stun <= 0.0:
			_untint()
	if stun > 0.0:
		stun -= delta
		if anim != null:
			anim.speed_scale = 0.12
		if stun <= 0.0:
			_untint()
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= 20.0 * delta
		move_and_slide()
		return
	# ไกลมาก ให้หยุดคิดเพื่อประหยัดเครื่อง
	if dist > 140.0 and not chase:
		return
	var fwd := Vector2(sin(rotation.y), cos(rotation.y))
	var see := false
	if dist < sight and (dist < 7.0 or to.normalized().dot(fwd) > 0.5):
		see = level.los(me + Vector3(0, 1.5 * sc, 0), pp + Vector3(0, 1.4, 0))
	if see:
		chase = true
		lose = 4.0
	elif chase:
		lose -= delta
		if lose <= 0.0:
			chase = false
	var tgt := Vector2.ZERO
	var v := 0.0
	if chase:
		tgt = Vector2(pp.x, pp.z)
		v = spd
	else:
		var here := Vector2(me.x, me.z)
		if not has_wp or here.distance_to(wp) < 2.0 or stuck_t > 1.2:
			wp = level.free_spot(1.0)
			has_wp = true
			stuck_t = 0.0
		tgt = wp
		v = spd * 0.45
	var reach := (sc * 1.3 + 0.6) if kind > 2 else 2.8
	if chase and dist < reach:
		v = 0.0
	var dir := tgt - Vector2(me.x, me.z)
	var nd := dir.normalized() if dir.length() > 0.01 else Vector2.ZERO
	velocity.x = nd.x * v
	velocity.z = nd.y * v
	if is_on_floor():
		velocity.y = -1.0
	else:
		velocity.y -= 20.0 * delta
	if nd.length() > 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(nd.x, nd.y), minf(1.0, 8.0 * delta))
	var before := me
	move_and_slide()
	moving = v > 0.0
	if v > 0.0 and Vector2(global_position.x - before.x, global_position.z - before.z).length() < v * delta * 0.2:
		stuck_t += delta
		if chase and is_on_floor() and stuck_t > 0.4:
			velocity.y = 6.0
	else:
		stuck_t = 0.0
	if chase and dist < reach + 0.6 and cd <= 0.0:
		level.hurt_player(dmg)
		cd = 1.2
		atk = 1.0
		cur_anim = ""
		_play("Punch" if kind == 1 else "Attack", 0.06, 1.3 if kind < 3 else 1.0)
		action_t = anim.current_animation_length / anim.speed_scale * 0.9 if anim != null else 0.0
	_animate(delta)

func _animate(delta: float) -> void:
	if action_t > 0.0:
		action_t -= delta
		return
	if moving:
		var fast := chase and spd > 3.5
		_play("Run" if fast else "Walk", 0.2, clampf(spd * (1.0 if chase else 0.45) / (5.5 if fast else 2.4) / sc, 0.55, 1.6))
	else:
		_play("Idle", 0.25)
