-- Run this once in your Supabase project: SQL Editor > New query > paste > Run.
-- First replace the two codes below with your own. They are never sent to Claude.
--   FAMILY_CODE: what the boys type once on their device to save picks
--   DAD_CODE:    what you type to save your own ranks (keep this one to yourself)

create table if not exists readers (name text primary key);
create table if not exists marks (
  profile text not null, item text not null, data jsonb not null default '{}',
  updated_at timestamptz not null default now(), primary key (profile, item));
create table if not exists secrets (k text primary key, v text not null);

insert into secrets values ('family','FAMILY_CODE'),('dad','DAD_CODE')
  on conflict (k) do update set v = excluded.v;

alter table readers enable row level security;
alter table marks enable row level security;
alter table secrets enable row level security;  -- no policies: nobody can read it from the site
create policy "anyone reads readers" on readers for select using (true);
create policy "anyone reads marks" on marks for select using (true);

create or replace function set_mark(p_code text, p_profile text, p_item text, p_data jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_profile = 'Dad' then
    if p_code is distinct from (select v from secrets where k='dad') then raise exception 'wrong code'; end if;
  elsif p_code is distinct from (select v from secrets where k='family')
    and p_code is distinct from (select v from secrets where k='dad') then raise exception 'wrong code'; end if;
  if length(p_item) > 40 or length(p_profile) > 20 then raise exception 'too long'; end if;
  insert into marks(profile,item,data,updated_at) values (p_profile,p_item,p_data,now())
    on conflict (profile,item) do update set data = excluded.data, updated_at = now();
end $$;

create or replace function add_reader(p_code text, p_name text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_code is distinct from (select v from secrets where k='family')
    and p_code is distinct from (select v from secrets where k='dad') then raise exception 'wrong code'; end if;
  if length(p_name) between 1 and 20 then insert into readers values (p_name) on conflict do nothing; end if;
end $$;

grant execute on function set_mark(text,text,text,jsonb) to anon;
grant execute on function add_reader(text,text) to anon;
