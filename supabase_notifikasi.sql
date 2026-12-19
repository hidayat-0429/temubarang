-- Migrasi Minggu 9: notifikasi in-app saat laporan diklaim.
-- Aman dijalankan ulang dan tidak menghapus akun, laporan, klaim, atau foto.
create table if not exists notifications (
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

create index if not exists notifications_user_created_idx
  on notifications (user_id, created_at desc);

do '
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = ''supabase_realtime''
      and schemaname = ''public''
      and tablename = ''notifications''
  ) then
    alter publication supabase_realtime add table notifications;
  end if;
end;
';

create or replace function notify_owner_on_claim() returns trigger
language plpgsql security definer set search_path = public as '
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
    ''claim'',
    ''Barangmu diklaim'',
    coalesce(actor_name, ''Seseorang'') || '' mengklaim "'' || report_title || ''".''
  );
  return new;
end;
';

drop trigger if exists notify_owner_on_claim on claims;
create trigger notify_owner_on_claim
after insert on claims
for each row execute function notify_owner_on_claim();

alter table notifications enable row level security;

drop policy if exists "notifikasi milik sendiri bisa dibaca" on notifications;
drop policy if exists "notifikasi milik sendiri bisa diperbarui" on notifications;
create policy "notifikasi milik sendiri bisa dibaca" on notifications for select using (auth.uid() = user_id);
create policy "notifikasi milik sendiri bisa diperbarui" on notifications for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
