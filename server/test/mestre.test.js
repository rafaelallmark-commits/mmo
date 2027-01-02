// Comandos de mestre de teste (D194): travar vida, mana sem gasto, sem recarga, velocidade, invisível,
// matar, curar, limpar, ir até / puxar jogador, criar monstros; permissão (só admin fora do --dev).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { GameServer } from '../src/server.js';
import { SimClient, sleep } from './helpers/client.js';

async function enter(url, name) {
  const c = new SimClient(name);
  await c.connect(url);
  await c.request('register', { account: `g_${name.toLowerCase()}`, password: 'senha123' });
  const l = await c.request('login', { account: `g_${name.toLowerCase()}`, password: 'senha123' });
  let ch = l.chars.find((x) => x.name === name);
  if (!ch) ch = (await c.request('create_char', { name, classId: 'breaker' })).char;
  const e = await c.request('enter', { charId: ch.id });
  assert.equal(e.ok, true, e.reason);
  return { c, charId: ch.id };
}

test('mestre: travas de teste, atalhos e permissão', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'cinzas-mestre-'));
  const server = new GameServer({ port: 0, host: '127.0.0.1', dbPath: join(dir, 'g.db'), seed: 7, log: false });
  const port = await server.start();
  const url = `ws://127.0.0.1:${port}`;
  try {
    for (const n of ['Regente', 'Vigia']) {
      const c = new SimClient(n);
      await c.connect(url);
      await c.request('register', { account: `g_${n.toLowerCase()}`, password: 'senha123' });
      c.ws.close();
    }
    server.store.setRole(server.store.findAccount('g_regente').id, 'admin');
    server.store.setRole(server.store.findAccount('g_vigia').id, 'gm');
    const { c: A, charId: aId } = await enter(url, 'Regente');
    const { c: G } = await enter(url, 'Vigia');
    const { c: P, charId: pId } = await enter(url, 'Andarilho');

    // permissão: jogador comum nada; mestre (gm) não usa travas de cenário, mas vai até um jogador
    assert.equal((await P.request('gm', { cmd: 'god' })).code, 'forbidden');
    assert.equal((await G.request('gm', { cmd: 'god' })).code, 'forbidden');
    assert.equal((await G.request('gm', { cmd: 'curar' })).code, 'forbidden');
    assert.equal((await G.request('gm', { cmd: 'ir_jogador', name: 'Andarilho' })).ok, true);
    // quem está on-line (D232): gm também pode; robô é a conta robo_*
    assert.equal((await P.request('gm', { cmd: 'online' })).code, 'forbidden');
    const R = new SimClient('Robozinho');
    await R.connect(url);
    await R.request('register', { account: 'robo_teste', password: 'senha123' });
    await R.request('login', { account: 'robo_teste', password: 'senha123' });
    const rch = (await R.request('create_char', { name: 'Robozinho', classId: 'breaker' })).char;
    assert.equal((await R.request('enter', { charId: rch.id })).ok, true);
    const on = await G.request('gm', { cmd: 'online' });
    assert.deepEqual([on.ok, on.total, on.players, on.robots], [true, 4, 3, 1]);
    assert.match(on.message, /On-line agora: 4 \(3 jogadores e 1 robô\)/);
    assert.ok(!on.message.includes('Robozinho'), 'a lista de nomes é só dos jogadores');
    R.ws.close();

    // vida travada: dano não tira vida nem derruba
    let r = await A.request('gm', { cmd: 'god' });
    assert.equal(r.ok, true, r.reason);
    assert.equal(r.gm.god, true);
    assert.equal(r.char.gm.god, true, 'selo na ficha');
    const ap = server.playerOf(aId);
    const hp0 = ap.char.hp;
    ap.zone.damagePlayer(ap, 999999, null);
    assert.equal(ap.char.hp, hp0);
    assert.equal(ap.char.dead, false);
    r = await A.request('gm', { cmd: 'god', on: false });
    assert.equal(r.gm.god, false);

    // modo mestre: liga tudo de uma vez e, repetido, desliga tudo
    const ms1 = await A.request('gm', { cmd: 'master' });
    assert.equal(ms1.ok, true, ms1.reason);
    assert.deepEqual([ms1.gm.god, ms1.gm.mana, ms1.gm.cd, ms1.gm.speed], [true, true, true, 3]);
    const ms2 = await A.request('gm', { cmd: 'master' });
    assert.deepEqual([ms2.gm.god, ms2.gm.mana, ms2.gm.cd, ms2.gm.speed], [false, false, false, 1]);

    // mana infinita e sem recarga: lança a mesma habilidade duas vezes sem gastar mana
    assert.equal((await A.request('gm', { cmd: 'mana_inf' })).gm.mana, true);
    assert.equal((await A.request('gm', { cmd: 'sem_recarga' })).gm.cd, true);
    const skillId = Object.keys(ap.char.skills).find((k) => ap.char.skills[k] > 0 && server.data.skills[k]?.target === 'self');
    if (skillId) {
      const mp0 = ap.char.mp;
      const r1 = await A.request('cast', { skill: skillId });
      const r2 = await A.request('cast', { skill: skillId });
      if (r1.ok) { assert.equal(r2.ok, true, r2.reason); assert.equal(ap.char.mp, mp0); }
    }

    // velocidade: 1 a 3
    assert.equal((await A.request('gm', { cmd: 'velocidade', value: 5 })).code, 'bad_request');
    const base = ap.zone.moveSpeedOf(ap);
    r = await A.request('gm', { cmd: 'velocidade', value: 2 });
    assert.equal(r.ok, true, r.reason);
    assert.ok(Math.abs(ap.zone.moveSpeedOf(ap) - base * 2) < 0.05);
    await A.request('gm', { cmd: 'velocidade', value: 1 });

    // invisível: os monstros perdem o alvo
    assert.equal((await A.request('gm', { cmd: 'invisivel' })).gm.invis, true);
    // a coroa da equipe some com o mestre invisível (D209): gi no snapshot que os outros recebem
    await P.waitFor((m) => m.t === 'snap' && m.ents?.some((e) => e.id === `p${aId}` && e.staff === true && e.gi === true), 3000, 'mestre invisível sem coroa');
    assert.equal((await A.request('gm', { cmd: 'marca_equipe' })).code, 'forbidden', 'marca de teste só com --dev');

    // monstros por perto e matar o alvo
    const monId = Object.keys(server.data.monsters).find((k) => server.data.monsters[k].hp > 0);
    assert.equal((await A.request('gm', { cmd: 'monstro', id: 'nao_existe' })).code, 'bad_monster');
    r = await A.request('gm', { cmd: 'monstro', id: monId, qty: 3 });
    assert.equal(r.ok, true, r.reason);
    const mine = [...ap.zone.monsters.values()].filter((m) => m.defId === monId && m.temp && m.state !== 'dead');
    assert.equal(mine.length, 3);
    assert.equal((await A.request('gm', { cmd: 'matar' })).code, 'bad_target', 'sem alvo');
    r = await A.request('gm', { cmd: 'matar', target: mine[0].eid });
    assert.equal(r.ok, true, r.reason);
    assert.equal(mine[0].state, 'dead');

    // curar e limpar
    ap.char.hp = 1; ap.char.mp = 0;
    r = await A.request('gm', { cmd: 'curar' });
    assert.equal(ap.char.hp, ap.stats.maxHp);
    assert.equal(ap.char.mp, ap.stats.maxMp);
    ap.stunUntil = ap.zone.now + 10000;
    r = await A.request('gm', { cmd: 'limpar' });
    assert.equal(r.ok, true);
    assert.equal(ap.stunUntil, 0);

    // ir até e puxar (mesma zona)
    const pp = server.playerOf(pId);
    pp.char.x += 8;
    r = await A.request('gm', { cmd: 'ir_jogador', name: 'Andarilho' });
    assert.equal(r.ok, true, r.reason);
    assert.ok(Math.hypot(ap.char.x - pp.char.x, ap.char.z - pp.char.z) < 2);
    ap.char.x -= 6;
    r = await A.request('gm', { cmd: 'puxar', name: 'Andarilho' });
    assert.equal(r.ok, true, r.reason);
    assert.ok(Math.hypot(ap.char.x - pp.char.x, ap.char.z - pp.char.z) < 2);
    assert.equal((await A.request('gm', { cmd: 'puxar', name: 'Ninguem' })).code, 'offline');

    // estado consultável (painel) e auditoria
    r = await A.request('gm', { cmd: 'gm_state' });
    assert.ok(r.seals.includes('Invisível'));
    const rows = server.store.db.prepare("SELECT COUNT(*) n FROM audit_log WHERE kind='gm'").get();
    assert.ok(rows.n >= 10);
    for (const c of [A, G, P]) c.ws.close();
    await sleep(50);
  } finally {
    await server.stop().catch(() => {});
    rmSync(dir, { recursive: true, force: true });
  }
});
