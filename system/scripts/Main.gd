extends Node
## ตัวสลับหน้าจอ: ล็อกอิน → เลือกด่าน → เลือกตัวละคร → เล่นด่าน

var cur: Node

func _ready() -> void:
	show_login()

func _swap(n: Node) -> void:
	if cur != null:
		cur.queue_free()
	cur = n
	add_child(n)

func show_login() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var l := Login.new()
	l.main = self
	_swap(l)

func show_select() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var s := StageSelect.new()
	s.main = self
	_swap(s)

func show_chars(stage: int) -> void:
	if stage > int(Game.save["u"]):
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var c := CharSelect.new()
	c.main = self
	c.stage = stage
	_swap(c)

func start_level(i: int) -> void:
	if i > int(Game.save["u"]):
		return
	var lv := Level.new()
	lv.main = self
	lv.city = i
	_swap(lv)
