-- 하루섬: 이름과 가족 숫자가 같으면 다른 기기에서도 이어하기
-- 표는 직접 읽거나 쓸 수 없고, 아래 함수 두 개로만 드나든다.
create table if not exists public.harusum_saves (
  k text primary key check (k ~ '^[0-9a-f]{64}$'),   -- 이름+숫자로 만든 암호문
  at bigint not null,                                 -- 저장한 시각(밀리초)
  data text not null check (length(data) < 200000),
  updated_at timestamptz not null default now()
);
alter table public.harusum_saves enable row level security;
revoke all on public.harusum_saves from anon, authenticated;

create or replace function public.harusum_get(p_k text)
returns table (at bigint, data text)
language sql stable security definer set search_path = ''
as $$ select s.at, s.data from public.harusum_saves s where s.k = p_k $$;

create or replace function public.harusum_put(p_k text, p_at bigint, p_data text)
returns bigint
language plpgsql security definer set search_path = ''
as $$
declare v bigint;
begin
  if not exists (select 1 from public.harusum_saves s where s.k = p_k)
     and (select count(*) from public.harusum_saves) >= 200 then
    raise exception 'full';
  end if;
  if p_at > (extract(epoch from now()) * 1000)::bigint + 300000 then
    p_at := (extract(epoch from now()) * 1000)::bigint;
  end if;
  insert into public.harusum_saves as s (k, at, data) values (p_k, p_at, p_data)
  on conflict (k) do update set at = excluded.at, data = excluded.data, updated_at = now()
    where excluded.at > s.at;
  select s.at into v from public.harusum_saves s where s.k = p_k;
  return v;
end $$;

revoke all on function public.harusum_get(text) from public;
revoke all on function public.harusum_put(text, bigint, text) from public;
grant execute on function public.harusum_get(text) to anon, authenticated;
grant execute on function public.harusum_put(text, bigint, text) to anon, authenticated;
