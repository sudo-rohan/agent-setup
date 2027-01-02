import { randomBytes } from 'node:crypto';

const sessions = new Map(); // token -> user id

export function start(userId) {
  const token = randomBytes(24).toString('hex');
  sessions.set(token, userId);
  return token;
}
export const userFor = (token) => sessions.get(token);
export const end = (token) => sessions.delete(token);
export function endAll(userId) {
  for (const [token, id] of sessions) if (id === userId) sessions.delete(token);
}
