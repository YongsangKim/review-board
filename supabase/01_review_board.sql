-- 체험단 보드 · 후쿠오카 보드와 같은 멤버(fk_members)만 읽고 쓴다. 여러 번 실행해도 안전.

create table if not exists public.rv_campaigns (
  id text primary key,
  name text not null default '',
  brand text not null default '',
  site text not null default '',
  platform text not null default '',
  url text not null default '',
  due date,
  length_text text not null default '',
  status text not null default 'wait',
  next_text text not null default '',
  warn text not null default '',
  shots jsonb not null default '[]'::jsonb,
  got jsonb not null default '[]'::jsonb,
  feel text not null default '',
  fix_req text not null default '',
  conti jsonb not null default '[]'::jsonb,
  checks jsonb not null default '[]'::jsonb,
  conti_img text not null default '',
  caption text not null default '',
  upload jsonb not null default '[]'::jsonb,
  up_got jsonb not null default '[]'::jsonb,
  posted_url text not null default '',
  drive_shoot text not null default '',
  drive_done text not null default '',
  video_name text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by text not null default ''
);
alter table public.rv_campaigns enable row level security;

create or replace function public.rv_touch() returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  new.updated_by := coalesce(auth.jwt() ->> 'email', 'claude');
  return new;
end $$;
drop trigger if exists rv_touch on public.rv_campaigns;
create trigger rv_touch before insert or update on public.rv_campaigns for each row execute function public.rv_touch();

drop policy if exists rv_member_all on public.rv_campaigns;
create policy rv_member_all on public.rv_campaigns for all to authenticated
  using (public.fk_is_member()) with check (public.fk_is_member());
grant select, insert, update, delete on public.rv_campaigns to authenticated;

-- 콘티 그림 저장소(비공개). Claude 가 올리고, 멤버만 본다.
insert into storage.buckets (id, name, public) values ('rv', 'rv', false)
on conflict (id) do nothing;
drop policy if exists rv_member_read on storage.objects;
create policy rv_member_read on storage.objects for select to authenticated
  using (bucket_id = 'rv' and public.fk_is_member());
