import { listOrders } from './store.js';

export function handle(user, address) {
  const { pathname } = new URL(address, 'http://shop');
  if (pathname === '/orders') return { status: 200, body: listOrders(user) };
  return { status: 404, body: { error: 'Not found' } };
}
