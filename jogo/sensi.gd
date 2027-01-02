# sensibilidade de 0 a 200 e força do auxílio de mira (autoload)
extends Node

# os valores padrão são calibrados para este jogo: Geral 100 = velocidade normal
const ITENS := [["geral", "Geral", 100], ["ponto", "Ponto vermelho", 90],
	["x2", "Mira 2x", 80], ["x4", "Mira 4x", 65]]
# qual valor cada arma usa na mira
const MIRAS := {"smg": "ponto", "rifle": "x2", "sniper": "x4"}
const AUXILIO := ["DESLIGADO", "NORMAL", "FORTE"]

var tela: CanvasLayer


func _ready() -> void:
	process_priority = 220


func _valores(jogo) -> Dictionary:
	if not jogo.perfil.has("ff"):
		jogo.perfil["ff"] = {"geral": clampf(float(jogo.perfil.sens) * 100.0, 0.0, 200.0)}
	var v: Dictionary = jogo.perfil.ff
	for i in ITENS:
		if not v.has(i[0]):
			v[i[0]] = i[2]
	return v


func _process(_delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	var v := _valores(jogo)
	var qual := "ponto"
	if jogo.eu and jogo.eu.atual >= 0:
		qual = MIRAS.get(jogo.eu.armas[jogo.eu.atual], "ponto")
	jogo.perfil.sens = maxf(0.05, float(v.geral) / 100.0)
	jogo.perfil.sens_mira = maxf(0.05, float(v[qual]) / 100.0 * 0.75)
	_trocar_nas_configuracoes(jogo)


# esconde as duas barras antigas e põe um botão só
func _trocar_nas_configuracoes(jogo) -> void:
	for c in jogo.hud.tela.get_children():
		if not (c is PanelContainer and c.get_child_count() > 0):
			continue
		var col: Node = c.get_child(0)
		if col.get_child_count() == 0 or not col.get_child(0) is Label or col.get_child(0).text != "CONFIGURAÇÕES":
			continue
		if col.has_node("Sensi"):
			return
		var filhos := col.get_children()
		for i in filhos.size():
			var f: Node = filhos[i]
			if f is Button:
				continue
			var rotulos: Array = f.find_children("*", "Label", true, false)
			rotulos.append(f)
			for r in rotulos:
				if r is Label and r.text.begins_with("Sensibilidade"):
					f.hide()
					if r == f and i + 1 < filhos.size() and filhos[i + 1] is Range:
						filhos[i + 1].hide()
		var b: Button = jogo.hud.botao(col, "SENSIBILIDADE", Color("b8620f"), _abrir.bind(jogo), Vector2(560, 52), 21)
		b.name = "Sensi"
		col.move_child(b, 1)


func _texto(pai: Node, t: String, largura: float) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(largura, 0)
	l.add_theme_font_size_override("font_size", 21)
	pai.add_child(l)
	return l


func _botao(pai: Node, t: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(285, 52)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(acao)
	pai.add_child(b)


func _fechar() -> void:
	if is_instance_valid(tela):
		tela.queue_free()
	tela = null


func _abrir(jogo) -> void:
	_fechar()
	tela = CanvasLayer.new()
	tela.layer = 60
	add_child(tela)
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.7)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tela.add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.add_child(centro)
	var painel := PanelContainer.new()
	centro.add_child(painel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	painel.add_child(col)
	_texto(col, "SENSIBILIDADE", 580).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var v := _valores(jogo)
	for item in ITENS:
		var linha := HBoxContainer.new()
		col.add_child(linha)
		_texto(linha, item[1], 180)
		var barra := HSlider.new()
		barra.max_value = 200
		barra.step = 1
		barra.value = float(v[item[0]])
		barra.custom_minimum_size = Vector2(330, 40)
		linha.add_child(barra)
		var numero := _texto(linha, str(int(barra.value)), 60)
		numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var chave: String = item[0]
		barra.value_changed.connect(func(x: float):
			v[chave] = x
			numero.text = str(int(x)))
	# auxílio de mira: desligado, normal ou forte
	var aux := HBoxContainer.new()
	col.add_child(aux)
	_texto(aux, "Auxílio de mira", 180)
	var grupo := ButtonGroup.new()
	var atual := clampi(int(jogo.perfil.get("auxilio", 2)), 0, 2)
	for n in 3:
		var nivel := n
		var bt := Button.new()
		bt.text = AUXILIO[n]
		bt.toggle_mode = true
		bt.button_group = grupo
		bt.button_pressed = n == atual
		bt.custom_minimum_size = Vector2(110, 44)
		bt.add_theme_font_size_override("font_size", 17)
		bt.pressed.connect(func():
			jogo.perfil["auxilio"] = nivel)
		aux.add_child(bt)
	_texto(aux, "", 60)
	var fim := HBoxContainer.new()
	col.add_child(fim)
	_botao(fim, "PADRÃO DO JOGO", func():
		for i in ITENS:
			v[i[0]] = i[2]
		jogo.perfil["auxilio"] = 2
		_abrir(jogo))
	_botao(fim, "SALVAR E VOLTAR", func():
		jogo.salvar_perfil()
		_fechar())
