-- 보드에서 설명글을 비우면 그 글에 남긴 확인 기록과 메모도 지운다. 07 다음에 실행. 여러 번 실행해도 안전.
-- 멤버에게 기록을 지우는 권한을 따로 주지 않으려고 DB 가 대신 지운다(security definer).
begin;
create or replace function public.rv_works_clear_reviews() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.rv_reviews
    where campaign_id = old.campaign_id and kind = 'caption'
      and ref = old.maker and body = old.caption;
  return new;
end $$;
revoke all on function public.rv_works_clear_reviews() from public, anon, authenticated;
drop trigger if exists rv_works_clear_reviews on public.rv_works;
create trigger rv_works_clear_reviews after update on public.rv_works
  for each row when (old.caption <> '' and new.caption = '')
  execute function public.rv_works_clear_reviews();
commit;
