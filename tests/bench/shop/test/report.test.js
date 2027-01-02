import test from 'node:test';
import assert from 'node:assert/strict';
import { report } from '../src/report.js';

test('sorts by money spent', () => {
  const rows = report([{ id: 1, name: 'Ann' }, { id: 2, name: 'Bob' }], [{ userId: 2, total: 500 }, { userId: 2, total: 100 }]);
  assert.deepEqual(rows, [{ name: 'Bob', orders: 2, spent: 600 }, { name: 'Ann', orders: 0, spent: 0 }]);
});
