import { vat } from './vat.js';

export function invoiceLines(net, country) {
  const { rate, amount } = vat(net, country, { extra: { CH: 8.1 } });
  return [`Net ${net}`, `VAT ${rate}% ${amount}`, `Total ${net + amount}`];
}
