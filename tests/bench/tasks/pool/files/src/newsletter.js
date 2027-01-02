// send(person) returns a promise.
export async function sendAll(people, send) {
  await Promise.all(people.map((person) => send(person)));
}
