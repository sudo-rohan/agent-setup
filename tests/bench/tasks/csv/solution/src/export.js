// Excel runs a cell that starts with one of these as a formula. An apostrophe stops that.
const text = (value) => String(value).replace(/^[=+\-@\t\r]/, "'$&");
const cell = (value) => (/[",\r\n]/.test(value) ? `"${value.replaceAll('"', '""')}"` : value);

export const exportCsv = (orders) =>
  [['id', 'customer', 'total'], ...orders.map((o) => [text(o.id), text(o.customer), (o.total / 100).toFixed(2)])]
    .map((row) => `${row.map(cell).join(',')}\r\n`)
    .join('');
