-- ===================================================
-- ستريك: شغّل هذا الملف مرة وحدة في Supabase > SQL Editor
-- ===================================================

-- 1) المستخدمين (ما يقدر أحد يقراهم من المتصفح، بس عن طريق الدوال)
create table if not exists users (
  username     text primary key,        -- اليوزر اللي تدخله
  display_name text not null,           -- AN أو AB
  pwd_hash     text not null,
  pin_hash     text
);
alter table users enable row level security;

-- 2) المهام (مشتركة)
create table if not exists tasks (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  created_at timestamptz default now()
);

-- 3) العلامات: ✓ (v) أو ✗ (x) لكل مهمة ولكل يوم ولكل شخص
create table if not exists marks (
  task_id    uuid references tasks(id) on delete cascade,
  day        date not null,
  username   text not null,
  status     text not null check (status in ('v','x')),
  updated_at timestamptz default now(),
  primary key (task_id, day, username)
);

alter table tasks enable row level security;
alter table marks enable row level security;

create policy "tasks read"   on tasks for select to anon using (true);
create policy "tasks insert" on tasks for insert to anon with check (true);
create policy "marks read"   on marks for select to anon using (true);
create policy "marks insert" on marks for insert to anon with check (true);
create policy "marks update" on marks for update to anon using (true) with check (true);

-- حد أقصى 3 مهام
create or replace function limit_tasks() returns trigger language plpgsql as $$
begin
  if (select count(*) from tasks) >= 3 then
    raise exception 'max 3 tasks';
  end if;
  return new;
end $$;

drop trigger if exists tasks_limit on tasks;
create trigger tasks_limit before insert on tasks
  for each row execute function limit_tasks();

-- 4) الدوال (هي اللي تتحقق من الباسورد والبن)
create or replace function login(p_user text, p_hash text) returns boolean
language sql security definer set search_path = public as $$
  select exists(select 1 from users where username = p_user and pwd_hash = p_hash);
$$;

create or replace function has_pin(p_user text) returns boolean
language sql security definer set search_path = public as $$
  select exists(select 1 from users where username = p_user and pin_hash is not null);
$$;

create or replace function check_pin(p_user text, p_hash text) returns boolean
language sql security definer set search_path = public as $$
  select exists(select 1 from users where username = p_user and pin_hash = p_hash);
$$;

create or replace function set_pin(p_user text, p_pwd_hash text, p_pin_hash text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  update users set pin_hash = p_pin_hash
    where username = p_user and pwd_hash = p_pwd_hash;
  return found;
end $$;

create or replace function get_users()
returns table(username text, display_name text)
language sql security definer set search_path = public as $$
  select u.username, u.display_name from users u;
$$;

grant execute on function login(text,text), has_pin(text), check_pin(text,text),
  set_pin(text,text,text), get_users() to anon;

-- 5) التحديث الفوري (عشان التنبيه يجي للثاني)
alter publication supabase_realtime add table marks;

-- ===================================================
-- 6) المستخدمين: غيّر القيم قبل التشغيل
--    USERNAME_1 / PASSWORD_1 و USERNAME_2 / PASSWORD_2
--    الهاش لازم يكون: username:password بـ SHA-256
--    (pgcrypto موجود افتراضياً في Supabase)
-- ===================================================
insert into users (username, display_name, pwd_hash) values
  ('USERNAME_1', 'AN', encode(extensions.digest('USERNAME_1:PASSWORD_1','sha256'),'hex')),
  ('USERNAME_2', 'AB', encode(extensions.digest('USERNAME_2:PASSWORD_2','sha256'),'hex'));

-- ===================================================
-- إعادة تعيين البن لشخص (تنفذه أنت في SQL Editor):
--   update users set pin_hash = null where username = 'USERNAME_1';
-- ===================================================

-- ===================================================
-- سبب ✗ (يتخزن مع العلامة نفسها)
-- ===================================================
alter table marks add column if not exists reason text;

-- ===================================================
-- جدول الأسباب: ما ينحذف ولا ينكتب فوقه (حتى لو غيّرت العلامة بعدين)
-- ما فيه FK على المهام، فحذف مهمة ما يمسح أسبابها
-- ===================================================
create table if not exists reasons (
  id         uuid primary key default gen_random_uuid(),
  task_id    uuid not null,
  day        date not null,
  username   text not null,
  reason     text not null,
  created_at timestamptz default now()
);

alter table reasons enable row level security;
create policy "reasons read"   on reasons for select to anon using (true);
create policy "reasons insert" on reasons for insert to anon with check (true);
-- ما فيه سياسة update ولا delete: الأسباب ما تنعدل ولا تنحذف من المتصفح
revoke update, delete on reasons from anon;

-- منع الحذف حتى لو أحد دخل من SQL بالخطأ
create or replace function block_reason_change() returns trigger language plpgsql as $$
begin
  raise exception 'reasons are append-only';
end $$;
drop trigger if exists reasons_no_update on reasons;
create trigger reasons_no_update before update or delete on reasons
  for each row execute function block_reason_change();

alter publication supabase_realtime add table reasons;

-- نقل الأسباب القديمة (اللي انحفظت داخل marks) إلى الجدول الجديد
insert into reasons (task_id, day, username, reason, created_at)
select task_id, day, username, reason, updated_at
from marks
where status = 'x' and reason is not null
  and not exists (select 1 from reasons r where r.task_id = marks.task_id and r.day = marks.day and r.username = marks.username);
