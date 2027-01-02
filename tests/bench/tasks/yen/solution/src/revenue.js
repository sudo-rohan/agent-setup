import { total } from './cart.js';

// A total for each currency: { EUR: 12000, JPY: 1500 }
export function revenue(orders) {
  const totals = {};
  for (const { items, currency = 'EUR' } of orders) totals[currency] = (totals[currency] ?? 0) + total(items, currency);
  return totals;
}
