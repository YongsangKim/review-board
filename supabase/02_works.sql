-- 작업자(클로드·뮤즈)별 진행 기록. 01 다음에 한 번 실행. 여러 번 실행해도 안전.
create table if not exists public.rv_works (
  campaign_id text not null references public.rv_campaigns(id) on delete cascade,
  maker text not null check (maker in ('claude','muse')),
  status text not null default 'wait',
  conti jsonb not null default '[]'::jsonb,
  checks jsonb not null default '[]'::jsonb,
  conti_img text not null default '',
  fix_req text not null default '',
  videos text not null default '',
  video_name text not null default '',
  caption text not null default '',
  updated_at timestamptz not null default now(),
  updated_by text not null default '',
  primary key (campaign_id, maker)
);
alter table public.rv_works enable row level security;
drop trigger if exists rv_works_touch on public.rv_works;
create trigger rv_works_touch before insert or update on public.rv_works for each row execute function public.rv_touch();
drop policy if exists rv_works_member on public.rv_works;
create policy rv_works_member on public.rv_works for all to authenticated
  using (public.fk_is_member()) with check (public.fk_is_member());
grant select, insert, update, delete on public.rv_works to authenticated;

alter table public.rv_campaigns add column if not exists pick text not null default '';

-- 예전 칸에 있던 기록은 클로드 칸으로 옮기고, 카드 상태는 촬영 단계 값만 남긴다.
insert into public.rv_works (campaign_id, maker, status, conti, checks, conti_img, fix_req, videos, video_name, caption)
select id, 'claude',
  case when status in ('check','fix','make') then status
       when status in ('done','end') or drive_done like '%/file/d/%' then 'done' else 'wait' end,
  conti, checks, conti_img, fix_req, drive_done, video_name, caption
from public.rv_campaigns
where jsonb_array_length(conti) > 0 or drive_done like '%/file/d/%' or status in ('check','fix','make','done','end')
on conflict do nothing;
update public.rv_campaigns set status = 'up' where status in ('check','fix','make','done');
