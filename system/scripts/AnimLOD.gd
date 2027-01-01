class_name AnimLOD
extends Node
## ลดงานแอนิเมชันกระดูกในโหมดประหยัด (เว็บ/มือถือ): ตัวใกล้ขยับถี่ ตัวไกลขยับห่างขึ้น ตัวที่ไม่อยู่ในจอไม่ต้องคำนวณ

var anim: AnimationPlayer
var body: Node3D
var acc := 0.0
var wait := 0.0
var far := 45.0

static func attach(a: AnimationPlayer, b: Node3D, far_dist: float = 45.0) -> void:
	if a == null or not Game.low_quality:
		return
	var l := AnimLOD.new()
	l.anim = a
	l.body = b
	l.far = far_dist
	l.acc = randf() * 0.05   # กระจายงาน ไม่ให้ทุกตัวคำนวณในเฟรมเดียวกัน
	a.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	b.add_child(l)

func _process(delta: float) -> void:
	acc += delta
	if acc < wait:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var p := body.global_position + Vector3(0, 1, 0)
		var d := cam.global_position.distance_to(p)
		if d > far or (d > 8.0 and not cam.is_position_in_frustum(p)):
			acc = minf(acc, 0.25)
			wait = 0.0
			return
		wait = 0.03 if d < 10.0 else (0.05 if d < 22.0 else 0.1)
	anim.advance(acc)
	acc = 0.0
