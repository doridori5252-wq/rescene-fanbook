-- B. 글 작성자의 계정 고유번호(user_id)와 신고 수를 더는 내려주지 않아요.
-- 주의: A 를 먼저 적용하고, 1.3.7 이상이 스토어에 배포돼 사용자들이 업데이트한 뒤에 적용하세요.
--       1.3.6 이하 앱은 user_id 를 요청하므로 이걸 적용하면 소통창 글을 불러오지 못해요.
--       적용한 뒤에는 supabase-setup.sql 을 다시 실행하지 마세요 (전체 읽기 권한이 되살아나요).
begin;
revoke select on fanbook.posts from anon, authenticated;
grant select (id, created_at, kind, item, status, area, store, body, nick) on fanbook.posts to anon, authenticated;
commit;
