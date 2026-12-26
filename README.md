# Booking automations with n8n

Four [n8n](https://n8n.io) workflows that watch a booking website's database and send alerts to
Telegram. I made them for my own online English school. This is a cleaned copy: the names, data and
database layout here are made up.

| Workflow | Runs | What it does |
|---|---|---|
| [01 Unanswered questions](workflows/01-unanswered-questions.json) | every 5 minutes | Sends me each question the website assistant couldn't answer, once |
| [02 Same-day bookings](workflows/02-same-day-bookings.json) | every 5 minutes | Tells me when a lesson is booked for today, or moved to today |
| [03 New students](workflows/03-new-students-dry-run.json) | daily, 10:00 | Lists who has not verified their email or booked a trial |
| [04 Student progress](workflows/04-student-progress-dry-run.json) | daily, 10:00 | Lists upcoming IELTS tests, new class notes and possible review requests |

Workflows 03 and 04 are **dry runs**: they show who *would* get an email, and send none.

## The problem

A lesson booked for the same day is easy to miss, and so is a question asked on the website at night.
Checking by hand all day does not work when you are teaching.

## How it works

```mermaid
flowchart LR
  A[Schedule] --> B[Read the database<br/>read-only login]
  B --> C[Drop what was<br/>already sent]
  C --> D[Telegram alert]
  A2[Every day at 10:00] --> B2[Find students<br/>read-only login]
  B2 --> C2[Write one summary]
  C2 --> D2[Telegram summary]
```

An alert, filled with the sample data:

> **Same-day booking**<br>
> sample_eva moved a lesson to today.
>
> Lesson: 11:45 PM today<br>
> Moved at: 12:02 AM

## Decisions I would explain in an interview

- **The login can only read.** n8n sees four database views with the columns it needs. It cannot open the
  real tables or change anything. See [03_read_only_login.sql](database/03_read_only_login.sql).
- **Each alert is sent once.** Questions are remembered by their number. Bookings are remembered by booking
  *and* time slot, so moving a lesson to another time today sends a new alert, but a repeat check does not.
- **Trial first.** Before any email goes to a student, I read the daily list and check that it names the
  right people.
- **A "no" is respected.** Students who said no to offers are listed as skipped.
- **Visitor text is made safe.** Telegram's default formatting broke on `_` and `*` in a message. The
  workflows use HTML formatting and escape `<`, `>` and `&`.

## Try it

You need n8n, PostgreSQL and a Telegram bot (made with @BotFather).

1. Create an empty database and run the three files in [`database/`](database) in order.
2. In `psql`, set a password for the login: `\password automation_reader`
3. In n8n, import a file from [`workflows/`](workflows). Start with `00-telegram-test.json`.
4. In the Postgres node, add your database with the user `automation_reader`. In the Telegram node, add your
   bot and replace `PASTE-YOUR-CHAT-ID`.
5. Run it once by hand, then switch it on.

## Tests

```bash
npm install
npm test
```

This starts a temporary PostgreSQL, loads the sample data, and runs the SQL and message templates taken from
the workflow files as the read-only user. It checks who is listed, who is left out, the wording of the
messages, and that the login is refused when it tries to open a table or delete a row.

**What the tests do not cover:** they do not start n8n or Telegram. The original workflows were run by hand
and on a schedule in n8n 3.6.8. This cleaned copy has not been imported into n8n yet.

## Limits

- I host n8n on my own computer, so alerts stop while it is off.
- The emails for 03 and 04 are not built. They would also need to remember who already received each one.

## How I built it

I decided what to automate, set the safety rules, created the bot and logins, and approved each step before it
went live. I worked with an AI coding agent (Claude Code), which wrote most of the SQL, code and tests.

Juancho Miguel Empleo · jmiguelempleo@gmail.com
