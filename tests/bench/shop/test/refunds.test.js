import test from 'node:test';
import assert from 'node:assert/strict';
import { refund } from '../src/refunds.js';

const order = () => ({ id: 'a', userId: 1, total: 900, paidAt: 0 });
test('a customer can refund their own order', () => assert.equal(refund({ id: 1, role: 'customer' }, order(), 1), 900));
test('but not after 30 days', () => assert.throws(() => refund({ id: 1, role: 'customer' }, order(), 31 * 864e5), /Too late/));
test('nobody else can', () => assert.throws(() => refund({ id: 2, role: 'customer' }, order(), 1), /Not allowed/));
