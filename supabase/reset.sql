-- OPTIONAL: only if you want to reuse your OLD Supabase project.
-- Wipes everything from the first version of the app. A brand-new project does not need this.
drop table if exists penalties, appointments, salon_days_off, stylists, services, salons, profiles cascade;
drop function if exists book_appointment(uuid, uuid, timestamptz, text) cascade;
drop function if exists cancel_appointment(uuid) cascade;
drop function if exists get_busy_slots(uuid, timestamptz, timestamptz) cascade;
drop function if exists handle_new_user() cascade;
drop type if exists appointment_status cascade;
drop type if exists salon_status cascade;
drop type if exists user_role cascade;
drop type if exists penalty_reason cascade;
