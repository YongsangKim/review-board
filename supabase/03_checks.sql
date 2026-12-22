-- 설명글 검사 조건과 게시 기록 칸. 02 다음에 실행. 여러 번 실행해도 안전.
alter table public.rv_campaigns add column if not exists rules jsonb not null default '{}'::jsonb;
alter table public.rv_campaigns add column if not exists posted_at date;
alter table public.rv_campaigns add column if not exists posted_maker text not null default '';
