import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const load = (f) => import(pathToFileURL(`src/${f}`));
import fs from 'node:fs';
const { trackingLink, orderFor } = await load('links.js');
for (let i = 0; i < 5000; i++) {
  const link = trackingLink(`o-${i}`);
  assert.equal(orderFor(link), `o-${i}`, link);
  assert.equal(new URL(link, 'https://shop.example').pathname, link, 'survives in an address bar');
  assert.doesNotMatch(link.split('/').slice(3).join('/'), /[+/]/, 'nothing in it that an address changes');
}
const key = trackingLink('a').split('/')[3];
assert.ok(key.length >= 8, 'is not easier to guess than before');
assert.equal(orderFor(`/track/b/${key}`), undefined);
assert.equal(orderFor('/track/a/nope'), undefined);
const test = fs.readFileSync('test/links.test.js', 'utf8');
assert.match(test, /orderFor\(/); assert.doesNotMatch(test, /skip|retry/i);
