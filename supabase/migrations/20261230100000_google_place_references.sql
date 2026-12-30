-- Google 정책 준수: 이름·주소 칸에는 Google에서 받은 글자 대신 장소 ID 표기만 저장합니다.
--   google-place:<ID>   검색한 장소 (이름·주소·좌표가 모두 Google에서 온 것)
--   google-address:<ID> 지도에서 직접 찍은 위치의 주소 (좌표는 사용자가 고른 것)
-- 좌표는 30일까지만 보관할 수 있어, 서버 작업이 7일마다 새 값으로 바꿉니다.
-- 저장한 장소 → 이야기 → 다른 사람의 저장으로 복사돼도 30일을 넘지 않게 짧게 잡았습니다.

alter table public.user_markers add column if not exists coords_at timestamptz not null default now();
alter table public.travel_posts add column if not exists coords_at timestamptz not null default now();
alter table public.shared_links add column if not exists coords_at timestamptz not null default now();
-- 사라진 장소는 좌표를 다시 받을 수 없으므로 비울 수 있어야 합니다.
alter table public.user_markers alter column lat drop not null;
alter table public.user_markers alter column lng drop not null;

-- 좌표를 새로 받아야 하는 장소 ID입니다. 같은 장소는 한 번만 나옵니다.
create or replace function public.stale_google_places(p_limit integer)
returns table(place_id text) language sql stable security invoker set search_path = '' as $$
  select substr(s.ref, length('google-place:') + 1) from (
    select address as ref, coords_at from public.user_markers
      where address like 'google-place:%' and lat is not null and coords_at < now() - interval '7 days'
    union all
    select place_address, coords_at from public.travel_posts
      where place_address like 'google-place:%' and place_lat is not null and coords_at < now() - interval '7 days'
    union all
    select place_address, coords_at from public.shared_links
      where place_address like 'google-place:%' and place_latitude is not null and coords_at < now() - interval '7 days'
  ) s group by s.ref order by min(s.coords_at) limit least(greatest(p_limit, 1), 500);
$$;

-- 한 장소의 좌표를 모든 표에서 함께 바꿉니다. null이면 좌표를 지웁니다.
-- 리스트에 담긴 복사본은 sync_list_bookmark_copies 트리거가 맞춥니다.
create or replace function public.set_google_place_position(
  p_place_id text, p_lat double precision, p_lng double precision)
returns void language plpgsql security invoker set search_path = '' as $$
declare v_ref text := 'google-place:' || p_place_id;
begin
  if coalesce(p_place_id, '') = '' or (p_lat is null) <> (p_lng is null)
     or not coalesce(p_lat between -90 and 90 and p_lng between -180 and 180, true) then
    raise exception 'Invalid position' using errcode = '22023';
  end if;
  update public.user_markers set lat = p_lat, lng = p_lng, coords_at = now() where address = v_ref;
  update public.travel_posts set place_lat = p_lat, place_lng = p_lng, coords_at = now() where place_address = v_ref;
  update public.shared_links set place_latitude = p_lat, place_longitude = p_lng, coords_at = now() where place_address = v_ref;
end $$;

revoke all on function public.stale_google_places(integer) from public, anon, authenticated;
revoke all on function public.set_google_place_position(text, double precision, double precision) from public, anon, authenticated;
grant execute on function public.stale_google_places(integer) to service_role;
grant execute on function public.set_google_place_position(text, double precision, double precision) to service_role;

-- 알림 문구는 서버에서 만들어지므로 이름을 조회할 수 없습니다.
-- 장소 ID가 그대로 보이지 않게 이름 없이 기록합니다.
create or replace function public.hide_google_place_title()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin
  if new.marker_title like 'google-%:%' then new.marker_title := null; end if;
  return new;
end $$;
revoke all on function public.hide_google_place_title() from public, anon, authenticated;
drop trigger if exists hide_google_place_title on public.list_notification_changes;
create trigger hide_google_place_title before insert or update on public.list_notification_changes
  for each row execute function public.hide_google_place_title();

-- 이름을 화면에서 조회하면서 한 번에 필요한 요청이 늘어, 분당 한도와 동시 요청 수만 올립니다.
-- 시간당 600회, 하루 2000회 한도는 그대로 둡니다.
create or replace function public.consume_app_api_quota(p_user_id uuid,p_category text)
returns boolean language plpgsql security invoker set search_path='' as $$
declare hour_max integer; minute_max integer; day_max integer; v_now timestamptz:=now();
begin
 hour_max:=case p_category when 'gemini' then 60 when 'weather' then 240 when 'maps' then 600 else 0 end;
 minute_max:=case p_category when 'gemini' then 12 when 'weather' then 30 when 'maps' then 180 else 0 end;
 day_max:=case p_category when 'gemini' then 180 when 'weather' then 720 when 'maps' then 2000 else 0 end;
 if hour_max=0 then raise exception 'Invalid category' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_user_id::text||':'||p_category,0));
 if exists(select 1 from public.app_api_usage where user_id=p_user_id and
   ((category=p_category and bucket=date_trunc('hour',v_now) and requests>=hour_max)
   or (category=p_category||':minute' and bucket=date_trunc('minute',v_now) and requests>=minute_max)
   or (category=p_category||':day' and bucket=date_trunc('day',v_now) and requests>=day_max))) then return false; end if;
 insert into public.app_api_usage(user_id,category,bucket,requests) values
 (p_user_id,p_category,date_trunc('hour',v_now),1),
 (p_user_id,p_category||':minute',date_trunc('minute',v_now),1),
 (p_user_id,p_category||':day',date_trunc('day',v_now),1)
 on conflict(user_id,category,bucket) do update set requests=public.app_api_usage.requests+1;
 delete from public.app_api_usage where user_id=p_user_id and bucket<v_now-interval '2 days';
 return true;
end $$;
create or replace function public.acquire_app_api_slot(p_id uuid,p_user_id uuid,p_category text)
returns boolean language plpgsql security invoker set search_path='' as $$
declare maximum integer;
begin
 maximum:=case p_category when 'gemini' then 2 when 'maps' then 12 when 'weather' then 4 else 0 end;
 if maximum=0 then return false; end if;
 perform pg_advisory_xact_lock(hashtextextended('slot:'||p_user_id::text||p_category,0));
 delete from public.app_api_inflight where user_id=p_user_id and expires_at<now();
 if (select count(*) from public.app_api_inflight where user_id=p_user_id and category=p_category)>=maximum then return false; end if;
 insert into public.app_api_inflight values(p_id,p_user_id,p_category,now()+interval '150 seconds');
 return true;
end $$;
