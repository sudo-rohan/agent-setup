import test from 'node:test';
import assert from 'node:assert/strict';
import { getOrder, listOrders, orders } from '../src/store.js';

test('customers see their own orders', () => {
  orders.set('a', { id: 'a', userId: 1, total: 500, status: 'paid', text: 'cup' });
  assert.equal(listOrders({ id: 1 }).length, 1);
  assert.throws(() => getOrder({ id: 2 }, 'a'), /not found/);
});
