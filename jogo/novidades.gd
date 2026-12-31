# Personagem novo do jogador e bloqueio de versão antiga (autoload)
extends Node

const Versao = preload("res://versao.gd")
const DADOS := "res://personagem.txt"
const EXIGIDA := "user://versao_exigida.txt"

var _malha: ArrayMesh
var _material: StandardMaterial3D


func _ready() -> void:
	_malha = _carregar()
	if Versao.CODIGO > 0 and FileAccess.get_file_as_string(EXIGIDA).to_int() > Versao.CODIGO:
		_bloquear()


func _process(_delta: float) -> void:
	var jogo := get_tree().current_scene
	if _malha == null or jogo == null:
		return
	var lobby = jogo.get("boneco_lobby")
	if is_instance_valid(lobby):
		_vestir(lobby)
	var eu = jogo.get("eu")
	if is_instance_valid(eu) and is_instance_valid(eu.no):
		_vestir(eu.no)


func _vestir(p: Node3D) -> void:
	if p.has_meta("novo") or not p.has_meta("j"):
		return
	p.set_meta("novo", true)
	var j: Dictionary = p.get_meta("j")
	j.mi.mesh = _malha
	j.mi.material_override = _material
	# esconde rosto, cabelo e roupas do boneco antigo (vêm antes da segunda peça da cabeça)
	var cabecas := 0
	for n in j.sk.get_children():
		if n is BoneAttachment3D:
			if n.bone_name == "DEF-head":
				cabecas += 1
			if cabecas >= 2:
				break
			n.visible = false


func _carregar() -> ArrayMesh:
	var bruto := Marshalls.base64_to_raw(FileAccess.get_file_as_string(DADOS).strip_edges())
	if bruto.size() < 8:
		return null
	var nv := bruto.decode_u32(0)
	var nt := bruto.decode_u32(4)
	if bruto.size() != 8 + nv * 17 + nt * 6:
		push_warning("personagem.txt incompleto")
		return null
	var pos := PackedVector3Array()
	var cores := PackedColorArray()
	var ossos := PackedInt32Array()
	var pesos := PackedFloat32Array()
	var indices := PackedInt32Array()
	var c := 8 + nv * 6
	var b := c + nv * 3
	var w := b + nv * 4
	var t := w + nv * 4
	for i in nv:
		var o := 8 + i * 6
		pos.append(Vector3(bruto.decode_s16(o), bruto.decode_s16(o + 2), bruto.decode_s16(o + 4)) / 8000.0)
		cores.append(Color8(bruto[c + i * 3], bruto[c + i * 3 + 1], bruto[c + i * 3 + 2]))
		for k in 4:
			ossos.append(bruto[b + i * 4 + k])
			pesos.append(bruto[w + i * 4 + k] / 255.0)
	# o Godot usa a ordem dos triângulos ao contrário
	for i in nt:
		for k in [0, 2, 1]:
			indices.append(bruto.decode_u16(t + i * 6 + k * 2))
	var normais := PackedVector3Array()
	normais.resize(nv)
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var q := indices[i + 1]
		var r := indices[i + 2]
		var n := (pos[r] - pos[a]).cross(pos[q] - pos[a])
		normais[a] += n
		normais[q] += n
		normais[r] += n
	# soma por posição: vértices repetidos deixavam o rosto e o corpo cheios de facetas
	var soma := {}
	for i in nv:
		var k := Vector3i((pos[i] * 2000.0).round())
		soma[k] = soma.get(k, Vector3.ZERO) + normais[i]
	for i in nv:
		normais[i] = (soma[Vector3i((pos[i] * 2000.0).round())] as Vector3).normalized()
	var dados := []
	dados.resize(Mesh.ARRAY_MAX)
	dados[Mesh.ARRAY_VERTEX] = pos
	dados[Mesh.ARRAY_NORMAL] = normais
	dados[Mesh.ARRAY_COLOR] = cores
	dados[Mesh.ARRAY_BONES] = ossos
	dados[Mesh.ARRAY_WEIGHTS] = pesos
	dados[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.85
	return malha


# já se sabe que há versão nova: sem ela não joga, nem sem internet
func _bloquear() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 100
	add_child(camada)
	var fundo := ColorRect.new()
	fundo.color = Color(0.04, 0.06, 0.1)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camada.add_child(fundo)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	fundo.add_child(col)
	var texto := Label.new()
	texto.text = "ATUALIZAÇÃO OBRIGATÓRIA\nConecte à internet e abra o jogo de novo."
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.add_theme_font_size_override("font_size", 30)
	col.add_child(texto)
	var sair := Button.new()
	sair.text = "SAIR"
	sair.custom_minimum_size = Vector2(250, 70)
	sair.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sair.pressed.connect(get_tree().quit)
	col.add_child(sair)
	# com internet, o aviso normal (que baixa a versão nova) assume
	var req := HTTPRequest.new()
	req.timeout = 10.0
	add_child(req)
	req.request_completed.connect(func(res, codigo, _h, _c):
		if res == HTTPRequest.RESULT_SUCCESS and codigo == 200:
			camada.queue_free())
	req.request("https://github.com/antonio88163/jogo/releases/latest/download/version.json")
