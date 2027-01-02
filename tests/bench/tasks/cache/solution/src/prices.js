import { read, write } from './pricedb.js';

const cache = new Map(); // sku -> a promise of its price

// The price in cents. undefined if we don't sell it.
export function getPrice(sku) {
  if (!cache.has(sku)) {
    const price = read(sku);
    cache.set(sku, price);
    price.catch(() => cache.get(sku) === price && cache.delete(sku));
  }
  return cache.get(sku);
}

export async function setPrice(sku, price) {
  try {
    await write(sku, price);
  } finally {
    cache.delete(sku);
  }
}

// The nightly price list from the supplier: { sku: price, ... }
export async function importPrices(list) {
  for (const [sku, price] of Object.entries(list)) await setPrice(sku, price);
}
