const test = require("node:test");
const assert = require("node:assert/strict");

const state = { applications: new Set(), queue: new Map(), writes: [] };

class Query {
  constructor(table) {
    this.table = table;
    this.filters = {};
    this.selected = "";
    this.payload = null;
  }
  select(columns) { this.selected = columns || ""; return this; }
  eq(column, value) { this.filters[column] = value; return this; }
  ilike(column, value) { this.filters[column] = value; this.filters[`ilike_${column}`] = true; return this; }
  neq(column, value) { this.filters[`not_${column}`] = value; return this; }
  limit() { return this; }
  upsert(payload) { this.payload = payload; return this; }
  maybeSingle() { return Promise.resolve(this.result()); }
  single() { return Promise.resolve(this.result()); }
  result() {
    if (this.payload) {
      state.writes.push({ ...this.payload });
      state.queue.set(this.payload.application_id, { ...this.payload });
      return { data: { ...this.payload }, error: null };
    }
    if (this.table === "applications") {
      const id = this.filters.application_id;
      return { data: state.applications.has(id) ? { application_id: id } : null, error: null };
    }
    if (this.table === "id_maker_queue" && this.filters.control_no !== undefined) {
      const found = [...state.queue.values()].find(row =>
        (this.filters.ilike_control_no
          ? String(row.control_no || "").toLowerCase() === String(this.filters.control_no).toLowerCase()
          : row.control_no === this.filters.control_no) &&
        row.application_id !== this.filters.not_application_id
      );
      return { data: found ? { application_id: found.application_id } : null, error: null };
    }
    if (this.table === "id_maker_queue") {
      const row = state.queue.get(this.filters.application_id);
      return { data: row ? { ...row } : null, error: null };
    }
    return { data: null, error: null };
  }
}

const supabasePath = require.resolve("../config/supabase");
const auditPath = require.resolve("../controllers/auditLogController");
require.cache[supabasePath] = {
  id: supabasePath, filename: supabasePath, loaded: true,
  exports: { from: table => new Query(table) },
};
require.cache[auditPath] = {
  id: auditPath, filename: auditPath, loaded: true,
  exports: { createAuditLogFromRequest: async () => {} },
};

const { addToIdMakerQueue, updateIdMakerQueue } = require("../controllers/idMakerQueueController");

function response() {
  return {
    statusCode: 200,
    body: null,
    status(code) { this.statusCode = code; return this; },
    json(body) { this.body = body; return this; },
  };
}

test.beforeEach(() => {
  state.applications = new Set(["app-1", "app-2"]);
  state.queue = new Map();
  state.writes = [];
});

test("queue stores an arbitrary manually entered control number exactly", async () => {
  const res = response();
  await addToIdMakerQueue({
    body: { application_id: "app-1", control_no: "OSCA / 26-aBc", date_issued: "2026-12-14", print_status: "Queued" },
    user: {},
  }, res);

  assert.equal(res.statusCode, 200);
  assert.equal(state.writes[0].control_no, "OSCA / 26-aBc");
  assert.equal(state.writes[0].date_issued, "2026-12-14");
});

test("duplicate control numbers assigned to another applicant are rejected", async () => {
  state.queue.set("app-1", { application_id: "app-1", control_no: "OSCA-44" });
  const res = response();
  await addToIdMakerQueue({
    body: { application_id: "app-2", control_no: "OSCA-44", date_issued: "2026-12-14", print_status: "Queued" },
    user: {},
  }, res);

  assert.equal(res.statusCode, 409);
  assert.equal(res.body.code, "DUPLICATE_CONTROL_NUMBER");
  assert.equal(state.writes.length, 0);
});

test("duplicate detection ignores letter case without changing the stored value", async () => {
  state.queue.set("app-1", { application_id: "app-1", control_no: "osca-44" });
  const res = response();
  await addToIdMakerQueue({
    body: { application_id: "app-2", control_no: "OSCA-44", date_issued: "2026-12-14", print_status: "Queued" },
    user: {},
  }, res);
  assert.equal(res.statusCode, 409);
  assert.equal(state.queue.get("app-1").control_no, "osca-44");
});

test("an applicant can retain or update its own control number", async () => {
  state.queue.set("app-1", { application_id: "app-1", control_no: "OSCA-44", date_issued: "2026-01-01", print_status: "Queued" });
  for (const [controlNo, dateIssued] of [["OSCA-44", "2026-01-01"], ["Office 44 / a", "2026-02-03"]]) {
    const res = response();
    await updateIdMakerQueue({
      params: { applicationId: "app-1" },
      body: { control_no: controlNo, date_issued: dateIssued, print_status: "Queued" },
      user: {},
    }, res);
    assert.equal(res.statusCode, 200);
    assert.equal(state.writes.at(-1).control_no, controlNo);
    assert.equal(state.writes.at(-1).date_issued, dateIssued);
  }
});

test("invalid and missing manually entered issuance values are rejected", async () => {
  const missingControl = response();
  await addToIdMakerQueue({
    body: { application_id: "app-1", control_no: "", date_issued: "2026-02-03", print_status: "Queued" },
    user: {},
  }, missingControl);
  assert.equal(missingControl.statusCode, 400);

  const invalidDate = response();
  await addToIdMakerQueue({
    body: { application_id: "app-1", control_no: "OSCA-44", date_issued: "2026-02-30", print_status: "Queued" },
    user: {},
  }, invalidDate);
  assert.equal(invalidDate.statusCode, 400);
  assert.equal(state.writes.length, 0);
});
