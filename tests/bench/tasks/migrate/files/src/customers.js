// Guests have no name.
export const greeting = (user) => (user.name ? `Hello ${user.name}` : 'Hello');

export const search = (db, text) =>
  db.users.filter((u) => (u.name ?? '').toLowerCase().includes(text.toLowerCase()));
