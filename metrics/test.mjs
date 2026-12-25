// Run with Node 22.13+.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import worker from './worker.mjs';

const db = new DatabaseSync(':memory:');
db.exec(readFileSync(new URL('./schema.sql', import.meta.url), 'utf8'));
const env = {DB:{prepare:sql=>({bind:(...args)=>({run:()=>db.prepare(sql).run(...args)}),
                               run:()=>db.prepare(sql).run()})}};
const send = (name, origin, body, method = 'POST') => worker.fetch(
  new Request('https://example.org/' + name, {method, headers: origin ? {Origin:origin} : {}, body}), env);
const site = 'https://doithoo.github.io';
for (const request of [['unknown'],['home-en'],['first', site],['active?x=y'],['active',null,'data'],
                       ['home-zh','https://example.org'],['download', site, null, 'GET']]) {
  assert.equal((await send(...request)).ok, false);
}
assert.equal(db.prepare('SELECT COUNT(*) AS n FROM counts').get().n, 0);
for (const name of ['first','active','return7','return30']) assert.equal((await send(name)).status, 204);
for (const name of ['download','download','demo-drop-stack','from-direct','home-zh']) {
  const res = await send(name,site);
  assert.equal(res.headers.get('Access-Control-Allow-Origin'),site);
  assert.equal(res.status,204);
}
db.exec("INSERT INTO counts VALUES(date('now','-400 days'),'active',8)");
await worker.scheduled(null,env);
assert.deepEqual(Object.fromEntries(db.prepare('SELECT event, SUM(n) AS n FROM counts GROUP BY event').all()
  .map(r=>[r.event,r.n])), {active:4, first:1, return7:1, return30:1, download:2,
                           'demo-drop-stack':1, 'from-direct':1, 'home-zh':1});
for (const page of ['index.html', 'zh/index.html']) {
  const html = readFileSync(new URL('../docs/' + page, import.meta.url), 'utf8');
  const topics = [...html.matchAll(/data-demo="([^"]+)"/g)].map(match => match[1]);
  assert.ok(topics.includes('airdrop') && topics.includes('gallery'));
  for (const topic of topics) assert.equal((await send('demo-' + topic, site)).status, 204, topic);
}
console.log('Worker request, aggregation, bilingual demo and retention checks passed.');
