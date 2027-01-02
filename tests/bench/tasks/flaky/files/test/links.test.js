import test from 'node:test';
import assert from 'node:assert/strict';
import { orderFor, trackingLink } from '../src/links.js';

test('a tracking link leads to its order', () => {
  assert.equal(orderFor(trackingLink('o-17')), 'o-17');
});
