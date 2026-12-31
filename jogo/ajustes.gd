# tiro atravessa amigo, skin do lobby, animação de salvar e posição dos avisos
extends "res://abatido.gd"


# a bala passa pelo companheiro: sem dano e sem número
func _atirar(l: Lutador, de: Vector3, dir: Vector3, mira_arma: float) -> void:
	var fora := []
	if _aliado(l):
		for o in lutadores:
			if o != l and _aliado(o):
				fora.append([o, o.estado])
				o.estado = "aviao"
	super(l, de, dir, mira_arma)
	for par in fora:
		if par[0].estado == "aviao":
			par[0].estado = par[1]


# na área de espera não aparece dano
func _numero(p: Vector3, v: int, cabeca: bool) -> void:
	if not em_espera:
		super(p, v, cabeca)


# salvando um amigo usa a mesma animação do kit
func _animar(l: Lutador, delta: float) -> void:
	if l != eu or salvando == null:
		super(l, delta)
		return
	var antes := curando
	curando = 1.0
	super(l, delta)
	curando = antes


# o amigo entra na partida com a mesma roupa do lobby
func _vestir_amigo(l: Lutador) -> void:
	for j in Online.sala:
		if str(j.id) != str(l.get_meta("remoto")) or not j.get("v") is Dictionary:
			continue
		var p: Node3D = B.pessoa(visual_meu())
		add_child(p)
		Novidades._vestir(p)
		Telas.prova = j.v
		Telas._pintar(self, p, 0, 0, 0)
		Telas.prova = {}
		p.transform = l.no.transform
		p.visible = l.no.visible
		if l.paraq:
			l.paraq.reparent(p, false)
		l.no.queue_free()
		l.no = p
		_marcar(l)
		_empunhar(l)
		B.parte(p, "colete").visible = l.colete > 0.0
		B.parte(p, "capacete").visible = l.capacete > 0.0
		B.parte(p, "mochila").visible = l.mochila > 0
		l.set_meta("vestido", true)


func _process(delta: float) -> void:
	super(delta)
	if rodando:
		for l in lutadores:
			if l.has_meta("remoto") and not l.has_meta("vestido"):
				_vestir_amigo(l)
	# setas de trocar quem assiste só com time de 3 ou 4
	if caido and is_instance_valid(painel_caido):
		for c in painel_caido.get_children():
			if c is Button:
				c.visible = _time().size() >= 3
	# quem matou quem sai de cima do time
	hud.feed.position = Vector2(get_viewport().get_visible_rect().size.x * 0.3, 66)
	if painel:
		painel.position = Vector2(14, 292)
