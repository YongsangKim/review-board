-- Studio 글과 파일은 보드 멤버만. 로그인 정보를 함께 보내는 Studio 를 배포한 뒤에 실행. 여러 번 실행해도 안전.
begin;
drop policy if exists cs_contents_select_all on public.cs_contents;
drop policy if exists cs_contents_insert_all on public.cs_contents;
drop policy if exists cs_contents_update_all on public.cs_contents;
drop policy if exists cs_contents_delete_all on public.cs_contents;
drop policy if exists cs_contents_member on public.cs_contents;
create policy cs_contents_member on public.cs_contents for all to authenticated
  using (public.fk_is_member()) with check (public.fk_is_member());
revoke all on public.cs_contents from anon;

drop policy if exists cs_thumbnails_select on storage.objects;
drop policy if exists cs_thumbnails_insert on storage.objects;
drop policy if exists cs_thumbnails_update on storage.objects;
drop policy if exists cs_thumbnails_delete on storage.objects;
drop policy if exists cs_videos_select on storage.objects;
drop policy if exists cs_videos_insert on storage.objects;
drop policy if exists cs_videos_update on storage.objects;
drop policy if exists cs_videos_delete on storage.objects;
drop policy if exists cs_files_member on storage.objects;
create policy cs_files_member on storage.objects for all to authenticated
  using (bucket_id in ('cs-thumbnails','cs-videos') and public.fk_is_member())
  with check (bucket_id in ('cs-thumbnails','cs-videos') and public.fk_is_member());
commit;
