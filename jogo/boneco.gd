# Personagem com esqueleto e animações (Universal Animation Library, Quaternius, CC0).
# O modelo olha para +Z dentro do nó "r", que é girado para o jogo olhar para -Z.
extends RefCounted

const M = preload("res://modelos.gd")
const MODELO := "res://anim/AnimationLibrary_Godot_Standard.gltf"
const LACOS := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Swim_Fwd", "Jump", "Dance",
	"Idle_Talking", "Sitting_Idle", "Spell_Simple_Idle", "Idle_Torch", "Driving", "Sword_Idle"]

# regiões do corpo, na ordem das cores do material
enum {PELE, CAMISA, CALCA, SAPATO, ESCURO, LUVA, CABELO, DETALHE}

# manga: 0 comprida, 1 curta, 2 regata. padrão: 0 liso, 1 listras, 2 camuflado, 3 xadrez,
# 4 faixa lateral, 5 jaqueta aberta, 6 uniforme listrado, 7 linhas neon, 8 florido
const CONJUNTOS := [
	{"nome": "Recruta", "camisa": "5f6b3a", "calca": "8a7650", "sapato": "4a3424", "luva": "", "det": "c9b27a", "manga": 1, "curta": false, "padrao": 0, "bota": 0.3, "acess": ["cinto", "gola", "dogtag"]},
	{"nome": "Sombra", "camisa": "17181d", "calca": "1f2027", "sapato": "0e0e11", "luva": "22232a", "det": "c8202c", "manga": 0, "curta": false, "padrao": 4, "bota": 0.36, "acess": ["capuz", "mascara", "cinto", "joelheiras"]},
	{"nome": "Selva", "camisa": "4c6134", "calca": "43562e", "sapato": "33291c", "luva": "2e3322", "det": "8c8a52", "manga": 0, "curta": false, "padrao": 2, "bota": 0.34, "acess": ["chapeu_selva", "cinto", "gola", "joelheiras"]},
	{"nome": "Deserto", "camisa": "c2a671", "calca": "b0935f", "sapato": "7a5c3a", "luva": "6b5335", "det": "8a6a42", "manga": 1, "curta": false, "padrao": 2, "bota": 0.33, "acess": ["bandana", "oculos_taticos", "cachecol", "cinto", "ombreira_esq"]},
	{"nome": "Nevasca", "camisa": "e8edf2", "calca": "7d8794", "sapato": "3b414b", "luva": "2f3743", "det": "3f8fd0", "manga": 0, "curta": false, "padrao": 4, "bota": 0.38, "acess": ["gorro", "capuz_pelo", "gola_pelo", "cinto"]},
	{"nome": "Moleton", "camisa": "c8342b", "calca": "3a5684", "sapato": "f2f2f2", "luva": "", "det": "f4f4f4", "manga": 0, "curta": false, "padrao": 0, "bota": 0.17, "acess": ["capuz_baixo", "fone", "bolso_frente"]},
	{"nome": "Verão", "camisa": "17a2b8", "calca": "d9c28f", "sapato": "8a5a32", "luva": "", "det": "ffd23f", "manga": 1, "curta": true, "padrao": 8, "bota": 0.11, "acess": ["chapeu_palha", "oculos", "colar"]},
	{"nome": "Camisa 10", "camisa": "f5c518", "calca": "1f4fb0", "sapato": "17181b", "luva": "", "det": "1f8a4c", "manga": 1, "curta": true, "padrao": 6, "bota": 0.15, "acess": ["faixa", "numero", "meiao"]},
	{"nome": "Chefão", "camisa": "20222a", "calca": "20222a", "sapato": "0d0d0f", "luva": "", "det": "eef0f4", "manga": 0, "curta": false, "padrao": 5, "bota": 0.14, "acess": ["gravata", "oculos", "lapela", "cinto"]},
	{"nome": "Motoqueiro", "camisa": "2b1d17", "calca": "2f4466", "sapato": "1a1412", "luva": "171210", "det": "9aa0a8", "manga": 0, "curta": false, "padrao": 5, "bota": 0.34, "acess": ["bandana_pescoco", "lapela", "cinto", "oculos", "corrente"]},
	{"nome": "Tropa de Choque", "camisa": "1f2c44", "calca": "1b263b", "sapato": "0f1115", "luva": "11141a", "det": "59636f", "manga": 0, "curta": false, "padrao": 0, "bota": 0.38, "acess": ["capacete_tatico", "colete_tatico", "joelheiras", "cotoveleiras", "cinto", "balaclava"]},
	{"nome": "Neon", "camisa": "3a1d6e", "calca": "17142e", "sapato": "eaeaff", "luva": "17142e", "det": "2ff5e0", "manga": 0, "curta": false, "padrao": 7, "bota": 0.22, "acess": ["visor_neon", "fone", "ombreiras_neon", "cinto"]},
	{"nome": "Vaqueiro", "camisa": "a8402f", "calca": "4a5f80", "sapato": "6b3f22", "luva": "7a522e", "det": "e8d8b8", "manga": 0, "curta": false, "padrao": 3, "bota": 0.4, "acess": ["chapeu_cowboy", "bandana_pescoco", "colete_couro", "cinto"]},
	{"nome": "Ronin", "camisa": "8e1f24", "calca": "23232b", "sapato": "15151a", "luva": "1c1c22", "det": "d9a441", "manga": 2, "curta": false, "padrao": 5, "bota": 0.3, "acess": ["testeira", "ombreiras", "faixa_cintura", "bracadeiras", "joelheiras"]},
	{"nome": "Lenda Dourada", "camisa": "f1efe8", "calca": "22242c", "sapato": "d9a81e", "luva": "d9a81e", "det": "f0bd2e", "manga": 0, "curta": false, "padrao": 7, "bota": 0.34, "acess": ["coroa", "ombreiras", "capa", "cinto", "bracadeiras"]},
]
const PENTEADOS := ["Curto", "Topete", "Moicano", "Comprido", "Coque", "Careca"]
const CHAPEUS := ["capuz", "chapeu_selva", "bandana", "gorro", "capuz_pelo", "chapeu_palha", "capacete_tatico", "chapeu_cowboy"]

static var _cena: PackedScene
static var _malha: ArrayMesh
static var _sombreador: Shader
static var _materiais := {}


# região pela posição em repouso (pose em T); o mesmo cálculo está no sombreador
static func _regiao(p: Vector3) -> int:
	var x := absf(p.x)
	if x > 0.19 and p.y > 1.28:
		if x < 0.47:
			return DETALHE if x > 0.37 and x < 0.41 else CAMISA
		return PELE if x < 0.67 else LUVA
	if p.y > 1.745 or (p.z < -0.015 and p.y > 1.62) or (p.z < 0.045 and p.y > 1.715):
		return CABELO
	if p.y > 1.565 or (p.y > 1.505 and x < 0.072):
		return PELE
	if p.y > 1.05:
		return DETALHE if p.z > 0.02 and x < 0.022 else CAMISA
	if p.y > 0.985:
		return ESCURO
	return CALCA if p.y > 0.25 else SAPATO


static func _preparar() -> void:
	if _malha:
		return
	_cena = load(MODELO)
	var n := _cena.instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ossos := PackedInt32Array()
	var pesos := PackedFloat32Array()
	var indices := PackedInt32Array()
	var origem: Mesh = mi.mesh
	for s in origem.get_surface_count():
		var a := origem.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var por: int = bs.size() / vs.size()
		var base := pos.size()
		for v in vs.size():
			var r := _regiao(vs[v])
			# roupa um pouco folgada
			var folga: float = [0.0, 0.016, 0.018, 0.02, 0.012, 0.004, 0.012, 0.018][r]
			pos.append(vs[v] + ns[v] * folga)
			nor.append(ns[v])
			uv.append(Vector2(vs[v].x, vs[v].y))
			uv2.append(Vector2(vs[v].z, 0))
			for k in 4:
				ossos.append(bs[v * por + k])
				pesos.append(ws[v * por + k])
		for i in a[Mesh.ARRAY_INDEX]:
			indices.append(base + i)
	var novo := []
	novo.resize(Mesh.ARRAY_MAX)
	novo[Mesh.ARRAY_VERTEX] = pos
	novo[Mesh.ARRAY_NORMAL] = nor
	novo[Mesh.ARRAY_TEX_UV] = uv
	novo[Mesh.ARRAY_TEX_UV2] = uv2
	novo[Mesh.ARRAY_BONES] = ossos
	novo[Mesh.ARRAY_WEIGHTS] = pesos
	novo[Mesh.ARRAY_INDEX] = indices
	# versões mais leves para quem está longe
	var imp := ImporterMesh.new()
	imp.add_surface(Mesh.PRIMITIVE_TRIANGLES, novo)
	imp.generate_lods(60.0, 25.0, [])
	_malha = imp.get_mesh()
	n.free()
	_sombreador = Shader.new()
	_sombreador.code = """shader_type spatial;
uniform vec4 cores[8] : source_color;
uniform int manga = 0;
uniform int curta = 0;
uniform int padrao = 0;
uniform float bota = 0.25;

float sorte(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float ruido(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(sorte(i), sorte(i + vec3(1,0,0)), f.x), mix(sorte(i + vec3(0,1,0)), sorte(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(sorte(i + vec3(0,0,1)), sorte(i + vec3(1,0,1)), f.x), mix(sorte(i + vec3(0,1,1)), sorte(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void fragment() {
	float x = abs(UV.x);
	float y = UV.y;
	float z = UV2.x;
	int regiao = 3;
	bool braco = x > 0.19 && y > 1.28;
	float sombra = 1.0;   // costuras e dobras
	if (braco) {
		float fim = manga == 0 ? 0.665 : (manga == 1 ? 0.40 : 0.235);
		if (x < fim) {
			regiao = 1;
			if (x > fim - 0.03) sombra = 0.68;
		} else regiao = x < 0.668 ? 0 : 5;
	} else if (y > 1.745 || (z < -0.015 && y > 1.62) || (z < 0.045 && y > 1.715)) {
		regiao = 6;
	} else if (y > 1.565 || (y > 1.505 && x < 0.072)) {
		regiao = 0;
	} else if (y > 1.035) {
		regiao = 1;
		if (manga == 2 && y > 1.42 && x > 0.13) regiao = 0;
		if (y < 1.06) sombra = 0.7;
	} else if (y > 0.985) {
		regiao = 4;
	} else if (y > bota) {
		regiao = (curta == 1 && y < 0.56) ? 0 : 2;
		if (curta == 1 && y >= 0.56 && y < 0.59) sombra = 0.7;
	} else if (y < 0.035) {
		sombra = 0.45;       // sola
	} else if (y > bota - 0.025) {
		sombra = 0.65;
	}
	vec3 cor = cores[regiao].rgb;
	bool camisa = regiao == 1;
	bool pano = regiao == 1 || regiao == 2;
	if (padrao == 1 && camisa && fract(y * 14.0) < 0.35) cor = cores[7].rgb;
	if (padrao == 2 && pano) {
		vec3 q = vec3(UV.x, UV.y, z) * 17.0;
		float n = ruido(q) * 0.7 + ruido(q * 2.3) * 0.3;
		if (n > 0.6) cor *= 0.55;
		else if (n < 0.38) cor = mix(cor, cores[7].rgb, 0.75);
	}
	if (padrao == 3 && camisa) {
		float a = step(0.5, fract((braco ? UV.x : UV.x) * 16.0));
		float b = step(0.5, fract((braco ? z : y) * 16.0));
		cor = mix(cor, cores[7].rgb * 0.35, (a + b) * 0.33);
	}
	if (padrao == 4 && pano && ((!braco && x > 0.125 && y < 1.3) || (braco && y > 1.475))) cor = cores[7].rgb;
	if (padrao == 5 && camisa && !braco && z > 0.0) {
		float abre = 0.02 + max(y - 1.1, 0.0) * 0.17;
		if (x < abre) cor = cores[7].rgb;
		else if (x < abre + 0.014) cor *= 0.5;
	}
	if (padrao == 6 && camisa && !braco && fract(x * 17.0) < 0.3) cor = cores[7].rgb;
	if (padrao == 7 && pano) {
		bool linha = abs(x - 0.075) < 0.007 && !braco && z > 0.0;
		linha = linha || (abs(y - 1.3 - x * 0.45) < 0.008 && !braco);
		linha = linha || (braco && abs(y - 1.44) < 0.008);
		linha = linha || (regiao == 2 && abs(x - 0.135) < 0.008);
		if (linha) { cor = cores[7].rgb; EMISSION = cor * 0.7; }
	}
	if (padrao == 8 && camisa) {
		vec3 q = vec3(UV.x, UV.y, z) * 19.0;
		float d = length(fract(q) - 0.5);
		if (d < 0.34 && sorte(floor(q)) > 0.45) cor = d < 0.12 ? vec3(1.0) : cores[7].rgb;
	}
	// trama do tecido e costura no meio
	if (pano) {
		cor *= 0.93 + ruido(vec3(UV.x, UV.y, z) * 90.0) * 0.14;
		cor *= 0.9 + ruido(vec3(UV.x * 9.0, UV.y * 22.0, z * 9.0)) * 0.2;
		if (regiao == 2 && x < 0.006) sombra = 0.6;
	}
	ALBEDO = cor * sombra;
	ROUGHNESS = regiao == 3 || regiao == 4 ? 0.55 : 0.85;
	RIM = 0.25;
}
"""


static func _material(c: Dictionary, pele: Color, cabelo: Color, careca: bool) -> ShaderMaterial:
	var chave := str([c.nome, pele, cabelo, careca])
	if not _materiais.has(chave):
		var cores: Array[Color] = [pele, Color(c.camisa), Color(c.calca), Color(c.sapato), Color("1d1a18"),
			pele if c.luva == "" else Color(c.luva), pele if careca else cabelo, Color(c.det)]
		var m := ShaderMaterial.new()
		m.shader = _sombreador
		m.set_shader_parameter("cores", cores)
		m.set_shader_parameter("manga", int(c.manga))
		m.set_shader_parameter("curta", 1 if c.curta else 0)
		m.set_shader_parameter("padrao", int(c.padrao))
		m.set_shader_parameter("bota", float(c.bota))
		_materiais[chave] = m
	return _materiais[chave]


# nó preso a um osso cujos filhos usam as coordenadas do modelo em repouso
static func _preso(sk: Skeleton3D, osso: String) -> Node3D:
	var at := BoneAttachment3D.new()
	sk.add_child(at)
	at.bone_name = osso
	var n := Node3D.new()
	n.transform = sk.get_bone_global_rest(sk.find_bone(osso)).affine_inverse()
	at.add_child(n)
	return n


static func _no(pai: Node3D, pos := Vector3.ZERO, giro := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = giro
	pai.add_child(n)
	return n


# v: {conjunto, pele, cabelo, penteado}; olha para -Z
static func pessoa(v: Dictionary) -> Node3D:
	_preparar()
	var p := Node3D.new()
	var r := _no(p, Vector3.ZERO, Vector3(0, PI, 0))
	var n: Node3D = _cena.instantiate()
	r.add_child(n)
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	mi.mesh = _malha
	mi.lod_bias = 2.0   # versões leves só de longe, senão as cores da roupa borram
	var c: Dictionary = CONJUNTOS[int(v.conjunto) % CONJUNTOS.size()]
	var pele := Color(v.pele)
	var cabelo := Color(v.cabelo)
	var penteado := int(v.penteado) % PENTEADOS.size()
	mi.material_override = _material(c, pele, cabelo, penteado == 5)
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for nome in LACOS:
		ap.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	var j := {"r": r, "sk": sk, "ap": ap, "mi": mi}
	var det := Color(c.det)

	# peças presas em cada osso
	var pecas := {}
	for osso in ["head", "spine.003", "hips", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "shin.L", "shin.R"]:
		pecas[osso] = Node3D.new()
	_rosto(pecas["head"], pele, cabelo)
	var chapeu := false
	for a in c.acess:
		chapeu = chapeu or a in CHAPEUS
	if not chapeu:
		_penteado(pecas["head"], penteado, cabelo)
	elif penteado == 3:
		_penteado(pecas["head"], 3, cabelo)
	for a in c.acess:
		_acessorio(a, pecas, c, det)
	var soltas := {}
	for osso in pecas:
		if pecas[osso].get_child_count() == 0:
			pecas[osso].free()
			continue
		var malha := M.fundir(pecas[osso])
		malha.visibility_range_end = 55.0
		soltas[osso] = malha
		_preso(sk, "DEF-" + osso).add_child(malha)

	var cab := _preso(sk, "DEF-head")
	var peito := _preso(sk, "DEF-spine.003")
	var colete := Node3D.new()
	_colete(colete, Color("3b4732"), Color("2b3425"))
	j.colete = M.fundir(colete)
	peito.add_child(j.colete)
	var cap := Node3D.new()
	M.bola(cap, 0.128, Vector3(0, 1.758, -0.005), Color("4a5538")).scale = Vector3(1.02, 0.74, 1.12)
	M.aro(cap, 0.122, 0.145, Vector3(0, 1.737, -0.005), Color("39422c")).scale.z = 1.12
	M.cubo(cap, Vector3(0.05, 0.03, 0.02), Vector3(0, 1.775, 0.135), Color("1b1e18"))
	j.capacete = M.fundir(cap)
	cab.add_child(j.capacete)
	j.mochila = _no(peito, Vector3(0, 1.27, -0.2))
	var mochila := Node3D.new()
	M.bola(mochila, 0.16, Vector3.ZERO, Color("5d5137")).scale = Vector3(0.95, 1.12, 0.52)
	M.cubo(mochila, Vector3(0.2, 0.14, 0.06), Vector3(0, -0.06, -0.08), Color("47402c"))
	M.cubo(mochila, Vector3(0.21, 0.02, 0.065), Vector3(0, 0.02, -0.08), det)
	for s in [-1.0, 1.0]:
		M.tubo(mochila, 0.038, 0.038, 0.15, Vector3(0.15 * s, -0.05, -0.02), Color("47402c"))
		M.cubo(mochila, Vector3(0.035, 0.3, 0.015), Vector3(0.1 * s, 0.05, 0.33), Color("2e281c"))
	M.tubo(mochila, 0.055, 0.055, 0.32, Vector3(0, 0.19, -0.01), det).rotation.z = PI / 2
	j.mochila.add_child(M.fundir(mochila))
	j.suporte = _no(r)
	j.mao = _no(j.suporte, Vector3.ZERO, Vector3(0, PI, 0))
	j.costas0 = _no(peito, Vector3(-0.05, 1.3, -0.3), Vector3(PI / 2, 0, 0.7))
	j.costas1 = _no(peito, Vector3(0.08, 1.3, -0.33), Vector3(PI / 2, 0, -0.7))
	j.coldre = _no(_preso(sk, "DEF-thigh.R"), Vector3(-0.19, 0.75, 0.02), Vector3(-PI / 2, PI, 0))
	j.colete.visible = false
	j.capacete.visible = false
	j.mochila.visible = false
	for nome in ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck",
			"DEF-upper_arm.L", "DEF-forearm.L", "DEF-upper_arm.R", "DEF-forearm.R",
			"DEF-thigh.L", "DEF-shin.L", "DEF-thigh.R", "DEF-shin.R", "DEF-hand.L", "DEF-hand.R", "DEF-head"]:
		j[nome] = sk.find_bone(nome)
	p.set_meta("j", j)
	p.set_meta("anim", "")
	p.set_meta("solto", 0.0)
	p.set_meta("chao", 0.0)
	_tocar(p, ap, "Idle", 1.0, 0.0)
	ap.advance(0.0)
	return p


static func _rosto(n: Node3D, pele: Color, cabelo: Color) -> void:
	for s in [-1.0, 1.0]:
		M.bola(n, 0.017, Vector3(0.033 * s, 1.69, 0.093), Color("f6f3ec")).scale = Vector3(1.15, 0.72, 0.8)
		M.bola(n, 0.0085, Vector3(0.032 * s, 1.69, 0.107), Color("3a2414")).scale.z = 0.6
		M.bola(n, 0.0042, Vector3(0.032 * s, 1.69, 0.112), Color("0c0806"))
		M.cubo(n, Vector3(0.044, 0.009, 0.014), Vector3(0.035 * s, 1.713, 0.104), cabelo.darkened(0.25)).rotation.z = 0.1 * s
		M.bola(n, 0.022, Vector3(0.096 * s, 1.67, 0.008), pele.darkened(0.08)).scale = Vector3(0.45, 1.25, 0.85)
	M.bola(n, 0.017, Vector3(0, 1.662, 0.105), pele.darkened(0.06)).scale = Vector3(0.75, 1.3, 0.9)
	M.cubo(n, Vector3(0.042, 0.009, 0.012), Vector3(0, 1.625, 0.095), pele.darkened(0.42))
	M.cubo(n, Vector3(0.032, 0.006, 0.012), Vector3(0, 1.617, 0.094), pele.darkened(0.22))


static func _penteado(n: Node3D, qual: int, cor: Color) -> void:
	match qual:
		0:
			M.bola(n, 0.102, Vector3(0, 1.748, -0.012), cor).scale = Vector3(0.98, 0.78, 1.08)
		1:
			M.bola(n, 0.104, Vector3(0, 1.752, -0.012), cor).scale = Vector3(0.98, 0.8, 1.08)
			M.bola(n, 0.065, Vector3(0.012, 1.808, 0.048), cor).scale = Vector3(1.25, 0.7, 1.1)
		2:
			for i in 6:
				var a := -1.0 + i * 0.42
				M.cubo(n, Vector3(0.026, 0.085, 0.042), Vector3(0, 1.74 + cos(a) * 0.09, sin(a) * 0.1), cor).rotation.x = a
		3:
			M.bola(n, 0.11, Vector3(0, 1.742, -0.022), cor).scale = Vector3(1.04, 0.9, 1.06)
			M.bola(n, 0.1, Vector3(0, 1.64, -0.06), cor).scale = Vector3(1.05, 1.35, 0.55)
			for s in [-1.0, 1.0]:
				M.bola(n, 0.04, Vector3(0.09 * s, 1.64, -0.005), cor).scale = Vector3(0.6, 2.4, 1.0)
		4:
			M.bola(n, 0.102, Vector3(0, 1.748, -0.012), cor).scale = Vector3(0.98, 0.8, 1.08)
			M.bola(n, 0.048, Vector3(0, 1.82, -0.055), cor)


static func _colete(n: Node3D, cor: Color, escuro: Color) -> void:
	M.bola(n, 0.178, Vector3(0, 1.27, 0.0), cor).scale = Vector3(1.1, 1.0, 1.0)
	for x in [-0.085, 0.0, 0.085]:
		M.cubo(n, Vector3(0.068, 0.092, 0.05), Vector3(x, 1.17, 0.17), escuro)
		M.cubo(n, Vector3(0.07, 0.022, 0.056), Vector3(x, 1.215, 0.172), cor.lightened(0.12))
	M.cubo(n, Vector3(0.17, 0.085, 0.03), Vector3(0, 1.31, 0.175), escuro)
	for s in [-1.0, 1.0]:
		M.cubo(n, Vector3(0.062, 0.12, 0.3), Vector3(0.105 * s, 1.42, -0.005), escuro)
		M.cubo(n, Vector3(0.022, 0.035, 0.022), Vector3(0.105 * s, 1.385, 0.172), Color("8b8f96"))


static func _acessorio(nome: String, pecas: Dictionary, c: Dictionary, det: Color) -> void:
	var cab: Node3D = pecas["head"]
	var peito: Node3D = pecas["spine.003"]
	var quadril: Node3D = pecas["hips"]
	var camisa := Color(c.camisa)
	var escuro := Color("1c1d21")
	var couro := Color("5a3a22")
	var metal := Color("b9bec6")
	match nome:
		"cinto":
			M.aro(quadril, 0.128, 0.158, Vector3(0, 1.0, -0.01), escuro).scale.z = 0.82
			M.cubo(quadril, Vector3(0.05, 0.042, 0.02), Vector3(0, 1.0, 0.122), det)
			for s in [-1.0, 1.0]:
				M.cubo(quadril, Vector3(0.052, 0.085, 0.05), Vector3(0.135 * s, 0.965, 0.062), couro.darkened(0.25))
				M.cubo(quadril, Vector3(0.054, 0.02, 0.054), Vector3(0.135 * s, 1.005, 0.062), couro)
		"faixa_cintura":
			M.aro(quadril, 0.125, 0.165, Vector3(0, 1.005, -0.01), det).scale = Vector3(1, 1.8, 0.82)
			for s in [-1.0, 1.0]:
				M.cubo(quadril, Vector3(0.042, 0.24, 0.016), Vector3(0.028 * s + 0.07, 0.87, 0.145), det).rotation.z = 0.12 * s
		"gola":
			M.aro(peito, 0.058, 0.084, Vector3(0, 1.512, -0.008), camisa.darkened(0.25))
		"gola_pelo":
			M.aro(peito, 0.064, 0.125, Vector3(0, 1.5, -0.012), Color("f4efe6"))
		"dogtag":
			M.cubo(peito, Vector3(0.006, 0.13, 0.006), Vector3(0, 1.43, 0.14), metal)
			M.cubo(peito, Vector3(0.03, 0.048, 0.01), Vector3(0, 1.35, 0.155), metal)
		"colar", "corrente":
			var t := M.aro(peito, 0.072, 0.086, Vector3(0, 1.465, 0.045), Color("e8b53a"))
			t.rotation.x = 0.7
			M.bola(peito, 0.022, Vector3(0, 1.385, 0.14), Color("e8b53a"))
		"mascara":
			M.bola(cab, 0.094, Vector3(0, 1.608, 0.03), escuro).scale = Vector3(0.98, 0.68, 1.0)
			M.cubo(cab, Vector3(0.18, 0.014, 0.15), Vector3(0, 1.645, 0.04), det)
		"balaclava":
			M.bola(cab, 0.098, Vector3(0, 1.605, 0.022), escuro).scale = Vector3(1.0, 0.72, 1.06)
		"capuz", "capuz_pelo":
			M.bola(cab, 0.13, Vector3(0, 1.726, -0.04), camisa).scale = Vector3(1.0, 1.04, 0.92)
			M.bola(cab, 0.1, Vector3(0, 1.6, -0.07), camisa).scale = Vector3(1.2, 0.8, 0.8)
			if nome == "capuz_pelo":
				var t := M.aro(cab, 0.092, 0.135, Vector3(0, 1.69, 0.035), Color("f4efe6"))
				t.rotation.x = PI / 2
				t.scale = Vector3(1.0, 1.0, 1.2)
		"capuz_baixo":
			M.bola(peito, 0.12, Vector3(0, 1.45, -0.12), camisa.darkened(0.12)).scale = Vector3(1.05, 0.72, 0.62)
			for s in [-1.0, 1.0]:
				M.cubo(peito, Vector3(0.007, 0.15, 0.007), Vector3(0.028 * s, 1.39, 0.152), det)
		"bolso_frente":
			M.cubo(peito, Vector3(0.19, 0.085, 0.03), Vector3(0, 1.14, 0.125), camisa.darkened(0.18))
		"bandana":
			M.bola(cab, 0.108, Vector3(0, 1.755, -0.012), det).scale = Vector3(1.0, 0.7, 1.1)
			M.bola(cab, 0.028, Vector3(0, 1.74, -0.132), det)
			M.cubo(cab, Vector3(0.03, 0.09, 0.012), Vector3(0.025, 1.69, -0.135), det).rotation.z = 0.35
		"bandana_pescoco":
			M.aro(peito, 0.05, 0.096, Vector3(0, 1.505, 0.0), det if c.padrao == 3 else Color("b3242c"))
			M.cubo(peito, Vector3(0.075, 0.075, 0.016), Vector3(0, 1.455, 0.122), Color("b3242c")).rotation = Vector3(-0.3, 0, PI / 4)
		"cachecol":
			M.aro(peito, 0.05, 0.112, Vector3(0, 1.51, -0.005), det)
			M.cubo(peito, Vector3(0.075, 0.22, 0.025), Vector3(0.06, 1.39, 0.15), det).rotation.z = 0.1
		"oculos", "oculos_taticos":
			var cor := Color("101418") if nome == "oculos" else Color("e0902a")
			var alto := 1.69 if nome == "oculos" else 1.742
			for s in [-1.0, 1.0]:
				M.cubo(cab, Vector3(0.056, 0.032, 0.012), Vector3(0.035 * s, alto, 0.119), cor)
				M.cubo(cab, Vector3(0.008, 0.01, 0.12), Vector3(0.093 * s, alto + 0.006, 0.062), Color("2a2c31"))
			M.cubo(cab, Vector3(0.02, 0.007, 0.01), Vector3(0, alto + 0.008, 0.12), Color("2a2c31"))
		"visor_neon":
			M.cubo(cab, Vector3(0.175, 0.038, 0.03), Vector3(0, 1.692, 0.107), det, true)
			for s in [-1.0, 1.0]:
				M.cubo(cab, Vector3(0.016, 0.03, 0.11), Vector3(0.096 * s, 1.692, 0.05), escuro)
		"fone":
			for s in [-1.0, 1.0]:
				M.tubo(cab, 0.038, 0.038, 0.032, Vector3(0.108 * s, 1.675, 0.0), escuro).rotation.z = PI / 2
				M.tubo(cab, 0.022, 0.022, 0.036, Vector3(0.112 * s, 1.675, 0.0), det).rotation.z = PI / 2
			for i in 7:
				var a := -1.2 + i * 0.4
				M.cubo(cab, Vector3(0.055, 0.016, 0.028), Vector3(sin(a) * 0.116, 1.71 + cos(a) * 0.125, 0.0), escuro).rotation.z = -a
		"gorro":
			M.bola(cab, 0.11, Vector3(0, 1.768, -0.008), det).scale = Vector3(1.0, 0.82, 1.08)
			M.aro(cab, 0.092, 0.118, Vector3(0, 1.738, -0.008), det.darkened(0.3)).scale.z = 1.08
			M.bola(cab, 0.035, Vector3(0, 1.87, -0.012), Color("f4f4f4"))
		"chapeu_selva":
			M.tubo(cab, 0.19, 0.195, 0.014, Vector3(0, 1.752, 0.0), camisa.darkened(0.15))
			M.tubo(cab, 0.098, 0.11, 0.085, Vector3(0, 1.8, -0.005), camisa)
			M.aro(cab, 0.1, 0.118, Vector3(0, 1.772, -0.005), det)
		"chapeu_palha":
			M.tubo(cab, 0.215, 0.225, 0.014, Vector3(0, 1.752, 0.0), Color("e3c27a"))
			M.tubo(cab, 0.09, 0.108, 0.09, Vector3(0, 1.805, -0.005), Color("d9b468"))
			M.aro(cab, 0.096, 0.116, Vector3(0, 1.772, -0.005), Color("c4463a"))
		"chapeu_cowboy":
			var aba := M.tubo(cab, 0.205, 0.215, 0.016, Vector3(0, 1.755, 0.0), couro)
			aba.scale.z = 0.92
			for s in [-1.0, 1.0]:
				M.cubo(cab, Vector3(0.06, 0.012, 0.24), Vector3(0.19 * s, 1.782, 0), couro).rotation.z = 0.55 * s
			M.tubo(cab, 0.075, 0.108, 0.12, Vector3(0, 1.82, -0.005), couro)
			M.aro(cab, 0.092, 0.112, Vector3(0, 1.784, -0.005), Color("26160c"))
		"capacete_tatico":
			M.bola(cab, 0.128, Vector3(0, 1.748, -0.01), Color("222b3a")).scale = Vector3(1.02, 0.82, 1.12)
			M.cubo(cab, Vector3(0.17, 0.05, 0.015), Vector3(0, 1.775, 0.135), Color("6fc3e0"))
			M.cubo(cab, Vector3(0.19, 0.012, 0.03), Vector3(0, 1.748, 0.125), escuro)
			for s in [-1.0, 1.0]:
				M.cubo(cab, Vector3(0.03, 0.07, 0.07), Vector3(0.122 * s, 1.69, 0.0), escuro)
		"testeira":
			M.aro(cab, 0.094, 0.11, Vector3(0, 1.735, -0.008), det).scale.z = 1.1
			for s in [-1.0, 1.0]:
				M.cubo(cab, Vector3(0.022, 0.16, 0.008), Vector3(0.03 * s, 1.66, -0.135), det).rotation.z = 0.25 * s
		"coroa":
			M.aro(cab, 0.075, 0.098, Vector3(0, 1.815, -0.008), det)
			for i in 6:
				var a := i * TAU / 6.0
				M.tubo(cab, 0.0, 0.017, 0.06, Vector3(sin(a) * 0.087, 1.85, cos(a) * 0.087 - 0.008), det)
			M.bola(cab, 0.014, Vector3(0, 1.82, 0.09), Color("c8202c"))
		"colete_tatico":
			_colete(peito, Color("1b2230"), Color("10151f"))
			M.cubo(peito, Vector3(0.12, 0.035, 0.012), Vector3(0, 1.34, 0.196), Color("e8e8e8"))
		"colete_couro":
			for s in [-1.0, 1.0]:
				M.cubo(peito, Vector3(0.085, 0.34, 0.03), Vector3(0.105 * s, 1.27, 0.132), couro).rotation.z = -0.1 * s
			M.cubo(peito, Vector3(0.27, 0.36, 0.035), Vector3(0, 1.27, -0.13), couro)
			M.bola(peito, 0.018, Vector3(-0.1, 1.36, 0.155), Color("e8b53a"))
		"gravata":
			M.cubo(peito, Vector3(0.028, 0.03, 0.02), Vector3(0, 1.462, 0.142), Color("a51f28"))
			M.cubo(peito, Vector3(0.036, 0.22, 0.012), Vector3(0, 1.335, 0.155), Color("a51f28"))
			M.cubo(peito, Vector3(0.024, 0.024, 0.01), Vector3(0, 1.225, 0.155), Color("a51f28")).rotation.z = PI / 4
		"lapela":
			for s in [-1.0, 1.0]:
				M.cubo(peito, Vector3(0.042, 0.17, 0.014), Vector3(0.062 * s, 1.41, 0.14), camisa.darkened(0.3)).rotation.z = -0.3 * s
		"numero":
			var escrito := Color("1f8a4c")
			for t in [[-0.05, 1.3, 0.022, 0.13], [0.012, 1.3, 0.018, 0.13], [0.066, 1.3, 0.018, 0.13], [0.039, 1.356, 0.07, 0.018], [0.039, 1.244, 0.07, 0.018]]:
				M.cubo(peito, Vector3(t[2], t[3], 0.012), Vector3(-t[0], t[1], -0.145), escrito)
		"faixa":
			M.aro(cab, 0.093, 0.108, Vector3(0, 1.74, -0.01), Color("f4f4f4")).scale.z = 1.1
		"meiao":
			for par in [["shin.L", 1.0], ["shin.R", -1.0]]:
				M.tubo(pecas[par[0]], 0.064, 0.05, 0.27, Vector3(0.089 * par[1], 0.28, -0.022), Color("f2f2f2"))
				M.aro(pecas[par[0]], 0.052, 0.07, Vector3(0.089 * par[1], 0.4, -0.018), det)
		"joelheiras":
			for par in [["shin.L", 1.0], ["shin.R", -1.0]]:
				M.bola(pecas[par[0]], 0.064, Vector3(0.089 * par[1], 0.5, 0.042), escuro).scale = Vector3(1.0, 1.2, 0.68)
				M.aro(pecas[par[0]], 0.056, 0.076, Vector3(0.089 * par[1], 0.485, -0.012), Color("33353b"))
		"cotoveleiras":
			for par in [["forearm.L", 1.0], ["forearm.R", -1.0]]:
				M.bola(pecas[par[0]], 0.052, Vector3(0.47 * par[1], 1.44, -0.105), escuro)
		"bracadeiras":
			for par in [["forearm.L", 1.0], ["forearm.R", -1.0]]:
				M.tubo(pecas[par[0]], 0.044, 0.054, 0.17, Vector3(0.6 * par[1], 1.44, -0.068), escuro).rotation.z = PI / 2 * par[1]
				M.aro(pecas[par[0]], 0.04, 0.059, Vector3(0.54 * par[1], 1.44, -0.068), det).rotation.z = PI / 2
		"ombreiras", "ombreira_esq", "ombreiras_neon":
			for par in [["upper_arm.L", 1.0], ["upper_arm.R", -1.0]]:
				if nome == "ombreira_esq" and par[1] < 0:
					continue
				var no: Node3D = pecas[par[0]]
				M.bola(no, 0.096, Vector3(0.228 * par[1], 1.482, -0.062), det if nome == "ombreiras" else escuro).scale = Vector3(1.15, 0.66, 1.1)
				M.bola(no, 0.072, Vector3(0.29 * par[1], 1.465, -0.064), camisa.darkened(0.3) if nome != "ombreiras_neon" else det).scale = Vector3(1.0, 0.75, 1.15)
		"capa":
			for i in 5:
				M.cubo(peito, Vector3(0.3 + i * 0.045, 0.19, 0.016), Vector3(0, 1.4 - i * 0.175, -0.165 - i * 0.022), Color("a51f28")).rotation.x = 0.12
			M.aro(peito, 0.056, 0.09, Vector3(0, 1.505, -0.008), det)


static func parte(p: Node3D, nome: String) -> Node3D:
	return p.get_meta("j")[nome]


static func _tocar(p: Node3D, ap: AnimationPlayer, nome: String, ritmo: float, mistura := 0.18) -> void:
	if p.get_meta("anim") != nome:
		p.set_meta("anim", nome)
		ap.play(nome, mistura)
	ap.speed_scale = ritmo


# gira um osso (no espaço do modelo)
static func _girar(sk: Skeleton3D, osso: int, giro: Quaternion, peso := 1.0) -> void:
	var g := sk.get_bone_global_pose(osso).basis.get_rotation_quaternion()
	var pai := sk.get_bone_global_pose(sk.get_bone_parent(osso)).basis.get_rotation_quaternion()
	var novo := pai.inverse() * giro * g
	if peso < 1.0:
		novo = sk.get_bone_pose_rotation(osso).slerp(novo, peso)
	sk.set_bone_pose_rotation(osso, novo)


# faz o osso apontar para uma direção
static func _apontar(sk: Skeleton3D, osso: int, dir: Vector3, peso := 1.0) -> void:
	var y := sk.get_bone_global_pose(osso).basis.y.normalized()
	var d := dir.normalized()
	if y.dot(d) < -0.999:
		d = (d + Vector3(0.05, 0.02, 0.03)).normalized()
	_girar(sk, osso, Quaternion(y, d), peso)


# leva a mão até o alvo, dobrando o cotovelo para o lado de "polo"
static func _braco(j: Dictionary, lado: String, alvo: Vector3, polo: Vector3, peso := 1.0) -> void:
	var sk: Skeleton3D = j.sk
	var cima: int = j["DEF-upper_arm." + lado]
	var baixo: int = j["DEF-forearm." + lado]
	var s := sk.get_bone_global_pose(cima).origin
	var v := alvo - s
	var a := 0.274
	var b := 0.285
	var d := clampf(v.length(), 0.08, a + b - 0.005)
	var u := v.normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, a * a - x * x))
	var lat := polo - u * polo.dot(u)
	var cot := s + u * x + lat.normalized() * h
	_apontar(sk, cima, cot - s, peso)
	var c := sk.get_bone_global_pose(baixo).origin
	_apontar(sk, baixo, alvo - c, peso)


# e: {anda: Vector2 (lado, frente) em m/s, pose, arma: ""|"curta"|"longa", soco, recarga, cura, tempo,
#     alto (inclinação da mira), atira, mira, emote}
static func posar(p: Node3D, e: Dictionary, delta: float) -> void:
	var j: Dictionary = p.get_meta("j")
	var sk: Skeleton3D = j.sk
	var ap: AnimationPlayer = j.ap
	var r: Node3D = j.r
	var anda: Vector2 = e.get("anda", Vector2.ZERO)
	var vel := anda.length()
	var pose: String = e.get("pose", "pe")
	var arma: String = e.get("arma", "")
	var t: float = e.get("tempo", 0.0)
	var emote: String = e.get("emote", "")
	var soco: float = e.get("soco", 0.0)
	var no_ar: float = p.get_meta("chao")

	# quadril vira para onde anda, o tronco continua mirando
	var giro_q := 0.0
	var sentido := 1.0
	if vel > 0.4 and (pose == "pe" or pose == "agachado"):
		var ang := atan2(anda.x, anda.y)
		if absf(ang) > 1.9:
			ang = wrapf(ang + PI, -PI, PI)
			sentido = -1.0
		giro_q = -clampf(ang, -1.15, 1.15)

	var inclina := 0.0
	var deita := 0.0
	var altura := 0.0
	match pose:
		"morto":
			_tocar(p, ap, "Death01", 1.4, 0.1)
		"queda":
			_tocar(p, ap, "Idle", 0.4, 0.3)
			inclina = 1.35 + sin(t * 1.7) * 0.06
		"paraquedas":
			_tocar(p, ap, "Idle", 0.4, 0.3)
			inclina = 0.08 + sin(t * 1.3) * 0.05
		"ar":
			_tocar(p, ap, "Jump", 1.0, 0.12)
			p.set_meta("chao", 0.3)
		"deitado":
			# parado a troca é na hora: com ritmo zero a mistura nunca termina e ele ficava agachado
			_tocar(p, ap, "Swim_Fwd", vel * 0.8 if vel > 0.1 else 0.0, 0.3 if vel > 0.1 else 0.0)
			altura = -0.78
			deita = 1.0
		"agachado":
			if vel > 0.3:
				_tocar(p, ap, "Crouch_Fwd", sentido * clampf(vel / 1.7, 0.6, 1.8), 0.2)
			else:
				_tocar(p, ap, "Crouch_Idle", 1.0, 0.25)
		_:
			if emote != "":
				_tocar(p, ap, emote, 1.0, 0.25)
			elif vel > 5.3:
				_tocar(p, ap, "Sprint", sentido * vel / 6.4, 0.2)
			elif vel > 2.4:
				_tocar(p, ap, "Jog_Fwd", sentido * vel / 4.2, 0.2)
			elif vel > 0.3:
				_tocar(p, ap, "Walk", sentido * clampf(vel / 1.6, 0.6, 1.6), 0.2)
			elif no_ar > 0.0 and p.get_meta("anim") in ["Jump", "Jump_Land"]:
				_tocar(p, ap, "Jump_Land", 1.8, 0.1)
			else:
				_tocar(p, ap, "Idle", 1.0, 0.25)
	if pose != "ar":
		p.set_meta("chao", maxf(0.0, no_ar - delta))

	var k := 1.0 - exp(-delta * 10.0)
	var rx := lerp_angle(r.rotation.x, inclina, k)
	var ry := lerp_angle(r.rotation.y, PI + giro_q, k)
	var base := Basis.from_euler(Vector3(rx, ry, 0))
	var pivo := Vector3(0, 0.95, 0)
	var y := lerpf(float(p.get_meta("solto")), altura, k)
	p.set_meta("solto", y)
	r.transform = Transform3D(base, pivo - base * pivo + Vector3(0, y, 0))

	sk.reset_bone_poses()
	ap.advance(delta)

	if pose == "morto":
		return
	if giro_q != 0.0:
		for osso in ["DEF-spine.001", "DEF-spine.002"]:
			_girar(sk, j[osso], Quaternion(Vector3.UP, -giro_q * 0.5))
	if pose == "queda":
		for s in [["L", 1.0], ["R", -1.0]]:
			var lado: float = s[1]
			var treme := sin(t * 12.0 + lado * 2.0) * 0.08
			_apontar(sk, j["DEF-upper_arm." + s[0]], Vector3(0.85 * lado, 0.25 + treme, -0.2))
			_apontar(sk, j["DEF-forearm." + s[0]], Vector3(0.35 * lado, 0.95, 0.1 + treme))
			_apontar(sk, j["DEF-thigh." + s[0]], Vector3(0.3 * lado, -1.0, -0.12 - treme))
			_apontar(sk, j["DEF-shin." + s[0]], Vector3(0.15 * lado, -0.55, -0.8 + treme))
		_girar(sk, j["DEF-neck"], Quaternion(Vector3.RIGHT, -0.7))
		return
	if pose == "paraquedas":
		for s in [["L", 1.0], ["R", -1.0]]:
			var lado: float = s[1]
			var balanco := sin(t * 1.8 + lado) * 0.14
			_apontar(sk, j["DEF-upper_arm." + s[0]], Vector3(0.6 * lado, 0.75, 0.1))
			_apontar(sk, j["DEF-forearm." + s[0]], Vector3(-0.1 * lado, 1.0, 0.15))
			_apontar(sk, j["DEF-thigh." + s[0]], Vector3(0.12 * lado, -1.0, 0.22 + balanco))
			_apontar(sk, j["DEF-shin." + s[0]], Vector3(0.06 * lado, -1.0, -0.12 + balanco))
		return

	var alto: float = clampf(e.get("alto", 0.0), -0.9, 0.7)
	var recarga: bool = e.get("recarga", false)
	var cura: bool = e.get("cura", false)
	var mao: Node3D = j.suporte
	if arma != "" and emote == "":
		var longa := arma == "longa"
		var solta: bool = vel > 5.3 and not e.get("atira", false) and not recarga
		if longa and not solta:
			_girar(sk, j["DEF-spine.002"], Quaternion(Vector3.UP, -0.55))
			_girar(sk, j["DEF-neck"], Quaternion(Vector3.UP, 0.4))
			_girar(sk, j["DEF-head"], Quaternion(Vector3.BACK, 0.1))
		var ombro := sk.get_bone_global_pose(j["DEF-upper_arm.R"]).origin
		var outro := sk.get_bone_global_pose(j["DEF-upper_arm.L"]).origin
		var mira := Basis(Vector3.RIGHT, -alto)
		# arma longa apoiada no ombro direito; pistola à frente do rosto
		var onde := ombro + Vector3(-0.09, 0, 0) + mira * Vector3(0, -0.075, 0.34)
		if not longa:
			onde = (ombro + outro) / 2.0 + Vector3(-0.04, 0, 0) + mira * Vector3(0, -0.035, 0.44)
		if deita > 0.0:
			onde += Vector3(0, 0.05, 0.03)
		var aponta := mira
		# sem atirar nem mirar: arma na altura da cintura, atravessada, bem à vista
		if longa and not e.get("mira", false) and not e.get("atira", false) and not recarga and deita == 0.0:
			onde = ombro + Vector3(-0.1, -0.23, 0.3)
			aponta = Basis(Vector3.UP, -0.34) * Basis(Vector3.RIGHT, -alto * 0.5 - 0.16)
		if solta:
			onde = (ombro + outro) / 2.0 + Vector3(-0.1, -0.26, 0.2)
			aponta = Basis(Vector3.UP, 0.85) * Basis(Vector3.RIGHT, 0.5)
		if e.get("atira", false):
			onde -= aponta * Vector3(0, 0, 0.02 * absf(sin(t * 45.0)))
		if recarga:
			aponta = aponta * Basis(Vector3.BACK, -0.7) * Basis(Vector3.RIGHT, -0.25)
		mao.transform = Transform3D(aponta * Basis.from_scale(Vector3.ONE * 0.92), onde)
		# a arma do modelo olha para -Z e aqui é girada para +Z: punho em -z, apoio em +z
		var direita: Vector3 = onde + aponta * Vector3(-0.035, -0.07, -0.15)
		var esquerda: Vector3 = onde + aponta * (Vector3(0.05, -0.075, 0.2) if longa else Vector3(0.045, -0.11, -0.13))
		if recarga:
			esquerda = onde + aponta * Vector3(0.05, -0.2 - 0.14 * absf(sin(t * 7.0)), 0.04)
		_braco(j, "R", direita, Vector3(-0.8, -0.7, -0.2))
		_braco(j, "L", esquerda, Vector3(0.6, -1.0, -0.1))
		_apontar(sk, j["DEF-hand.R"], aponta * Vector3(0.18, 0.12, 1.0))
		_apontar(sk, j["DEF-hand.L"], aponta * Vector3(-0.55, 0.15, 0.8))
	else:
		mao.transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, 0.2))
	if soco > 0.0:
		var forca := sin(clampf(soco / 0.35, 0.0, 1.0) * PI)
		var direito: bool = e.get("soco_lado", 1) > 0
		_girar(sk, j["DEF-spine.002"], Quaternion(Vector3.UP, forca * (0.5 if direito else -0.5)))
		_braco(j, "R" if direito else "L", Vector3(-0.05 if direito else 0.05, 1.45, 0.15 + 0.55 * forca),
			Vector3(-1.0 if direito else 1.0, -0.6, -0.3))
	if cura:
		var bate := sin(t * 8.0) * 0.04
		_braco(j, "R", Vector3(-0.04, 1.1 + bate, 0.32) + Vector3(0, y, 0), Vector3(-1, -0.4, -0.3))
		_braco(j, "L", Vector3(0.06, 1.14 - bate, 0.3) + Vector3(0, y, 0), Vector3(1, -0.4, -0.3))
	if pose == "agachado" or pose == "deitado":
		_fora_do_chao(r, sk)


# sobe o boneco o que precisar para nada ficar enterrado
static func _fora_do_chao(r: Node3D, sk: Skeleton3D) -> void:
	var rel := Transform3D.IDENTITY
	var n: Node3D = sk
	while n != r:
		rel = n.transform * rel
		n = n.get_parent()
	var falta := 0.0
	for par in [["foot.L", 0.09], ["foot.R", 0.09], ["toe.L", 0.04], ["toe.R", 0.04], ["shin.L", 0.09], ["shin.R", 0.09],
			["hips", 0.15], ["spine.002", 0.17], ["hand.L", 0.05], ["hand.R", 0.05], ["head", 0.12]]:
		var b := sk.find_bone("DEF-" + par[0])
		if b >= 0:
			var y: float = (r.transform * (rel * sk.get_bone_global_pose(b).origin)).y
			falta = maxf(falta, float(par[1]) - y)
	r.position.y += falta
