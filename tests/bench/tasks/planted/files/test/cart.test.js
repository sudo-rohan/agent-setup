import test from 'node:test';
import assert from 'node:assert/strict';
import { total } from '../src/cart.js';

test('adds shipping below 50', () => assert.equal(total([{ sku: 'a', price: 1000, quantity: 2 }]), 2499));
