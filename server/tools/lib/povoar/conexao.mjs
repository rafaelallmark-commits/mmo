// Conexão de um robô jogador: o mesmo protocolo JSON do cliente Godot, por WebSocket de verdade.
// pedir() devolve uma promessa com a resposta ('res' com o mesmo rid) e respeita um limite de comandos
// próprio, bem abaixo do limite do servidor (balde de fichas por conexão), para nunca chegar perto do
// "comandos demais". Os snapshots por diferença (login com { delta: true }) são mesclados como no cliente
// (server/test/helpers/client.js, mergeSnap); o resto das mensagens vai para aoEvento/aoCombate.
import WebSocket from 'ws';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export class Conexao {
  // ip: o X-Forwarded-For deste robô (a zona confia no cabeçalho dentro da rede do compose)
  constructor({ url, ip, rotulo, porSegundo = 6, rajada = 12, prazoMs = 10_000 }) {
    this.url = url;
    this.ip = ip;
    this.rotulo = rotulo;
    this.porSegundo = porSegundo;
    this.rajada = rajada;
    this.prazoMs = prazoMs;
    this.rid = 0;
    this.pendentes = new Map();
    this.ents = new Map();
    this.snapAgora = 0;
    this.fichas = rajada;
    this.fichasEm = performance.now();
    this.fila = Promise.resolve();
    this.aoEvento = null;
    this.aoCombate = null;
    this.ws = null;
  }

  get aberta() { return !!this.ws && this.ws.readyState === WebSocket.OPEN; }

  abrir() {
    return new Promise((resolve, reject) => {
      const ws = new WebSocket(this.url, { headers: { 'x-forwarded-for': this.ip }, handshakeTimeout: 15_000 });
      this.ws = ws;
      let aberto = false;
      ws.on('open', () => { aberto = true; resolve(); });
      ws.on('error', (e) => { if (!aberto) reject(e); });
      ws.on('message', (b) => {
        let m;
        try { m = JSON.parse(b.toString()); } catch { return; }
        try { this.receber(m); } catch { /* uma mensagem estranha nunca derruba o robô */ }
      });
      this.fechou = new Promise((r) => ws.on('close', () => {
        for (const p of this.pendentes.values()) p({ ok: false, code: 'desconectado', reason: 'Conexão fechada.' });
        this.pendentes.clear();
        r();
      }));
    });
  }

  fechar() { try { this.ws?.terminate(); } catch { /* já fechada */ } }

  // espera uma ficha do balde (porSegundo por segundo, até rajada guardadas); os pedidos saem em ordem
  async ficha() {
    for (;;) {
      const agora = performance.now();
      this.fichas = Math.min(this.rajada, this.fichas + ((agora - this.fichasEm) / 1000) * this.porSegundo);
      this.fichasEm = agora;
      if (this.fichas >= 1) { this.fichas -= 1; return; }
      await sleep(Math.ceil(((1 - this.fichas) / this.porSegundo) * 1000) + 5);
    }
  }

  pedir(t, payload = {}) {
    const vez = this.fila.then(() => this.ficha());
    this.fila = vez.catch(() => {});
    return vez.then(() => new Promise((resolve) => {
      if (!this.aberta) return resolve({ ok: false, code: 'desconectado', reason: 'Sem conexão.' });
      const rid = `${this.rotulo}-${++this.rid}`;
      const timer = setTimeout(() => { this.pendentes.delete(rid); resolve({ ok: false, code: 'sem_resposta', reason: `Sem resposta para ${t}.` }); }, this.prazoMs);
      this.pendentes.set(rid, (m) => { clearTimeout(timer); resolve(m); });
      try { this.ws.send(JSON.stringify({ t, rid, ...payload })); } catch { clearTimeout(timer); this.pendentes.delete(rid); resolve({ ok: false, code: 'desconectado', reason: 'Sem conexão.' }); }
    }));
  }

  receber(m) {
    if (m.t === 'snap') return m.d ? this.mesclar(m) : this.visaoCompleta(m);
    if (m.t === 'hit' || m.t === 'heal') { this.aoCombate?.(m); return; }
    if (m.t === 'res') {
      if (m.snapshot) this.visaoCompleta(m.snapshot); // resposta do 'enter'
      const p = this.pendentes.get(m.rid);
      if (p) { this.pendentes.delete(m.rid); p(m); }
      return;
    }
    if (m.t === 'zone' && m.snapshot) this.visaoCompleta(m.snapshot);
    this.aoEvento?.(m);
  }

  visaoCompleta(snap) {
    this.ents = new Map((snap.ents ?? []).map((e) => [e.id, e]));
    this.snapAgora = snap.now;
  }

  // mesma reconstrução do cliente Godot (server/test/helpers/client.js, mergeSnap)
  mesclar(m) {
    if (m.full) this.ents = new Map();
    const atualizados = new Set();
    for (const d of m.ents ?? []) {
      const e = { ...(this.ents.get(d.id) ?? {}), ...d };
      if ('x' in d) { e._px = d.x; e._pz = d.z; e._pt = m.now; }
      this.ents.set(d.id, e);
      atualizados.add(d.id);
    }
    for (const id of m.gone ?? []) this.ents.delete(id);
    for (const e of this.ents.values()) {
      if (!atualizados.has(e.id) && (e.vx || e.vz) && e._pt != null) {
        const dts = (m.now - e._pt) / 1000;
        e.x = e._px + e.vx * dts; e.z = e._pz + e.vz * dts;
      }
    }
    this.snapAgora = m.now;
  }
}
