// D193 — funções dos itens: cada espaço tem um papel que muda o combate de verdade.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadGameData } from '../src/data.js';
import { derivedStats, playerAttack, monsterAttack, absorb, ITEM_CAPS } from '../src/rules.js';
import { aplicar } from '../tools/funcoes-itens.mjs';

const data = loadGameData();
const equip = (...ids) => ids.map((id) => ({ def: data.items[id] }));
const seq = (...vals) => { let i = 0; return () => vals[i++ % vals.length]; };
const pesado = { classId: 'breaker', level: 25, alloc: { str: 40, tal: 20, vit: 8 } };
const leve = { classId: 'windwalker', level: 25, alloc: { agi: 40, tal: 20, vit: 8 } };

test('os dados já estão com as funções aplicadas (script idempotente)', () => {
  const copia = structuredClone(data.items);
  assert.equal(aplicar(copia), 0, 'rode: node tools/funcoes-itens.mjs');
});

test('cada espaço tem sua função', () => {
  for (const def of Object.values(data.items)) {
    if (!def.slot || def.level < 5) continue;
    if (def.slot === 'weapon') { assert.ok(def.attackPower > 0 && Object.keys(def.bonusAttrs).length === 1, def.id); }
    if (['body', 'head', 'hands'].includes(def.slot)) assert.ok(def.absorbPct > 0, def.id);
    if (def.slot === 'hands') assert.ok(def.accuracy > 0, def.id);
    if (def.slot === 'feet') assert.ok(def.moveSpeedPct > 0 && def.attackSpeedPct > 0, def.id);
  }
  // pesada absorve mais; leve corre mais
  assert.ok(data.items.heavy_armor_t21.absorbPct > data.items.light_armor_t21.absorbPct);
  assert.ok(data.items.light_armor_t21.absorbPct > data.items.robe_t21.absorbPct);
  assert.ok(data.items.light_boots_t21.moveSpeedPct > data.items.heavy_boots_t21.moveSpeedPct);
  assert.ok(data.items.light_gloves_t21.accuracy > data.items.heavy_gloves_t21.accuracy);
  // raridade e faixa crescem
  assert.ok(data.items.heavy_armor_t20.absorbPct >= data.items.heavy_armor_t17.absorbPct);
  assert.ok(data.items.axe_1h_t25.attackPower > data.items.axe_1h_t5.attackPower);
});

test('arma: atributo principal e poder de ataque entram no dano', () => {
  const sem = derivedStats(pesado, [], data);
  const com = derivedStats(pesado, equip('axe_1h_t25'), data);
  assert.equal(com.attrs.str, sem.attrs.str + data.items.axe_1h_t25.bonusAttrs.str);
  assert.equal(com.attackPower, data.items.axe_1h_t25.attackPower);
  const alvo = { level: 25, defense: 0, mres: 0, evasion: 0 };
  const r = playerAttack(com, alvo, data, seq(0, 0, 0.99));
  assert.equal(r.attackPower, com.attackPower);
  assert.equal(r.raw, r.roll + r.attrPart + com.attackPower);
});

test('absorção vem depois da defesa e tem teto de 40%', () => {
  const st = derivedStats(pesado, equip('heavy_armor_t25', 'heavy_helm_t25', 'heavy_gloves_t25', 'heavy_boots_t25'), data);
  assert.ok(st.absorbPct > 10 && st.absorbPct <= ITEM_CAPS.absorbPct);
  const mdef = { level: 25, accuracy: 999, damage: [100, 100] };
  const nu = derivedStats(pesado, [], data);
  const a = monsterAttack(mdef, { ...st, absorbPct: 0, blockPct: 0 }, data, seq(0, 0.99));
  const b = monsterAttack(mdef, { ...st, blockPct: 0 }, data, seq(0, 0.99));
  assert.equal(b.damage, absorb(a.damage, st.absorbPct));
  assert.ok(b.damage < a.damage);
  assert.ok(nu.absorbPct === 0);
  assert.equal(absorb(100, 90), 60, 'teto de 40%');
  assert.equal(absorb(1, 40), 1, 'nunca abaixo de 1');
});

test('botas: velocidade de movimento e de ataque; luvas: precisão; tudo volta ao tirar', () => {
  const sem = derivedStats(leve, equip('javelin_t25'), data);
  const com = derivedStats(leve, equip('javelin_t25', 'light_boots_t25', 'light_gloves_t25'), data);
  assert.equal(com.moveSpeedPct, data.items.light_boots_t25.moveSpeedPct);
  assert.equal(com.attackSpeedPct, data.items.light_boots_t25.attackSpeedPct);
  assert.ok(com.attackIntervalMs < sem.attackIntervalMs);
  assert.equal(com.accuracy, sem.accuracy + data.items.light_gloves_t25.accuracy);
  assert.ok(com.crit > sem.crit);
  // reforço de habilidade soma por cima, teto só sobre os itens
  const buff = derivedStats(leve, equip('light_boots_t25'), data, { moveSpeedPct: 10 });
  assert.equal(buff.moveSpeedPct, data.items.light_boots_t25.moveSpeedPct + 10);
  const tira = derivedStats(leve, equip('javelin_t25'), data);
  assert.deepEqual(tira, sem);
});

test('tetos de velocidade dos itens (25%)', () => {
  const fake = { def: { slot: 'feet', moveSpeedPct: 30, attackSpeedPct: 30 } };
  const st = derivedStats(leve, [fake, fake], data);
  assert.equal(st.moveSpeedPct, 25); assert.equal(st.attackSpeedPct, 25);
});
