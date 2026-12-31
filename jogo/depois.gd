# roda por último em cada quadro, para a pose da prancha e da janela valer
extends Node


func _ready() -> void:
	process_priority = 300


func _process(delta: float) -> void:
	get_parent().depois(delta)
