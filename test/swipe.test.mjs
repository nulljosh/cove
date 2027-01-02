import { test } from "node:test";
import assert from "node:assert";
import { swipe } from "../site/swipe.js";

test("a swipe turns the photo, a tap or an up-and-down drag doesn't", () => {
  assert.strictEqual(swipe(-80, 10), 1);
  assert.strictEqual(swipe(80, -10), -1);
  assert.strictEqual(swipe(12, 0), 0);
  assert.strictEqual(swipe(60, 90), 0);
});
