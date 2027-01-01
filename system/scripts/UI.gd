class_name UI
extends RefCounted
## ตัวช่วยสร้างหน้าจอ (ปุ่ม กล่อง ข้อความ หน้าต่าง) ให้หน้าตาเหมือนกันทั้งเกม

const CYAN := Color("19c8ff")

## วางตำแหน่งแบบยึดขอบ (anchors) + ระยะห่าง (offsets) โดยไม่ให้ Godot คำนวณ offset ใหม่เอง
static func place(c: Control, al: float, at: float, ar: float, ab: float, ol: float = 0.0, ot: float = 0.0, orr: float = 0.0, ob: float = 0.0) -> void:
	c.set_anchor(SIDE_LEFT, al, true)
	c.set_anchor(SIDE_TOP, at, true)
	c.set_anchor(SIDE_RIGHT, ar, true)
	c.set_anchor(SIDE_BOTTOM, ab, true)
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob

static func sbox(bg: Color, border: Color = CYAN, bw: int = 2, r: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

static func style_button(b: Button, bg: Color, border: Color, fs: int) -> void:
	b.add_theme_stylebox_override("normal", sbox(bg, border))
	b.add_theme_stylebox_override("hover", sbox(bg.lightened(0.18), border.lightened(0.2)))
	b.add_theme_stylebox_override("pressed", sbox(bg.lightened(0.3), Color("ffd54f")))
	b.add_theme_stylebox_override("disabled", sbox(bg.darkened(0.5), border.darkened(0.6)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))

static func button(text: String, cb: Callable, fs: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	style_button(b, Color("10304a"), CYAN, fs)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

static func gold_button(text: String, cb: Callable, fs: int = 24) -> Button:
	var b := button(text, cb, fs)
	style_button(b, Color("ff9800"), Color("fff3c4"), fs)
	b.add_theme_color_override("font_color", Color("2a1700"))
	b.add_theme_color_override("font_hover_color", Color("2a1700"))
	b.add_theme_color_override("font_pressed_color", Color("2a1700"))
	return b

static func label(text: String, fs: int = 18, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func line_edit(ph: String, secret: bool = false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 44)
	e.add_theme_stylebox_override("normal", sbox(Color("0c1a31"), Color("2a5a99"), 2, 10))
	e.add_theme_stylebox_override("focus", sbox(Color("0c1a31"), CYAN, 2, 10))
	e.add_theme_color_override("font_placeholder_color", Color("8aa3c4"))
	if WebField.needed():
		e.add_child(WebField.new())
	return e

static func code_box(text: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sbox(Color("06121e"), Color("1c4a6e"), 1, 6))
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Game.mono_font())
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color("bbffff"))
	pc.add_child(l)
	return pc

## หน้าต่างลอยกลางจอ คืน VBoxContainer ไว้ใส่ของ ปิดด้วย close_dialog(vb)
static func dialog(parent: Node, title: String, width: float = 560.0) -> VBoxContainer:
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.65)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.add_to_group("dialog_overlay")
	parent.add_child(ov)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sbox(Color(0.04, 0.1, 0.16, 0.97), CYAN, 2, 12))
	cc.add_child(pc)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(width, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pc.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	vb.add_child(label(title, 24, CYAN))
	vb.set_meta("overlay", ov)
	vb.set_meta("scroll", sc)
	# จำกัดความสูงไม่ให้ล้นจอ
	var fit := func():
		var vh := parent.get_viewport().get_visible_rect().size.y
		sc.custom_minimum_size.y = minf(vb.size.y, vh * 0.86)
	vb.resized.connect(fit)
	return vb

static func close_dialog(vb: Node) -> void:
	if vb != null and is_instance_valid(vb) and vb.has_meta("overlay"):
		(vb.get_meta("overlay") as Node).queue_free()

## กรอบแสดงฉาก 3D ที่เรนเดอร์ตามพิกเซลจริงของจอ (SubViewportContainer เรนเดอร์ที่ขนาดฐาน 1280x720 แล้วขยาย ภาพจึงแตก)
static func viewport_rect(sv: SubViewport) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.add_child(sv)
	tr.texture = sv.get_texture()
	var fit := func():
		if tr.is_inside_tree():
			var px: Vector2 = tr.size * tr.get_viewport().get_final_transform().get_scale()
			sv.size = Vector2i(px.ceil()).clamp(Vector2i(2, 2), Vector2i(2048, 2048))
	tr.resized.connect(fit)
	tr.ready.connect(func():
		fit.call()
		tr.get_viewport().size_changed.connect(fit)
		tr.tree_exiting.connect(func(): tr.get_viewport().size_changed.disconnect(fit)))
	return tr

static func settings_dialog(parent: Node) -> void:
	var vb := dialog(parent, "ตั้งค่า")
	vb.add_child(label("ความไวเมาส์ / การหมุนกล้อง"))
	var sl := HSlider.new()
	sl.min_value = 0.3
	sl.max_value = 2.5
	sl.step = 0.1
	sl.value = Game.sens
	sl.value_changed.connect(func(v): Game.sens = v)
	vb.add_child(sl)
	var cb := CheckBox.new()
	cb.text = "โหมดประหยัด (ลดเงาและเอฟเฟกต์ เหมาะกับมือถือ) มีผลเมื่อเริ่มด่านใหม่"
	cb.button_pressed = Game.low_quality
	cb.toggled.connect(func(on): Game.low_quality = on)
	vb.add_child(cb)
	vb.add_child(button("ปิด", func(): close_dialog(vb)))
