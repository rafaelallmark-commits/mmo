// Povoar o mundo: N jogadores robôs que entram no servidor como jogadores comuns (conta, senha e personagem)
// e jogam sozinhos: caçam monstros do seu nível, usam habilidades e tônicos, recolhem o saque, distribuem
// atributos, aprendem habilidades, renascem quando caem e mudam de mapa conforme sobem de nível.
//
//   node tools/povoar.mjs [--url ws://servidor:7777] [--robos 25] [--senha ...]
//
// Feito para o teste público com cadastro por senha (CINZAS_AUTH=password ou both). No compose do deploy roda
// como o serviço "povoar" (perfil "robos"): docker compose --profile robos up -d povoar. Cada robô se conecta
// direto na zona pela rede interna e se apresenta com um X-Forwarded-For próprio (a zona confia no cabeçalho
// porque só o proxy e esta rede a alcançam), para o limite de conexões por endereço valer por robô.
// Rodar de novo reaproveita as mesmas contas e personagens (o progresso continua).
import WebSocket from 'ws';
import { loadGameData } from '../src/data.js';
import { atributoPrincipal, areasDeCaca, grafoMapas, rota, escolherArea } from './lib/progressao/planos.mjs';

const args = process.argv.slice(2);
const arg = (k, d) => { const i = args.indexOf(`--${k}`); return i >= 0 ? args[i + 1] : d; };
const URL = arg('url', process.env.POVOAR_URL || 'ws://servidor:7777');
const N = Math.max(1, Math.min(60, Number(arg('robos', process.env.POVOAR_ROBOS || 25))));
const SENHA = arg('senha', process.env.POVOAR_SENHA || 'robo-cinzas-2026');

const data = loadGameData();
const areas = areasDeCaca(data);
const grafo = grafoMapas(data);
const CLASSES = Object.keys(data.classes);
const NOMES = ['Aurelio', 'Brisa', 'Caetano', 'Dalva', 'Eitor', 'Fabiola', 'Gaspar', 'Heloisa', 'Iracema', 'Joaquim',
  'Lucinda', 'Matheo', 'Nayara', 'Otavio', 'Petra', 'Quiteria', 'Raimundo', 'Sabrina', 'Tadeu', 'Ursula',
  'Valdemar', 'Wanda', 'Ximena', 'Yago', 'Zuleica', 'Anselmo', 'Benedita', 'Cirilo', 'Damiana', 'Elias',
  'Florinda', 'Gervasio', 'Hilda', 'Inacio', 'Jandira', 'Leopoldo', 'Marcelina', 'Nestor', 'Olimpia', 'Pericles',
  'Rosalia', 'Silvio', 'Teodora', 'Ubirajara', 'Vicencia', 'Wilmar', 'Xavier', 'Yolanda', 'Zacarias', 'Amelia',
  'Bonifacio', 'Clotilde', 'Diogenes', 'Eulalia', 'Fausto', 'Genoveva', 'Horacio', 'Ivone', 'Jeronimo', 'Laurinda'];

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const d2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);

class Robo {
  constructor(i) {
    this.i = i;
    this.nome = NOMES[i % NOMES.length] + (i >= NOMES.length ? String.fromCharCode(97 + Math.floor(i / NOMES.length)) : '');
    this.conta = `robo_${this.nome.toLowerCase()}`;
    this.classe = CLASSES[i % CLASSES.length];
    this.rid = 0;
    this.pend = new Map();
    this.snap = null;
    this.char = null;
    this.mapa = null;
    this.loot = new Map();
    this.proxAcao = 0;
    this.proxHab = 0;
    this.proxPocao = 0;
    this.semAlvoDesde = Date.now();
    this.destino = null;
  }

  pedir(t, payload = {}) {
    return new Promise((resolve) => {
      if (!this.ws || this.ws.readyState !== WebSocket.OPEN) return resolve({ ok: false, reason: 'desconectado' });
      const rid = `${this.i}-${++this.rid}`;
      const timer = setTimeout(() => { this.pend.delete(rid); resolve({ ok: false, reason: 'sem resposta' }); }, 10000);
      this.pend.set(rid, (m) => { clearTimeout(timer); resolve(m); });
      this.ws.send(JSON.stringify({ t, rid, ...payload }));
    });
  }

  aoMensagem(m) {
    if (m.t === 'res') { const p = this.pend.get(m.rid); if (p) { this.pend.delete(m.rid); p(m); } if (m.char) this.char = m.char; return; }
    if (m.t === 'snap') this.snap = m;
    else if (m.t === 'char') this.char = m.char;
    else if (m.t === 'loot') this.loot.set(m.loot.id, m.loot);
    else if (m.t === 'loot_gone' || m.t === 'unloot') this.loot.delete(m.id ?? m.loot);
    else if (m.t === 'zone') {
      this.mapa = m.mapId ?? m.map ?? this.mapa;
      this.snap = m.snapshot ?? this.snap;
      if (m.char) this.char = m.char;
      this.loot = new Map((m.loot ?? []).map((l) => [l.id, l]));
      this.destino = null;
    }
  }

  conectar() {
    return new Promise((resolve, reject) => {
      this.ws = new WebSocket(URL, { headers: { 'x-forwarded-for': `10.88.${Math.floor(this.i / 250)}.${(this.i % 250) + 1}` } });
      this.ws.on('open', resolve);
      this.ws.on('error', reject);
      this.ws.on('message', (b) => { try { this.aoMensagem(JSON.parse(b.toString())); } catch { /* ignora */ } });
      this.fechou = new Promise((r) => this.ws.on('close', r));
    });
  }

  async entrar() {
    await this.conectar();
    await sleep(300);
    await this.pedir('register', { account: this.conta, password: SENHA }); // já existe: segue para o login
    const l = await this.pedir('login', { account: this.conta, password: SENHA });
    if (!l.ok) throw new Error(`login: ${l.reason}`);
    let ch = (l.chars ?? [])[0];
    if (!ch) {
      const c = await this.pedir('create_char', { name: this.nome, classId: this.classe });
      if (!c.ok) throw new Error(`criar personagem: ${c.reason}`);
      ch = c.char;
    }
    const e = await this.pedir('enter', { charId: ch.id });
    if (!e.ok) throw new Error(`entrar: ${e.reason}`);
    if (e.char) this.char = e.char;
    this.mapa = e.mapId ?? e.zone?.mapId ?? this.char?.mapId ?? this.mapa;
    log(`${this.nome} (${this.classe}) entrou no nível ${this.char?.level ?? '?'}`);
  }

  eu() { return this.snap?.ents?.find((e) => e.id === this.char?.eid) ?? null; }

  async cuidarDaFicha() {
    const c = this.char;
    if (!c) return;
    if (c.unspent > 0) {
      const principal = atributoPrincipal(this.classe, data);
      const vit = Math.floor(c.unspent / 3);
      const pts = { [principal]: c.unspent - vit };
      if (vit > 0) pts.vit = (pts.vit ?? 0) + vit;
      await this.pedir('allocate', { points: pts });
    }
    if (c.skillPoints > 0) {
      for (const sid of data.classes[this.classe].skills ?? []) {
        const s = data.skills[sid];
        if (!s || s.unlockLevel > c.level || (c.skills?.[sid] ?? 0) >= (s.maxRank ?? 5)) continue;
        const r = await this.pedir('learn_skill', { skill: sid });
        if (r.ok) break;
      }
    }
  }

  alvo(me) {
    const nivel = this.char?.level ?? 1;
    let melhor = null, dm = Infinity;
    for (const e of this.snap?.ents ?? []) {
      if (e.k !== 'm' || !(e.hp > 0)) continue;
      const def = data.monsters[e.def];
      if (!def || def.rank === 'boss' || (e.lvl ?? 1) > nivel + 1 || (e.lvl ?? 1) < nivel - 6) continue;
      const d = d2(me, e);
      if (d < dm && d < 45) { dm = d; melhor = e; }
    }
    return melhor;
  }

  async rumoAoNivel(me) {
    const nivel = this.char?.level ?? 1;
    const area = escolherArea(areas, grafo, { nivel, mapaAtual: this.mapa });
    if (!area) return this.passear(me);
    if (area.mapId === this.mapa) {
      await this.pedir('move', { x: area.x + (Math.random() - 0.5) * area.radius, z: area.z + (Math.random() - 0.5) * area.radius });
      return;
    }
    const caminho = rota(grafo, this.mapa, area.mapId, nivel);
    const prox = caminho?.[0];
    const portal = (data.maps[this.mapa]?.portals ?? []).find((p) => p.to === prox);
    if (!portal) return this.passear(me);
    if (d2(me, portal) <= (portal.radius ?? 3) + 1) {
      const r = await this.pedir('portal', { portal: portal.id });
      if (r.ok && r.to) this.mapa = r.to;
    } else {
      await this.pedir('move', { x: portal.x, z: portal.z });
    }
  }

  async passear(me) {
    if (!this.destino || d2(me, this.destino) < 2) {
      this.destino = { x: me.x + (Math.random() - 0.5) * 30, z: me.z + (Math.random() - 0.5) * 30 };
      await this.pedir('move', this.destino);
    }
  }

  async passo() {
    const me = this.eu();
    if (!me) return;
    const agora = Date.now();
    if (me.dead || this.char?.dead) { await sleep(4000); await this.pedir('respawn'); return; }
    // tônico de vida abaixo de 40%
    if (me.hp / (me.mhp || 1) < 0.4 && agora > this.proxPocao) {
      const pot = (this.char?.items ?? []).find((it) => it.loc === 'bag' && /^potion_hp/.test(it.defId));
      if (pot) { await this.pedir('use_item', { instance: pot.id }); this.proxPocao = agora + 4000; }
    }
    // saque perto
    for (const l of this.loot.values()) {
      if (d2(me, l) < 12) {
        const r = await this.pedir('pickup', { loot: l.id });
        if (r.ok || r.code !== 'too_far') this.loot.delete(l.id);
        else await this.pedir('move', { x: l.x, z: l.z });
        return;
      }
    }
    const a = this.alvo(me);
    if (a) {
      this.semAlvoDesde = agora;
      if (me.tgt !== a.id) await this.pedir('attack', { target: a.id });
      if (agora > this.proxHab) {
        const habs = Object.entries(this.char?.skills ?? {}).filter(([, r]) => r > 0).map(([id]) => id);
        const sid = habs[Math.floor(Math.random() * habs.length)];
        if (sid) await this.pedir('cast', { skill: sid, target: a.id, x: a.x, z: a.z });
        this.proxHab = agora + 2500 + Math.random() * 2000;
      }
      return;
    }
    if (agora - this.semAlvoDesde > 15000) await this.rumoAoNivel(me);
    else await this.passear(me);
  }

  async viver() {
    for (;;) {
      try {
        await this.entrar();
        let ultimaFicha = 0;
        while (this.ws.readyState === WebSocket.OPEN) {
          if (Date.now() - ultimaFicha > 5000) { await this.cuidarDaFicha(); ultimaFicha = Date.now(); }
          await this.passo();
          await sleep(600 + Math.random() * 300);
        }
      } catch (e) {
        log(`${this.nome}: ${e.message}`);
      }
      try { this.ws?.terminate(); } catch { /* já fechado */ }
      await sleep(10000 + Math.random() * 5000);
    }
  }
}

log(`povoando ${URL} com ${N} robôs`);
for (let i = 0; i < N; i++) {
  new Robo(i).viver();
  await sleep(1500); // entram aos poucos
}
