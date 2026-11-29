-- Společné finance – vlož celé do Supabase → SQL Editor → Run.

create table if not exists members (
  email text primary key,
  name text not null,
  person text not null check (person in ('verca','domin')),
  created_at timestamptz default now()
);

create table if not exists tx (
  id text primary key,
  d date not null,
  a numeric not null,
  descr text,
  cp text,
  vs text,
  type text,
  cat text,
  who text,
  manual boolean default false,
  created_at timestamptz default now()
);

create table if not exists settings (
  k text primary key,
  v jsonb
);

create table if not exists plans (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  price numeric not null,
  month text,
  created_by text,
  created_at timestamptz default now()
);

create or replace function is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from members where lower(email) = lower(auth.jwt() ->> 'email'))
$$;

-- Domín se přidá sám: přihlásí se svým e-mailem a zadá párovací kód, který vidíš v nastavení.
create or replace function join_household(code text) returns boolean
language plpgsql security definer set search_path = public as $$
declare ok boolean;
begin
  select (v #>> '{}') = code into ok from settings where k = 'invite';
  if not coalesce(ok, false) then return false; end if;
  if exists (select 1 from members where person = 'domin') then return false; end if;
  insert into members(email, name, person) values (lower(auth.jwt() ->> 'email'), 'Domín', 'domin')
    on conflict (email) do nothing;
  delete from settings where k = 'invite';
  return true;
end $$;

alter table members enable row level security;
alter table tx enable row level security;
alter table settings enable row level security;
alter table plans enable row level security;

drop policy if exists m_read on members;
create policy m_read on members for select to authenticated using (is_member());
drop policy if exists t_all on tx;
create policy t_all on tx for all to authenticated using (is_member()) with check (is_member());
drop policy if exists s_all on settings;
create policy s_all on settings for all to authenticated using (is_member()) with check (is_member());
drop policy if exists p_all on plans;
create policy p_all on plans for all to authenticated using (is_member()) with check (is_member());

revoke all on function join_household(text) from public, anon;
grant execute on function join_household(text) to authenticated;

-- První členka se přidá ručně v SQL editoru (e-mail se do veřejného kódu nedává):
-- insert into members(email, name, person) values ('tvuj@email.cz', 'Paní Komárková', 'verca');

-- Wishlist
create table if not exists wishes (
  id uuid primary key default gen_random_uuid(),
  url text,
  title text,
  price numeric,
  image text,
  for_whom text not null,
  done boolean default false,
  created_by text,
  created_at timestamptz default now()
);
alter table wishes enable row level security;
drop policy if exists w_all on wishes;
create policy w_all on wishes for all to authenticated using (is_member()) with check (is_member());
