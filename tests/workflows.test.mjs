// Runs the real SQL and message templates from the workflow files against the
// sample data, logged in as the read-only user. It does not start n8n itself.
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync, readdirSync } from "node:fs";
import { DateTime } from "luxon"; // the date library n8n uses in expressions

const dir = new URL("../workflows/", import.meta.url);
const files = readdirSync(dir).filter((f) => f.endsWith(".json"));
const load = (file) => JSON.parse(readFileSync(new URL(file, dir), "utf8"));
const nodeOf = (flow, type) => flow.nodes.find((n) => n.type === `n8n-nodes-base.${type}`);

const psql = (sql) =>
  execFileSync("psql", ["-XAtq", "-v", "ON_ERROR_STOP=1", "-c", sql], {
    encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], env: { ...process.env, PGUSER: "automation_reader" },
  }).trim();
const rowsOf = (flow) =>
  JSON.parse(psql(`SELECT COALESCE(json_agg(q), '[]') FROM (${nodeOf(flow, "postgres").parameters.query}) q`));

// Fills in {{ ... }} the way n8n does.
const fill = (template, $json) =>
  template.replace(/^=/, "").replace(/\{\{([\s\S]+?)\}\}/g, (_, code) =>
    new Function("$json", "DateTime", `return (${code});`)($json, DateTime));
const alertFor = (flow, row) => fill(nodeOf(flow, "telegram").parameters.text, row);
const summaryOf = (flow) => {
  const $input = { all: () => rowsOf(flow).map((json) => ({ json })) };
  return new Function("$input", "DateTime", nodeOf(flow, "code").parameters.jsCode)($input, DateTime)[0].json.text;
};
const show = (t, text) => { if (process.env.SHOW) t.diagnostic("\n" + text); };

test("unanswered questions: only the last 2 days, with visitor text made safe", (t) => {
  const flow = load("01-unanswered-questions.json");
  const rows = rowsOf(flow);
  assert.deepEqual(rows.map((r) => r.id), [2, 3]);
  const text = alertFor(flow, rows[0]);
  show(t, text);
  assert.match(text, /Can I pay &lt;monthly&gt; &amp; change the time later\?/);
  assert.match(text, /Language: English/);
  assert.match(alertFor(flow, rows[1]), /Language: Chinese/);
});

test("same-day bookings: new and moved lessons only", (t) => {
  const flow = load("02-same-day-bookings.json");
  const rows = rowsOf(flow);
  assert.deepEqual(rows.map((r) => r.booking_id), [101, 102]);
  const [booked, moved] = rows.map((r) => alertFor(flow, r));
  show(t, booked + "\n\n" + moved);
  assert.match(booked, /Dan &lt;Sample&gt; \(sample_dan\) booked a lesson for today\./);
  assert.match(booked, /Lesson: 11:30 PM today/);
  assert.match(moved, /sample_eva moved a lesson to today\./);
});

test("same-day bookings: a repeat keeps its send-once key, a move gets a new one", () => {
  const flow = load("02-same-day-bookings.json");
  const key = (row) => fill(nodeOf(flow, "removeDuplicates").parameters.dedupeValue, row);
  const row = rowsOf(flow)[0];
  assert.equal(key(row), key({ ...row }));
  assert.notEqual(key(row), key({ ...row, slot_id: 999 }));
});

test("new students: right people, and a 'no' to offers is respected", (t) => {
  const text = summaryOf(load("03-new-students-dry-run.json"));
  show(t, text);
  assert.match(text, /Verify-email reminder \(1\):<\/b>\n- sample_ana: signed up 5 days ago/);
  assert.match(text, /Signed up, no trial yet \(1\):<\/b>\n- sample_ben/);
  assert.match(text, /Skipped: said no to offer emails \(1\):<\/b>\n- sample_chloe/);
  assert.doesNotMatch(text, /sample_(dan|eva|staff)/);
});

test("student progress: countdown, new notes and review request", (t) => {
  const text = summaryOf(load("04-student-progress-dry-run.json"));
  show(t, text);
  assert.match(text, /IELTS test countdown \(1\):<\/b>\n- sample_dan: .*5 days away \(1-week email\)/);
  assert.match(text, /New class notes \(1\):<\/b>\n- sample_eva: new notes: "Linking ideas in Part 3"/);
  assert.match(text, /Review request \(1\):<\/b>\n- sample_dan: 10 lessons done/);
  assert.doesNotMatch(text, /sample_staff/);
});

test("the login can read the views but not the tables, and cannot write", () => {
  for (const table of ["students", "purchases", "slots", "bookings", "class_notes", "unanswered_questions"]) {
    assert.throws(() => psql(`SELECT * FROM public.${table}`), /permission denied/);
  }
  const write = "SET default_transaction_read_only = off; DELETE FROM automation.unanswered_questions";
  assert.throws(() => psql(write), /permission denied/);
  assert.equal(psql("SHOW transaction_read_only"), "on");
});

test("files hold no logins or chat IDs, and nothing can email a student", () => {
  for (const file of files) {
    const flow = load(file);
    for (const n of flow.nodes) {
      assert.equal(n.credentials, undefined, `${file}: ${n.name}`);
      assert.doesNotMatch(n.type, /email|gmail|smtp|httpRequest/i, `${file}: ${n.name}`);
      if (n.type.endsWith(".telegram")) assert.equal(n.parameters.chatId, "PASTE-YOUR-CHAT-ID");
    }
  }
});
