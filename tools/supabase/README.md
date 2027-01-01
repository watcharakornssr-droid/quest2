# เชื่อม Quest Survival กับ Supabase

เกมคุยกับ Supabase ผ่าน REST API โดยตรง (ไม่ต้องติดตั้งปลั๊กอินเพิ่ม)
โค้ดทั้งหมดอยู่ที่ `system/scripts/Supabase.gd` (โหลดอัตโนมัติชื่อ `Supabase`)

## 1. สร้างโปรเจกต์และเอาค่าเชื่อมต่อ
1. เข้า https://supabase.com → New project
2. ไปที่ **Project Settings → API** แล้วคัดลอก
   - **Project URL** เช่น `https://abcdefgh.supabase.co`
   - **anon public key** (หรือ **publishable key** `sb_publishable_...`)
   - ห้ามใช้ `service_role` / `secret` key ในเกมเด็ดขาด

## 2. ใส่ค่าในเกม
แก้ไฟล์ `system/data/supabase.json`

```json
{
  "url": "https://abcdefgh.supabase.co",
  "anon_key": "ใส่ anon หรือ publishable key ตรงนี้"
}
```

เวอร์ชันเว็บต้อง export ใหม่หลังแก้ไฟล์นี้ (ดู README หลัก)

เปิดเกม หน้าล็อกอินจะขึ้น **☁ เชื่อมต่อ Supabase แล้ว** ถ้าค่าถูกต้อง

## 3. สร้างตารางเซฟ
Supabase Dashboard → **SQL Editor** → วางไฟล์ `setup.sql` ทั้งไฟล์ → **Run**

ได้ตาราง `game_saves` (1 แถวต่อผู้เล่น) และ RLS ที่ให้แต่ละคนอ่าน/เขียนได้เฉพาะเซฟของตัวเอง

## 4. ตั้งค่าการสมัครสมาชิก
**Authentication → Sign In / Providers → Email**
- เปิด *Confirm email* = ผู้เล่นต้องกดลิงก์ในอีเมลก่อนเข้าเกม
- ปิด = สมัครแล้วเข้าเกมได้ทันที (สะดวกตอนทดสอบ)

**Authentication → URL Configuration → Site URL** ใส่ `https://watcharakornssr-droid.github.io/quest2/`
ไม่งั้นลิงก์ยืนยันในอีเมลจะพาไปหน้าที่เปิดไม่ได้

## โค้ดที่ใช้เรียก (อยู่ใน Supabase.gd แล้ว)

| งาน | ฟังก์ชัน | API ที่เรียก |
|---|---|---|
| ทดสอบการเชื่อมต่อ | `await Supabase.check_connection()` | `GET /auth/v1/settings` |
| สมัครสมาชิก | `await Supabase.sign_up(email, pw, ชื่อ)` | `POST /auth/v1/signup` |
| เข้าสู่ระบบ | `await Supabase.sign_in(email, pw, จดจำ)` | `POST /auth/v1/token?grant_type=password` |
| ลืมรหัสผ่าน | `await Supabase.send_reset(email)` | `POST /auth/v1/recover` |
| เข้าอัตโนมัติ | `await Supabase.restore_session()` | `POST /auth/v1/token?grant_type=refresh_token` |
| ออกจากระบบ | `await Supabase.sign_out()` | `POST /auth/v1/logout` |
| โหลดเซฟ | `await Supabase.load_save()` | `GET /rest/v1/game_saves` |
| บันทึกเซฟ | `Supabase.queue_save(dict)` (อัปโหลดทุก 8 วินาที และตอนปิดเกม) | `POST /rest/v1/game_saves` (upsert) |

ทุกฟังก์ชันคืน `{"ok": bool, "code": int, "data": ..., "error": "ข้อความภาษาไทย"}`

ตัวอย่างเรียกใช้เอง:

```gdscript
var r: Dictionary = await Supabase.sign_in("player@mail.com", "123456", true)
if r["ok"]:
	print("เข้าสู่ระบบแล้ว: ", Supabase.display_name())
	var save = (await Supabase.load_save())["save"]
else:
	print(r["error"])
```

ดูข้อมูลผู้เล่นได้ที่ **Table Editor → game_saves** และรายชื่อบัญชีที่ **Authentication → Users**
