class_name Player
extends CharacterBody3D
## ผู้เล่น: เดิน วิ่ง กระโดด กล้องบุคคลที่ 3 (SpringArm3D) และท่าทางตัวละคร

var level
var yaw := PI
var look := -0.25
var rig: Node3D
var arm: SpringArm3D
var cam: Camera3D
var shake_amt := 0.0

## กล้องสั่น (ใช้ตอนสกิล/ระเบิด)
func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)
var model: Node3D
var actor_d: Dictionary
var anim: AnimationPlayer
var weapon_node: Node3D
var cur_anim := ""
var action_t := 0.0
var air_t := 0.0
var walk := 0.0
var swing := 0.0
var zoom := 4.8
var flash: SpotLight3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.7
	max_slides = 6
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	actor_d = Models.actor(Game.char_model())
	model.add_child(actor_d["root"])
	anim = actor_d["anim"]
	set_weapon(Game.cur_weapon)
	rig = Node3D.new()
	rig.position = Vector3(0, 1.7, 0)
	add_child(rig)
	arm = SpringArm3D.new()
	arm.spring_length = zoom
	arm.margin = 0.3
	arm.collision_mask = 1
	var ss := SphereShape3D.new()
	ss.radius = 0.25
	arm.shape = ss
	arm.add_excluded_object(get_rid())
	rig.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	cam.h_offset = 0.7
	arm.add_child(cam)
	cam.position = Vector3(0, 0, zoom)
	cam.make_current()
	flash = SpotLight3D.new()
	flash.light_color = Color("fff2d8")
	flash.light_energy = 0.0
	flash.spot_range = 70.0
	flash.spot_angle = 26.0
	flash.position = Vector3(0, 1.7, -0.4)
	add_child(flash)

var holding_key := false

func hold_key() -> void:
	weapon_node = Models.attach_key(actor_d, weapon_node)
	holding_key = true
	cur_anim = ""

func set_weapon(i: int) -> void:
	holding_key = false
	weapon_node = Models.attach_weapon(actor_d, i, weapon_node)
	cur_anim = ""

func _play(n: String, blend: float = -1.0, spd: float = 1.0) -> void:
	if anim == null:
		return
	anim.speed_scale = spd
	if n != cur_anim:
		cur_anim = n
		anim.play(n, blend)

## ท่าโจมตีตามอาวุธที่ถือ (เรียกจาก Level.try_attack)
func on_attack() -> void:
	var w := Game.cur_weapon
	var n := "Shoot" if (w == 2 or w == 4) else ("Punch" if w == 0 else "Attack")
	cur_anim = ""
	_play(n, 0.05, 1.25 if w == 5 else 1.0)
	anim.seek(0.0, true)
	action_t = anim.current_animation_length / anim.speed_scale * (0.75 if n == "Shoot" else 0.92)

## ท่าไขประตู
func on_unlock() -> void:
	cur_anim = ""
	_play("Attack", 0.1, 0.9)
	swing = 1.0
	action_t = 0.6

func on_hurt() -> void:
	if action_t <= 0.0:
		cur_anim = ""
		_play("Hit", 0.05)
		action_t = 0.3

func on_dead() -> void:
	cur_anim = ""
	_play("Death", 0.1)
	action_t = 999.0

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

## หยุดนิ่ง (ใช้ตอนคัทซีน)
func halt() -> void:
	velocity = Vector3.ZERO
	action_t = 0.0
	_play("Idle", 0.2)

## ย้ายตำแหน่งและหันหน้า (ลิฟต์)
func place(p: Vector3, y: float) -> void:
	global_position = p
	velocity = Vector3.ZERO
	yaw = y
	look = -0.15
	rig.rotation.y = yaw
	arm.rotation.x = look
	model.rotation.y = yaw + PI

func look_delta(rel: Vector2) -> void:
	yaw -= rel.x * 0.003 * Game.sens
	look = clampf(look - rel.y * 0.003 * Game.sens, -1.1, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if level == null or level.ui_open:
		return
	if event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (_web_mouse() and event.button_mask != 0)):
		look_delta(event.relative)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom - 0.4, 2.5, 9.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom + 0.4, 2.5, 9.0)
		arm.spring_length = zoom

func _physics_process(delta: float) -> void:
	if level == null or level.ui_open:
		return
	var iv: Vector2 = level.move_input()
	var f := forward()
	var r := Vector3(cos(yaw), 0.0, -sin(yaw))
	var dir := r * iv.x + f * (-iv.y)
	var mag := minf(1.0, dir.length())
	if mag > 0.01:
		dir = dir.normalized()
	var sprint: bool = Input.is_action_pressed("sprint") or level.touch_sprint
	var spd: float = (9.0 if sprint else 5.5) * level.skills.speed_mul()
	velocity.x = dir.x * spd * mag
	velocity.z = dir.z * spd * mag
	if level.skills.dash_t > 0.0:
		# สกิลพุ่งทะยาน
		dir = level.skills.dash_dir
		mag = 1.0
		velocity.x = dir.x * 32.0
		velocity.z = dir.z * 32.0
	if is_on_floor():
		if Input.is_action_just_pressed("jump") or level.touch_jump:
			velocity.y = 7.0
			air_t = 0.2
			cur_anim = ""
		else:
			velocity.y = -1.0
	else:
		velocity.y -= 20.0 * delta
	level.touch_jump = false
	move_and_slide()
	if global_position.y < -60.0:
		global_position = level.spawn_pos
	rig.rotation.y = yaw
	arm.rotation.x = look
	# ท่าทางตัวละคร
	var target := model.rotation.y
	if mag > 0.05:
		target = atan2(dir.x, dir.z)
	if swing > 0.25:
		target = atan2(f.x, f.z)
	model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, 14.0 * delta))
	swing = maxf(0.0, swing - delta * 3.5)
	_animate(delta, spd * mag)
	flash.rotation = Vector3(look * 0.6, yaw, 0)
	if shake_amt > 0.0:
		shake_amt = maxf(0.0, shake_amt - delta * 2.2)
		cam.h_offset = 0.7 + randf_range(-1.0, 1.0) * shake_amt * 0.25
		cam.v_offset = randf_range(-1.0, 1.0) * shake_amt * 0.25
	elif cam.v_offset != 0.0:
		cam.h_offset = 0.7
		cam.v_offset = 0.0
	if Input.is_action_pressed("attack") and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _web_mouse()):
		level.try_attack()
	if level.touch_attack:
		level.try_attack()

## เลือกท่าทาง: ยืน เดิน วิ่ง กระโดด (ถือปืนจะยกปืนเล็งตลอด)
func _animate(delta: float, v: float) -> void:
	if anim == null:
		return
	air_t = 0.0 if is_on_floor() else air_t + delta
	if action_t > 0.0:
		action_t -= delta
		return
	var gun := Game.cur_weapon == 2 or Game.cur_weapon == 4
	var sfx := "Gun" if gun else ""
	if air_t > 0.18:
		_play("Jump", 0.12)
	elif v > 6.8:
		_play("Run" + sfx, 0.15, clampf(v / 7.5, 0.8, 1.35))
	elif v > 0.4:
		_play("Run" + sfx if v > 3.5 else "Walk" + sfx, 0.18, clampf(v / (6.5 if v > 3.5 else 2.2), 0.6, 1.2))
	else:
		_play("Idle" + sfx, 0.2)

## บนเว็บ บางเบราว์เซอร์ไม่ยอมล็อกเมาส์: ให้กดเมาส์ค้างแล้วลากเพื่อหมุนกล้องแทน
func _web_mouse() -> bool:
	return OS.has_feature("web") and not Game.is_touch
