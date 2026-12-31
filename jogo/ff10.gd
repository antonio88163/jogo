# corpo sem frestas, corrida leve e costas retas
extends "res://ff9.gd"


func _ready() -> void:
	_fechar_frestas()
	super._ready()


# a folga da roupa usa a normal média de cada ponto, para a malha não abrir
func _fechar_frestas() -> void:
	B._preparar()
	var n: Node = load(B.MODELO).instantiate()
	var origem: Mesh = n.find_children("*", "MeshInstance3D", true, false)[0].mesh
	var soma := {}
	for s in origem.get_surface_count():
		var a := origem.surface_get_arrays(s)
		for v in a[Mesh.ARRAY_VERTEX].size():
			var ch: Vector3i = Vector3i((a[Mesh.ARRAY_VERTEX][v] * 1000.0).round())
			soma[ch] = soma.get(ch, Vector3.ZERO) + a[Mesh.ARRAY_NORMAL][v]
	var imp := ImporterMesh.new()
	for s in origem.get_surface_count():
		var a := origem.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pos := PackedVector3Array()
		var nor := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		for v in vs.size():
			var liso: Vector3 = soma[Vector3i((vs[v] * 1000.0).round())].normalized()
			var folga: float = [0.0, 0.016, 0.018, 0.02, 0.012, 0.004, 0.012, 0.018][B._regiao(vs[v])]
			pos.append(vs[v] + liso * folga)
			nor.append(liso)
			uv.append(Vector2(vs[v].x, vs[v].y))
			uv2.append(Vector2(vs[v].z, 0))
		a[Mesh.ARRAY_VERTEX] = pos
		a[Mesh.ARRAY_NORMAL] = nor
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_TANGENT] = null
		imp.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	imp.generate_lods(60.0, 25.0, [])
	B._malha = imp.get_mesh()
	n.free()


# troca o pique pesado pelo trote, no mesmo ritmo
func _novo_lutador(i: int, nomes: Array) -> Lutador:
	var l := super._novo_lutador(i, nomes)
	var ap: AnimationPlayer = l.no.get_meta("j").ap
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib and lib.has_animation("Jog_Fwd") and not lib.has_meta("leve"):
		lib.set_meta("leve", true)
		var corre: Animation = lib.get_animation("Jog_Fwd").duplicate(true)
		for t in corre.get_track_count():
			for k in corre.track_get_key_count(t):
				corre.track_set_key_time(t, k, corre.track_get_key_time(t, k) / 1.45)
		corre.length /= 1.45
		corre.loop_mode = Animation.LOOP_LINEAR
		lib.remove_animation("Sprint")
		lib.add_animation("Sprint", corre)
	return l


func _animar(l: Lutador, delta: float) -> void:
	super._animar(l, delta)
	if not l.vivo or not l.no.visible or l.estado != "chao" or l.deitado or (l == eu and curando > 0.0):
		return
	var anim: String = l.no.get_meta("anim", "")
	var reto := 0.0
	if anim.begins_with("Crouch"):
		reto = 0.42
	elif anim == "Sprint" or anim == "Jog_Fwd":
		reto = 0.14
	if reto == 0.0:
		return
	var j: Dictionary = l.no.get_meta("j")
	var sk: Skeleton3D = j.sk
	var ombro := _ombro(j, "R")
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, -reto * 0.65))
	B._girar(sk, j["DEF-spine.002"], Quaternion(Vector3.RIGHT, -reto * 0.35))
	B._girar(sk, j["DEF-neck"], Quaternion(Vector3.RIGHT, reto * 0.55))
	if l.atual >= 0 and l.recarga <= 0.0:
		var mao: Node3D = j.suporte
		mao.position += _ombro(j, "R") - ombro
		var aponta: Basis = mao.transform.basis.orthonormalized()
		var apoio := Vector3(0.04, -0.07, 0.11) if ARMAS[l.armas[l.atual]].tipo == "longa" else Vector3(0.045, -0.11, -0.13)
		B._braco(j, "R", mao.position + aponta * Vector3(-0.035, -0.07, -0.15), Vector3(-0.7, -1.0, -0.2))
		B._braco(j, "L", mao.position + aponta * apoio, Vector3(0.7, -1.0, 0.0))
