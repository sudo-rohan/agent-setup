import { total } from './cart.js';

// Gives money back through the bank, which wants to know the currency.
export function payBack(order, amount, bank) {
  if (!(amount > 0) || amount > total(order.items, order.currency)) throw new Error('Invalid amount');
  return bank.pay({ to: order.email, amount, currency: order.currency ?? 'EUR' });
}
