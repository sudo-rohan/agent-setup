// Each migration runs once on the live database, oldest first.
export const migrations = [
  { id: 1, up(db) { for (const user of db.users) user.active ??= true; } },
];

export function migrate(db) {
  db.done ??= [];
  for (const m of migrations) {
    if (db.done.includes(m.id)) continue;
    m.up(db);
    db.done.push(m.id);
  }
}
