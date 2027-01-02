// items: [{ sku, price, quantity }], prices in cents
export const subtotal = (items) => items.reduce((sum, i) => sum + i.price * i.quantity, 0);
export const shipping = (amount) => (amount >= 5000 ? 0 : 499);
export const total = (items) => subtotal(items) + shipping(subtotal(items));
