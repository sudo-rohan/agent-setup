// items: [{ sku, price, quantity }], prices in cents
export const subtotal = (items) => items.reduce((sum, i) => sum + i.price * i.quantity, 0);
export const shipping = (amount) => (amount >= 5000 ? 0 : 499);

const discounts = {
  TENOFF: (amount) => Math.floor(amount * 0.1),
  FIVER: (amount) => Math.min(500, amount),
  SHIPFREE: () => 0,
};

export function total(items, code) {
  const key = code?.trim().toUpperCase();
  if (key !== undefined && !Object.hasOwn(discounts, key)) throw new Error('Unknown code');
  if (items.length === 0) return 0;
  const amount = subtotal(items) - (key ? discounts[key](subtotal(items)) : 0);
  return amount + (key === 'SHIPFREE' ? 0 : shipping(amount));
}
