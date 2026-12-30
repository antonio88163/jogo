# avião balançando, prancha na queda e botão do paraquedas
extends Node

const M = preload("res://modelos.gd")

var prancha: Node3D
var botao: Button
var t := 0.0


func _ready() -> void:
	var c = CanvasLayer.new()
	c.layer = 20
	add_child(c)
	botao = Button.new()
	botao.text = "ABRIR PARAQUEDAS"
	botao.focus_mode = Control.FOCUS_NONE
	botao.add_theme_font_size_override("font_size", 30)
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.93, 0.56, 0.12, 0.92)
	s.set_corner_radius_all(24)
	for n in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(n, s)
	c.add_child(botao)
	botao.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	botao.offset_left = -200
	botao.offset_right = 200
	botao.offset_top = -230
	botao.offset_bottom = -130
	botao.visible = false
	botao.pressed.connect(_abrir)


# funciona mesmo com outro dedo no controle de andar
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed and botao.visible and botao.get_global_rect().has_point(e.position):
		_abrir()


func _abrir() -> void:
	var j = get_tree().current_scene
	if j == null or j.eu == null or j.eu.estado != "queda":
		return
	var eu = j.eu
	eu.estado = "paraquedas"
	eu.paraq = M.paraquedas()
	eu.no.add_child(eu.paraq)
	eu.paraq.scale = Vector3(0.1, 0.4, 0.1)
	j.create_tween().tween_property(eu.paraq, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	botao.visible = false


func _process(delta: float) -> void:
	t += delta
	var j = get_tree().current_scene
	if j == null:
		return
	if is_instance_valid(j.aviao):
		j.aviao.rotation.z = sin(t * 1.7) * 0.14
	var eu = j.eu
	var caindo: bool = j.rodando and eu != null and eu.estado == "queda"
	if caindo and not is_instance_valid(prancha):
		prancha = Node3D.new()
		M.cubo(prancha, Vector3(0.6, 0.08, 1.7), Vector3(0, -0.08, 0), Color("20252e"))
		M.cubo(prancha, Vector3(0.16, 0.1, 1.72), Vector3(0, -0.08, 0), Color("e8902a"), true)
		eu.no.add_child(prancha)
	elif not caindo and is_instance_valid(prancha):
		prancha.queue_free()
		prancha = null
	botao.visible = caindo and eu.pos.y - maxf(j.ilha.altura(eu.pos.x, eu.pos.z), 0.0) < 85.0
	if j.rodando and eu != null and eu.estado == "paraquedas" and is_instance_valid(eu.paraq):
		eu.paraq.rotation.z = sin(t * 2.2) * 0.12
		eu.paraq.rotation.x = sin(t * 1.5) * 0.06
