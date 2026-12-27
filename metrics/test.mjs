// Run with Node 22.13+.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync, readdirSync } from 'node:fs';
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
let englishTopics;
const strips = readdirSync(new URL('../docs/images/demos/', import.meta.url)).filter(name => name.endsWith('.webp'));
const icons = readFileSync(new URL('../docs/images/demo-icons.svg', import.meta.url), 'utf8');
const symbols = [...icons.matchAll(/<symbol id="([^"]+)"/g)].map(match => match[1]);
for (const page of ['index.html', 'zh/index.html']) {
  const html = readFileSync(new URL('../docs/' + page, import.meta.url), 'utf8');
  const library = html.match(/<div id="demo-library"[^>]*>([\s\S]*?)<\/div>/)[1];
  const topics = [...library.matchAll(/<button value="([^"]+)"/g)].map(match => match[1]);
  if (englishTopics) assert.deepEqual(topics, englishTopics, 'Both demo libraries must follow the same order');
  else englishTopics = topics;
  assert.equal(new Set(topics).size, topics.length);
  const references = [...library.matchAll(/demo-icons\.svg#([^"]+)"/g)].map(match => match[1]);
  assert.deepEqual(references, topics, page);
  assert.deepEqual([...symbols].sort(), [...topics].sort(), 'Every demo needs a chapter icon');
  const anchors = [...html.matchAll(/class="tour-anchor" id="demo-([^"]+)"/g)].map(match => match[1]);
  assert.deepEqual(anchors.sort(), [...topics].sort(), page);
  const duration = html.match(/type="range" min="0" max="(\d+)"/)[1];
  assert.equal(html.match(/data-watch="[^"]*?(\d+)/)[1], duration, page);
  // Drop Stack uses the initial player markup and a separate sprite.
  const clips = topics.filter(name => name !== 'drop-stack');
  const templates = [...html.matchAll(/<template data-topic="([^"]+)"/g)].map(match => match[1]);
  assert.deepEqual(templates.sort(), clips.sort(), page);
  const expected = ['en', 'en-dark', 'zh-Hans', 'zh-Hans-dark']
    .flatMap(locale => clips.map(name => locale + '-' + name + '.webp'));
  assert.deepEqual(strips.sort(), expected.sort(), 'Each clip needs four localized image strips');
  assert.ok(topics.includes('airdrop') && topics.includes('gallery'));
  for (const topic of topics) assert.equal((await send('demo-' + topic, site)).status, 204, topic);
}
console.log('Worker request, aggregation, bilingual demo and retention checks passed.');
