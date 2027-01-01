class_name HUD
extends CanvasLayer
## หน้าจอระหว่างเล่น: แถบ HP สถานะ แผนที่ย่อ เควส แถบอาวุธ ข้อความ หลอดบอส และปุ่มสัมผัสบนมือถือ

var level
var hp_bar: ProgressBar
var stats: Label
var mats_lbl: Label
var obj: Label
var quest_lbl: Label
var toast_lbl: Label
var toast_t := 0.0
var prompt_lbl: Label
var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: ProgressBar
var hotbar: HBoxContainer
var hot_btns: Array = []
var minimap: MiniMap
var touch: TouchPad
var skill_lbl: Label
var belt: Equip.Belt       # ปุ่มใช้อุปกรณ์เสริม
var strip: Equip.Strip     # แถบย่ออุปกรณ์ที่สวมใส่
var skill_bar: ProgressBar
var flash_rect: ColorRect
var root: Control
var key_icon: KeyIcon      # ช่องกุญแจท้ายแถบอาวุธ (ด่าน AI King ไม่มี)
var black: ColorRect
var black_lbl: Label
var sub_box: VBoxContainer
var sub_name: Label
var sub_text: Label

func build(lv) -> void:
	level = lv
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 0, 0.1, 0)
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)
	# มุมซ้ายบน
	var tl := VBoxContainer.new()
	tl.position = Vector2(14, 12)
	tl.custom_minimum_size = Vector2(330, 0)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tl)
	hp_bar = ProgressBar.new()
	hp_bar.max_value = 100
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(320, 18)
	hp_bar.add_theme_stylebox_override("background", UI.sbox(Color(0, 0, 0, 0.55), Color("19c8ff"), 1, 3))
	var fill := UI.sbox(Color("ff4a3a"), Color("ff9100"), 0, 3)
	hp_bar.add_theme_stylebox_override("fill", fill)
	tl.add_child(hp_bar)
	stats = UI.label("", 15)
	tl.add_child(stats)
	mats_lbl = UI.label("", 12, Color(1, 1, 1, 0.75))
	mats_lbl.custom_minimum_size = Vector2(330, 0)
	tl.add_child(mats_lbl)
	obj = UI.label("", 16, Color("b9ff66"))
	tl.add_child(obj)
	strip = Equip.Strip.new()
	strip.build(lv)
	tl.add_child(strip)
	belt = Equip.Belt.new()
	belt.build(lv)
	tl.add_child(belt)
	# มุมขวาบน: แผนที่ย่อ + เควส
	minimap = MiniMap.new()
	minimap.level = lv
	var ms := 128.0 if Game.is_touch else 170.0
	UI.place(minimap, (1.0), 0.0, (1.0), 0.0, (-ms - 12), (12), (-12), (12 + ms))
	var mm_click := func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			level.open_map()
	minimap.gui_input.connect(mm_click)
	root.add_child(minimap)
	quest_lbl = UI.label("", 15)
	UI.place(quest_lbl, (1.0), 0.0, (1.0), 0.0, (-190), (24 + ms), (-12), 0.0)
	root.add_child(quest_lbl)
	# กลางจอ
	var cross := UI.label("+", 26, Color("19c8ff"))
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(cross, 0.5, 0.5, 0.5, 0.5, -20, -18, 20, 18)
	root.add_child(cross)
	toast_lbl = UI.label("", 20)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(toast_lbl, 0.2, 0.17, 0.8, 0.17, 0.0, 0.0, 0.0, 0.0)
	root.add_child(toast_lbl)
	boss_box = VBoxContainer.new()
	UI.place(boss_box, (0.32), 0.0, (0.68), 0.0, 0.0, (64 if Game.is_touch else 10), 0.0, 0.0)
	boss_box.visible = false
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(boss_box)
	boss_name = UI.label("", 18)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(0, 14)
	boss_bar.add_theme_stylebox_override("background", UI.sbox(Color(0, 0, 0, 0.6), Color("ff5a5a"), 2, 2))
	boss_bar.add_theme_stylebox_override("fill", UI.sbox(Color("ff2040"), Color("ff8a00"), 0, 2))
	boss_box.add_child(boss_bar)
	prompt_lbl = UI.label("", 18)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(prompt_lbl, (0.25), (1.0), (0.75), (1.0), 0.0, (-120), 0.0, (-90))
	root.add_child(prompt_lbl)
	# แถบอาวุธ
	hotbar = HBoxContainer.new()
	UI.place(hotbar, (0.5), (1.0), (0.5), (1.0), (-300), (-68), (300), (-10))
	hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(hotbar)
	for i in 6:
		var b := UI.button("", func(): level.select_weapon(i), 11)
		b.custom_minimum_size = Vector2(64, 56)
		b.tooltip_text = Game.WEAPON_NAMES[i]
		var ic := WeaponIcon.new()
		ic.kind = i
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		hotbar.add_child(b)
		hot_btns.append(b)
	if level.city < 3:
		var kb := UI.button("", func(): level.take_key(), 11)
		kb.custom_minimum_size = Vector2(64, 56)
		kb.tooltip_text = "กุญแจ (กด 7 เพื่อถือ)"
		hotbar.add_child(kb)
		key_icon = KeyIcon.new()
		key_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		key_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kb.add_child(key_icon)
		set_key(false)
	# สกิลประจำตัวละคร
	var ch: Dictionary = Game.CHARACTERS[Game.char_index()]
	var sk := PanelContainer.new()
	sk.add_theme_stylebox_override("panel", UI.sbox(Color(0.03, 0.08, 0.18, 0.85), ch["color"], 2, 10))
	if Game.is_touch:
		UI.place(sk, 1.0, 0.0, 1.0, 0.0, -236, 250, -16, 310)
	else:
		UI.place(sk, 1.0, 1.0, 1.0, 1.0, -250, -76, -16, -12)
	root.add_child(sk)
	var sv := VBoxContainer.new()
	sk.add_child(sv)
	skill_lbl = UI.label("", 15, Color.WHITE)
	skill_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sv.add_child(skill_lbl)
	skill_bar = ProgressBar.new()
	skill_bar.show_percentage = false
	skill_bar.custom_minimum_size = Vector2(0, 10)
	skill_bar.add_theme_stylebox_override("background", UI.sbox(Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), 0, 3))
	skill_bar.add_theme_stylebox_override("fill", UI.sbox(ch["color"], ch["color"], 0, 3))
	sv.add_child(skill_bar)
	_build_cutscene()
	if not Game.is_touch:
		var tip := UI.label("WASD เดิน · Shift วิ่ง · Space กระโดด · E โต้ตอบ · คลิกซ้าย โจมตี · R สกิล · Q EMP/ยา · G ระเบิด · F ไฟฉาย · 1-6 อาวุธ · 7 กุญแจ · Tab ของ · C อุปกรณ์ · Z EMP · X ยา · V เกราะ · M แผนที่ · ล้อเมาส์ ซูม · Esc พัก · คลิกจอเพื่อหมุนกล้อง", 12, Color(1, 1, 1, 0.6))
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.place(tip, (0.1), (1.0), (0.9), (1.0), 0.0, (-90), 0.0, (-70))
		root.add_child(tip)
	else:
		touch = TouchPad.new()
		touch.level = lv
		touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(touch)
		touch.build()
		root.move_child(touch, 1)

## จอดำ + คำบรรยายของคัทซีน (อยู่บนสุดของ HUD)
func _build_cutscene() -> void:
	black = ColorRect.new()
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.visible = false
	black.z_index = 50
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(black)
	black_lbl = UI.label("", 34, UI.CYAN)
	black_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(black_lbl, 0.0, 0.5, 1.0, 0.5, 0, -26, 0, 26)
	black.add_child(black_lbl)
	sub_box = VBoxContainer.new()
	sub_box.visible = false
	sub_box.z_index = 40
	sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(sub_box, 0.1, 1.0, 0.9, 1.0, 0, -230, 0, -130)
	root.add_child(sub_box)
	sub_name = UI.label("", 20, Color("ff5a5a"))
	sub_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_box.add_child(sub_name)
	sub_text = UI.label("", 32)
	sub_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_box.add_child(sub_text)

func fade_black(on: bool, t: float, txt: String = "") -> void:
	if on:
		black_lbl.text = txt
	black.visible = true
	var tw := create_tween()
	tw.tween_property(black, "modulate:a", 1.0 if on else 0.0, t)
	await tw.finished
	black.visible = on

func subtitle(who: String, txt: String) -> void:
	sub_name.text = who
	sub_text.text = txt
	sub_box.visible = txt != ""

func _style_key() -> void:
	var held: bool = level.player.holding_key
	var bg := Color("8a6a10") if held else (Color("4a3a08") if key_icon.owned else Color("0b1c36"))
	var sb := UI.sbox(bg, Color("ffd54f") if key_icon.owned else UI.CYAN, 4 if held else 2)
	for st in ["normal", "hover", "pressed"]:
		(key_icon.get_parent() as Button).add_theme_stylebox_override(st, sb)

func set_key(on: bool) -> void:
	if key_icon == null:
		return
	key_icon.owned = on
	key_icon.queue_redraw()
	var kb: Button = key_icon.get_parent()
	kb.modulate.a = 1.0 if on else 0.35
	_style_key()
	if on:
		kb.pivot_offset = kb.size * 0.5
		var tw := create_tween()
		tw.tween_property(kb, "scale", Vector2.ONE * 1.5, 0.2)
		tw.tween_property(kb, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func toast(t: String) -> void:
	toast_lbl.text = t
	toast_t = 2.8

func flash_hurt() -> void:
	flash_rect.color.a = 0.45

func _process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0:
			toast_lbl.text = ""
	flash_rect.color.a = maxf(0.0, flash_rect.color.a - delta * 3.0)

func refresh() -> void:
	hp_bar.value = Game.hp
	strip.refresh()
	belt.refresh()
	if level.skills != null and skill_lbl != null:
		var si: Dictionary = level.skills.info()
		var key := "" if Game.is_touch else "[R] "
		skill_lbl.text = key + String(si["name"]) + ("  พร้อม!" if level.skills.cd <= 0.0 else "  %d วิ" % ceili(level.skills.cd))
		skill_bar.value = level.skills.ready_ratio() * 100.0
	stats.text = "★ %s · กระสุน %d · EMP %d · ยา %d · ระเบิด %d · เกราะ %d · EXP %d" % ["กุญแจ" if level.player.holding_key else Game.WEAPON_NAMES[Game.cur_weapon], Game.ammo, Game.emp, Game.med, Game.gren, int(Game.armor), Game.xp]
	var ms: Array = []
	for i in 9:
		ms.append("%s %d" % [Game.MAT_NAMES[i], Game.mats[i]])
	mats_lbl.text = " · ".join(PackedStringArray(ms))
	mats_lbl.visible = not Game.is_touch
	if key_icon != null:
		_style_key()
	for i in 6:
		var b: Button = hot_btns[i]
		var sel: bool = i == Game.cur_weapon and not level.player.holding_key
		var cnt := str(i + 1)
		if i == 2 or i == 4:
			cnt = str(Game.ammo)
		var ic: WeaponIcon = b.get_child(0)
		ic.label = cnt
		ic.owned = Game.weapons[i]
		ic.queue_redraw()
		b.modulate = Color(1, 1, 1, 1.0 if Game.weapons[i] else 0.35)
		var border := Color("ffd54f") if sel else UI.CYAN
		b.add_theme_stylebox_override("normal", UI.sbox(Color("13355f") if sel else Color("0b1c36"), border))

## ---------------- ไอคอนอาวุธบนแถบอาวุธ (วาดด้วยรูปทรง ไม่ต้องใช้รูปหรืออีโมจิ) ----------------
class WeaponIcon extends Control:
	var kind := 0
	var label := ""
	var owned := true

	func _draw() -> void:
		var c: Color = Game.WEAPON_COLORS[kind]
		if not owned:
			c = Color(0.55, 0.6, 0.7)
		var k := minf(size.x, size.y) / 44.0
		draw_set_transform(size * 0.5 + Vector2(0, -2) * k, 0.0, Vector2(k, k))
		var dk := c.darkened(0.45)
		match kind:
			0: # กำปั้น
				draw_rect(Rect2(-11, -4, 22, 15), c)
				for j in 4:
					draw_circle(Vector2(-8.25 + j * 5.5, -6), 3.2, c)
				draw_rect(Rect2(-15, -1, 6, 9), c.lightened(0.15))
				for j in 3:
					draw_line(Vector2(-5.5 + j * 5.5, -8), Vector2(-5.5 + j * 5.5, 0), dk, 1.2)
			1: # กระบองไฟฟ้า
				draw_line(Vector2(-12, 12), Vector2(-4, 4), Color("555b66"), 6.0)
				draw_line(Vector2(-4, 4), Vector2(9, -9), c, 5.0)
				draw_circle(Vector2(10, -10), 3.5, Color.WHITE)
				draw_polyline(PackedVector2Array([Vector2(4, -16), Vector2(10, -13), Vector2(7, -9), Vector2(15, -4)]), Color("fffbe0"), 1.8)
			2, 4: # ปืนพลังงาน / ปืนเลเซอร์
				draw_rect(Rect2(-14, -8, 22, 8), c)
				draw_rect(Rect2(8, -6, 6 if kind == 2 else 4, 4), c.lightened(0.3))
				draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(-4, 0), Vector2(-7, 11), Vector2(-14, 11)]), dk)
				draw_rect(Rect2(-3, 0, 4, 4), dk, false, 1.5)
				if kind == 4:
					draw_line(Vector2(13, -4), Vector2(21, -4), Color.WHITE, 2.5)
					draw_circle(Vector2(-6, -4), 2.0, Color.WHITE)
			3: # ดาบ
				draw_colored_polygon(PackedVector2Array([Vector2(-5, 1), Vector2(11, -15), Vector2(16, -16), Vector2(15, -11), Vector2(-1, 5)]), c)
				draw_line(Vector2(-3, 3), Vector2(13, -13), Color(1, 1, 1, 0.7), 1.2)
				draw_line(Vector2(-9, -3), Vector2(5, 11), Color("ffd54f"), 3.5)
				draw_line(Vector2(-3, 5), Vector2(-11, 13), Color("6d4c41"), 4.0)
			5: # ค้อน
				draw_line(Vector2(-12, 14), Vector2(5, -3), Color("8d6e63"), 4.0)
				draw_set_transform(size * 0.5 + Vector2(6, -6) * k + Vector2(0, -2) * k, PI / 4, Vector2(k, k))
				draw_rect(Rect2(-10, -6, 20, 12), c)
				draw_rect(Rect2(-10, -6, 20, 12), dk, false, 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var f := ThemeDB.fallback_font
		draw_string_outline(f, Vector2(4, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.9))
		draw_string(f, Vector2(4, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		if not owned:
			# กุญแจล็อก
			var lc := Vector2(size.x - 10, size.y - 10)
			draw_arc(lc + Vector2(0, -3), 3.5, PI, TAU, 10, Color.WHITE, 1.6)
			draw_rect(Rect2(lc + Vector2(-5, -3), Vector2(10, 8)), Color.WHITE)

## ---------------- ช่องกุญแจ ----------------
class KeyIcon extends Control:
	var owned := false

	func _draw() -> void:
		var c := Color("ffd54f") if owned else Color(0.55, 0.6, 0.7)
		var k := minf(size.x, size.y) / 44.0
		draw_set_transform(size * 0.5 + Vector2(0, -3) * k, -PI / 4, Vector2(k, k))
		draw_arc(Vector2(-9, 0), 6.0, 0, TAU, 24, c, 4.0)
		draw_line(Vector2(-3, 0), Vector2(16, 0), c, 4.0)
		draw_line(Vector2(9, 0), Vector2(9, 7), c, 3.5)
		draw_line(Vector2(14.5, 0), Vector2(14.5, 6), c, 3.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_string(ThemeDB.fallback_font, Vector2(4, 13), "7", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		draw_string_outline(ThemeDB.fallback_font, Vector2(0, size.y - 4), "กุญแจ", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, 3, Color(0, 0, 0, 0.9))
		draw_string(ThemeDB.fallback_font, Vector2(0, size.y - 4), "กุญแจ", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color.WHITE)

## ---------------- แผนที่ย่อ (วงกลมมุมขวาบน หมุนตามกล้อง) / แผนที่ใหญ่ (ทิศเหนือขึ้นบน) ----------------
class MiniMap extends Control:
	var level
	var big := false
	var t := 0.0
	# รวมรูปทรงทั้งหมดเป็นชุดเดียว วาดครั้งเดียว (เดิมวาดทีละชิ้นเป็นร้อยครั้งต่อเฟรม ทำให้เว็บช้า)
	var _pts := PackedVector2Array()
	var _cols := PackedColorArray()
	var _idx := PackedInt32Array()

	func _poly(pts: PackedVector2Array, col: Color) -> void:
		var o := _pts.size()
		for v in pts:
			_pts.append(v)
			_cols.append(col)
		for i in range(1, pts.size() - 1):
			_idx.append_array([o, o + i, o + i + 1])

	func _dot(at: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 12:
			pts.append(at + Vector2.from_angle(TAU * i / 12.0) * r)
		_poly(pts, col)

	func _flush() -> void:
		if not _idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _idx, _pts, _cols)
		_pts.clear()
		_cols.clear()
		_idx.clear()

	func _process(delta: float) -> void:
		t += delta
		if t > 0.12:
			t = 0.0
			queue_redraw()

	func _draw() -> void:
		if level == null or level.player == null:
			return
		var sz := size
		var R := minf(sz.x, sz.y) / 2.0
		var c := sz / 2.0
		var pp: Vector3 = level.player.global_position
		var yaw: float = level.player.yaw
		var s := R / 58.0
		var cy := cos(yaw)
		var sy := sin(yaw)
		var b: Array = level.bounds
		if big:
			var ext := maxf(b[2] - b[0], level.map_zmax - b[1])
			s = minf(sz.x, sz.y) / ext
		var tf := func(wx: float, wz: float) -> Vector2:
			if big:
				var ox: float = (sz.x - (b[2] - b[0]) * s) / 2.0
				var oz: float = (sz.y - (level.map_zmax - b[1]) * s) / 2.0
				return Vector2(ox + (wx - b[0]) * s, oz + (wz - b[1]) * s)
			var dx := wx - pp.x
			var dz := wz - pp.z
			return c + Vector2(dx * cy - dz * sy, dx * sy + dz * cy) * s
		if big:
			draw_rect(Rect2(Vector2.ZERO, sz), Color("061018"))
		else:
			draw_circle(c, R, Color(0.02, 0.05, 0.09, 0.85))
		var lim := R - 2.0
		var col := Color("41759c")
		for q in level.cols_near(pp.x, pp.z, 9999.0 if big else 62.0):
			var pts := PackedVector2Array()
			var inside := big
			for k in [[1, 1], [1, -1], [-1, -1], [-1, 1]]:
				var ax := Vector2(q[4], -q[5])
				var ay := Vector2(-q[5], -q[4])
				var wx: float = q[0] + ax.x * q[2] * k[0] + ay.x * q[3] * k[1]
				var wz: float = q[1] + ax.y * q[2] * k[0] + ay.y * q[3] * k[1]
				var v: Vector2 = tf.call(wx, wz)
				if not big and v.distance_to(c) < lim:
					inside = true
				pts.append(v)
			if inside:
				_poly(pts, col)
		# ตึกเควส
		var qt = level.tower
		if qt != null:
			var tp := PackedVector2Array()
			var tin := big
			for k in [[1, 1], [1, -1], [-1, -1], [-1, 1]]:
				var v: Vector2 = tf.call(qt.cx + k[0] * qt.half, qt.cz + k[1] * qt.half)
				if not big and v.distance_to(c) < lim:
					tin = true
				tp.append(v)
			if tin:
				_poly(tp, Color(qt.accent, 0.6))
				_flush()
				tp.append(tp[0])
				draw_polyline(tp, qt.accent.lightened(0.3), 2.0)
		if level.door != null:
			var g: Vector2 = tf.call(level.gate.x, level.gate.y)
			if big or g.distance_to(c) < lim:
				_dot(g, 6.0, Color("2ad88a") if level.door_open else Color("ff4d5e"))
		for pk in level.pickups:
			var v: Vector2 = tf.call(pk["x"], pk["z"])
			if big or v.distance_to(c) < lim:
				_dot(v, 2.5, Game.MAT_COLORS[pk["t"]])
		for n in level.npcs:
			var v: Vector2 = tf.call(n["x"], n["z"])
			if big or v.distance_to(c) < lim:
				_dot(v, 5.0, Color("ffeb3b"))
		var blink := fmod(Time.get_ticks_msec() / 250.0, 2.0) > 1.0
		for r in level.robots:
			if not is_instance_valid(r):
				continue
			var v: Vector2 = tf.call(r.global_position.x, r.global_position.z)
			if big or v.distance_to(c) < lim:
				var rc := Color("e04040")
				if r.stun > 0.0:
					rc = Color("8aa0c0")
				elif r.chase:
					rc = Color("ff2a2a") if blink else Color("ff8a8a")
				_dot(v, 6.0 if r.kind >= 3 else 3.5, rc)
		_flush()
		var tg = level.target()
		if tg != null:
			var v: Vector2 = tf.call(tg[0], tg[1])
			if big or v.distance_to(c) < lim - 10.0:
				draw_arc(v, 8.0, 0, TAU, 20, Color("b9ff66"), 2.5)
			else:
				var a := (v - c).angle()
				var e := c + Vector2(cos(a), sin(a)) * (R - 12.0)
				var tri := PackedVector2Array([e + Vector2(cos(a), sin(a)) * 9.0, e + Vector2(cos(a + 2.4), sin(a + 2.4)) * 8.0, e + Vector2(cos(a - 2.4), sin(a - 2.4)) * 8.0])
				draw_colored_polygon(tri, Color("b9ff66"))
		# ผู้เล่น
		var pv: Vector2 = tf.call(pp.x, pp.z)
		var dirv := Vector2(0, -1)
		if big:
			dirv = Vector2(-sin(yaw), -cos(yaw))
		var side := Vector2(-dirv.y, dirv.x)
		draw_colored_polygon(PackedVector2Array([pv + dirv * 9.0, pv - dirv * 6.0 + side * 6.0, pv - dirv * 3.0, pv - dirv * 6.0 - side * 6.0]), Color.WHITE)
		if not big:
			draw_arc(c, R - 1.0, 0, TAU, 48, Color("19c8ff"), 2.0)
			var north: Vector2 = tf.call(pp.x, pp.z - 1.0) - c
			var np := c + north.normalized() * (R - 12.0)
			draw_string(ThemeDB.fallback_font, np - Vector2(5, -6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ff6a6a"))

## ---------------- ปุ่มสัมผัสบนมือถือ (รองรับหลายนิ้วพร้อมกัน) ----------------
class TouchPad extends Control:
	var level
	var joy_c := Vector2.ZERO
	var joy_r := 80.0
	var joy_id := -1
	var joy_v := Vector2.ZERO
	var look_id := -1
	var btns := {}
	var held := {}

	func build() -> void:
		_add_btn("atk", "ตี", Color("ff5a5a"), 52.0)
		_add_btn("skill", "สกิล", Game.CHARACTERS[Game.char_index()]["color"], 36.0)
		_add_btn("e", "E", Color("19c8ff"), 32.0)
		_add_btn("jump", "โดด", Color("19c8ff"), 32.0)
		_add_btn("run", "วิ่ง", Color("19c8ff"), 32.0)
		_add_btn("q", "Q", Color("19c8ff"), 32.0)
		_add_btn("g", "ระเบิด", Color("19c8ff"), 32.0)
		_add_btn("f", "ไฟ", Color("19c8ff"), 32.0)
		_add_btn("map", "แผนที่", Color("19c8ff"), 26.0)
		_add_btn("inv", "ของ", Color("19c8ff"), 26.0)
		_add_btn("equip", "ชุด", Color("19c8ff"), 26.0)
		_add_btn("pause", "พัก", Color("19c8ff"), 26.0)
		if Game.admin:
			_add_btn("adm", "แอดมิน", Color("ffd54f"), 26.0)
		resized.connect(_layout)
		_layout()

	func _process(_d: float) -> void:
		if level != null and level.skills != null and level.skills.cd > 0.0:
			queue_redraw()

	func _add_btn(id: String, txt: String, col: Color, r: float) -> void:
		btns[id] = {"txt": txt, "col": col, "r": r, "c": Vector2.ZERO}

	func _layout() -> void:
		var s := size
		var u := clampf(s.y / 390.0, 0.8, 1.6)
		joy_r = 80.0 * u
		joy_c = Vector2(40.0 * u + joy_r, s.y - 30.0 * u - joy_r)
		btns["atk"]["r"] = 52.0 * u
		btns["atk"]["c"] = Vector2(s.x - 30.0 * u - 52.0 * u, s.y - 30.0 * u - 52.0 * u)
		btns["skill"]["r"] = 36.0 * u
		btns["skill"]["c"] = btns["atk"]["c"] + Vector2(-8.0 * u, -52.0 * u - 50.0 * u)
		var bx := s.x - 150.0 * u
		var grid := [["e", 0, 0], ["jump", 1, 0], ["run", 2, 0], ["q", 0, 1], ["g", 1, 1], ["f", 2, 1]]
		for g in grid:
			btns[g[0]]["r"] = 30.0 * u
			btns[g[0]]["c"] = Vector2(bx - 200.0 * u + g[1] * 68.0 * u, s.y - 120.0 * u + g[2] * 66.0 * u)
		var top := ["map", "inv", "equip", "pause", "adm"]
		for i in top.size():
			if btns.has(top[i]):
				btns[top[i]]["r"] = 24.0 * u
				btns[top[i]]["c"] = Vector2(s.x / 2.0 - 120.0 * u + i * 60.0 * u, 34.0 * u)
		queue_redraw()

	func _hit(p: Vector2) -> String:
		for id in btns:
			if p.distance_to(btns[id]["c"]) <= btns[id]["r"] * 1.15:
				return id
		return ""

	func _input(event: InputEvent) -> void:
		if level == null or level.ui_open:
			if joy_id != -1 or not held.is_empty():
				joy_id = -1
				joy_v = Vector2.ZERO
				level.joy = Vector2.ZERO
				held.clear()
				level.touch_attack = false
			return
		if event is InputEventScreenTouch:
			var p: Vector2 = event.position
			if event.pressed:
				if p.distance_to(joy_c) < joy_r * 1.4 and joy_id == -1:
					joy_id = event.index
					_joy(p)
				else:
					var id := _hit(p)
					if id != "":
						held[event.index] = id
						_press(id)
					elif look_id == -1 and p.x > size.x * 0.35:
						look_id = event.index
			else:
				if event.index == joy_id:
					joy_id = -1
					joy_v = Vector2.ZERO
					level.joy = Vector2.ZERO
				if event.index == look_id:
					look_id = -1
				if held.has(event.index):
					_release(held[event.index])
					held.erase(event.index)
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			if event.index == joy_id:
				_joy(event.position)
				queue_redraw()
			elif event.index == look_id:
				level.player.look_delta(event.relative * 1.6)
			get_viewport().set_input_as_handled()

	func _joy(p: Vector2) -> void:
		var d := (p - joy_c) / joy_r
		if d.length() > 1.0:
			d = d.normalized()
		joy_v = d
		var v := Vector2(d.x if absf(d.x) > 0.12 else 0.0, d.y if absf(d.y) > 0.12 else 0.0)
		level.joy = v

	func _press(id: String) -> void:
		match id:
			"atk":
				level.touch_attack = true
			"skill":
				level.skills.use()
			"e":
				level.interact()
			"jump":
				level.touch_jump = true
			"run":
				level.touch_sprint = not level.touch_sprint
			"q":
				level.use_item()
			"g":
				level.use_grenade()
			"f":
				level.toggle_flash()
			"map":
				level.open_map()
			"inv":
				level.open_inventory()
			"equip":
				level.open_equipment()
			"pause":
				level.open_pause()
			"adm":
				level.admin_refill()

	func _release(id: String) -> void:
		if id == "atk":
			level.touch_attack = false

	func _draw() -> void:
		draw_circle(joy_c, joy_r, Color(0.04, 0.11, 0.21, 0.5))
		draw_arc(joy_c, joy_r, 0, TAU, 40, Color(0.16, 0.48, 0.85, 0.7), 2.0)
		draw_circle(joy_c + joy_v * joy_r * 0.55, joy_r * 0.42, Color(0.1, 0.78, 1.0, 0.8))
		var on_ids := held.values()
		for id in btns:
			var b: Dictionary = btns[id]
			var on: bool = on_ids.has(id) or (id == "run" and level != null and level.touch_sprint)
			draw_circle(b["c"], b["r"], Color(0.1, 0.78, 1.0, 0.75) if on else Color(0.04, 0.11, 0.21, 0.72))
			draw_arc(b["c"], b["r"], 0, TAU, 32, b["col"], 2.0)
			if id == "skill" and level.skills != null and level.skills.cd > 0.0:
				# วงแสดงคูลดาวน์
				draw_circle(b["c"], b["r"], Color(0, 0, 0, 0.45))
				draw_arc(b["c"], b["r"] - 3.0, -PI / 2, -PI / 2 + TAU * level.skills.ready_ratio(), 40, b["col"], 5.0)
			var fs := int(minf(b["r"] * 0.8, b["r"] * 2.4 / maxf(1.0, String(b["txt"]).length())))
			draw_string(ThemeDB.fallback_font, b["c"] + Vector2(-b["r"], fs * 0.35), b["txt"], HORIZONTAL_ALIGNMENT_CENTER, b["r"] * 2.0, fs, Color.WHITE)
