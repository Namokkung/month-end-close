-- Month-end close tracker · Supabase schema
-- Run once in Supabase: SQL Editor → New query → paste → Run

-- ---------- tables ----------
create table if not exists public.depts (
  code text primary key check (code ~ '^[A-Z0-9]{1,10}$'),
  name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.cfg_versions (
  dept text not null references public.depts(code) on update cascade on delete restrict,
  from_period text not null check (from_period ~ '^\d{4}-\d{2}$'),
  data jsonb not null,               -- {people:[], companies:[{code,short,name,owner}], jobs:[{no,name,dueText,due:{type,day}}], matrix:{code:{no:"P"|"X"}}}
  saved_by text,
  saved_at timestamptz not null default now(),
  primary key (dept, from_period)
);

create table if not exists public.close_items (
  dept text not null,
  period text not null check (period ~ '^\d{4}-\d{2}$'),
  company text not null,
  kpi_no int not null,
  status text not null default 'open' check (status in ('open','done','none')),
  done_date date,
  note text not null default '',
  recorded_by text,
  recorded_at timestamptz not null default now(),
  primary key (dept, period, company, kpi_no)
);
create index if not exists close_items_period_idx on public.close_items (period);

create table if not exists public.period_locks (
  period text not null check (period ~ '^\d{4}-\d{2}$'),
  dept text not null,
  locked_by text,
  locked_at timestamptz not null default now(),
  primary key (period, dept)
);

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9._-]{3,30}$'),
  role text not null default 'user' check (role in ('admin','user','viewer')),
  depts text[] not null default '{}',
  active boolean not null default true,
  created_at timestamptz not null default now()
);

-- ---------- helper functions (security definer so policies can read profiles) ----------
create or replace function public.is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and active)
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and active and role = 'admin')
$$;

create or replace function public.can_record(p_dept text, p_period text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.active
        and (p.role = 'admin' or (p.role = 'user' and p_dept = any (p.depts))))
    and not exists (select 1 from public.period_locks l where l.period = p_period and l.dept = p_dept)
$$;

-- admin resets another user's password (needs pgcrypto, enabled by default on Supabase)
create or replace function public.admin_set_password(p_user uuid, p_password text) returns void
language plpgsql security definer set search_path = public, extensions, auth as $$
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  if length(coalesce(p_password, '')) < 8 then raise exception 'password must be at least 8 characters'; end if;
  update auth.users
     set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')),
         updated_at = now()
   where id = p_user;
end $$;
revoke all on function public.admin_set_password(uuid, text) from public, anon;
grant execute on function public.admin_set_password(uuid, text) to authenticated;

-- ---------- row level security ----------
alter table public.depts        enable row level security;
alter table public.cfg_versions enable row level security;
alter table public.close_items  enable row level security;
alter table public.period_locks enable row level security;
alter table public.profiles     enable row level security;

-- everyone with an active profile can read everything
drop policy if exists r_depts on public.depts;               create policy r_depts on public.depts for select to authenticated using (public.is_member());
drop policy if exists r_cfg on public.cfg_versions;          create policy r_cfg on public.cfg_versions for select to authenticated using (public.is_member());
drop policy if exists r_items on public.close_items;         create policy r_items on public.close_items for select to authenticated using (public.is_member());
drop policy if exists r_locks on public.period_locks;        create policy r_locks on public.period_locks for select to authenticated using (public.is_member());
drop policy if exists r_profiles on public.profiles;         create policy r_profiles on public.profiles for select to authenticated using (public.is_member());

-- settings, locks and users: admins only
drop policy if exists w_depts on public.depts;               create policy w_depts on public.depts for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists w_cfg on public.cfg_versions;          create policy w_cfg on public.cfg_versions for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists w_locks on public.period_locks;        create policy w_locks on public.period_locks for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists w_profiles on public.profiles;         create policy w_profiles on public.profiles for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- status records: admin, or a recorder of that department, and only while the period is not locked
drop policy if exists i_items on public.close_items;
create policy i_items on public.close_items for insert to authenticated with check (public.can_record(dept, period));
drop policy if exists u_items on public.close_items;
create policy u_items on public.close_items for update to authenticated using (public.can_record(dept, period)) with check (public.can_record(dept, period));

-- ---------- realtime (live updates between users) ----------
do $$ begin
  begin alter publication supabase_realtime add table public.close_items;  exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.cfg_versions; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.period_locks; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.depts;        exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.profiles;     exception when duplicate_object then null; end;
end $$;
