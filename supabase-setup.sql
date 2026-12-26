-- 리센느 팬북 소통창 + 회원 설정
-- Supabase 대시보드 → SQL Editor → New query 에 이 파일 내용을 전부 붙여넣고 Run 을 누르세요.
-- 다른 앱과 같은 프로젝트를 쓰더라도 겹치지 않게 fanbook 스키마를 따로 씁니다.

create schema if not exists fanbook;
grant usage on schema fanbook to anon, authenticated;

create table if not exists fanbook.posts (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  kind text not null check (kind in ('stock','chat')),
  item text check (char_length(item) <= 40),
  status text check (status in ('have','few','out')),
  area text check (char_length(area) <= 20),
  store text check (char_length(store) <= 30),
  body text check (char_length(body) <= 200),
  nick text not null default '리마인' check (char_length(nick) between 1 and 12),
  reports int not null default 0
);
create index if not exists posts_created_idx on fanbook.posts (created_at desc);

alter table fanbook.posts enable row level security;
revoke select on fanbook.posts from anon, authenticated;
grant select (id, created_at, kind, item, status, area, store, body, nick) on fanbook.posts to anon, authenticated;
grant insert (kind,item,status,area,store,body,nick), delete on fanbook.posts to authenticated;

-- 누구나 읽기: 신고 3번 미만인 글 (기간 제한 없음)
-- 이미 규칙이 있는 서버에서는 건드리지 않는다: 운영 서버의 규칙에는 2026-12-26 이전에 가려진 글을
-- 다시 공개하지 않는 기준 시각이 들어 있다 (supabase/migrations/20261226000000_fanbook_keep_posts.sql)
do $$ begin
  if not exists (select 1 from pg_policies
      where schemaname = 'fanbook' and tablename = 'posts' and policyname = 'read recent posts') then
    create policy "read recent posts" on fanbook.posts for select using (reports < 3);
  end if;
end $$;

-- 내 글은 언제나 나에게 보임
drop policy if exists "read own posts" on fanbook.posts;
create policy "read own posts" on fanbook.posts
  for select to authenticated using (user_id = (select auth.uid()));

-- 로그인한 회원만 쓰기 (작성자는 자동으로 본인)
drop policy if exists "members can post" on fanbook.posts;
create policy "members can post" on fanbook.posts
  for insert to authenticated with check (user_id = (select auth.uid()));

-- 본인 글만 지우기
drop policy if exists "delete own posts" on fanbook.posts;
create policy "delete own posts" on fanbook.posts
  for delete to authenticated using (user_id = (select auth.uid()));

-- 신고: 로그인한 사람만, 글 하나에 한 번만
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

-- 회원 탈퇴: 본인 계정을 지우면 글도 함께 지워져요 (posts.user_id on delete cascade)
create or replace function fanbook.delete_me()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not logged in'; end if;
  delete from fanbook.posts where user_id = auth.uid();
  -- 같은 프로젝트를 쓰는 다른 앱 계정은 지우지 않아요: 팬북에서 가입한 계정만 삭제
  delete from auth.users where id = auth.uid() and raw_user_meta_data->>'app' = 'fanbook';
end;
$$;
revoke all on function fanbook.delete_me() from public, anon;
grant execute on function fanbook.delete_me() to authenticated;

-- 마지막으로: 대시보드 → Project Settings → Data API → Exposed schemas 에 fanbook 을 추가해 주세요.
