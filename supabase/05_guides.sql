-- 촬영 가이드(클로드·뮤즈)와 그림 올리기. 04 다음에 실행. 여러 번 실행해도 안전.
create table if not exists public.rv_ideas (
  id bigint generated always as identity primary key,
  campaign_id text not null references public.rv_campaigns(id) on delete cascade,
  maker text not null check (maker in ('claude','muse')),
  cut int not null default 0,
  body text not null default '',
  img text not null default '',
  picked boolean not null default false,
  owner uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by text not null default ''
);
alter table public.rv_comments add column if not exists img text not null default '';
alter table public.rv_comments add column if not exists owner uuid;
alter table public.rv_comments alter column owner set default auth.uid();
alter table public.rv_ideas enable row level security;
drop trigger if exists rv_ideas_touch on public.rv_ideas;
create trigger rv_ideas_touch before insert or update on public.rv_ideas for each row execute function public.rv_touch();
drop policy if exists rv_ideas_read on public.rv_ideas;
create policy rv_ideas_read on public.rv_ideas for select to authenticated using (public.fk_is_member());
drop policy if exists rv_ideas_add on public.rv_ideas;
create policy rv_ideas_add on public.rv_ideas for insert to authenticated with check (public.fk_is_member() and owner = auth.uid());
drop policy if exists rv_ideas_edit on public.rv_ideas;
create policy rv_ideas_edit on public.rv_ideas for update to authenticated using (public.fk_is_member()) with check (public.fk_is_member());
drop policy if exists rv_ideas_del on public.rv_ideas;
create policy rv_ideas_del on public.rv_ideas for delete to authenticated using (public.fk_is_member());
grant select, insert, update, delete on public.rv_ideas to authenticated;
drop policy if exists rv_comments_del on public.rv_comments;
create policy rv_comments_del on public.rv_comments for delete to authenticated using (public.fk_is_member());
grant delete on public.rv_comments to authenticated;

-- 그림 저장소(비공개): 5MB 아래 JPG·PNG·WEBP, 멤버만 올리고 지운다(올린 쪽 구분은 화면에서 이름으로).
update storage.buckets set file_size_limit = 5242880, allowed_mime_types = array['image/jpeg','image/png','image/webp'] where id = 'rv';
drop policy if exists rv_member_upload on storage.objects;
create policy rv_member_upload on storage.objects for insert to authenticated
  with check (bucket_id = 'rv' and name like 'up/%' and public.fk_is_member());
drop policy if exists rv_owner_delete on storage.objects;
create policy rv_owner_delete on storage.objects for delete to authenticated
  using (bucket_id = 'rv' and name like 'up/%' and public.fk_is_member());
