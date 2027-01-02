import test from 'node:test';
import assert from 'node:assert/strict';
import { getPrice, setPrice } from '../src/prices.js';

test('reads back a price', async () => {
  await setPrice('cup', 900);
  assert.equal(await getPrice('cup'), 900);
});
