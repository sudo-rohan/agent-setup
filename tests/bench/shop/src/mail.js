// Stands in for the mail service.
export const sent = [];
export const send = (to, subject, text) => sent.push({ to, subject, text });
