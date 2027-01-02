import test from 'node:test';
import assert from 'node:assert/strict';
import { best, discount } from '../src/coupons.js';

const coupon = (more) => ({ code: 'A', percent: 10, from: 100, until: 200, ...more });

test('works from its first moment until just before its last', () => {
  assert.deepEqual([99, 100, 199, 200].map((now) => discount(coupon(), 1000, now)), [0, 100, 100, 0]);
});
test('needs the minimum amount', () => {
  assert.deepEqual([999, 1000].map((amount) => discount(coupon({ min: 1000 }), amount, 150)), [0, 100]);
});
test('stops at its limit, which can be 0', () => {
  assert.deepEqual([1, 2].map((uses) => discount(coupon({ uses, limit: 2 }), 1000, 150)), [100, 0]);
  assert.equal(discount(coupon({ uses: 0, limit: 0 }), 1000, 150), 0);
});
test('rounds down, and never gives more than 50 euros', () => {
  assert.equal(discount(coupon(), 1999, 150), 199);
  assert.equal(discount(coupon(), 50010, 150), 5000);
  assert.equal(discount(coupon(), 90000, 150), 5000);
});
test('best takes the largest, then the one that ends first', () => {
  const small = coupon(), large = coupon({ percent: 20 }), early = coupon({ until: 180 });
  assert.equal(best([small, large], 1000, 150), large);
  assert.equal(best([large, small], 1000, 150), large);
  assert.equal(best([small, early], 1000, 150), early);
  assert.equal(best([early, small], 1000, 150), early);
});
test('best gives nothing when nothing applies', () => {
  assert.equal(best([], 1000, 150), undefined);
  assert.equal(best([coupon({ until: 120 })], 1000, 150), undefined);
});
