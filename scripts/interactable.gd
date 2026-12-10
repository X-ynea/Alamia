class_name Interactable
extends Node3D
## Point d'interaction : quand le joueur est proche, le texte `prompt` s'affiche
## et la touche d'interaction déclenche le signal `activated`.

signal activated(node)

var id := ""
var prompt := "Toucher"
var enabled := true


func _ready() -> void:
	add_to_group("interactable")


func can_interact() -> bool:
	return enabled and is_visible_in_tree()


func interact() -> void:
	if can_interact():
		activated.emit(self)
