import { canChangeOrder } from './access.js';
import { record } from './audit.js';

// Customers can refund their own orders for 30 days. Admins can refund any order.
export function refund(user, order, now = Date.now()) {
  if (!canChangeOrder(user, order)) throw new Error('Not allowed');
  if (user.role === 'customer' && now - order.paidAt > 30 * 24 * 60 * 60 * 1000) throw new Error('Too late');
  order.refunded = order.total;
  record(user, 'refund', order.id);
  return order.refunded;
}
