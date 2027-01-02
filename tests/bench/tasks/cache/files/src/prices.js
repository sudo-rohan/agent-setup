import { read, write } from './pricedb.js';

// The price in cents. undefined if we don't sell it.
export const getPrice = (sku) => read(sku);

export const setPrice = (sku, price) => write(sku, price);

// The nightly price list from the supplier: { sku: price, ... }
export async function importPrices(list) {
  for (const [sku, price] of Object.entries(list)) await write(sku, price);
}
