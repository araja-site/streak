-- ===================================================
-- ستريك: شغّل هذا الملف مرة وحدة في Supabase > SQL Editor
-- (لمشروع جديد. الحسابات تنضاف بعدين من Authentication)
-- ===================================================

-- 1) ملف كل مستخدم (يربط حساب الدخول باليوزر والاسم اللي يبين)
create table if not exists profiles (
  id           uuid primary key references auth.users(id) on delete cascade,
  username     text unique not null,
  display_name text not null            -- AN أو AB
);

-- 2) المهام (مشتركة)
create table if not exists tasks (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  created_at timestamptz default now()
);

-- 3) العلامات ✓ / ✗ لكل مهمة ولكل يوم ولكل شخص
create table if not exists marks (
  task_id    uuid references tasks(id) on delete cascade,
  day        date not null,
  username   text not null,
  status     text not null check (status in ('v','x')),
  updated_at timestamptz default now(),
  primary key (task_id, day, username)
);

-- 4) الأسباب: ما تنعدل ولا تنحذف
create table if not exists reasons (
  id         uuid primary key default gen_random_uuid(),
  task_id    uuid not null,              -- بدون FK عشان حذف مهمة ما يمسح أسبابها
  day        date not null,
  username   text not null,
  reason     text not null,
  created_at timestamptz default now()
);

alter table profiles enable row level security;
alter table tasks    enable row level security;
alter table marks    enable row level security;
alter table reasons  enable row level security;

-- ---------- الصلاحيات: بس المستخدمين المسجلين دخول ----------
-- profiles: يقرأ الكل (عشان الأسماء)، ما فيه كتابة من المتصفح
create policy "profiles read" on profiles for select to authenticated using (true);

-- tasks: يقرأ ويضيف الكل (الحد 3 بالـtrigger تحت)
create policy "tasks read"   on tasks for select to authenticated using (true);
create policy "tasks insert" on tasks for insert to authenticated with check (true);

-- marks: يقرأ الكل، بس يكتب الشخص علامته هو
create policy "marks read" on marks for select to authenticated using (true);
create policy "marks insert" on marks for insert to authenticated
  with check (username = (select p.username from profiles p where p.id = auth.uid()));
create policy "marks update" on marks for update to authenticated
  using (username = (select p.username from profiles p where p.id = auth.uid()))
  with check (username = (select p.username from profiles p where p.id = auth.uid()));

-- reasons: يقرأ الكل، يضيف بس باسمه، ما فيه update ولا delete
create policy "reasons read" on reasons for select to authenticated using (true);
create policy "reasons insert" on reasons for insert to authenticated
  with check (username = (select p.username from profiles p where p.id = auth.uid()));

revoke update, delete on reasons from anon, authenticated;
revoke all on profiles from anon;

create or replace function block_reason_change() returns trigger language plpgsql as $$
begin
  raise exception 'reasons are append-only';
end $$;
drop trigger if exists reasons_no_update on reasons;
create trigger reasons_no_update before update or delete on reasons
  for each row execute function block_reason_change();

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

-- 5) التحديث الفوري (التنبيهات)
alter publication supabase_realtime add table marks;
alter publication supabase_realtime add table reasons;

-- ===================================================
-- 6) إنشاء الحسابات (مرة وحدة، من الواجهة، مو من SQL):
--    Authentication > Users > Add user > Create new user
--    - Email:    USERNAME_1@streak.local   (نفس اليوزر + @streak.local)
--    - Password: الباسورد اللي تختاره
--    - فعّل "Auto Confirm User" (إذا ظهر الخيار)
--    كرر للشخص الثاني.
--
--    بعدين شغّل هذا عشان يربط الحسابات بالأسماء:
-- ===================================================
insert into profiles (id, username, display_name)
select id, 'USERNAME_1', 'AN' from auth.users where email = 'USERNAME_1@streak.local';

insert into profiles (id, username, display_name)
select id, 'USERNAME_2', 'AB' from auth.users where email = 'USERNAME_2@streak.local';

-- ===================================================
-- تغيير الباسورد: Authentication > Users > اضغط الشخص، وغيّر الباسورد من صفحة الحساب.
-- ===================================================
