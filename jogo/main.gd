# Ilha Final: battle royale contra bots
extends Node3D

const M = preload("res://modelos.gd")
const Ilha = preload("res://ilha.gd")
const HUD = preload("res://hud.gd")
const Versao = preload("res://versao.gd")

const REPO := "https://github.com/antonio88163/jogo/"
const MARCA := "user://abrindo"
const PERFIL := "user://perfil.json"
const TOTAL := 24
# dano, tempo entre tiros, pente, recarga, alcance, espalhamento, chumbos, automática
const ARMAS := {
	"pistola": {"nome": "Pistola", "dano": 18.0, "cad": 0.32, "pente": 12, "rec": 1.3, "alc": 60.0, "esp": 0.018, "n": 1, "auto": false},
	"smg": {"nome": "Metralhadora", "dano": 13.0, "cad": 0.085, "pente": 30, "rec": 1.8, "alc": 55.0, "esp": 0.035, "n": 1, "auto": true},
	"rifle": {"nome": "Fuzil", "dano": 22.0, "cad": 0.13, "pente": 30, "rec": 2.1, "alc": 110.0, "esp": 0.018, "n": 1, "auto": true},
	"escopeta": {"nome": "Escopeta", "dano": 13.0, "cad": 0.85, "pente": 5, "rec": 2.6, "alc": 26.0, "esp": 0.07, "n": 7, "auto": false},
	"sniper": {"nome": "Sniper", "dano": 80.0, "cad": 1.4, "pente": 5, "rec": 2.8, "alc": 200.0, "esp": 0.002, "n": 1, "auto": false},
}
const NOMES := ["Zeca", "Bira", "Tonho", "Dudu", "Nanda", "Juca", "Lia", "Kadu", "Mel", "Rato", "Faísca", "Duda", "Gringo",
	"Pipoca", "Jade", "Neto", "Carol", "Biel", "Sushi", "Trovão", "Lobo", "Vivi", "Cadu", "Pantera", "Magrão"]
const VISUAIS := [["d8452e", "2a3550", "c98d68"], ["2f7fd1", "22262e", "8d5a3b"], ["2fa35a", "4a3b2a", "e2b08c"], ["e0a526", "303038", "6e4630"], ["8b46c9", "20242c", "c98d68"]]
# espera, tempo fechando, raio novo, dano por segundo
const FASES := [[50.0, 35.0, 110.0, 2.0], [30.0, 28.0, 60.0, 4.0], [22.0, 22.0, 28.0, 7.0], [18.0, 18.0, 8.0, 11.0], [12.0, 14.0, 0.5, 18.0]]

class Lutador:
	var no: Node3D
	var nome := ""
	var pos := Vector3.ZERO
	var giro := 0.0
	var vy := 0.0
	var vida := 100.0
	var colete := 0.0
	var vivo := true
	var estado := "aviao"     # aviao, queda, paraquedas, chao
	var armas := ["", ""]
	var balas := [0, 0]
	var reserva := [0, 0]
	var atual := 0
	var kits := 0
	var espera := 0.0
	var recarga := 0.0
	var passo := 0.0
	var andou := 0.0
	var mira_arma: Node3D
	var paraq: Node3D
	# só dos bots
	var destino := Vector3.ZERO
	var alvo: Lutador
	var pensar := 0.0
	var reacao := 0.0
	var salta_em := 0.0
	var desvio := 0.0
	var lado := 1.0

var ilha: Node3D
var hud
var camera: Camera3D
var sol: DirectionalLight3D
var eu: Lutador
var lutadores: Array[Lutador] = []
var itens := []                 # {tipo, pos, no, balas}
var aviao: Node3D
var aviao_de := Vector3.ZERO
var aviao_ate := Vector3.ZERO
var aviao_t := 0.0
var anel: MeshInstance3D
var centro := Vector2.ZERO
var raio := 260.0
var centro_novo := Vector2.ZERO
var raio_novo := 110.0
var centro_velho := Vector2.ZERO
var raio_velho := 260.0
var fase := 0
var fase_t := 0.0
var fechando := false
var rodando := false
var mortes := 0
var cam_giro := 0.0
var cam_alto := -0.15
var mirando := false
var agachado := false
var curando := 0.0
var perto := {}                 # arma no chão ao alcance
var palco: Node3D
var boneco_lobby: Node3D
var perfil := {"visual": 0, "partidas": 0, "vitorias": 0, "abates": 0, "dificuldade": 1}
var sons := {}
var tocadores: Array[AudioStreamPlayer] = []
var link_novo := ""
var foto := ""


func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foto="):
			foto = a.trim_prefix("--foto=")
	var seguro := FileAccess.file_exists(MARCA)
	FileAccess.open(MARCA, FileAccess.WRITE)
	var lido = JSON.parse_string(FileAccess.get_file_as_string(PERFIL)) if FileAccess.file_exists(PERFIL) else null
	if lido is Dictionary:
		perfil.merge(lido, true)
	for n in ["t_pistola", "t_smg", "t_rifle", "t_escopeta", "t_sniper", "recarga", "vitoria", "passo", "ai", "pegar", "golpe", "comer", "pulo"]:
		sons[n] = load("res://sons/%s.wav" % n)
	for i in 10:
		var t := AudioStreamPlayer.new()
		add_child(t)
		tocadores.append(t)
	_ceu()
	ilha = Ilha.new()
	add_child(ilha)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 600.0
	add_child(camera)
	var cil := CylinderMesh.new()
	cil.top_radius = 1.0
	cil.bottom_radius = 1.0
	cil.height = 1.0
	cil.cap_top = false
	cil.cap_bottom = false
	cil.radial_segments = 48
	anel = MeshInstance3D.new()
	anel.mesh = cil
	var am := StandardMaterial3D.new()
	am.albedo_color = Color(0.2, 0.55, 1.0, 0.28)
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	anel.material_override = am
	add_child(anel)
	_palco()
	hud = HUD.new()
	hud.jogo = self
	add_child(hud)
	hud.montar()
	ilha.criar(randi() % 100000)
	lobby()
	if seguro:
		sol.shadow_enabled = false
	_abriu()
	_procurar_atualizacao()
	if foto != "":
		_fotografar()


func _abriu() -> void:
	await get_tree().create_timer(6.0).timeout
	DirAccess.remove_absolute(MARCA)
	# aparelho fraco: tira a sombra
	while is_inside_tree():
		var q := Engine.get_frames_drawn()
		var t := Time.get_ticks_msec()
		await get_tree().create_timer(6.0).timeout
		var fps := (Engine.get_frames_drawn() - q) * 1000.0 / maxf(1.0, Time.get_ticks_msec() - t)
		if fps < 26.0 and foto == "":
			sol.shadow_enabled = false


func _ceu() -> void:
	var w := WorldEnvironment.new()
	var e := Environment.new()
	var s := Sky.new()
	var m := ProceduralSkyMaterial.new()
	m.sky_top_color = Color("3f7ed6")
	m.sky_horizon_color = Color("bcdcf5")
	m.ground_horizon_color = Color("bcdcf5")
	m.ground_bottom_color = Color("2a5a7a")
	s.sky_material = m
	e.background_mode = Environment.BG_SKY
	e.sky = s
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("a9bfd8")
	e.ambient_light_energy = 0.4
	e.fog_enabled = true
	e.fog_light_color = Color("bcd6ee")
	e.fog_density = 0.0015
	e.fog_sky_affect = 0.0
	w.environment = e
	add_child(w)
	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48, 35, 0)
	sol.light_color = Color("fff0d8")
	sol.light_energy = 0.85
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 40.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sol)


func tocar_som(n: String, volume := 0.0) -> void:
	for t in tocadores:
		if not t.playing:
			t.stream = sons[n]
			t.volume_db = volume
			t.pitch_scale = randf_range(0.95, 1.05)
			t.play()
			return


func salvar_perfil() -> void:
	var f := FileAccess.open(PERFIL, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(perfil))


# ---------- lobby ----------

func _palco() -> void:
	palco = Node3D.new()
	palco.position = Vector3(0, 200, 0)
	add_child(palco)
	for c in [[3.2, -0.3, "252c3c", false], [2.6, -0.12, "e8902a", true], [2.4, -0.08, "333c52", false]]:
		var m := CylinderMesh.new()
		m.top_radius = c[0]
		m.bottom_radius = c[0]
		m.height = 0.3 if c[1] == -0.3 else 0.12
		M._no(palco, m, Vector3(0, c[1], 0), Color(c[2]), c[3])
	for i in 7:
		var x := (i - 3) * 2.6
		M.cubo(palco, Vector3(1.6, 3.0 + (i * 7) % 4, 1.0), Vector3(x, 0.5, -9), Color("1d2535"))
		M.cubo(palco, Vector3(1.2, 0.12, 0.1), Vector3(x, 1.6 + (i * 7) % 4 * 0.5, -8.4), Color("3aa0ff"), true)
	M.cubo(palco, Vector3(40, 0.2, 30), Vector3(0, -0.55, -4), Color("151b28"))


func _vestir() -> void:
	if boneco_lobby:
		boneco_lobby.queue_free()
	var v: Array = VISUAIS[int(perfil.visual)]
	boneco_lobby = M.pessoa(Color(v[0]), Color(v[1]), Color(v[2]))
	palco.add_child(boneco_lobby)
	var a := M.arma("rifle")
	a.position = Vector3(0, 0, 0)
	boneco_lobby.get_node("corpo/mao").add_child(a)
	a.rotation_degrees = Vector3(0, 60, 0)
	for i in [0, 2]:
		boneco_lobby.get_node("corpo/braco%d" % i).rotation_degrees = Vector3(65, 25 if i == 2 else -40, 0)


func lobby() -> void:
	rodando = false
	_limpar()
	palco.visible = true
	_vestir()
	camera.fov = 45.0
	camera.position = palco.position + Vector3(-1.1, 1.6, 5.2)
	camera.look_at(palco.position + Vector3(-1.1, 1.05, 0))
	hud.mostrar_lobby()


func trocar_visual() -> void:
	perfil.visual = (int(perfil.visual) + 1) % VISUAIS.size()
	_vestir()
	salvar_perfil()


func trocar_dificuldade() -> void:
	perfil.dificuldade = (int(perfil.dificuldade) + 1) % 3
	salvar_perfil()
	hud.mostrar_lobby()


# ---------- partida ----------

func _limpar() -> void:
	for l in lutadores:
		l.no.queue_free()
	lutadores.clear()
	for i in itens:
		i.no.queue_free()
	itens.clear()
	if aviao:
		aviao.queue_free()
		aviao = null
	anel.visible = false
	eu = null
	perto = {}


func comecar() -> void:
	_limpar()
	ilha.criar(randi() % 100000)
	palco.visible = false
	for p in ilha.lugares_loot:
		var r := randf()
		var tipo: String = ["pistola", "smg", "rifle", "escopeta", "sniper"][[0, 0, 1, 1, 2, 2, 2, 3, 3, 4].pick_random()]
		if r > 0.55:
			tipo = ["municao", "kit", "colete", "municao", "kit"].pick_random()
		_soltar_item(tipo, p)
	var ang := randf() * TAU
	aviao_de = Vector3(cos(ang), 0, sin(ang)) * 190.0 + Vector3(0, 95, 0)
	aviao_ate = Vector3(-aviao_de.x, 95, -aviao_de.z)
	aviao_t = 0.0
	aviao = M.aviao()
	add_child(aviao)
	aviao.position = aviao_de
	aviao.look_at(aviao_ate)
	var nomes := NOMES.duplicate()
	nomes.shuffle()
	for i in TOTAL:
		var l := Lutador.new()
		var v: Array = VISUAIS[int(perfil.visual)] if i == 0 else VISUAIS.pick_random()
		l.no = M.pessoa(Color(v[0]), Color(v[1]), Color(v[2]))
		add_child(l.no)
		l.no.visible = false
		l.nome = "Você" if i == 0 else nomes[i - 1]
		l.salta_em = randf_range(0.12, 0.85)
		lutadores.append(l)
	eu = lutadores[0]
	centro = Vector2.ZERO
	raio = 260.0
	fase = 0
	fase_t = FASES[0][0]
	fechando = false
	_sortear_zona()
	mortes = 0
	mirando = false
	agachado = false
	curando = 0.0
	cam_giro = atan2(-(aviao_ate.x - aviao_de.x), -(aviao_ate.z - aviao_de.z))
	cam_alto = -0.45
	camera.fov = 70.0
	rodando = true
	hud.mostrar_jogo()
	hud.avisar("Toca em SALTAR para pular do avião")


func _sortear_zona() -> void:
	centro_velho = centro
	raio_velho = raio
	raio_novo = FASES[fase][2]
	var folga := maxf(0.0, minf(raio, 150.0) - raio_novo)
	centro_novo = centro + Vector2.from_angle(randf() * TAU) * randf() * folga * 0.8


func vivos() -> int:
	var n := 0
	for l in lutadores:
		if l.vivo:
			n += 1
	return n


func saltar(l: Lutador) -> void:
	if l.estado != "aviao":
		return
	l.estado = "queda"
	l.pos = aviao.position + Vector3(0, -3, 0) if aviao else Vector3(0, 92, 0)
	l.no.visible = true
	l.vy = -6.0
	if l != eu:
		var v: Array = Ilha.VILAS.pick_random()
		var p: Vector2 = v[0] + Vector2(randf_range(-28, 28), randf_range(-28, 28))
		if randf() < 0.3:
			p = Vector2(l.pos.x, l.pos.z) + Vector2(randf_range(-45, 45), randf_range(-45, 45))
		l.destino = Vector3(p.x, 0, p.y)


func _soltar_item(tipo: String, p: Vector3, balas := -1) -> void:
	var no := M.item(tipo)
	add_child(no)
	no.position = p
	if balas < 0 and ARMAS.has(tipo):
		balas = ARMAS[tipo].pente
	itens.append({"tipo": tipo, "pos": p, "no": no, "balas": balas})


func _tirar_item(i: Dictionary) -> void:
	i.no.queue_free()
	itens.erase(i)


# pega o que estiver no chão; arma só troca se o jogador mandar
func _pegar(l: Lutador, i: Dictionary, trocar := false) -> bool:
	var t: String = i.tipo
	if ARMAS.has(t):
		var vaga := l.armas.find("")
		for k in 2:
			if l.armas[k] == t:
				l.reserva[k] += i.balas + ARMAS[t].pente
				_tirar_item(i)
				return true
		if vaga < 0:
			if not trocar:
				return false
			vaga = l.atual
			_soltar_item(l.armas[vaga], l.pos + Vector3(0.6, 0.05, 0.6), l.balas[vaga])
		l.armas[vaga] = t
		l.balas[vaga] = i.balas
		l.reserva[vaga] = ARMAS[t].pente * 2
		if l.armas[l.atual] == "" or trocar:
			l.atual = vaga
		_empunhar(l)
	elif t == "municao":
		if l.armas[0] == "" and l.armas[1] == "":
			return false
		for k in 2:
			if l.armas[k] != "":
				l.reserva[k] += ARMAS[l.armas[k]].pente * 2
	elif t == "kit":
		if l.kits >= 3:
			return false
		l.kits += 1
	elif t == "colete":
		if l.colete >= 60.0:
			return false
		l.colete = 100.0
		l.no.get_node("corpo/colete").visible = true
	_tirar_item(i)
	return true


func _empunhar(l: Lutador) -> void:
	if l.mira_arma:
		l.mira_arma.queue_free()
		l.mira_arma = null
	l.recarga = 0.0
	if l.armas[l.atual] != "":
		l.mira_arma = M.arma(l.armas[l.atual])
		l.no.get_node("corpo/mao").add_child(l.mira_arma)


func escolher(k: int) -> void:
	if eu and eu.vivo and eu.armas[k] != "" and k != eu.atual:
		eu.atual = k
		_empunhar(eu)
		tocar_som("pegar", -6)


func trocar_arma_chao() -> void:
	if eu and not perto.is_empty() and perto in itens:
		_pegar(eu, perto, true)
		tocar_som("pegar")
		perto = {}


func recarregar(l: Lutador) -> void:
	var k := l.atual
	if l.armas[k] == "" or l.recarga > 0 or l.reserva[k] <= 0 or l.balas[k] >= ARMAS[l.armas[k]].pente:
		return
	l.recarga = ARMAS[l.armas[k]].rec
	if l == eu:
		tocar_som("recarga")


func curar() -> void:
	if eu and eu.vivo and eu.kits > 0 and eu.vida < 100.0 and curando <= 0.0 and eu.estado == "chao":
		curando = 3.0
		hud.avisar("Usando o kit médico...")


# ---------- tiro ----------

# distância em que o raio acerta o corpo (ou -1)
func _acerta(de: Vector3, dir: Vector3, l: Lutador) -> float:
	var base := l.pos + Vector3(0, 0.35, 0)
	var topo := l.pos + Vector3(0, 1.75, 0)
	var p := Geometry3D.get_closest_points_between_segments(de, de + dir * 220.0, base, topo)
	if p[0].distance_to(p[1]) < 0.42:
		return de.distance_to(p[0])
	return -1.0


func _atirar(l: Lutador, de: Vector3, dir: Vector3, mira: float) -> void:
	var k := l.atual
	if l.armas[k] == "" or l.espera > 0 or l.recarga > 0:
		return
	if l.balas[k] <= 0:
		recarregar(l)
		return
	var a: Dictionary = ARMAS[l.armas[k]]
	l.balas[k] -= 1
	l.espera = a.cad
	curando = 0.0 if l == eu else curando
	var boca := l.pos + Vector3(0, 1.3, 0) + Basis(Vector3.UP, l.giro) * Vector3(0.2, 0, -0.9)
	var longe := 0.0 if l == eu else l.pos.distance_to(eu.pos)
	if longe < 90.0:
		tocar_som("t_" + l.armas[k], -longe * 0.3 - (0.0 if l == eu else 4.0))
	for n in a.n:
		var d: Vector3 = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * a.esp * mira).normalized()
		var fim: float = ilha.alcance(de, d, a.alc)
		var quem: Lutador = null
		for o in lutadores:
			if o != l and o.vivo and o.estado != "aviao":
				var t := _acerta(de, d, o)
				if t >= 0.0 and t < fim:
					fim = t
					quem = o
		if n == 0 or n == 3:
			_rastro(boca, de + d * fim)
		if quem:
			var cabeca := (de + d * fim).y > quem.pos.y + 1.55
			var dano: float = a.dano * (1.6 if cabeca else 1.0)
			if l != eu:
				dano *= [0.35, 0.55, 0.8][int(perfil.dificuldade)]
			ferir(quem, dano, l)
			if l == eu:
				hud.acerto(cabeca)


func _rastro(de: Vector3, ate: Vector3) -> void:
	if de.distance_to(ate) < 0.5:
		return
	var m := MeshInstance3D.new()
	var c := BoxMesh.new()
	c.size = Vector3(0.035, 0.035, de.distance_to(ate))
	m.mesh = c
	m.material_override = M.mat(Color("ffe08a"), true)
	add_child(m)
	m.look_at_from_position((de + ate) / 2, ate, Vector3.UP if absf((ate - de).normalized().y) < 0.99 else Vector3.RIGHT)
	get_tree().create_timer(0.05).timeout.connect(m.queue_free)


func ferir(l: Lutador, dano: float, de: Lutador = null) -> void:
	if not l.vivo or not rodando:
		return
	if l.colete > 0.0 and de:
		var tira := minf(l.colete, dano * 0.5)
		l.colete -= tira
		dano -= tira
	l.vida -= dano
	if l == eu:
		hud.piscar()
		if de:
			curando = 0.0
	elif de:
		l.alvo = de
		l.reacao = minf(l.reacao, 0.4)
	if l.vida <= 0.0:
		_morrer(l, de)


func _morrer(l: Lutador, de: Lutador) -> void:
	var lugar := vivos()
	l.vivo = false
	l.vida = 0.0
	mortes += 1
	l.no.visible = false
	if l.paraq:
		l.paraq.queue_free()
		l.paraq = null
	for k in 2:
		if l.armas[k] != "":
			_soltar_item(l.armas[k], l.pos + Vector3(k - 0.5, 0.05, 0), l.balas[k])
	if l.kits > 0:
		_soltar_item("kit", l.pos + Vector3(0, 0.05, 0.8))
	hud.abate(("%s eliminou %s" % [de.nome, l.nome]) if de else "%s ficou na zona" % l.nome)
	if de == eu:
		perfil.abates = int(perfil.abates) + 1
		abates_partida += 1
		tocar_som("golpe")
	if l == eu:
		tocar_som("ai")
		_fim(lugar)
	elif eu.vivo and vivos() == 1:
		tocar_som("vitoria")
		_fim(1)


var abates_partida := 0

func _fim(lugar: int) -> void:
	rodando = false
	perfil.partidas = int(perfil.partidas) + 1
	if lugar == 1:
		perfil.vitorias = int(perfil.vitorias) + 1
	salvar_perfil()
	hud.mostrar_fim(lugar, abates_partida)


# ---------- movimento ----------

func _mover(l: Lutador, passo: Vector3, delta: float, pular := false) -> bool:
	var bateu := false
	for eixo in [Vector3(passo.x, 0, 0), Vector3(0, 0, passo.z)]:
		var p: Vector3 = l.pos + eixo
		if absf(p.x) > Ilha.LADO / 2 - 2 or absf(p.z) > Ilha.LADO / 2 - 2 or ilha.altura(p.x, p.z) < -0.6:
			bateu = true
		elif ilha.bloqueado(p, 0.32) and not ilha.bloqueado(l.pos, 0.32):
			bateu = true
		else:
			l.pos = p
	var chao: float = maxf(ilha.altura(l.pos.x, l.pos.z), -0.5)
	var no_chao := l.pos.y <= chao + 0.05
	if pular and no_chao:
		l.vy = 6.2
	l.vy -= 18.0 * delta
	l.pos.y += l.vy * delta
	if l.pos.y <= chao:
		l.pos.y = chao
		l.vy = 0.0
	return bateu


func _cair(l: Lutador, para: Vector3, delta: float) -> void:
	var chao: float = maxf(ilha.altura(l.pos.x, l.pos.z), 0.0)
	var altura := l.pos.y - chao
	if l.estado == "queda" and altura < 38.0:
		l.estado = "paraquedas"
		l.paraq = M.paraquedas()
		l.no.add_child(l.paraq)
	var vel := 17.0 if l.estado == "queda" else 9.0
	l.pos += para * vel * delta
	l.vy = -24.0 if l.estado == "queda" else -8.0
	l.pos.y += l.vy * delta
	if l.pos.y <= chao:
		l.pos.y = chao
		l.vy = 0.0
		l.estado = "chao"
		if l.paraq:
			l.paraq.queue_free()
			l.paraq = null
		# nunca pousa preso dentro de parede ou tronco
		var r := 1.0
		var base := l.pos
		while ilha.bloqueado(l.pos, 0.35) and r < 12.0:
			l.pos = base + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
			l.pos.y = maxf(ilha.altura(l.pos.x, l.pos.z), 0.0)
			r += 0.3


func _animar(l: Lutador, delta: float, agacha := false) -> void:
	var no := l.no
	no.position = l.pos
	no.rotation.y = l.giro
	var bal := 0.0
	if l.andou > 0.01:
		l.passo += delta * 10.0
		bal = sin(l.passo) * 0.8
	l.andou = 0.0
	var no_ar := l.estado == "queda"
	no.get_node("perna0").rotation.x = -0.5 if no_ar else bal
	no.get_node("perna2").rotation.x = 0.3 if no_ar else -bal
	no.get_node("corpo").position.y = -0.35 if agacha else absf(bal) * 0.04
	var armado: bool = l.armas[l.atual] != ""
	for i in [0, 2]:
		var b: Node3D = no.get_node("corpo/braco%d" % i)
		if l.estado != "chao":
			b.rotation_degrees = Vector3(0, 0, -75 if i == 0 else 75)
		elif armado:
			b.rotation_degrees = Vector3(78, -32 if i == 0 else 8, 0)
		else:
			b.rotation = Vector3(-bal if i == 0 else bal, 0, 0)


func _fora_da_zona(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(centro) > raio


# ---------- bots ----------

func _ve(l: Lutador, o: Lutador) -> bool:
	var de := l.pos + Vector3(0, 1.5, 0)
	var ate := o.pos + Vector3(0, 1.2, 0)
	var d := de.distance_to(ate)
	return ilha.alcance(de, (ate - de) / d, d) >= d - 0.6


func _bot(l: Lutador, delta: float) -> void:
	if l.estado == "aviao":
		if aviao_t >= l.salta_em:
			saltar(l)
		return
	if l.estado != "chao":
		var v := Vector3(l.destino.x - l.pos.x, 0, l.destino.z - l.pos.z)
		if v.length() > 2.0:
			v = v.normalized()
			l.giro = atan2(-v.x, -v.z)
		_cair(l, v.limit_length(1.0), delta)
		return
	var armado: bool = l.armas[l.atual] != ""
	l.pensar -= delta
	if l.pensar <= 0.0:
		l.pensar = randf_range(0.5, 0.9)
		_bot_decide(l, armado)
	var andar := Vector3.ZERO
	var brigando := armado and l.alvo != null and l.alvo.vivo and l.alvo.estado != "aviao"
	if brigando:
		var v := l.alvo.pos - l.pos
		var d := v.length()
		l.giro = lerp_angle(l.giro, atan2(-v.x, -v.z), delta * 8.0)
		andar = Basis(Vector3.UP, l.giro) * Vector3(l.lado, 0, -1.0 if d > 22.0 else (0.6 if d < 6.0 else 0.0))
		l.reacao -= delta
		if l.reacao <= 0.0 and d < ARMAS[l.armas[l.atual]].alc:
			var de := l.pos + Vector3(0, 1.45, 0)
			_atirar(l, de, (l.alvo.pos + Vector3(0, 1.05, 0) - de).normalized(), 1.0 + [3.2, 2.0, 1.1][int(perfil.dificuldade)])
			if not ARMAS[l.armas[l.atual]].auto:
				l.espera += randf_range(0.15, 0.6)
			elif randf() < 0.04:
				l.espera += randf_range(0.4, 1.0)
	else:
		var v := Vector3(l.destino.x - l.pos.x, 0, l.destino.z - l.pos.z)
		if v.length() > 1.0:
			andar = v.normalized()
			if l.desvio > 0.0:
				l.desvio -= delta
				andar = andar.rotated(Vector3.UP, 1.5 * l.lado)
			l.giro = lerp_angle(l.giro, atan2(-andar.x, -andar.z), delta * 10.0)
	if andar.length() > 0.1:
		andar = andar.normalized()
		l.andou = 1.0
		if _mover(l, andar * (3.0 if brigando else 5.0) * delta, delta):
			l.desvio = 0.7
			if randf() < 0.05:
				l.lado = -l.lado
	else:
		_mover(l, Vector3.ZERO, delta)


func _bot_decide(l: Lutador, armado: bool) -> void:
	if l.armas[l.atual] != "" and l.balas[l.atual] == 0:
		recarregar(l)
		if l.reserva[l.atual] == 0:
			l.reserva[l.atual] = ARMAS[l.armas[l.atual]].pente
	if l.vida < 50.0 and l.kits > 0 and (l.alvo == null or randf() < 0.2):
		l.kits -= 1
		l.vida = minf(100.0, l.vida + 60.0)
	l.lado = [-1.0, 1.0].pick_random()
	# inimigo mais perto que ele enxerga
	var achou: Lutador = null
	var melhor: float = [30.0, 40.0, 55.0][int(perfil.dificuldade)]
	for o in lutadores:
		if o != l and o.vivo and o.estado == "chao":
			var d := l.pos.distance_to(o.pos)
			if d < melhor and _ve(l, o):
				melhor = d
				achou = o
	if achou != l.alvo:
		l.reacao = randf_range(0.5, 1.3)
	l.alvo = achou
	if _fora_da_zona(l.pos) or Vector2(l.pos.x, l.pos.z).distance_to(centro_novo) > raio_novo + 20.0 and fechando:
		var p := centro_novo + Vector2.from_angle(randf() * TAU) * randf() * raio_novo * 0.7
		l.destino = Vector3(p.x, 0, p.y)
		return
	var item := {}
	var dist := 45.0 if not armado else 18.0
	for i in itens:
		if not armado and not ARMAS.has(i.tipo):
			continue
		if armado and ARMAS.has(i.tipo) and l.armas.find("") < 0:
			continue
		if i.tipo == "kit" and l.kits >= 3 or i.tipo == "colete" and l.colete >= 60.0:
			continue
		var d := l.pos.distance_to(i.pos)
		if d < dist:
			dist = d
			item = i
	if not item.is_empty():
		l.destino = item.pos
		if dist < 2.2:
			_pegar(l, item)
	elif l.pos.distance_to(Vector3(l.destino.x, l.pos.y, l.destino.z)) < 3.0 or randf() < 0.05:
		var p := Vector2(l.pos.x, l.pos.z) + Vector2.from_angle(randf() * TAU) * randf_range(10, 45)
		p = centro + (p - centro).limit_length(raio * 0.8)
		l.destino = Vector3(p.x, 0, p.y)


# ---------- jogador ----------

func _jogador(delta: float) -> void:
	var j: Vector2 = hud.direcao
	if OS.has_feature("pc"):
		var t := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if t != Vector2.ZERO:
			j = t
	var frente := Basis(Vector3.UP, cam_giro)
	var mov := frente * Vector3(j.x, 0, j.y)
	if eu.estado == "aviao":
		if aviao_t > 0.88:
			saltar(eu)
		return
	if eu.estado != "chao":
		eu.giro = cam_giro
		_cair(eu, mov, delta)
		return
	var vel := 2.8 if agachado else (3.4 if mirando or hud.atirando else 6.0)
	if curando > 0.0:
		vel = 2.0
		curando -= delta
		if curando <= 0.0 and eu.kits > 0:
			eu.kits -= 1
			eu.vida = minf(100.0, eu.vida + 60.0)
			tocar_som("comer")
	eu.andou = mov.length()
	var antes := eu.passo
	_mover(eu, mov * vel * delta, delta, hud.pulou)
	if hud.pulou:
		tocar_som("pulo", -8)
	hud.pulou = false
	if eu.andou > 0.3 and int(antes / PI) != int(eu.passo / PI):
		tocar_som("passo", -14)
	# o corpo olha para a mira quando atira; senão, para onde anda
	if hud.atirando or mirando:
		eu.giro = cam_giro
	elif mov.length() > 0.1:
		eu.giro = lerp_angle(eu.giro, atan2(-mov.x, -mov.z), delta * 12.0)
	if hud.atirando:
		if eu.armas[eu.atual] == "":
			hud.avisar("Sem arma! Procura nas casas")
		else:
			var dir := -camera.global_basis.z
			var de := camera.global_position + dir * camera.global_position.distance_to(eu.pos + Vector3(0, 1.5, 0))
			# ajuda de mira: puxa o tiro para quem está quase na mira
			var perto_mira := 0.08
			for o in lutadores:
				if o != eu and o.vivo and o.estado != "aviao":
					var v := (o.pos + Vector3(0, 1.15, 0) - de)
					var ang := dir.angle_to(v)
					if ang < perto_mira and v.length() < 80.0:
						perto_mira = ang
						dir = v.normalized()
			_atirar(eu, de, dir, 0.45 if mirando else (0.7 if agachado else 1.0))
			if not ARMAS[eu.armas[eu.atual]].auto:
				hud.atirando = false
	# itens ao redor
	perto = {}
	for i in itens.duplicate():
		if eu.pos.distance_to(i.pos) < 1.7:
			if _pegar(eu, i):
				tocar_som("pegar", -4)
			elif ARMAS.has(i.tipo):
				perto = i


func _zona(delta: float) -> void:
	if fase < FASES.size():
		fase_t -= delta
		if fechando:
			var k := clampf(1.0 - fase_t / FASES[fase][1], 0.0, 1.0)
			centro = centro_velho.lerp(centro_novo, k)
			raio = lerpf(raio_velho, raio_novo, k)
		if fase_t <= 0.0:
			if not fechando:
				fechando = true
				fase_t = FASES[fase][1]
				centro_velho = centro
				raio_velho = raio
				hud.avisar("A zona está fechando!")
			else:
				fechando = false
				fase += 1
				if fase < FASES.size():
					fase_t = FASES[fase][0]
					_sortear_zona()
	anel.visible = true
	anel.position = Vector3(centro.x, 30, centro.y)
	anel.scale = Vector3(raio, 80, raio)
	var dano: float = FASES[mini(fase, FASES.size() - 1)][3]
	for l in lutadores:
		if l.vivo and l.estado == "chao" and _fora_da_zona(l.pos):
			ferir(l, dano * delta)
			if not rodando:
				return


func _camera(k: float) -> void:
	if eu.estado == "aviao":
		var b := Basis.from_euler(Vector3(cam_alto, cam_giro, 0))
		camera.position = aviao.position + b * Vector3(0, 0, 24)
		camera.look_at(aviao.position)
		return
	var b := Basis.from_euler(Vector3(cam_alto, cam_giro, 0))
	var olho := eu.pos + Vector3(0, 1.45 if agachado else 1.85, 0)
	var desl := Vector3(0.55, 0.25, 2.1 if mirando else 3.8)
	if eu.estado != "chao":
		desl = Vector3(0, 1.0, 9.0)
	var ate := olho + b * desl
	var v := ate - olho
	var d := v.length()
	var livre: float = ilha.alcance(olho, v / d, d)
	if livre < d:
		ate = olho + v / d * maxf(livre - 0.25, 0.4)
	camera.position = ate
	camera.rotation = Vector3(cam_alto, cam_giro, 0)
	var sniper: bool = eu.armas[eu.atual] == "sniper"
	camera.fov = lerpf(camera.fov, (24.0 if sniper else 48.0) if mirando else 70.0, k)


func olhar(rel: Vector2) -> void:
	var s := 0.0035 if mirando else 0.0062
	cam_giro -= rel.x * s
	cam_alto = clampf(cam_alto - rel.y * s, -1.25, 0.6)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if palco.visible:
		if boneco_lobby:
			boneco_lobby.rotation.y = PI + 0.25 + sin(Time.get_ticks_msec() * 0.0005) * 0.3
			boneco_lobby.get_node("corpo").position.y = sin(Time.get_ticks_msec() * 0.002) * 0.015
		return
	if not rodando or not eu:
		return
	if aviao:
		aviao_t += delta / 24.0
		aviao.position = aviao_de.lerp(aviao_ate, aviao_t)
		if aviao_t >= 1.0:
			aviao.queue_free()
			aviao = null
			for l in lutadores:
				saltar(l)
	_jogador(delta)
	for l in lutadores:
		if not rodando:
			break
		l.espera -= delta
		if l.recarga > 0.0:
			l.recarga -= delta
			if l.recarga <= 0.0:
				var k := l.atual
				var falta: int = mini(ARMAS[l.armas[k]].pente - l.balas[k], l.reserva[k])
				l.balas[k] += falta
				l.reserva[k] -= falta
		if not l.vivo or l.estado == "aviao":
			continue
		if l != eu:
			_bot(l, delta)
		_animar(l, delta, l == eu and agachado)
		if l != eu:
			l.no.visible = l.vivo and l.pos.distance_to(eu.pos) < 170.0
	if not rodando:
		return
	for l in lutadores:  # bots ainda no avião também saltam
		if l != eu and l.vivo and l.estado == "aviao":
			_bot(l, delta)
	_zona(delta)
	_camera(minf(1.0, delta * 10.0))


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_PAUSED and hud and rodando:
		hud.pausar()
	elif que == NOTIFICATION_WM_GO_BACK_REQUEST and hud:
		if rodando:
			hud.pausar()


func _procurar_atualizacao() -> void:
	if Versao.CODIGO == 0:
		return
	var req := HTTPRequest.new()
	req.timeout = 10.0
	add_child(req)
	req.request_completed.connect(func(res, codigo, _h, corpo):
		if res != HTTPRequest.RESULT_SUCCESS or codigo != 200:
			return
		var v = JSON.parse_string(corpo.get_string_from_utf8())
		if v is Dictionary and int(v.get("versionCode", 0)) > Versao.CODIGO and str(v.get("url", "")).begins_with(REPO):
			link_novo = v["url"]
			if palco.visible:
				hud.mostrar_lobby())
	req.request(REPO + "releases/latest/download/version.json")


# ---------- teste automático ----------

func _tirar(nome: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(foto + "/" + nome + ".png")
	RenderingServer.render_loop_enabled = false


func _esperar(s: float) -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(s).timeout


func _fotografar() -> void:
	DirAccess.make_dir_recursive_absolute(foto)
	seed(11)
	await _esperar(1.0)
	await _tirar("1-lobby")
	comecar()
	await _esperar(5.0)
	await _tirar("2-aviao")
	saltar(eu)
	await _esperar(1.0)
	await _tirar("3-queda")
	while eu.estado != "chao":
		await _esperar(1.0)
	_soltar_item("rifle", eu.pos)
	await _esperar(1.0)
	var o: Lutador = lutadores[1]
	o.estado = "chao"
	o.no.visible = true
	o.pos = eu.pos + Basis(Vector3.UP, cam_giro) * Vector3(0, 0, -9)
	o.pos.y = ilha.altura(o.pos.x, o.pos.z)
	o.destino = o.pos
	o.pensar = 99.0
	cam_alto = -0.1
	await _esperar(0.3)
	# mira de verdade no alvo, como o jogador faria
	for i in 4:
		var v := o.pos + Vector3(0, 1.1, 0) - camera.global_position
		cam_giro = atan2(-v.x, -v.z)
		cam_alto = atan2(v.y, Vector2(v.x, v.z).length())
		await _esperar(0.3)
	await _tirar("4-chao")
	eu.vida = 100000.0
	var antes: int = eu.balas[0]
	hud.atirando = true
	await _esperar(0.5)
	await _tirar("5-tiro")
	hud.atirando = false
	print("ARMA=", eu.armas, " gastou=", antes - eu.balas[0], " alvo_vida=", o.vida)
	eu.pos = Vector3(3, ilha.altura(3, 12), 12)
	cam_giro = 0.3
	await _esperar(0.5)
	await _tirar("6-vila")
	# partida inteira acelerada, só os bots brigando
	Engine.time_scale = 8.0
	var voltas := 0
	while rodando and voltas < 80:
		eu.vida = 100000.0
		eu.pos = Vector3(centro.x, ilha.altura(centro.x, centro.y) + 40.0, centro.y)
		eu.estado = "paraquedas"
		await _esperar(5.0)
		voltas += 1
		if voltas % 6 == 0:
			print("t=", voltas * 5, " vivos=", vivos(), " fase=", fase)
	Engine.time_scale = 1.0
	print("FIM vivos=", vivos(), " mortes=", mortes, " rodando=", rodando)
	if rodando:
		_fim(vivos())
	await _tirar("7-fim")
	print("CAPTURAS OK")
	RenderingServer.render_loop_enabled = true
	get_tree().quit()
