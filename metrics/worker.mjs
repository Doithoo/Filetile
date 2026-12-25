// Aggregate counters only. No identifiers, request bodies, raw URLs or access logs.
const origin = 'https://doithoo.github.io';
const demos = 'drop-stack panes browse search files preview gallery smart-folders tags cleanup rename images archives projects toolbar sync airdrop servers encrypt vault'.split(' ');
const sources = ['direct', 'github', 'search', 'social', 'ai', 'other', 'internal'];
const web = new Set([
  ...['home','guide','changelog'].flatMap(page => ['en','zh'].map(lang => page + '-' + lang)),
  ...sources.map(name => 'from-' + name), ...demos.map(name => 'demo-' + name),
  'download','feedback','review','issue','suggestion'
]);
const app = new Set(['first', 'active', 'return7', 'return30']);
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const event = url.pathname.slice(1);
    const site = web.has(event) && request.headers.get('Origin') === origin;
    if (request.method !== 'POST' || url.search || !(site || app.has(event) && !request.headers.has('Origin'))) {
      return new Response(null, {status: 404});
    }
    if (request.headers.has('Transfer-Encoding') || Number(request.headers.get('Content-Length')) > 0 ||
        (request.body && !(await request.body.getReader().read()).done)) {
      return new Response(null, {status: 400});
    }
    // A milestone replaces the ordinary daily ping. Count both atomically.
    const events = !site && event !== 'active' ? ['active', event] : [event];
    const rows = events.map(() => "(date('now'),?,1)").join(',');
    await env.DB.prepare('INSERT INTO counts(day,event,n) VALUES ' + rows +
      ' ON CONFLICT(day,event) DO UPDATE SET n=n+1').bind(...events).run();
    return new Response(null, {status: 204, headers: site ? {'Access-Control-Allow-Origin':origin} : {}});
  },
  async scheduled(controller, env) {
    await env.DB.prepare("DELETE FROM counts WHERE day <= date('now','-400 days')").run();
  }
};
