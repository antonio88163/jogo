extends Node3D

const M = preload("res://modelos.gd")
const I = preload("res://itens.gd")
const Mundo = preload("res://mundo.gd")
const HUD = preload("res://hud.gd")
const Versao = preload("res://versao.gd")
const MARCA := "user://abrindo"
const REPO := "https://github.com/antonio88163/jogo/"
const PASTA := "user://mundos"
const DIA := 420.0
const ALCANCE := 4.5

var mundo: Node3D
var hud: CanvasLayer
var jogador: Node3D
var camera: Camera3D
var sol: DirectionalLight3D
var ambiente: Environment
var ceu: ProceduralSkyMaterial
var nuvens: Node3D
var lanterna: OmniLight3D

var arquivo := ""
var nome_mundo := ""
var inv := {}
var barra := ["", "", "", "", "", ""]
var selecionado := 0
var vida := 100.0
var fome := 100.0
var dia := 1
var hora := 0.08
var mortos := 0
var cama := Vector3.ZERO

var rodando := false
var vel := Vector3.ZERO
var no_chao := false
var na_agua := false
var golpe := 0.0
var passo := 0.0
var cam_giro := PI
var cam_alto := 0.42
var cam_dist := 6.5
var alvo_bloco := Vector3i.ZERO
var quebrando := 0.0
var tem_alvo := false
var rachadura: MeshInstance3D
var marcador: MeshInstance3D
var bichos := []
var passaros := []
var proximo_bicho := 45.0
var tempo_salvar := 20.0
var link_novo := ""
var foto := ""
var tocadores := []
var ambiente_som: AudioStreamPlayer
var sons := {}
var batida := 0.0


func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foto="):
			foto = a.trim_prefix("--foto=")
	DirAccess.make_dir_recursive_absolute(PASTA)
	_audio()
	_ceu()
	# se fechou na abertura da última vez, abre no modo seguro (mais simples)
	var seguro := FileAccess.file_exists(MARCA)
	FileAccess.open(MARCA, FileAccess.WRITE)
	mundo = Mundo.new()
	if seguro:
		mundo.sem_threads = true
		mundo.raio = 2
	add_child(mundo)
	jogador = M.pessoa()
	add_child(jogador)
	lanterna = OmniLight3D.new()
	lanterna.omni_range = 8.0
	lanterna.light_color = Color("ffd8a0")
	lanterna.position = Vector3(0, 2.0, 0.6)
	jogador.add_child(lanterna)
	camera = Camera3D.new()
	camera.fov = 65.0
	camera.far = 120.0
	add_child(camera)
	_marcadores()
	hud = HUD.new()
	hud.jogo = self
	add_child(hud)
	hud.montar()
	# mundo de fundo do menu
	var t0 := Time.get_ticks_msec()
	mundo.novo(2026, 0, {})
	jogador.position = _lugar_seguro(8, 8)
	mundo.preparar(jogador.position)
	cama = jogador.position
	menu_inicial()
	_hora()
	_camera(1.0)
	_procurar_atualizacao()
	print("INICIO_MS=", Time.get_ticks_msec() - t0)
	if seguro:
		sol.shadow_enabled = false
	_abriu()
	_medir()
	if foto != "":
		_fotografar()


func _exit_tree() -> void:
	mundo.esperar()


func _abriu() -> void:
	await get_tree().create_timer(6.0).timeout
	DirAccess.remove_absolute(MARCA)


# mede os quadros pelo relógio e baixa a qualidade sozinho em aparelho fraco
func _medir() -> void:
	var nivel := 0
	if "swiftshader" in RenderingServer.get_video_adapter_name().to_lower():
		nivel = 2  # sem placa de vídeo (celular virtual de teste)
		_qualidade(nivel)
	while is_inside_tree():
		var quadros := Engine.get_frames_drawn()
		var antes := Time.get_ticks_msec()
		await get_tree().create_timer(8.0).timeout
		var fps := (Engine.get_frames_drawn() - quadros) * 1000.0 / maxf(1.0, Time.get_ticks_msec() - antes)
		print("FPS=", snappedf(fps, 0.1), " qualidade=", nivel)
		if fps < 24.0 and nivel < 2 and foto == "" and not get_tree().paused:
			nivel += 1
			_qualidade(nivel)


func _qualidade(nivel: int) -> void:
	sol.shadow_enabled = nivel == 0
	if nivel == 2:
		mundo.raio = 2
		camera.far = 70.0


# ---------- som ----------

func _audio() -> void:
	for nome in ["madeira", "rocha", "terra", "quebrar", "passo", "agua", "pulo", "gosma", "sombra", "javali", "passaros", "grilos",
			"golpe", "ar", "ai", "comer", "colocar", "pegar", "nivel", "dia", "noite"]:
		sons[nome] = load("res://sons/%s.wav" % nome)
	for nome in ["dia", "noite", "passaros", "grilos"]:
		var s: AudioStreamWAV = sons[nome]
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		tocadores.append(p)
	for n in 2:
		var p := AudioStreamPlayer.new()
		add_child(p)
		p.volume_db = -12.0 if n == 0 else -4.0
		if n == 0:
			p.stream = sons.dia
			p.play()
			p.name = "musica"
		else:
			ambiente_som = p


func _clima(noite: bool) -> void:
	var musica: AudioStreamPlayer = get_node("musica")
	var m = sons.noite if noite else sons.dia
	var a = sons.grilos if noite else sons.passaros
	if musica.stream != m:
		musica.stream = m
		musica.play()
	if ambiente_som.stream != a:
		ambiente_som.stream = a
		ambiente_som.play()


func som(nome: String, volume := 0.0) -> void:
	for p in tocadores:
		if not p.playing:
			p.stream = sons[nome]
			p.volume_db = volume
			p.pitch_scale = randf_range(0.88, 1.12)
			p.play()
			return


# ---------- céu ----------

func _ceu() -> void:
	ceu = ProceduralSkyMaterial.new()
	ceu.sun_angle_max = 6.0
	var sky := Sky.new()
	sky.sky_material = ceu
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var we := WorldEnvironment.new()
	ambiente = Environment.new()
	ambiente.background_mode = Environment.BG_SKY
	ambiente.sky = sky
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	ambiente.fog_enabled = true
	ambiente.fog_mode = Environment.FOG_MODE_DEPTH
	ambiente.fog_depth_begin = 34.0
	ambiente.fog_depth_end = 66.0
	ambiente.fog_sky_affect = 0.0
	we.environment = ambiente
	add_child(we)
	sol = DirectionalLight3D.new()
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 32.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sol)
	nuvens = Node3D.new()
	add_child(nuvens)
	for i in 12:
		var centro := Vector3(randf_range(-60, 60), randf_range(50, 56), randf_range(-60, 60))
		for k in 4:
			var p := M.bola(nuvens, randf_range(2.0, 3.6), centro + Vector3(k * 2.8 - 4, randf_range(-0.5, 0.5), randf_range(-1.5, 1.5)), Color(1, 1, 1, 0.75), Vector3(1.3, 0.55, 1))
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _marcadores() -> void:
	var m := ImmediateMesh.new()
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(0.05, 0.05, 0.05)
	m.surface_begin(Mesh.PRIMITIVE_LINES, mm)
	var q := []
	for i in 8:
		q.append(Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) * 1.01 - Vector3.ONE * 0.005)
	for i in 8:
		for bit in [1, 2, 4]:
			if not i & bit:
				m.surface_add_vertex(q[i])
				m.surface_add_vertex(q[i | bit])
	m.surface_end()
	marcador = MeshInstance3D.new()
	marcador.mesh = m
	add_child(marcador)
	rachadura = MeshInstance3D.new()
	var rm := StandardMaterial3D.new()
	rm.albedo_texture = load("res://img/atlas.png")
	rm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rachadura.material_override = rm
	add_child(rachadura)
	marcador.visible = false
	rachadura.visible = false


func _malha_rachadura(estagio: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := 20 + estagio
	var u0 := Vector2(t % 8, t / 8) * Vector2(0.125, 0.25)
	for face in Mundo.FACES:
		var tx := [Vector2(0, 0), Vector2(0.125, 0), Vector2(0.125, 0.25), Vector2(0, 0.25)]
		for k in [0, 1, 2, 0, 2, 3]:
			v.append((face[1][k] - Vector3.ONE * 0.5) * 1.012 + Vector3.ONE * 0.5)
			uv.append(u0 + tx[k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ---------- menus e mundos ----------

func menu_inicial() -> void:
	rodando = false
	var col: VBoxContainer = hud.limpar_menu("MUNDO BRUTO", "Explora, cava, constrói e sobrevive")
	hud.botao(col, "JOGAR", Color("2f7a3a"), menu_mundos)
	hud.botao(col, "CRIAR MUNDO NOVO", Color("2a5a8a"), menu_criar)
	hud.rodape()


func _lista_mundos() -> Array:
	var lista := []
	for f in DirAccess.get_files_at(PASTA):
		if f.ends_with(".json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string(PASTA + "/" + f))
			if d is Dictionary:
				lista.append([PASTA + "/" + f, d])
	lista.sort_custom(func(a, b): return a[1].get("usado", 0) > b[1].get("usado", 0))
	return lista


func menu_mundos() -> void:
	var lista := _lista_mundos()
	if lista.is_empty():
		menu_criar()
		return
	var col: VBoxContainer = hud.limpar_menu("MEUS MUNDOS")
	var rolo := ScrollContainer.new()
	rolo.custom_minimum_size = Vector2(520, mini(lista.size(), 4) * 76)
	rolo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(rolo)
	var itens := VBoxContainer.new()
	itens.add_theme_constant_override("separation", 10)
	rolo.add_child(itens)
	for m in lista:
		var linha := HBoxContainer.new()
		itens.add_child(linha)
		var b: Button = hud.botao(linha, "%s  •  dia %d" % [m[1].nome, m[1].get("dia", 1)], Color("2f7a3a"), abrir_mundo.bind(m[0]), Vector2(428, 66))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		hud.botao(linha, "X", Color("8a3030"), menu_apagar.bind(m[0], m[1].nome), Vector2(66, 66))
	hud.botao(col, "CRIAR MUNDO NOVO", Color("2a5a8a"), menu_criar)
	hud.botao(col, "VOLTAR", Color("454b58"), menu_inicial)


func menu_apagar(caminho: String, nome: String) -> void:
	var col: VBoxContainer = hud.limpar_menu("APAGAR?", "O mundo \"%s\" some pra sempre." % nome)
	hud.botao(col, "SIM, APAGAR", Color("8a3030"), func():
		DirAccess.remove_absolute(caminho)
		menu_mundos())
	hud.botao(col, "NÃO", Color("454b58"), menu_mundos)


func menu_criar() -> void:
	var col: VBoxContainer = hud.limpar_menu("CRIAR MUNDO", "Dá um nome e escolhe o tipo")
	var campo := LineEdit.new()
	campo.placeholder_text = "Nome do mundo"
	campo.max_length = 18
	campo.custom_minimum_size = Vector2(500, 62)
	campo.add_theme_font_size_override("font_size", 26)
	col.add_child(campo)
	for t in [["CONTINENTE  (terra e mar)", 0, Color("2f7a3a")], ["ILHAS  (muito mar)", 1, Color("1f6d80")], ["MONTANHAS  (cavernas)", 2, Color("6a5640")]]:
		hud.botao(col, t[0], t[2], func():
			var nome := campo.text.strip_edges()
			criar_mundo(nome if nome != "" else "Mundo %d" % (_lista_mundos().size() + 1), t[1]))
	hud.botao(col, "VOLTAR", Color("454b58"), menu_inicial)


func _limpar_partida() -> void:
	for b in bichos:
		b.no.queue_free()
	bichos.clear()
	for p in passaros:
		p.no.queue_free()
	passaros.clear()
	quebrando = 0.0
	rachadura.visible = false
	marcador.visible = false


func _lugar_seguro(x: int, z: int) -> Vector3:
	# procura terra firme perto do ponto
	for r in range(0, 600, 6):
		for d in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r), Vector2i(r, r), Vector2i(-r, -r)]:
			var h: int = mundo.altura(x + d.x, z + d.y)
			if h > Mundo.MAR + 1 and h < 30:
				return Vector3(x + d.x + 0.5, h + 1.0, z + d.y + 0.5)
	return Vector3(x, mundo.ALTO - 2, z)


# lugar perto sem copa de árvore em cima, pra câmera não nascer dentro das folhas
func _ceu_aberto(p: Vector3) -> Vector3:
	for r in range(0, 15):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x := floori(p.x) + dx
				var z := floori(p.z) + dz
				var h: int = mundo.altura(x, z)
				if h <= Mundo.MAR + 1 or h >= 30:
					continue
				var livre := true
				for ox in range(-2, 3):
					for oz in range(-2, 3):
						for y in range(h + 2, mini(h + 12, Mundo.ALTO)):
							if mundo.bloco(x + ox, y, z + oz) != I.AR:
								livre = false
				if livre:
					return Vector3(x + 0.5, h + 1.0, z + 0.5)
	return p


func criar_mundo(nome: String, tipo: int) -> void:
	_limpar_partida()
	arquivo = "%s/%d.json" % [PASTA, int(Time.get_unix_time_from_system())]
	nome_mundo = nome
	mundo.novo(randi() % 1000000, tipo, {})
	inv = {"machado_madeira": 1, "picareta_madeira": 1, "espada_madeira": 1, "tocha": 4, "fruta": 3}
	barra = ["machado_madeira", "picareta_madeira", "espada_madeira", "tocha", "fruta", ""]
	selecionado = 0
	vida = 100.0
	fome = 100.0
	dia = 1
	hora = 0.08
	mortos = 0
	var p := _lugar_seguro(0, 0)
	cama = p
	_iniciar(p)
	# não começa dentro de uma árvore
	while _bate(jogador.position, 0.3, 1.7) and jogador.position.y < Mundo.ALTO - 3:
		jogador.position.y += 1.0
	jogador.position = _ceu_aberto(jogador.position)
	cama = jogador.position
	_camera(1.0)
	salvar()
	hud.avisar("Segura o dedo num bloco pra quebrar")


func abrir_mundo(caminho: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not d is Dictionary:
		return
	_limpar_partida()
	arquivo = caminho
	nome_mundo = d.nome
	var m := {}
	for p in d.get("blocos", []):
		var pos := Vector3i(int(p[0]), int(p[1]), int(p[2]))
		var c := Mundo.pedaco_de(pos.x, pos.z)
		if not m.has(c):
			m[c] = {}
		m[c][pos] = int(p[3])
	mundo.novo(int(d.semente), int(d.tipo), m)
	inv = {}
	for k in d.inv:
		inv[k] = int(d.inv[k])
	barra = d.barra
	selecionado = int(d.selecionado)
	vida = maxf(d.vida, 25.0)
	fome = maxf(d.fome, 25.0)
	dia = int(d.dia)
	hora = d.hora
	mortos = int(d.mortos)
	cama = Vector3(d.cama[0], d.cama[1], d.cama[2])
	_iniciar(Vector3(d.pos[0], d.pos[1], d.pos[2]))


func salvar() -> void:
	if arquivo == "":
		return
	var blocos := []
	for c in mundo.mudancas.values():
		for p in c:
			blocos.append([p.x, p.y, p.z, c[p]])
	var d := {"nome": nome_mundo, "semente": mundo.semente, "tipo": mundo.tipo, "blocos": blocos, "inv": inv, "barra": barra,
		"selecionado": selecionado, "vida": vida, "fome": fome, "dia": dia, "hora": hora, "mortos": mortos,
		"cama": [cama.x, cama.y, cama.z], "pos": [jogador.position.x, jogador.position.y, jogador.position.z],
		"usado": Time.get_unix_time_from_system()}
	# grava num arquivo ao lado e troca, para não perder o mundo se o app fechar no meio
	var f := FileAccess.open(arquivo + ".novo", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, "", false))
		f.close()
		DirAccess.rename_absolute(arquivo + ".novo", arquivo)


func _iniciar(p: Vector3) -> void:
	jogador.position = p
	mundo.preparar(p)
	vel = Vector3.ZERO
	proximo_bicho = 45.0
	rodando = true
	hud.fechar_menu()
	_na_mao()
	hud.atualizar_barra()
	_camera(1.0)


func pausar() -> void:
	if not rodando:
		return
	salvar()
	rodando = false
	var col: VBoxContainer = hud.limpar_menu("PAUSA", "Teu mundo está salvo")
	hud.botao(col, "CONTINUAR", Color("2f7a3a"), func():
		rodando = true
		hud.fechar_menu())
	hud.botao(col, "SAIR PARA O MENU", Color("454b58"), menu_inicial)


func _morrer() -> void:
	rodando = false
	var col: VBoxContainer = hud.limpar_menu("TU CAIU", "Dia %d  •  tuas coisas continuam contigo" % dia)
	hud.botao(col, "REVIVER NO OUTRO DIA", Color("2f7a3a"), func():
		_limpar_partida()
		dia += 1
		hora = 0.08
		vida = 100.0
		fome = 80.0
		_iniciar(cama)
		salvar()
		hud.avisar("Bom dia! Começou o dia %d" % dia))


func _notification(oque: int) -> void:
	if oque == NOTIFICATION_APPLICATION_PAUSED or oque == NOTIFICATION_WM_GO_BACK_REQUEST or oque == NOTIFICATION_WM_CLOSE_REQUEST:
		if hud and hud.mochila.visible:
			hud.fechar_menu()
		elif rodando and foto == "":
			pausar()


# ---------- itens ----------

func item_na_mao() -> String:
	return barra[selecionado]


func escolher(k: int) -> void:
	selecionado = k
	_na_mao()
	hud.atualizar_barra()
	if barra[k] != "":
		hud.avisar(I.NOMES[barra[k]])


func equipar_item(item: String) -> void:
	var onde := barra.find(item)
	if onde >= 0:
		selecionado = onde
	else:
		var livre := barra.find("")
		if livre >= 0:
			selecionado = livre
		barra[selecionado] = item
	_na_mao()
	hud.atualizar_barra()
	hud.fechar_menu()


func _na_mao() -> void:
	var mao: Node3D = jogador.get_meta("mao")
	for c in mao.get_children():
		c.queue_free()
	mao.add_child(M.na_mao(item_na_mao()))


func ganhar(item: String, n := 1) -> void:
	inv[item] = inv.get(item, 0) + n
	if barra.find(item) < 0:
		var livre := barra.find("")
		if livre >= 0:
			barra[livre] = item
			if livre == selecionado:
				_na_mao()
	hud.atualizar_barra()


func gastar(item: String, n := 1) -> void:
	inv[item] = inv.get(item, 0) - n
	if inv[item] <= 0:
		inv.erase(item)
		var k := barra.find(item)
		if k >= 0:
			barra[k] = ""
			if k == selecionado:
				_na_mao()
	hud.atualizar_barra()


func pode_criar(r: Array) -> bool:
	for k in r[2]:
		if inv.get(k, 0) < r[2][k]:
			return false
	return true


func criar(r: Array) -> void:
	if not pode_criar(r):
		return
	for k in r[2]:
		gastar(k, r[2][k])
	ganhar(r[0], r[1])
	som("nivel", -6.0)
	hud.encher_mochila()


# ---------- ações ----------

func pular() -> void:
	if rodando and (no_chao or na_agua):
		vel.y = 8.2 if no_chao else 4.0
		no_chao = false
		som("pulo", -8.0)


func girar(rel: Vector2) -> void:
	cam_giro -= rel.x * 0.006
	cam_alto = clampf(cam_alto + rel.y * 0.005, -0.3, 1.3)


func zoom(d: float) -> void:
	cam_dist = clampf(cam_dist + d * 0.02, 3.0, 12.0)


func _frente() -> Vector3:
	return Vector3(sin(jogador.rotation.y), 0, cos(jogador.rotation.y))


func _bicho_perto(alcance: float) -> Variant:
	var melhor = null
	var nota := 99.0
	for b in bichos:
		var para: Vector3 = b.no.position - jogador.position
		if para.length() < alcance:
			var n := para.length() - _frente().dot(para.normalized())
			if n < nota:
				nota = n
				melhor = b
	return melhor


# bloco na frente do boneco: cabeça, pés e depois o chão
func _bloco_na_frente() -> Variant:
	var f := _frente()
	var base := jogador.position
	for dist in [0.6, 1.2, 1.8]:
		for alt in [1.4, 0.4, -0.5]:
			var p := Vector3i((base + f * dist + Vector3(0, alt, 0)).floor())
			var b: int = mundo.bloco(p.x, p.y, p.z)
			if b != I.AR and b != I.AGUA:
				return p
	return null


func _virar_para(p: Vector3) -> void:
	var para := p - jogador.position
	if Vector2(para.x, para.z).length() > 0.2:
		jogador.rotation.y = atan2(para.x, para.z)


# botão USAR: ataca, come, coloca ou quebra, conforme a mão
func usar() -> void:
	var item := item_na_mao()
	var b = _bicho_perto(2.6)
	if b != null:
		_atacar(b)
		return
	if I.COMIDA.has(item):
		_comer(item)
	elif I.BLOCO_DO_ITEM.has(item):
		var f := _frente()
		for tentativa in [Vector3(1.2, 0, -0.5), Vector3(1.2, 0, 0.4), Vector3(1.2, 0, 1.4), Vector3(2.0, 0, 0.4)]:
			var p := Vector3i((jogador.position + f * tentativa.x + Vector3(0, tentativa.z, 0)).floor())
			if _pode_colocar(p):
				_colocar(p, item)
				return


# toque rápido na tela: coloca o bloco ou ataca onde o dedo encostou
func tocar(tela: Vector2) -> void:
	var item := item_na_mao()
	var de := camera.project_ray_origin(tela)
	var dir := camera.project_ray_normal(tela)
	for b in bichos:
		var meio: Vector3 = b.no.position + Vector3(0, 0.7, 0)
		if meio.distance_to(Geometry3D.get_closest_point_to_segment(meio, de, de + dir * 30.0)) < 0.8 and meio.distance_to(jogador.position) < 4.0:
			_virar_para(meio)
			_atacar(b)
			return
	if I.COMIDA.has(item):
		_comer(item)
		return
	var r: Array = mundo.raio_blocos(de, dir, 30.0)
	if r.is_empty():
		return
	if I.BLOCO_DO_ITEM.has(item):
		if _perto(r[1]) and _pode_colocar(r[1]):
			_virar_para(Vector3(r[1]) + Vector3(0.5, 0, 0.5))
			_colocar(r[1], item)
		else:
			hud.avisar("Chega mais perto pra colocar")


func _perto(p: Vector3i) -> bool:
	return (Vector3(p) + Vector3(0.5, 0.5, 0.5)).distance_to(jogador.position + Vector3(0, 1, 0)) <= ALCANCE


func _pode_colocar(p: Vector3i) -> bool:
	var atual: int = mundo.bloco(p.x, p.y, p.z)
	if atual != I.AR and atual != I.AGUA:
		return false
	# não coloca bloco dentro do próprio boneco
	var j := jogador.position
	var bate := p.x + 1 > j.x - 0.3 and p.x < j.x + 0.3 and p.z + 1 > j.z - 0.3 and p.z < j.z + 0.3 and p.y + 1 > j.y and p.y < j.y + 1.7
	return not bate or item_na_mao() == "tocha"


func _colocar(p: Vector3i, item: String) -> void:
	if golpe > 0:
		return
	golpe = 0.25
	mundo.mudar(p, I.BLOCO_DO_ITEM[item])
	gastar(item)
	som("colocar")
	if item == "cama":
		cama = Vector3(p) + Vector3(0.5, 1.0, 0.5)
		hud.avisar("Cama posta: tu revive aqui")


func _comer(item: String) -> void:
	if golpe > 0:
		return
	golpe = 0.4
	gastar(item)
	fome = minf(fome + I.COMIDA[item], 100.0)
	vida = minf(vida + I.COMIDA[item] * 0.4, 100.0)
	som("comer")


func _atacar(b: Dictionary) -> void:
	if golpe > 0:
		return
	golpe = 0.45
	_virar_para(b.no.position)
	var f := I.ferramenta(item_na_mao())
	var dano: int = 1 + (f[1] * (2 if f[0] == "espada" else 1) if f[0] != "" else 0)
	som("golpe")
	_lascas(b.no.position + Vector3(0, 0.7, 0), b.cor, 6)
	b.vida -= dano
	var para: Vector3 = b.no.position - jogador.position
	para.y = 0
	b.empurrao = para.normalized() * 7.0
	b.bravo = true
	_pulsar(b.no)
	if b.vida <= 0:
		bichos.erase(b)
		var no: Node3D = b.no
		var t := create_tween()
		t.tween_property(no, "rotation:z", PI / 2, 0.25)
		t.tween_property(no, "scale", Vector3.ONE * 0.05, 0.3)
		t.tween_callback(no.queue_free)
		mortos += 1
		som("pegar")
		var premio: String = {"javali": "carne", "gosma": "fruta", "sombra": "cristal"}[b.tipo]
		ganhar(premio)
		hud.avisar("+1 %s" % I.NOMES[premio])


func _pulsar(n: Node3D) -> void:
	n.scale = Vector3(1.15, 0.85, 1.15)
	create_tween().tween_property(n, "scale", Vector3.ONE, 0.2)


func _lascas(p: Vector3, cor: Color, quantas: int) -> void:
	for i in quantas:
		var c := M.bloco(self, Vector3.ONE * randf_range(0.07, 0.15), p, cor)
		var fim := p + Vector3(randf_range(-0.8, 0.8), -0.5, randf_range(-0.8, 0.8))
		var t := create_tween()
		t.tween_property(c, "position", (p + fim) / 2 + Vector3(0, 0.9, 0), 0.16)
		t.tween_property(c, "position", fim, 0.22)
		t.tween_property(c, "scale", Vector3.ONE * 0.05, 0.3)
		t.tween_callback(c.queue_free)


const COR_BLOCO := {"grama": Color("5c9c3a"), "terra": Color("80593a"), "areia": Color("dac88e"), "madeira": Color("8a6440"),
	"folha": Color("3e8234"), "fruta": Color("d83050"), "tabua": Color("b88c56"), "neve": Color("eef4fa"), "carvao": Color("34323a"),
	"ferro": Color("d8966a"), "cristal": Color("60e8e4"), "tijolo": Color("b05640")}


# quebra o bloco aos poucos, com rachaduras
func _quebrar(delta: float) -> void:
	var alvo = null
	var toque = hud.dedo_segurando()
	var direto := false
	if toque != null:
		var r: Array = mundo.raio_blocos(camera.project_ray_origin(toque), camera.project_ray_normal(toque), 30.0)
		if not r.is_empty() and _perto(r[0]):
			alvo = r[0]
			direto = true
	var item := item_na_mao()
	if alvo == null and hud.usando and not I.COMIDA.has(item) and not I.BLOCO_DO_ITEM.has(item) and _bicho_perto(2.6) == null:
		alvo = _bloco_na_frente()
		if alvo == null and golpe <= 0:
			golpe = 0.45
			som("ar", -6.0)
	if alvo == null:
		quebrando = 0.0
		tem_alvo = false
		rachadura.visible = false
		var p = _bloco_na_frente()
		marcador.visible = p != null
		if p != null:
			marcador.position = Vector3(p)
		return
	if not tem_alvo or alvo != alvo_bloco:
		alvo_bloco = alvo
		quebrando = 0.0
		tem_alvo = true
	marcador.visible = true
	marcador.position = Vector3(alvo)
	var b: int = mundo.bloco(alvo.x, alvo.y, alvo.z)
	var dados: Array = I.BLOCOS[b]
	var f := I.ferramenta(item)
	var forca := 1.0
	if dados[3] != "" and f[0] == dados[3]:
		forca = 1.0 + f[1] * 1.5
	elif dados[3] == "picareta":
		forca = 0.45
	quebrando += delta * forca / dados[2]
	if direto:
		_virar_para(Vector3(alvo) + Vector3(0.5, 0, 0.5))
	batida -= delta
	var cor: Color = COR_BLOCO.get(dados[1], Color("9aa0a8"))
	if batida <= 0:
		batida = 0.3
		golpe = 0.3
		som(dados[5])
		_lascas(Vector3(alvo) + Vector3(0.5, 0.7, 0.5), cor, 3)
	if quebrando < 1.0:
		rachadura.visible = true
		rachadura.position = Vector3(alvo)
		rachadura.mesh = _malha_rachadura(clampi(int(quebrando * 4), 0, 3))
		return
	rachadura.visible = false
	quebrando = 0.0
	tem_alvo = false
	var ferro_fraco: bool = (b == I.FERRO and not (f[0] == "picareta" and f[1] >= 2)) or (b == I.CRISTAL and not (f[0] == "picareta" and f[1] >= 3))
	mundo.mudar(alvo, I.AR)
	_encher_de_agua(alvo)
	som("quebrar")
	_lascas(Vector3(alvo) + Vector3(0.5, 0.5, 0.5), cor, 10)
	if ferro_fraco:
		hud.avisar("Precisa de picareta mais forte pra aproveitar")
		return
	if dados[1] != "" and not (b == I.FOLHA and randf() < 0.6):
		ganhar(dados[1])
		som("pegar", -6.0)


func _encher_de_agua(p: Vector3i) -> void:
	if p.y > Mundo.MAR:
		return
	for d in [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var v: Vector3i = p + d
		if mundo.bloco(v.x, v.y, v.z) == I.AGUA:
			mundo.mudar(p, I.AGUA)
			return


# ---------- movimento ----------

func _bate(p: Vector3, meia: float, alto: float) -> bool:
	for x in range(floori(p.x - meia), floori(p.x + meia) + 1):
		for z in range(floori(p.z - meia), floori(p.z + meia) + 1):
			for y in range(floori(p.y + 0.02), floori(p.y + alto) + 1):
				var b: int = mundo.bloco(x, y, z)
				if b != I.AR and b != I.AGUA and b != I.TOCHA:
					return true
	return false


# anda um eixo de cada vez, sem atravessar blocos; devolve [posição, bateu no chão, bateu de lado]
func _mover(p: Vector3, v: Vector3, delta: float, meia: float, alto: float) -> Array:
	var chao := false
	var lado := false
	var passos := int(maxf(1.0, ceilf(v.length() * delta / 0.3)))
	var d := v * delta / passos
	for i in passos:
		for eixo in [0, 2, 1]:
			var novo := p
			novo[eixo] += d[eixo]
			if _bate(novo, meia, alto):
				if eixo == 1:
					if d.y < 0:
						p.y = floorf(p.y + d.y) + 1.0
						chao = true
					d.y = 0
				else:
					lado = true
					d[eixo] = 0
			else:
				p = novo
	if not chao and v.y <= 0 and _bate(p - Vector3(0, 0.06, 0), meia, alto):
		chao = true
	return [p, chao, lado]


func _andar(delta: float) -> void:
	var v: Vector2 = hud.direcao
	var teclas := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if teclas != Vector2.ZERO:
		v = teclas.normalized()
	var meio := Vector3i((jogador.position + Vector3(0, 0.6, 0)).floor())
	var molhado: bool = mundo.bloco(meio.x, meio.y, meio.z) == I.AGUA
	if molhado and not na_agua:
		som("agua")
	na_agua = molhado
	var andando := v.length() > 0.1
	var mover := Vector3(v.x, 0, v.y).rotated(Vector3.UP, cam_giro) * (3.0 if na_agua else 5.0)
	vel.x = mover.x
	vel.z = mover.z
	vel.y -= (6.0 if na_agua else 24.0) * delta
	if na_agua:
		vel.y = clampf(vel.y, -2.5, 5.0)
		if andando or Input.is_physical_key_pressed(KEY_SPACE):
			vel.y = maxf(vel.y, 1.2)
	elif Input.is_physical_key_pressed(KEY_SPACE):
		pular()
	if andando:
		jogador.rotation.y = lerp_angle(jogador.rotation.y, atan2(mover.x, mover.z), minf(delta * 14.0, 1.0))
	var r := _mover(jogador.position, vel, delta, 0.3, 1.7)
	jogador.position = r[0]
	no_chao = r[1]
	if no_chao:
		vel.y = 0.0
	# sobe sozinho um degrau de um bloco
	if r[2] and andando and (no_chao or na_agua):
		var acima := jogador.position + mover.normalized() * 0.4 + Vector3(0, 1.05, 0)
		if not _bate(acima, 0.3, 1.7):
			vel.y = 7.6
	_animar(delta, v.length() if andando else 0.0)


func _animar(delta: float, ritmo: float) -> void:
	var antes := int(passo / PI)
	if ritmo > 0:
		passo += delta * 11.0 * ritmo
		if int(passo / PI) != antes and no_chao:
			som("passo", -6.0)
	var t := Time.get_ticks_msec() * 0.002
	var pernas: Array = jogador.get_meta("pernas")
	var joelhos: Array = jogador.get_meta("joelhos")
	var bracos: Array = jogador.get_meta("bracos")
	var cotos: Array = jogador.get_meta("cotovelos")
	for i in 2:
		var fase := passo + i * PI
		var perna := sin(fase) * 0.75 * ritmo
		var joelho := maxf(0.0, -cos(fase)) * 1.1 * ritmo
		var braco := -sin(fase) * 0.65 * ritmo + sin(t + i) * 0.04
		var coto := -0.25 - 0.4 * ritmo
		if not no_chao and not na_agua:
			perna = [-0.5, 0.25][i]
			joelho = [0.8, 0.3][i]
			braco = -0.5
		pernas[i].rotation.x = lerp_angle(pernas[i].rotation.x, perna, minf(delta * 18.0, 1.0))
		joelhos[i].rotation.x = lerp_angle(joelhos[i].rotation.x, joelho, minf(delta * 18.0, 1.0))
		bracos[i].rotation.x = lerp_angle(bracos[i].rotation.x, braco, minf(delta * 18.0, 1.0))
		bracos[i].rotation.z = (-0.08 if i == 0 else 0.08)
		cotos[i].rotation.x = lerp_angle(cotos[i].rotation.x, coto, minf(delta * 18.0, 1.0))
	if golpe > 0:  # golpe: levanta e desce o braço direito
		var k := 1.0 - clampf(golpe / 0.45, 0.0, 1.0)
		bracos[1].rotation.x = -2.5 + 2.2 * smoothstep(0.25, 0.75, k)
		cotos[1].rotation.x = -0.9 + 0.7 * smoothstep(0.25, 0.75, k)


# ---------- bichos ----------

func _chao_em(x: float, z: float, perto_y: float) -> float:
	for y in range(mini(int(perto_y) + 6, Mundo.ALTO - 3), 1, -1):
		var b: int = mundo.bloco(floori(x), y - 1, floori(z))
		if b != I.AR and b != I.AGUA and b != I.FOLHA and mundo.bloco(floori(x), y, floori(z)) == I.AR and mundo.bloco(floori(x), y + 1, floori(z)) == I.AR:
			return y
	return -1.0


func nascer(tipo: String, dist := 0.0) -> bool:
	for tentativa in 20:
		var a := randf() * TAU
		var p := jogador.position + Vector3(cos(a), 0, sin(a)) * (dist if dist > 0 else randf_range(20.0, 34.0))
		if not mundo.carregado(floori(p.x), floori(p.z)):
			continue
		p.y = _chao_em(p.x, p.z, jogador.position.y)
		if p.y < 0 or _perto_de_luz(p):
			continue
		var no: Node3D = M.javali() if tipo == "javali" else (M.gosma() if tipo == "gosma" else M.sombra())
		no.position = p
		add_child(no)
		var d = {"javali": [5, 2.6, 7.0, Color("9a3a30")], "gosma": [4, 2.0, 6.0, Color("6cd048")], "sombra": [7, 3.0, 11.0, Color("8a50c8")]}[tipo]
		bichos.append({"no": no, "tipo": tipo, "vida": d[0], "rapidez": d[1], "dano": d[2], "cor": d[3], "vy": 0.0, "espera": 1.0,
			"empurrao": Vector3.ZERO, "bravo": tipo != "javali", "rumo": Vector3.FORWARD, "troca": 0.0, "fase": randf() * TAU})
		return true
	return false


func _perto_de_luz(p: Vector3) -> bool:
	for pos in mundo.luzes:
		if Vector3(pos).distance_to(p) < 9.0:
			return true
	return false


func _bichos(delta: float, noite: float) -> void:
	proximo_bicho -= delta
	if proximo_bicho <= 0:
		var escuro := noite > 0.5
		if bichos.size() < (6 if escuro else 2):
			var tipo: String = ["sombra", "sombra", "gosma"].pick_random() if escuro else ["javali", "javali", "gosma"].pick_random()
			if nascer(tipo):
				som({"javali": "javali", "gosma": "gosma", "sombra": "sombra"}[tipo], -10.0)
		proximo_bicho = randf_range(9.0, 16.0) if escuro else randf_range(45.0, 80.0)
	for b in bichos.duplicate():
		var no: Node3D = b.no
		var para: Vector3 = jogador.position - no.position
		var dist := Vector2(para.x, para.z).length()
		b.fase += delta * 7.0
		b.troca -= delta
		var segue: bool = b.bravo and dist < 18.0
		if segue:
			b.rumo = Vector3(para.x, 0, para.z).normalized()
		elif b.troca <= 0:  # passeia
			b.troca = randf_range(2.0, 5.0)
			b.rumo = Vector3.ZERO if randf() < 0.35 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var v: Vector3 = b.rumo * b.rapidez * (1.0 if segue else 0.4)
		if segue and dist < 1.0:
			v = Vector3.ZERO
		v += b.empurrao
		b.empurrao = b.empurrao.move_toward(Vector3.ZERO, delta * 30.0)
		b.vy -= 22.0 * delta
		var meio := Vector3i((no.position + Vector3(0, 0.4, 0)).floor())
		if mundo.bloco(meio.x, meio.y, meio.z) == I.AGUA:
			b.vy = 1.5
		v.y = b.vy
		var r := _mover(no.position, v, delta, 0.35, 1.0)
		no.position = r[0]
		if r[1]:
			b.vy = 0.0
			if b.tipo == "gosma" and b.rumo != Vector3.ZERO:
				b.vy = 6.0
		if r[2] and (r[1] or b.tipo == "sombra"):  # pula o degrau em vez de ficar preso
			b.vy = 7.5
		if b.rumo != Vector3.ZERO:
			no.rotation.y = lerp_angle(no.rotation.y, atan2(b.rumo.x, b.rumo.z), minf(delta * 7.0, 1.0))
		if b.tipo == "javali":
			var pernas: Array = no.get_meta("pernas")
			for i in 4:
				pernas[i].rotation.x = sin(b.fase * 1.5 + i * PI) * (0.7 if b.rumo != Vector3.ZERO else 0.0)
		else:
			var corpo: Node3D = no.get_meta("corpo")
			if b.tipo == "sombra":
				corpo.position.y = 0.15 + sin(b.fase * 0.5) * 0.15
			else:
				var aperta: float = 1.0 if r[1] else 0.0
				corpo.scale = corpo.scale.lerp(Vector3(1.0 + 0.15 * aperta, 1.0 - 0.18 * aperta + 0.18 * (1.0 - aperta), 1.0 + 0.15 * aperta), minf(delta * 10.0, 1.0))
		b.espera -= delta
		if b.bravo and dist < 1.4 and absf(para.y) < 1.6 and b.espera <= 0:
			vida -= b.dano
			b.espera = 1.5
			som("ai")
			hud.piscar_dano()
			_pulsar(jogador)
		# longe demais, ou sombra que viu o sol: some
		if dist > 55.0 or (b.tipo == "sombra" and noite < 0.2 and hora < 0.5):
			no.queue_free()
			bichos.erase(b)


func _passaros(delta: float, noite: float) -> void:
	if passaros.size() < 4 and noite < 0.3:
		var no := M.passaro()
		add_child(no)
		passaros.append({"no": no, "ang": randf() * TAU, "raio": randf_range(8.0, 22.0), "alt": randf_range(7.0, 12.0),
			"centro": jogador.position, "fase": randf() * TAU})
	for p in passaros.duplicate():
		p.fase += delta * 9.0
		p.ang += delta * 3.0 / p.raio
		p.centro = p.centro.lerp(jogador.position, delta * 0.1)
		var no: Node3D = p.no
		no.position = p.centro + Vector3(cos(p.ang) * p.raio, p.alt, sin(p.ang) * p.raio)
		no.rotation.y = -p.ang
		var asas: Array = no.get_meta("asas")
		asas[0].rotation.z = sin(p.fase) * 0.6
		asas[1].rotation.z = -sin(p.fase) * 0.6
		if noite > 0.5:
			no.queue_free()
			passaros.erase(p)


# ---------- laço ----------

func _noite() -> float:
	return smoothstep(0.60, 0.70, hora) * (1.0 - smoothstep(0.93, 1.0, hora))


func _hora() -> void:
	var n := _noite()
	var tarde := smoothstep(0.48, 0.6, hora) * (1.0 - smoothstep(0.64, 0.72, hora))
	var alto := Color("2f79d8").lerp(Color("060b24"), n).lerp(Color("55549c"), tarde * 0.6)
	var baixo := Color("b8e0f8").lerp(Color("172446"), n).lerp(Color("ff9c58"), tarde)
	# dentro de caverna fica escuro
	var p := Vector3i(jogador.position.floor())
	var fundo := clampf((mundo.altura(p.x, p.z) - jogador.position.y - 2.0) / 5.0, 0.0, 1.0)
	baixo = baixo.lerp(Color("07090d"), fundo)
	ceu.sky_top_color = alto
	ceu.sky_horizon_color = baixo
	ceu.ground_horizon_color = baixo
	ceu.ground_bottom_color = baixo.darkened(0.4)
	ambiente.fog_light_color = baixo
	ambiente.ambient_light_color = Color("c8d8ee").lerp(Color("4c60a8"), n)
	ambiente.ambient_light_energy = lerpf(lerpf(0.55, 0.5, n), 0.4, fundo)
	sol.light_color = Color("fff0d4").lerp(Color("ffac68"), tarde).lerp(Color("8ca4ff"), n)
	sol.light_energy = lerpf(0.9, 0.22, n) * (1.0 - fundo)
	sol.rotation_degrees = Vector3(-55 + tarde * 30, -35 + hora * 70, 0)
	var tocha := item_na_mao() == "tocha" if rodando else false
	lanterna.light_energy = 2.2 if tocha else fundo * 1.2
	lanterna.omni_range = 11.0 if tocha else 8.0


# até onde a câmera pode ir sem entrar num bloco (folha, vidro e tocha não contam)
func _livre(olhar: Vector3, atras: Vector3) -> float:
	var livre := cam_dist
	var t := 0.2
	while t < cam_dist + 0.3:
		var p := Vector3i((olhar + atras * t).floor())
		var b: int = mundo.bloco(p.x, p.y, p.z)
		if b != I.AR and b != I.AGUA and b != I.FOLHA and b != I.FOLHA_FRUTA and b != I.VIDRO and b != I.TOCHA:
			livre = maxf(t - 0.3, 0.8)
			break
		t += 0.15
	# a câmera passa pela copa, mas não para dentro das folhas
	while livre > 0.8:
		var q := Vector3i((olhar + atras * livre).floor())
		var f: int = mundo.bloco(q.x, q.y, q.z)
		if f != I.FOLHA and f != I.FOLHA_FRUTA:
			break
		livre -= 0.2
	return livre


func _camera(k: float) -> void:
	var olhar := jogador.position + Vector3(0, 1.7, 0)
	var melhor := Vector3.ZERO
	var melhor_dist := 0.0
	# se o barranco atrapalha, a câmera sobe em vez de colar no boneco
	for extra in [0.0, 0.25, 0.5, 0.8]:
		var alto := minf(cam_alto + extra, 1.35)
		var atras := Vector3(sin(cam_giro) * cos(alto), sin(alto), cos(cam_giro) * cos(alto))
		var d := _livre(olhar, atras)
		if d > melhor_dist + 0.4:
			melhor = atras
			melhor_dist = d
		if d >= minf(4.0, cam_dist):
			break
	camera.position = camera.position.lerp(olhar + melhor * melhor_dist, k)
	camera.look_at(olhar)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	mundo.atualizar(jogador.position)
	nuvens.position = Vector3(jogador.position.x + fmod(Time.get_ticks_msec() * 0.0006, 60.0) - 30.0, 0, jogador.position.z)
	_clima(_noite() > 0.5)
	_hora()
	if not rodando:
		return
	if hud.mochila.visible:
		return
	var escuro_antes := _noite() > 0.5
	hora += delta / DIA
	if hora >= 1.0:
		hora -= 1.0
		dia += 1
		som("nivel")
		hud.avisar("Amanheceu! Dia %d" % dia)
	var noite := _noite()
	if noite > 0.5 and not escuro_antes:
		hud.avisar("Anoiteceu. Acende tochas!")
		som("sombra")
		proximo_bicho = 6.0

	golpe = maxf(golpe - delta, 0.0)
	_andar(delta)
	_quebrar(delta)
	if hud.usando and golpe <= 0:
		var b = _bicho_perto(2.6)
		if b != null:
			_atacar(b)
	_bichos(delta, noite)
	_passaros(delta, noite)

	fome = maxf(fome - delta * 0.22, 0.0)
	if fome <= 0:
		vida -= delta * 1.5
	elif fome > 50 and vida > 0:
		vida = minf(vida + delta * 1.2, 100.0)
	if jogador.position.y < -5:
		jogador.position = cama
	tempo_salvar -= delta
	if tempo_salvar <= 0:
		tempo_salvar = 20.0
		salvar()

	hud.barra_vida.value = vida
	hud.barra_fome.value = fome
	hud.rotulo_dia.text = "%s  •  Dia %d  •  %s" % [nome_mundo, dia, "Noite" if noite > 0.5 else ("Fim de tarde" if hora > 0.5 else "Manhã" if hora < 0.3 else "Tarde")]
	var item := item_na_mao()
	hud.rotulo_usar.text = "COMER" if I.COMIDA.has(item) else ("COLOCAR" if I.BLOCO_DO_ITEM.has(item) else ("ATACAR" if _bicho_perto(2.6) != null else "USAR"))
	_camera(minf(delta * 14.0, 1.0))
	if vida <= 0:
		_morrer()


# ---------- atualização ----------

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
			if not rodando:
				menu_inicial())
	req.request(REPO + "releases/latest/download/version.json")


# ---------- capturas para teste ----------

func _tirar(nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(foto + "/" + nome + ".png")


func _esperar(s: float) -> void:
	RenderingServer.render_loop_enabled = false  # só no teste: desenha apenas perto da captura
	await get_tree().create_timer(s).timeout
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await get_tree().process_frame


func _fotografar() -> void:
	DirAccess.make_dir_recursive_absolute(foto)
	await _esperar(5.0)
	await _tirar("1-menu")
	menu_criar()
	await _esperar(0.5)
	await _tirar("2-criar")
	seed(5)
	criar_mundo("Teste", 0)
	var caminho := arquivo
	await _esperar(6.0)
	await _tirar("3-jogo")
	# cavar na frente
	var antes := 0
	for c in mundo.mudancas.values():
		antes += c.size()
	escolher(1)
	jogador.rotation.y = PI
	hud.usando = true
	await _esperar(5.0)
	hud.usando = false
	var depois := 0
	for c in mundo.mudancas.values():
		depois += c.size()
	print("CAVOU=", depois - antes, " INV=", inv)
	await _tirar("4-cavou")
	# construir uma parede de tijolos
	ganhar("tijolo", 30)
	equipar_item("tijolo")
	var base := Vector3i(jogador.position.floor())
	var colocados := 0
	for x in range(-2, 3):
		for y in range(0, 3):
			var p := base + Vector3i(x, y, 3)
			if _pode_colocar(p):
				mundo.mudar(p, I.TIJOLO)
				colocados += 1
	print("PAREDE=", colocados)
	cam_giro = PI
	jogador.rotation.y = 0
	await _esperar(1.0)
	await _tirar("5-parede")
	ganhar("madeira", 10)
	ganhar("pedra", 10)
	ganhar("carvao", 3)
	hud.abrir_mochila()
	await _esperar(0.5)
	await _tirar("6-mochila")
	criar(I.RECEITAS[0])
	hud.fechar_menu()
	hora = 0.75
	escolher(maxi(barra.find("tocha"), 0))
	for t in ["sombra", "gosma", "javali"]:
		nascer(t, 4.0)
	await _esperar(1.5)
	await _tirar("7-noite")
	for b in bichos:
		b.no.queue_free()
	bichos.clear()
	# viaja longe para testar o mundo infinito e o mar
	hora = 0.2
	var longe := _lugar_seguro(400, -300)
	for x in range(400, 900, 8):
		if mundo.altura(x, -300) < Mundo.MAR - 2 and mundo.altura(x - 14, -300) > Mundo.MAR:
			longe = Vector3(x - 14 + 0.5, mundo.altura(x - 14, -300) + 1.0, -300 + 0.5)
			break
	jogador.position = longe
	mundo.preparar(longe)
	cam_giro = -PI / 2
	cam_alto = 0.55
	cam_dist = 10.0
	await _esperar(7.0)
	await _tirar("8-longe")
	salvar()
	var n := 0
	for c in mundo.mudancas.values():
		n += c.size()
	var inventario := str(inv)
	abrir_mundo(caminho)
	var m := 0
	for c in mundo.mudancas.values():
		m += c.size()
	print("SALVOU blocos=%d/%d inv_igual=%s" % [m, n, str(inv) == inventario])
	vida = 0
	await _esperar(1.0)
	await _tirar("9-caiu")
	DirAccess.remove_absolute(caminho)
	print("CAPTURAS OK")
	mundo.esperar()
	get_tree().quit()
