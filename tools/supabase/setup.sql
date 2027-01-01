-- Quest Survival: ตารางเก็บความคืบหน้าผู้เล่น
-- วิธีใช้: Supabase Dashboard → SQL Editor → วางทั้งไฟล์นี้ → Run

create table if not exists public.game_saves (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  username   text,
  save       jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.game_saves enable row level security;

-- ผู้เล่นอ่าน/เขียนได้เฉพาะเซฟของตัวเอง
drop policy if exists "read own save" on public.game_saves;
create policy "read own save" on public.game_saves
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "insert own save" on public.game_saves;
create policy "insert own save" on public.game_saves
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists "update own save" on public.game_saves;
create policy "update own save" on public.game_saves
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- สิทธิ์เรียกผ่าน API: เฉพาะผู้เล่นที่ล็อกอินแล้ว (โปรเจกต์ใหม่อาจไม่ให้สิทธิ์นี้อัตโนมัติ)
revoke all on public.game_saves from anon, authenticated;
grant select, insert, update on public.game_saves to authenticated;

-- กันการยัดข้อมูลขนาดใหญ่ (เซฟปกติเล็กกว่า 1 KB)
alter table public.game_saves drop constraint if exists game_saves_size;
alter table public.game_saves add constraint game_saves_size
  check (octet_length(save::text) <= 16384 and char_length(username) <= 200);
