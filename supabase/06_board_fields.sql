-- 폴더·썸네일·콘티 확정·소리 기록 칸. 05 다음에 실행. 여러 번 실행해도 안전(칸만 더함).
alter table public.rv_campaigns add column if not exists drive_root text not null default '';
alter table public.rv_campaigns add column if not exists thumb text not null default '';
alter table public.rv_campaigns add column if not exists thumb_url text not null default '';
alter table public.rv_works add column if not exists conti_ok_at timestamptz;
alter table public.rv_works add column if not exists conti_ok_by text not null default '';
alter table public.rv_works add column if not exists sound jsonb not null default '{}'::jsonb;

-- 콘티가 바뀌면 확정을 푼다.
create or replace function public.rv_conti_reset() returns trigger language plpgsql as $$
begin
  if new.conti is distinct from old.conti and new.conti_ok_at is not distinct from old.conti_ok_at then
    new.conti_ok_at := null;
    new.conti_ok_by := '';
  end if;
  return new;
end $$;
drop trigger if exists rv_conti_reset on public.rv_works;
create trigger rv_conti_reset before update on public.rv_works for each row execute function public.rv_conti_reset();
