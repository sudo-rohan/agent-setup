const RATES = { DE: 19, FR: 20, NL: 21, CH: 8.1 };

export function invoiceLines(net, country) {
  const rate = RATES[country] ?? 0;
  const vat = Math.round((net * rate) / 100);
  return [`Net ${net}`, `VAT ${rate}% ${vat}`, `Total ${net + vat}`];
}
