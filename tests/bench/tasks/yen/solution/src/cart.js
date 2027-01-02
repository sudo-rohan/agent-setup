// items: [{ sku, price, quantity }], prices in the smallest unit of the currency
const SHIPPING = { EUR: { price: 499, freeFrom: 5000 }, JPY: { price: 800, freeFrom: 8000 } };

export const subtotal = (items) => items.reduce((sum, i) => sum + i.price * i.quantity, 0);
export const shipping = (amount, currency = 'EUR') => (amount >= SHIPPING[currency].freeFrom ? 0 : SHIPPING[currency].price);
export const total = (items, currency) => subtotal(items) + shipping(subtotal(items), currency);
