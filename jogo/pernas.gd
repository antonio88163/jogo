# Pernas retas com o boneco parado em pé (autoload)
extends Node

const B = preload("res://boneco.gd")


func _ready() -> void:
	# roda depois do jogo ter animado os bonecos
	process_priority = 100


func _process(delta: float) -> void:
	var jogo := get_tree().current_scene
	if jogo == null:
		return
	var lobby = jogo.get("boneco_lobby")
	if is_instance_valid(lobby):
		_alinhar(lobby, delta)
	var lutadores = jogo.get("lutadores")
	if lutadores is Array:
		for l in lutadores:
			if is_instance_valid(l.no):
				_alinhar(l.no, delta)


func _alinhar(p: Node3D, delta: float) -> void:
	if not p.has_meta("j"):
		return
	var j: Dictionary = p.get_meta("j")
	var sk: Skeleton3D = j.sk
	# só o "Idle" normal: queda e paraquedas tocam o Idle mais devagar e têm pose própria
	var parado: bool = p.get_meta("anim") == "Idle" and is_equal_approx(j.ap.speed_scale, 1.0)
	if not parado:
		p.set_meta("reto", 0.0)
		return
	# entra aos poucos, para não dar tranco ao parar
	var peso := minf(1.0, float(p.get_meta("reto", 0.0)) + delta * 6.0)
	p.set_meta("reto", peso)
	for s in [["L", 1.0], ["R", -1.0]]:
		var pe := sk.find_bone("DEF-foot." + s[0])
		var antes := sk.get_bone_global_pose(pe).basis.get_rotation_quaternion()
		B._apontar(sk, j["DEF-thigh." + s[0]], Vector3(0.05 * s[1], -1.0, 0.0), peso)
		B._apontar(sk, j["DEF-shin." + s[0]], Vector3(0.03 * s[1], -1.0, 0.0), peso)
		# o pé continua plantado como na animação
		var agora := sk.get_bone_global_pose(pe).basis.get_rotation_quaternion()
		B._girar(sk, pe, antes * agora.inverse())
	B._fora_do_chao(j.r, sk)
