import test from 'node:test';
import assert from 'node:assert/strict';
import { orderPage } from '../src/page.js';

test('shows the total', () => assert.match(orderPage({ id: 7, total: 1250 }), /Total: €12\.50/));
