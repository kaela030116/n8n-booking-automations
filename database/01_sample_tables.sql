-- A small booking system to try the workflows on. Times are Unix seconds.
CREATE TABLE students (
    id                bigint PRIMARY KEY,
    username          text NOT NULL UNIQUE,
    full_name         text,
    email             text,
    email_verified_at bigint,
    created_at        bigint NOT NULL,
    offer_emails      boolean NOT NULL DEFAULT false,  -- said yes to offers
    ielts_test_date   date,
    is_test           boolean NOT NULL DEFAULT false
);

CREATE TABLE purchases (
    id         bigint PRIMARY KEY,
    student_id bigint NOT NULL REFERENCES students,
    is_trial   boolean NOT NULL,
    created_at bigint NOT NULL
);

CREATE TABLE slots (
    id        bigint PRIMARY KEY,
    starts_at bigint NOT NULL
);

CREATE TABLE bookings (
    id         bigint PRIMARY KEY,
    student_id bigint NOT NULL REFERENCES students,
    slot_id    bigint NOT NULL REFERENCES slots,
    status     text NOT NULL CHECK (status IN ('booked', 'cancelled')),
    created_at bigint NOT NULL,
    updated_at bigint
);

CREATE TABLE class_notes (
    id           bigint PRIMARY KEY,
    student_id   bigint NOT NULL REFERENCES students,
    title        text NOT NULL,
    content      text NOT NULL,
    published_at bigint
);

CREATE TABLE unanswered_questions (
    id         bigint PRIMARY KEY,
    question   text NOT NULL,
    language   text NOT NULL,
    page_path  text NOT NULL,
    created_at bigint NOT NULL
);
