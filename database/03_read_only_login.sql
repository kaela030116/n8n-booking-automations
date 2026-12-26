-- The login n8n uses. It can read four views and nothing else.
--
-- The views show only the columns the workflows need. They run with their
-- owner's rights, so automation_reader needs no right on the real tables.
-- No password is set here. Set one yourself with:  \password automation_reader
--
-- To remove it:  DROP SCHEMA automation CASCADE; DROP ROLE automation_reader;
CREATE SCHEMA IF NOT EXISTS automation;
REVOKE ALL ON SCHEMA automation FROM PUBLIC;

CREATE OR REPLACE VIEW automation.unanswered_questions WITH (security_barrier = true) AS
SELECT id, question, language, page_path, created_at FROM public.unanswered_questions;

CREATE OR REPLACE VIEW automation.students WITH (security_barrier = true) AS
SELECT s.id AS student_id, s.username, s.email,
       (s.email_verified_at IS NOT NULL) AS verified,
       s.created_at, s.offer_emails, s.ielts_test_date, s.is_test,
       (SELECT MIN(p.created_at) FROM public.purchases p WHERE p.student_id = s.id AND p.is_trial) AS trial_bought_at,
       EXISTS (SELECT 1 FROM public.purchases p WHERE p.student_id = s.id AND NOT p.is_trial) AS bought_package,
       (SELECT COUNT(*) FROM public.bookings b JOIN public.slots t ON t.id = b.slot_id
         WHERE b.student_id = s.id AND b.status = 'booked'
           AND t.starts_at <= EXTRACT(EPOCH FROM now())::bigint) AS lessons_done,
       (SELECT MIN(t.starts_at) FROM public.bookings b JOIN public.slots t ON t.id = b.slot_id
         WHERE b.student_id = s.id AND b.status = 'booked'
           AND t.starts_at > EXTRACT(EPOCH FROM now())::bigint) AS next_lesson_at
  FROM public.students s;

-- Title and date only, never the content of the notes.
CREATE OR REPLACE VIEW automation.class_notes WITH (security_barrier = true) AS
SELECT id AS publication_id, student_id, title, published_at
  FROM public.class_notes WHERE published_at IS NOT NULL;

-- Names only, never contact details.
CREATE OR REPLACE VIEW automation.bookings WITH (security_barrier = true) AS
SELECT b.id AS booking_id, b.slot_id, s.username, s.full_name, t.starts_at,
       b.created_at AS booked_at, b.updated_at AS changed_at, s.is_test
  FROM public.bookings b
  JOIN public.slots t ON t.id = b.slot_id
  JOIN public.students s ON s.id = b.student_id
 WHERE b.status = 'booked';

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'automation_reader') THEN
        CREATE ROLE automation_reader LOGIN NOINHERIT CONNECTION LIMIT 3;
    END IF;
END
$$;

ALTER ROLE automation_reader SET default_transaction_read_only = on;
ALTER ROLE automation_reader SET statement_timeout = '5s';
ALTER ROLE automation_reader SET idle_in_transaction_session_timeout = '10s';

GRANT USAGE ON SCHEMA automation TO automation_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA automation TO automation_reader;
