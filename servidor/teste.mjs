// teste sem internet: node servidor/teste.mjs
import assert from "node:assert";
import { Central } from "./worker.js";
const mapa = new Map(), ws = [];
const estado = {
  storage: {
    get: async (k) => structuredClone(mapa.get(k)),
    put: async (k, v) => { for (const [a, b] of typeof k === "string" ? [[k, v]] : Object.entries(k)) mapa.set(a, structuredClone(b)); },
  },
  getWebSockets: () => ws.filter((w) => !w.fechado),
};
const c = new Central(estado, {}, async (t) => t || null);
const novo = () => {
  const w = { caixa: [], a: null, send(s) { this.caixa.push(JSON.parse(s)); }, close() { this.fechado = true; },
    serializeAttachment(d) { this.a = structuredClone(d); }, deserializeAttachment() { return this.a; },
    ultimo(t) { return this.caixa.filter((m) => m.t === t).at(-1); } };
  ws.push(w);
  return w;
};
const diz = (w, m) => c.webSocketMessage(w, JSON.stringify(m));
const a = novo(), b = novo();
await diz(a, { t: "entrar", token: "ua", id: "111111", nick: "antonio" });
await diz(b, { t: "entrar", token: "ub", id: "222222", nick: "amigo" });
await diz(a, { t: "adicionar", id: "222222" });
assert.equal(b.ultimo("social").recebidos[0].nick, "antonio");
await diz(b, { t: "responder", id: "111111", ok: true });
assert.equal(a.ultimo("social").amigos[0].online, true);
await diz(a, { t: "convidar", id: "222222" });
assert.equal(b.ultimo("convite").nick, "antonio");
await diz(b, { t: "aceitar", id: "111111" });
assert.equal(a.ultimo("sala").jogadores.length, 2);
await diz(b, { t: "visual", v: { camisa: 3, pele: 2, sapato: "x" } });
assert.deepEqual(a.ultimo("sala").jogadores.find((j) => j.id === "222222").v, { camisa: 3, calcao: 0, sapato: 0, cabelo: 0, pele: 2 });
await diz(a, { t: "jogo", d: [1, 2] });
assert.deepEqual(b.ultimo("jogo").d, [1, 2]);
await diz(a, { t: "comecar" });
assert.equal(a.ultimo("comecar").semente, b.ultimo("comecar").semente);
await diz(a, { t: "sair" }); await diz(b, { t: "sair" });
await diz(a, { t: "procurar" }); await diz(b, { t: "procurar" });
assert.equal(b.ultimo("sala").jogadores.length, 2);
b.fechado = true; await c.webSocketClose(b);
assert.equal(a.ultimo("social").amigos[0].online, false);
const x = novo();
await diz(x, { t: "entrar", token: "outro", id: "111111", nick: "x" });
assert.equal(x.fechado, true);
console.log("tudo certo");
