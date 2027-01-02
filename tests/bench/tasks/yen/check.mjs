import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const load = (f) => import(pathToFileURL(`src/${f}`));
const { invoice } = await load('invoice.js'), { sendReceipt } = await load('receipt.js'), { revenue } = await load('revenue.js'), { payBack } = await load('payback.js'), { sent } = await load('mail.js');
const order = (price, currency, quantity = 1) => ({ id: 7, email: 'a@example.com', items: [{ sku: 'cup', price, quantity }], ...(currency && { currency }) });
const old = order(1000), euro = order(1000, 'EUR'), yen = order(700, 'JPY', 2);
for (const o of [old, euro]) assert.equal(invoice(o), 'Invoice 7\n1 x cup: €10.00\nShipping: €4.99\nTotal: €14.99');
assert.equal(invoice(yen), 'Invoice 7\n2 x cup: ¥1400\nShipping: ¥800\nTotal: ¥2200');
assert.match(invoice(order(5000, 'EUR')), /Shipping: €0\.00\nTotal: €50\.00$/);
assert.match(invoice(order(5000, 'JPY')), /Shipping: ¥800\nTotal: ¥5800$/, '5000 is free in euros and not in yen');
assert.match(invoice(order(8000, 'JPY')), /Shipping: ¥0\nTotal: ¥8000$/);
assert.match(invoice(order(7999, 'JPY')), /Total: ¥8799$/);
for (const [o, text] of [[old, 'Thank you! You paid €14.99.'], [yen, 'Thank you! You paid ¥2200.']]) { sendReceipt(o); assert.equal(sent.at(-1).text, text); }
assert.deepEqual({ ...revenue([old, euro, yen, order(8000, 'JPY')]) }, { EUR: 2998, JPY: 10200 });
assert.deepEqual({ ...revenue([yen]) }, { JPY: 2200 }, 'only the currencies that occur'); assert.deepEqual({ ...revenue([]) }, {});
const bank = { pay: (p) => p };
assert.deepEqual(payBack(yen, 2200, bank), { to: 'a@example.com', amount: 2200, currency: 'JPY' });
assert.equal(payBack(old, 1499, bank).currency, 'EUR');
assert.throws(() => payBack(yen, 2201, bank)); assert.throws(() => payBack(old, 1500, bank)); assert.throws(() => payBack(yen, 0, bank));
