class_name CharSelect
extends Control
## หน้าเลือกตัวละคร: ตัวอย่าง 3D หมุนได้ (ลากเมาส์/นิ้ว) การ์ดตัวละคร 4 ใบ และปุ่มเริ่มเกมมุมขวาล่าง

var main
var stage := 0
var sel := 0
var sv: SubViewport
var turn: Node3D
var hero: Node3D
var hero_anim: AnimationPlayer
var yaw := 0.0
var spin := 0.0
var dragging := false
var wave_t := 0.0
var name_lbl: Label
var role_lbl: Label
var desc_lbl: Label
var skill_name_lbl: Label
var skill_desc_lbl: Label
var cards: HBoxContainer
var accent: Panel

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sel = Game.char_index()
	var bg := TextureRect.new()
	bg.texture = load("res://assets/img/select_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.32, 0.35, 0.45)
	add_child(bg)
	var vg := ColorRect.new()
	vg.color = Color(0.0, 0.02, 0.06, 0.35)
	vg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(vg)
	# หัวข้อ
	var title := PanelContainer.new()
	title.add_theme_stylebox_override("panel", UI.sbox(Color("071a38"), Color("5ae8ff"), 3, 18))
	UI.place(title, 0.5, 0.0, 0.5, 0.0, -260, 16, 260, 0)
	add_child(title)
	var tv := VBoxContainer.new()
	title.add_child(tv)
	var t1 := UI.label("SELECT CHARACTER", 40, Color("6ff0ff"))
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(t1)
	var t2 := UI.label("เลือกตัวละครที่จะใช้หนีจากเมือง AI", 18)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(t2)
	var st := UI.label("ด่าน: " + Game.CITY_NAMES[stage], 18, Color("ffc61a"))
	st.autowrap_mode = TextServer.AUTOWRAP_OFF
	st.position = Vector2(28, 30)
	add_child(st)
	_build_preview()
	# ข้อมูลตัวละคร
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UI.sbox(Color(0.03, 0.09, 0.2, 0.88), Color("19c8ff"), 3, 16))
	UI.place(info, 0.5, 0.16, 0.97, 0.5, 0, 0, 0, 0)
	add_child(info)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 4)
	info.add_child(iv)
	accent = Panel.new()
	accent.custom_minimum_size = Vector2(0, 5)
	iv.add_child(accent)
	name_lbl = UI.label("", 34, Color.WHITE)
	iv.add_child(name_lbl)
	role_lbl = UI.label("", 22, Color("6ff0ff"))
	iv.add_child(role_lbl)
	desc_lbl = UI.label("", 18, Color("d6dde8"))
	iv.add_child(desc_lbl)
	skill_name_lbl = UI.label("", 20, Color("ffc61a"))
	iv.add_child(skill_name_lbl)
	skill_desc_lbl = UI.label("", 16, Color("cfe8ff"))
	skill_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	iv.add_child(skill_desc_lbl)
	# การ์ด
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	UI.place(cards, 0.5, 0.53, 0.97, 0.87, 0, 0, 0, 0)
	add_child(cards)
	# ปุ่มล่าง
	var back := UI.button("‹ กลับ", func(): main.show_select(), 26)
	UI.place(back, 0.0, 1.0, 0.0, 1.0, 20, -74, 210, -16)
	add_child(back)
	var go := UI.gold_button("เริ่มเกม ▶", _start, 26)
	UI.place(go, 1.0, 1.0, 1.0, 1.0, -240, -78, -20, -16)
	add_child(go)
	_render_cards()
	_show(sel, false)

func _start() -> void:
	Game.save["ch"] = sel
	Game.persist()
	main.start_level(stage)

# ---------- ตัวอย่าง 3D ----------
func _build_preview() -> void:
	sv = SubViewport.new()
	var svc := UI.viewport_rect(sv)
	UI.place(svc, 0.02, 0.13, 0.48, 0.9, 0, 0, 0, 0)
	svc.mouse_filter = Control.MOUSE_FILTER_STOP
	svc.gui_input.connect(_preview_input)
	add_child(svc)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.25, 4.3)
	sv.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0))
	var key := DirectionalLight3D.new()
	key.light_color = Color("fff0dd")
	key.light_energy = 1.5
	key.rotation = Vector3(-0.55, 0.45, 0)
	key.shadow_enabled = true
	sv.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("38d0ff")
	rim.light_energy = 1.4
	rim.rotation = Vector3(-0.25, PI + 0.5, 0)
	sv.add_child(rim)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8aa0c8")
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	env.environment = e
	sv.add_child(env)
	# แท่นยืนเรืองแสง
	var base := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.75
	cy.bottom_radius = 0.82
	cy.height = 0.12
	base.mesh = cy
	base.position.y = -0.06
	base.material_override = Models.mat(Color("1c2430"), 0.6, 0.35)
	sv.add_child(base)
	var ring := MeshInstance3D.new()
	var tr := TorusMesh.new()
	tr.inner_radius = 0.76
	tr.outer_radius = 0.8
	ring.mesh = tr
	ring.position.y = 0.005
	ring.material_override = Models.glow(Color("19c8ff"), 2.5)
	sv.add_child(ring)
	turn = Node3D.new()
	sv.add_child(turn)
	var prev := UI.button("‹", func(): _show(sel - 1), 34)
	UI.place(prev, 0.02, 0.5, 0.02, 0.5, 0, -34, 60, 34)
	add_child(prev)
	var nxt := UI.button("›", func(): _show(sel + 1), 34)
	UI.place(nxt, 0.48, 0.5, 0.48, 0.5, -60, -34, 0, 34)
	add_child(nxt)
	var hint := UI.label("ลากเพื่อหมุนดูรอบตัว", 15, Color(1, 1, 1, 0.6))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(hint, 0.02, 0.9, 0.48, 0.9, 0, -4, 0, 20)
	add_child(hint)

func _preview_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		dragging = ev.pressed
	elif ev is InputEventScreenTouch:
		dragging = ev.pressed
	elif ev is InputEventMouseMotion and dragging:
		spin = ev.relative.x * 0.012
		yaw += spin
	elif ev is InputEventScreenDrag:
		spin = ev.relative.x * 0.012
		yaw += spin

func _show(i: int, wave: bool = true) -> void:
	sel = (i + Game.CHARACTERS.size()) % Game.CHARACTERS.size()
	var c: Dictionary = Game.CHARACTERS[sel]
	if hero != null:
		hero.queue_free()
	var a := Models.actor(c["model"])
	hero = a["root"]
	hero_anim = a["anim"]
	turn.add_child(hero)
	if wave and hero_anim != null:
		hero_anim.play("Wave", 0.0)
		wave_t = 1.8
	name_lbl.text = c["name"]
	role_lbl.text = c["role"]
	desc_lbl.text = c["desc"]
	var sk: Dictionary = c["skill"]
	skill_name_lbl.text = "สกิล: %s  (กด R · คูลดาวน์ %d วินาที)" % [sk["name"], int(sk["cd"])]
	skill_desc_lbl.text = sk["desc"]
	accent.add_theme_stylebox_override("panel", UI.sbox(c["color"], c["color"], 0, 3))
	_render_cards()

func _render_cards() -> void:
	if cards == null:
		return
	for k in cards.get_children():
		k.queue_free()
	for i in Game.CHARACTERS.size():
		var c: Dictionary = Game.CHARACTERS[i]
		var on := i == sel
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UI.sbox(Color("0a2c5a") if on else Color("1b2028"), c["color"] if on else Color("6a7480"), 5 if on else 3, 14))
		cards.add_child(card)
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_PASS
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)
		var pic := TextureRect.new()
		pic.texture = load("res://assets/img/char_%d.png" % i)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pic.custom_minimum_size = Vector2(0, 90)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not on:
			pic.modulate = Color(0.7, 0.72, 0.78)
		vb.add_child(pic)
		var nm := UI.label(c["name"], 20, Color.WHITE if on else Color("cfd6e0"))
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nm)
		var rl := UI.label(c["role"], 13, c["color"])
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(rl)
		var ci := i
		var on_input := func(ev: InputEvent):
			if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
				if ci != sel:
					call_deferred("_show", ci)
		card.gui_input.connect(on_input)

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_left"):
		_show(sel - 1)
	elif ev.is_action_pressed("ui_right"):
		_show(sel + 1)
	elif ev.is_action_pressed("ui_accept"):
		_start()

func _process(delta: float) -> void:
	if not dragging:
		spin = lerpf(spin, 0.0, minf(1.0, delta * 3.0))
		yaw += spin + delta * 0.25 * (0.0 if absf(spin) > 0.002 else 1.0) * (1.0 if wave_t <= 0.0 else 0.0)
	if wave_t > 0.0:
		yaw = lerp_angle(yaw, 0.0, minf(1.0, delta * 6.0))
		wave_t -= delta
		if wave_t <= 0.0 and hero_anim != null:
			hero_anim.play("Idle", 0.4)
	turn.rotation.y = yaw
