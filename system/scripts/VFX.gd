class_name VFX
extends RefCounted
## เอฟเฟกต์ 3 มิติสำหรับสกิล: ประกายไฟ (particles), คลื่นกระแทก, ใบมีดแสงโค้ง, โดมพลังงาน (fresnel),
## สายฟ้า, ลำแสงเลเซอร์, แสงวาบ — ใช้ได้ทั้งคอมและมือถือ (CPUParticles3D + shader ธรรมดา)

static var _fresnel_shader: Shader
static var _spark_mesh: Mesh

const FRESNEL := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.0, 0.9, 1.0, 1.0);
uniform float fade = 1.0;
uniform float power = 2.2;
uniform float scan = 0.0;
uniform float core = 0.05;
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), power);
	float s = 1.0;
	if (scan > 0.0) {
		s = 0.45 + 0.55 * smoothstep(0.35, 0.5, fract(UV.y * scan - TIME * 1.5));
		s *= 0.7 + 0.3 * step(0.5, fract(UV.x * scan * 2.0));
	}
	ALBEDO = color.rgb * (1.0 + f);
	ALPHA = clamp((f + core) * s * fade * color.a, 0.0, 1.0);
}
"""

static func fresnel_mat(c: Color, scan: float = 0.0, power: float = 2.2, core: float = 0.05) -> ShaderMaterial:
	if _fresnel_shader == null:
		_fresnel_shader = Shader.new()
		_fresnel_shader.code = FRESNEL
	var m := ShaderMaterial.new()
	m.shader = _fresnel_shader
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("scan", scan)
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("core", core)
	return m

static func add_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.disable_receive_shadows = true
	return m

static func _fade_free(n: Node3D, mat: Material, t: float, param: String = "fade") -> void:
	var tw := n.create_tween()
	if mat is ShaderMaterial:
		tw.tween_method(func(v: float): (mat as ShaderMaterial).set_shader_parameter(param, v), 1.0, 0.0, t)
	else:
		tw.tween_property(mat, "albedo_color:a", 0.0, t)
	tw.tween_callback(n.queue_free)

# ---------- แสงวาบ ----------
static func flash(parent: Node, p: Vector3, c: Color, energy: float = 6.0, rng: float = 8.0, t: float = 0.35) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = p
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, t).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)

# ---------- ประกายไฟ / เศษพลังงาน ----------
static func sparks(parent: Node, p: Vector3, c: Color, amount: int = 24, speed: float = 7.0, life: float = 0.6, size: float = 0.06, gravity: float = -9.0, dir: Vector3 = Vector3.UP, spread: float = 180.0) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	if _spark_mesh == null:
		var q := SphereMesh.new()
		q.radius = 0.5
		q.height = 1.0
		q.radial_segments = 6
		q.rings = 3
		_spark_mesh = q
	ps.mesh = _spark_mesh
	var m := add_mat(c)
	m.vertex_color_use_as_albedo = true
	ps.material_override = m
	ps.amount = amount
	ps.one_shot = true
	ps.explosiveness = 0.92
	ps.lifetime = life
	ps.direction = dir
	ps.spread = spread
	ps.initial_velocity_min = speed * 0.45
	ps.initial_velocity_max = speed
	ps.gravity = Vector3(0, gravity, 0)
	ps.damping_min = 1.0
	ps.damping_max = 3.0
	ps.scale_amount_min = size * 0.6
	ps.scale_amount_max = size * 1.4
	var cr := Curve.new()
	cr.add_point(Vector2(0, 1))
	cr.add_point(Vector2(1, 0))
	ps.scale_amount_curve = cr
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 0.0))
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	g.add_point(0.08, Color(minf(1.0, c.r + 0.3), minf(1.0, c.g + 0.3), minf(1.0, c.b + 0.3), 0.9))
	g.add_point(0.5, Color(c.r, c.g, c.b, 0.6))
	ps.color_ramp = g
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 0.35
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ps)
	ps.global_position = p
	ps.emitting = true
	var tw := ps.create_tween()
	tw.tween_interval(life + 0.2)
	tw.tween_callback(ps.queue_free)
	return ps

## ฝุ่น/ควันฟุ้งเป็นวงที่พื้น
static func dust_ring(parent: Node, p: Vector3, c: Color, radius: float = 2.0) -> void:
	var ps := sparks(parent, p + Vector3(0, 0.15, 0), Color(c.r, c.g, c.b, c.a * 0.5), 30, radius * 3.0, 0.9, 0.25, 0.5, Vector3.UP, 90.0)
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ps.emission_ring_axis = Vector3.UP
	ps.emission_ring_radius = radius * 0.3
	ps.emission_ring_inner_radius = radius * 0.2
	ps.emission_ring_height = 0.1
	ps.direction = Vector3(0, 0.15, 0)
	ps.spread = 90.0
	ps.flatness = 0.85
	(ps.material_override as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_MIX

# ---------- คลื่นกระแทกบนพื้น (วงแหวนแบน ขอบสว่าง) ----------
static func shockwave(parent: Node, p: Vector3, c: Color, radius: float, t: float = 0.45, width: float = 0.25) -> void:
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	var v := PackedVector3Array()
	var cl := PackedColorArray()
	var idx := PackedInt32Array()
	var seg := 64
	var inner := 1.0 - width
	for i in seg + 1:
		var a := TAU * i / seg
		var d := Vector3(cos(a), 0, sin(a))
		v.append(d * inner)
		cl.append(Color(c.r, c.g, c.b, 0.0))
		v.append(d * (1.0 - width * 0.25))
		cl.append(Color(1, 1, 1, 1))
		v.append(d)
		cl.append(Color(c.r, c.g, c.b, 0.0))
	for i in seg:
		for k in 2:
			var a0 := i * 3 + k
			var b0 := (i + 1) * 3 + k
			idx.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	var m := add_mat(c)
	m.albedo_color = Color(c.r * 1.2, c.g * 1.2, c.b * 1.2, 0.8)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = p + Vector3(0, 0.08, 0)
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 1, radius), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, t).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

# ---------- โดม/ทรงกลมพลังงานแบบ fresnel ----------
static func dome(parent: Node, p: Vector3, c: Color, radius: float, t: float = 0.7, scan: float = 0.0, half: bool = true) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.0 if half else 2.0
	sm.is_hemisphere = half
	sm.radial_segments = 48
	sm.rings = 24
	mi.mesh = sm
	var m := fresnel_mat(Color(c.r, c.g, c.b, 0.55), scan, 2.4, 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = p
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	tw.parallel().tween_method(func(x: float): m.set_shader_parameter("fade", x), 1.0, 0.0, t).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

# ---------- ใบมีดแสงโค้ง (ริบบิ้นรูปจันทร์เสี้ยว หางจาง) ----------
static func slash_arc(parent: Node, center: Vector3, c: Color, r0: float, r1: float, start: float, sweep: float, tilt: float = 0.0, t: float = 0.35, spin: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	var v := PackedVector3Array()
	var cl := PackedColorArray()
	var idx := PackedInt32Array()
	var seg := 40
	for i in seg + 1:
		var k := float(i) / seg
		var a := start + sweep * k
		var d := Vector3(sin(a), 0, cos(a))
		var w := sin(k * PI) * 0.6 + k * 0.4          # ใบกว้างตรงกลาง ปลายแหลม
		var ri := lerpf(r1, r0, w)
		var alpha := pow(k, 1.4)
		v.append(d * ri)
		cl.append(Color(c.r, c.g, c.b, alpha * 0.2))
		v.append(d * lerpf(ri, r1, 0.7))
		cl.append(Color(c.r, c.g, c.b, alpha))
		v.append(d * r1)
		cl.append(Color(1, 1, 1, alpha))
	for i in seg:
		for k in 2:
			var a0 := i * 3 + k
			var b0 := (i + 1) * 3 + k
			idx.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	var m := add_mat(Color(0.85, 0.85, 0.85, 0.85))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = center
	mi.rotation = Vector3(tilt, 0, tilt * 0.5)
	var tw := mi.create_tween()
	tw.tween_property(mi, "rotation:y", spin, t).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3(1.15, 1, 1.15), t)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, t).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

# ---------- สายฟ้า (เส้นหยักระหว่างสองจุด กะพริบหลายครั้ง) ----------
static func lightning(parent: Node, a: Vector3, b: Vector3, c: Color, t: float = 0.35, jag: float = 0.5, thick: float = 0.04) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	var core := add_mat(Color(1.6, 1.6, 1.6, 1.0))
	var glow := add_mat(Color(c.r * 1.5, c.g * 1.5, c.b * 1.5, 0.55))
	var build := func() -> void:
		for ch in root.get_children():
			ch.queue_free()
		var n := maxi(4, int(a.distance_to(b) / 0.8))
		var pts: Array = [a]
		var side := (b - a).cross(Vector3.UP).normalized()
		if side.length() < 0.1:
			side = Vector3.RIGHT
		var up := side.cross(b - a).normalized()
		for i in range(1, n):
			var k := float(i) / n
			var off := side * randf_range(-jag, jag) + up * randf_range(-jag, jag)
			pts.append(a.lerp(b, k) + off * sin(k * PI))
		pts.append(b)
		for i in pts.size() - 1:
			for layer in 2:
				var p0: Vector3 = pts[i]
				var p1: Vector3 = pts[i + 1]
				var mi := MeshInstance3D.new()
				var cy := CylinderMesh.new()
				var r := thick * (1.0 if layer == 0 else 3.0)
				cy.top_radius = r
				cy.bottom_radius = r
				cy.height = p0.distance_to(p1) + r
				cy.radial_segments = 6
				cy.rings = 1
				mi.mesh = cy
				mi.material_override = core if layer == 0 else glow
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mi)
				mi.global_transform = _segment_xf(p0, p1)
	build.call()
	var tw := root.create_tween()
	for i in 3:
		tw.tween_interval(t / 4.0)
		tw.tween_callback(build)
	tw.tween_property(glow, "albedo_color:a", 0.0, t / 4.0)
	tw.parallel().tween_property(core, "albedo_color:a", 0.0, t / 4.0)
	tw.tween_callback(root.queue_free)

static func _segment_xf(p0: Vector3, p1: Vector3) -> Transform3D:
	var dir := (p1 - p0).normalized()
	var ref := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var x := ref.cross(dir).normalized()
	var z := x.cross(dir).normalized()
	return Transform3D(Basis(x, dir, z), (p0 + p1) * 0.5)

# ---------- ลำแสงเลเซอร์ (แกนขาว + เปลือกเรืองแสง fresnel) ----------
static func beam(parent: Node, a: Vector3, b: Vector3, c: Color, width: float = 0.05, t: float = 0.14) -> void:
	for layer in 2:
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		var r := width * (1.0 if layer == 0 else 3.2)
		cy.top_radius = r
		cy.bottom_radius = r
		cy.height = a.distance_to(b)
		cy.radial_segments = 10
		cy.rings = 1
		mi.mesh = cy
		var m: Material
		if layer == 0:
			m = add_mat(Color(1.8, 1.8, 1.8, 1.0))
		else:
			m = fresnel_mat(c, 0.0, 0.8, 0.25)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.global_transform = _segment_xf(a, b)
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3(0.2, 1, 0.2), t)
		tw.tween_callback(mi.queue_free)

# ---------- ลำแสงตั้งจากฟ้า (ใช้ตอนวางป้อมปืน) ----------
static func pillar(parent: Node, p: Vector3, c: Color, h: float = 12.0, r: float = 0.6, t: float = 0.6) -> void:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r * 0.3
	cy.bottom_radius = r
	cy.height = h
	cy.radial_segments = 24
	cy.cap_top = false
	cy.cap_bottom = false
	mi.mesh = cy
	var m := fresnel_mat(c, 6.0, 1.2, 0.15)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = p + Vector3(0, h * 0.5, 0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.05, 1, 0.05), t).set_ease(Tween.EASE_IN)
	tw.parallel().tween_method(func(x: float): m.set_shader_parameter("fade", x), 1.0, 0.0, t)
	tw.tween_callback(mi.queue_free)

## ประกายไฟฟ้าเกาะตัวหุ่นยนต์ระหว่างโดนแฮก
static func attach_static(target: Node3D, c: Color, height: float, t: float) -> void:
	var ps := CPUParticles3D.new()
	if _spark_mesh == null:
		sparks(target, target.global_position, c, 1, 0.1, 0.1)
	ps.mesh = _spark_mesh
	ps.material_override = add_mat(c)
	ps.amount = 26
	ps.lifetime = 0.35
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = Vector3(0.4, height * 0.45, 0.4)
	ps.direction = Vector3.UP
	ps.spread = 180.0
	ps.initial_velocity_min = 1.0
	ps.initial_velocity_max = 3.0
	ps.gravity = Vector3.ZERO
	ps.scale_amount_min = 0.03
	ps.scale_amount_max = 0.08
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(c.r, c.g, c.b, 0))
	ps.color_ramp = g
	ps.local_coords = false
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target.add_child(ps)
	ps.position = Vector3(0, height * 0.5, 0)
	ps.emitting = true
	var tw := ps.create_tween()
	tw.tween_interval(t)
	tw.tween_callback(func(): ps.emitting = false)
	tw.tween_interval(0.5)
	tw.tween_callback(ps.queue_free)
