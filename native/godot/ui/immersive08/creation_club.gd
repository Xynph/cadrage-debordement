extends RefCounted
## « Ton club » (Créer mon club) : cadre commun des onglets Identité, Blason et Maillots (maquettes validées
## captures/personnalisation-20261207/creer-club.png, blason.png, maillots.png) : fond, titre, onglets, « Au hasard »,
## état partagé et champ `clubCree` du contrat envoyé à `new_career`.
## Entrée : porte « + Créer mon club » de l'étape Club, « Dessiner mon club » (creation_porte.gd) ; l'écran s'ouvre quand
## `management_ui.creation_step` vaut ETAPE ; « Fonder » mène à l'étape Carrière.
## Un module d'onglet donne `remplir(app, scene)` et `au_hasard(app, scene)`, et au besoin `entrer(app)` (à l'ouverture).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Blason = preload("res://ui/blason.gd")

const ETAT := "club_cree"
## Valeur de `management_ui.creation_step` qui montre ces écrans.
const ETAPE := "club_cree"
## [clé, libellé, module]. Module vide : onglet affiché, pas encore ouvert.
const ONGLETS := [
	["identite", "Identité", "res://ui/immersive08/creation_club_identite.gd"],
	["blason", "Blason", "res://ui/immersive08/creation_blason.gd"],
	["maillots", "Maillots", "res://ui/immersive08/creation_maillots.gd"],
]
const DEPART := {"version": 1, "onglet": "identite", "nom": "", "sigle": "", "ville": "", "annee": "", "surnom": "", "stade": "",
	"color": "#13264d", "color2": "#c8202f", "clubId": -1, "pays": "", "division": "", "defilement": 0}
## Longueurs du contrat (moteur : native/engine/club-cree.cjs), [min, max].
const LIMITES := {"nom": [3, 32], "ville": [2, 32], "surnom": [0, 32], "stade": [3, 40]}
const ANNEES := [1823, 2026]

static var U := 16.0
static var _motifs: Dictionary = {}

# ================================================================ état

## Club en création : identité, couleurs, club remplacé (`clubId`), blason (`brouillon` à l'écran, `blason` validé) et,
## une fois choisis dans leur onglet, `maillots` (contrat complet : domicile, exterieur, alternatif, nomDos, numero).
static func etat(app: Control) -> Dictionary:
	if not app.management_ui.get(ETAT) is Dictionary: app.management_ui[ETAT] = {}
	var e: Dictionary = app.management_ui[ETAT]
	for k: String in DEPART:
		if not e.has(k): e[k] = DEPART[k]
	if not e.get("brouillon") is Dictionary:
		e.brouillon = Blason.normaliser(e.blason) if e.get("blason") is Dictionary else depart(e)
	return e

## Premier blason proposé : aux couleurs, au nom, au sigle et à l'année du club.
static func depart(e: Dictionary) -> Dictionary:
	var b := Blason.DEFAUT.duplicate()
	b.c1 = str(e.get("color", DEPART.color))
	b.c2 = str(e.get("color2", DEPART.color2))
	b.ruban = str(e.get("nom", ""))
	b.initiales = str(e.get("sigle", ""))
	b.annee = str(e.get("annee", ""))
	b.inscription = _inscription(str(b.ruban).strip_edges(), str(b.annee).strip_edges())
	return Blason.normaliser(b)

static func _inscription(ruban: String, annee: String) -> String:
	if ruban.is_empty(): return "annee" if not annee.is_empty() else "aucune"
	return "ruban_annee" if not annee.is_empty() else "ruban"

## Change un champ de l'identité. Le blason suit tant que la valeur correspondante n'a pas été réglée à part dans son
## onglet (ruban = nom, initiales = sigle, année, deux couleurs, inscription de départ).
static func changer(app: Control, cle: String, valeur: Variant) -> void:
	var e := etat(app)
	var avant: Variant = e.get(cle)
	var inscription := _inscription(str(e.nom).strip_edges(), str(e.annee).strip_edges())
	e[cle] = valeur
	e.erase("fonde")
	var lien: Array = {"nom": ["ruban", 32], "sigle": ["initiales", 4], "annee": ["annee", 4], "color": ["c1", 7], "color2": ["c2", 7]}.get(cle, [])
	if lien.is_empty(): return
	for b: Variant in [e.get("blason"), e.get("brouillon")]:
		if not b is Dictionary: continue
		if str(b.get(lien[0], "")).strip_edges() == str(avant).strip_edges().left(lien[1]).strip_edges():
			b[lien[0]] = str(valeur).strip_edges().left(lien[1])
		if b.get("inscription") == inscription: b.inscription = _inscription(str(e.nom).strip_edges(), str(e.annee).strip_edges())

## Maillots du club : ceux de l'onglet Maillots, sinon ceux de départ aux couleurs du club (maquette).
static func maillots(e: Dictionary) -> Dictionary:
	if e.get("maillots") is Dictionary: return e.maillots
	var c1 := str(e.color)
	var c2 := str(e.color2)
	var clair := "#f4f1e8"
	var exterieur := clair if Blason.contraste(clair, c1) >= 1.6 else "#111315"
	return {
		"domicile": {"motif": "cerceaux", "c1": c1, "c2": c2, "c3": clair, "col": "polo", "manches": "corps", "short": "c3", "chaussettes": "cerclees", "blason": "coeur"},
		"exterieur": {"motif": "chevron", "c1": exterieur, "c2": c1, "c3": c2, "col": "rond", "manches": "corps", "short": "c1", "chaussettes": "revers", "blason": "coeur"},
		"alternatif": {"motif": "echarpe", "c1": "#111315", "c2": c2, "c3": "#d9a52b", "col": "v", "manches": "corps", "short": "c1", "chaussettes": "bicolores", "blason": "coeur"},
		"nomDos": "", "numero": 10,
	}

# ================================================================ contrat « club créé »

## Clubs jouables du catalogue de création.
static func clubs(app: Control) -> Array:
	return app.pack_manager.creation_catalogue().filter(func(c: Dictionary): return c.get("playable", true))

## Club remplacé choisi, ou {}.
static func remplace(app: Control) -> Dictionary:
	var id := int(etat(app).clubId)
	for c: Dictionary in clubs(app):
		if int(c.get("id", -1)) == id: return c
	return {}

static func _motif(source: String) -> RegEx:
	if not _motifs.has(source):
		var r := RegEx.new()
		r.compile(source)
		_motifs[source] = r
	return _motifs[source]

## Nom sûr du moteur : commence par une lettre ou un chiffre ; lettres, chiffres, espace simple, apostrophe, - et point.
static func texte_sur(t: String) -> bool:
	return _motif("^[\\p{L}\\p{N}](?:[\\p{L}\\p{N}'’.\\-]| (?! ))*$").search(t) != null

static func _sans_accent(t: String) -> String:
	var s := t.strip_edges().to_lower().replace("’", "'")
	for paire: Array in [["àáâãäå", "a"], ["ç", "c"], ["èéêë", "e"], ["ìíîï", "i"], ["ñ", "n"], ["òóôõö", "o"], ["ùúûü", "u"], ["ýÿ", "y"]]:
		for lettre in str(paire[0]): s = s.replace(lettre, paire[1])
	return s

## Année écrite dans un blason : vide (le club garde la sienne) ou une année que le moteur accepte.
static func annee_valide(t: String) -> bool:
	var s := t.strip_edges()
	return s.is_empty() or (s.length() == 4 and s.is_valid_int() and int(s) >= ANNEES[0] and int(s) <= ANNEES[1])

## La valeur d'un champ est acceptable par le moteur (vide : refusée, sauf le surnom).
static func champ_valide(app: Control, cle: String) -> bool:
	var e := etat(app)
	var t := str(e.get(cle, "")).strip_edges()
	match cle:
		"sigle": return _motif("^\\p{L}{2,4}$").search(t) != null
		"annee": return not t.is_empty() and annee_valide(t)
		"clubId": return not remplace(app).is_empty()
	var bornes: Array = LIMITES.get(cle, [0, 99])
	if t.is_empty(): return int(bornes[0]) == 0
	if t.length() < int(bornes[0]) or t.length() > int(bornes[1]) or not texte_sur(t): return false
	# Ni le nom ni le stade d'un autre club (le club remplacé libère les siens).
	if cle == "nom" or cle == "stade":
		var champ := "name" if cle == "nom" else "stadium"
		for c: Dictionary in app.pack_manager.creation_catalogue():
			if int(c.get("id", -1)) != int(e.clubId) and _sans_accent(str(c.get(champ, ""))) == _sans_accent(t): return false
	return true

static func complet(app: Control) -> bool:
	return ["nom", "sigle", "ville", "annee", "surnom", "stade", "clubId"].all(func(k: String) -> bool: return champ_valide(app, k))

static func _nettoyer(t: String, longueur: int) -> String:
	var s := _motif("[^\\p{L}\\p{N}'’.\\- ]").sub(t, "", true)
	s = _motif(" {2,}").sub(s, " ", true)
	s = _motif("^[^\\p{L}\\p{N}]+").sub(s, "")
	return s.left(longueur).strip_edges()

## Champ `clubCree` de `new_career` (sans `version`, toutes les clés, aucune autre), ou {} tant qu'il manque quelque chose.
static func payload(app: Control) -> Dictionary:
	if not complet(app): return {}
	var e := etat(app)
	var annee := int(str(e.annee).strip_edges())
	var b := Blason.normaliser(e.brouillon)
	var annee_blason := str(b.annee)
	b.annee = int(annee_blason) if not annee_blason.is_empty() and annee_valide(annee_blason) else annee
	b.ruban = _nettoyer(str(b.ruban), 32)
	b.initiales = _motif("[^\\p{L}\\p{N}]").sub(str(b.initiales), "", true).left(4).to_upper()
	return {"clubId": int(e.clubId), "nom": str(e.nom).strip_edges(), "sigle": str(e.sigle).strip_edges().to_upper(),
		"ville": str(e.ville).strip_edges(), "surnom": str(e.surnom).strip_edges(), "annee": annee, "stade": str(e.stade).strip_edges(),
		"color": str(e.color), "color2": str(e.color2), "blason": b, "maillots": maillots(e).duplicate(true)}

# ================================================================ écran

static func _module(cle: String) -> GDScript:
	for o: Array in ONGLETS:
		if o[0] == cle and not str(o[2]).is_empty(): return load(o[2])
	return load(ONGLETS[0][2])

static func ouvert(cle: String) -> bool:
	return ONGLETS.any(func(o: Array) -> bool: return o[0] == cle and not str(o[2]).is_empty())

## Page de la création (barre haute posée par creation_canvas.workspace).
static func page(app: Control) -> Control:
	var screen: Vector2i = app.get_window().size
	C.configure(screen.y, screen.x)
	U = 21.3333 * C.density
	Identite.U = U
	var scene: Container = Identite.Scene.new()
	scene.name = "CarnetCreation"
	scene.u = U
	scene.set_meta("creation_club_step", true)
	var preferred: String = app.pack_manager.selected_id("creation")
	var pack := "Jeu de base"
	for p: Dictionary in app.pack_manager.installed("creation"):
		if str(p.get("id", "")) == preferred: pack = load("res://ui/pack_views.gd").titre_personnalisation(app, preferred, "creation")
	scene.set_meta("creation_ctx", {"etape": ETAPE, "selected": {}, "teams": [], "preferred": preferred, "pack_name": pack})
	C.fill(scene, true)
	scene.theme = load("res://ui/immersive08/legacy_style.gd").theme(C.IVORY)
	# La page reconstruite en cours de route ne doit pas écraser ce qu'« Annuler » reprendra (`entree` du blason,
	# `entree_<onglet>` ailleurs).
	var onglet: String = etat(app).onglet
	var garde := "entree" if onglet == "blason" else "entree_" + onglet
	if onglet != "identite" and _module(onglet).has_method("entrer") and not etat(app).get(garde) is Dictionary:
		_module(onglet).entrer(app)
	_remplir(app, scene)
	return scene

static func ouvrir(app: Control, scene: Control, cle: String) -> void:
	if not ouvert(cle): return
	# Quitter le blason par un onglet n'y laisse pas une année refusée : il reprend celle du club.
	var e := etat(app)
	if e.onglet == "blason" and cle != "blason" and not annee_valide(str(e.brouillon.annee)):
		e.brouillon.annee = str(e.annee).strip_edges().left(4)
	e.onglet = cle
	var module := _module(cle)
	if module.has_method("entrer"): module.entrer(app)
	rafraichir(app, scene)

## Reconstruit la page (le focus clavier reste sur le même contrôle).
static func rafraichir(app: Control, scene: Control) -> void:
	var focus := scene.get_viewport().gui_get_focus_owner() if scene.is_inside_tree() else null
	var nom := str(focus.name) if focus != null and scene.is_ancestor_of(focus) else ""
	for n in scene.get_children():
		scene.remove_child(n)
		n.queue_free()
	Identite.U = U
	_remplir(app, scene)
	if not nom.is_empty():
		var retour := scene.find_child(nom, true, false) as Control
		if retour != null and retour.focus_mode != Control.FOCUS_NONE: retour.grab_focus.call_deferred()

static func _remplir(app: Control, scene: Control) -> void:
	var e := etat(app)
	if not ouvert(e.onglet): e.onglet = "identite"
	Identite.U = U
	Identite._fond(scene)
	var titre := Identite._t("TON CLUB", 3.6, Charte.CREME, Charte.TITRE_FICHE, .01)
	titre.name = "ClubCreeTitre"
	Identite._poser(scene, titre, 2.5, 1.7, 20, 5.0, "gauche")
	var onglets := HBoxContainer.new()
	onglets.name = "ClubCreeOnglets"
	onglets.add_theme_constant_override("separation", Identite._ri(.45))
	for o: Array in ONGLETS:
		var cle: String = o[0]
		var b := Identite._pil(str(o[1]), cle == e.onglet, null, func(): ouvrir(app, scene, cle), "ClubCreeOnglet_" + cle, "p")
		b.disabled = not ouvert(cle)
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
		onglets.add_child(b)
	Identite._poser(scene, onglets, 17.6, 3.1, 40, 2.6, "gauche")
	var module := _module(e.onglet)
	var hasard := Identite._pil("Au hasard", false, null, func(): module.au_hasard(app, scene), "ClubCreeHasard", "p", Identite._icone(Identite.TRACE_DE, Charte.CREME, Identite._ri(1.3)))
	Identite._poser(scene, hasard, 80, 3.1, 37.5, 2.6, "droite")
	module.remplir(app, scene)
