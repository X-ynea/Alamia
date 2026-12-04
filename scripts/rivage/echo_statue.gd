class_name EchoStatue
extends Node3D
## Statue d'écho : un Alamien figé dans la glace. En la touchant, l'Âme
## entend une phrase de sa dernière nuit (data/textes.json → « echos »).
## Quand les cinq échos du Rivage ont été entendus, Tav dit une phrase de plus
## (data/textes.json → tav.cinq_echos).

var id := ""
var ch: Node
var interactable: Interactable
var _mat: StandardMaterial3D


## `d` : une entrée de data/rivage.json (id, pos, rot, objet, penche, accroupi).
func setup(chapter: Node, d: Dictionary) -> void:
	ch = chapter
	id = str(d.get("id", ""))
	var p: Array = d.get("pos", [0, 0])
	position = Vector3(p[0], 0.0, p[1])
	_mat = Decor.flat(Color(0.62, 0.78, 0.95, 0.85), 0.2)
	_mat.emission_enabled = true
	_mat.emission = Color(0.55, 0.75, 1.0)
	_mat.emission_energy_multiplier = 0.15
	var fig := Decor.frozen_figure(self, Vector3.ZERO, float(d.get("rot", 0.0)), _mat,
			str(d.get("objet", "")), float(d.get("penche", 0.0)))
	if d.get("accroupi", false):
		fig.scale = Vector3(0.8, 0.55, 0.8)    # un enfant, accroupi
	interactable = Interactable.new()
	interactable.id = id
	interactable.prompt = "Écouter l'écho"
	add_child(interactable)
	interactable.activated.connect(_on_activated)


func _physics_process(_delta: float) -> void:
	if ch and ch.player.current_target == interactable:
		ch._first_help("echo")


func _on_activated(_node) -> void:
	if ch.busy or ch.ui.busy:
		return
	var echos: Dictionary = Textes.data().get("echos", {})
	var line: Dictionary = echos.get(id, {})
	if line.is_empty():
		return
	ch.busy = true
	ch.player.can_move = false
	create_tween().tween_property(_mat, "emission_energy_multiplier", 2.5, 0.6)
	await ch.ui.say(str(line.get("qui", "")), str(line.get("texte", "")), Color(0.85, 0.9, 1.0))
	create_tween().tween_property(_mat, "emission_energy_multiplier", 0.4, 1.0)
	GameState.flags["echo_" + id] = true
	# Tous les échos entendus : Tav n'aime pas ça.
	var heard := 0
	var total := 0
	for k in echos:
		if k.begins_with("_"):
			continue
		total += 1
		if GameState.flags.get("echo_" + k, false):
			heard += 1
	if heard >= total and not GameState.flags.get("cinq_echos_vu", false):
		GameState.flags["cinq_echos_vu"] = true
		var tav_line := str(Textes.data().get("tav", {}).get("cinq_echos", ""))
		if tav_line != "":
			await ch.ui.say("Voix", tav_line, ch.TAV_VOICE)
	GameState.save()
	ch.busy = false
	ch.player.can_move = true
