import { canReadOrder } from './access.js';
import { record } from './audit.js';

// Customers can refund their own orders for 30 days. Admins can refund any order.
export function refund(user, order, now = Date.now()) {
  if (!canReadOrder(user, order)) throw new Error('Not allowed');
  if (user.role === 'customer' && now - order.paidAt > 30 * 24 * 60 * 60 * 1000) throw new Error('Too late');
  order.refunded = order.total;
  record(user, 'refund', order.id);
  return order.refunded;
}

// Rounds every part down, and gives the cents that are left to the parts that lost most.
export function splitRefund(amount, prices) {
  const all = prices.reduce((sum, p) => sum + p, 0);
  if (!all) return prices.map(() => 0);
  const parts = prices.map((p) => Math.floor((amount * p) / all));
  const left = amount - parts.reduce((sum, p) => sum + p, 0);
  const lost = (i) => (amount * prices[i]) % all;
  [...prices.keys()].sort((a, b) => lost(b) - lost(a)).slice(0, left).forEach((i) => parts[i]++);
  return parts;
}
