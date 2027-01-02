import { vat } from './vat.js';

export const webPrice = (net, country) => net + vat(net, country).amount;
