# Ilha Final: battle royale contra bots
extends Node3D

const M = preload("res://modelos.gd")
const B = preload("res://boneco.gd")
const Ilha = preload("res://ilha.gd")
const HUD = preload("res://hud.gd")
const Versao = preload("res://versao.gd")
const Atualizacao = preload("res://atualizacao.gd")

const REPO := "https://github.com/antonio88163/jogo/"
const MARCA := "user://abrindo"
const PERFIL := "user://perfil.json"
const TOTAL := 24
const ARMAS := {
	"pistola": {"nome": "Pistola", "dano": 18.0, "cad": 0.32, "pente": 12, "rec": 1.3, "alc": 60.0, "esp": 0.018, "n": 1, "auto": false, "tipo": "curta"},
	"smg": {"nome": "Vespa SMG", "dano": 13.0, "cad": 0.085, "pente": 30, "rec": 1.8, "alc": 55.0, "esp": 0.035, "n": 1, "auto": true, "tipo": "longa"},
	"rifle": {"nome": "Fuzil Onça", "dano": 22.0, "cad": 0.13, "pente": 30, "rec": 2.1, "alc": 110.0, "esp": 0.018, "n": 1, "auto": true, "tipo": "longa"},
	"escopeta": {"nome": "Trovão 12", "dano": 13.0, "cad": 0.85, "pente": 5, "rec": 2.6, "alc": 26.0, "esp": 0.07, "n": 7, "auto": false, "tipo": "longa"},
	"sniper": {"nome": "Gavião", "dano": 80.0, "cad": 1.4, "pente": 5, "rec": 2.8, "alc": 220.0, "esp": 0.002, "n": 1, "auto": false, "tipo": "longa"},
}
const NOMES := ["Zeca", "Bira", "Tonho", "Dudu", "Nanda", "Juca", "Lia", "Kadu", "Mel", "Rato", "Faísca", "Duda", "Gringo",
	"Pipoca", "Jade", "Neto", "Carol", "Biel", "Sushi", "Trovão", "Lobo", "Vivi", "Cadu", "Pantera", "Magrão"]
const PELES := ["c98d68", "8d5a3b", "e2b08c", "6e4630"]
const CABELOS := ["1d1612", "4a2e1c", "c9a24a", "9a2f22", "d8d8dc"]
const FASES := [[55.0, 40.0, 130.0, 2.0], [32.0, 30.0, 70.0, 4.0], [24.0, 24.0, 32.0, 7.0], [20.0, 20.0, 10.0, 11.0], [12.0, 16.0, 0.5, 18.0]]

class Lutador:
	var no: Node3D
	var nome := ""
	var pos := Vector3.ZERO
	var antes := Vector3.ZERO
	var giro := 0.0
	var vy := 0.0
	var vida := 100.0
	var colete := 0.0
	var capacete := 0.0
	var mochila := 0
	var vivo := true
	var estado := "aviao"     # aviao, queda, paraquedas, chao
	var armas := ["", "", ""]  # duas principais e a pistola
	var balas := [0, 0, 0]
	var reserva := [0, 0, 0]
	var atual := -1            # -1 = mãos vazias
	var kits := 0
	var gelos := 1
	var espera := 0.0
	var recarga := 0.0
	var soco := 0.0
	var soco_lado := 1
	var passo := 0.0
	var morto_t := 0.0
	var parado_t := 0.0
	var agacha := false
	var deitado := false
	var mira_arma: Node3D
	var paraq: Node3D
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
var ambiente: Environment
var eu: Lutador
var lutadores: Array[Lutador] = []
var itens := []                 # {tipo, pos, no, balas}
var barreiras := []             # {no, caixa, vida}
var aviao: Node3D
var aviao_de := Vector3.ZERO
var aviao_ate := Vector3.ZERO
var aviao_t := 0.0
var anel: MeshInstance3D
var centro := Vector2.ZERO
var raio := 300.0
var centro_novo := Vector2.ZERO
var raio_novo := 130.0
var centro_velho := Vector2.ZERO
var raio_velho := 300.0
var fase := 0
var fase_t := 0.0
var fechando := false
var rodando := false
var treino := false
var cam_giro := 0.0
var travado: Lutador = null     # inimigo em que o auxílio de mira grudou
var gatilho := 0.0             # espera curta das armas de um tiro, para dar tempo de puxar
var cam_alto := -0.15
var mirando := false
var correndo_travado := false
var curando := 0.0
var perto := {}
var palco: Node3D
var boneco_lobby: Node3D
var vitrine: Node3D
var perfil := {}
var sons := {}
var tocadores: Array[AudioStreamPlayer] = []
var link_novo := ""
var atualizacao: Control
var foto := ""
var abates_partida := 0
var dano_partida := 0.0
var tempo := 0.0
var lento_t := 0.0


func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foto="):
			foto = a.trim_prefix("--foto=")
	var seguro := FileAccess.file_exists(MARCA)
	FileAccess.open(MARCA, FileAccess.WRITE)
	perfil = {"nome": "Jogador", "conjunto": 0, "pele": 0, "cabelo": 0, "penteado": 1,
		"partidas": 0, "vitorias": 0, "abates": 0, "xp": 0, "dificuldade": 1, "graficos": 1,
		"auto": true, "sens": 1.0, "sens_mira": 0.6, "volume": 1.0, "hud": {}}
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
	camera.far = 700.0
	add_child(camera)
	var cil := CylinderMesh.new()
	cil.top_radius = 1.0
	cil.bottom_radius = 1.0
	cil.height = 1.0
	cil.cap_top = false
	cil.cap_bottom = false
	cil.radial_segments = 64
	anel = MeshInstance3D.new()
	anel.mesh = cil
	var am := StandardMaterial3D.new()
	am.albedo_color = Color(0.25, 0.6, 1.0, 0.25)
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	anel.material_override = am
	add_child(anel)
	_palco()
	hud = HUD.new()
	hud.jogo = self
	add_child(hud)
	ilha.criar(1)
	hud.montar()
	aplicar_graficos()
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


func aplicar_graficos() -> void:
	var g := int(perfil.graficos)
	Engine.max_fps = 60 if foto == "" else 0
	sol.shadow_enabled = g > 0
	sol.directional_shadow_max_distance = 36.0 if g == 1 else 70.0
	get_viewport().msaa_3d = Viewport.MSAA_2X if g == 2 else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = [0.65, 0.85, 1.0][g]


func _ceu() -> void:
	var w := WorldEnvironment.new()
	ambiente = Environment.new()
	var s := Sky.new()
	var sh := Shader.new()
	sh.code = """shader_type sky;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void sky(){
	float y=max(EYEDIR.y,0.0);
	vec3 c=mix(vec3(0.74,0.83,0.9),vec3(0.2,0.43,0.78),pow(y,0.55));
	if(EYEDIR.y>0.02){
		vec2 p=EYEDIR.xz/(EYEDIR.y+0.18)*1.7;
		float v=n(p)*0.55+n(p*2.3)*0.3+n(p*5.1)*0.15;
		c=mix(c,vec3(0.97,0.97,0.98),smoothstep(0.5,0.78,v)*smoothstep(0.02,0.25,y));
	}
	if(EYEDIR.y<0.0) c=mix(vec3(0.74,0.83,0.9),vec3(0.1,0.3,0.45),clamp(-EYEDIR.y*4.0,0.0,1.0));
	COLOR=c;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	s.sky_material = m
	s.radiance_size = Sky.RADIANCE_SIZE_64
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	ambiente.background_mode = Environment.BG_SKY
	ambiente.sky = s
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color("93abc9")
	ambiente.ambient_light_energy = 0.42
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ambiente.tonemap_exposure = 0.92
	ambiente.fog_enabled = true
	ambiente.fog_light_color = Color("b4cbe0")
	ambiente.fog_density = 0.0016
	ambiente.fog_sky_affect = 0.0
	ambiente.adjustment_enabled = true
	ambiente.adjustment_contrast = 1.06
	ambiente.adjustment_saturation = 1.18
	w.environment = ambiente
	add_child(w)
	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, 38, 0)
	sol.light_color = Color("ffe9c8")
	sol.light_energy = 1.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sol)


func tocar_som(n: String, volume := 0.0) -> void:
	var v := float(perfil.volume)
	if v <= 0.01:
		return
	for t in tocadores:
		if not t.playing:
			t.stream = sons[n]
			t.volume_db = volume + linear_to_db(v)
			t.pitch_scale = randf_range(0.95, 1.05)
			t.play()
			return


func salvar_perfil() -> void:
	var f := FileAccess.open(PERFIL, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(perfil))


func nivel() -> int:
	return 1 + int(perfil.xp) / 300


# ---------- lobby ----------

func _palco() -> void:
	palco = Node3D.new()
	palco.position = Vector3(0, 300, 0)
	add_child(palco)
	M.cubo(palco, Vector3(40, 0.4, 30), Vector3(0, -0.45, -5), Color("2b303a"))
	for i in range(-6, 7):
		M.cubo(palco, Vector3(0.04, 0.01, 30), Vector3(i * 2.0, -0.245, -5), Color("1a1e25"))
	for c in [[2.0, 0.14, "3b4252", false], [1.75, 0.2, "e8902a", true], [1.65, 0.24, "4a5266", false]]:
		M.tubo(palco, c[0], c[0], c[1], Vector3(0, -0.25 + c[1] / 2, 0), Color(c[2]), c[3])
	# hangar com portão aberto para o mar
	for x in [-9.0, 9.0]:
		M.cubo(palco, Vector3(8, 9, 0.6), Vector3(x, 4.2, -10), Color("39414f"))
		M.cubo(palco, Vector3(0.25, 9, 0.2), Vector3(x - signf(x) * 4.0, 4.2, -9.6), Color("e8902a"), true)
		for k in 5:
			M.cubo(palco, Vector3(7.6, 0.12, 0.1), Vector3(x, 1.0 + k * 1.6, -9.65), Color("2a303b"))
	M.cubo(palco, Vector3(12, 1.6, 0.6), Vector3(0, 7.8, -10), Color("39414f"))
	for x in [-4.6, -3.4, -4.1]:
		M.cubo(palco, Vector3(1.1, 1.1, 1.1), Vector3(x, 0.3 + (1.1 if x == -4.1 else 0.0), -4.5), Color("8a6a3c"))
	for k in 3:
		M.tubo(palco, 0.45, 0.45, 1.3, Vector3(4.2 + k * 1.0, 0.4, -5.0 - k % 2), Color(["a8432f", "2f5f86", "a8432f"][k]))
	var av := M.aviao()
	av.position = Vector3(9, 5.5, -40)
	av.rotation.y = 1.9
	palco.add_child(av)
	var luz := OmniLight3D.new()
	luz.light_color = Color("7fb8ff")
	luz.light_energy = 1.6
	luz.omni_range = 9.0
	luz.position = Vector3(-3, 2.5, 1)
	palco.add_child(luz)
	vitrine = Node3D.new()
	vitrine.position = Vector3(1.9, 1.3, 0.3)
	palco.add_child(vitrine)


func visual_meu() -> Dictionary:
	return {"conjunto": int(perfil.conjunto) % B.CONJUNTOS.size(), "pele": PELES[int(perfil.pele) % PELES.size()],
		"cabelo": CABELOS[int(perfil.cabelo) % CABELOS.size()], "penteado": int(perfil.penteado) % B.PENTEADOS.size()}


func vestir() -> void:
	if boneco_lobby:
		boneco_lobby.queue_free()
	boneco_lobby = B.pessoa(visual_meu())
	palco.add_child(boneco_lobby)


func mostrar_arma(tipo: String) -> void:
	for c in vitrine.get_children():
		c.queue_free()
	if tipo != "":
		var a := M.arma(tipo)
		a.scale = Vector3(1.5, 1.5, 1.5)
		vitrine.add_child(a)


func lobby() -> void:
	rodando = false
	_limpar()
	palco.visible = true
	ambiente.fog_enabled = false
	vestir()
	mostrar_arma("")
	camera.fov = 42.0
	camera.position = palco.position + Vector3(0.0, 1.55, 5.4)
	camera.look_at(palco.position + Vector3(0.0, 1.05, 0))
	hud.mostrar_lobby()


# ---------- partida ----------

func _limpar() -> void:
	for l in lutadores:
		l.no.queue_free()
	lutadores.clear()
	for i in itens:
		i.no.queue_free()
	itens.clear()
	for b in barreiras:
		b.no.queue_free()
		ilha.tirar_caixa(b.caixa)
	barreiras.clear()
	if aviao:
		aviao.queue_free()
		aviao = null
	anel.visible = false
	eu = null
	travado = null
	gatilho = 0.0
	perto = {}


func _novo_lutador(i: int, nomes: Array) -> Lutador:
	var l := Lutador.new()
	var v := visual_meu() if i == 0 else {"conjunto": randi() % B.CONJUNTOS.size(), "pele": PELES.pick_random(),
		"cabelo": CABELOS.pick_random(), "penteado": randi() % B.PENTEADOS.size()}
	l.no = B.pessoa(v)
	add_child(l.no)
	l.nome = str(perfil.nome) if i == 0 else nomes[i - 1]
	lutadores.append(l)
	return l


func comecar() -> void:
	_limpar()
	ilha.criar(randi() % 100000)
	palco.visible = false
	ambiente.fog_enabled = true
	var nomes := NOMES.duplicate()
	nomes.shuffle()
	abates_partida = 0
	dano_partida = 0.0
	mirando = false
	correndo_travado = false
	curando = 0.0
	camera.fov = 70.0
	centro = Vector2.ZERO
	raio = 300.0
	fase = 0
	fase_t = FASES[0][0]
	fechando = false
	rodando = true
	hud.mostrar_jogo()
	if treino:
		_montar_treino(nomes)
		return
	for p in ilha.lugares_loot:
		var r := randf()
		var tipo: String = ["pistola", "smg", "rifle", "escopeta", "sniper"][[0, 0, 1, 1, 2, 2, 2, 3, 3, 4].pick_random()]
		if r > 0.5:
			tipo = ["municao", "kit", "colete", "capacete", "mochila", "gelo", "municao", "kit", "gelo"].pick_random()
		_soltar_item(tipo, p)
	var ang := randf() * TAU
	aviao_de = Vector3(cos(ang), 0, sin(ang)) * 220.0 + Vector3(0, 105, 0)
	aviao_ate = Vector3(-aviao_de.x, 105, -aviao_de.z)
	aviao_t = 0.0
	aviao = M.aviao()
	add_child(aviao)
	aviao.position = aviao_de
	aviao.look_at(aviao_ate)
	for i in TOTAL:
		var l := _novo_lutador(i, nomes)
		l.no.visible = false
		l.salta_em = randf_range(0.12, 0.85)
	eu = lutadores[0]
	_sortear_zona()
	cam_giro = atan2(-(aviao_ate.x - aviao_de.x), -(aviao_ate.z - aviao_de.z))
	cam_giro += 0.75
	cam_alto = -0.26
	hud.avisar("Toca em SALTAR para pular do avião")


func _montar_treino(nomes: Array) -> void:
	for i in 7:
		var l := _novo_lutador(i, nomes)
		l.estado = "chao"
		var p := Vector2(0, -24) if i == 0 else Vector2(-13.5 + i * 3.8, -44)
		l.pos = Vector3(p.x, ilha.altura(p.x, p.y), p.y)
		l.giro = 0.0 if i == 0 else PI
	eu = lutadores[0]
	cam_giro = 0.0
	cam_alto = -0.12
	var k := 0
	for t in ["pistola", "smg", "rifle", "escopeta", "sniper", "kit", "gelo", "colete", "capacete", "mochila", "gelo"]:
		var x := -9.0 + k * 1.8
		_soltar_item(t, Vector3(x, ilha.altura(x, -30) + 0.05, -30))
		k += 1
	hud.avisar("Campo de treino: pega as armas e toca no quadrado da arma para equipar")


func _sortear_zona() -> void:
	centro_velho = centro
	raio_velho = raio
	raio_novo = FASES[fase][2]
	var folga := maxf(0.0, minf(raio, 170.0) - raio_novo)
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
	l.pos = aviao.position + Vector3(0, -3, 0) if aviao else Vector3(0, 100, 0)
	l.antes = l.pos
	l.no.position = l.pos
	l.no.visible = true
	if l != eu:
		var v: Array = Ilha.VILAS.pick_random()
		var p: Vector2 = v[0] + Vector2(randf_range(-28, 28), randf_range(-28, 28))
		if randf() < 0.25:
			p = Vector2(l.pos.x, l.pos.z) + Vector2(randf_range(-45, 45), randf_range(-45, 45))
		l.destino = Vector3(p.x, 0, p.y)


# ---------- itens ----------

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


func maximo(l: Lutador) -> int:
	return 2 + l.mochila


func _pegar(l: Lutador, i: Dictionary, trocar := false) -> bool:
	var t: String = i.tipo
	if ARMAS.has(t):
		for k in 3:
			if l.armas[k] == t:
				l.reserva[k] += i.balas + ARMAS[t].pente
				_tirar_item(i)
				return true
		var vaga := 2
		if t != "pistola":
			vaga = 0 if l.armas[0] == "" else (1 if l.armas[1] == "" else -1)
		if vaga < 0 or l.armas[vaga] != "":
			if not trocar:
				return false
			if vaga < 0:
				vaga = l.atual if l.atual == 1 else 0
			_soltar_item(l.armas[vaga], l.pos + Vector3(0.9, 0.05, 0.9), l.balas[vaga])
		l.armas[vaga] = t
		l.balas[vaga] = i.balas
		l.reserva[vaga] = ARMAS[t].pente * 2
		if l != eu and (l.atual < 0 or vaga < 2):
			l.atual = vaga
		_empunhar(l)
	elif t == "municao":
		if l.armas == ["", "", ""]:
			return false
		for k in 3:
			if l.armas[k] != "":
				l.reserva[k] += ARMAS[l.armas[k]].pente * 2
	elif t == "kit":
		if l.kits >= maximo(l):
			return false
		l.kits += 1
	elif t == "gelo":
		if l.gelos >= maximo(l):
			return false
		l.gelos += 1
	elif t == "colete":
		if l.colete >= 70.0:
			return false
		l.colete = 100.0
		B.parte(l.no, "colete").visible = true
	elif t == "capacete":
		if l.capacete >= 40.0:
			return false
		l.capacete = 60.0
		B.parte(l.no, "capacete").visible = true
	elif t == "mochila":
		if l.mochila >= 2:
			return false
		l.mochila += 1
		var m: Node3D = B.parte(l.no, "mochila")
		m.visible = true
		m.scale = Vector3.ONE * (0.85 + l.mochila * 0.2)
	_tirar_item(i)
	return true


# põe a arma atual nas mãos e as outras nas costas e no coldre
func _empunhar(l: Lutador) -> void:
	l.recarga = 0.0
	for n in ["mao", "costas0", "costas1", "coldre"]:
		for c in B.parte(l.no, n).get_children():
			c.queue_free()
	for k in 3:
		if l.armas[k] == "":
			continue
		var onde := "mao" if k == l.atual else ("coldre" if k == 2 else "costas%d" % k)
		B.parte(l.no, onde).add_child(M.arma(l.armas[k]))


func escolher(k: int) -> void:
	if not eu or not eu.vivo or eu.estado != "chao" or eu.armas[k] == "":
		return
	eu.atual = -1 if k == eu.atual else k   # tocar de novo guarda a arma
	mirando = false
	_empunhar(eu)
	tocar_som("pegar", -6)


func soltar_arma(k: int) -> void:
	if not eu or eu.armas[k] == "":
		return
	var frente := Basis(Vector3.UP, eu.giro) * Vector3(0, 0, -2.4)
	_soltar_item(eu.armas[k], eu.pos + frente + Vector3(0, 0.05, 0), eu.balas[k])
	eu.armas[k] = ""
	eu.balas[k] = 0
	eu.reserva[k] = 0
	if eu.atual == k:
		eu.atual = -1
	_empunhar(eu)


func trocar_arma_chao() -> void:
	if eu and not perto.is_empty() and perto in itens:
		_pegar(eu, perto, true)
		tocar_som("pegar")
		perto = {}


func recarregar(l: Lutador) -> void:
	var k := l.atual
	if k < 0 or l.recarga > 0 or l.reserva[k] <= 0 or l.balas[k] >= ARMAS[l.armas[k]].pente:
		return
	l.recarga = ARMAS[l.armas[k]].rec
	if l == eu:
		tocar_som("recarga")


func curar() -> void:
	if eu and eu.vivo and eu.kits > 0 and eu.vida < 100.0 and curando <= 0.0 and eu.estado == "chao":
		curando = 3.0
		mirando = false


# ---------- barreira ----------

func barrar(l: Lutador, giro: float) -> void:
	if not l or not l.vivo or l.gelos <= 0 or l.estado != "chao":
		return
	var passo := int(round(giro / (PI / 2)))
	var ang := passo * PI / 2
	var p := l.pos + Basis(Vector3.UP, ang) * Vector3(0, 0, -1.6)
	p.y = ilha.altura(p.x, p.z)
	var tam := Vector3(2.9, 1.8, 0.6) if passo % 2 == 0 else Vector3(0.6, 1.8, 2.9)
	var caixa := AABB(p - Vector3(tam.x / 2, 0, tam.z / 2), tam)
	var no := M.barreira()
	add_child(no)
	no.position = p
	no.rotation.y = ang
	no.scale.y = 0.05
	create_tween().tween_property(no, "scale:y", 1.0, 0.18)
	l.gelos -= 1
	ilha.por_caixa(caixa)
	barreiras.append({"no": no, "caixa": caixa, "vida": 320.0})
	if l == eu or l.pos.distance_to(eu.pos) < 40.0:
		tocar_som("golpe", -6)


func _ferir_barreira(p: Vector3, dano: float) -> void:
	for b in barreiras:
		if b.caixa.grow(0.1).has_point(p):
			b.vida -= dano
			if b.vida <= 0.0:
				ilha.tirar_caixa(b.caixa)
				b.no.queue_free()
				barreiras.erase(b)
			return


# ---------- luta ----------

func _altura_corpo(l: Lutador) -> float:
	return 0.55 if l.deitado else (1.25 if l.agacha else 1.8)


func _acerta(de: Vector3, dir: Vector3, l: Lutador) -> float:
	var base := l.pos + Vector3(0, 0.3, 0)
	var topo := l.pos + Vector3(0, _altura_corpo(l), 0)
	if l.deitado:
		var f := Basis(Vector3.UP, l.giro) * Vector3(0, 0, -0.8)
		base = l.pos + Vector3(0, 0.25, 0) - f
		topo = l.pos + Vector3(0, 0.3, 0) + f
	var p := Geometry3D.get_closest_points_between_segments(de, de + dir * 240.0, base, topo)
	if p[0].distance_to(p[1]) < 0.4:
		return de.distance_to(p[0])
	return -1.0


func socar(l: Lutador) -> void:
	if l.espera > 0.0:
		return
	l.espera = 0.45
	l.soco = 0.35
	l.soco_lado = -l.soco_lado
	for o in lutadores:
		if o != l and o.vivo and o.estado == "chao":
			var v := o.pos - l.pos
			if v.length() < 1.9 and absf(wrapf(atan2(-v.x, -v.z) - l.giro, -PI, PI)) < 1.0:
				ferir(o, 22.0 if l == eu else 14.0, l)
				if l == eu:
					tocar_som("golpe")
					hud.acerto(false)
				return


func _atirar(l: Lutador, de: Vector3, dir: Vector3, mira: float) -> void:
	var k := l.atual
	if k < 0 or l.espera > 0 or l.recarga > 0:
		return
	if l.balas[k] <= 0:
		recarregar(l)
		return
	var a: Dictionary = ARMAS[l.armas[k]]
	l.balas[k] -= 1
	l.espera = a.cad
	if l == eu:
		curando = 0.0
		cam_alto += 0.006
	var boca := l.pos + Vector3(0, 1.25 if not l.deitado else 0.4, 0) + Basis(Vector3.UP, l.giro) * Vector3(0.12, 0, -1.0)
	var longe := 0.0 if l == eu else l.pos.distance_to(eu.pos)
	if longe < 90.0:
		tocar_som("t_" + l.armas[k], -longe * 0.3 - (0.0 if l == eu else 4.0))
	_clarao(boca)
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
		var ponto := de + d * fim
		if n == 0 or n == 3:
			_rastro(boca, ponto)
		if quem:
			var cabeca: bool = not quem.deitado and ponto.y > quem.pos.y + _altura_corpo(quem) - 0.3
			var dano: float = a.dano * (1.7 if cabeca else 1.0)
			if l != eu:
				dano *= [0.35, 0.55, 0.8][int(perfil.dificuldade)]
			if cabeca and quem.capacete > 0.0:
				quem.capacete = maxf(0.0, quem.capacete - dano * 0.6)
				dano *= 0.65
			if l == eu:
				hud.acerto(cabeca)
				dano_partida += dano
				_numero(ponto, int(dano), cabeca)
			ferir(quem, dano, l)
		elif fim < a.alc:
			_ferir_barreira(ponto, a.dano)


func _clarao(p: Vector3) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.1
	s.height = 0.2
	s.radial_segments = 6
	s.rings = 3
	m.mesh = s
	m.material_override = M.mat(Color("ffc24a"), true)
	add_child(m)
	m.position = p
	get_tree().create_timer(0.04).timeout.connect(m.queue_free)


func _numero(p: Vector3, v: int, cabeca: bool) -> void:
	var t := Label3D.new()
	t.text = str(v)
	t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t.no_depth_test = true
	t.fixed_size = true
	t.pixel_size = 0.0011
	t.font_size = 34
	t.outline_size = 8
	t.modulate = Color("ff5040") if cabeca else Color("ffe14a")
	add_child(t)
	t.position = p + Vector3(randf_range(-0.3, 0.3), 0.3, 0)
	var tw := create_tween()
	tw.tween_property(t, "position:y", t.position.y + 0.9, 0.6)
	tw.tween_callback(t.queue_free)


func _rastro(de: Vector3, ate: Vector3) -> void:
	if de.distance_to(ate) < 0.5:
		return
	var m := MeshInstance3D.new()
	var c := BoxMesh.new()
	c.size = Vector3(0.03, 0.03, de.distance_to(ate))
	m.mesh = c
	m.material_override = M.mat(Color("ffe08a"), true)
	add_child(m)
	m.look_at_from_position((de + ate) / 2, ate, Vector3.UP if absf((ate - de).normalized().y) < 0.99 else Vector3.RIGHT)
	get_tree().create_timer(0.05).timeout.connect(m.queue_free)


func ferir(l: Lutador, dano: float, de: Lutador = null) -> void:
	if not l.vivo or not rodando:
		return
	if l.colete > 0.0 and de:
		var tira := minf(l.colete, dano * 0.45)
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
		if l.gelos > 0 and l.vida < 70.0 and randf() < 0.2:
			var v := de.pos - l.pos
			barrar(l, atan2(-v.x, -v.z))
	if l.vida <= 0.0:
		_morrer(l, de)


func _morrer(l: Lutador, de: Lutador) -> void:
	var lugar := vivos()
	l.vivo = false
	l.vida = 0.0
	l.morto_t = 7.0
	l.deitado = false
	if l.paraq:
		l.paraq.queue_free()
		l.paraq = null
	for k in 3:
		if l.armas[k] != "":
			_soltar_item(l.armas[k], l.pos + Vector3(k - 1.0, 0.05, 0.3), l.balas[k])
	if l.kits > 0:
		_soltar_item("kit", l.pos + Vector3(0, 0.05, 1.0))
	l.atual = -1
	l.armas = ["", "", ""]
	_empunhar(l)
	hud.abate(("%s eliminou %s" % [de.nome, l.nome]) if de else "%s ficou na zona" % l.nome, de == eu)
	if de == eu:
		abates_partida += 1
		tocar_som("golpe")
		if not treino:
			perfil.abates = int(perfil.abates) + 1
	if l == eu:
		tocar_som("ai")
		_fim(lugar)
	elif treino:
		_renascer(l)
	elif eu.vivo and vivos() == 1:
		tocar_som("vitoria")
		_fim(1)


func _renascer(l: Lutador) -> void:
	await get_tree().create_timer(3.0).timeout
	if rodando and treino and l in lutadores:
		l.vivo = true
		l.vida = 100.0
		l.no.visible = true


func _fim(lugar: int) -> void:
	rodando = false
	mirando = false
	if eu:
		eu.no.visible = true
	var ganhou := 0
	if not treino:
		perfil.partidas = int(perfil.partidas) + 1
		if lugar == 1:
			perfil.vitorias = int(perfil.vitorias) + 1
		ganhou = 40 + abates_partida * 25 + (TOTAL - lugar) * 6 + (150 if lugar == 1 else 0)
		perfil.xp = int(perfil.xp) + ganhou
		salvar_perfil()
	hud.mostrar_fim(lugar, abates_partida, int(dano_partida), ganhou)


# ---------- movimento ----------

func _mover(l: Lutador, passo: Vector3, delta: float, pular := false) -> bool:
	var bateu := false
	for eixo in [Vector3(passo.x, 0, 0), Vector3(0, 0, passo.z)]:
		var p: Vector3 = l.pos + eixo
		# o jogador entra na água e sai quando quiser; bot só anda para o raso
		var fundo: float = ilha.altura(p.x, p.z)
		if absf(p.x) > Ilha.LADO / 2 - 2 or absf(p.z) > Ilha.LADO / 2 - 2 or (l != eu and fundo < -0.6 and fundo < ilha.altura(l.pos.x, l.pos.z)):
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
	if l.estado == "queda" and l.pos.y - chao < 40.0:
		l.estado = "paraquedas"
		l.paraq = M.paraquedas()
		l.no.add_child(l.paraq)
		l.paraq.scale = Vector3(0.1, 0.4, 0.1)
		create_tween().tween_property(l.paraq, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var vel := 19.0 if l.estado == "queda" else 10.0
	l.pos += para * vel * delta
	l.vy = -26.0 if l.estado == "queda" else -8.5
	l.pos.y += l.vy * delta
	if l.pos.y <= chao:
		l.pos.y = chao
		l.vy = 0.0
		l.estado = "chao"
		if l.paraq:
			l.paraq.queue_free()
			l.paraq = null
		var r := 1.0
		var base := l.pos
		while ilha.bloqueado(l.pos, 0.35) and r < 16.0:
			l.pos = base + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
			l.pos.y = maxf(ilha.altura(l.pos.x, l.pos.z), 0.0)
			r += 0.3


func _animar(l: Lutador, delta: float) -> void:
	l.no.position = l.pos
	l.no.rotation.y = l.giro
	# quem está longe é animado menos vezes e não faz sombra (tira o lag)
	if l != eu:
		var d := l.pos.distance_to(eu.pos)
		l.no.visible = d < 170.0 and (l.vivo or l.morto_t > 0.0)
		var malha: MeshInstance3D = B.parte(l.no, "mi")
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < 30.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.parado_t += delta
		var espera := 0.0 if d < 35.0 else (0.06 if d < 80.0 else 0.16)
		if not l.no.visible or l.parado_t < espera:
			return
		delta = l.parado_t
		l.parado_t = 0.0
	var v := (l.pos - l.antes) / maxf(delta, 0.001)
	l.antes = l.pos
	var local := Basis(Vector3.UP, -l.giro) * v
	var pose := "pe"
	if not l.vivo:
		pose = "morto"
	elif l.estado == "queda":
		pose = "queda"
	elif l.estado == "paraquedas":
		pose = "paraquedas"
	elif l.pos.y > maxf(ilha.altura(l.pos.x, l.pos.z), -0.5) + 0.25:
		pose = "ar"
	elif l.deitado:
		pose = "deitado"
	elif l.agacha:
		pose = "agachado"
	l.soco = maxf(0.0, l.soco - delta)
	B.posar(l.no, {
		"anda": Vector2(local.x, -local.z) if l.estado == "chao" and l.vivo else Vector2.ZERO,
		"pose": pose, "tempo": tempo + l.salta_em * 10.0, "soco": l.soco, "soco_lado": l.soco_lado,
		"arma": ARMAS[l.armas[l.atual]].tipo if l.atual >= 0 and l.estado == "chao" and l.vivo else "",
		"recarga": l.recarga > 0.0, "cura": l == eu and curando > 0.0,
		"alto": cam_alto if l == eu else 0.0, "atira": l.espera > 0.0,
		"mira": l == eu and (mirando or hud.atirando)}, delta)


func _fora_da_zona(p: Vector3) -> bool:
	return not treino and Vector2(p.x, p.z).distance_to(centro) > raio


# ---------- bots ----------

func _ve(l: Lutador, o: Lutador) -> bool:
	var de := l.pos + Vector3(0, 1.5, 0)
	var ate := o.pos + Vector3(0, _altura_corpo(o) * 0.7, 0)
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
	if treino:
		return
	l.pensar -= delta
	if l.pensar <= 0.0:
		l.pensar = randf_range(0.5, 0.9)
		_bot_decide(l)
	var andar := Vector3.ZERO
	var brigando := l.alvo != null and l.alvo.vivo and l.alvo.estado == "chao"
	if brigando:
		var v := l.alvo.pos - l.pos
		var d := v.length()
		l.giro = lerp_angle(l.giro, atan2(-v.x, -v.z), delta * 8.0)
		var frente := -1.0 if d > (22.0 if l.atual >= 0 else 1.4) else (0.6 if d < 6.0 and l.atual >= 0 else 0.0)
		andar = Basis(Vector3.UP, l.giro) * Vector3(l.lado if l.atual >= 0 else 0.0, 0, frente)
		l.reacao -= delta
		if l.reacao <= 0.0:
			if l.atual < 0:
				if d < 1.8:
					socar(l)
			elif d < ARMAS[l.armas[l.atual]].alc:
				var de := l.pos + Vector3(0, 1.4, 0)
				var ate := l.alvo.pos + Vector3(0, _altura_corpo(l.alvo) * 0.6, 0)
				_atirar(l, de, (ate - de).normalized(), 1.0 + [3.2, 2.0, 1.1][int(perfil.dificuldade)])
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
		if _mover(l, andar.normalized() * (3.0 if brigando and l.atual >= 0 else 5.0) * delta, delta):
			l.desvio = 0.7
			if randf() < 0.05:
				l.lado = -l.lado
	else:
		_mover(l, Vector3.ZERO, delta)


func _bot_decide(l: Lutador) -> void:
	var armado := l.atual >= 0
	if armado and l.balas[l.atual] == 0:
		recarregar(l)
		if l.reserva[l.atual] == 0:
			l.reserva[l.atual] = ARMAS[l.armas[l.atual]].pente
	if l.vida < 50.0 and l.kits > 0 and (l.alvo == null or randf() < 0.2):
		l.kits -= 1
		l.vida = minf(100.0, l.vida + 60.0)
	l.lado = [-1.0, 1.0].pick_random()
	l.agacha = armado and l.alvo != null and randf() < 0.2
	var achou: Lutador = null
	var melhor: float = [30.0, 42.0, 56.0][int(perfil.dificuldade)] if armado else 4.0
	for o in lutadores:
		if o != l and o.vivo and o.estado == "chao":
			var d := l.pos.distance_to(o.pos) * (1.8 if o.deitado else 1.0)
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
	var dist := 55.0 if not armado else 18.0
	for i in itens:
		if not armado and not ARMAS.has(i.tipo):
			continue
		if ARMAS.has(i.tipo) and i.tipo != "pistola" and l.armas[0] != "" and l.armas[1] != "":
			continue
		if ARMAS.has(i.tipo) and i.tipo == "pistola" and l.armas[2] != "":
			continue
		if i.tipo == "kit" and l.kits >= maximo(l) or i.tipo == "gelo" and l.gelos >= maximo(l):
			continue
		if i.tipo == "colete" and l.colete >= 70.0 or i.tipo == "capacete" and l.capacete >= 40.0 or i.tipo == "mochila" and l.mochila >= 2:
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
	if correndo_travado and j.length() < 0.2:
		j = Vector2(0, -1)
	var mov := Basis(Vector3.UP, cam_giro) * Vector3(j.x, 0, j.y)
	if eu.estado == "aviao":
		if aviao_t > 0.88:
			saltar(eu)
		return
	if eu.estado != "chao":
		eu.giro = cam_giro
		_cair(eu, mov, delta)
		return
	var vel := 6.4 if j.y < -0.9 and not mirando else 4.6
	if eu.deitado:
		vel = 1.3
	elif eu.agacha:
		vel = 2.6
	elif mirando or (hud.atirando and eu.atual >= 0):
		vel = 3.2
	if curando > 0.0:
		vel = minf(vel, 1.8)
		curando -= delta
		if curando <= 0.0 and eu.kits > 0:
			eu.kits -= 1
			eu.vida = minf(100.0, eu.vida + 60.0)
			tocar_som("comer")
	var pular: bool = hud.pulou
	hud.pulou = false
	if pular and (eu.agacha or eu.deitado):
		eu.agacha = false
		eu.deitado = false
		pular = false
	var fase_antes := eu.passo
	eu.passo += mov.length() * vel * delta
	_mover(eu, mov * vel * delta, delta, pular)
	if pular:
		tocar_som("pulo", -8)
	if mov.length() > 0.3 and int(fase_antes / 1.9) != int(eu.passo / 1.9) and not eu.deitado and not eu.agacha:
		tocar_som("passo", -13)
	if hud.atirando or mirando or eu.atual >= 0 or eu.deitado:
		eu.giro = lerp_angle(eu.giro, cam_giro, minf(1.0, delta * 18.0))
	elif mov.length() > 0.1:
		eu.giro = lerp_angle(eu.giro, atan2(-mov.x, -mov.z), delta * 12.0)
	var dir := -camera.global_basis.z
	var de := camera.global_position + dir * camera.global_position.distance_to(eu.pos + Vector3(0, 1.5, 0))
	if not hud.atirando and gatilho <= 0.0:
		travado = null
	if eu.atual < 0:
		gatilho = 0.0
		if hud.atirando:
			eu.giro = cam_giro
			socar(eu)
	else:
		var auto: bool = ARMAS[eu.armas[eu.atual]].auto
		# armas de um tiro esperam um instante: dá para puxar o dedo para a cabeça
		if hud.atirando and not auto and gatilho <= 0.0 and eu.espera <= 0.0:
			gatilho = 0.11
		var dispara: bool = hud.atirando and auto
		if gatilho > 0.0:
			gatilho -= delta
			dispara = gatilho <= 0.0
		if hud.atirando or gatilho > 0.0 or dispara:
			travado = _alvo_da_mira(de, dir)
			if travado:
				dir = _puxar_mira(de, travado, delta)
		if dispara:
			var esp := 0.4 if mirando else (0.6 if eu.agacha or eu.deitado else 1.0)
			_atirar(eu, de, dir, esp * (0.35 if travado else 1.0))
			if not auto:
				hud.atirando = false
	perto = {}
	for i in itens.duplicate():
		if eu.pos.distance_to(i.pos) < 1.7:
			if _pegar(eu, i):
				tocar_som("pegar", -4)
				if ARMAS.has(i.tipo) and eu.atual < 0:
					hud.avisar("Toca no quadrado da arma para equipar")
			elif ARMAS.has(i.tipo):
				perto = i


# auxílio de mira: pega o inimigo visível mais perto do meio da tela
func _alvo_da_mira(de: Vector3, dir: Vector3) -> Lutador:
	var quem: Lutador = null
	var menor := 0.15
	for o in lutadores:
		if o != eu and o.vivo and o.estado != "aviao":
			var v := o.pos + Vector3(0, _altura_corpo(o) * 0.66, 0) - de
			var d := v.length()
			var ang := dir.angle_to(v)
			if o == travado:   # quem já está grudado não solta fácil
				ang *= 0.4
			if ang < menor and d < 90.0 and ilha.alcance(de, v / d, d) >= d - 0.6:
				menor = ang
				quem = o
	return quem


# gruda assim que o dedo encosta no botão, antes de começar a puxar
func travar() -> void:
	travado = null
	if eu and eu.atual >= 0 and eu.estado == "chao":
		var dir := -camera.global_basis.z
		var de := camera.global_position + dir * camera.global_position.distance_to(eu.pos + Vector3(0, 1.5, 0))
		travado = _alvo_da_mira(de, dir)


# gruda no peito; arrastando o botão de tiro para cima a mira sobe até a cabeça ("capa").
# Puxar demais passa por cima.
func _puxar_mira(de: Vector3, o: Lutador, delta: float) -> Vector3:
	var k: float = hud.puxada / 55.0
	var alto := lerpf(0.66, 0.93, minf(k, 1.0)) + maxf(0.0, k - 3.0) * 0.12
	var ponto := o.pos + Vector3(0, _altura_corpo(o) * alto, 0)
	var v := ponto - camera.global_position
	var f := 1.0 - exp(-delta * 14.0)
	cam_giro = lerp_angle(cam_giro, atan2(-v.x, -v.z), f)
	cam_alto = lerpf(cam_alto, atan2(v.y, Vector2(v.x, v.z).length()), f)
	eu.giro = cam_giro
	return (ponto - de).normalized()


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
	anel.position = Vector3(centro.x, 35, centro.y)
	anel.scale = Vector3(raio, 90, raio)
	var dano: float = FASES[mini(fase, FASES.size() - 1)][3]
	for l in lutadores:
		if l.vivo and l.estado == "chao" and _fora_da_zona(l.pos):
			ferir(l, dano * delta)
			if not rodando:
				return


# só algumas armas têm o botão de mira
func tem_mira() -> bool:
	return eu != null and eu.atual >= 0 and eu.armas[eu.atual] in ["smg", "rifle", "sniper"]


func luneta() -> bool:
	return mirando and eu != null and eu.atual >= 0 and eu.armas[eu.atual] in ["rifle", "sniper", "smg"] and eu.estado == "chao"


func _camera(k: float) -> void:
	var b := Basis.from_euler(Vector3(cam_alto, cam_giro, 0))
	if eu.estado == "aviao":
		camera.position = aviao.position + b * Vector3(0, 0, 24)
		camera.look_at(aviao.position + Vector3(0, 0.5, 0))
		camera.fov = 68.0
		return
	var alt := 0.75 if eu.deitado else (1.35 if eu.agacha else 1.8)
	var olho := eu.pos + Vector3(0, alt, 0)
	var desl := Vector3(0.75 if mirando else 1.0, 0.2, 2.1 if mirando else 3.1)
	if eu.estado == "queda":
		desl = Vector3(0, 0.6, 5.2)
		olho = eu.pos + Vector3(0, 1.0, 0)
	elif eu.estado != "chao":
		desl = Vector3(0, 1.2, 8.5)
		olho = eu.pos + Vector3(0, 2.2, 0)
	var sniper: bool = eu.atual >= 0 and eu.armas[eu.atual] == "sniper"
	if luneta():
		camera.position = eu.pos + Vector3(0, alt - 0.2, 0) + Basis(Vector3.UP, cam_giro) * Vector3(0, 0, -0.4)
	else:
		var v := b * desl
		var d := v.length()
		var livre: float = ilha.alcance(olho, v / d, d)
		camera.position = olho + v / d * (d if livre >= d else maxf(livre - 0.3, 0.3))
	camera.rotation = Vector3(cam_alto, cam_giro, 0)
	eu.no.visible = not luneta() and camera.position.distance_to(olho) > 0.8
	camera.fov = lerpf(camera.fov, (18.0 if sniper else 36.0) if mirando else (84.0 if eu.estado == "queda" else 68.0), minf(1.0, k * 1.4))


func olhar(rel: Vector2) -> void:
	var s := 0.0058 * float(perfil.sens)
	if mirando:
		s = 0.0058 * float(perfil.sens_mira) * camera.fov / 68.0 * 1.5
	if travado:   # grudado: o dedo para cima puxa a mira, não a câmera
		rel = Vector2(rel.x * 0.6, 0.0)
	cam_giro -= rel.x * s
	cam_alto = clampf(cam_alto - rel.y * s, -1.25, 0.7)


# se o celular não aguentar, baixa os gráficos sozinho
func _medir_lag(real: float) -> void:
	if foto != "" or not perfil.auto or int(perfil.graficos) == 0 or not rodando:
		lento_t = 0.0
		return
	lento_t = lento_t + real if Engine.get_frames_per_second() < 32 else maxf(0.0, lento_t - real)
	if lento_t > 5.0:
		lento_t = 0.0
		perfil.graficos = int(perfil.graficos) - 1
		salvar_perfil()
		aplicar_graficos()
		hud.avisar("Gráficos ajustados para rodar mais liso")


func _process(delta: float) -> void:
	_medir_lag(delta)
	delta = minf(delta, 0.05)
	tempo += delta
	for i in itens:
		if eu and not palco.visible:
			i.no.visible = i.pos.distance_squared_to(camera.position) < 3600.0
			if not i.no.visible:
				continue
		var g: Node3D = i.no.get_meta("giro")
		g.rotation.y = tempo * 1.4
		g.position.y = 0.5 + sin(tempo * 2.5 + i.pos.x) * 0.08
	if palco.visible:
		if boneco_lobby:
			boneco_lobby.rotation.y = PI + sin(tempo * 0.4) * 0.25
			B.posar(boneco_lobby, {"tempo": tempo, "pose": "pe"}, delta)
		vitrine.rotation.y += delta * 0.8
		return
	if not rodando or not eu:
		return
	if aviao:
		aviao_t += delta / 26.0
		aviao.position = aviao_de.lerp(aviao_ate, aviao_t) + Vector3(0, sin(tempo * 1.3) * 0.25, 0)
		for h in aviao.get_meta("helices"):
			h.rotate_z(delta * 28.0)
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
		if l.recarga > 0.0 and l.atual >= 0:
			l.recarga -= delta
			if l.recarga <= 0.0:
				var k := l.atual
				var falta: int = mini(ARMAS[l.armas[k]].pente - l.balas[k], l.reserva[k])
				l.balas[k] += falta
				l.reserva[k] -= falta
		if l.estado == "aviao":
			if l != eu and l.vivo:
				_bot(l, delta)
			continue
		if l.vivo and l != eu:
			_bot(l, delta)
		if not l.vivo:
			l.morto_t -= delta
			l.no.visible = l.morto_t > 0.0
			if not l.no.visible:
				continue
		_animar(l, delta)
	if not rodando:
		return
	if not treino:
		_zona(delta)
	_camera(minf(1.0, delta * 10.0))


func _notification(que: int) -> void:
	if (que == NOTIFICATION_APPLICATION_PAUSED or que == NOTIFICATION_WM_GO_BACK_REQUEST) and hud and rodando:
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
			atualizacao = Atualizacao.new()
			atualizacao.h = hud
			atualizacao.dados = v
			atualizacao.hide()
			hud.add_child(atualizacao)
			atualizacao.montar()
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
	perfil.hud = {}
	await _esperar(1.0)
	await _tirar("01-lobby")
	hud.mostrar_config()
	await _tirar("02-config")
	hud.editar_hud()
	await _tirar("03-editor")
	hud.mostrar_arsenal()
	await _esperar(0.3)
	await _tirar("04-arsenal")
	treino = true
	comecar()
	await _esperar(1.0)
	for t in ["rifle", "sniper", "pistola", "colete", "capacete", "mochila", "gelo"]:
		_soltar_item(t, eu.pos)
		await _esperar(0.2)
	print("PEGOU=", eu.armas, " atual=", eu.atual, " gelos=", eu.gelos)
	await _esperar(0.5)
	await _tirar("05-desarmado")
	escolher(0)
	await _esperar(0.6)
	await _tirar("06-armado")
	cam_giro += 1.7
	eu.atual = 0
	await _esperar(0.3)
	var guardado := eu.giro
	await _esperar(0.3)
	await _tirar("06b-lado")
	print("GIRO=", guardado, " cam=", cam_giro)
	cam_giro -= 1.7
	var o: Lutador = lutadores[3]
	eu.pos = Vector3(o.pos.x, ilha.altura(o.pos.x, o.pos.z + 12), o.pos.z + 12)
	for i in 5:
		await _esperar(0.3)
		var v := o.pos + Vector3(0, 1.0, 0) - camera.global_position
		cam_giro = atan2(-v.x, -v.z)
		cam_alto = atan2(v.y, Vector2(v.x, v.z).length())
	hud.atirando = true
	await _esperar(0.4)
	await _tirar("07-tiro")
	hud.atirando = false
	print("ALVO_VIDA=", o.vida)
	mirando = true
	await _esperar(0.6)
	await _tirar("08-luneta")
	mirando = false
	barrar(eu, cam_giro)
	eu.agacha = true
	await _esperar(0.6)
	await _tirar("09-barreira")
	eu.agacha = false
	eu.deitado = true
	await _esperar(0.6)
	cam_giro += 1.2
	await _esperar(0.3)
	await _tirar("10-deitado")
	eu.deitado = false
	hud.abrir_mochila()
	await _tirar("11-mochila")
	hud.fechar_janela()
	escolher(0)
	hud.direcao = Vector2(0, -1)
	cam_giro = 1.57
	await _esperar(0.45)
	await _tirar("12-correndo")
	hud.direcao = Vector2.ZERO
	treino = false
	comecar()
	await _esperar(5.0)
	await _tirar("13-aviao")
	print("DESENHOS_AVIAO=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	saltar(eu)
	await _esperar(1.0)
	cam_alto = -0.35
	await _tirar("14-queda")
	while eu.estado == "queda":
		await _esperar(0.25)
	await _esperar(0.8)
	await _tirar("14b-paraquedas")
	while eu.estado != "chao":
		await _esperar(1.0)
	await _esperar(1.0)
	await _tirar("15-chao")
	print("DESENHOS_CHAO=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	for v in [[0, Vector2(2, 8), 0.0], [1, Vector2(-105, -35), 0.0], [3, Vector2(-85, 120), 0.0]]:
		eu.pos = Vector3(v[1].x, ilha.altura(v[1].x, v[1].y), v[1].y)
		cam_giro = v[2]
		cam_alto = -0.12
		await _esperar(0.5)
		await _tirar("16-lugar%d" % v[0])
	Engine.time_scale = 8.0
	var voltas := 0
	while rodando and voltas < 90:
		eu.vida = 100000.0
		eu.pos = Vector3(centro.x, ilha.altura(centro.x, centro.y) + 45.0, centro.y)
		eu.estado = "paraquedas"
		await _esperar(5.0)
		voltas += 1
		if voltas % 8 == 0:
			print("t=", voltas * 5, " vivos=", vivos(), " fase=", fase)
	Engine.time_scale = 1.0
	print("FIM vivos=", vivos(), " rodando=", rodando)
	if rodando:
		_fim(vivos())
	await _tirar("17-fim")
	print("CAPTURAS OK")
	RenderingServer.render_loop_enabled = true
	get_tree().quit()
