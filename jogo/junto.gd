# time online: começa junto, mesmo mapa, e cada amigo controla um companheiro
extends "res://vida.gd"

var _da_rede := false
var _semente := 0
var _ids := []        # amigos desta partida
var _nicks := {}
var _rede := {}       # id -> último dado recebido
var _envio := 0.0
var _reviveu := ""    # id do amigo que comprei de volta na loja
var _t_reviveu := 0.0


func _ready() -> void:
	super()
	Online.connect("comecar_time", _comecar_time)
	Online.connect("dados_time", func(de, d):
		if not d.has("voz"):   # a voz é do voz.gd
			_rede[de] = d)


# em time, o JOGAR avisa o servidor, que manda todo mundo começar
func comecar() -> void:
	if not _da_rede and not treino and glad == 0 and foto == "" and Online.ligado() and Online.sala.size() > 1:
		Online.mandar({"t": "comecar"})
		return
	if not _da_rede:
		_ids = []
		_semente = 0
	super()


func _comecar_time(m) -> void:
	if rodando or procurando != 0:
		return
	_semente = int(m.get("semente", 0))
	_ids = []
	_nicks = {}
	_rede = {}
	for j in Online.sala:
		var id := str(j.id)
		if id != Online.meu_id:
			_ids.append(id)
			_nicks[id] = str(j.nick)
	if not perfil.has("social"):
		perfil.social = {"enviados": [], "recebidos": [], "amigos": [], "equipe": 1}
	perfil.social.equipe = maxi(int(perfil.social.equipe), _ids.size() + 1)
	treino = false
	_da_rede = true
	comecar()
	_da_rede = false


# mesma semente nos celulares: mesma ilha, mesmos itens e mesmo avião
func _limpar() -> void:
	super()
	if _semente != 0:
		seed(_semente)
		_semente = 0


func _bot(l: Lutador, delta: float) -> void:
	if not l.has_meta("remoto"):
		super(l, delta)
		return
	var d: Dictionary = _rede.get(l.get_meta("remoto"), {})
	if d.is_empty():
		return
	var p: Array = d.p
	var alvo := Vector3(p[0], p[1], p[2])
	l.pos = alvo if l.pos.distance_to(alvo) > 8.0 else l.pos.lerp(alvo, minf(1.0, delta * 12.0))
	l.giro = lerp_angle(l.giro, float(d.g), minf(1.0, delta * 12.0))
	l.estado = str(d.e)
	l.agacha = bool(d.a)
	l.deitado = bool(d.b)
	l.vida = float(d.h)
	if bool(d.get("c", false)):
		l.set_meta("abatido", true)
	elif l.has_meta("abatido"):
		l.remove_meta("abatido")
	l.no.visible = l.estado != "aviao"


# quem decide o dano do amigo é o celular dele
func ferir(l: Lutador, dano: float, de: Lutador = null) -> void:
	if l.has_meta("remoto"):
		return
	super(l, dano, de)


func _process(delta: float) -> void:
	super(delta)
	if _ids.is_empty() or not rodando or eu == null or lutadores.size() <= _ids.size():
		return
	for i in _ids.size():
		var l: Lutador = lutadores[i + 1]
		if not l.has_meta("remoto"):
			l.set_meta("remoto", _ids[i])
			l.nome = _nicks[_ids[i]]
		var d: Dictionary = _rede.get(_ids[i], {})
		if not d.is_empty() and bool(d.v) != l.vivo:
			if l.vivo:
				_morrer(l, null)
			else:
				l.vivo = true
				l.no.visible = true
	_envio -= delta
	if _envio <= 0.0:
		_envio = 0.1
		Online.mandar({"t": "jogo", "d": {"p": [eu.pos.x, eu.pos.y, eu.pos.z], "g": eu.giro, "e": eu.estado,
			"a": eu.agacha, "b": eu.deitado, "h": eu.vida, "v": eu.vivo, "c": eu.has_meta("abatido"), "r": _reviveu}})
