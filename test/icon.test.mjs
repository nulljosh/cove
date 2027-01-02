import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// App Store Connect turns away an icon that is the wrong size or see-through.
test('the iPhone icon is 1024 square with no alpha', () => {
  const png = readFileSync(new URL('../apple/Sources/Assets.xcassets/AppIcon.appiconset/icon.png', import.meta.url));
  assert.equal(png.readUInt32BE(16), 1024);
  assert.equal(png.readUInt32BE(20), 1024);
  assert.equal(png[25], 2); // plain RGB
});
