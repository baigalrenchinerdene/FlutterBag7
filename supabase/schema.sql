-- =====================================================================
-- Salon Booking v2 — Supabase (PostgreSQL) schema
-- Run once in: Supabase Dashboard -> SQL Editor -> New query -> Run
-- Use a NEW project (or run reset.sql first if reusing the old one).
-- =====================================================================

create extension if not exists btree_gist;

-- ---------- Types ----------
create type user_role          as enum ('customer', 'owner', 'admin');
create type salon_status       as enum ('pending', 'approved', 'rejected', 'suspended');
create type appointment_status as enum ('confirmed', 'completed', 'cancelled', 'no_show');
create type penalty_reason     as enum ('late_cancel', 'no_show');

-- ---------- Tables ----------
create table profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text not null default '',
  phone       text,
  role        user_role not null default 'customer',
  created_at  timestamptz not null default now()
);

create table salons (
  id                    uuid primary key default gen_random_uuid(),
  owner_id              uuid not null unique references profiles(id) on delete cascade,
  name                  text not null,
  address               text not null,
  district              text,
  phone                 text not null,
  description           text,
  storefront_photo_url  text not null,
  open_time             time not null default '10:00',
  close_time            time not null default '20:00',
  bank_name             text,
  bank_account_name     text,
  bank_account_number   text,
  penalty_amount        numeric(12,2) not null default 10000 check (penalty_amount >= 0),
  status                salon_status not null default 'pending',
  rejection_reason      text,
  created_at            timestamptz not null default now(),
  reviewed_at           timestamptz,
  check (close_time > open_time)
);

create table services (
  id                uuid primary key default gen_random_uuid(),
  salon_id          uuid not null references salons(id) on delete cascade,
  name              text not null,
  description       text,
  duration_minutes  int not null check (duration_minutes > 0),
  price             numeric(12,2) not null check (price >= 0),
  active            boolean not null default true
);

create table stylists (
  id                 uuid primary key default gen_random_uuid(),
  salon_id           uuid not null references salons(id) on delete cascade,
  name               text not null,
  photo_url          text,
  career_start_year  int check (career_start_year between 1950 and 2100),
  bio                text,
  active             boolean not null default true
);

create table salon_days_off (
  salon_id  uuid not null references salons(id) on delete cascade,
  day       date not null,
  note      text,
  primary key (salon_id, day)
);

create table appointments (
  id              uuid primary key default gen_random_uuid(),
  customer_id     uuid not null references profiles(id) on delete cascade,
  salon_id        uuid not null references salons(id)   on delete cascade,
  service_id      uuid not null references services(id) on delete restrict,
  stylist_id      uuid not null references stylists(id) on delete restrict,
  starts_at       timestamptz not null,
  ends_at         timestamptz not null,
  status          appointment_status not null default 'confirmed',
  price           numeric(12,2) not null,            -- fixed at booking time
  notes           text,
  cancelled_by    text check (cancelled_by in ('customer', 'salon')),
  cancelled_at    timestamptz,
  paid_at         timestamptz,
  payment_method  text check (payment_method in
                    ('cash', 'card_pos', 'bank_transfer', 'app_card', 'app_qr', 'app_bank')),
  created_at      timestamptz not null default now(),
  check (ends_at > starts_at),
  -- one stylist cannot have two overlapping active appointments
  constraint no_double_booking
    exclude using gist (stylist_id with =, tstzrange(starts_at, ends_at) with &&)
    where (status in ('confirmed', 'completed'))
);

create table penalties (
  id              uuid primary key default gen_random_uuid(),
  customer_id     uuid not null references profiles(id) on delete cascade,
  salon_id        uuid not null references salons(id)   on delete cascade,
  appointment_id  uuid not null unique references appointments(id) on delete cascade,
  amount          numeric(12,2) not null,
  reason          penalty_reason not null,
  status          text not null default 'unpaid' check (status in ('unpaid', 'paid')),
  paid_at         timestamptz,
  payment_method  text check (payment_method in
                    ('cash', 'card_pos', 'bank_transfer', 'app_card', 'app_qr', 'app_bank')),
  created_at      timestamptz not null default now()
);

create index on services (salon_id);
create index on stylists (salon_id);
create index on appointments (customer_id, starts_at);
create index on appointments (salon_id, starts_at);
create index on appointments (stylist_id, starts_at);
create index on penalties (customer_id, status);
create index on penalties (salon_id, status);

-- ---------- Helper functions (used by policies) ----------
create function is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'admin');
$$;

create function is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'owner');
$$;

create function my_salon_id() returns uuid
language sql stable security definer set search_path = public as $$
  select id from salons where owner_id = auth.uid() limit 1;
$$;

create function salon_visible(p_salon uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from salons s
    where s.id = p_salon and (s.status = 'approved' or s.owner_id = auth.uid() or is_admin())
  );
$$;

create function owner_can_see_customer(p_customer uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from appointments a
    where a.customer_id = p_customer and a.salon_id = my_salon_id()
  ) or exists (
    select 1 from penalties p
    where p.customer_id = p_customer and p.salon_id = my_salon_id()
  );
$$;

-- ---------- Create a profile automatically on sign-up ----------
-- The app passes role = 'owner' when someone picks "Register as a salon".
-- 'admin' can never be chosen here: you promote yourself manually (see SETUP.md).
create function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, full_name, phone, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    new.raw_user_meta_data ->> 'phone',
    case when new.raw_user_meta_data ->> 'role' = 'owner'
         then 'owner'::user_role else 'customer'::user_role end
  );
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function handle_new_user();

-- ---------- Row Level Security ----------
alter table profiles       enable row level security;
alter table salons         enable row level security;
alter table services       enable row level security;
alter table stylists       enable row level security;
alter table salon_days_off enable row level security;
alter table appointments   enable row level security;
alter table penalties      enable row level security;

-- profiles
create policy "profile: own"            on profiles for select using (id = auth.uid());
create policy "profile: admin"          on profiles for select using (is_admin());
create policy "profile: salon customers" on profiles for select using (owner_can_see_customer(id));
create policy "profile: update own"     on profiles for update using (id = auth.uid()) with check (id = auth.uid());

-- salons
create policy "salon: visible"      on salons for select
  using (status = 'approved' or owner_id = auth.uid() or is_admin());
create policy "salon: owner insert" on salons for insert
  with check (owner_id = auth.uid() and is_owner());
create policy "salon: owner update" on salons for update
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- services / stylists / days off: public read of approved salons, owner manages own
create policy "services: read"   on services for select using (salon_visible(salon_id));
create policy "services: manage" on services for all
  using (salon_id = my_salon_id()) with check (salon_id = my_salon_id());

create policy "stylists: read"   on stylists for select using (salon_visible(salon_id));
create policy "stylists: manage" on stylists for all
  using (salon_id = my_salon_id()) with check (salon_id = my_salon_id());

create policy "days off: read"   on salon_days_off for select using (salon_visible(salon_id));
create policy "days off: manage" on salon_days_off for all
  using (salon_id = my_salon_id()) with check (salon_id = my_salon_id());

-- appointments / penalties: read only; ALL changes go through the functions below
create policy "appointments: read" on appointments for select
  using (customer_id = auth.uid() or salon_id = my_salon_id() or is_admin());
create policy "penalties: read" on penalties for select
  using (customer_id = auth.uid() or salon_id = my_salon_id() or is_admin());

-- ---------- Column-level privileges (users can't touch protected columns) ----------
revoke insert, update, delete on profiles     from anon, authenticated;
grant  select                          on profiles to authenticated;
grant  update (full_name, phone)              on profiles to authenticated;

revoke insert, update, delete on salons       from anon, authenticated;
grant  insert (owner_id, name, address, district, phone, description, storefront_photo_url,
               open_time, close_time, bank_name, bank_account_name, bank_account_number)
       on salons to authenticated;
grant  update (name, address, district, phone, description, storefront_photo_url,
               open_time, close_time, bank_name, bank_account_name, bank_account_number)
       on salons to authenticated;

revoke insert, update, delete on appointments from anon, authenticated;
revoke insert, update, delete on penalties    from anon, authenticated;
revoke all on services, stylists, salon_days_off from anon;
grant select on services to authenticated;
grant insert (salon_id, name, description, duration_minutes, price, active)
  on services to authenticated;
grant update (salon_id, name, description, duration_minutes, price, active)
  on services to authenticated;
grant select on stylists to authenticated;
grant insert (salon_id, name, photo_url, career_start_year, bio, active)
  on stylists to authenticated;
grant update (salon_id, name, photo_url, career_start_year, bio, active)
  on stylists to authenticated;

-- ---------- Business-logic functions (called from the app with .rpc()) ----------
-- Errors are short codes (ERR_...) that the app translates to Mongolian / English.

-- Busy time ranges of a stylist (times only, no personal data)
create function get_busy_slots(p_stylist uuid, p_from timestamptz, p_to timestamptz)
returns table (starts_at timestamptz, ends_at timestamptz)
language sql stable security definer set search_path = public as $$
  select a.starts_at, a.ends_at
  from appointments a
  where a.stylist_id = p_stylist
    and a.status in ('confirmed', 'completed')
    and a.starts_at < p_to
    and a.ends_at   > p_from;
$$;

-- Customer books an appointment. Nothing is paid now: payment happens after the service.
create function book_appointment(
  p_service uuid, p_stylist uuid, p_starts_at timestamptz, p_notes text default null
) returns appointments
language plpgsql security definer set search_path = public as $$
declare
  s         services%rowtype;
  sal       salons%rowtype;
  v_end     timestamptz;
  l_start   timestamp;
  l_end     timestamp;
  v_row     appointments;
begin
  if auth.uid() is null then raise exception 'ERR_NOT_AUTH'; end if;
  perform 1 from profiles where id = auth.uid() and role = 'customer';
  if not found then raise exception 'ERR_NOT_ALLOWED'; end if;

  select * into s from services where id = p_service and active;
  if not found then raise exception 'ERR_NOT_FOUND'; end if;

  select * into sal from salons where id = s.salon_id and status = 'approved';
  if not found then raise exception 'ERR_SALON_UNAVAILABLE'; end if;

  perform 1 from stylists where id = p_stylist and salon_id = sal.id and active;
  if not found then raise exception 'ERR_NOT_FOUND'; end if;

  if p_starts_at <= now() then raise exception 'ERR_PAST'; end if;

  -- unpaid penalty or an unpaid finished appointment blocks new bookings
  if exists (select 1 from penalties where customer_id = auth.uid() and status = 'unpaid')
     or exists (select 1 from appointments
                where customer_id = auth.uid() and status = 'confirmed' and ends_at < now())
  then raise exception 'ERR_OUTSTANDING'; end if;

  v_end   := p_starts_at + make_interval(mins => s.duration_minutes);
  l_start := p_starts_at at time zone 'Asia/Ulaanbaatar';
  l_end   := v_end       at time zone 'Asia/Ulaanbaatar';

  if l_start::date <> l_end::date
     or l_start::time < sal.open_time
     or l_end::time   > sal.close_time
     or exists (select 1 from salon_days_off where salon_id = sal.id and day = l_start::date)
  then raise exception 'ERR_CLOSED'; end if;

  insert into appointments (customer_id, salon_id, service_id, stylist_id, starts_at, ends_at, price, notes)
  values (auth.uid(), sal.id, s.id, p_stylist, p_starts_at, v_end, s.price, p_notes)
  returning * into v_row;

  return v_row;
exception
  when exclusion_violation then raise exception 'ERR_TAKEN';
end $$;

-- Customer cancels. Free if 24h+ before, otherwise a penalty is recorded. Returns the penalty (0 = free).
create function cancel_appointment(p_id uuid) returns numeric
language plpgsql security definer set search_path = public as $$
declare
  a   appointments%rowtype;
  sal salons%rowtype;
begin
  select * into a from appointments where id = p_id and customer_id = auth.uid() for update;
  if not found then raise exception 'ERR_NOT_FOUND'; end if;
  if a.status <> 'confirmed' or a.starts_at <= now() then raise exception 'ERR_NOT_ALLOWED'; end if;

  update appointments
     set status = 'cancelled', cancelled_by = 'customer', cancelled_at = now()
   where id = a.id;

  if a.starts_at - now() < interval '24 hours' then
    select * into sal from salons where id = a.salon_id;
    insert into penalties (customer_id, salon_id, appointment_id, amount, reason)
    values (a.customer_id, a.salon_id, a.id, sal.penalty_amount, 'late_cancel');
    return sal.penalty_amount;
  end if;
  return 0;
end $$;

-- Customer pays for a finished/started appointment inside the app (DEMO: no real money moves)
create function pay_appointment(p_id uuid, p_method text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_method not in ('app_card', 'app_qr', 'app_bank') then raise exception 'ERR_NOT_ALLOWED'; end if;
  update appointments
     set status = 'completed', paid_at = now(), payment_method = p_method
   where id = p_id and customer_id = auth.uid() and status = 'confirmed' and starts_at <= now();
  if not found then raise exception 'ERR_TOO_EARLY'; end if;
end $$;

create function pay_penalty(p_id uuid, p_method text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_method not in ('app_card', 'app_qr', 'app_bank') then raise exception 'ERR_NOT_ALLOWED'; end if;
  update penalties
     set status = 'paid', paid_at = now(), payment_method = p_method
   where id = p_id and customer_id = auth.uid() and status = 'unpaid';
  if not found then raise exception 'ERR_NOT_FOUND'; end if;
end $$;

-- Owner: customer paid at the salon (cash / card terminal / bank transfer) -> completed
create function owner_confirm_payment(p_id uuid, p_method text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_method not in ('cash', 'card_pos', 'bank_transfer') then raise exception 'ERR_NOT_ALLOWED'; end if;
  update appointments
     set status = 'completed', paid_at = now(), payment_method = p_method
   where id = p_id and salon_id = my_salon_id() and status = 'confirmed' and starts_at <= now();
  if not found then raise exception 'ERR_TOO_EARLY'; end if;
end $$;

-- Owner: customer never came -> no_show + penalty
create function owner_mark_no_show(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  a   appointments%rowtype;
  sal salons%rowtype;
begin
  select * into a from appointments
   where id = p_id and salon_id = my_salon_id() and status = 'confirmed' and starts_at <= now()
   for update;
  if not found then raise exception 'ERR_NOT_ALLOWED'; end if;
  update appointments set status = 'no_show' where id = a.id;
  select * into sal from salons where id = a.salon_id;
  insert into penalties (customer_id, salon_id, appointment_id, amount, reason)
  values (a.customer_id, a.salon_id, a.id, sal.penalty_amount, 'no_show');
end $$;

-- Owner cancels a future appointment: customer is never charged
create function owner_cancel_appointment(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update appointments
     set status = 'cancelled', cancelled_by = 'salon', cancelled_at = now()
   where id = p_id and salon_id = my_salon_id()
     and status = 'confirmed' and starts_at > now();
  if not found then raise exception 'ERR_NOT_ALLOWED'; end if;
end $$;

-- Owner: penalty paid at the salon
create function owner_mark_penalty_paid(p_id uuid, p_method text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_method not in ('cash', 'card_pos', 'bank_transfer') then raise exception 'ERR_NOT_ALLOWED'; end if;
  update penalties
     set status = 'paid', paid_at = now(), payment_method = p_method
   where id = p_id and salon_id = my_salon_id() and status = 'unpaid';
  if not found then raise exception 'ERR_NOT_FOUND'; end if;
end $$;

-- Admin: approve / reject / suspend a salon
create function admin_review_salon(p_salon uuid, p_status salon_status, p_reason text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'ERR_NOT_ALLOWED'; end if;
  if p_status not in ('approved', 'rejected', 'suspended') then raise exception 'ERR_NOT_ALLOWED'; end if;
  update salons
     set status = p_status,
         rejection_reason = case when p_status = 'approved' then null else p_reason end,
         reviewed_at = now()
   where id = p_salon;
  if not found then raise exception 'ERR_NOT_FOUND'; end if;
end $$;

-- Owner: send a rejected salon back for review after fixing it
create function owner_resubmit_salon() returns void
language plpgsql security definer set search_path = public as $$
begin
  update salons set status = 'pending', rejection_reason = null
   where owner_id = auth.uid() and status = 'rejected';
  if not found then raise exception 'ERR_NOT_ALLOWED'; end if;
end $$;

-- Only signed-in users may call the functions
revoke execute on function
  get_busy_slots(uuid, timestamptz, timestamptz), book_appointment(uuid, uuid, timestamptz, text),
  cancel_appointment(uuid), pay_appointment(uuid, text), pay_penalty(uuid, text),
  owner_confirm_payment(uuid, text), owner_mark_no_show(uuid), owner_cancel_appointment(uuid),
  owner_mark_penalty_paid(uuid, text), admin_review_salon(uuid, salon_status, text),
  owner_resubmit_salon()
from public, anon;

grant execute on function
  get_busy_slots(uuid, timestamptz, timestamptz), book_appointment(uuid, uuid, timestamptz, text),
  cancel_appointment(uuid), pay_appointment(uuid, text), pay_penalty(uuid, text),
  owner_confirm_payment(uuid, text), owner_mark_no_show(uuid), owner_cancel_appointment(uuid),
  owner_mark_penalty_paid(uuid, text), admin_review_salon(uuid, salon_status, text),
  owner_resubmit_salon()
to authenticated;

-- ---------- Photo storage ----------
-- Public bucket (photos are shown to everyone); each user can only write inside their own folder.
insert into storage.buckets (id, name, public)
values ('salon-photos', 'salon-photos', true)
on conflict (id) do nothing;

create policy "photos: public read" on storage.objects for select
  using (bucket_id = 'salon-photos');
create policy "photos: upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'salon-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "photos: update own folder" on storage.objects for update to authenticated
  using (bucket_id = 'salon-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "photos: delete own folder" on storage.objects for delete to authenticated
  using (bucket_id = 'salon-photos' and (storage.foldername(name))[1] = auth.uid()::text);
