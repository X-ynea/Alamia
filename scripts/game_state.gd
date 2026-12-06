extends Node
## État de la partie et sauvegarde (chargé automatiquement : « GameState »).
## La partie est enregistrée à chaque entrée dans une sous-zone.

const SLOTS := 3                  # nombre d'emplacements de sauvegarde
const OLD_SAVE := "user://sauvegarde.json"   # ancienne sauvegarde unique (reprise dans l'emplacement 1)
const SETTINGS_PATH := "user://reglages.json"
const VERSION := 1

signal saved                      # après chaque sauvegarde réussie (indicateur à l'écran)

var slot := 1                     # emplacement utilisé par la partie en cours

var zone := ""                    # sous-zone actuelle (id de data/rivage.json)
var flags: Dictionary = {}        # événements du jeu (ex. « flash_ilo »)
var words: Array = []             # mots appris (carnet)
var read: Array = []              # inscriptions notées (carnet)
var heard_tav: Array = []         # inscriptions lues par Tav (carnet)
var heard: Array = []             # paroles entendues, en langage courant (carnet)
var items: Array = []             # objets trouvés (ex. « piece_alkka »)
var visited: Array = []           # lieux découverts (carte du carnet)
var pos: Array = []               # [x, z] de l'Âme (sauvegarde manuelle) ; vide = entrée de la sous-zone


func reset() -> void:
	zone = ""
	flags = {}
	words = []
	read = []
	heard_tav = []
	heard = []
	items = []
	visited = []
	pos = []


func slot_path(n: int) -> String:
	return "user://sauvegarde_%d.json" % n


func _ready() -> void:
	# Ancienne sauvegarde unique : elle devient l'emplacement 1.
	if FileAccess.file_exists(OLD_SAVE) and not FileAccess.file_exists(slot_path(1)):
		DirAccess.rename_absolute(OLD_SAVE, slot_path(1))
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			slot = clampi(int(d.get("dernier_emplacement", 1)), 1, SLOTS)


## Retient l'emplacement utilisé (pour « Continuer »).
func use_slot(n: int) -> void:
	slot = clampi(n, 1, SLOTS)
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"dernier_emplacement": slot}))


func has_save(n := -1) -> bool:
	return FileAccess.file_exists(slot_path(slot if n < 0 else n))


## Résumé d'un emplacement pour l'écran de choix : {existe, zone, date}.
func slot_info(n: int) -> Dictionary:
	if not has_save(n):
		return {"existe": false}
	var f := FileAccess.open(slot_path(n), FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if not d is Dictionary:
		return {"existe": false}
	return {"existe": true, "zone": str(d.get("zone", "")), "date": str(d.get("date", ""))}


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"date": Time.get_datetime_string_from_system(false, true),
		"zone": zone,
		"flags": flags,
		"carnet": {"mots": words, "lues": read, "tav": heard_tav, "paroles": heard},
		"objets": items,
		"lieux": visited,
		"position": pos,
	}


## `here` : sauvegarde manuelle (on garde la position de l'Âme) ; sinon la
## partie reprendra à l'entrée de la sous-zone.
func save(here := false) -> bool:
	if not here:
		pos = []
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		push_warning("Sauvegarde impossible : " + str(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	saved.emit()
	return true


func load_save() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(slot_path(slot), FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return false
	reset()
	zone = str(d.get("zone", ""))
	flags = d.get("flags", {})
	var c: Dictionary = d.get("carnet", {})
	words = c.get("mots", [])
	read = c.get("lues", [])
	heard_tav = c.get("tav", [])
	heard = c.get("paroles", [])
	items = d.get("objets", [])
	visited = d.get("lieux", [])
	pos = d.get("position", [])       # absente dans les anciennes sauvegardes
	return true


func delete_save(n := -1) -> void:
	var k := slot if n < 0 else n
	if has_save(k):
		DirAccess.remove_absolute(slot_path(k))
