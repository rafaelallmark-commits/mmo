// Missões para os robôs jogadores: onde fica cada NPC e objeto, onde se caça cada monstro, quais missões
// um robô consegue fazer sozinho (ou com o grupo) sem atalho nenhum, e qual o próximo passo — aceitar,
// cumprir um objetivo (falar, interagir, entrar num mapa, responder, defender, escoltar, a prova) ou
// entregar. Tudo derivado de /data e do diário que o servidor manda (journal); nada aqui fala com a rede.
import { rota } from '../progressao/planos.mjs';

const lista = (v) => (Array.isArray(v) ? v : v == null ? [] : [v]);
const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

// Tipos de objetivo que o robô sabe cumprir; os do tutorial têm roteiro próprio (robo.mjs).
const CACA = new Set(['kill', 'questDrop', 'collect']);
const TUTORIAL = new Set(['rescue', 'skill', 'bell', 'arrive', 'pickup']);
const SABE = new Set([...CACA, 'talk', 'interact', 'level', 'allocated', 'equipLevel', 'enterMap', 'trial', 'choice', 'defend', 'escort', ...TUTORIAL]);

export class MapaDoMundo {
  constructor(data, adj) {
    this.data = data;
    this.adj = adj;
    this.npcs = new Map(); // id -> [{ mapId, x, z, role }]
    this.objetos = new Map(); // id -> { mapId, x, z, kind, channelMs }
    this.spawns = new Map(); // monstro -> [área de caça]
    for (const [mapId, m] of Object.entries(data.maps)) {
      if (!m.implementedIn || m.instanced) continue;
      for (const n of m.npcs ?? []) {
        if (!this.npcs.has(n.id)) this.npcs.set(n.id, []);
        this.npcs.get(n.id).push({ id: n.id, mapId, x: n.x, z: n.z, role: n.role });
      }
      for (const o of m.objects ?? []) this.objetos.set(o.id, { id: o.id, mapId, x: o.x, z: o.z, kind: o.kind ?? null, channelMs: o.channelMs ?? 0 });
      (m.spawns ?? []).forEach((sp, i) => {
        const def = data.monsters[sp.monster];
        if (!def || def.daily || def.rank === 'boss') return;
        if (!this.spawns.has(sp.monster)) this.spawns.set(sp.monster, []);
        this.spawns.get(sp.monster).push({ id: `${mapId}#${i}`, mapId, monster: sp.monster, def, x: sp.x, z: sp.z, radius: sp.radius, count: sp.count, guardPost: m.guardPost });
      });
    }
    // monstros que derrubam cada item (tabelas de saque com o item direto, não por sorteio de grupo)
    this.derrubam = new Map();
    for (const [mid, def] of Object.entries(data.monsters)) {
      const t = data.lootTables?.[def.lootTable];
      for (const e of t?.entries ?? []) {
        if (e.type !== 'item' || !e.defId) continue;
        if (!this.derrubam.has(e.defId)) this.derrubam.set(e.defId, []);
        this.derrubam.get(e.defId).push(mid);
      }
    }
  }

  ids(ref, classId) { return lista(ref).map((r) => (r === '@master' ? `master_${classId}` : r)); }

  // Lugares (mapa e posição) de um NPC da lista, do mais perto ao mais longe pela rota do nível.
  lugaresDoNpc(ref, classId, mapaAtual, nivel) {
    const out = [];
    for (const id of this.ids(ref, classId)) {
      for (const l of this.npcs.get(id) ?? []) {
        const r = rota(this.adj, mapaAtual, l.mapId, nivel);
        if (r) out.push({ ...l, saltos: r.length });
      }
    }
    return out.sort((a, b) => a.saltos - b.saltos);
  }

  alcancavel(mapId, mapaAtual, nivel) { return rota(this.adj, mapaAtual, mapId, nivel) !== null; }

  // Área para caçar o monstro: a mais perto pela rota (no mesmo mapa, a mais perto do robô).
  areaDoMonstro(monstro, mapaAtual, nivel, eu, lotacao = null) {
    let melhor = null, nota = Infinity;
    for (const a of this.spawns.get(monstro) ?? []) {
      const r = rota(this.adj, mapaAtual, a.mapId, nivel);
      if (!r) continue;
      const n = r.length * 1000 + (a.mapId === mapaAtual && eu ? dist(eu, a) : 0) + (lotacao ? lotacao(a) * 60 : 0);
      if (n < nota) { nota = n; melhor = a; }
    }
    return melhor;
  }

  // Monstro para coletar o item: o do "drop" do objetivo; senão, o mais perto do nível que o derruba.
  monstroDoItem(o, nivel) {
    if (o.drop?.monster) return o.drop.monster;
    const cands = (this.derrubam.get(o.item) ?? []).filter((m) => this.spawns.has(m) && this.data.monsters[m].rank === 'normal' && this.data.monsters[m].level <= nivel + 1);
    cands.sort((a, b) => Math.abs(this.data.monsters[a].level - nivel) - Math.abs(this.data.monsters[b].level - nivel));
    return cands[0] ?? null;
  }

  monstroDoObjetivo(o, nivel) {
    if (o.type === 'kill' || o.type === 'questDrop') return o.monster;
    if (o.type === 'collect') return this.monstroDoItem(o, nivel);
    return null;
  }

  // Dá para caçar sem atalho? Normais até 2 níveis acima; elites (sem ser diárias) com 2 níveis de folga
  // sozinho ou do nível dela em grupo; chefes, nunca (o Custódio fica para jogadores de verdade).
  cacavel(monstro, nivel, emGrupo) {
    const def = this.data.monsters[monstro];
    if (!def || def.daily || def.rank === 'boss' || !this.spawns.has(monstro)) return false;
    if (def.rank === 'normal') return def.level <= nivel + 2;
    return emGrupo ? nivel >= def.level : nivel >= def.level + 2;
  }

  // A missão inteira é possível para este robô agora (cada objetivo de um tipo conhecido e alcançável)?
  viavel(questId, ctx) {
    const q = this.data.quests[questId];
    if (!q || q.repeat) return false;
    if (questId === 'tutorial') return true;
    const { classId, nivel, mapa, emGrupo } = ctx;
    const npcOk = (ref) => this.lugaresDoNpc(ref, classId, mapa, nivel).length > 0;
    if (!npcOk(q.npc) || !npcOk(q.turnIn)) return false;
    for (const o of q.objectives) {
      if (!SABE.has(o.type) || TUTORIAL.has(o.type)) return false;
      if (CACA.has(o.type)) {
        const m = this.monstroDoObjetivo(o, nivel);
        if (!m || !this.cacavel(m, nivel, emGrupo)) return false;
      } else if (o.type === 'talk' || o.type === 'choice') {
        if (!npcOk(o.npc)) return false;
      } else if (o.type === 'interact') {
        if (!o.objects.every((id) => this.objetos.has(id) && this.alcancavel(this.objetos.get(id).mapId, mapa, nivel))) return false;
      } else if (o.type === 'enterMap') {
        if (!this.alcancavel(o.map, mapa, Math.max(nivel, o.level ?? 0))) return false;
      } else if (o.type === 'trial') {
        if (nivel < 10) return false;
      }
    }
    return true;
  }
}

// Próximo passo de missão do robô (fora do tutorial). diario: { active: [view], available: [view] } do
// servidor; feitos: objetos já usados (o diário só conta quantos); bloqueado(chave): passo que falhou demais.
// Devolve { acao, caca } — acao: o que fazer agora (ou null); caca: monstro de missão para caçar (ou null).
export function proximoPasso(mundo, diario, ctx, { feitos, bloqueado, desistidas }) {
  const { classId, nivel, mapa } = ctx;
  const npcMaisPerto = (ref) => mundo.lugaresDoNpc(ref, classId, mapa, nivel)[0] ?? null;
  const ativas = (diario?.active ?? []).filter((q) => !desistidas.has(q.id));
  const ordem = (a, b) => (a.side - b.side) || (a.level - b.level);
  // 1) entregar o que está pronto
  for (const q of ativas.slice().sort(ordem)) {
    if (!q.ready) continue;
    const def = mundo.data.quests[q.id];
    const npc = npcMaisPerto(def.turnIn);
    if (npc && !bloqueado(`entregar:${q.id}`)) return { acao: { tipo: 'entregar', quest: q.id, npc }, caca: null };
  }
  // 2) objetivos das ativas: os que não são caça viram a ação; os de caça, o monstro da vez
  let caca = null;
  for (const q of ativas.slice().sort(ordem)) {
    if (q.id === 'tutorial') continue;
    const def = mundo.data.quests[q.id];
    let anteriores = true;
    for (let i = 0; i < def.objectives.length; i++) {
      const o = def.objectives[i];
      const st = q.objectives[i];
      if (!st || st.done) continue;
      const chave = `${q.id}:${i}`;
      if (CACA.has(o.type)) {
        const m = mundo.monstroDoObjetivo(o, nivel);
        if (!caca && m && mundo.cacavel(m, nivel, ctx.emGrupo) && !bloqueado(`caca:${m}`) && !ctx.lotado?.(m)) caca = { quest: q.id, monster: m };
        anteriores = false;
        continue;
      }
      if (bloqueado(chave)) { anteriores = false; continue; }
      let acao = null;
      if (o.type === 'talk') {
        const npc = npcMaisPerto(o.npc);
        if (npc) acao = { tipo: 'falar', npc };
      } else if (o.type === 'choice') {
        const npc = anteriores ? npcMaisPerto(o.npc) : null;
        if (npc) acao = { tipo: 'escolha', npc };
      } else if (o.type === 'interact') {
        const obj = o.objects.map((id) => mundo.objetos.get(id)).find((ob) => ob && !feitos.has(`${q.id}:${ob.id}`) && mundo.alcancavel(ob.mapId, mapa, nivel));
        if (obj) acao = { tipo: 'interagir', objeto: obj };
      } else if (o.type === 'enterMap') {
        if (mundo.alcancavel(o.map, mapa, nivel)) acao = { tipo: 'mapa', mapId: o.map };
      } else if (o.type === 'defend' || o.type === 'escort') {
        const id = o.type === 'defend' ? Object.entries(mundo.data.maps).flatMap(([, m]) => m.objects ?? []).find((ob) => ob.kind === 'defense' && ob.defense === o.defense)?.id
          : Object.entries(mundo.data.maps).flatMap(([, m]) => m.objects ?? []).find((ob) => ob.kind === 'escort' && ob.escort === o.escort)?.id;
        const obj = id ? mundo.objetos.get(id) : null;
        if (obj && anteriores) acao = { tipo: o.type === 'defend' ? 'defender' : 'escoltar', objeto: obj };
      } else if (o.type === 'trial') {
        if (anteriores && nivel >= 10) acao = { tipo: 'prova' };
      }
      // level, allocated e equipLevel se cumprem jogando (caça, atributos e compras)
      if (acao) return { acao: { ...acao, quest: q.id, chave }, caca };
      anteriores = false;
    }
  }
  // 3) aceitar o que está ao alcance (até 5 ativas)
  if (ativas.length < 5) {
    const disp = (diario?.available ?? []).filter((q) => !desistidas.has(q.id) && mundo.viavel(q.id, ctx) && !bloqueado(`aceitar:${q.id}`));
    let melhor = null;
    for (const q of disp) {
      const npc = npcMaisPerto(mundo.data.quests[q.id].npc);
      if (!npc) continue;
      const nota = npc.saltos * 10 + (q.side ? 1 : 0) + (q.level ?? 0) * 0.1;
      if (!melhor || nota < melhor.nota) melhor = { nota, acao: { tipo: 'aceitar', quest: q.id, npc } };
    }
    if (melhor) return { acao: melhor.acao, caca };
  }
  return { acao: null, caca };
}
