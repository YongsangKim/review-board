-- Content Studio(cs_contents) 글을 캠페인과 잇고, 보드의 확인을 Studio 상태에 반영. 07 다음에 실행. 여러 번 실행해도 안전.
begin;
alter table public.cs_contents
  add column if not exists campaign_id text references public.rv_campaigns(id) on delete set null,
  add column if not exists review_memo text not null default '',
  add column if not exists review_by text not null default '',
  add column if not exists review_at timestamptz;
create index if not exists idx_cs_contents_campaign on public.cs_contents (campaign_id);

-- 상태에 fix(고쳐 주세요), approved(확인됨) 추가
alter table public.cs_contents drop constraint if exists cs_contents_status_check;
alter table public.cs_contents add constraint cs_contents_status_check
  check (status in ('draft','review','fix','approved','published','archived'));

-- 보드 설명글이 어느 Studio 글에서 왔는지
alter table public.rv_works add column if not exists content_id uuid
  references public.cs_contents(id) on delete set null;

-- 가져오면 Studio 상태를 「검토중」으로
create or replace function public.rv_works_to_studio() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.content_id is null then return new; end if;
  if tg_op = 'UPDATE' and new.content_id is not distinct from old.content_id
     and new.caption = old.caption then return new; end if;
  update public.cs_contents
    set status = 'review', review_memo = '', review_by = '', review_at = null
    where id = new.content_id and status in ('draft','review','fix','approved');
  return new;
end $$;
drop trigger if exists rv_works_to_studio on public.rv_works;
create trigger rv_works_to_studio after insert or update on public.rv_works
  for each row execute function public.rv_works_to_studio();

-- 보드에서 확인/고쳐 주세요를 누르면 Studio에도 반영
create or replace function public.rv_reviews_to_studio() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.kind <> 'caption' then return new; end if;
  update public.cs_contents s
    set status = case new.state when 'ok' then 'approved' else 'fix' end,
        review_memo = new.memo, review_by = new.by_name, review_at = new.created_at
    from public.rv_works w
    where w.campaign_id = new.campaign_id and w.maker = new.ref
      and w.caption = new.body and s.id = w.content_id
      and s.status in ('draft','review','fix','approved');
  return new;
end $$;
drop trigger if exists rv_reviews_to_studio on public.rv_reviews;
create trigger rv_reviews_to_studio after insert on public.rv_reviews
  for each row execute function public.rv_reviews_to_studio();
commit;
