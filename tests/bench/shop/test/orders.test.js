import test from 'node:test';
import assert from 'node:assert/strict';
import { saveOrder, getOrder, updateAddress } from '../src/orders.js';

const ann = { id: 1, role: 'customer' }, bob = { id: 2, role: 'customer' }, boss = { id: 3, role: 'admin' };
saveOrder({ id: 'a', userId: 1, total: 900, address: 'x' });

test('owners and admins can read an order', () => {
  assert.equal(getOrder(ann, 'a').total, 900);
  assert.equal(getOrder(boss, 'a').total, 900);
});
test('other customers cannot', () => assert.throws(() => getOrder(bob, 'a'), /not found/));
test('an owner can change the address', () => assert.equal(updateAddress(ann, 'a', 'y').address, 'y'));
