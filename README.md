# Quest Survival 2

เกม 3D แอ็กชันผจญภัยสอนพื้นฐานการเขียนโปรแกรม สร้างด้วย **Godot 4.7** ผู้เล่นรับบทเป็นครู 1 ใน 4 คน ทำเควสในตึก เก็บชิ้นส่วนมาประดิษฐ์อาวุธ และหนีออกจากเมืองที่ AI ยึดครอง

![หน้าเลือกตัวละคร](docs/select.png)
![ในเกม](docs/gameplay.png)

## เล่นบนเว็บ

**https://watcharakornssr-droid.github.io/quest2/**

ใช้คอมพิวเตอร์กับ Chrome หรือ Edge โหลดครั้งแรกประมาณ 70 MB คลิกที่จอเพื่อหมุนกล้องด้วยเมาส์ กด Esc เพื่อปล่อยเมาส์ สมัครสมาชิกด้วยอีเมล เซฟเก็บบนคลาวด์ (Supabase) จึงเล่นต่อจากเครื่องอื่นได้

## เปิดเกมใน Godot

1. ติดตั้ง [Godot 4.7](https://godotengine.org/download) ขึ้นไป (รุ่น Standard)
2. ดาวน์โหลดหรือ clone โปรเจกต์นี้
3. เปิด Godot → **Import** → เลือกไฟล์ `project.godot`
4. รอ import ไฟล์ครั้งแรกให้เสร็จ แล้วกด **F5**

ไม่ต้องติดตั้งปลั๊กอินเพิ่ม และเล่นแบบออฟไลน์ได้ทันที

ฟอนต์ภาษาไทยแนบมาใน `assets/fonts/` แล้ว (สัญญาอนุญาต SIL OFL 1.1)

## ด่าน

| ด่าน | เนื้อหา |
|---|---|
| Sequence City | การเขียนโปรแกรมแบบตามลำดับ |
| Decision City | การเขียนโปรแกรมแบบเลือกทำ (if / else) |
| Loop City | การเขียนโปรแกรมแบบทำซ้ำ (loop) |
| AI King Core | ด่านสุดท้าย: เผชิญหน้า AI King (คำถามคละจากทุกด่าน) |

ด่าน 1–3 มีคลังคำถามด่านละ 22 ข้อ แต่ละรอบสุ่มคำถามเติมโค้ด 3 ข้อและคำถามความรู้ 3 ข้อ ไม่มีคำใบ้ ตอบผิดจะเด้งออกจากหน้าคำถาม และเปลี่ยนเป็นข้อใหม่เมื่อคุยกับ NPC อีกครั้ง แก้หรือเพิ่มคำถามได้ที่ `system/data/quests.json`

## สกิลประจำตัว

| ตัวละคร | สกิล |
|---|---|
| ครูดาว | LUNAR REAVER |
| ครูโอ๊ต | SYSTEM OVERRIDE |
| ครูอ๊อด | SENTINEL TURRET |
| ครูตูน | PHANTOM DASH |

## ปุ่มควบคุม

| ปุ่ม | การทำงาน | ปุ่ม | การทำงาน |
|---|---|---|---|
| W A S D | เดิน | R | สกิลประจำตัว |
| Shift | วิ่ง | Q | EMP / ยา |
| Space | กระโดด | G | ระเบิด |
| E | โต้ตอบ / เก็บของ | F | ไฟฉาย |
| คลิกซ้าย | โจมตี | 1–6 | เลือกอาวุธ |
| ล้อเมาส์ | ซูมกล้อง | 7 | ถือกุญแจ |
| Tab | กระเป๋า | M | แผนที่ |
| Esc | พักเกม | C | อุปกรณ์ที่สวมใส่ |
| Z | ใช้ EMP | X | ใช้ยา |
| V | สร้างและสวมเกราะ | | |

บนจอสัมผัสจะมีปุ่มบนหน้าจอให้อัตโนมัติ

## บัญชีออนไลน์

เกมเชื่อมกับ Supabase แล้ว ถ้าต้องการใช้โปรเจกต์ Supabase ของตัวเอง ให้ตั้งค่าตาม [tools/supabase/README.md](tools/supabase/README.md)

**ห้ามใส่ `service_role` หรือ `secret` key ใน `system/data/supabase.json`** ใช้ได้เฉพาะ anon / publishable key

## โครงสร้างไฟล์

```
project.godot        ไฟล์หลักของโปรเจกต์
assets/              โมเดล 3D เสียง รูปภาพ และฟอนต์
system/scenes/       ฉากหลัก
system/scripts/      โค้ดเกม (GDScript)
system/data/         เควสและค่าเชื่อมต่อ Supabase
tools/               สคริปต์ Python สร้างโมเดลและเสียง + คู่มือ Supabase
voice_samples/       ตัวอย่างเสียง AI King
docs/                ภาพประกอบ README
index.html, web/     เกมเวอร์ชันเว็บที่ export แล้ว (GitHub Pages)
export_presets.cfg   ค่าสำหรับ export เว็บ
```

## อัปเดตเวอร์ชันเว็บ

แก้เกมแล้วเว็บจะไม่เปลี่ยนเอง ต้อง export ใหม่:

1. ใน Godot เปิด **Editor → Manage Export Templates** แล้วติดตั้งชุดของเวอร์ชันที่ใช้ (ครั้งแรกครั้งเดียว)
2. **Project → Export → Web → Export Project** บันทึกทับ `web/index.html`
3. commit และ push โฟลเดอร์ `web/`

## สร้างโมเดลใหม่ (ไม่บังคับ)

ต้องมี Python 3 รันจากโฟลเดอร์หลักของโปรเจกต์:

```
pip install -r tools/requirements.txt
python tools/modelgen/teachers.py assets/models
python tools/modelgen/people.py assets/models civ_1 civ_2
```

`teachers.py` สร้างตัวละครที่เล่นได้ ส่วน `people.py` สร้าง NPC ใส่ชื่อต่อท้ายเพื่อสร้างเฉพาะบางตัว
