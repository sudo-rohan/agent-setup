import { orders } from './store.js';

// The evening email to customers with an order that isn't paid.
export const unpaid = () =>
  [...orders.values()].filter((o) => o.status === 'unpaid' && !o.deletedAt).map((o) => ({ userId: o.userId, orderId: o.id }));
