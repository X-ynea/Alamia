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


## Marques de temps devant un verbe, et suffixes de conjugaison (les plus
## longs d'abord). Ex. « mu’mué » → « mu » (parler, au passé).
const TENSES := {"mu’": "passé", "mu'": "passé", "uk’": "futur", "uk'": "futur"}
const SUFFIXES := ["és", "as", "on", "os", "i", "o", "é", "a"]
const PLURAL := "+"                 # marque du pluriel, après le mot (petit arc sous la ligne)


## Le mot de base (celui du lexique) d'un mot tel qu'écrit dans une
## inscription : sans la ponctuation, sans marque de temps, sans suffixe.
static func word_key(token: String) -> String:
	var t := token.rstrip(".,;:!?").trim_suffix(PLURAL)
	for m in TENSES:
		if t.begins_with(m) and t.length() > m.length():
			t = t.substr(m.length())
			break
	var lex := words()
	if lex.has(t):
		return t
	for s in SUFFIXES:
		if t.ends_with(s) and t.length() > s.length():
			var base := t.left(t.length() - s.length())
			if lex.has(base):
				return base
	return t


## « passé », « futur » ou « » selon la marque devant le mot.
static func word_tense(token: String) -> String:
	for m in TENSES:
		if token.begins_with(m):
			return str(TENSES[m])
	return ""


## Traduction mot à mot des mots connus (« · » pour les autres).
## Vide si aucun mot n'est connu.
static func gloss(glyphs: String, known: Array) -> String:
	var parts := PackedStringArray()
	var any := false
	for token in glyphs.split(" ", false):
		var k := word_key(token)
		if k in known and words().has(k):
			var marks := PackedStringArray()
			var tense := word_tense(token)
			if tense != "":
				marks.append(tense)
			if token.rstrip(".,;:!?").ends_with(PLURAL):
				marks.append("pluriel")
			parts.append(word_fr(k) + (" (%s)" % ", ".join(marks) if not marks.is_empty() else ""))
			any = true
		else:
			parts.append("·")
	return "  ".join(parts) if any else ""
