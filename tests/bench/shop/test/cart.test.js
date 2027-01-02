import test from 'node:test';
import assert from 'node:assert/strict';
import { total } from '../src/cart.js';

test('adds shipping below 50', () => assert.equal(total([{ sku: 'a', price: 1000, quantity: 2 }]), 2499));
test('ships free from 50', () => assert.equal(total([{ sku: 'a', price: 5000, quantity: 1 }]), 5000));
