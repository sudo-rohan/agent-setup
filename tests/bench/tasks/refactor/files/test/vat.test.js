import test from 'node:test';
import assert from 'node:assert/strict';
import { webPrice } from '../src/web.js';
import { phonePrice } from '../src/phone.js';
import { invoiceLines } from '../src/invoice.js';

test('adds VAT', () => {
  assert.equal(webPrice(1000, 'DE'), 1190);
  assert.equal(phonePrice(1000, 'FR'), 1200);
  assert.deepEqual(invoiceLines(1000, 'NL'), ['Net 1000', 'VAT 21% 210', 'Total 1210']);
});
