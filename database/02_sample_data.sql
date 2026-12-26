-- Made-up people and dates, always relative to "now", so every workflow has
-- something to find on the day you try it. No real student data.
CREATE FUNCTION pg_temp.ago(days numeric) RETURNS bigint LANGUAGE sql AS
$$ SELECT (EXTRACT(EPOCH FROM now()) - days * 86400)::bigint $$;
-- A clock time on today's date in Beijing, plus or minus some days.
CREATE FUNCTION pg_temp.at_beijing(day_offset int, clock time) RETURNS bigint LANGUAGE sql AS
$$ SELECT EXTRACT(EPOCH FROM (((now() AT TIME ZONE 'Asia/Shanghai')::date + day_offset) + clock)
                             AT TIME ZONE 'Asia/Shanghai')::bigint $$;

INSERT INTO students (id, username, full_name, email, email_verified_at, created_at, offer_emails, ielts_test_date, is_test) VALUES
  (1, 'sample_ana',   'Ana Sample',    'ana@example.com',   NULL,             pg_temp.ago(5),   true,  NULL, false),
  (2, 'sample_ben',   'Ben Sample',    'ben@example.com',   pg_temp.ago(6),   pg_temp.ago(6),   true,  NULL, false),
  (3, 'sample_chloe', 'Chloe Sample',  'chloe@example.com', pg_temp.ago(8),   pg_temp.ago(8),   false, NULL, false),
  (4, 'sample_dan',   'Dan <Sample>',  'dan@example.com',   pg_temp.ago(90),  pg_temp.ago(90),  true,  (now() AT TIME ZONE 'Asia/Manila')::date + 5, false),
  (5, 'sample_eva',   NULL,            'eva@example.com',   pg_temp.ago(120), pg_temp.ago(120), false, (now() AT TIME ZONE 'Asia/Manila')::date + 60, false),
  (6, 'sample_staff', 'Test Account',  'test@example.com',  pg_temp.ago(6),   pg_temp.ago(6),   true,  (now() AT TIME ZONE 'Asia/Manila')::date + 5, true);

INSERT INTO purchases VALUES
  (1, 4, true,  pg_temp.ago(89)),
  (2, 4, false, pg_temp.ago(80)),
  (3, 5, false, pg_temp.ago(110));

-- Slots 1-10: lessons Dan has finished. 101-105: used by the booking alert.
INSERT INTO slots SELECT n, pg_temp.ago(70 - n * 5) FROM generate_series(1, 10) n;
INSERT INTO slots VALUES
  (101, pg_temp.at_beijing(0, '23:30')),
  (102, pg_temp.at_beijing(0, '23:45')),
  (103, pg_temp.at_beijing(1, '10:00')),
  (104, pg_temp.at_beijing(0, '23:50')),
  (105, pg_temp.at_beijing(0, '23:55'));

INSERT INTO bookings SELECT n, 4, n, 'booked', pg_temp.ago(75), NULL FROM generate_series(1, 10) n;
INSERT INTO bookings VALUES
  (101, 4, 101, 'booked',    pg_temp.at_beijing(0, '00:01'),  NULL),                             -- booked today for today: alert
  (102, 5, 102, 'booked',    pg_temp.at_beijing(-3, '09:00'), pg_temp.at_beijing(0, '00:02')),   -- moved to today: alert
  (103, 4, 103, 'booked',    pg_temp.at_beijing(0, '00:03'),  NULL),                             -- lesson is tomorrow: no alert
  (104, 5, 104, 'booked',    pg_temp.at_beijing(-1, '09:00'), NULL),                             -- booked yesterday: no alert
  (105, 4, 105, 'cancelled', pg_temp.at_beijing(0, '00:04'),  NULL),                             -- cancelled: no alert
  (106, 6, 105, 'booked',    pg_temp.at_beijing(0, '00:05'),  NULL);                             -- test account: no alert

INSERT INTO class_notes VALUES
  (1, 5, 'Linking ideas in Part 3', 'Private lesson content', pg_temp.ago(1)),
  (2, 4, 'Old notes',               'Private lesson content', pg_temp.ago(30)),
  (3, 4, 'Draft, not published',    'Private lesson content', NULL);

INSERT INTO unanswered_questions VALUES
  (1, 'An old question',                               'en', '/index.html',   pg_temp.ago(9)),
  (2, 'Can I pay <monthly> & change the time later?',  'en', '/pricing.html', pg_temp.ago(0.2)),
  (3, '周末可以上课吗？',                                 'zh', '/index.html',   pg_temp.ago(0.1));
