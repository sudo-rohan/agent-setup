// Each migration runs once on the live database, oldest first.
export const migrations = [
  { id: 1, up(db) { for (const user of db.users) user.active ??= true; } },
  {
    id: 2,
    up(db) {
      for (const user of db.users) {
        const [first = '', ...rest] = (user.name ?? '').split(' ');
        user.firstName = first;
        user.lastName = rest.join(' ');
        delete user.name;
      }
    },
  },
];

export function migrate(db) {
  db.done ??= [];
  for (const m of migrations) {
    if (db.done.includes(m.id)) continue;
    m.up(db);
    db.done.push(m.id);
  }
}
