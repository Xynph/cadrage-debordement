extends RefCounted
## Attributs du manager (31/12/2026) : la grille commune du staff (attributs_communs.gd), profil de départ en direct (« Ton passé »,
## « Ta fiche ») et fenêtre « Tes attributs » de Carrière › Synthèse. Réglages et mots : `attributs_manager.json`, copie exacte de
## native/engine/attributs-manager.json ; le calcul est celui de native/engine/attributs-manager.cjs (`profil`, `effet`), comparé
## par tests/godot-carriere-fiche.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Communs = preload("res://ui/immersive08/attributs_communs.gd")
const FICHIER := "res://ui/immersive08/attributs_manager.json"
const NOM := "AttributsFenetre"
static var _reglages: Dictionary = {}

static func reglages() -> Dictionary:
	if _reglages.is_empty(): _reglages = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
	return _reglages

static func cles() -> Array:
	return Communs.LISTE.map(func(a: Array) -> String: return a[0])

## Ce que chaque choix de la création déplace (les diplômes à part) : {clé: points}.
static func deplacements(e: Dictionary, joueur: bool) -> Dictionary:
	var r := reglages()
	var out := {}
	for s: Dictionary in [r.passe.get(str(e.passe), {}), r.poste.get(str(int(e.poste)), {}) if joueur else {}, r.rugby.get(str(e.rugby), {}), r.caractere.get(str(e.caractere), {})]:
		for k: String in s: out[k] = int(out.get(k, 0)) + int(s[k])
	return out

## Profil de départ d'une fiche de création, les 19 (passe, poste, rugby, caractere, diplome).
static func profil(e: Dictionary, joueur: bool) -> Dictionary:
	var r := reglages()
	var plus := deplacements(e, joueur)
	var ordre: Array = r.ordreDiplome
	for i in int(r.diplome.get(str(e.diplome), 0)):
		var k: String = ordre[i % ordre.size()]
		plus[k] = int(plus.get(k, 0)) + 1
	var out := {}
	for k: String in cles(): out[k] = clampi(int(r.base) + int(plus.get(k, 0)), 1, 20)
	return out

static func en_grille(p: Dictionary) -> Array:
	return cles().map(func(k: String) -> Array: return [int(p.get(k, 1)), int(p.get(k, 1))])

static func _signe(n: float) -> String:
	var y := signf(n) * roundf(absf(n) * 10.0 + .000001) / 10.0
	if is_zero_approx(y): return "0"
	var t := str(absf(y))
	if t.ends_with(".0"): t = t.trim_suffix(".0")
	return ("+" if y > 0 else "−") + t.replace(".", ",")

## Ce que la valeur change, en clair.
static func effet(cle: String, v: int) -> String:
	var r := reglages()
	var d := v - 10
	if r.mots.has(cle):
		var m: Array = r.mots[cle]
		return str(r.effets[cle]).replace("{v}", str(m[3] if d >= int(m[0]) else m[1] if d <= -int(m[0]) else m[2]))
	return str(r.effets[cle]).replace("{v}", _signe(d * float(r.pas.get(cle, 0)) * (-1.0 if cle in r.inverse else 1.0)))

static func effets(p: Dictionary) -> Dictionary:
	var out := {}
	for k: String in cles(): out[k] = effet(k, int(p[k]))
	return out

# ================================================================ fenêtre de carrière

static func donnees(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife")
	var d: Variant = vie.get("attributsManager") if vie is Dictionary else null
	return d if d is Dictionary else {}

static func ouvrir(app: Control, page: Control, metier := "manager") -> void:
	var d := donnees(app)
	if d.is_empty(): return
	var fond := Fenetre.ouvrir(page, NOM, "TES ATTRIBUTS", "rating", 1640, 640)
	var gains := {}
	for k: String in d.valeurs:
		var g := int(d.valeurs[k]) - int(d.get("depart", {}).get(k, d.valeurs[k]))
		if g > 0: gains[k] = g
	Communs.metiers(fond, Rect2(24, 96, 300, 450), metier, "manager", func(id: String): ouvrir(app, page, id), true)
	Communs.legende(fond, 1600, 108)
	Communs.grille(fond, Rect2(366, 124, 1234, 422), en_grille(d.valeurs), metier, d.effets, [], gains, {"pas": 46.0, "eteints": reglages().sansEffet})
	var hausses: Array = d.get("hausses", [])
	var suite := "10 est neutre. Tes actes et tes diplômes font monter tes attributs, jusqu’à %d avec ton diplôme." % int(d.plafond)
	D.text(fond, 32, 586, suite, 21, Charte.IVOIRE_2, 600, 1576, HORIZONTAL_ALIGNMENT_LEFT, true).name = "AttributsRegle"
	if not hausses.is_empty():
		var h: Dictionary = hausses[0]
		D.text(fond, 32, 618, "Dernière hausse : +1 en %s, %s." % [str(h.nom), str(h.raison)], 21, Charte.GAIN, 600, 1576, HORIZONTAL_ALIGNMENT_LEFT, true).name = "AttributsHausse"
