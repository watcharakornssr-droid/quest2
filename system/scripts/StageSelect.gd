class_name StageSelect
extends Control
## หน้าเลือกด่าน: การ์ด 4 ใบ ดาว เหรียญ/เพชร ตัวละคร 3D หันหน้ามา และปุ่มเริ่มเกมมุมขวาล่าง

var main
var sel := 0
var cards: HBoxContainer
var go_btn: Button
var hero_root: Node3D
var hero_t := 0.0

const ART := ["res://assets/img/select_a1.jpg", "res://assets/img/select_a2.jpg", "res://assets/img/select_a3.jpg", "res://assets/img/select_a2.jpg"]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sel = mini(int(Game.save["u"]), 3)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/img/select_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.42, 0.45, 0.55)
	add_child(bg)
	var vg := ColorRect.new()
	vg.color = Color(0, 0, 0, 0.25)
	vg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(vg)
	_build_hero()
	# หัวข้อ
	var title := PanelContainer.new()
	title.add_theme_stylebox_override("panel", UI.sbox(Color("071a38"), Color("5ae8ff"), 3, 18))
	UI.place(title, (0.5), 0.0, (0.5), 0.0, (-260), (16), (260), 0.0)
	add_child(title)
	var tv := VBoxContainer.new()
	title.add_child(tv)
	var t1 := UI.label("SELECT STAGE", 44, Color("6ff0ff"))
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(t1)
	var t2 := UI.label("เลือกด่านที่ต้องการเล่น", 18)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(t2)
	# เหรียญ / เพชร / ตั้งค่า
	var cur := HBoxContainer.new()
	UI.place(cur, (1.0), 0.0, (1.0), 0.0, (-440), (22), (-20), 0.0)
	cur.alignment = BoxContainer.ALIGNMENT_END
	cur.add_theme_constant_override("separation", 14)
	add_child(cur)
	cur.add_child(_pill("EXP", str(Game.xp), Color("ffb300")))
	cur.add_child(_pill("★", str(Game.total_stars()), Color("3aa0ff")))
	cur.add_child(UI.button("ตั้งค่า", func(): UI.settings_dialog(self), 18))
	var who := UI.label(("ADMIN · " if Game.admin else "ผู้เล่น: ") + Game.user + ("  ☁ ซิงก์กับ Supabase" if Supabase.logged_in() else ""), 16)
	who.autowrap_mode = TextServer.AUTOWRAP_OFF
	who.position = Vector2(34, 150)
	add_child(who)
	# การ์ดด่าน
	cards = HBoxContainer.new()
	UI.place(cards, (0.21), (0.2), (0.97), (0.86), 0.0, 0.0, 0.0, 0.0)
	cards.add_theme_constant_override("separation", 16)
	add_child(cards)
	_render_cards()
	# ปุ่มล่าง
	var back := UI.button("‹ ออกจากระบบ", _logout, 22)
	UI.place(back, 0.0, (1.0), 0.0, (1.0), (20), (-74), (210), (-16))
	add_child(back)
	go_btn = UI.gold_button("ต่อไป ▶", func(): main.show_chars(sel), 26)
	UI.place(go_btn, (1.0), (1.0), (1.0), (1.0), (-240), (-78), (-20), (-16))
	add_child(go_btn)

func _logout() -> void:
	if Supabase.logged_in():
		await Supabase.sign_out()
	main.show_login()

func _pill(icon: String, val: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.sbox(Color("0b2552"), col, 2, 30))
	p.custom_minimum_size = Vector2(130, 44)
	var hb := HBoxContainer.new()
	p.add_child(hb)
	var ic := UI.label(icon, 20, col)
	ic.autowrap_mode = TextServer.AUTOWRAP_OFF
	hb.add_child(ic)
	var l := UI.label(val, 24)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(l)
	return p

func _render_cards() -> void:
	for c in cards.get_children():
		c.queue_free()
	var st: Array = Game.save["st"]
	for i in 4:
		var locked := i > int(Game.save["u"])
		var on := i == sel
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border := Color("19c8ff") if on else Color("6a7480")
		card.add_theme_stylebox_override("panel", UI.sbox(Color("0a2c5a") if on else Color("1b2028"), border, 5 if on else 4, 16))
		cards.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		vb.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_child(vb)
		var tab := UI.label("ด่านสุดท้าย" if i == 3 else "ด่านที่ %d" % (i + 1), 22)
		tab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(tab)
		var art := TextureRect.new()
		art.texture = load(ART[i])
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art.custom_minimum_size = Vector2(0, 120)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if locked:
			art.modulate = Color(0.5, 0.5, 0.55)
		elif i == 3:
			art.modulate = Color(1.0, 0.55, 0.55)
		vb.add_child(art)
		if locked or i == 3:
			var ic := UI.label("ล็อก" if locked else "AI KING", 40)
			ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art.add_child(ic)
		var nm := UI.label(Game.CITY_NAMES[i], 22)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nm)
		var tp := UI.label(Game.CITY_TOPICS[i], 13, Color(1, 1, 1, 0.7))
		tp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(tp)
		var s := int(st[i])
		var stars := RichTextLabel.new()
		stars.bbcode_enabled = true
		stars.fit_content = true
		stars.scroll_active = false
		stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stars.add_theme_font_size_override("normal_font_size", 26)
		var sb := "[center]"
		for n in 3:
			sb += "[color=#ffc61a]★[/color]" if n < s else "[color=#5b6270]★[/color]"
		stars.text = sb + "[/center]"
		vb.add_child(stars)
		if locked:
			var lk := UI.label("ปลดล็อคเมื่อผ่านด่านที่ %d" % i, 14, Color("cfd6e0"))
			lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(lk)
		elif on:
			var idx := i
			vb.add_child(UI.button("▶ เริ่มภารกิจ", func(): main.show_chars(idx), 20))
		else:
			var tap := UI.label("แตะเพื่อเลือกด่าน", 14, Color("cfd6e0"))
			tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(tap)
		var ci := i
		var on_input := func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_pick(ci)
		card.gui_input.connect(on_input)

func _pick(i: int) -> void:
	if i > int(Game.save["u"]):
		return
	sel = i
	call_deferred("_render_cards")

# ---------- ตัวละคร 3D หันหน้ามาทางผู้เล่น ----------
func _build_hero() -> void:
	var sv := SubViewport.new()
	var svc := UI.viewport_rect(sv)
	UI.place(svc, 0.0, (0.3), (0.24), (1.0), 0.0, 0.0, 0.0, 0.0)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.position = Vector3(0, 1.15, 5.6)
	sv.add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))
	var key := DirectionalLight3D.new()
	key.light_color = Color("fff0dd")
	key.light_energy = 1.6
	key.rotation = Vector3(-0.6, 0.5, 0)
	sv.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("38d0ff")
	rim.light_energy = 1.3
	rim.rotation = Vector3(-0.3, PI + 0.6, 0)
	sv.add_child(rim)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8aa0c8")
	e.ambient_light_energy = 0.7
	env.environment = e
	sv.add_child(env)
	var s := Models.actor(Game.char_model())
	hero_root = Node3D.new()
	var r: Node3D = s["root"]
	r.scale = Vector3.ONE * 1.02
	hero_root.add_child(r)
	sv.add_child(hero_root)
	Models.attach_weapon(s, 3)

func _process(delta: float) -> void:
	hero_t += delta
	if hero_root != null:
		var mx := get_viewport().get_mouse_position().x / maxf(1.0, get_viewport_rect().size.x)
		hero_root.rotation.y = sin(hero_t * 0.5) * 0.15 + (mx - 0.3) * 0.5
		hero_root.position.y = sin(hero_t * 1.6) * 0.012
