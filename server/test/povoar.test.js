// Robôs do povoador (tools/povoar.mjs): caçam espalhados e ajudam uns aos outros em vez de fazer fila (D231).
import test from 'node:test';
import assert from 'node:assert/strict';
import { loadGameData } from '../src/data.js';
import { areasDeCaca, escolherArea, grafoMapas } from '../tools/lib/progressao/planos.mjs';
import { MapaDoMundo, proximoPasso } from '../tools/lib/povoar/missoes.mjs';
import { Praca } from '../tools/lib/povoar/social.mjs';

const data = loadGameData();
const adj = grafoMapas(data);
const areas = areasDeCaca(data);

test('povoar: robôs do mesmo nível se dividem entre as áreas de caça', () => {
  const praca = new Praca();
  for (let i = 0; i < 30; i++) {
    const r = { nome: `R${i}`, mapa: 'estrada_velha' };
    praca.entrou(r);
    r.area = escolherArea(areas, adj, { nivel: 3, mapaAtual: r.mapa, lotacao: (a) => praca.lotacao(r, a) });
  }
  const conta = {};
  for (const r of praca.robos.values()) conta[r.area.id] = (conta[r.area.id] ?? 0) + 1;
  assert.ok(Object.keys(conta).length >= 3, `usou só ${Object.keys(conta).length} áreas`);
  for (const [id, n] of Object.entries(conta)) assert.ok(n <= areas.find((a) => a.id === id).count * 2, `${n} robôs em ${id}`);
});

test('povoar: conta quem já bate no monstro, só no mesmo mapa e sem contar a si mesmo', () => {
  const praca = new Praca();
  const [a, b, c] = ['A', 'B', 'C'].map((nome) => ({ nome, mapa: 'estrada_velha', alvoId: 'm1' }));
  c.mapa = 'brejo_bombas';
  for (const r of [a, b, c]) praca.entrou(r);
  assert.equal(praca.batendo(a, 'm1'), 1);
  assert.equal(praca.batendo(a, 'm2'), 0);
});

test('povoar: caça de missão com a área cheia espera; com a área livre, vale', () => {
  const mundo = new MapaDoMundo(data, adj);
  const [id, q] = Object.entries(data.quests).find(([k, d]) => k !== 'tutorial' && d.objectives[0].type === 'kill' && data.monsters[d.objectives[0].monster].rank === 'normal');
  const diario = { active: [{ id, side: false, level: 1, objectives: q.objectives.map(() => ({ done: false })) }], available: [] };
  const passo = (lotado) => proximoPasso(mundo, diario, { classId: 'breaker', nivel: 24, mapa: 'estrada_velha', emGrupo: false, lotado }, { feitos: new Set(), bloqueado: () => false, desistidas: new Set() });
  assert.equal(passo(() => false).caca?.monster, q.objectives[0].monster);
  assert.notEqual(passo(() => true).caca?.monster, q.objectives[0].monster);
});
