// D193 — funções dos itens. Aplica em data/items.json os campos de função de cada peça, por espaço,
// família e peso, crescendo com a faixa de nível (1, 5, 9, 13, 17, 20 únicos, 21, 25) e com a raridade.
// Idempotente: os campos novos são recalculados do zero; os ajustes sobre campos antigos (defesa do corpo,
// elmo e escudo; resistência mágica do elmo; evasão das peças leves) só entram uma vez, marcados por
// "funcoes": 1. NÃO mexe em preço, nível, requisitos, nomes nem saque.
//   node tools/funcoes-itens.mjs          aplica e grava
//   node tools/funcoes-itens.mjs --check  só confere (sai com 1 se algo mudaria)
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const FILE = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'data', 'items.json');
const VERSAO = 1;

// faixa → índice t (0 no nível 1, 6 no nível 25)
export function faixa(level) {
  if (level >= 25) return 6;
  if (level >= 21) return 5;
  if (level >= 20) return 4.75;
  return Math.max(0, (level - 1) / 4);
}
export const RARIDADE = { common: 1, uncommon: 1.2, rare: 1.3, unique: 1.4 };
const N = (v) => Math.max(1, Math.round(v));
const P = (v) => Math.max(1, Math.round(v));

// atributo principal da arma: Espírito nas mágicas; senão o maior coeficiente de escala (For ou Agi)
export function atributoPrincipal(def) {
  if (def.damageType === 'magic') return 'spi';
  const sc = Object.entries(def.scaling || {}).filter(([a]) => a === 'str' || a === 'agi');
  sc.sort((a, b) => b[1] - a[1]);
  return sc[0]?.[0] ?? 'str';
}

const PESO = (def) => def.armorWeight ?? (def.family === 'shield' ? 'heavy' : def.family === 'light_shield' ? 'light' : null);

// Campos novos calculados (sempre do zero). Retorna {campo: valor}; ausentes = 0.
export function camposNovos(def) {
  const t = faixa(def.level);
  const r = RARIDADE[def.rarity] ?? 1;
  const w = PESO(def);
  const out = {};
  if (def.slot === 'weapon') {
    out.bonusAttrs = { [atributoPrincipal(def)]: N((1 + 1.6 * t) * r) };
    out.attackPower = t < 1 ? 0 : N((1 + 2.2 * t) * r * (def.hands === 2 ? 1.3 : 1));
    out.critPct = (t < 1 ? 0 : P((0.5 + 0.4 * t) * (r > 1 ? 1.25 : 1)));
    if (def.damageType === 'magic') out.attackPower = t < 1 ? 0 : N((1 + 1.2 * t) * r);
  } else if (def.slot === 'body') {
    out.absorbPct = P(({ heavy: 3 + 1 * t, light: 2 + 0.6 * t, robe: 1 + 0.4 * t })[w] * r);
    if (w === 'robe') out.magicPower = N((1 + 1 * t) * r);
  } else if (def.slot === 'head') {
    out.absorbPct = P(({ heavy: 1.5 + 0.6 * t, light: 1 + 0.4 * t, robe: 0.5 + 0.3 * t })[w] * r);
    if (w === 'robe') out.magicPower = N((0.5 + 0.8 * t) * r);
  } else if (def.slot === 'hands') {
    out.absorbPct = P(({ heavy: 1.5 + 0.5 * t, light: 1 + 0.3 * t, robe: 0.5 + 0.3 * t })[w] * r);
    out.accuracy = N(({ heavy: 2 + 1.5 * t, light: 3 + 2 * t, robe: 1 + 1 * t })[w] * r);
    if (w === 'light') out.critPct = P((1 + t / 3) * r);
    if (w === 'robe') out.magicPower = N((1 + 1.2 * t) * r);
  } else if (def.slot === 'feet') {
    out.moveSpeedPct = P(({ heavy: 2 + 0.5 * t, light: 3 + 1 * t, robe: 3 + 0.7 * t })[w] * r);
    out.attackSpeedPct = P(({ heavy: 1 + 0.4 * t, light: 2 + 0.8 * t, robe: 1 + 0.5 * t })[w] * r);
  } else if (def.slot === 'offhand' && (def.family === 'shield' || def.family === 'light_shield')) {
    out.absorbPct = P((def.family === 'shield' ? 2 + 0.8 * t : 1 + 0.5 * t) * r);
  }
  return out;
}

// Ajustes únicos sobre campos que já existiam (só se "funcoes" ainda não estiver marcado).
function ajustesUnicos(def) {
  const t = faixa(def.level);
  const w = PESO(def);
  if (['body', 'head'].includes(def.slot) || (def.slot === 'offhand' && w)) {
    const mul = { heavy: 1.2, light: 1.1, robe: 1.05 }[w] ?? 1;
    if (def.defense) def.defense = Math.round(def.defense * mul);
  }
  if (def.slot === 'head') def.mres = (def.mres || 0) + N(({ heavy: 1 + 0.8 * t, light: 1 + 0.6 * t, robe: 1 + 1 * t })[w]);
  if (w === 'light' && def.evasion && def.slot !== 'offhand') def.evasion += N(1 + 0.5 * t);
}

const NOVOS = ['attackPower', 'critPct', 'absorbPct', 'moveSpeedPct', 'attackSpeedPct'];

export function aplicar(items) {
  let mudou = 0;
  for (const def of Object.values(items)) {
    if (!def || typeof def !== 'object' || !def.slot || def.slot === 'ring' || def.slot === 'amulet') continue;
    const antes = JSON.stringify(def);
    const novos = camposNovos(def);
    if (def.funcoes !== VERSAO) {
      ajustesUnicos(def);
      // poder mágico/precisão novos das peças somam ao que já existia, uma vez
      for (const k of ['magicPower', 'accuracy']) if (novos[k]) def[k] = (def[k] || 0) + novos[k];
      def.funcoes = VERSAO;
    }
    for (const k of NOVOS) { if (novos[k]) def[k] = novos[k]; else delete def[k]; }
    if (def.slot === 'weapon') def.bonusAttrs = novos.bonusAttrs;
    if (JSON.stringify(def) !== antes) mudou++;
  }
  return mudou;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const raw = JSON.parse(readFileSync(FILE, 'utf8'));
  const n = aplicar(raw.items);
  if (process.argv.includes('--check')) {
    console.log(n ? `${n} item(ns) mudariam: rode sem --check.` : 'Funções dos itens em dia.');
    process.exit(n ? 1 : 0);
  }
  writeFileSync(FILE, JSON.stringify(raw, null, 1) + '\n');
  console.log(`Funções dos itens aplicadas: ${n} item(ns) alterado(s).`);
}
