extends Node3D

const M = preload("res://modelos.gd")
const HUD = preload("res://hud.gd")
const Versao = preload("res://versao.gd")
const REPO := "https://github.com/antonio88163/jogo/"
const SALVO := "user://mundo.json"
const MAPA := 46.0
const DIA := 150.0
const PECAS := ["parede", "porta", "janela", "piso", "telhado", "cama"]
const NOMES := {"parede": "Parede", "porta": "Porta", "janela": "Janela", "piso": "Piso", "telhado": "Telhado", "cama": "Cama"}
const CUSTO := {"parede": 3, "porta": 4, "janela": 4, "piso": 1, "telhado": 2, "cama": 8}

var hud: CanvasLayer
var jogador: Node3D
var camera: Camera3D
var sol: DirectionalLight3D
var ambiente: Environment
var ceu: ProceduralSkyMaterial
var nuvens: Node3D
var mundo: Node3D

var solidos := []      # árvores e rochas: {no, pos, raio, tipo, golpes}
var arbustos := []
var casa := {}         # chave -> {no, tipo, cx, cz, lado, rect}
var bichos := []
var fogueiras := []
var fogos_apagar := []

var vida := 100.0
var fome := 100.0
var lenha := 0
var pedra := 0
var ferro := 0
var comida := 3
var arma := 0
var mortos := 0
var dia := 1
var hora := 0.08      # 0..1 dentro do dia
var cama := Vector2.ZERO

var rodando := false
var construindo := false
var peca_atual := 0
var fantasma: Node3D
var golpe := 0.0
var passo := 0.0
var proximo_bicho := 8.0
var cam_giro := PI
var cam_alto := 0.36
var cam_dist := 7.0
var link_novo := ""
var foto := ""
var tocadores := []
var musica: AudioStreamPlayer
var sons := {}


func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foto="):
			foto = a.trim_prefix("--foto=")
	_audio()
	_ceu()
	mundo = Node3D.new()
	add_child(mundo)
	_gerar_mundo()
	jogador = M.pessoa()
	add_child(jogador)
	_equipar()
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.far = 160.0
	add_child(camera)
	hud = HUD.new()
	hud.jogo = self
	add_child(hud)
	hud.montar()
	_menu_inicial()
	_hora()
	_camera(1.0)
	_procurar_atualizacao()
	if foto != "":
		_fotografar()


# ---------- som ----------

func _audio() -> void:
	for nome in ["cortar", "minerar", "golpe", "ar", "ai", "rosnado", "comer", "colocar", "pegar", "nivel", "passo", "dia", "noite"]:
		sons[nome] = load("res://sons/%s.wav" % nome)
	for nome in ["dia", "noite"]:
		var s: AudioStreamWAV = sons[nome]
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		tocadores.append(p)
	musica = AudioStreamPlayer.new()
	musica.volume_db = -9.0
	add_child(musica)
	_tocar_musica("dia")


func _tocar_musica(nome: String) -> void:
	if musica.stream != sons[nome]:
		musica.stream = sons[nome]
		musica.play()


func som(nome: String, volume := 0.0) -> void:
	for p in tocadores:
		if not p.playing:
			p.stream = sons[nome]
			p.volume_db = volume
			p.pitch_scale = randf_range(0.9, 1.1)
			p.play()
			return


# ---------- céu e cenário ----------

func _ceu() -> void:
	ceu = ProceduralSkyMaterial.new()
	ceu.sun_angle_max = 8.0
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
	ambiente.fog_depth_begin = 30.0
	ambiente.fog_depth_end = 95.0
	ambiente.fog_sky_affect = 0.0
	we.environment = ambiente
	add_child(we)
	sol = DirectionalLight3D.new()
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 40.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sol)


func _lugar(r: RandomNumberGenerator, longe: float, folga: float) -> Vector3:
	for i in 40:
		var p := Vector3(r.randf_range(-MAPA, MAPA), 0, r.randf_range(-MAPA, MAPA))
		if p.length() < longe or p.distance_to(Vector3(20, 0, -18)) < 9.0:
			continue
		var livre := true
		for s in solidos:
			if s.pos.distance_to(p) < s.raio + folga:
				livre = false
				break
		if livre:
			return p
	return Vector3(MAPA, 0, r.randf_range(-MAPA, MAPA))


func _solido(no: Node3D, p: Vector3, raio: float, tipo: String, golpes: int) -> void:
	no.position = p
	mundo.add_child(no)
	solidos.append({"no": no, "pos": p, "raio": raio, "tipo": tipo, "golpes": golpes})


# o mapa é sempre o mesmo, para a casa continuar no lugar
func _gerar_mundo() -> void:
	for n in mundo.get_children():
		n.queue_free()
	solidos.clear()
	arbustos.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 2026
	M.b(mundo, Vector3(150, 1, 150), Vector3(0, -0.5, 0), "grama")
	M.b(mundo, Vector3(13, 0.06, 13), Vector3(20, 0.0, -18), "areia")
	M.b(mundo, Vector3(10, 0.1, 10), Vector3(20, 0.02, -18), Color(0.2, 0.55, 0.85, 0.8))
	for i in 70:
		_solido(M.arvore(r), _lugar(r, 7.0, 2.2), 0.65, "arvore", 4)
	for i in 30:
		_solido(M.rocha(r, "pedra"), _lugar(r, 7.0, 2.4), 1.05, "pedra", 4)
	for i in 14:
		_solido(M.rocha(r, "ferro"), _lugar(r, 16.0, 2.4), 1.05, "ferro", 5)
	for i in 30:
		var a := M.arbusto()
		a.position = _lugar(r, 5.0, 1.6)
		mundo.add_child(a)
		arbustos.append({"no": a, "volta": 0.0})
	_enfeites(r)
	# montanhas no horizonte
	for i in 22:
		var a := i * TAU / 22 + r.randf() * 0.2
		var l := r.randf_range(14.0, 24.0)
		var p := Vector3(cos(a), 0, sin(a)) * r.randf_range(68.0, 76.0)
		M.b(mundo, Vector3(l, l * 0.35, l), p + Vector3(0, l * 0.17, 0), Color("4f7a4a"))
		M.b(mundo, Vector3(l * 0.62, l * 0.3, l * 0.62), p + Vector3(0, l * 0.48, 0), Color("6b7a78"))
		M.b(mundo, Vector3(l * 0.28, l * 0.18, l * 0.28), p + Vector3(0, l * 0.7, 0), Color("eef4f8"))
	nuvens = Node3D.new()
	mundo.add_child(nuvens)
	for i in 14:
		var p := Vector3(r.randf_range(-70, 70), r.randf_range(24, 32), r.randf_range(-70, 70))
		M.b(nuvens, Vector3(r.randf_range(6, 11), 1.4, r.randf_range(4, 7)), p, Color(1, 1, 1, 0.8))


# capim e flores, desenhados de uma vez só
func _enfeites(r: RandomNumberGenerator) -> void:
	for dados in [[Color("7cc04a"), Vector3(0.08, 0.34, 0.08), 900], [Color("ffffff"), Vector3(0.16, 0.16, 0.16), 90],
			[Color("ffd33a"), Vector3(0.16, 0.16, 0.16), 90], [Color("e85a8a"), Vector3(0.16, 0.16, 0.16), 60]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = M.caixa(dados[1])
		mm.instance_count = dados[2]
		for i in dados[2]:
			var p := Vector3(r.randf_range(-MAPA, MAPA), dados[1].y / 2, r.randf_range(-MAPA, MAPA))
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU), p))
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.material_override = M.mat(dados[0])
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mundo.add_child(no)


# ---------- menu e partida ----------

func _menu_inicial() -> void:
	var lista := []
	if FileAccess.file_exists(SALVO):
		lista.append(["CONTINUAR", Color("3c7a32"), _continuar])
	lista.append(["NOVO JOGO", Color("7a4a26") if lista.size() else Color("3c7a32"), _novo])
	hud.abrir_menu("SOBREVIVÊNCIA", "Corta, minera, constrói tua casa\ne sobrevive aos bichos da noite.", lista)


func _limpar() -> void:
	for b in bichos:
		b.no.queue_free()
	bichos.clear()
	for f in fogueiras:
		f.queue_free()
	fogueiras.clear()
	for c in casa.values():
		c.no.queue_free()
	casa.clear()


func _novo() -> void:
	_limpar()
	_gerar_mundo()
	vida = 100.0
	fome = 100.0
	lenha = 0
	pedra = 0
	ferro = 0
	comida = 3
	arma = 0
	mortos = 0
	dia = 1
	hora = 0.08
	cama = Vector2.ZERO
	_iniciar(Vector3.ZERO)
	hud.avisar("Bate nas árvores pra pegar lenha!")


func _continuar() -> void:
	_limpar()
	_gerar_mundo()
	var d = JSON.parse_string(FileAccess.get_file_as_string(SALVO))
	if not d is Dictionary:
		_novo()
		return
	lenha = int(d.get("lenha", 0))
	pedra = int(d.get("pedra", 0))
	ferro = int(d.get("ferro", 0))
	comida = int(d.get("comida", 0))
	arma = int(d.get("arma", 0))
	mortos = int(d.get("mortos", 0))
	dia = int(d.get("dia", 1))
	hora = float(d.get("hora", 0.08))
	vida = maxf(float(d.get("vida", 100)), 30.0)
	fome = maxf(float(d.get("fome", 100)), 30.0)
	cama = Vector2(d.get("cama_x", 0.0), d.get("cama_z", 0.0))
	for p in d.get("casa", []):
		_colocar_peca(p[0], int(p[1]), int(p[2]), int(p[3]))
	_iniciar(Vector3(cama.x, 0, cama.y))


func _salvar() -> void:
	var pecas := []
	for c in casa.values():
		pecas.append([c.tipo, c.cx, c.cz, c.lado])
	var d := {"lenha": lenha, "pedra": pedra, "ferro": ferro, "comida": comida, "arma": arma, "mortos": mortos,
		"dia": dia, "hora": hora, "vida": vida, "fome": fome, "cama_x": cama.x, "cama_z": cama.y, "casa": pecas}
	var f := FileAccess.open(SALVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func _iniciar(p: Vector3) -> void:
	jogador.position = p
	jogador.rotation = Vector3.ZERO
	construindo = false
	_fantasma()
	_equipar()
	proximo_bicho = 10.0
	cam_giro = PI
	rodando = true
	hud.fechar_menu()
	_camera(1.0)


func _morrer() -> void:
	rodando = false
	_salvar()
	hud.abrir_menu("TU CAIU", "Dia %d  •  %d bichos derrotados\nTua casa e teus recursos continuam aí." % [dia, mortos],
		[["REVIVER NO OUTRO DIA", Color("3c7a32"), _reviver], ["NOVO JOGO", Color("7a4a26"), _novo]])


func _reviver() -> void:
	for b in bichos:
		b.no.queue_free()
	bichos.clear()
	dia += 1
	hora = 0.08
	vida = 100.0
	fome = 80.0
	_iniciar(Vector3(cama.x, 0, cama.y))
	_salvar()
	hud.avisar("Bom dia! Começou o dia %d" % dia)


func _equipar() -> void:
	var mao: Node3D = jogador.get_meta("mao")
	for c in mao.get_children():
		c.queue_free()
	mao.add_child(M.arma(arma))


# ---------- ações ----------

func acao(nome: String) -> void:
	if not rodando:
		return
	match nome:
		"bater":
			if construindo:
				_construir()
			else:
				_bater()
		"comer": _comer()
		"fogo": _acender()
		"forjar": _forjar()
		"construir":
			construindo = not construindo
			_fantasma()
			if construindo:
				hud.avisar("Modo casa: COLOCAR põe a peça, TROCAR muda")
		"trocar":
			peca_atual = (peca_atual + 1) % PECAS.size()
			_fantasma()


func girar(rel: Vector2) -> void:
	cam_giro -= rel.x * 0.006
	cam_alto = clampf(cam_alto + rel.y * 0.004, 0.12, 0.95)


func _frente() -> Vector3:
	return Vector3(sin(jogador.rotation.y), 0, cos(jogador.rotation.y))


func _alvo_na_frente(lista: Array, alcance: float) -> Variant:
	var melhor = null
	var nota := 999.0
	for item in lista:
		var para: Vector3 = item.pos - jogador.position
		para.y = 0
		var d: float = para.length() - item.raio
		if d < alcance:
			var n := d - _frente().dot(para.normalized()) * 0.8
			if n < nota:
				nota = n
				melhor = item
	return melhor


func _bater() -> void:
	if golpe > 0:
		return
	golpe = 0.42
	var alvos := []
	for b in bichos:
		alvos.append({"pos": b.no.position, "raio": 0.4, "bicho": b})
	var achado = _alvo_na_frente(alvos, 2.2)
	if achado != null:
		_ferir(achado.bicho)
		return
	achado = _alvo_na_frente(solidos, 1.6)
	if achado == null:
		som("ar", -4.0)
		return
	var para: Vector3 = achado.pos - jogador.position
	jogador.rotation.y = atan2(para.x, para.z)
	var forca := 1 + (1 if arma == 2 else 0)
	_balancar_no(achado.no)
	var onde: Vector3 = achado.pos - para.normalized() * achado.raio + Vector3(0, 1.1, 0)
	if achado.tipo == "arvore":
		som("cortar")
		lenha += 2 if arma == 2 else 1
		_lascas(onde, Color("a0743f"))
	else:
		som("minerar")
		_lascas(onde, Color("aab0b8") if achado.tipo == "pedra" else Color("e59a64"))
		if achado.tipo == "pedra":
			pedra += forca
		elif arma >= 1:
			ferro += 1
			pedra += 1
		else:
			hud.avisar("Ferro só sai com a espada de pedra. Toca em FORJAR!")
			return
	achado.golpes -= forca
	if achado.golpes <= 0:
		som("pegar")
		_lascas(achado.pos + Vector3(0, 1, 0), Color("cfc4a8"))
		achado.no.queue_free()
		solidos.erase(achado)


func _ferir(b: Dictionary) -> void:
	var para: Vector3 = b.no.position - jogador.position
	para.y = 0
	jogador.rotation.y = atan2(para.x, para.z)
	som("golpe")
	_lascas(b.no.position + Vector3(0, 0.9, 0), Color("c0202c"))
	b.no.position += para.normalized() * 0.9
	_empurrar(b.no, 0.45, false)
	b.vida -= 1 + arma
	_balancar_no(b.no)
	if b.vida <= 0:
		bichos.erase(b)
		var no: Node3D = b.no
		var t := create_tween()
		t.tween_property(no, "rotation:z", PI / 2, 0.25)
		t.tween_property(no, "scale", Vector3.ONE * 0.05, 0.3)
		t.tween_callback(no.queue_free)
		mortos += 1
		comida += 1
		som("pegar")
		hud.avisar("Derrotado! +1 comida")


func _balancar_no(n: Node3D) -> void:
	n.scale = Vector3(1.12, 0.9, 1.12)
	create_tween().tween_property(n, "scale", Vector3.ONE, 0.18)


func _lascas(p: Vector3, cor: Color) -> void:
	for i in 7:
		var c := M.b(self, Vector3(0.14, 0.14, 0.14), p, cor)
		var fim := p + Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9))
		fim.y = 0.07
		var t := create_tween()
		t.tween_property(c, "position", (p + fim) / 2 + Vector3(0, 1.0, 0), 0.16)
		t.tween_property(c, "position", fim, 0.22)
		t.tween_property(c, "scale", Vector3.ONE * 0.05, 0.4)
		t.tween_callback(c.queue_free)


func _comer() -> void:
	if comida <= 0:
		hud.avisar("Sem comida. Pega fruta nos arbustos!")
		return
	comida -= 1
	fome = minf(fome + 30.0, 100.0)
	vida = minf(vida + 10.0, 100.0)
	som("comer")


func _acender() -> void:
	if lenha < 5:
		hud.avisar("A fogueira precisa de 5 lenhas")
		return
	lenha -= 5
	var f := M.fogueira()
	f.position = jogador.position + _frente() * 1.7
	add_child(f)
	fogueiras.append(f)
	if fogueiras.size() > 2:
		fogueiras.pop_front().queue_free()
	som("colocar")
	hud.avisar("A fogueira cura e espanta os bichos")


func _forjar() -> void:
	if arma == 0:
		if pedra < 8 or lenha < 4:
			hud.avisar("Espada de pedra: 8 pedras e 4 lenhas")
			return
		pedra -= 8
		lenha -= 4
		arma = 1
		hud.avisar("Espada de PEDRA! Agora dá pra minerar ferro")
	elif arma == 1:
		if ferro < 8 or lenha < 4:
			hud.avisar("Espada de ferro: 8 ferros e 4 lenhas")
			return
		ferro -= 8
		lenha -= 4
		arma = 2
		hud.avisar("Espada de FERRO! Bate muito mais forte")
	else:
		hud.avisar("Tu já tem a melhor espada")
		return
	som("nivel")
	_equipar()


# ---------- casa ----------

# quadrado e lado onde a peça vai entrar, na frente do jogador
func _onde() -> Array:
	var tipo: String = PECAS[peca_atual]
	var f := _frente()
	if tipo in ["piso", "telhado", "cama"]:
		var p := jogador.position + f * (1.4 if tipo == "cama" else 0.6)
		return [roundi(p.x / 2.0), roundi(p.z / 2.0), 0]
	var cx := roundi(jogador.position.x / 2.0)
	var cz := roundi(jogador.position.z / 2.0)
	var lado := 0
	if absf(f.x) > absf(f.z):
		lado = 1 if f.x > 0 else 3
	else:
		lado = 0 if f.z > 0 else 2
	return [cx, cz, lado]


func _posicao_peca(tipo: String, cx: int, cz: int, lado: int) -> Array:
	var p := Vector3(cx * 2.0, 0, cz * 2.0)
	var giro := 0.0
	if tipo in ["parede", "porta", "janela"]:
		p += [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][lado]
		giro = PI / 2 if lado % 2 == 1 else 0.0
	return [p, giro]


func _chave(tipo: String, cx: int, cz: int, lado: int) -> String:
	if tipo in ["parede", "porta", "janela"]:
		# a mesma borda vista dos dois quadrados tem a mesma chave
		var p: Vector3 = _posicao_peca(tipo, cx, cz, lado)[0]
		return "borda %d %d" % [roundi(p.x), roundi(p.z)]
	return "%s %d %d" % ["chao" if tipo == "cama" else tipo, cx, cz]


func _colocar_peca(tipo: String, cx: int, cz: int, lado: int) -> void:
	var no := M.peca(tipo)
	var onde := _posicao_peca(tipo, cx, cz, lado)
	no.position = onde[0]
	no.rotation.y = onde[1]
	add_child(no)
	var rect := Rect2()
	if tipo in ["parede", "janela"]:
		var t := Vector2(0.3, 2.0) if lado % 2 == 1 else Vector2(2.0, 0.3)
		rect = Rect2(Vector2(no.position.x, no.position.z) - t / 2, t)
	casa[_chave(tipo, cx, cz, lado)] = {"no": no, "tipo": tipo, "cx": cx, "cz": cz, "lado": lado, "rect": rect}
	if tipo == "cama":
		cama = Vector2(no.position.x, no.position.z)


func _construir() -> void:
	if golpe > 0:
		return
	golpe = 0.3
	var tipo: String = PECAS[peca_atual]
	var o := _onde()
	if casa.has(_chave(tipo, o[0], o[1], o[2])):
		# já tem peça ali: desmonta e devolve metade
		var velha: Dictionary = casa[_chave(tipo, o[0], o[1], o[2])]
		lenha += int(CUSTO[velha.tipo] / 2.0)
		velha.no.queue_free()
		casa.erase(_chave(tipo, o[0], o[1], o[2]))
		som("cortar")
		hud.avisar("Peça desmontada")
		return
	if lenha < CUSTO[tipo]:
		hud.avisar("%s precisa de %d lenhas" % [NOMES[tipo], CUSTO[tipo]])
		return
	lenha -= CUSTO[tipo]
	_colocar_peca(tipo, o[0], o[1], o[2])
	som("colocar")
	if tipo == "cama":
		hud.avisar("Cama colocada: tu revive aqui")
	_salvar()


func _fantasma() -> void:
	if fantasma:
		fantasma.queue_free()
		fantasma = null
	if construindo:
		fantasma = M.peca(PECAS[peca_atual])
		for n in fantasma.find_children("*", "MeshInstance3D", true, false):
			n.material_override = M.mat(Color(0.4, 0.9, 1.0, 0.35))
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fantasma)


# ---------- colisão ----------

# empurra para fora de árvore, rocha e parede; porta só deixa o jogador passar
func _empurrar(n: Node3D, raio: float, eh_jogador: bool) -> bool:
	var bateu := false
	for s in solidos:
		var d := Vector2(n.position.x - s.pos.x, n.position.z - s.pos.z)
		var min_d: float = s.raio + raio
		if d.length_squared() < min_d * min_d:
			var v := d.normalized() * min_d if d.length() > 0.001 else Vector2(min_d, 0)
			n.position.x = s.pos.x + v.x
			n.position.z = s.pos.z + v.y
			bateu = true
	for c in casa.values():
		var rect: Rect2 = c.rect
		if c.tipo == "porta" and not eh_jogador:
			var t := Vector2(0.3, 2.0) if c.lado % 2 == 1 else Vector2(2.0, 0.3)
			rect = Rect2(Vector2(c.no.position.x, c.no.position.z) - t / 2, t)
		if rect.size == Vector2.ZERO:
			continue
		var g := rect.grow(raio)
		var p := Vector2(n.position.x, n.position.z)
		if g.has_point(p):
			var saidas := [Vector2(g.position.x, p.y), Vector2(g.end.x, p.y), Vector2(p.x, g.position.y), Vector2(p.x, g.end.y)]
			var melhor: Vector2 = saidas[0]
			for s in saidas:
				if p.distance_to(s) < p.distance_to(melhor):
					melhor = s
			n.position.x = melhor.x
			n.position.z = melhor.y
			bateu = true
	n.position.x = clampf(n.position.x, -MAPA, MAPA)
	n.position.z = clampf(n.position.z, -MAPA, MAPA)
	return bateu


# ---------- laço do jogo ----------

func _noite() -> float:
	return smoothstep(0.58, 0.68, hora) * (1.0 - smoothstep(0.94, 1.0, hora))


func _hora() -> void:
	var n := _noite()
	var tarde := smoothstep(0.46, 0.58, hora) * (1.0 - smoothstep(0.62, 0.7, hora))
	var alto := Color("3f86e0").lerp(Color("050a22"), n).lerp(Color("5a5aa8"), tarde * 0.6)
	var baixo := Color("bfe4f7").lerp(Color("18244a"), n).lerp(Color("ffa45c"), tarde)
	ceu.sky_top_color = alto
	ceu.sky_horizon_color = baixo
	ceu.ground_horizon_color = baixo
	ceu.ground_bottom_color = baixo.darkened(0.3)
	ambiente.fog_light_color = baixo
	ambiente.ambient_light_color = Color("c4d4e8").lerp(Color("4a5ea0"), n)
	ambiente.ambient_light_energy = lerpf(0.48, 0.55, n)
	sol.light_color = Color("fff2d8").lerp(Color("ffb070"), tarde).lerp(Color("90a8ff"), n)
	sol.light_energy = lerpf(0.85, 0.25, n)
	sol.rotation_degrees = Vector3(-55 + tarde * 30, -30 + hora * 60, 0)


func _camera(k: float) -> void:
	var olhar := jogador.position + Vector3(0, 1.9, 0)
	var atras := Vector3(sin(cam_giro) * cos(cam_alto), sin(cam_alto), cos(cam_giro) * cos(cam_alto))
	# chega mais perto quando tem coisa na frente da câmera
	var dist := cam_dist
	var fim := olhar + atras * cam_dist
	for c in casa.values():
		if c.tipo == "piso" or c.tipo == "cama":
			continue
		var t := Vector3(0.4, 2.7, 2.1) if c.lado % 2 == 1 else Vector3(2.1, 2.7, 0.4)
		var base: Vector3 = c.no.position - Vector3(t.x / 2, 0, t.z / 2)
		if c.tipo == "telhado":
			t = Vector3(2.2, 0.5, 2.2)
			base = c.no.position + Vector3(-1.1, 2.55, -1.1)
		var bate = AABB(base, t).intersects_segment(olhar, fim)
		if bate != null:
			dist = minf(dist, maxf(olhar.distance_to(bate) - 0.3, 1.2))
	# árvore na frente da câmera: esconde a copa para o boneco aparecer
	var a := Vector2(jogador.position.x, jogador.position.z)
	var c2 := Vector2(fim.x, fim.z)
	for s in solidos:
		if s.tipo != "arvore":
			continue
		var p := Vector2(s.pos.x, s.pos.z)
		var tapa := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, c2)) < 2.0
		for parte in s.no.get_children():
			if parte.position.y > 2.0:
				parte.visible = not tapa
	var alvo := olhar + atras * dist
	camera.position = camera.position.lerp(alvo, k)
	camera.look_at(olhar + Vector3(0, -0.2, 0))


func _process(delta: float) -> void:
	for f in fogueiras:
		var c: Node3D = f.get_meta("chama")
		c.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.014 + f.position.x) * 0.15)
		c.rotation.y += delta * 2.0
	nuvens.position.x = fmod(nuvens.position.x + delta * 0.6 + 40.0, 80.0) - 40.0
	if not rodando:
		return

	var escuro_antes := _noite() > 0.5
	hora += delta / DIA
	if hora >= 1.0:
		hora -= 1.0
		dia += 1
		hud.avisar("Amanheceu! Dia %d" % dia)
		som("nivel")
		for b in bichos:
			b.no.queue_free()
		bichos.clear()
		_salvar()
	var noite := _noite()
	if noite > 0.5 and not escuro_antes:
		hud.avisar("Anoiteceu... entra em casa ou acende o fogo!")
		som("rosnado")
	_tocar_musica("noite" if noite > 0.5 else "dia")
	_hora()

	golpe = maxf(golpe - delta, 0.0)
	if hud.dedo_bater != -1 and golpe <= 0 and not construindo:
		_bater()
	_andar(delta)
	_bichos_agem(delta)

	proximo_bicho -= delta
	var limite := int(2 + mini(dia, 5) + noite * 4)
	if proximo_bicho <= 0 and bichos.size() < limite:
		_nascer(noite)
		proximo_bicho = lerpf(11.0, 4.0, noite)

	for a in arbustos:
		if a.volta > 0:
			a.volta -= delta
			if a.volta <= 0:
				a.no.get_meta("frutas").visible = true
		elif a.no.position.distance_to(jogador.position) < 1.3:
			a.no.get_meta("frutas").visible = false
			a.volta = 60.0
			comida += 1
			som("pegar")
			hud.avisar("+1 fruta")

	for c in casa.values():
		if c.tipo == "porta":
			var folha: Node3D = c.no.get_meta("folha")
			var aberta: bool = c.no.position.distance_to(jogador.position) < 1.9
			folha.rotation.y = lerp_angle(folha.rotation.y, -1.7 if aberta else 0.0, minf(delta * 8.0, 1.0))

	if fantasma:
		var o := _onde()
		var onde := _posicao_peca(PECAS[peca_atual], o[0], o[1], o[2])
		fantasma.position = onde[0]
		fantasma.rotation.y = onde[1]

	fome = maxf(fome - delta * 0.55, 0.0)
	if fome <= 0:
		vida -= delta * 2.0
	if vida > 0 and fome > 0:
		var cura := 0.4 if fome > 60 else 0.0
		for f in fogueiras:
			if f.position.distance_to(jogador.position) < 4.0:
				cura = 5.0
		vida = minf(vida + delta * cura, 100.0)
	_atualizar_hud()
	_camera(minf(delta * 10.0, 1.0))
	if vida <= 0:
		_morrer()


func _atualizar_hud() -> void:
	hud.barra_vida.value = vida
	hud.barra_fome.value = fome
	hud.itens.lenha.text = str(lenha)
	hud.itens.pedra.text = str(pedra)
	hud.itens.ferro.text = str(ferro)
	hud.itens.comer.text = str(comida)
	hud.rotulo_dia.text = "Dia %d  •  %s" % [dia, "Noite" if _noite() > 0.5 else ("Fim de tarde" if hora > 0.48 else "Manhã" if hora < 0.3 else "Tarde")]
	hud.acoes.trocar.visible = construindo
	hud.rotulos.bater.text = "COLOCAR" if construindo else "BATER"
	hud.rotulos.construir.text = "SAIR" if construindo else "CASA"
	hud.rotulos.trocar.text = "%s %d" % [NOMES[PECAS[peca_atual]], CUSTO[PECAS[peca_atual]]]
	hud.acoes.forjar.visible = arma < 2 and not construindo
	hud.acoes.forjar.modulate.a = 1.0 if (arma == 0 and pedra >= 8 and lenha >= 4) or (arma == 1 and ferro >= 8 and lenha >= 4) else 0.55
	hud.acoes.fogo.modulate.a = 1.0 if lenha >= 5 else 0.55


func _balancar(n: Node3D, fase: float, forca: float) -> void:
	if n.has_meta("pernas"):
		var p: Array = n.get_meta("pernas")
		for i in p.size():
			p[i].rotation.x = sin(fase + i * PI) * forca
	if n.has_meta("patas"):
		var p: Array = n.get_meta("patas")
		for i in p.size():
			p[i].rotation.y = sin(fase * 1.6 + i * 1.7) * forca * 0.5


func _andar(delta: float) -> void:
	var v: Vector2 = hud.direcao
	var teclas := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if teclas != Vector2.ZERO:
		v = teclas.normalized()
	var andando := v.length() > 0.1
	if andando:
		# o controle segue a direção da câmera
		var mover := Vector3(v.x, 0, v.y).rotated(Vector3.UP, cam_giro)
		jogador.position += mover * 5.2 * delta
		jogador.rotation.y = lerp_angle(jogador.rotation.y, atan2(mover.x, mover.z), minf(delta * 14.0, 1.0))
		var antes := int(passo / PI)
		passo += delta * 10.0 * v.length()
		if int(passo / PI) != antes:
			som("passo", -8.0)
	_balancar(jogador, passo, 0.75 * v.length() if andando else 0.0)
	_empurrar(jogador, 0.35, true)
	var bracos: Array = jogador.get_meta("bracos")
	bracos[0].rotation.x = -sin(passo) * 0.6 if andando else 0.0
	bracos[1].rotation.x = -2.5 * sin(golpe / 0.42 * PI) if golpe > 0 else (sin(passo) * 0.5 if andando else 0.0)


func _nascer(noite: float) -> void:
	var tipos := ["lobo", "aranha"] if noite < 0.5 else ["lobo", "aranha", "zumbi", "zumbi"]
	var tipo: String = tipos.pick_random()
	var no: Node3D = M.lobo() if tipo == "lobo" else (M.aranha() if tipo == "aranha" else M.zumbi())
	var d = {"lobo": [3, 3.4, 8.0], "aranha": [3, 3.8, 6.0], "zumbi": [5, 2.3, 12.0]}[tipo]
	for i in 20:
		var a := randf() * TAU
		no.position = jogador.position + Vector3(cos(a), 0, sin(a)) * randf_range(16.0, 24.0)
		if absf(no.position.x) < MAPA and absf(no.position.z) < MAPA:
			break
	add_child(no)
	_empurrar(no, 0.6, false)
	bichos.append({"no": no, "vida": d[0], "rapidez": d[1], "dano": d[2], "espera": 0.0, "fase": randf() * TAU,
		"lado": 1.0 if randf() < 0.5 else -1.0, "desvio": 0.0, "preso": 0.0})


func _bichos_agem(delta: float) -> void:
	for b in bichos.duplicate():
		var no: Node3D = b.no
		var para: Vector3 = jogador.position - no.position
		para.y = 0
		var dist := para.length()
		var rumo := para.normalized()
		var com_medo := false
		for f in fogueiras:
			var longe: Vector3 = no.position - f.position
			longe.y = 0
			if longe.length() < 4.5:
				rumo = longe.normalized()
				com_medo = true
		# contorna o obstáculo em vez de ficar empurrando
		if b.desvio > 0:
			b.desvio -= delta
			rumo = rumo.rotated(Vector3.UP, 1.35 * b.lado)
		no.rotation.y = lerp_angle(no.rotation.y, atan2(rumo.x, rumo.z), minf(delta * 8.0, 1.0))
		b.fase += delta * 9.0
		var andando := com_medo or dist > 1.2
		if andando:
			var antes := no.position
			no.position += rumo * b.rapidez * delta
			if _empurrar(no, 0.55, false):
				var andou := Vector2(no.position.x - antes.x, no.position.z - antes.z).length()
				if andou < b.rapidez * delta * 0.6:
					b.preso += delta
					if b.desvio <= 0:
						b.desvio = 0.7
						if b.preso > 2.0:
							b.lado = -b.lado
			else:
				b.preso = maxf(b.preso - delta, 0.0)
			_balancar(no, b.fase, 0.7)
		# um não entra dentro do outro
		for o in bichos:
			if o != b:
				var d: Vector3 = no.position - o.no.position
				if d.length() < 0.9 and d.length() > 0.001:
					no.position += d.normalized() * (0.9 - d.length()) * 0.5
		_empurrar(no, 0.55, false)
		b.espera = maxf(b.espera - delta, 0.0)
		if not com_medo and dist <= 1.45 and b.espera <= 0 and not _parede_entre(no.position, jogador.position):
			vida -= b.dano
			b.espera = 1.3
			som("ai")
			hud.piscar_dano()
			_balancar_no(jogador)
		# preso de vez ou longe demais: some
		if (b.preso > 7.0 and dist > 8.0) or dist > 42.0:
			no.queue_free()
			bichos.erase(b)


func _parede_entre(a: Vector3, c: Vector3) -> bool:
	for p in casa.values():
		if p.tipo in ["parede", "janela", "porta"]:
			var t := Vector3(0.3, 3, 2.0) if p.lado % 2 == 1 else Vector3(2.0, 3, 0.3)
			var caixa := AABB(p.no.position - Vector3(t.x / 2, 0, t.z / 2), t)
			if caixa.intersects_segment(a + Vector3(0, 1, 0), c + Vector3(0, 1, 0)) != null:
				return true
	return false


func _notification(oque: int) -> void:
	if oque == NOTIFICATION_APPLICATION_PAUSED or oque == NOTIFICATION_WM_GO_BACK_REQUEST or oque == NOTIFICATION_WM_CLOSE_REQUEST:
		if rodando and foto == "":
			_salvar()
			rodando = false
			hud.abrir_menu("PAUSADO", "Teu jogo foi salvo.", [["VOLTAR", Color("3c7a32"), func():
				rodando = true
				hud.fechar_menu()]])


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
			hud.bt_atualizar.visible = true)
	req.request(REPO + "releases/latest/download/version.json")


# ---------- capturas para teste ----------

func _tirar(nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(foto + "/" + nome + ".png")


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _fotografar() -> void:
	DirAccess.make_dir_recursive_absolute(foto)
	await _esperar(1.5)
	await _tirar("1-menu")
	_novo()
	await _esperar(1.0)
	await _tirar("2-inicio")
	# monta uma casinha usando as próprias funções de construir
	lenha = 80
	for x in [0, 1]:
		for z in [0, 1]:
			_colocar_peca("piso", x + 2, z + 2, 0)
	for x in [2, 3]:
		_colocar_peca("parede" if x == 2 else "porta", x, 2, 2)
		_colocar_peca("janela", x, 3, 0)
	for z in [2, 3]:
		_colocar_peca("parede", 2, z, 3)
		_colocar_peca("janela", 3, z, 1)
	_colocar_peca("cama", 2, 3, 0)
	_colocar_peca("telhado", 2, 3, 0)
	_colocar_peca("telhado", 3, 3, 0)
	jogador.position = Vector3(6, 0, -1)
	jogador.rotation.y = 0
	cam_giro = PI + 0.25
	construindo = true
	_fantasma()
	await _esperar(1.0)
	await _tirar("3-casa")
	construindo = false
	_fantasma()
	hora = 0.53
	cam_giro = PI - 0.5
	for i in 3:
		_nascer(1.0)
	for i in bichos.size():
		bichos[i].no.position = jogador.position + Vector3(i * 2.0 - 2.0, 0, 3.5)
	await _esperar(0.3)
	await _tirar("4-tarde")
	hora = 0.75
	lenha = 40
	pedra = 20
	_forjar()
	jogador.rotation.y = 0
	_acender()
	await _esperar(1.0)
	for i in 8:
		_bater()
		await _esperar(0.45)
	await _tirar("5-noite")
	# teste de colisão: bicho atrás de uma rocha precisa dar a volta
	for b in bichos:
		b.no.queue_free()
	bichos.clear()
	fogueiras.clear()
	var rocha = null
	for s in solidos:
		if s.tipo == "pedra" and absf(s.pos.x) < 30 and absf(s.pos.z) < 30:
			rocha = s
			break
	jogador.position = rocha.pos + Vector3(0, 0, 4)
	_nascer(0.0)
	bichos[0].no.position = rocha.pos + Vector3(0, 0, -3)
	var chegou := false
	for i in 40:
		await _esperar(0.1)
		vida = 100.0
		if bichos[0].no.position.distance_to(jogador.position) < 1.6:
			chegou = true
			break
	print("BICHO CONTORNOU=", chegou)
	_salvar()
	var antes := casa.size()
	vida = 0
	await _esperar(0.5)
	await _tirar("6-caiu")
	_reviver()
	var dia_salvo := dia
	_continuar()
	print("CAPTURAS OK casa=%d/%d dia=%d/%d arma=%d" % [casa.size(), antes, dia, dia_salvo, arma])
	DirAccess.remove_absolute(SALVO)
	get_tree().quit()
