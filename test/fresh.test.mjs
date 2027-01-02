import { test } from "node:test";
import assert from "node:assert";
import { freshen } from "../site/fresh.js";

test("coming back refreshes only when nothing would be lost", () => {
  const ok = { away: 6 * 60000, scrolled: 0, busy: false, fields: [{ type: "text", value: "", defaultValue: "" }] };
  assert.ok(freshen(ok));
  assert.ok(!freshen({ ...ok, away: 60000 }));
  assert.ok(!freshen({ ...ok, scrolled: 900 }));
  assert.ok(!freshen({ ...ok, busy: true }));
  assert.ok(!freshen({ ...ok, fields: [{ type: "text", value: "half a reply", defaultValue: "" }] }));
  assert.ok(!freshen({ ...ok, fields: [{ type: "checkbox", checked: true, defaultChecked: false }] }));
});
