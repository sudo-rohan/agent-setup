const AT_ONCE = 5; // the mail service refuses more

// send(person) returns a promise. Returns who got it, who didn't and why, and who was left out because
// the signal stopped it.
export async function sendAll(people, send, { signal } = {}) {
  const results = [];
  let next = 0;
  async function worker() {
    while (next < people.length && !signal?.aborted) {
      const i = next++;
      try {
        await send(people[i]);
        results[i] = { person: people[i] };
      } catch (error) {
        results[i] = { person: people[i], error, failed: true };
      }
    }
  }
  await Promise.all(Array.from({ length: AT_ONCE }, worker));
  const done = results.slice(0, next);
  return {
    sent: done.filter((r) => !r.failed).map((r) => r.person),
    failed: done.filter((r) => r.failed).map(({ person, error }) => ({ person, error })),
    skipped: people.slice(next),
  };
}
