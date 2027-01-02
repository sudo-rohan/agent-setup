import test from 'node:test';
import assert from 'node:assert/strict';
import { buy } from '../src/checkout.js';
import { getStock, setStock } from '../src/stock.js';

test('buying takes items out of stock', async () => {
  await setStock('cup', 3);
  await buy('cup', 2);
  assert.equal(await getStock('cup'), 1);
  await assert.rejects(buy('cup', 2), /Sold out/);
});
