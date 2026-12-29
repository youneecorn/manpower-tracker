-- Manpower Tracker SG: run once in Supabase > SQL Editor.
-- Admins: emails listed in `admins`. Workers: a `workers` row whose email matches their login.

create table admins (email text primary key);
create table settings (id int primary key default 1 check (id = 1), data jsonb not null default '{}');
create table projects (
  id uuid primary key default gen_random_uuid(),
  name text not null, client text not null, client_addr text, loc text,
  pax int, lat float8, lng float8, radius int default 300,
  start_date date, end_date date,
  rate numeric not null default 0, cost numeric not null default 0,
  ot_mult numeric, ph_mult numeric, brk int default 60
);
create table workers (
  id uuid primary key default gen_random_uuid(),
  name text not null, email text unique, nric4 text, pass text, phone text,
  cost numeric, rest_day int default 0
);
create table att (
  id uuid primary key default gen_random_uuid(),
  pid uuid references projects on delete cascade,
  wid uuid references workers on delete cascade,
  tin timestamptz not null, tout timestamptz, brk int default 60,
  in_lat float8, in_lng float8, out_lat float8, out_lng float8,
  src text default 'admin', note text,
  bin timestamptz, bout timestamptz  -- billable in/out set by admin (null = rounded automatically)
);

create function is_admin() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from admins where lower(email) = lower(auth.jwt() ->> 'email')) $$;
create function my_wid() returns uuid language sql stable security definer set search_path = public as
$$ select id from workers where lower(email) = lower(auth.jwt() ->> 'email') $$;

alter table admins enable row level security;
alter table settings enable row level security;
alter table projects enable row level security;
alter table workers enable row level security;
alter table att enable row level security;
create policy admin_all on admins for all using (is_admin()) with check (is_admin());
create policy admin_all on settings for all using (is_admin()) with check (is_admin());
create policy admin_all on projects for all using (is_admin()) with check (is_admin());
create policy admin_all on workers for all using (is_admin()) with check (is_admin());
create policy admin_all on att for all using (is_admin()) with check (is_admin());
create policy own_row on workers for select using (id = my_wid());
create policy own_att on att for select using (wid = my_wid());

-- Workers never write directly: clock in/out goes through these functions, which use SERVER time.
create function whoami() returns json language sql stable security definer set search_path = public as $$
  select case when is_admin() then json_build_object('role', 'admin')
    else (select json_build_object('role', 'worker', 'wid', id, 'name', name) from workers where id = my_wid()) end $$;

create function my_projects() returns table (id uuid, name text, loc text, lat float8, lng float8, radius int)
language sql stable security definer set search_path = public as $$
  select id, name, loc, lat, lng, radius from projects
  where my_wid() is not null and (end_date is null or end_date >= current_date) order by name $$;

create or replace function clock_in(p_pid uuid, p_lat float8, p_lng float8) returns att
language plpgsql security definer set search_path = public as $$
declare w uuid := my_wid(); r att; p projects; d float8;
begin
  if w is null then raise exception 'Your login is not linked to a worker'; end if;
  if exists (select 1 from att where wid = w and tout is null and bout is null) then raise exception 'Already clocked in'; end if;
  select * into p from projects where id = p_pid;
  if p.id is null then raise exception 'Project not found'; end if;
  -- Block clock-in outside the site radius when the project has a site location set.
  if p.lat is not null and p.lng is not null then
    if p_lat is null or p_lng is null then
      raise exception 'Location is needed to clock in. Turn on GPS and allow location access, then try again.';
    end if;
    d := 12742000 * asin(sqrt(power(sin(radians(p_lat - p.lat) / 2), 2)
         + cos(radians(p.lat)) * cos(radians(p_lat)) * power(sin(radians(p_lng - p.lng) / 2), 2)));
    if d > coalesce(p.radius, 300) then
      raise exception 'You are % m from the site. Move within % m to clock in, or ask your supervisor.', round(d), coalesce(p.radius, 300);
    end if;
  end if;
  insert into att (pid, wid, tin, brk, in_lat, in_lng, src)
  values (p_pid, w, now(), coalesce(p.brk, 60), p_lat, p_lng, 'mobile')
  returning * into r;
  return r;
end $$;

create function clock_out(p_lat float8, p_lng float8) returns att
language plpgsql security definer set search_path = public as $$
declare r att;
begin
  update att set tout = now(), out_lat = p_lat, out_lng = p_lng
  where wid = my_wid() and tout is null and bout is null returning * into r;
  if r.id is null then raise exception 'Not clocked in'; end if;
  return r;
end $$;

-- Let logged-in users reach the tables and functions (row-level security above still decides what they see).
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant execute on all functions in schema public to authenticated;

-- Make yourself admin (use the email you will log in with):
-- insert into admins values ('you@yourcompany.sg');
