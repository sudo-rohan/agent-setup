import test from 'node:test';
import assert from 'node:assert/strict';
import { sendAll } from '../src/newsletter.js';

test('sends to everybody', async () => {
  const got = [];
  await sendAll(['ann', 'bob'], async (person) => { got.push(person); });
  assert.deepEqual(got.sort(), ['ann', 'bob']);
});
