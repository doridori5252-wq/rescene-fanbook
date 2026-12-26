-- 소통창 글이 7일 뒤에 사라지지 않게 한다 (2026-12-26 요청)
-- 글은 지워진 적이 없고 읽기 규칙에서만 가려져 있었다.
-- 1) 내 글은 언제 쓴 것이든 나에게 보인다
-- 2) 이 파일을 적용할 때 아직 보이던 글과 앞으로 쓰는 글은 계속 모두에게 보인다
--    (그 전에 가려진 다른 사람 글은 "7일 뒤 안 보인다"는 안내를 믿고 쓴 글이라 다시 공개하지 않는다)
-- 신고 3번이면 가려지는 규칙은 그대로다.
begin;
do $$ begin
  execute format(
    'alter policy "read recent posts" on fanbook.posts using (reports < 3 and created_at > %L::timestamptz)',
    now() - interval '7 days');
end $$;
drop policy if exists "read own posts" on fanbook.posts;
create policy "read own posts" on fanbook.posts
  for select to authenticated using (user_id = (select auth.uid()));
commit;
