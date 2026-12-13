-- 신고는 로그인한 사람만, 글 하나에 한 번만
-- 이미 쌓인 reports 값은 그대로 둡니다.

begin;

create table if not exists fanbook.post_reports (
  post_id uuid not null references fanbook.posts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index if not exists post_reports_user_idx on fanbook.post_reports (user_id);

-- 신고 기록은 report_post 함수만 씁니다 (정책 없음 = 직접 읽기·쓰기 불가)
alter table fanbook.post_reports enable row level security;
revoke all on fanbook.post_reports from anon, authenticated;

create or replace function fanbook.report_post(pid uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not logged in' using errcode = '28000'; end if;
  insert into fanbook.post_reports (post_id, user_id)
    select id, auth.uid() from fanbook.posts where id = pid
    on conflict do nothing;
  -- 처음 신고한 경우에만 신고 수를 올려요
  if found then update fanbook.posts set reports = reports + 1 where id = pid; end if;
end;
$$;
revoke all on function fanbook.report_post(uuid) from public, anon;
grant execute on function fanbook.report_post(uuid) to authenticated;

alter policy "members can post" on fanbook.posts with check (user_id = (select auth.uid()));
alter policy "delete own posts" on fanbook.posts using (user_id = (select auth.uid()));

commit;
