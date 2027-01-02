import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const { report } = await import(pathToFileURL('src/report.js'));
const c = Array.from({ length: 20000 }, (_, i) => ({ id: i, name: `n${i}` })), o = Array.from({ length: 50000 }, (_, i) => ({ userId: (i * 7) % 20000, total: i % 90 }));
const t = performance.now(), r = report(c, o); assert.equal(r.length, 20000); assert.ok(performance.now() - t < 500);
