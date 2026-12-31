// Servidor online da Ilha Final: amigos, quem está online, convite, partida aleatória e repasse entre a sala.
// A conta é a mesma do jogo: o servidor confere o token no Firebase.
const CHAVE = "AIzaSyBSa4aWea8mNjsubYJiG8OdRzo9pF7OCR4"; // chave pública que o jogo já usa
const VAGAS = 4; // gente por sala; o que sobrar vira bot no jogo

export default {
  async fetch(pedido, env) {
    if (pedido.headers.get("Upgrade") !== "websocket") return new Response("Ilha Final online");
    return env.CENTRAL.get(env.CENTRAL.idFromName("unica")).fetch(pedido);
  },
};

export async function conferirToken(token) {
  const r = await fetch("https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + CHAVE, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ idToken: token }),
  });
  if (!r.ok) return null;
  return (await r.json()).users?.[0]?.localId ?? null;
}

const texto = (v, max) => (typeof v === "string" ? v.slice(0, max) : "");
const PECAS = ["camisa", "calcao", "sapato", "cabelo", "pele"];
const visual = (v) => Object.fromEntries(PECAS.map((k) => [k, Number.isInteger(v?.[k]) && v[k] >= 0 && v[k] < 100 ? v[k] : 0]));

export class Central {
  constructor(estado, env, conferir = conferirToken) {
    this.estado = estado;
    this.banco = estado.storage;
    this.conferir = conferir;
  }

  async fetch() {
    const [cliente, servidor] = Object.values(new WebSocketPair());
    this.estado.acceptWebSocket(servidor);
    return new Response(null, { status: 101, webSocket: cliente });
  }

  // ---------- quem está ligado ----------
  dados(ws) { return ws.deserializeAttachment() || {}; }
  guardar(ws, d) { ws.serializeAttachment(d); }
  ligados() { return this.estado.getWebSockets().filter((w) => this.dados(w).id); }
  de(id) { return this.ligados().find((w) => this.dados(w).id === id); }
  daSala(sala) { return sala ? this.ligados().filter((w) => this.dados(w).sala === sala) : []; }
  mandar(ws, m) { try { ws.send(JSON.stringify(m)); } catch {} }

  async social(id) {
    return (await this.banco.get("s:" + id)) || { nick: "", amigos: [], recebidos: [], enviados: [] };
  }

  async enviarSocial(id) {
    const ws = this.de(id);
    if (!ws) return;
    const s = await this.social(id);
    const lista = async (ids) => Promise.all(ids.map(async (o) => ({ id: o, nick: (await this.social(o)).nick, online: !!this.de(o) })));
    this.mandar(ws, { t: "social", amigos: await lista(s.amigos), recebidos: await lista(s.recebidos), enviados: await lista(s.enviados) });
  }

  async avisarAmigos(id) {
    for (const amigo of (await this.social(id)).amigos) await this.enviarSocial(amigo);
  }

  // ---------- sala ----------
  enviarSala(sala) {
    const gente = this.daSala(sala);
    const m = { t: "sala", jogadores: gente.map((w) => ({ id: this.dados(w).id, nick: this.dados(w).nick, v: this.dados(w).v })) };
    for (const w of gente) this.mandar(w, m);
  }

  sairDaSala(ws) {
    const d = this.dados(ws);
    const antiga = d.sala;
    if (!antiga) return;
    this.guardar(ws, { ...d, sala: "", aberta: false });
    this.mandar(ws, { t: "sala", jogadores: [] });
    this.enviarSala(antiga);
  }

  entrarNaSala(ws, sala, aberta) {
    this.sairDaSala(ws);
    this.guardar(ws, { ...this.dados(ws), sala, aberta });
    this.enviarSala(sala);
  }

  async webSocketMessage(ws, bruto) {
    if (typeof bruto !== "string" || bruto.length > 4000) return;
    let m;
    try { m = JSON.parse(bruto); } catch { return; }
    if (!m || typeof m !== "object") return;
    if (m.t === "entrar") return this.entrar(ws, m);
    const eu = this.dados(ws);
    if (!eu.id) return;

    if (m.t === "jogo") { // repasse da partida para o resto da sala
      for (const w of this.daSala(eu.sala)) if (w !== ws) this.mandar(w, { t: "jogo", de: eu.id, d: m.d });
      return;
    }
    if (m.t === "visual") { // trocou de roupa: os outros da sala precisam ver
      this.guardar(ws, { ...eu, v: visual(m.v) });
      if (eu.sala) this.enviarSala(eu.sala);
      return;
    }
    if (m.t === "sair") return this.sairDaSala(ws);
    if (m.t === "procurar") return this.procurar(ws);
    if (m.t === "comecar") { // quem está na sala começa junto; as vagas vazias o jogo enche de bot
      const gente = this.daSala(eu.sala);
      const semente = Math.floor(Math.random() * 1e9);
      for (const w of gente.length ? gente : [ws]) {
        this.guardar(w, { ...this.dados(w), aberta: false });
        this.mandar(w, { t: "comecar", semente, anfitriao: eu.id });
      }
      return;
    }

    const id = texto(m.id, 20);
    if (!id || id === eu.id) return;
    const meu = await this.social(eu.id);
    if (m.t === "adicionar") {
      if (!(await this.banco.get("u:" + id))) return this.mandar(ws, { t: "aviso", texto: "ID não encontrado. Seu amigo precisa abrir o jogo atualizado." });
      if (meu.amigos.includes(id) || meu.enviados.includes(id)) return;
      if (meu.recebidos.includes(id)) return this.responder(eu.id, id, true); // os dois pediram
      const dele = await this.social(id);
      if (dele.recebidos.length >= 30 || meu.enviados.length >= 30) return;
      meu.enviados.push(id);
      dele.recebidos.push(eu.id);
      await this.banco.put({ ["s:" + eu.id]: meu, ["s:" + id]: dele });
    } else if (m.t === "responder") {
      return this.responder(eu.id, id, !!m.ok);
    } else if (m.t === "excluir") {
      const dele = await this.social(id);
      for (const k of ["amigos", "recebidos", "enviados"]) {
        meu[k] = meu[k].filter((x) => x !== id);
        dele[k] = dele[k].filter((x) => x !== eu.id);
      }
      await this.banco.put({ ["s:" + eu.id]: meu, ["s:" + id]: dele });
    } else if (m.t === "convidar") {
      const alvo = this.de(id);
      if (!meu.amigos.includes(id) || !alvo) return this.mandar(ws, { t: "aviso", texto: "Esse amigo não está online." });
      if (!eu.sala) this.entrarNaSala(ws, crypto.randomUUID(), false);
      this.guardar(alvo, { ...this.dados(alvo), convite: this.dados(ws).sala });
      this.mandar(alvo, { t: "convite", id: eu.id, nick: eu.nick });
      return this.mandar(ws, { t: "aviso", texto: "Convite enviado." });
    } else if (m.t === "aceitar") {
      const quem = this.de(id);
      const sala = quem && this.dados(quem).sala;
      if (!sala || sala !== eu.convite || this.daSala(sala).length >= VAGAS)
        return this.mandar(ws, { t: "aviso", texto: "O convite não vale mais." });
      return this.entrarNaSala(ws, sala, false);
    } else return;
    await this.enviarSocial(eu.id);
    await this.enviarSocial(id);
  }

  async responder(eu, id, ok) {
    const meu = await this.social(eu), dele = await this.social(id);
    if (!meu.recebidos.includes(id)) return;
    meu.recebidos = meu.recebidos.filter((x) => x !== id);
    dele.enviados = dele.enviados.filter((x) => x !== eu);
    if (ok) { meu.amigos.push(id); dele.amigos.push(eu); }
    await this.banco.put({ ["s:" + eu]: meu, ["s:" + id]: dele });
    await this.enviarSocial(eu);
    await this.enviarSocial(id);
  }

  // partida aleatória: entra numa sala aberta com vaga, ou abre uma
  procurar(ws) {
    this.sairDaSala(ws);
    const aberta = this.ligados().map((w) => this.dados(w)).find((d) => d.aberta && d.sala && this.daSala(d.sala).length < VAGAS);
    this.entrarNaSala(ws, aberta ? aberta.sala : crypto.randomUUID(), true);
  }

  async entrar(ws, m) {
    const uid = await this.conferir(texto(m.token, 3000));
    const id = texto(m.id, 20);
    if (!uid || !/^\d{6,20}$/.test(id)) return ws.close(4001, "conta");
    const dono = await this.banco.get("u:" + id);
    if (dono && dono !== uid) return ws.close(4001, "conta");
    if (!dono) await this.banco.put("u:" + id, uid);
    const velho = this.de(id);
    if (velho && velho !== ws) { this.sairDaSala(velho); this.guardar(velho, {}); velho.close(4000, "outro aparelho"); }
    const nick = texto(m.nick, 12);
    this.guardar(ws, { id, nick, sala: "", v: visual(m.v) });
    const s = await this.social(id);
    s.nick = nick;
    await this.banco.put("s:" + id, s);
    await this.enviarSocial(id);
    await this.avisarAmigos(id);
  }

  async webSocketClose(ws) {
    const d = this.dados(ws);
    if (!d.id) return;
    this.sairDaSala(ws);
    this.guardar(ws, {});
    await this.avisarAmigos(d.id);
  }

  async webSocketError(ws) { await this.webSocketClose(ws); }
}
