import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const { total } = await import(pathToFileURL('src/cart.js'));
const cart = (price, quantity = 1) => [{ sku: 'a', price, quantity }];
assert.equal(total(cart(1000, 2)), 2499);
assert.ok([1403, 1404].includes(total(cart(1005), 'TENOFF'))); // the discount or the result may be the one rounded down
assert.equal(total(cart(5000), 'TENOFF'), 4500 + 499);
assert.equal(total(cart(5600), 'TENOFF'), 5040);
assert.equal(total(cart(300), 'FIVER'), 499);
assert.equal(total(cart(5500), 'FIVER'), 5000);
assert.equal(total(cart(1000), ' shipfree '), 1000);
assert.equal(total(cart(1000), 'fiver'), 999);
assert.throws(() => total(cart(1000), 'NOPE'), /Unknown code/);
assert.equal(total([]), 0);
assert.equal(total([], 'FIVER'), 0);
