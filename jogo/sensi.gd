# sensibilidade no estilo Free Fire, de 0 a 200 (autoload)
extends Node

const ITENS := [["geral", "Geral", 100], ["ponto", "Ponto vermelho (SMG)", 90],
	["x2", "Mira 2x (Fuzil)", 80], ["awm", "Mira AWM (Gavião)", 50]]

var tela: CanvasLayer


func _ready() -> void:
	process_priority = 220


func _valores(jogo) -> Dictionary:
	if not jogo.perfil.has("ff"):
		var d := {}
		for i in ITENS:
			d[i[0]] = i[2]
		d["geral"] = clampf(float(jogo.perfil.sens) * 100.0, 0.0, 200.0)
		jogo.perfil["ff"] = d
	return jogo.perfil.ff


func _process(_delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	var v := _valores(jogo)
	# cada mira usa o seu valor
	var qual := "ponto"
	if jogo.eu and jogo.eu.atual >= 0:
		var arma: String = jogo.eu.armas[jogo.eu.atual]
		qual = "awm" if arma == "sniper" else ("x2" if arma == "rifle" else "ponto")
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


func _abrir(jogo) -> void:
	if is_instance_valid(tela):
		return
	tela = CanvasLayer.new()
	tela.layer = 60
	add_child(tela)
	var fundo := ColorRect.new()
	fundo.color = Color(0.04, 0.08, 0.14, 0.98)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.add_child(fundo)
	var col := VBoxContainer.new()
	fundo.add_child(col)
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.offset_left = -400
	col.offset_right = 400
	col.offset_top = 40
	col.add_theme_constant_override("separation", 34)
	var titulo := Label.new()
	titulo.text = "SENSIBILIDADE"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 36)
	col.add_child(titulo)
	var v := _valores(jogo)
	for item in ITENS:
		var linha := HBoxContainer.new()
		col.add_child(linha)
		var nome := Label.new()
		nome.text = item[1]
		nome.custom_minimum_size = Vector2(320, 0)
		nome.add_theme_font_size_override("font_size", 24)
		linha.add_child(nome)
		var barra := HSlider.new()
		barra.max_value = 200
		barra.step = 1
		barra.value = float(v[item[0]])
		barra.custom_minimum_size = Vector2(380, 44)
		linha.add_child(barra)
		var numero := Label.new()
		numero.text = str(int(barra.value))
		numero.custom_minimum_size = Vector2(80, 0)
		numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		numero.add_theme_font_size_override("font_size", 24)
		linha.add_child(numero)
		var chave: String = item[0]
		barra.value_changed.connect(func(x: float):
			v[chave] = x
			numero.text = str(int(x)))
	var voltar := Button.new()
	voltar.text = "SALVAR E VOLTAR"
	voltar.custom_minimum_size = Vector2(800, 64)
	voltar.add_theme_font_size_override("font_size", 24)
	voltar.pressed.connect(func():
		jogo.salvar_perfil()
		tela.queue_free()
		tela = null)
	col.add_child(voltar)
