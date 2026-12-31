# peso nas armas e na mochila (mola) no jogador (autoload)
# as armas das costas e a mochila já são filhas do osso da coluna (boneco.gd)
extends Node

const PECAS := ["costas0", "costas1", "mochila", "mao"]


func _ready() -> void:
	process_priority = 240


func _process(delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or delta <= 0.0:
		return
	var eu = jogo.get("eu")
	if eu != null and is_instance_valid(eu.no) and eu.vivo:
		_mola(eu.no, minf(delta, 0.05))


func _mola(p: Node3D, delta: float) -> void:
	if not p.has_meta("j"):
		return
	var j: Dictionary = p.get_meta("j")
	var peito: Node3D = j.costas0.get_parent()
	var onde := peito.global_position
	if not p.has_meta("mola"):
		var base := {}
		for n in PECAS:
			base[n] = j[n].position
		p.set_meta("mola", {"base": base, "antes": onde, "vel": Vector3.ZERO, "off": Vector3.ZERO, "ov": Vector3.ZERO})
	var m: Dictionary = p.get_meta("mola")
	var vel: Vector3 = (onde - m.antes) / delta
	var tranco: Vector3 = vel - m.vel
	m.antes = onde
	m.vel = vel
	# pulo grande de posição (teleporte, nascer) não conta
	if tranco.length() > 12.0:
		tranco = Vector3.ZERO
	m.ov += -tranco * 0.12 - (m.off * 160.0 + m.ov * 14.0) * delta
	m.off = (m.off + m.ov * delta).limit_length(0.06)
	for n in PECAS:
		var no: Node3D = j[n]
		var pai: Node3D = no.get_parent()
		# a arma na mão mexe bem menos, para não soltar dos dedos
		var forca := 0.25 if n == "mao" else 1.0
		no.position = m.base[n] + pai.global_basis.orthonormalized().inverse() * m.off * forca
