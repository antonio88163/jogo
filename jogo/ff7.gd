# mira menos forte, salto liberado no 8, lobby enxuto, chão e água
extends "res://ff6.gd"

const LIBERA := 8.0            # o salto libera quando a contagem chega aqui
const NO_LOBBY := 10           # quantos aparecem na área de espera (os outros entram na partida)
# até que distância a mira ajuda, por arma (pistola não ajuda)
const PUXA := {"pistola": 0.0, "smg": 20.0, "rifle": 35.0, "escopeta": 28.0, "sniper": 25.0}
const PUXA_LUNETA := 60.0

var _botao_pronto := false
var _onda := 0.0


func _resta() -> float:
	return ESPERA_AVIAO - aviao_t * VOO


func saltar(l: Lutador) -> void:
	if l == eu and l.estado == "aviao" and foto == "" and _resta() > LIBERA:
		return
	super.saltar(l)


func _alcance_da_ajuda() -> float:
	if eu == null or eu.atual < 0:
		return 0.0
	var arma: String = eu.armas[eu.atual]
	return PUXA_LUNETA if arma == "sniper" and mirando else float(PUXA[arma])


# vermelha só com o centro da tela quase no corpo e dentro do alcance da arma
func _sob_a_mira() -> Lutador:
	var maximo := _alcance_da_ajuda()
	if maximo <= 0.0:
		return null
	var meio: Vector2 = get_viewport().get_visible_rect().size / 2
	for o in lutadores:
		if o == eu or not o.vivo or o.estado != "chao" or eu.pos.distance_to(o.pos) > maximo:
			continue
		var topo: Vector3 = o.pos + Vector3(0, _altura_corpo(o), 0)
		if camera.is_position_behind(topo):
			continue
		var a := camera.unproject_position(topo)
		var b := camera.unproject_position(o.pos)
		var lado := maxf(absf(b.y - a.y) * 0.28, 20.0)
		if absf(meio.x - (a.x + b.x) / 2) > lado or meio.y < a.y - 14.0 or meio.y > b.y + 8.0:
			continue
		var v: Vector3 = o.pos + Vector3(0, _altura_corpo(o) * 0.7, 0) - camera.global_position
		var d := v.length()
		if ilha.alcance(camera.global_position, v / d, d) >= d - 0.6:
			return o
	return null


# solta o alvo se ele saiu do alcance ou o dedo levou a mira para longe
func _alvo_da_mira(de: Vector3, dir: Vector3) -> Lutador:
	var o := super._alvo_da_mira(de, dir)
	if o == null or eu.pos.distance_to(o.pos) > _alcance_da_ajuda():
		return null
	var v: Vector3 = o.pos + Vector3(0, _altura_corpo(o) * 0.7, 0) - camera.global_position
	if v.angle_to(-camera.global_basis.z) > 0.3:
		capa_t = 0.0
		return null
	return o


# puxa mais devagar, sem pregar na hora
func _puxar_mira(de: Vector3, o: Lutador, delta: float) -> Vector3:
	var k: float = clampf(hud.puxada / 45.0, 0.0, 1.0)
	var ponto: Vector3 = o.pos + Vector3(0, _altura_corpo(o) * lerpf(0.66, 0.92, k), 0)
	var v: Vector3 = ponto - camera.global_position
	var f: float = 1.0 - exp(-delta * 8.0)
	cam_giro = lerp_angle(cam_giro, atan2(-v.x, -v.z), f)
	cam_alto = lerpf(cam_alto, atan2(v.y, Vector2(v.x, v.z).length()), f)
	eu.giro = cam_giro
	return (-camera.global_basis.z).slerp((ponto - de).normalized(), 0.7)


func _animar(l: Lutador, delta: float) -> void:
	if _ilha_real and lutadores.find(l) >= NO_LOBBY:
		l.no.visible = false
		return
	super._animar(l, delta)
	if not l.vivo or l.estado != "chao":
		return
	if not _ilha_real and ilha.na_rua(l.pos):
		l.no.position.y += 0.13    # o asfalto fica acima do terreno
	# deitado acompanha a inclinação do morro
	if l.deitado:
		var f := Basis(Vector3.UP, l.giro) * Vector3(0, 0, -0.8)
		var frente: float = maxf(ilha.altura(l.pos.x + f.x, l.pos.z + f.z), -0.5)
		var atras: float = maxf(ilha.altura(l.pos.x - f.x, l.pos.z - f.z), -0.5)
		l.no.rotation.x = clampf(atan2(frente - atras, 1.6), -0.7, 0.7)
		l.no.set_meta("tombado", true)
	elif l.no.get_meta("tombado", false):
		l.no.rotation.x = 0.0
		l.no.set_meta("tombado", false)


# argolas na água em volta de quem anda nela
func _agua_mexe(delta: float) -> void:
	_onda -= delta
	if _onda > 0.0 or _ilha_real or ilha.altura(eu.pos.x, eu.pos.z) > 0.25 or eu.pos.y > 0.35:
		return
	var andando: bool = hud.direcao.length() > 0.2
	_onda = 0.28 if andando else 0.9
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.34
	t.outer_radius = 0.42
	t.rings = 24
	t.ring_segments = 3
	m.mesh = t
	var cor := StandardMaterial3D.new()
	cor.albedo_color = Color(0.85, 0.96, 1.0, 0.75)
	cor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = cor
	add_child(m)
	m.position = Vector3(eu.pos.x, 0.33, eu.pos.z)
	m.scale = Vector3(1, 0.2, 1)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3(2.6, 0.2, 2.6), 0.8)
	tw.tween_property(cor, "albedo_color:a", 0.0, 0.8)
	tw.chain().tween_callback(m.queue_free)
	if andando:
		for i in 4:
			var g := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.05
			s.height = 0.1
			s.radial_segments = 5
			s.rings = 3
			g.mesh = s
			g.material_override = M.mat(Color("dff4ff"), true)
			add_child(g)
			var de := Vector3(eu.pos.x + randf_range(-0.3, 0.3), 0.35, eu.pos.z + randf_range(-0.3, 0.3))
			g.position = de
			var pulo := create_tween()
			pulo.tween_property(g, "position:y", 0.35 + randf_range(0.25, 0.6), 0.18).set_ease(Tween.EASE_OUT)
			pulo.tween_property(g, "position:y", 0.3, 0.2).set_ease(Tween.EASE_IN)
			pulo.tween_callback(g.queue_free)


# botão redondo com o boneco pulando
func _desenhar_salto() -> void:
	var c: Control = hud.saltar_b
	var m := c.size / 2
	var r := c.size.x / 2
	var resta := maxf(0.0, _resta())
	var livre := resta <= LIBERA
	var pulso := 1.0 + (sin(tempo * 7.0) * 0.04 if livre else 0.0)
	c.draw_circle(m, r * pulso, Color(0.93, 0.52, 0.08, 0.95) if livre else Color(0.12, 0.14, 0.18, 0.85))
	c.draw_arc(m, r * pulso, 0, TAU, 64, Color(1, 1, 1, 0.9 if livre else 0.3), 4.0, true)
	var parte := resta / LIBERA if livre else (resta - LIBERA) / (ESPERA_AVIAO - LIBERA)
	c.draw_arc(m, r + 9.0, -PI / 2, -PI / 2 + TAU * clampf(parte, 0.0, 1.0), 64, Color("ffd23f"), 6.0, true)
	var f := ThemeDB.fallback_font
	if not livre:
		c.draw_string(f, m + Vector2(-r, 14), str(ceili(resta)), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 52, Color.WHITE)
		c.draw_string(f, m + Vector2(-r, 46), "libera no 8", HORIZONTAL_ALIGNMENT_CENTER, r * 2, 17, Color(1, 1, 1, 0.6))
		return
	var p := func(x: float, y: float) -> Vector2: return m + Vector2(x, y - 0.1) * r
	c.draw_circle(p.call(0.0, -0.3), r * 0.13, Color.WHITE)
	for linha in [[[-0.55, -0.48], [-0.3, -0.12], [0.0, -0.1], [0.3, -0.12], [0.55, -0.48]], [[0.0, -0.14], [0.0, 0.18]],
			[[-0.42, 0.52], [-0.34, 0.26], [0.0, 0.16], [0.34, 0.26], [0.42, 0.52]]]:
		var pontos := PackedVector2Array()
		for q in linha:
			pontos.append(p.call(q[0], q[1]))
		c.draw_polyline(pontos, Color.WHITE, r * 0.12, true)
	for x in [-0.68, 0.68]:
		c.draw_line(p.call(x, 0.34), p.call(x, -0.1), Color(1, 1, 1, 0.6), 3.0, true)
	c.draw_string(f, m + Vector2(-r, r * 0.76), "SALTAR %d" % ceili(resta), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 18, Color.WHITE)


func _process(delta: float) -> void:
	super._process(delta)
	if hud == null or hud.saltar_b == null:
		return
	if not _botao_pronto:
		_botao_pronto = true
		var b: Button = hud.saltar_b
		for e in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
		b.custom_minimum_size = Vector2(150, 150)
		b.size = Vector2(150, 150)
		hud._em(b, Vector2(1, 1), Vector2(-250, -240))
		b.draw.connect(_desenhar_salto)
	hud.saltar_b.text = ""
	hud.saltar_b.queue_redraw()
	if rodando and eu != null and eu.vivo and eu.estado == "chao":
		_agua_mexe(delta)
