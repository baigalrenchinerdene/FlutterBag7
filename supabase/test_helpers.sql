-- Handy snippets for TESTING. Run them one at a time in the Supabase SQL Editor.
-- (The SQL Editor runs as an admin, so these bypass the app's security rules on purpose.)

-- 1) Make yourself the admin (sign up in the app first, then put your email here):
update profiles
   set role = 'admin'
 where id = (select id from auth.users where email = 'YOUR-EMAIL@example.com');

-- 2) Move your newest confirmed appointment into the PAST
--    -> it becomes "Payment due" (customer can pay in the app, owner can confirm payment or mark no-show)
update appointments
   set starts_at = now() - interval '2 hours', ends_at = now() - interval '1 hour'
 where id = (select id from appointments where status = 'confirmed' order by created_at desc limit 1);

-- 3) Move your newest confirmed appointment to 5 hours from now
--    -> cancelling it inside the app triggers the late-cancellation penalty (under 24h)
update appointments
   set starts_at = now() + interval '5 hours', ends_at = now() + interval '6 hours'
 where id = (select id from appointments where status = 'confirmed' order by created_at desc limit 1);

-- 4) Look at everything
select a.status, a.starts_at, a.price, a.payment_method, p.full_name as customer, s.name as salon
  from appointments a
  join profiles p on p.id = a.customer_id
  join salons s   on s.id = a.salon_id
 order by a.created_at desc;

select * from penalties order by created_at desc;
