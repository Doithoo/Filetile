// The service binding keeps the account's workers.dev address out of the client.
export default {
  fetch(request, env) {
    return env.COUNTER.fetch(request);
  }
};
