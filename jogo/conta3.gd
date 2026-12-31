# os pontos da ranqueada sobem e descem junto com a conta
extends "res://conta2.gd"


func _retrato() -> String:
	var d: Dictionary = JSON.parse_string(super())
	var jogo = get_tree().current_scene
	if jogo.perfil.has("pontos"):
		d["pontos"] = float(int(jogo.perfil.pontos))
	return JSON.stringify(d)


func _aplicar(doc: Dictionary) -> void:
	var jogo = get_tree().current_scene
	var p = JSON.parse_string(str(doc.get("fields", {}).get("perfil", {}).get("stringValue", "{}")))
	if p is Dictionary:
		if p.has("pontos"):
			jogo.perfil.pontos = p.pontos
		else:
			jogo.perfil.erase("pontos")
	super(doc)


func _encerrar() -> void:
	get_tree().current_scene.perfil.erase("pontos")
	super()
