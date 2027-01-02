const RATES = { DE: 19, FR: 20, NL: 21 };

export function phonePrice(net, country) {
  const rate = RATES[country] ?? 0;
  const vat = Math.floor((net * rate) / 100);
  return net + vat;
}
