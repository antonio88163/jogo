# capa manual, área de espera, caixa de loot e layout da HUD
extends "res://extras.gd"

const NOVO := {
	"mapa": [0.065, 0.17, 190, 1.0], "vida": [0.50, 0.955, 320, 1.0],
	"arma0": [0.775, 0.17, 124, 0.95], "arma1": [0.855, 0.17, 124, 0.95], "arma2": [0.935, 0.17, 124, 0.95],
	"gelo": [0.153, 0.36, 82, 0.95], "mochila": [0.155, 0.50, 76, 0.95], "correr": [0.07, 0.65, 134, 0.9],
	"joy": [0.155, 0.83, 170, 0.75], "kit": [0.277, 0.74, 94, 0.95], "fogo2": [-1.0, -1.0, 40, 0.0],
	"fogo": [0.838, 0.69, 140, 1.0], "pular": [0.949, 0.70, 94, 0.95], "agachar": [0.842, 0.90, 94, 0.95],
	"deitar": [0.937, 0.90, 96, 0.95], "recarga": [0.745, 0.83, 72, 0.95], "mira": [0.645, 0.11, 90, 0.9],
}

var na_mira := false
var alvo_capa: Lutador
var capa_t := 0.0
var esperando := 0.0


# sem grude: a câmera só mexe com o dedo
func _alvo_da_mira(_de: Vector3, _dir: Vector3) -> Lutador:
	return null


func _sob_a_mira() -> Lutador:
	var dir := -camera.global_basis.z
	var de := camera.global_position + dir * camera.global_position.distance_to(eu.pos + Vector3(0, 1.5, 0))
	for o in lutadores:
		if o != eu and o.vivo and o.estado == "chao":
			var d := _acerta(de, dir, o)
			if d >= 0.0 and d < ilha.alcance(de, dir, d + 0.5):
				return o
	return null


# capa: com a mira vermelha, puxar o dedo para cima sobe até a cabeça e não passa
func olhar(rel: Vector2) -> void:
	if hud.atirando and capa_t > 0.0 and rel.y < 0.0 and alvo_capa in lutadores and alvo_capa.vivo:
		var v: Vector3 = alvo_capa.pos + Vector3(0, _altura_corpo(alvo_capa) * 0.9, 0) - camera.global_position
		var teto: float = maxf(cam_alto, atan2(v.y, Vector2(v.x, v.z).length()))
		super.olhar(Vector2(rel.x, rel.y * 1.25))
		cam_alto = minf(cam_alto, teto)
	else:
		super.olhar(rel)


func comecar() -> void:
	esperando = 0.0
	if treino or foto != "":
		super.comecar()
		return
	treino = true
	super.comecar()
	esperando = 12.0


func lobby() -> void:
	if esperando > 0.0:
		esperando = 0.0
		treino = false
	super.lobby()


# quem morre deixa uma caixa com o loot
func _morrer(l: Lutador, de: Lutador) -> void:
	if not treino:
		var caixa := Node3D.new()
		add_child(caixa)
		caixa.position = l.pos
		M.cubo(caixa, Vector3(0.9, 0.45, 0.6), Vector3(0, 0.22, 0), Color("6b4a22"))
		M.cubo(caixa, Vector3(0.94, 0.08, 0.64), Vector3(0, 0.47, 0), Color("ffc23d"), true)
		M.cubo(caixa, Vector3(0.06, 2.2, 0.06), Vector3(0, 1.6, 0), Color("ffd966"), true)
		get_tree().create_timer(25.0).timeout.connect(caixa.queue_free)
		_soltar_item("municao", l.pos + Vector3(-1.0, 0.05, -0.6))
		if l.colete > 0.0:
			_soltar_item("colete", l.pos + Vector3(1.0, 0.05, -0.6))
		if l.capacete > 0.0:
			_soltar_item("capacete", l.pos + Vector3(0, 0.05, -1.1))
	super._morrer(l, de)


func _arrumar_hud() -> void:
	var h: Dictionary = perfil.hud
	if perfil.has("hud_v5") and not h.is_empty() and not (h.has("fogo") and int(h["fogo"][2]) == 164):
		return
	perfil["hud_v5"] = true
	perfil.hud = NOVO.duplicate(true)
	salvar_perfil()
	hud.aplicar_layout()


func _process(delta: float) -> void:
	super._process(delta)
	if hud == null or placar == null:
		return
	placar.visible = false
	hud.rotulo_zona.position = Vector2(24, 244)
	hud.feed.position = Vector2(24, 272)
	capa_t -= delta
	na_mira = false
	if rodando and eu != null and eu.estado == "chao" and eu.atual >= 0:
		var o := _sob_a_mira()
		if o:
			na_mira = true
			alvo_capa = o
			capa_t = 0.35
	if esperando > 0.0 and rodando:
		esperando -= delta
		hud.avisar("ÁREA DE ESPERA  •  partida em %d" % maxi(1, ceili(esperando)))
		if esperando <= 0.0:
			treino = false
			super.comecar()
