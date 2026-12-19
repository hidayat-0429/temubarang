-- Migrasi FCM: target push per perangkat dan catatan pengiriman.
-- Aman dijalankan ulang dan tidak menghapus akun, laporan, klaim, notifikasi, atau foto.
create table if not exists push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles(id) on delete cascade,
  token text not null unique,
  platform text not null default 'android',
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create table if not exists push_deliveries (
  notification_id uuid primary key references notifications(id) on delete cascade,
  sent_at timestamptz not null default now()
);

create index if not exists push_devices_user_idx on push_devices (user_id);

alter table push_devices enable row level security;
alter table push_deliveries enable row level security;

drop policy if exists "perangkat sendiri bisa dilihat" on push_devices;
drop policy if exists "perangkat sendiri bisa dihapus" on push_devices;
create policy "perangkat sendiri bisa dilihat" on push_devices for select using (auth.uid() = user_id);
create policy "perangkat sendiri bisa dihapus" on push_devices for delete using (auth.uid() = user_id);

create or replace function register_push_token(p_token text, p_platform text default 'android')
returns void language plpgsql security definer set search_path = public as $$
declare
  current_user_id uuid := auth.uid();
begin
  if current_user_id is null then
    raise exception 'Pengguna harus masuk';
  end if;
  if p_token is null or length(p_token) < 20 then
    raise exception 'Token perangkat tidak valid';
  end if;

  insert into push_devices (user_id, token, platform, last_seen_at)
  values (current_user_id, p_token, p_platform, now())
  on conflict (token) do update
    set user_id = current_user_id,
        platform = excluded.platform,
        last_seen_at = now();
end;
$$;

create or replace function unregister_push_token(p_token text)
returns void language plpgsql security definer set search_path = public as $$
begin
  delete from push_devices
  where token = p_token and user_id = auth.uid();
end;
$$;

revoke all on function register_push_token(text, text) from public;
revoke all on function unregister_push_token(text) from public;
grant execute on function register_push_token(text, text) to authenticated;
grant execute on function unregister_push_token(text) to authenticated;
