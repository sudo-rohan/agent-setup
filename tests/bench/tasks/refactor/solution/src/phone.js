import { vat } from './vat.js';

export const phonePrice = (net, country) => net + vat(net, country, { round: Math.floor }).amount;
