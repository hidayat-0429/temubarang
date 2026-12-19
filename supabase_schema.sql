-- Skema TemuBarang di Supabase. Jalankan sekali di SQL Editor proyek baru.

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null,
  username text unique not null
);

create table reports (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  category text not null,
  location text not null,
  description text not null default '',
  status text not null,
  item_status text not null,
  created_at timestamptz not null default now(),
  user_id uuid references profiles(id) on delete cascade,
  phone text,
  photos text[] not null default '{}'
);

create table claims (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references reports(id) on delete cascade,
  user_id uuid not null references profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (report_id, user_id)
);

create table notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles(id) on delete cascade,
  report_id uuid not null references reports(id) on delete cascade,
  actor_id uuid references profiles(id) on delete set null,
  type text not null default 'claim',
  title text not null,
  body text not null,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create table push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles(id) on delete cascade,
  token text not null unique,
  platform text not null default 'android',
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create table push_deliveries (
  notification_id uuid primary key references notifications(id) on delete cascade,
  sent_at timestamptz not null default now()
);

create index notifications_user_created_idx
  on notifications (user_id, created_at desc);

create index push_devices_user_idx on push_devices (user_id);

alter publication supabase_realtime add table notifications;

-- Profil dibuat otomatis saat akun auth mendaftar.
create function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, name, username)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'name', ''),
    new.raw_user_meta_data ->> 'username'
  );
  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute function handle_new_user();

create function notify_owner_on_claim() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  owner_id uuid;
  report_title text;
  actor_name text;
begin
  select user_id, title into owner_id, report_title
  from reports
  where id = new.report_id;

  if owner_id is null or owner_id = new.user_id then
    return new;
  end if;

  select name into actor_name from profiles where id = new.user_id;

  insert into notifications (user_id, report_id, actor_id, type, title, body)
  values (
    owner_id,
    new.report_id,
    new.user_id,
    'claim',
    'Barangmu diklaim',
    coalesce(actor_name, 'Seseorang') || ' mengklaim "' || report_title || '".'
  );
  return new;
end;
$$;

create trigger notify_owner_on_claim
after insert on claims
for each row execute function notify_owner_on_claim();

alter table profiles enable row level security;
alter table reports enable row level security;
alter table claims enable row level security;
alter table notifications enable row level security;
alter table push_devices enable row level security;
alter table push_deliveries enable row level security;

create policy "profiles terbaca semua" on profiles for select using (true);
create policy "profil sendiri bisa diubah" on profiles for update using (auth.uid() = id);

create policy "reports terbaca semua" on reports for select using (true);
create policy "reports dibuat oleh pemilik" on reports for insert with check (auth.uid() = user_id);
create policy "reports diubah oleh pemilik" on reports for update using (auth.uid() = user_id);
create policy "reports dihapus oleh pemilik" on reports for delete using (auth.uid() = user_id);

create policy "claims terbaca semua" on claims for select using (true);
create policy "claims dibuat oleh pengklaim" on claims for insert with check (auth.uid() = user_id);
create policy "notifikasi milik sendiri bisa dibaca" on notifications for select using (auth.uid() = user_id);
create policy "notifikasi milik sendiri bisa diperbarui" on notifications for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "perangkat sendiri bisa dilihat" on push_devices for select using (auth.uid() = user_id);
create policy "perangkat sendiri bisa dihapus" on push_devices for delete using (auth.uid() = user_id);

create function register_push_token(p_token text, p_platform text default 'android')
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

create function unregister_push_token(p_token text)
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

-- Bucket foto publik untuk dibaca, upload hanya oleh pengguna masuk.
insert into storage.buckets (id, name, public)
values ('photos', 'photos', true)
on conflict (id) do nothing;

create policy "foto terbaca semua" on storage.objects for select using (bucket_id = 'photos');
create policy "foto diupload pengguna masuk" on storage.objects for insert to authenticated with check (bucket_id = 'photos');
create policy "foto dihapus pemiliknya" on storage.objects for delete to authenticated using (bucket_id = 'photos' and owner = auth.uid());