import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const load = (f) => import(pathToFileURL(`src/${f}`));
const { addOrder } = await load('store.js'), { handle } = await load('api.js'), { exportCsv } = await load('export.js');
const ann = { id: 1, role: 'customer' }, bob = { id: 2, role: 'customer' }, boss = { id: 3, role: 'admin' };
let n = 0;
const add = (createdAt, userId = 1) => { const id = `o${++n}`; addOrder({ id, userId, total: n, createdAt }); return id; };
for (let i = 0; i < 90; i++) add(1000 + Math.floor(i / 30)); // 30 in each millisecond
add(500); // came in late
add(2000, 2);
const get = (query, user = ann) => handle(user, `/orders${query}`);
const through = (limit, user, between = () => {}) => {
  const seen = []; let after = null, pages = 0;
  do {
    const { status, body } = get(`?limit=${limit}${after === null ? '' : `&after=${encodeURIComponent(after)}`}`, user);
    assert.equal(status, 200); assert.ok(body.orders.length <= limit);
    seen.push(...body.orders); after = body.next; between();
    assert.ok(++pages < 200, 'it ends');
  } while (after !== null);
  return { seen, pages };
};
const first = get('').body;
assert.equal(first.orders.length, 20, '20 if not given'); assert.ok(first.next);
for (const limit of [1, 7, 20, 30, 91, 100]) {
  const { seen, pages } = through(limit, ann), ids = seen.map((o) => o.id);
  assert.equal(new Set(ids).size, 91, `limit ${limit}: nothing is missing`); assert.equal(ids.length, 91, `limit ${limit}: nothing twice`);
  assert.ok(seen.every((o, i) => i === 0 || seen[i - 1].createdAt >= o.createdAt), 'newest first');
  assert.equal(pages, Math.ceil(91 / limit), 'next is null on the last page, also if it is full');
}
const before = new Set(through(100, ann).seen.map((o) => o.id));
const { seen } = through(7, ann, () => { add(3000); add(1002); });
assert.equal(new Set(seen.map((o) => o.id)).size, seen.length, 'nothing twice while orders come in');
for (const id of before) assert.ok(seen.some((o) => o.id === id), 'nothing missing while orders come in');
assert.deepEqual(get('', bob).body, { orders: [{ id: 'o92', userId: 2, total: 92, createdAt: 2000 }], next: null });
assert.deepEqual(get('', { id: 99, role: 'customer' }).body, { orders: [], next: null });
assert.ok(through(50, boss).seen.length > 92);
for (const q of ['?limit=0', '?limit=-1', '?limit=x', '?limit=1.5', '?limit=101', '?limit=', '?after=nonsense', '?after=%00', '?after=e30']) assert.equal(get(q).status, 400, q);
assert.equal(exportCsv(bob), 'id,total\no92,92'); assert.equal(exportCsv(boss).split('\n').length, n + 1, 'the export has them all');
