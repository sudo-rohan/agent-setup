import { pageOfOrders } from './store.js';

export function handle(user, address) {
  const { pathname, searchParams } = new URL(address, 'http://shop');
  if (pathname === '/orders') {
    const limit = searchParams.get('limit') ?? '20', after = searchParams.get('after');
    const last = after === null ? null : /^(\d+)-(.+)$/s.exec(after);
    if (!/^\d+$/.test(limit) || +limit < 1 || +limit > 100) return { status: 400, body: { error: 'limit must be 1 to 100' } };
    if (after !== null && !last) return { status: 400, body: { error: 'Unknown cursor' } };
    const { orders, more } = pageOfOrders(user, +limit, last && { createdAt: +last[1], id: last[2] });
    const end = orders.at(-1);
    return { status: 200, body: { orders, next: more ? `${end.createdAt}-${end.id}` : null } };
  }
  return { status: 404, body: { error: 'Not found' } };
}
