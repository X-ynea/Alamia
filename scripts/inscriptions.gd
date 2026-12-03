class_name Inscriptions
extends RefCounted
## Accès aux données des inscriptions (data/inscriptions.json).
## Toute la logique de lecture est ici ; les textes sont dans le fichier JSON.

const PATH := "res://data/inscriptions.json"
const FONT_PATH := "res://assets/fonts/Originel.otf"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			push_error("Inscriptions : fichier introuvable " + PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Inscriptions : JSON invalide")
	return _data


static func entry(id: String) -> Dictionary:
	return data().get("inscriptions", {}).get(id, {})


static func words() -> Dictionary:
	return data().get("mots", {})


static func bell_word(bell: int) -> String:
	return str(data().get("cloches", {}).get(str(bell), ""))


static func word_fr(word: String) -> String:
	return str(words().get(word, {}).get("fr", ""))


## Un mot tel qu'écrit dans une inscription, sans la ponctuation.
static func word_key(token: String) -> String:
	return token.rstrip(".,;:!?")


## Traduction mot à mot des mots connus (« · » pour les autres).
## Vide si aucun mot n'est connu.
static func gloss(glyphs: String, known: Array) -> String:
	var parts := PackedStringArray()
	var any := false
	for token in glyphs.split(" ", false):
		var k := word_key(token)
		if k in known and words().has(k):
			parts.append(word_fr(k))
			any = true
		else:
			parts.append("·")
	return "  ".join(parts) if any else ""
