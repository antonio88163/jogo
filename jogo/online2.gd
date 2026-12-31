# recebe também o começo da partida e os dados do time (autoload Online)
extends "res://online.gd"

signal comecar_time(m)
signal dados_time(de, d)


func _receber(texto: String) -> void:
	var m = JSON.parse_string(texto)
	if m is Dictionary and str(m.get("t", "")) == "comecar":
		comecar_time.emit(m)
	elif m is Dictionary and str(m.get("t", "")) == "jogo" and m.get("d") is Dictionary:
		dados_time.emit(str(m.get("de", "")), m.d)
	else:
		super(texto)
