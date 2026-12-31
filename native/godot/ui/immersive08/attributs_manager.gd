extends RefCounted
## Attributs du manager (31/12/2026) : profil de départ en direct (« Ton passé », « Ta fiche ») et fenêtre « Tes attributs » de
## Carrière › Synthèse. Réglages, noms et mots : `attributs_manager.json`, copie exacte de native/engine/attributs-manager.json ; le
## calcul est celui de native/engine/attributs-manager.cjs (`profil`, `effet`), comparé par tests/godot-carriere-fiche.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const FICHIER := "res://ui/immersive08/attributs_manager.json"
const NOM := "AttributsFenetre"
const INVERSE := ["discipline", "motivation", "potentiel", "staff", "negociation"]
static var _reglages: Dictionary = {}

static func reglages() -> Dictionary:
	if _reglages.is_empty(): _reglages = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
	return _reglages

static func liste() -> Array:
	var out: Array = []
	for g: Array in reglages().groupes: out.append_array(g[1])
	return out

## Profil de départ d'une fiche de création (passe, poste, rugby, caractere, diplome).
static func profil(e: Dictionary, joueur: bool) -> Dictionary:
	var r := reglages()
	var out := {}
	var sources: Array = [r.passe.get(str(e.passe), {}), r.poste.get(str(int(e.poste)), {}) if joueur else {}, r.rugby.get(str(e.rugby), {}), r.caractere.get(str(e.caractere), {})]
	for k: String in liste():
		var v := 10
		for s: Dictionary in sources: v += int(s.get(k, 0))
		if k in r.apprises: v += int(r.diplome.get(str(e.diplome), 0))
		out[k] = clampi(v, 1, 20)
	return out

static func nom(cle: String) -> String:
	return str(reglages().noms.get(cle, cle))

static func couleur(v: int) -> Color:
	if v >= 14: return Charte.GAIN
	if v >= 12: return Charte.CONDITION
	return Charte.IVOIRE if v >= 9 else Charte.INTENSIF

static func _signe(n: float) -> String:
	var y := roundf(n * 10.0) / 10.0
	if is_zero_approx(y): return "0"
	var t := str(absf(y))
	if t.ends_with(".0"): t = t.trim_suffix(".0")
	return ("+" if y > 0 else "−") + t.replace(".", ",")

## Ce que la valeur change, en mots.
static func effet(cle: String, v: int) -> String:
	var n := (v - 10) * float(reglages().pas[cle])
	if cle in ["determination", "staff"]: n = float(int(n))
	if cle == "potentiel": n = 5.0 - clampf(5.0 - floorf(n + .5), 3.0, 9.0)
	if cle == "adaptation": n *= 100.0
	return str(reglages().effets[cle]).replace("{v}", _signe(-n if cle in INVERSE else n))

## Les plus hauts et les plus bas d'un profil : [[clé, valeur]…].
static func extremes(p: Dictionary, n: int, hauts: bool) -> Array:
	var tri: Array = liste().map(func(k: String) -> Array: return [k, int(p[k])])
	var rang := liste()
	tri.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] > b[1] if hauts else a[1] < b[1]) if a[1] != b[1] else rang.find(a[0]) < rang.find(b[0]))
	return tri.slice(0, n)

# ================================================================ fenêtre de carrière

static func donnees(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife")
	var d: Variant = vie.get("attributsManager") if vie is Dictionary else null
	return d if d is Dictionary else {}

static func ouvrir(app: Control, page: Control) -> void:
	var d := donnees(app)
	if d.is_empty(): return
	var fond := Fenetre.ouvrir(page, NOM, "TES ATTRIBUTS", "rating", 1700, 860)
	var valeurs: Dictionary = d.valeurs
	var depart: Dictionary = d.get("depart", {})
	var x := 32.0
	for g: Array in reglages().groupes:
		var titre := D.text(fond, x, 116, str(g[0]).to_upper(), 24, Charte.DORE, 700, 520)
		titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
		var y := 134.0
		for k: String in g[1]:
			var v := int(valeurs[k])
			var ligne := D.rect(fond, Rect2(x, y, 532, 70), Charte.PANNEAU_2, 12)
			ligne.name = "Attribut_" + k
			var n := D.text(ligne, 16, 31, nom(k), 24, Charte.IVOIRE, 700, 400)
			n.name = "Nom"
			var e := D.text(ligne, 16, 58, str(d.effets.get(k, "")), 20, Charte.IVOIRE_2, 500, 430, HORIZONTAL_ALIGNMENT_LEFT, true)
			e.name = "Effet"
			D.fit_title(e, 430, 30, 1, 17)
			var gain := v - int(depart.get(k, v))
			if gain > 0: D.text(ligne, 380, 31, "+%d" % gain, 20, Charte.GAIN, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT).name = "Gain"
			var c := D.text(ligne, 446, 50, str(v), 40, couleur(v), 800, 70, HORIZONTAL_ALIGNMENT_RIGHT)
			c.name = "Valeur"
			c.add_theme_font_override("font", Charte.TITRE_EXTRA)
			y += 78.0
		x += 552.0
	var hausses: Array = d.get("hausses", [])
	var suite := "10 est neutre. Tes actes et tes diplômes font monter tes attributs, jusqu’à %d avec ton diplôme." % int(d.plafond)
	D.text(fond, 32, 796, suite, 21, Charte.IVOIRE_2, 600, 1636, HORIZONTAL_ALIGNMENT_LEFT, true).name = "AttributsRegle"
	if not hausses.is_empty():
		var h: Dictionary = hausses[0]
		D.text(fond, 32, 832, "Dernière hausse : +1 en %s, %s." % [str(h.nom), str(h.raison)], 21, Charte.GAIN, 600, 1636, HORIZONTAL_ALIGNMENT_LEFT, true).name = "AttributsHausse"
