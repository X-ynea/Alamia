extends Node
## État de la partie et sauvegarde (chargé automatiquement : « GameState »).
## La partie est enregistrée à chaque entrée dans une sous-zone.

const SAVE_PATH := "user://sauvegarde.json"
const VERSION := 1

var zone := ""                    # sous-zone actuelle (id de data/rivage.json)
var flags: Dictionary = {}        # événements du jeu (ex. « flash_ilo »)
var words: Array = []             # mots appris (carnet)
var read: Array = []              # inscriptions notées (carnet)
var heard_tav: Array = []         # inscriptions lues par Tav (carnet)
var heard: Array = []             # paroles entendues, en langage courant (carnet)
var items: Array = []             # objets trouvés (ex. « piece_alkka »)
var visited: Array = []           # lieux découverts (carte du carnet)


func reset() -> void:
	zone = ""
	flags = {}
	words = []
	read = []
	heard_tav = []
	heard = []
	items = []
	visited = []


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"zone": zone,
		"flags": flags,
		"carnet": {"mots": words, "lues": read, "tav": heard_tav, "paroles": heard},
		"objets": items,
		"lieux": visited,
	}


func save() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Sauvegarde impossible : " + str(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	return true


func load_save() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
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
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)
