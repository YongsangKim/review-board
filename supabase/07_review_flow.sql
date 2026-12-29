-- 컷 고유 id, 작성자 자동 표시, 새 글, 확인/고쳐 주세요 기록. 06 다음에 실행. 여러 번 실행해도 안전.
begin;

-- 1) 사람과 AI 이름 ---------------------------------------------------------
-- 사람은 처음 로그인할 때 자동으로 생긴다. 뮤즈가 자기 계정으로 로그인한다면 SQL 로 kind 를 'ai' 로 바꾼다(README).
create table if not exists public.rv_people (
  email text primary key,
  name text not null,
  kind text not null default 'human' check (kind in ('human','ai')),
  since timestamptz not null default now()
);
alter table public.rv_people enable row level security;
drop policy if exists rv_people_read on public.rv_people;
create policy rv_people_read on public.rv_people for select to authenticated using (public.fk_is_member());
drop policy if exists rv_people_add on public.rv_people;
create policy rv_people_add on public.rv_people for insert to authenticated
  with check (public.fk_is_member() and email = auth.jwt() ->> 'email' and kind = 'human' and name !~* '클로드|뮤즈|claude|muse');
drop policy if exists rv_people_edit on public.rv_people;
create policy rv_people_edit on public.rv_people for update to authenticated
  using (public.fk_is_member() and email = auth.jwt() ->> 'email' and kind = 'human')
  with check (public.fk_is_member() and email = auth.jwt() ->> 'email' and kind = 'human' and name !~* '클로드|뮤즈|claude|muse');
revoke all on public.rv_people from anon, authenticated;
grant select, insert on public.rv_people to authenticated;
grant update (name) on public.rv_people to authenticated;

-- 지금 쓰는 쪽: 로그인 이메일이 없으면(서버 열쇠) AI 로 본다.
create or replace function public.rv_actor(out who text, out is_ai boolean) language plpgsql stable as $$
declare em text := auth.jwt() ->> 'email';
begin
  if em is null then who := '클로드'; is_ai := true; return; end if;
  select p.name, p.kind = 'ai' into who, is_ai from public.rv_people p where p.email = em;
  who := coalesce(who, split_part(em, '@', 1));
  is_ai := coalesce(is_ai, false);
end $$;

-- 2) 칸 더하기 ---------------------------------------------------------------
alter table public.rv_comments add column if not exists ai boolean not null default false;
alter table public.rv_comments add column if not exists picked_at timestamptz;
alter table public.rv_ideas add column if not exists cut_id text not null default '';
alter table public.rv_ideas add column if not exists by_name text not null default '';
alter table public.rv_ideas add column if not exists by_ai boolean not null default false;
alter table public.rv_ideas add column if not exists content_at timestamptz;
alter table public.rv_ideas add column if not exists picked_at timestamptz;
alter table public.rv_works add column if not exists conti_at timestamptz;
alter table public.rv_works add column if not exists conti_by text not null default '';
alter table public.rv_works add column if not exists done_at timestamptz;
alter table public.rv_works add column if not exists done_by text not null default '';

-- 3) 컷 고유 id: shots 한 줄은 [제목, 설명, id]. id 없이 저장해도 제목이 같은 예전 컷의 id 를 이어받고, 아니면 새로 만든다.
create or replace function public.rv_shot_ids() returns trigger language plpgsql as $$
declare
  olds jsonb := '[]'::jsonb; res jsonb := '[]'::jsonb; used text[] := '{}'; keep text[]; x jsonb; sid text;
begin
  if jsonb_typeof(new.shots) is distinct from 'array' then return new; end if;
  if tg_op = 'UPDATE' and jsonb_typeof(old.shots) = 'array' then olds := old.shots; end if;
  select coalesce(array_agg(e ->> 2), '{}') into keep from jsonb_array_elements(new.shots) e
    where jsonb_typeof(e) = 'array' and coalesce(e ->> 2, '') <> '';
  for x in select e from jsonb_array_elements(new.shots) with ordinality t(e, n) order by n loop
    if jsonb_typeof(x) <> 'array' then res := res || jsonb_build_array(x); continue; end if;
    sid := coalesce(x ->> 2, '');
    if sid = '' then
      select e ->> 2 into sid from jsonb_array_elements(olds) with ordinality t(e, n)
        where jsonb_typeof(e) = 'array' and e ->> 0 = x ->> 0 and coalesce(e ->> 2, '') <> '' and not (e ->> 2 = any(used || keep))
        order by n limit 1;
    end if;
    if coalesce(sid, '') = '' or sid = any(used) then sid := 's' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10); end if;
    used := used || sid;
    res := res || jsonb_build_array(jsonb_build_array(coalesce(x ->> 0, ''), coalesce(x ->> 1, ''), sid));
  end loop;
  new.shots := res;
  return new;
end $$;

-- 4) 예전 기록 채우기(고친 시각은 그대로 둔다) -------------------------------
drop trigger if exists rv_shot_ids on public.rv_campaigns;
drop trigger if exists rv_comments_mark on public.rv_comments;
drop trigger if exists rv_ideas_mark on public.rv_ideas;
drop trigger if exists rv_works_mark on public.rv_works;
alter table public.rv_campaigns disable trigger rv_touch;
alter table public.rv_comments disable trigger rv_comments_touch;
alter table public.rv_ideas disable trigger rv_ideas_touch;

create trigger rv_shot_ids before insert or update of shots on public.rv_campaigns for each row execute function public.rv_shot_ids();
update public.rv_campaigns set shots = shots where shots <> '[]'::jsonb;

update public.rv_comments set picked_at = updated_at where picked and picked_at is null;
update public.rv_comments set ai = true where not ai and author in ('클로드','뮤즈');
update public.rv_ideas set picked_at = updated_at where picked and picked_at is null;
update public.rv_ideas set by_ai = true where owner is null and by_name = '' and not by_ai;
update public.rv_ideas set content_at = created_at where content_at is null;
-- 매취순은 번호와 컷이 어긋나 있어 옮기지 않는다. 보드에서 「연결할 컷」을 한 번 골라 준다.
update public.rv_ideas i set cut_id = c.shots -> (i.cut - 1) ->> 2
  from public.rv_campaigns c
  where c.id = i.campaign_id and c.id <> 'maechwi' and i.cut_id = '' and i.cut > 0
    and coalesce(c.shots -> (i.cut - 1) ->> 2, '') <> '';

alter table public.rv_campaigns enable trigger rv_touch;
alter table public.rv_comments enable trigger rv_comments_touch;
alter table public.rv_ideas enable trigger rv_ideas_touch;

-- 5) 작성자·채택 날짜·올린 시각은 화면이 아니라 여기서 붙인다 -----------------
create or replace function public.rv_comments_mark() returns trigger language plpgsql as $$
declare a record;
begin
  if tg_op = 'INSERT' then
    select * into a from public.rv_actor();
    new.ai := a.is_ai;
    if not (auth.jwt() ->> 'email' is null and new.author = '뮤즈') then new.author := a.who; end if;
    new.owner := auth.uid();
    new.created_at := now();
    new.picked_at := case when new.picked then now() end;
  else
    new.author := old.author; new.ai := old.ai; new.owner := old.owner; new.created_at := old.created_at;
    new.picked_at := case when not new.picked then null when old.picked then old.picked_at else now() end;
  end if;
  return new;
end $$;
create trigger rv_comments_mark before insert or update on public.rv_comments for each row execute function public.rv_comments_mark();

create or replace function public.rv_ideas_mark() returns trigger language plpgsql as $$
declare a record;
begin
  if tg_op = 'INSERT' then
    select * into a from public.rv_actor();
    new.by_ai := a.is_ai;
    new.by_name := case when a.is_ai then case new.maker when 'muse' then '뮤즈' else '클로드' end else a.who end;
    new.owner := auth.uid();
    new.created_at := now(); new.content_at := now();
    new.picked_at := case when new.picked then now() end;
  else
    new.by_ai := old.by_ai; new.by_name := old.by_name; new.owner := old.owner; new.created_at := old.created_at;
    new.content_at := case when new.body is distinct from old.body or new.img is distinct from old.img then now() else old.content_at end;
    new.picked_at := case when not new.picked then null when old.picked then old.picked_at else now() end;
    if new.cut is distinct from old.cut and new.cut_id = old.cut_id then new.cut_id := ''; end if;
  end if;
  if new.cut > 0 and new.cut_id = '' and (tg_op = 'INSERT' or new.cut is distinct from old.cut) then
    select coalesce(c.shots -> (new.cut - 1) ->> 2, '') into new.cut_id from public.rv_campaigns c where c.id = new.campaign_id;
    new.cut_id := coalesce(new.cut_id, '');
  end if;
  return new;
end $$;
create trigger rv_ideas_mark before insert or update on public.rv_ideas for each row execute function public.rv_ideas_mark();

create or replace function public.rv_works_mark() returns trigger language plpgsql as $$
declare em text := coalesce(auth.jwt() ->> 'email', 'claude'); ins boolean := tg_op = 'INSERT';
begin
  if ins and (new.conti <> '[]'::jsonb or new.conti_img <> '')
     or not ins and (new.conti is distinct from old.conti or new.conti_img is distinct from old.conti_img) then
    new.conti_at := now(); new.conti_by := em;
  end if;
  if ins and (new.videos <> '' or new.caption <> '')
     or not ins and (new.videos is distinct from old.videos or new.caption is distinct from old.caption) then
    new.done_at := now(); new.done_by := em;
  end if;
  return new;
end $$;
create trigger rv_works_mark before insert or update on public.rv_works for each row execute function public.rv_works_mark();

-- 6) 어디까지 봤는지(사람마다) -------------------------------------------------
create table if not exists public.rv_seen (
  email text not null default (auth.jwt() ->> 'email'),
  campaign_id text not null references public.rv_campaigns(id) on delete cascade,
  section text not null,
  seen_at timestamptz not null,
  primary key (email, campaign_id, section)
);
alter table public.rv_seen enable row level security;
drop policy if exists rv_seen_own on public.rv_seen;
create policy rv_seen_own on public.rv_seen for all to authenticated
  using (public.fk_is_member() and email = auth.jwt() ->> 'email')
  with check (public.fk_is_member() and email = auth.jwt() ->> 'email');
grant select, insert, update on public.rv_seen to authenticated;

-- 7) 확인 / 고쳐 주세요 기록. 고치거나 지우지 않고 쌓기만 한다.
-- body 는 누를 때의 내용. 지금 내용과 다르면 그 뒤에 바뀐 것이라 다시 확인해야 한다.
create table if not exists public.rv_reviews (
  id bigint generated always as identity primary key,
  campaign_id text not null references public.rv_campaigns(id) on delete cascade,
  kind text not null check (kind in ('guide','caption','thumb','video')),
  ref text not null,
  state text not null check (state in ('ok','fix')),
  memo text not null default '',
  body text not null default '',
  by_name text not null default '',
  created_at timestamptz not null default now(),
  check (state = 'ok' or memo <> '')
);
create index if not exists rv_reviews_item on public.rv_reviews (campaign_id, kind, ref, id);
create or replace function public.rv_reviews_mark() returns trigger language plpgsql as $$
declare a record;
begin
  select * into a from public.rv_actor();
  if a.is_ai then raise exception '확인은 사람만 할 수 있어요'; end if;
  new.by_name := a.who; new.created_at := now();
  return new;
end $$;
drop trigger if exists rv_reviews_mark on public.rv_reviews;
create trigger rv_reviews_mark before insert on public.rv_reviews for each row execute function public.rv_reviews_mark();
alter table public.rv_reviews enable row level security;
drop policy if exists rv_reviews_read on public.rv_reviews;
create policy rv_reviews_read on public.rv_reviews for select to authenticated using (public.fk_is_member());
drop policy if exists rv_reviews_add on public.rv_reviews;
create policy rv_reviews_add on public.rv_reviews for insert to authenticated with check (public.fk_is_member());
grant select, insert on public.rv_reviews to authenticated;

-- AI 가 읽을 목록: 마지막 기록이 「고쳐 주세요」이고 아직 내용이 그대로인 것.
create or replace view public.rv_open_fixes with (security_invoker = true) as
select r.campaign_id, c.name, r.kind, coalesce(i.maker, w.maker, '') as maker, r.ref, r.memo, r.body, r.by_name, r.created_at
from (select distinct on (campaign_id, kind, ref) * from public.rv_reviews order by campaign_id, kind, ref, id desc) r
join public.rv_campaigns c on c.id = r.campaign_id
left join public.rv_ideas i on r.kind = 'guide' and i.id::text = r.ref
left join public.rv_works w on w.campaign_id = r.campaign_id
  and (r.kind = 'caption' and w.maker = r.ref or r.kind = 'video' and right(rtrim(w.videos, E' \n'), length(r.ref) + 1) = '|' || r.ref)
where r.state = 'fix' and case r.kind
  when 'guide' then i.body || E'\n' || i.img = r.body
  when 'caption' then w.caption = r.body
  when 'thumb' then c.thumb = r.body
  else w.maker is not null end;
revoke all on public.rv_open_fixes from anon;
grant select on public.rv_open_fixes to authenticated;

commit;
