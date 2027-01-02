import { test } from "node:test";
import assert from "node:assert";
import { readFileSync } from "node:fs";

test("long words wrap instead of widening a phone screen", () => {
  const css = readFileSync(new URL("../site/app.css", import.meta.url), "utf8");
  assert.match(css, /body \{ overflow-wrap: anywhere; \}/);
  assert.match(css, /\.answer \.btn \{ min-width: 0; white-space: normal; \}/);
});

test("leaving the page closes an open photo", () => {
  const js = readFileSync(new URL("../site/app.js", import.meta.url), "utf8");
  assert.match(js, /addEventListener\("hashchange", close\); show\(at\)/);
  assert.match(js, /removeEventListener\("hashchange", close\)/);
});
