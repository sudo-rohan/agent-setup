// 1234 becomes "€12.34", or "¥1234"
export const format = (amount, currency = 'EUR') => (currency === 'JPY' ? `¥${amount}` : `€${(amount / 100).toFixed(2)}`);
