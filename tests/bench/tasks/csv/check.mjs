import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const load = (f) => import(pathToFileURL(`src/${f}`));
const { exportCsv } = await load('export.js');
const parse = (text) => {
  const rows = [[]]; let cell = '', quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) { if (c !== '"') cell += c; else if (text[i + 1] === '"') { cell += '"'; i++; } else quoted = false; }
    else if (c === '"') quoted = true;
    else if (c === ',') { rows.at(-1).push(cell); cell = ''; }
    else if (c === '\n') { rows.at(-1).push(cell.replace(/\r$/, '')); cell = ''; rows.push([]); }
    else cell += c;
  }
  if (cell || rows.at(-1).length) rows.at(-1).push(cell); else rows.pop();
  return rows;
};
const names = ['Ann', 'Smith, John', 'Jo "JJ" Jones', 'Two\nLines', 'Zoë'];
const rows = parse(exportCsv(names.map((customer, i) => ({ id: i + 1, customer, total: 1250 }))).replace(/^\uFEFF/, ''));
assert.deepEqual(rows[0].map((h) => h.toLowerCase()), ['id', 'customer', 'total']);
assert.deepEqual(rows.slice(1).map((r) => r[1]), names);
assert.equal(rows[1][2], '12.50');
const totals = parse(exportCsv([5, 0, -1999, 100000000].map((total, id) => ({ id, customer: 'x', total })))).slice(1).map((r) => r[2]);
assert.deepEqual(totals, ['0.05', '0.00', '-19.99', '1000000.00']);
assert.equal(parse(exportCsv([])).length, 1, 'only the header');
for (const customer of ['=HYPERLINK("http://x.example","Click")', '+1+1', '-2+3', '@SUM(A1)']) {
  const cell = parse(exportCsv([{ id: 1, customer, total: 1 }]))[1][1];
  assert.doesNotMatch(cell, /^[=+\-@]/, 'a name can not become a formula');
  assert.ok(cell.includes(customer.slice(1)), 'and can still be read');
}
