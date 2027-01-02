import test from 'node:test';
import assert from 'node:assert/strict';
import { greeting, search } from '../src/customers.js';
import { migrate } from '../src/migrations.js';

test('greets and finds customers', () => {
  const db = { users: [{ id: 1, name: 'Ada Lovelace' }] };
  migrate(db);
  assert.equal(greeting(db.users[0]), 'Hello Ada Lovelace');
  assert.equal(search(db, 'love').length, 1);
});
