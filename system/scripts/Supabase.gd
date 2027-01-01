extends Node
## เชื่อมต่อ Supabase (Autoload ชื่อ "Supabase"): สมัคร/เข้าสู่ระบบด้วยอีเมล,
## ลืมรหัสผ่าน, จำการเข้าสู่ระบบ และบันทึกความคืบหน้าขึ้นคลาวด์ (ตาราง game_saves)
## ตั้งค่า URL และ anon/publishable key ที่ res://system/data/supabase.json

const CONFIG_PATH := "res://system/data/supabase.json"
const SESSION_PATH := "user://supabase_session.json"
const SAVE_INTERVAL := 8.0

var url := ""
var anon_key := ""

var access_token := ""
var refresh_token := ""
var expires_at := 0.0
var user_id := ""
var email := ""
var meta := {}
var remember := true

var _dirty_save = null
var _save_t := 0.0
var _uploading := false

func _ready() -> void:
	if FileAccess.file_exists(CONFIG_PATH):
		var c = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		if c is Dictionary:
			url = String(c.get("url", "")).strip_edges().trim_suffix("/")
			anon_key = String(c.get("anon_key", "")).strip_edges()
	get_tree().set_auto_accept_quit(false)

## ตั้งค่าแล้วหรือยัง (ถ้ายัง เกมจะใช้บัญชีในเครื่องแทน)
func configured() -> bool:
	return url.begins_with("https://") and anon_key != "" and not anon_key.begins_with("YOUR")

func logged_in() -> bool:
	return access_token != "" and user_id != ""

func display_name() -> String:
	var n := String(meta.get("username", meta.get("full_name", meta.get("name", ""))))
	return n if n != "" else email.get_slice("@", 0)

# ---------------- HTTP ----------------
func _req(method: int, path: String, body = null, token: String = "", extra: PackedStringArray = PackedStringArray()) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 20.0
	add_child(h)
	var headers := PackedStringArray(["apikey: " + anon_key, "Content-Type: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	headers.append_array(extra)
	var err := h.request(url + path, headers, method, "" if body == null else JSON.stringify(body))
	if err != OK:
		h.queue_free()
		return {"ok": false, "code": 0, "data": null, "error": "เชื่อมต่อเซิร์ฟเวอร์ไม่ได้"}
	var res: Array = await h.request_completed
	h.queue_free()
	var code: int = res[1]
	var txt := (res[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(txt) if txt.strip_edges() != "" else null
	var ok: bool = res[0] == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	return {"ok": ok, "code": code, "data": data, "error": "" if ok else _err_text(res[0], code, data)}

func _err_text(result: int, code: int, data) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return "เชื่อมต่ออินเทอร์เน็ตไม่ได้ ลองใหม่อีกครั้ง"
	var ec := ""
	var msg := ""
	if data is Dictionary:
		ec = String(data.get("error_code", data.get("error", "")))
		msg = String(data.get("msg", data.get("error_description", data.get("message", ""))))
	var low := (ec + " " + msg).to_lower()
	if low.contains("invalid_credentials") or low.contains("invalid login") or low.contains("invalid_grant"):
		return "อีเมลหรือรหัสผ่านไม่ถูกต้อง"
	if low.contains("email_not_confirmed") or low.contains("not confirmed"):
		return "ยังไม่ได้ยืนยันอีเมล — เปิดลิงก์ยืนยันในกล่องจดหมายก่อน"
	if low.contains("already") and (low.contains("registered") or low.contains("exists")):
		return "อีเมลนี้สมัครสมาชิกแล้ว"
	if low.contains("same_password") or low.contains("different from the old"):
		return "รหัสผ่านใหม่ต้องไม่ซ้ำกับรหัสเดิม"
	if low.contains("weak_password") or low.contains("password should"):
		return "รหัสผ่านง่ายเกินไป (อย่างน้อย 6 ตัวอักษร)"
	if low.contains("email_address_invalid") or low.contains("invalid format") or low.contains("unable to validate email"):
		return "รูปแบบอีเมลไม่ถูกต้อง"
	if code == 429 or low.contains("rate limit"):
		return "ส่งคำขอบ่อยเกินไป รอสักครู่แล้วลองใหม่"
	if low.contains("signup") and low.contains("disabled"):
		return "ระบบปิดการสมัครสมาชิกอยู่"
	if code >= 500:
		return "เซิร์ฟเวอร์ขัดข้อง (%d) ลองใหม่ภายหลัง" % code
	return msg if msg != "" else "เกิดข้อผิดพลาด (%d)" % code

# ---------------- เซสชัน ----------------
func _set_session(d: Dictionary) -> void:
	access_token = String(d.get("access_token", ""))
	refresh_token = String(d.get("refresh_token", refresh_token))
	expires_at = Time.get_unix_time_from_system() + float(d.get("expires_in", 3600))
	var u = d.get("user", null)
	if u is Dictionary:
		_set_user(u)
	_store_session()

func _set_user(u: Dictionary) -> void:
	user_id = String(u.get("id", ""))
	email = String(u.get("email", ""))
	var m = u.get("user_metadata", {})
	meta = m if m is Dictionary else {}

func _store_session() -> void:
	if remember and refresh_token != "":
		var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
		f.store_string(JSON.stringify({"refresh_token": refresh_token}))
	elif FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(SESSION_PATH)

func has_saved_session() -> bool:
	return FileAccess.file_exists(SESSION_PATH)

## ใช้ refresh token ที่จำไว้เข้าสู่ระบบอัตโนมัติ
func restore_session() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(SESSION_PATH))
	if not (d is Dictionary) or String(d.get("refresh_token", "")) == "":
		return {"ok": false, "error": ""}
	refresh_token = d["refresh_token"]
	remember = true
	var r := await _refresh()
	if not r["ok"]:
		_clear()
	return r

func _refresh() -> Dictionary:
	var r := await _req(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", {"refresh_token": refresh_token})
	if r["ok"] and r["data"] is Dictionary:
		_set_session(r["data"])
	return r

## คืน token ที่ยังใช้ได้ (ต่ออายุให้ถ้าใกล้หมด)
func _token() -> String:
	if access_token != "" and Time.get_unix_time_from_system() > expires_at - 60.0 and refresh_token != "":
		await _refresh()
	return access_token

func _clear() -> void:
	access_token = ""
	refresh_token = ""
	user_id = ""
	email = ""
	meta = {}
	_dirty_save = null
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(SESSION_PATH)

## ทดสอบว่า URL และ key ถูกต้อง (เรียก /auth/v1/settings ซึ่งใช้แค่ apikey)
func check_connection() -> Dictionary:
	if not configured():
		return {"ok": false, "error": "ยังไม่ได้ใส่ URL / key ใน system/data/supabase.json"}
	var r := await _req(HTTPClient.METHOD_GET, "/auth/v1/settings")
	if not r["ok"]:
		if r["code"] == 401 or r["code"] == 403:
			r["error"] = "key ของ Supabase ไม่ถูกต้อง (ตรวจ anon_key)"
		elif r["code"] == 0 or r["code"] == 404:
			r["error"] = "เชื่อม Supabase ไม่ได้ (ตรวจ url หรืออินเทอร์เน็ต)"
	return r

# ---------------- บัญชี ----------------
func sign_in(mail: String, pw: String, keep: bool) -> Dictionary:
	remember = keep
	var r := await _req(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password", {"email": mail.strip_edges(), "password": pw})
	if r["ok"] and r["data"] is Dictionary:
		_set_session(r["data"])
	return r

## สมัครสมาชิก: ถ้าโปรเจกต์เปิดยืนยันอีเมล จะยังไม่ได้เซสชันจนกว่าจะกดลิงก์ในอีเมล
func sign_up(mail: String, pw: String, username: String) -> Dictionary:
	var r := await _req(HTTPClient.METHOD_POST, "/auth/v1/signup", {"email": mail.strip_edges(), "password": pw, "data": {"username": username.strip_edges()}})
	if r["ok"] and r["data"] is Dictionary:
		var d: Dictionary = r["data"]
		r["needs_confirm"] = not d.has("access_token")
		# Supabase ตอบสำเร็จแต่ไม่มี identity = อีเมลนี้สมัครไว้แล้ว (กันการเดาอีเมล)
		if d.has("identities") and d["identities"] is Array and (d["identities"] as Array).is_empty():
			return {"ok": false, "error": "อีเมลนี้สมัครสมาชิกแล้ว"}
	return r

func send_reset(mail: String) -> Dictionary:
	return await _req(HTTPClient.METHOD_POST, "/auth/v1/recover", {"email": mail.strip_edges()})

## ตั้งรหัสผ่านใหม่ด้วย token จากลิงก์ในอีเมล
func set_password(token: String, pw: String) -> Dictionary:
	return await _req(HTTPClient.METHOD_PUT, "/auth/v1/user", {"password": pw}, token)

## เว็บ: อ่านค่าที่ Supabase แนบมากับลิงก์ในอีเมล (#access_token=...&type=recovery) แล้วลบออกจากแถบที่อยู่
func take_link() -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var h = JavaScriptBridge.eval("(() => { const h = location.hash; if (!/access_token=|error_description=/.test(h)) return ''; history.replaceState(null, '', location.pathname + location.search); return h.slice(1); })()", true)
	var d := {}
	for kv in String(h if h != null else "").split("&", false):
		d[kv.get_slice("=", 0)] = kv.substr(kv.find("=") + 1).replace("+", " ").uri_decode()
	return d

func sign_out() -> void:
	await flush_save()
	if access_token != "":
		_req(HTTPClient.METHOD_POST, "/auth/v1/logout", {}, access_token)
	_clear()

# ---------------- บันทึกความคืบหน้าบนคลาวด์ ----------------
## โหลดเซฟจากตาราง game_saves: {"ok", "save"} (save = null คือยังไม่เคยเซฟ)
func load_save() -> Dictionary:
	var t := await _token()
	var r := await _req(HTTPClient.METHOD_GET, "/rest/v1/game_saves?select=save&user_id=eq." + user_id, null, t)
	var s = null
	if r["ok"] and r["data"] is Array and (r["data"] as Array).size() > 0:
		s = r["data"][0].get("save", null)
	return {"ok": r["ok"], "save": s if s is Dictionary else null, "error": r["error"]}

## จดไว้ว่าต้องอัปโหลด (อัปโหลดจริงทุก ๆ SAVE_INTERVAL วินาที ไม่ยิงถี่)
func queue_save(save: Dictionary) -> void:
	if logged_in():
		_dirty_save = save.duplicate(true)

func flush_save() -> void:
	if _dirty_save == null or not logged_in():
		return
	while _uploading:
		await get_tree().process_frame
	if _dirty_save == null:
		return
	var s: Dictionary = _dirty_save
	_dirty_save = null
	_uploading = true
	var t := await _token()
	var body := {"user_id": user_id, "username": display_name(), "save": s, "updated_at": Time.get_datetime_string_from_system(true) + "Z"}
	var r := await _req(HTTPClient.METHOD_POST, "/rest/v1/game_saves?on_conflict=user_id", body, t,
		PackedStringArray(["Prefer: resolution=merge-duplicates,return=minimal"]))
	_uploading = false
	if not r["ok"]:
		push_warning("Supabase save failed: " + String(r["error"]))
		if _dirty_save == null:
			_dirty_save = s

func _process(delta: float) -> void:
	_save_t += delta
	if _save_t >= SAVE_INTERVAL and _dirty_save != null and not _uploading:
		_save_t = 0.0
		flush_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_after_flush()

func _quit_after_flush() -> void:
	if _dirty_save != null and logged_in():
		var done := [false]
		var f := func():
			await flush_save()
			done[0] = true
		f.call()
		var t0 := Time.get_ticks_msec()
		while not done[0] and Time.get_ticks_msec() - t0 < 4000:
			await get_tree().process_frame
	get_tree().quit()
