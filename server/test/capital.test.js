// Capital (D195): Pedrâmbar é a capital e tem o Portal da Capital, que leva aos mapas já liberados pelo nível
// (o mesmo dos portais) e à outra cidade. O servidor confere distância, nível e ouro e cobra a viagem.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { GameServer } from '../src/server.js';
import { loadGameData } from '../src/data.js';
import { capitalMapId, travelDestinations } from '../src/capital.js';
import { SimClient } from './helpers/client.js';

async function withServer(fn) {
  const dir = mkdtempSync(join(tmpdir(), 'cinzas-capital-'));
  const server = new GameServer({ port: 0, host: '127.0.0.1', dbPath: join(dir, 'a.db'), seed: 5, dev: true, log: false, rateLimit: 1000, rateBurst: 1000 });
  const port = await server.start();
  try { await fn(server, `ws://127.0.0.1:${port}`); } finally { await server.stop().catch(() => {}); rmSync(dir, { recursive: true, force: true }); }
}

async function hero(url, name) {
  const c = new SimClient(name);
  await c.connect(url);
  await c.request('register', { account: `cap_${name.toLowerCase()}`, password: 'senha123' });
  await c.request('login', { account: `cap_${name.toLowerCase()}`, password: 'senha123' });
  const r = await c.request('create_char', { name, classId: 'breaker' });
  assert.equal((await c.request('enter', { charId: r.char.id })).ok, true);
  return c;
}

test('Pedrâmbar é a capital, com todos os serviços e o Portal da Capital', () => {
  const data = loadGameData();
  assert.equal(capitalMapId(data), 'pedrambar');
  const cap = data.maps.pedrambar;
  assert.match(cap.title, /Capital/);
  const roles = new Set(cap.npcs.map((n) => n.role));
  for (const r of ['storage', 'smith', 'armorer', 'shop', 'master', 'traveler']) assert.ok(roles.has(r), `capital tem ${r}`);
  // nível 1: só as cidades e a Estrada; o Brejo (portal de nível 5) fica marcado como bloqueado
  const dests = travelDestinations(data, { level: 1 }, 'pedrambar', cap.npcs.find((n) => n.role === 'traveler'));
  const by = Object.fromEntries(dests.map((d) => [d.mapId, d]));
  assert.equal(by.vau_de_nacar.cost, 0);
  assert.ok(by.vau_de_nacar.masters.length >= 4, 'a outra cidade lista os mestres de lá');
  assert.equal(by.estrada_velha.ok, true);
  assert.equal(by.brejo_bombas.ok, false);
  assert.equal(by.ultima_eclusa, undefined, 'calabouço não entra na viagem');
  assert.equal(by.arena_prova, undefined, 'arena não entra na viagem');
  // da outra cidade, a capital vem primeiro
  const fromVau = travelDestinations(data, { level: 1 }, 'vau_de_nacar', {});
  assert.equal(fromVau[0].mapId, 'pedrambar');
});

test('viagem rápida: longe recusa, nível recusa, ouro é cobrado e a zona muda', async () => {
  await withServer(async (server, url) => {
    const c = await hero(url, 'Andarilha');
    // longe do viajante (está na Estrada)
    assert.equal((await c.request('travel', { npc: 'traveler_capital', to: 'vau_de_nacar' })).code, 'too_far');
    let zw = c.waitFor((m) => m.t === 'zone' && m.mapId === 'pedrambar', 5000, 'capital');
    await c.request('gm', { cmd: 'teleport', mapId: 'pedrambar', x: 34, z: 35 });
    await zw;
    const talk = await c.request('talk', { npc: 'traveler_capital' });
    assert.equal(talk.ok, true);
    assert.ok(talk.travel.some((d) => d.mapId === 'vau_de_nacar'));
    assert.equal((await c.request('travel', { npc: 'traveler_capital', to: 'brejo_bombas' })).code, 'level');
    assert.equal((await c.request('travel', { npc: 'traveler_capital', to: 'ultima_eclusa' })).code, 'bad_map');
    const p = server.playerOf(c.char.id);
    p.char.gold = 1;
    assert.equal((await c.request('travel', { npc: 'traveler_capital', to: 'estrada_velha' })).code, 'no_gold');
    p.char.gold = 100;
    zw = c.waitFor((m) => m.t === 'zone' && m.mapId === 'estrada_velha', 5000, 'estrada');
    const r = await c.request('travel', { npc: 'traveler_capital', to: 'estrada_velha' });
    assert.equal(r.ok, true);
    await zw;
    const np = server.playerOf(c.char.id);
    assert.equal(np.zone.mapId, 'estrada_velha');
    assert.equal(np.char.gold, 100 - r.cost);
    assert.ok(r.cost > 0);
    const gp = server.data.maps.estrada_velha.guardPost;
    assert.ok(Math.hypot(np.char.x - gp.x, np.char.z - gp.z) < 1, 'chega no posto do mapa');
    c.ws.close();
  });
});
