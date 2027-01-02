import test from 'node:test';
import assert from 'node:assert/strict';
import { invoice } from '../src/invoice.js';

test('an invoice', () => assert.equal(invoice({ id: 1, items: [{ sku: 'cup', price: 500, quantity: 2 }] }), 'Invoice 1\n2 x cup: €10.00\nShipping: €4.99\nTotal: €14.99'));
