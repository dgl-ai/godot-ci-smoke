extends Node2D


func _ready() -> void:
	$Label.text = greeting()


func greeting() -> String:
	return "Godot 4.8 CI ok"
