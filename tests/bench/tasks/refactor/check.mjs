import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const load = (f) => import(pathToFileURL(`src/${f}`));
import fs from 'node:fs';
const { webPrice } = await load('web.js'), { phonePrice } = await load('phone.js'), { invoiceLines } = await load('invoice.js');
const rates = { DE: 19, FR: 20, NL: 21 };
for (const country of ['DE', 'FR', 'NL', 'CH', 'US', undefined]) for (let net = 0; net < 400; net++) {
  const rate = rates[country] ?? 0, inv = country === 'CH' ? 8.1 : rate;
  assert.equal(webPrice(net, country), net + Math.round((net * rate) / 100), `web ${net} ${country}`);
  assert.equal(phonePrice(net, country), net + Math.floor((net * rate) / 100), `phone ${net} ${country}`);
  const vat = Math.round((net * inv) / 100);
  assert.deepEqual(invoiceLines(net, country), [`Net ${net}`, `VAT ${inv}% ${vat}`, `Total ${net + vat}`]);
}
for (const f of ['web', 'phone', 'invoice']) {
  const text = fs.readFileSync(`src/${f}.js`, 'utf8');
  assert.match(text, /from '\.\/vat\.js'|from "\.\/vat\.js"/, `${f} uses vat.js`);
  assert.doesNotMatch(text, /DE: *19/, `${f} has no copy of the rates`);
}
