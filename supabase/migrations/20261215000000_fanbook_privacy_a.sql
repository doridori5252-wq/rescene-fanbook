-- A. 지금 적용해도 설치된 앱(1.3.6)에 영향이 없는 것
begin;

-- 내 글 번호만 알려주는 함수 (새 앱은 다른 사람의 고유번호를 받지 않아요)
create or replace function fanbook.my_post_ids()
returns setof uuid language sql stable security definer set search_path = '' as $$
  select id from fanbook.posts where user_id = auth.uid()
$$;
revoke all on function fanbook.my_post_ids() from public, anon;
grant execute on function fanbook.my_post_ids() to authenticated;

-- 탈퇴 함수의 search_path 를 비워요 (본문은 모두 스키마 이름을 적고 있어요)
alter function fanbook.delete_me() set search_path = '';

-- 앱에서만 막던 전화번호를 서버에서도 막아요 (API 로 직접 올리는 경우)
alter table fanbook.posts drop constraint if exists posts_no_phone;
alter table fanbook.posts add constraint posts_no_phone check (
  (coalesce(body,'') || coalesce(store,'') || coalesce(area,'') || nick || coalesce(item,''))
  !~ '01[016789][[:space:].-]?[0-9]{3,4}[[:space:].-]?[0-9]{4}'
) not valid;

commit;
