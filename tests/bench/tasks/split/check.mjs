import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const load = (f) => import(pathToFileURL(`src/${f}`));
const { splitRefund } = await load('refunds.js');
const sum = (a) => a.reduce((x, y) => x + y, 0);
const test = (amount, prices) => {
  const given = [...prices], parts = splitRefund(amount, prices), all = sum(prices);
  const why = `${amount} over ${JSON.stringify(prices).slice(0, 80)} gave ${JSON.stringify(parts).slice(0, 80)}`;
  assert.deepEqual(prices, given, 'leaves its input alone');
  assert.equal(parts.length, prices.length, why);
  assert.equal(sum(parts), amount, why);
  parts.forEach((p, i) => {
    assert.ok(Number.isInteger(p) && p >= 0 && p <= prices[i], why);
    if (all) assert.ok(Math.abs(p - (amount * prices[i]) / all) < 1 + 1e-6, `fair: ${why}`);
  });
};
test(100, [100, 100, 100]); test(1000, [500, 300, 200]); test(0, [5, 5]); test(0, []); test(0, [0, 0]); test(1, [1, 1, 1]);
test(2, [1, 1, 1, 0]); test(3, [0, 1, 1, 1]); test(5, [1, 1, 1, 1, 1]); test(99, [33, 33, 34]); test(199, [1, 199]);
test(50, Array(100).fill(1)); test(99, [...Array(99).fill(1), 1000]);
let seed = 7; const next = (n) => (seed = (seed * 48271) % 2147483647) % n;
for (let i = 0; i < 3000; i++) { const prices = Array.from({ length: 1 + next(8) }, () => next(i % 2 ? 4 : 9000)); test(next(sum(prices) + 1), prices); }
