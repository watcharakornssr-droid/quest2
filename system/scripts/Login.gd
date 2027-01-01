class_name Login
extends Control
## หน้าล็อกอิน: ใช้ภาพอ้างอิงเป็นพื้นหลัง แล้ววางช่องกรอก/ปุ่มทับตำแหน่งในภาพ
## ใช้ Supabase Auth (อีเมล/รหัสผ่าน) ถ้าตั้งค่าไว้ ไม่งั้นใช้บัญชีในเครื่อง
## บัญชี admin ใช้ได้เสมอแบบออฟไลน์

var main
var box: Control
var u_edit: LineEdit
var p_edit: LineEdit
var msg: Label
var remember: CheckBox
var busy := false
var cloud := false

const W := 1672.0
const H := 941.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("05080f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var blur := TextureRect.new()
	blur.texture = load("res://assets/img/login_bg.jpg")
	blur.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	blur.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.modulate = Color(0.35, 0.35, 0.4)
	add_child(blur)
	var arc := AspectRatioContainer.new()
	arc.ratio = W / H
	arc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(arc)
	box = Control.new()
	arc.add_child(box)
	var tr := TextureRect.new()
	tr.texture = blur.texture
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(tr)
	cloud = Supabase.configured()
	_build_form()
	_place(_invisible_button(func(): UI.settings_dialog(self)), 1527, 12, 52, 55)
	_place(_invisible_button(func(): pass), 1598, 12, 57, 55)
	var rem := _load_remember()
	u_edit.text = rem
	if WebField.needed():
		pass # จอสัมผัส: รอให้ผู้เล่นแตะช่องเอง คีย์บอร์ดถึงจะขึ้น
	elif rem != "":
		p_edit.call_deferred("grab_focus")
	else:
		u_edit.call_deferred("grab_focus")
	var link: Dictionary = Supabase.take_link() if cloud else {}
	if link.get("type", "") == "recovery" and link.has("access_token"):
		_new_password(link["access_token"])
	elif link.has("access_token"):
		_say("ยืนยันอีเมลแล้ว เข้าสู่ระบบได้เลย", Color("9dff9d"))
	elif link.has("error_description"):
		_say("ลิงก์ในอีเมลหมดอายุหรือใช้ไปแล้ว ขอลิงก์ใหม่อีกครั้ง")
	elif not cloud:
		_say("โหมดออฟไลน์ (ยังไม่ได้ตั้งค่า Supabase)", Color("8aa3c4"))
	elif Supabase.has_saved_session():
		_auto_login()
	else:
		_check_cloud()

func _say(t: String, col: Color = Color("ffd54f")) -> void:
	msg.add_theme_color_override("font_color", col)
	msg.text = t

## ตรวจการเชื่อมต่อ Supabase ตอนเปิดหน้าล็อกอิน
func _check_cloud() -> void:
	_say("กำลังเชื่อมต่อ Supabase...", Color("9fd8ff"))
	var r: Dictionary = await Supabase.check_connection()
	if not is_instance_valid(msg) or busy:
		return
	if r["ok"]:
		_say("☁ เชื่อมต่อ Supabase แล้ว", Color("9dff9d"))
	else:
		_say(r["error"])

func _auto_login() -> void:
	busy = true
	_say("กำลังเข้าสู่ระบบอัตโนมัติ...", Color("9fd8ff"))
	var r: Dictionary = await Supabase.restore_session()
	busy = false
	if r["ok"]:
		await _enter_cloud()
	else:
		_say("เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง")

## โหลดเซฟจากคลาวด์แล้วเข้าหน้าเลือกด่าน
func _enter_cloud() -> void:
	busy = true
	_say("กำลังโหลดข้อมูลผู้เล่น...", Color("9fd8ff"))
	var r: Dictionary = await Supabase.load_save()
	busy = false
	if not r["ok"]:
		# ห้ามเข้าเกมต่อ ไม่งั้นเซฟว่างในเครื่องนี้จะทับเซฟบนคลาวด์
		_say("โหลดเซฟไม่ได้ กดเข้าสู่ระบบอีกครั้ง")
		return
	Game.enter_cloud(Supabase.display_name(), r["save"])
	main.show_select()

## แผงล็อกอินจริง: ปิดทับฟอร์มที่วาดไว้ในภาพพื้นหลังทั้งหมด แล้ววางช่องกรอก/ปุ่ม/ข้อความเป็นของจริงทั้งหมด
func _build_form() -> void:
	var panel := PanelContainer.new()
	var st := UI.sbox(Color(0.03, 0.06, 0.13, 1.0), UI.CYAN, 3, 18)
	st.shadow_color = Color(0.1, 0.75, 1.0, 0.45)
	st.shadow_size = 16
	st.content_margin_left = 34
	st.content_margin_right = 34
	st.content_margin_top = 20
	st.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", st)
	_place(panel, 532, 320, 611, 580)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 9)
	panel.add_child(vb)

	var title := UI.label("เข้าสู่ระบบ", 28, UI.CYAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var sub := UI.label("ยินดีต้อนรับสู่ Quest Survival", 15, Color("8aa3c4"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	u_edit = UI.line_edit("อีเมล" if cloud else "ชื่อผู้ใช้ หรือ อีเมล")
	vb.add_child(u_edit)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	vb.add_child(prow)
	p_edit = UI.line_edit("รหัสผ่าน", true)
	p_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(p_edit)
	var eye := UI.button("แสดง", Callable(), 15)
	eye.custom_minimum_size = Vector2(70, 0)
	eye.pressed.connect(func():
		p_edit.secret = not p_edit.secret
		eye.text = "แสดง" if p_edit.secret else "ซ่อน")
	prow.add_child(eye)
	p_edit.text_submitted.connect(func(_t): _do_login())
	u_edit.text_submitted.connect(func(_t): p_edit.grab_focus())

	var row := HBoxContainer.new()
	vb.add_child(row)
	remember = CheckBox.new()
	remember.text = "จดจำฉันไว้"
	remember.button_pressed = true
	remember.focus_mode = Control.FOCUS_NONE
	remember.add_theme_font_size_override("font_size", 15)
	row.add_child(remember)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var forgot := LinkButton.new()
	forgot.text = "ลืมรหัสผ่าน?"
	forgot.focus_mode = Control.FOCUS_NONE
	forgot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	forgot.add_theme_font_size_override("font_size", 15)
	forgot.add_theme_color_override("font_color", Color("9fd8ff"))
	forgot.add_theme_color_override("font_hover_color", Color("ffd54f"))
	forgot.pressed.connect(_forgot)
	row.add_child(forgot)

	vb.add_child(_login_button("เข้าสู่ระบบ", _do_login))

	msg = UI.label("", 15, Color("ffd54f"))
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.custom_minimum_size = Vector2(0, 22)
	vb.add_child(msg)

	var line := HSeparator.new()
	var ls := StyleBoxLine.new()
	ls.color = Color("1f4a75")
	ls.thickness = 2
	line.add_theme_stylebox_override("separator", ls)
	vb.add_child(line)
	var reg_row := HBoxContainer.new()
	reg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	reg_row.add_theme_constant_override("separation", 10)
	vb.add_child(reg_row)
	var ask := UI.label("ยังไม่มีบัญชี?", 15, Color("8aa3c4"))
	ask.autowrap_mode = TextServer.AUTOWRAP_OFF
	ask.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reg_row.add_child(ask)
	var reg := UI.button("สมัครสมาชิก", _register, 16)
	reg.custom_minimum_size = Vector2(150, 38)
	reg_row.add_child(reg)

## ปุ่มเข้าสู่ระบบแบบไล่สีทอง มีแสงเงาเรืองรอบปุ่ม แถบเงาวาว และเอฟเฟกต์ตอนชี้/กด
func _login_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var mk := func(border: Color, glow: float) -> StyleBoxFlat:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("ffb300")
		st.set_corner_radius_all(28)
		st.set_border_width_all(2)
		st.border_color = border
		st.shadow_color = Color(1.0, 0.7, 0.1, glow)
		st.shadow_size = 14
		st.anti_aliasing = true
		return st
	b.add_theme_stylebox_override("normal", mk.call(Color("fff1b8"), 0.35))
	b.add_theme_stylebox_override("hover", mk.call(Color.WHITE, 0.7))
	b.add_theme_stylebox_override("pressed", mk.call(Color("ffe082"), 0.2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# ไล่สีจากทองอ่อนด้านบนไปส้มเข้มด้านล่าง
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color("ffe57f"), Color("ffb300"), Color("e65100")])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var fill := TextureRect.new()
	fill.texture = gt
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(fill)
	# แถบเงาวาวครึ่งบน
	var shine := ColorRect.new()
	shine.color = Color(1, 1, 1, 0.22)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(shine, 0.0, 0.0, 1.0, 0.45, 6, 3, -6, 0)
	b.add_child(shine)
	# แสงวิ่งผ่านปุ่มเป็นระยะ
	var sweep := ColorRect.new()
	sweep.color = Color(1, 1, 1, 0.35)
	sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sweep.size = Vector2(26, 90)
	sweep.rotation = 0.35
	b.add_child(sweep)
	var lbl := Label.new()
	lbl.text = "★  " + text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color("3a1c00"))
	lbl.add_theme_color_override("font_outline_color", Color(1, 0.95, 0.75, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(lbl)
	b.pivot_offset = Vector2.ZERO
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	var tw_to := func(sc: float, br: float) -> void:
		var tw := b.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(sc, sc), 0.16)
		tw.tween_property(fill, "modulate", Color(br, br, br), 0.16)
	b.mouse_entered.connect(func(): tw_to.call(1.03, 1.12))
	b.mouse_exited.connect(func(): tw_to.call(1.0, 1.0))
	b.button_down.connect(func(): tw_to.call(0.97, 0.88))
	b.button_up.connect(func(): tw_to.call(1.03, 1.12))
	b.pressed.connect(cb)
	var loop := b.create_tween().set_loops()
	loop.tween_callback(func(): sweep.position = Vector2(-60, -20))
	loop.tween_property(sweep, "position:x", 900.0, 1.1).set_trans(Tween.TRANS_SINE)
	loop.tween_interval(2.2)
	return b

func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	UI.place(c, (x / W), (y / H), ((x + w) / W), ((y + h) / H), (0), (0), (0), (0))
	box.add_child(c)

func _invisible_button(cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := UI.sbox(Color(1, 0.84, 0.3, 0.12), Color(1, 0.84, 0.3, 0.6), 2, 12)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b

func _load_remember() -> String:
	if FileAccess.file_exists("user://remember.txt"):
		return FileAccess.get_file_as_string("user://remember.txt").strip_edges()
	return ""

func _do_login() -> void:
	if busy:
		return
	var name := u_edit.text.strip_edges()
	if not cloud or name.to_lower() == "admin":
		var err: String = Game.login(name, p_edit.text)
		if err != "":
			_say(err)
			return
		_save_remember(name)
		main.show_select()
		return
	if name == "" or p_edit.text == "":
		_say("กรอกอีเมลและรหัสผ่านก่อน")
		return
	if not name.contains("@"):
		_say("กรุณาใช้อีเมลในการเข้าสู่ระบบ")
		return
	busy = true
	_say("กำลังเข้าสู่ระบบ...", Color("9fd8ff"))
	var r: Dictionary = await Supabase.sign_in(name, p_edit.text, remember.button_pressed)
	busy = false
	if not r["ok"]:
		_say(r["error"])
		return
	_save_remember(name)
	await _enter_cloud()

func _save_remember(name: String) -> void:
	var f := FileAccess.open("user://remember.txt", FileAccess.WRITE)
	f.store_string(name if remember.button_pressed else "")

func _register() -> void:
	var vb := UI.dialog(self, "สมัครสมาชิก")
	var nm: LineEdit = UI.line_edit("ชื่อที่แสดงในเกม") if cloud else null
	var nu := UI.line_edit("อีเมล" if cloud else "ชื่อผู้ใช้ หรือ อีเมล")
	var np := UI.line_edit("รหัสผ่าน (อย่างน้อย %d ตัว)" % (6 if cloud else 4), true)
	var nq := UI.line_edit("ยืนยันรหัสผ่าน", true)
	var m := UI.label("", 16, Color("ffd54f"))
	for c in [nm, nu, np, nq, m]:
		if c != null:
			vb.add_child(c)
	var ok_cb := func():
		if not cloud:
			var e: String = Game.register(nu.text, np.text, nq.text)
			if e != "":
				m.text = e
				return
			UI.close_dialog(vb)
			u_edit.text = nu.text.strip_edges()
			p_edit.text = ""
			_say("สมัครสำเร็จ! กรอกรหัสผ่านแล้วเข้าสู่ระบบ", Color("9dff9d"))
			return
		var mail: String = nu.text.strip_edges()
		if nm.text.strip_edges() == "":
			m.text = "กรอกชื่อที่แสดงในเกม"
			return
		if not mail.contains("@"):
			m.text = "กรอกอีเมลให้ถูกต้อง"
			return
		if np.text.length() < 6:
			m.text = "รหัสผ่านอย่างน้อย 6 ตัวอักษร"
			return
		if np.text != nq.text:
			m.text = "รหัสผ่านไม่ตรงกัน"
			return
		m.add_theme_color_override("font_color", Color("9fd8ff"))
		m.text = "กำลังสมัครสมาชิก..."
		var r: Dictionary = await Supabase.sign_up(mail, np.text, nm.text)
		if not is_instance_valid(m):
			return
		if not r["ok"]:
			m.add_theme_color_override("font_color", Color("ffd54f"))
			m.text = r["error"]
			return
		UI.close_dialog(vb)
		u_edit.text = mail
		p_edit.text = ""
		if r.get("needs_confirm", false):
			_say("สมัครสำเร็จ! เปิดลิงก์ยืนยันในอีเมล แล้วกลับมาเข้าสู่ระบบ", Color("9dff9d"))
		else:
			_say("สมัครสำเร็จ! กรอกรหัสผ่านแล้วเข้าสู่ระบบ", Color("9dff9d"))
	vb.add_child(UI.button("สมัครสมาชิก", ok_cb))
	vb.add_child(UI.button("ปิด", func(): UI.close_dialog(vb)))

## มาจากลิงก์ "ลืมรหัสผ่าน" ในอีเมล
func _new_password(token: String) -> void:
	var vb := UI.dialog(self, "ตั้งรหัสผ่านใหม่")
	var np := UI.line_edit("รหัสผ่านใหม่ (อย่างน้อย 6 ตัว)", true)
	var nq := UI.line_edit("ยืนยันรหัสผ่านใหม่", true)
	var m := UI.label("", 16, Color("ffd54f"))
	for c in [np, nq, m]:
		vb.add_child(c)
	var ok_cb := func():
		if np.text.length() < 6:
			m.text = "รหัสผ่านอย่างน้อย 6 ตัวอักษร"
			return
		if np.text != nq.text:
			m.text = "รหัสผ่านไม่ตรงกัน"
			return
		m.text = "กำลังบันทึก..."
		var r: Dictionary = await Supabase.set_password(token, np.text)
		if not is_instance_valid(m):
			return
		if not r["ok"]:
			m.text = r["error"]
			return
		UI.close_dialog(vb)
		_say("ตั้งรหัสผ่านใหม่แล้ว เข้าสู่ระบบได้เลย", Color("9dff9d"))
	vb.add_child(UI.button("บันทึกรหัสผ่านใหม่", ok_cb))
	vb.add_child(UI.button("ปิด", func(): UI.close_dialog(vb)))

func _forgot() -> void:
	var vb := UI.dialog(self, "ลืมรหัสผ่าน")
	if cloud:
		vb.add_child(UI.label("กรอกอีเมลที่ใช้สมัคร ระบบจะส่งลิงก์ตั้งรหัสผ่านใหม่ไปให้", 16))
		var ne := UI.line_edit("อีเมล")
		ne.text = u_edit.text.strip_edges()
		var me := UI.label("", 16, Color("ffd54f"))
		vb.add_child(ne)
		vb.add_child(me)
		var send_cb := func():
			if not ne.text.contains("@"):
				me.text = "กรอกอีเมลให้ถูกต้อง"
				return
			me.text = "กำลังส่ง..."
			var r: Dictionary = await Supabase.send_reset(ne.text)
			if not is_instance_valid(me):
				return
			if not r["ok"]:
				me.text = r["error"]
				return
			UI.close_dialog(vb)
			_say("ส่งลิงก์ตั้งรหัสผ่านใหม่ไปที่อีเมลแล้ว", Color("9dff9d"))
		vb.add_child(UI.button("ส่งลิงก์ตั้งรหัสผ่านใหม่", send_cb))
		vb.add_child(UI.button("ปิด", func(): UI.close_dialog(vb)))
		return
	vb.add_child(UI.label("ข้อมูลบัญชีเก็บอยู่ในเครื่องนี้ ใส่ชื่อผู้ใช้และรหัสผ่านใหม่เพื่อตั้งรหัสใหม่", 16))
	var nu := UI.line_edit("ชื่อผู้ใช้")
	var np := UI.line_edit("รหัสผ่านใหม่", true)
	var m := UI.label("", 16, Color("ffd54f"))
	for c in [nu, np, m]:
		vb.add_child(c)
	var ok_cb := func():
		var e: String = Game.reset_password(nu.text, np.text)
		if e != "":
			m.text = e
			return
		UI.close_dialog(vb)
		_say("ตั้งรหัสผ่านใหม่แล้ว เข้าสู่ระบบได้เลย", Color("9dff9d"))
	vb.add_child(UI.button("ตั้งรหัสผ่านใหม่", ok_cb))
	vb.add_child(UI.button("ปิด", func(): UI.close_dialog(vb)))
