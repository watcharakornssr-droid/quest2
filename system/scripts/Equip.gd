class_name Equip
extends RefCounted
## หน้าอุปกรณ์ที่สวมใส่ (กด C หรือปุ่ม "ชุด"): ตัวละคร 3D ถืออาวุธปัจจุบัน + ช่องอุปกรณ์ และแถบย่อบน HUD

const GOLD := Color("ffd54f")
const DIM := Color("5a6b80")
const ARMOR_RECIPE := 7    # ลำดับ "เกราะนาโน" ใน Game.RECIPES
## ปุ่มอุปกรณ์เสริม: [ชนิด, ชื่อสั้น, ปุ่มลัด]
const ACCESSORIES := [["armor", "เกราะ", "V"], ["med", "ยา", "X"], ["emp", "EMP", "Z"], ["gren", "ระเบิด", "G"], ["light", "ไฟฉาย", "F"]]

## รายการช่อง: [ไอคอน, หมวด, ชื่อ/จำนวน, มีอยู่ไหม, สี]
static func slots(level) -> Array:
	var ch: Dictionary = Game.CHARACTERS[Game.char_index()]
	var gun := Game.cur_weapon == 2 or Game.cur_weapon == 4
	var out := [
		["weapon", "อาวุธในมือ", "กุญแจทางออก" if level.player.holding_key else Game.WEAPON_NAMES[Game.cur_weapon] + (" · กระสุน %d" % Game.ammo if gun else ""), true, Game.WEAPON_COLORS[Game.cur_weapon]],
		["armor", "เกราะนาโน", "ทนได้อีก %d / 100" % ceili(Game.armor) if Game.armor > 0.0 else "ยังไม่ได้สวม", Game.armor > 0.0, Color("40c4ff")],
		["skill", "สกิลประจำตัว", ch["skill"]["name"], true, ch["color"]],
		["light", "ไฟฉาย", "เปิดอยู่" if level.flash_on else "ปิดอยู่", level.flash_on, Color("fff2a8")],
		["emp", "ระเบิด EMP", "× %d" % Game.emp, Game.emp > 0, Color("19c8ff")],
		["gren", "ระเบิดพลาสมา", "× %d" % Game.gren, Game.gren > 0, Color("e040fb")],
		["med", "ชุดปฐมพยาบาล", "× %d" % Game.med, Game.med > 0, Color("ff5a5a")],
	]
	if level.city < 3:
		out.append(["key", "กุญแจทางออก", ("ใช้แล้ว" if level.door_open else "มีแล้ว") if level.has_key else "ยังไม่มี", level.has_key and not level.door_open, GOLD])
	return out

static func fill(vb: VBoxContainer, level) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	row.add_child(_preview(level))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	for s in slots(level):
		grid.add_child(_slot(s, level))
	right.add_child(UI.label("แตะเพื่อเปลี่ยนอาวุธในมือ", 15, UI.CYAN))
	var ws := HBoxContainer.new()
	ws.add_theme_constant_override("separation", 6)
	right.add_child(ws)
	for i in 6:
		var b := UI.button("", func():
			level.select_weapon(i)
			level.open_equipment(), 11)
		b.custom_minimum_size = Vector2(0, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = Game.WEAPON_NAMES[i]
		b.disabled = not Game.weapons[i]
		if i == Game.cur_weapon and not level.player.holding_key:
			b.add_theme_stylebox_override("normal", UI.sbox(Color("13355f"), GOLD, 3))
		var ic := HUD.WeaponIcon.new()
		ic.kind = i
		ic.owned = Game.weapons[i]
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(ic)
		ws.add_child(b)

static func _slot(s: Array, level) -> PanelContainer:
	var on: bool = s[3]
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", UI.sbox(Color("0e2744") if on else Color("0a141f"), s[4] if on else DIM.darkened(0.4), 2, 10))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	pc.add_child(hb)
	hb.add_child(icon(s, 46.0))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	hb.add_child(tv)
	tv.add_child(UI.label(s[1], 13, Color("8fb4d8")))
	tv.add_child(UI.label(s[2], 16, Color.WHITE if on else Color("7f8c9c")))
	var kind: String = s[0]
	for a in ACCESSORIES:
		if a[0] != kind:
			continue
		var txt := "ใช้"
		var can := on
		if kind == "light":
			txt = "ปิด" if on else "เปิด"
			can = true
		elif kind == "armor":
			txt = "สวม"
			can = Game.armor < 100.0 and Game.can_craft(ARMOR_RECIPE)
		elif kind == "med":
			can = on and Game.hp < 100.0
		var b := UI.button(txt, func():
			level.close_dialog()
			level.use_accessory(kind)
			# EMP กับระเบิดต้องเห็นผลในฉาก ส่วนอย่างอื่นเปิดหน้านี้ต่อ
			if kind != "emp" and kind != "gren":
				level.open_equipment(), 15)
		b.custom_minimum_size = Vector2(56, 40)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = not can
		hb.add_child(b)
	return pc

static func icon(s: Array, sz: float) -> Control:
	var ic: Control
	if s[0] == "weapon":
		ic = HUD.WeaponIcon.new()
		ic.kind = Game.cur_weapon
	else:
		ic = SlotIcon.new()
		ic.kind = s[0]
		ic.col = s[4] if s[3] else DIM
	ic.custom_minimum_size = Vector2(sz, sz)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic

## ตัวละครที่เล่นอยู่ ยืนถืออาวุธปัจจุบัน
static func _preview(level) -> Control:
	var sv := SubViewport.new()
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	var tr := UI.viewport_rect(sv)
	tr.custom_minimum_size = Vector2(250, 400)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.0, 4.4)
	sv.add_child(cam)
	var key := DirectionalLight3D.new()
	key.light_color = Color("fff0dd")
	key.light_energy = 1.5
	key.rotation = Vector3(-0.55, 0.45, 0)
	sv.add_child(key)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8aa0c8")
	e.ambient_light_energy = 0.8
	env.environment = e
	sv.add_child(env)
	var a := Models.actor(Game.char_model())
	(a["root"] as Node3D).rotation.y = -0.45
	sv.add_child(a["root"])
	if level.player.holding_key:
		Models.attach_key(a)
	else:
		Models.attach_weapon(a, Game.cur_weapon)
	# สวมเกราะอยู่: วงแหวนพลังงานรอบตัว
	if Game.armor > 0.0:
		for y in [0.35, 0.95, 1.5]:
			Models.tor(a["root"] as Node3D, 0.5, 0.52, Vector3(0, y, 0), Models.glow(Color("40c4ff"), 2.0))
	return tr

## แถบย่อบน HUD: ช่องเล็ก 4 ช่อง กดเพื่อเปิดหน้าเต็ม
class Strip extends PanelContainer:
	var level
	var row: HBoxContainer
	var last := ""

	func build(lv) -> void:
		level = lv
		add_theme_stylebox_override("panel", UI.sbox(Color(0.03, 0.08, 0.18, 0.75), UI.CYAN, 1, 8))
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		add_child(vb)
		var t := UI.label("สวมใส่อยู่" if Game.is_touch else "สวมใส่อยู่ · กด C ดูทั้งหมด", 12, Color("8fd8ff"))
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		vb.add_child(t)
		row = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		vb.add_child(row)
		gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and not level.ui_open:
				level.open_equipment())

	func refresh() -> void:
		var ss := Equip.slots(level).slice(0, 4)
		var k := str(ss)
		if k == last:
			return
		last = k
		for c in row.get_children():
			c.queue_free()
		var caps := [Game.WEAPON_SHORT[Game.cur_weapon], str(ceili(Game.armor)), "สกิล", "เปิด" if level.flash_on else "ปิด"]
		if level.player.holding_key:
			ss[0] = ["key", "", "", true, GOLD]
			caps[0] = "กุญแจ"
		for i in 4:
			var v := VBoxContainer.new()
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.custom_minimum_size = Vector2(48, 0)
			v.add_theme_constant_override("separation", 0)
			var ic := Equip.icon(ss[i], 34.0)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(ic)
			var l := UI.label(caps[i], 12, Color.WHITE if ss[i][3] else Color("7f8c9c"))
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
			row.add_child(v)

## แถวปุ่มใช้อุปกรณ์เสริมบน HUD (แตะได้บนมือถือ ใช้ปุ่มลัดบนคอม)
class Belt extends HBoxContainer:
	var level
	var last := ""

	func build(lv) -> void:
		level = lv
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 6)
		for a in Equip.ACCESSORIES:
			var b := UI.button("", func(): level.use_accessory(a[0]), 11)
			b.custom_minimum_size = Vector2(60, 64)
			add_child(b)
			var vb := VBoxContainer.new()
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.alignment = BoxContainer.ALIGNMENT_CENTER
			vb.add_theme_constant_override("separation", 0)
			vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			b.add_child(vb)
			var ic := SlotIcon.new()
			ic.kind = a[0]
			ic.custom_minimum_size = Vector2(32, 32)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(ic)
			var l := UI.label("", 12)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(l)

	func refresh() -> void:
		var by := {}
		for s in Equip.slots(level):
			by[s[0]] = s
		var vals := {"armor": ceili(Game.armor), "med": Game.med, "emp": Game.emp, "gren": Game.gren, "light": "เปิด" if level.flash_on else "ปิด"}
		var k := str(vals)
		if k == last:
			return
		last = k
		for i in Equip.ACCESSORIES.size():
			var a: Array = Equip.ACCESSORIES[i]
			var s: Array = by[a[0]]
			var vb: Node = get_child(i).get_child(0)
			var ic: SlotIcon = vb.get_child(0)
			ic.col = s[4] if s[3] else Equip.DIM
			ic.queue_redraw()
			var l: Label = vb.get_child(1)
			l.text = ("" if Game.is_touch else a[2] + " · ") + (a[1] + " " if Game.is_touch and a[0] != "light" else "") + str(vals[a[0]])
			l.modulate.a = 1.0 if s[3] else 0.6

class SlotIcon extends Control:
	var kind := ""
	var col := Color.WHITE

	func _draw() -> void:
		var k := minf(size.x, size.y) / 44.0
		draw_set_transform(size * 0.5, 0.0, Vector2(k, k))
		var dk := col.darkened(0.5)
		match kind:
			"armor": # โล่
				var p := PackedVector2Array([Vector2(0, -18), Vector2(15, -12), Vector2(14, 3), Vector2(0, 18), Vector2(-14, 3), Vector2(-15, -12)])
				draw_colored_polygon(p, col)
				draw_colored_polygon(PackedVector2Array([Vector2(0, -18), Vector2(15, -12), Vector2(14, 3), Vector2(0, 18)]), dk)
			"skill": # สายฟ้า
				draw_colored_polygon(PackedVector2Array([Vector2(4, -19), Vector2(-11, 3), Vector2(-1, 3)]), col)
				draw_colored_polygon(PackedVector2Array([Vector2(-4, 19), Vector2(11, -3), Vector2(1, -3)]), col)
				draw_rect(Rect2(-5, -3, 10, 6), col)
			"light": # ไฟฉาย
				draw_rect(Rect2(-18, -4, 16, 8), dk)
				draw_colored_polygon(PackedVector2Array([Vector2(-2, -4), Vector2(5, -8), Vector2(5, 8), Vector2(-2, 4)]), col)
				for a in [-0.5, 0.0, 0.5]:
					draw_line(Vector2(9, a * 14), Vector2(18, a * 28), col, 2.0)
			"emp": # คลื่น
				draw_circle(Vector2.ZERO, 5.0, col)
				draw_arc(Vector2.ZERO, 11.0, 0, TAU, 28, col, 2.5)
				draw_arc(Vector2.ZERO, 17.0, 0, TAU, 32, dk, 2.5)
			"gren": # ระเบิด
				draw_circle(Vector2(0, 4), 13.0, col)
				draw_circle(Vector2(-4, 0), 3.5, col.lightened(0.5))
				draw_rect(Rect2(-5, -14, 10, 6), dk)
				draw_line(Vector2(4, -14), Vector2(11, -18), dk, 2.5)
			"med": # กากบาท
				draw_rect(Rect2(-16, -12, 32, 26), Color.WHITE if col != Equip.DIM else Color("38434f"))
				draw_rect(Rect2(-3.5, -8, 7, 18), col)
				draw_rect(Rect2(-9, -2.5, 18, 7), col)
				draw_rect(Rect2(-6, -17, 12, 5), dk)
			"key":
				draw_arc(Vector2(-9, 0), 7.0, 0, TAU, 24, col, 4.0)
				draw_line(Vector2(-2, 0), Vector2(18, 0), col, 4.0)
				draw_line(Vector2(10, 0), Vector2(10, 7), col, 3.5)
				draw_line(Vector2(16, 0), Vector2(16, 6), col, 3.5)
