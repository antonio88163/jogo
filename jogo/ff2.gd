# mira que gruda na zona vermelha, caixa de loot, colete/capacete com nível e tiro novo
extends "res://ff.gd"

const UI = preload("res://ui.gd")

var ui: Node
var baus := []   # {pos, no, coisas}


# vermelha: o centro da tela está no corpo ou um pouco em volta, perto ou longe
func _sob_a_mira() -> Lutador:
	var meio: Vector2 = get_viewport().get_visible_rect().size / 2
	for o in lutadores:
		if o == eu or not o.vivo or o.estado != "chao":
			continue
		var topo: Vector3 = o.pos + Vector3(0, _altura_corpo(o), 0)
		if camera.is_position_behind(topo):
			continue
		var a := camera.unproject_position(topo)
		var b := camera.unproject_position(o.pos)
		var alto := absf(b.y - a.y)
		var lado := maxf(alto * 0.45, 42.0)
		if absf(meio.x - (a.x + b.x) / 2) > lado or meio.y < a.y - 34.0 or meio.y > b.y + 30.0:
			continue
		var v: Vector3 = o.pos + Vector3(0, _altura_corpo(o) * 0.7, 0) - camera.global_position
		var d := v.length()
		if d < 150.0 and ilha.alcance(camera.global_position, v / d, d) >= d - 0.6:
			return o
	return null


# atirando com a mira vermelha, gruda no peito; a cabeça é no dedo
func _alvo_da_mira(_de: Vector3, _dir: Vector3) -> Lutador:
	if travado and travado.vivo:
		return travado
	if capa_t > 0.0 and alvo_capa in lutadores and alvo_capa.vivo:
		return alvo_capa
	return null


func _numero(p: Vector3, v: int, cabeca: bool) -> void:
	super._numero(p, v * 2, cabeca)


func _clarao(p: Vector3) -> void:
	if not mirando:
		super._clarao(p)


# uma bala que voa até o ponto
func _rastro(de: Vector3, ate: Vector3) -> void:
	var d := de.distance_to(ate)
	if d < 2.0:
		return
	var bala := Node3D.new()
	add_child(bala)
	M.cubo(bala, Vector3(0.05, 0.05, 0.3), Vector3.ZERO, Color("ffd36b"), true)
	M.cubo(bala, Vector3(0.02, 0.02, 1.2), Vector3(0, 0, 0.7), Color("fff4cf"), true)
	var dir := (ate - de) / d
	bala.look_at_from_position(de + dir, ate, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var tw := create_tween()
	tw.tween_property(bala, "position", ate, d / 180.0)
	tw.tween_callback(bala.queue_free)


func _pegar(l: Lutador, i: Dictionary, trocar := false) -> bool:
	var t: String = i.tipo
	if t != "colete" and t != "capacete":
		return super._pegar(l, i, trocar)
	var nv: int = l.get_meta(t, 0)
	var cheio: bool = l.colete >= 70.0 if t == "colete" else l.capacete >= 40.0
	if nv >= 3 and cheio:
		return false
	l.set_meta(t, mini(nv + 1, 3))
	if t == "colete":
		l.colete = 100.0
	else:
		l.capacete = 60.0
	B.parte(l.no, t).visible = true
	_tirar_item(i)
	return true


func ferir(l: Lutador, dano: float, de: Lutador = null) -> void:
	if de and l.colete > 0.0:
		dano *= 1.0 - 0.08 * (int(l.get_meta("colete", 1)) - 1)
	super.ferir(l, dano, de)


# tudo que o morto tinha vai para dentro da caixa
func _morrer(l: Lutador, de: Lutador) -> void:
	if treino:
		super._morrer(l, de)
		return
	var antes := itens.size()
	var filhos := get_child_count()
	super._morrer(l, de)
	if get_child_count() > filhos:
		get_child(filhos).queue_free()
	var coisas := []
	while itens.size() > antes:
		var i: Dictionary = itens.pop_back()
		coisas.append({"tipo": i.tipo, "balas": i.balas})
		i.no.queue_free()
	var c := Node3D.new()
	add_child(c)
	c.position = l.pos
	M.cubo(c, Vector3(1.0, 0.42, 0.62), Vector3(0, 0.21, 0), Color("3d4a2c"))
	M.cubo(c, Vector3(1.06, 0.16, 0.68), Vector3(0, 0.5, 0), Color("4f5f38"))
	M.cubo(c, Vector3(1.08, 0.04, 0.7), Vector3(0, 0.42, 0), Color("e0b040"), true)
	for x in [-0.36, 0.36]:
		M.cubo(c, Vector3(0.09, 0.6, 0.72), Vector3(x, 0.3, 0), Color("1f241a"))
	M.cubo(c, Vector3(0.18, 0.2, 0.05), Vector3(0, 0.4, 0.34), Color("ffd23f"), true)
	baus.append({"pos": l.pos, "no": c, "coisas": coisas})


func _limpar() -> void:
	for b in baus:
		b.no.queue_free()
	baus.clear()
	super._limpar()


# o que dá para pegar agora (caixas e chão)
func loot_perto() -> Array:
	var r := []
	if eu == null or not eu.vivo or eu.estado != "chao":
		return r
	for b in baus:
		if eu.pos.distance_to(b.pos) < 2.4:
			for x in b.coisas:
				r.append({"tipo": x.tipo, "balas": x.balas, "bau": b, "coisa": x})
	for i in itens:
		if eu.pos.distance_to(i.pos) < 2.4:
			r.append({"tipo": i.tipo, "balas": i.balas, "item": i})
	return r


func pegar_loot(x: Dictionary) -> void:
	if x.has("bau"):
		_soltar_item(x.tipo, eu.pos, x.balas)
		var i: Dictionary = itens.back()
		if not _pegar(eu, i, true):
			_tirar_item(i)
			return
		x.bau.coisas.erase(x.coisa)
		if x.bau.coisas.is_empty():
			x.bau.no.queue_free()
			baus.erase(x.bau)
	elif not (x.item in itens) or not _pegar(eu, x.item, true):
		return
	tocar_som("pegar")


func _arrumar_hud() -> void:
	var h: Dictionary = perfil.hud
	if perfil.has("hud_v6") and not h.is_empty() and not (h.has("fogo") and int(h["fogo"][2]) == 164):
		return
	perfil["hud_v6"] = true
	var d: Dictionary = NOVO.duplicate(true)
	d["arma0"] = [0.735, 0.255, 148, 1.0]
	d["arma1"] = [0.830, 0.255, 148, 1.0]
	d["arma2"] = [0.925, 0.255, 148, 1.0]
	d["pular"] = [0.949, 0.70, 74, 0.95]
	d["vida"] = [0.39, 0.955, 300, 1.0]
	perfil.hud = d
	salvar_perfil()
	hud.aplicar_layout()


func _process(delta: float) -> void:
	super._process(delta)
	if ui == null and visual != null:
		ui = UI.new()
		add_child(ui)
		ui.instalar(self)
