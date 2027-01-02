const fullName = (user) => [user.firstName, user.lastName].filter(Boolean).join(' ');

// Guests have no name.
export const greeting = (user) => `Hello ${fullName(user)}`.trim();

export const search = (db, text) => db.users.filter((u) => fullName(u).toLowerCase().includes(text.toLowerCase()));
