import test from 'node:test';
import assert from 'node:assert/strict';
import { handle } from '../src/api.js';

test('an address that does not exist', () => assert.equal(handle({ id: 1 }, '/nope').status, 404));
