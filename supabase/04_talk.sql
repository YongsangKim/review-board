-- 의견 나누기, 촬영 목록 확정, 일정. 03 다음에 실행. 여러 번 실행해도 안전.
create table if not exists public.rv_comments (
  id bigint generated always as identity primary key,
  campaign_id text not null references public.rv_campaigns(id) on delete cascade,
  author text not null default '',
  body text not null default '',
  picked boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by text not null default ''
);
alter table public.rv_comments enable row level security;
drop trigger if exists rv_comments_touch on public.rv_comments;
create trigger rv_comments_touch before insert or update on public.rv_comments for each row execute function public.rv_touch();
drop policy if exists rv_comments_read on public.rv_comments;
create policy rv_comments_read on public.rv_comments for select to authenticated using (public.fk_is_member());
drop policy if exists rv_comments_add on public.rv_comments;
create policy rv_comments_add on public.rv_comments for insert to authenticated with check (public.fk_is_member());
drop policy if exists rv_comments_edit on public.rv_comments;
create policy rv_comments_edit on public.rv_comments for update to authenticated using (public.fk_is_member()) with check (public.fk_is_member());
grant select, insert, update on public.rv_comments to authenticated;

alter table public.rv_campaigns add column if not exists shots_ok date;
alter table public.rv_campaigns add column if not exists day_shoot date;
alter table public.rv_campaigns add column if not exists day_ready date;
alter table public.rv_campaigns add column if not exists day_post date;
