# 체험단 보드

체험단 영상 진행 보드(로그인한 멤버만). 데이터는 수파베이스 `rv_campaigns`, 처음 한 번 `supabase/01_review_board.sql`, `supabase/02_works.sql`, `03_checks.sql`, `04_talk.sql`, `05_guides.sql`, `06_board_fields.sql`, `07_review_flow.sql`, `08_studio_link.sql`, `09_studio_members_only.sql`, `10_clear_caption.sql` 순서로 실행. 작업자(클로드·뮤즈)별 콘티·영상·설명글은 `rv_works`.

## AI가 보드에 쓸 때

- **먼저 읽기**: `rv_open_fixes` 에 사람이 남긴 「고쳐 주세요」 메모 중 아직 안 고친 것만 나온다. `kind` 는 guide(가이드)·caption(설명글)·thumb(썸네일)·video(영상), `ref` 는 가이드 id·작업자·`thumb`·영상 주소. 해당 내용을 고치면 목록에서 저절로 빠지고 사람에게는 다시 확인하라고 보인다. 영상은 `rv_works.videos` 맨 아래에 새 버전을 더한다.
- **컷 id**: `rv_campaigns.shots` 한 줄은 `[제목, 설명, id]`. 순서나 제목을 바꿀 때 id 를 그대로 둔다. 새 컷은 id 없이 넣으면 자동으로 생긴다. 가이드(`rv_ideas`)는 `cut_id` 로 컷에 붙는다.
- **작성자·시각·채택 날짜**는 DB 가 붙인다. 로그인 없이 서버 열쇠로 쓰면 AI 로 기록된다(의견의 `author` 를 `뮤즈` 로 주면 뮤즈, 아니면 클로드).
- **Content Studio 글**: `cs_contents.campaign_id` 가 캠페인, `rv_works.content_id` 가 설명글을 가져온 글이다. 가져온 글을 고칠 때는 `cs_contents.sns_posts` 와 `rv_works.caption` 을 같이 맞춘다. 상태(`review`·`fix`·`approved`)는 DB 트리거가 바꾸니 직접 쓰지 않는다. `08` 은 `cs_contents` 표가 있어야 실행된다.
- 영상 길이는 `rv_works.checks` 에 `["영상 길이 28초", true]` 처럼 남기면 완성 화면의 검사에 나온다.
- **다섯 단계**: 선정 → 기획 → 촬영 → 영상(글) → 올리기. `rules.ship.s` 가 `wait`(발송 전)인 카드는 아직 기획하지 않는다(촬영 목록·가이드·콘티를 만들지 않음). `way` 나 `got` 이 되면 촬영 목록을 만든다.
- **제품 배송**: `rv_campaigns.rules.ship` = `{s, at, asked}`. `s` 는 `wait`(발송 전)·`way`(배송 중)·`got`(받았음). 사람이 누르는 칸이니 `rules` 를 고칠 때 지우지 않는다.
- **담당제**: 글과 영상은 담당 한 명만 만든다. 기본은 클로드이고, 카드에서 바꾸면 `rv_campaigns.rules.lead` 에 `claude`·`muse` 로 남는다(`rules` 를 고칠 때 지우지 않는다). 담당의 `rv_works` 줄에만 쓴다. 다른 쪽 줄은 「예전 버전」으로 보이기만 한다. 촬영 가이드 그림은 뮤즈가 맡는다. 사람이 「좋아요」를 누르면 `pick` 이 정해진다.

뮤즈가 자기 계정으로 로그인한다면 한 번 실행:
`insert into rv_people (email, name, kind) values ('뮤즈 로그인 이메일', '뮤즈', 'ai') on conflict (email) do update set name = excluded.name, kind = 'ai';`
