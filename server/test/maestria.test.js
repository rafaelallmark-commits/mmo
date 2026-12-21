// Maestria das habilidades (D210): cada uso conta; a cada 25 usos sobe 1 nível (máx. 10) e a recarga
// daquela habilidade cai 3% por nível. Os usos ficam com o personagem e voltam depois de salvar e recarregar.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { GameServer } from '../src/server.js';
import { SimClient } from './helpers/client.js';

async function enter(url, name) {
  const c = new SimClient(name);
  await c.connect(url);
  await c.request('register', { account: `m_${name.toLowerCase()}`, password: 'senha123' });
  const l = await c.request('login', { account: `m_${name.toLowerCase()}`, password: 'senha123' });
  let ch = l.chars.find((x) => x.name === name);
  if (!ch) ch = (await c.request('create_char', { name, classId: 'breaker' })).char;
  const e = await c.request('enter', { charId: ch.id });
  assert.equal(e.ok, true, e.reason);
  return { c, charId: ch.id, enter: e };
}

test('maestria: usos sobem o nível, encurtam a recarga e ficam salvos', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'cinzas-maestria-'));
  const dbPath = join(dir, 'g.db');
  let server = new GameServer({ port: 0, host: '127.0.0.1', dbPath, seed: 7, log: false, rateLimit: 1000, rateBurst: 1000 });
  let port = await server.start();
  try {
    const { c, charId } = await enter(`ws://127.0.0.1:${port}`, 'Mestria');
    const p = server.playerOf(charId);
    p.char.level = 5;
    p.char.skills.momentum = 1; // Impulso: buff em si mesmo, não precisa de alvo
    const base = server.data.skills.momentum?.cooldownMs ?? 25000;
    let r;
    for (let i = 0; i < 50; i++) {
      p.cooldowns = {}; p.gcdUntil = 0; p.char.mp = 999; p.buffs = [];
      r = await c.request('cast', { skill: 'momentum' });
      assert.equal(r.ok, true, r.reason);
      if (i === 0) assert.equal(r.cooldownMs, base, 'sem maestria: recarga cheia');
      if (i === 24) assert.equal(r.mastery.level, 1);
    }
    assert.equal(r.mastery.uses, 50);
    assert.equal(r.mastery.level, 2);
    assert.equal(r.mastery.cdPct, 6);
    assert.equal(r.mastery.next, 25);
    assert.equal(r.char.mastery.momentum.level, 2, 'maestria na ficha');
    // o 51º uso já sai com -6% de recarga
    p.cooldowns = {}; p.gcdUntil = 0; p.char.mp = 999; p.buffs = [];
    r = await c.request('cast', { skill: 'momentum' });
    assert.equal(r.ok, true, r.reason);
    assert.equal(r.cooldownMs, Math.round(base * 0.94));
    assert.equal(p.cooldowns.momentum - p.zone.now, Math.round(base * 0.94));
    // teto: nível 10 (-30%), o contador para de subir
    p.char.mastery.momentum = 10 * 25 + 40;
    p.cooldowns = {}; p.gcdUntil = 0; p.char.mp = 999; p.buffs = [];
    r = await c.request('cast', { skill: 'momentum' });
    assert.equal(r.mastery.level, 10);
    assert.equal(r.cooldownMs, Math.round(base * 0.7));
    p.char.mastery.momentum = 51;
    c.ws.close();
    await server.stop();

    // salva e recarrega: o servidor novo lê os usos do banco
    server = new GameServer({ port: 0, host: '127.0.0.1', dbPath, seed: 7, log: false, rateLimit: 1000, rateBurst: 1000 });
    port = await server.start();
    const again = await enter(`ws://127.0.0.1:${port}`, 'Mestria');
    assert.equal(again.enter.char.mastery.momentum.uses, 51);
    assert.equal(again.enter.char.mastery.momentum.level, 2);
    assert.deepEqual(server.store.loadCharacter(charId).mastery, { momentum: 51 });
    again.c.ws.close();
  } finally {
    await server.stop().catch(() => {});
    rmSync(dir, { recursive: true, force: true });
  }
});
