class_name WebField
extends Node
## ช่องกรอกของเบราว์เซอร์ วางทับ LineEdit พอดี (ใช้เฉพาะเว็บบนจอสัมผัส)
## มือถือเปิดคีย์บอร์ดเฉพาะเมื่อผู้ใช้แตะช่องกรอกจริงของหน้าเว็บ การสั่งเปิดจาก Godot มาช้าไปและมักถูกบล็อก

const JS := """
window.qsField = window.qsField || (() => {
	const m = {};
	let n = 0;
	// คีย์บอร์ดบางเครื่อง (เช่น Messenger) ย่อหน้าเว็บ: ตรึงความสูงที่เกมเห็นไว้ แล้วย้ายช่องที่พิมพ์ไปเป็นแถบเหนือคีย์บอร์ด
	const vv = window.visualViewport;
	const desc = Object.getOwnPropertyDescriptor(window, 'innerHeight');
	const real = () => desc && desc.get ? desc.get.call(window) : document.documentElement.clientHeight;
	let active = null, frozenH = 0, frozenW = 0, shrunk = false;
	const visible = () => vv ? Math.min(real(), vv.height * vv.scale) : real();
	const release = () => {
		if (!frozenH) return;
		frozenH = 0;
		shrunk = false;
		if (desc) Object.defineProperty(window, 'innerHeight', desc);
		window.scrollTo(0, 0);
	};
	const freeze = () => {
		if (frozenH) return;
		frozenH = real();
		frozenW = window.innerWidth;
		Object.defineProperty(window, 'innerHeight', { configurable: true, get: () => frozenH });
	};
	const layout = (e) => {
		const a = e.qsArgs;
		if (!a || !a[0]) { e.style.display = 'none'; return; }
		const [, x, y, w, h, fs, secret] = a;
		const s = e.style;
		if (e === active && shrunk) {
			const bh = Math.min(52, vv ? vv.height : real());
			s.left = (vv ? vv.offsetLeft : 0) + 'px';
			s.top = (vv ? vv.offsetTop : 0) + 'px';
			s.width = (vv ? vv.width : window.innerWidth) + 'px';
			s.height = bh + 'px';
			s.fontSize = Math.max(16, Math.min(20, bh * 0.45)) + 'px';
			s.padding = '0 14px';
			s.borderWidth = '2px';
			s.borderRadius = '0';
			s.zIndex = 6;
		} else {
			const r = document.getElementById('canvas').getBoundingClientRect(), k = r.height;
			s.left = r.left + x * r.width + 'px';
			s.top = r.top + y * k + 'px';
			s.width = w * r.width + 'px';
			s.height = h * k + 'px';
			s.fontSize = fs * k + 'px';
			s.padding = '0 ' + fs * k * 0.6 + 'px';
			s.borderWidth = Math.max(1, fs * k * 0.12) + 'px';
			s.borderRadius = fs * k * 0.6 + 'px';
			s.zIndex = 5;
		}
		const t = secret ? 'password' : 'text';
		if (e.type !== t) e.type = t;
		s.display = 'block';
	};
	const onView = () => {
		if (!frozenH) return;
		if (window.innerWidth !== frozenW) { // หมุนจอ
			release();
			if (active) active.blur();
			return;
		}
		if (!active) return;
		if (visible() < frozenH * 0.8) shrunk = true;
		else if (shrunk && visible() > frozenH * 0.9) { active.blur(); return; } // ผู้ใช้ปิดคีย์บอร์ดเอง
		layout(active);
	};
	window.addEventListener('resize', onView);
	if (vv) { vv.addEventListener('resize', onView); vv.addEventListener('scroll', onView); }
	const onBlur = (e) => {
		if (active === e) active = null;
		layout(e);
		const t0 = Date.now();
		const wait = () => { // รอคีย์บอร์ดเลื่อนลงก่อนค่อยคืนขนาดจริง
			if (active || !frozenH) return;
			if (visible() >= frozenH * 0.9 || Date.now() - t0 > 1500) release();
			else setTimeout(wait, 80);
		};
		setTimeout(wait, 80);
	};
	return {
		make(cb, hint) {
			const e = document.createElement('input');
			e.placeholder = hint;
			e.autocapitalize = 'none';
			e.autocomplete = 'off';
			e.spellcheck = false;
			e.setAttribute('autocorrect', 'off');
			e.setAttribute('aria-label', hint);
			e.style.cssText = 'position:fixed;display:none;box-sizing:border-box;margin:0;z-index:5;outline:none;'
				+ 'color:#fff;background:#0c1a31;border:solid #2a5a99;font-family:system-ui,sans-serif;touch-action:manipulation';
			e.addEventListener('input', () => cb('input', e.value));
			// iOS ซูมหน้าเว็บเองถ้าตัวอักษรในช่องเล็กกว่า 16px ตอนแตะ
			e.addEventListener('pointerdown', () => { if (parseFloat(e.style.fontSize) < 16) e.style.fontSize = '16px'; });
			e.addEventListener('focus', () => { e.style.borderColor = '#19c8ff'; freeze(); active = e; onView(); });
			e.addEventListener('blur', () => { e.style.borderColor = '#2a5a99'; onBlur(e); });
			e.addEventListener('paste', (ev) => ev.stopPropagation());
			e.addEventListener('keydown', (ev) => {
				if (ev.key === 'Enter' && !ev.isComposing) {
					ev.preventDefault();
					cb('enter', e.value);
					if (document.activeElement === e) e.blur();
				}
			});
			document.body.appendChild(e);
			m[++n] = e;
			return n;
		},
		place(id, show, x, y, w, h, fs, secret) {
			m[id].qsArgs = [show, x, y, w, h, fs, secret];
			layout(m[id]);
		},
		setText(id, v) { m[id].value = v; },
		focus(id) { m[id].focus(); },
		drop(id) {
			const e = m[id];
			delete m[id];
			e.qsArgs = null;
			if (active === e) e.blur();
			e.remove();
		},
	};
})();
"""

var line: LineEdit
var js: JavaScriptObject
var cb: JavaScriptObject
var id := 0
var last_text := ""
var last_place: Array = []

static func needed() -> bool:
	return OS.has_feature("web") and Game.is_touch

func _ready() -> void:
	line = get_parent()
	line.virtual_keyboard_enabled = false
	JavaScriptBridge.eval(JS, true)
	js = JavaScriptBridge.get_interface("qsField")
	cb = JavaScriptBridge.create_callback(_on_js)
	id = int(js.make(cb, line.placeholder_text))
	line.focus_entered.connect(func():
		_sync()
		js.focus(id)
		line.release_focus.call_deferred())
	_sync()

func _exit_tree() -> void:
	if js != null and id > 0:
		js.drop(id)
		id = 0

func _on_js(args: Array) -> void:
	last_text = str(args[1])
	line.text = last_text
	if args[0] == "enter":
		line.text_submitted.emit(last_text)

func _process(_d: float) -> void:
	_sync()

func _sync() -> void:
	if id == 0:
		return
	if line.text != last_text:
		last_text = line.text
		js.setText(id, last_text)
	var vp := line.get_viewport()
	var win := Vector2(vp.get_window().size)
	var r := vp.get_final_transform() * line.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, line.size)
	var fs: float = line.get_theme_font_size("font_size") * r.size.y / maxf(line.size.y, 1.0)
	var p := [line.is_visible_in_tree() and not _covered(), r.position.x / win.x, r.position.y / win.y, r.size.x / win.x, r.size.y / win.y, fs / win.y, line.secret, win]
	if p != last_place:
		last_place = p
		js.place(id, p[0], p[1], p[2], p[3], p[4], p[5], p[6])

## ช่องของหน้าเว็บอยู่เหนือภาพเกมเสมอ จึงต้องซ่อนเมื่อมีหน้าต่างอื่นเปิดทับ
func _covered() -> bool:
	var top: Node = null
	for o in get_tree().get_nodes_in_group("dialog_overlay"):
		if not o.is_queued_for_deletion():
			top = o
	return top != null and not top.is_ancestor_of(line)
