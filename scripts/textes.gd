class_name Textes
extends RefCounted
## Accès aux textes du jeu (data/textes.json) et au plan du Rivage (data/rivage.json).

static var _cache: Dictionary = {}


static func load_json(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Fichier introuvable : " + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		push_error("JSON invalide : " + path)
		return {}
	_cache[path] = d
	return d


static func data() -> Dictionary:
	return load_json("res://data/textes.json")


static func rivage() -> Dictionary:
	return load_json("res://data/rivage.json")


## Nom d'Aël selon le contexte : « interface », « tav », « peuple »…
static func nom(contexte: String) -> String:
	# Nom donné à Aël par celui qui parle ; sinon le nom du peuple, sinon « l'Âme ».
	var noms: Dictionary = data().get("noms", {})
	return str(noms.get(contexte, noms.get("peuple", "l'Âme")))


static func tav(cle: String):
	return data().get("tav", {}).get(cle, "")
