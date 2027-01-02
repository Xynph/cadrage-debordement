extends RefCounted
## Composition lisible au premier regard (02/01/2027) : ce qui manque à la feuille en mots du club, les deux choix d'une
## feuille entièrement vide (posés sur le terrain) et l'échelle des lettres du niveau. Lecture seule du modèle : rien n'est
## jamais rempli sans un clic, la proposition de Gabi est la commande `auto_lineup` de « Proposition du staff ».
## Exemple : `Aide.bilan(app).phrase` → « 2 blessés à remplacer ».
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Visages = preload("res://ui/immersive08/tactics_visages.gd")
const Rebours = preload("res://ui/rebours_match.gd")
const Ferme = preload("res://ui/ferme.gd")
const PortraitGabi = preload("res://guide/coach_portrait.gd")

## Poste de chaque numéro, avec son article (« Il manque un talonneur »).
const POSTES := ["un pilier gauche", "un talonneur", "un pilier droit", "un deuxième ligne", "un deuxième ligne", "un troisième ligne aile",
	"un troisième ligne aile", "un numéro 8", "un demi de mêlée", "un demi d’ouverture", "un ailier", "un centre", "un centre", "un ailier", "un arrière"]

# --- Ce qui manque -----------------------------------------------------------------------------------------------------

static func _pluriel(n: int, un: String, plusieurs: String) -> String:
	return un if n == 1 else plusieurs % n

static func _nombre(valeur: Variant) -> float:
	return float(valeur) if valeur is int or valeur is float else 0.0

## {vides: [places], remplacer: [places], phrase, court, detail} ; phrase vide quand rien ne manque.
static func bilan(app: Control) -> Dictionary:
	var vides: Array[int] = []
	var remplacer: Array[int] = []
	var blesses := 0
	var suspendus := 0
	var detail: PackedStringArray = []
	for index in 23:
		var person := Selection.occupant(app.model, index)
		if person.is_empty():
			vides.append(index)
			continue
		if not Selection.a_remplacer(app.model, index): continue
		remplacer.append(index)
		var raison := "absent"
		if _nombre(person.get("injury")) > 0:
			blesses += 1
			raison = "blessé"
		elif _nombre(person.get("suspension")) > 0:
			suspendus += 1
			raison = "suspendu"
		detail.append("n° %d · %s, %s" % [index + 1, Kit.casse(str(person.get("name", "")), true), raison])
	var n := remplacer.size()
	var qui := ["", ""]
	if n > 0:
		if blesses == n: qui = ["1 blessé", "%d blessés"]
		elif suspendus == n: qui = ["1 suspendu", "%d suspendus"]
		elif blesses == 0 and suspendus == 0: qui = ["1 absent", "%d absents"]
		else: qui = ["1 joueur", "%d joueurs"]
	var phrase := ""
	var court := ""
	if n > 0 and vides.is_empty():
		court = _pluriel(n, qui[0], qui[1])
		phrase = court + " à remplacer"
	elif n > 0:
		phrase = "%s à remplacer, %s" % [_pluriel(n, qui[0], qui[1]), _pluriel(vides.size(), "1 place vide", "%d places vides")]
		court = "%d places à revoir" % (n + vides.size())
	elif vides.size() == 23:
		phrase = "Feuille vide"
		court = phrase
	elif not vides.is_empty():
		phrase = _il_manque(app.model, vides)
		court = _pluriel(vides.size(), "1 place vide", "%d places vides")
	return {"vides": vides, "remplacer": remplacer, "phrase": phrase, "court": court, "detail": "\n".join(detail)}

static func _il_manque(model: Dictionary, vides: Array[int]) -> String:
	if vides.size() == 1:
		var place := vides[0]
		# Le banc hors première ligne couvre plusieurs postes : « un remplaçant » suffit.
		if place >= 18: return "Il manque un remplaçant"
		var numero := Selection.number(model, place)
		if numero < 1: return "Il manque un remplaçant"
		return "Il manque " + str(POSTES[numero - 1]) + (" remplaçant" if place >= 15 else "")
	if vides.all(func(i: int): return i < 15): return "Il manque %d titulaires" % vides.size()
	if vides.all(func(i: int): return i >= 15): return "Il manque %d remplaçants" % vides.size()
	return "Il manque %d joueurs" % vides.size()

# --- Feuille entièrement vide : deux choix sur le terrain ---------------------------------------------------------------

static func _cle(app: Control) -> String:
	var rencontre := Rebours.rencontre(app.model)
	return str(rencontre.get("date", "")) + "|" + str(rencontre.get("id", ""))

## Le manager a choisi de composer lui-même pour ce match : les deux choix ne reviennent pas.
static func je_compose(app: Control) -> void:
	Selection.state(app).compose_seul = _cle(app)

static func choix_visible(app: Control) -> bool:
	if Selection.nation(app) or not (Selection.editable(app) or app.waiting) or not app._live().is_empty(): return false
	if str(app.model.get("meta", {}).get("feuilleMode", "")) == "staff": return false
	var places: Array = app.model.get("selection", {}).get("slots", [])
	if places.is_empty() or places.any(func(p: Dictionary): return p.get("playerId") != null): return false
	return str(Selection.state(app).get("compose_seul", "")) != _cle(app)

## Les deux choix s'effacent le temps d'un glisser : un joueur peut être posé partout sur le terrain.
class Choix extends Control:
	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_BEGIN: visible = false
		elif what == NOTIFICATION_DRAG_END: visible = true

static func choix(app: Control, page: Control, terrain: Rect2, commencer: Callable) -> void:
	if not choix_visible(app): return
	var bloc := Choix.new()
	bloc.name = "TacticsChoixVide"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(bloc)
	D.place(bloc, terrain)
	D.rect(bloc, Rect2(Vector2.ZERO, terrain.size), Color(Charte.ENCRE, .5))
	var w := minf(660.0, terrain.size.x - 60.0)
	var h := 398.0
	var carte := D.rect(bloc, Rect2((terrain.size.x - w) / 2.0, (terrain.size.y - h) / 2.0 + 6.0, w, h), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "TacticsChoixCarte"
	carte.mouse_filter = Control.MOUSE_FILTER_STOP
	var titre := D.text(carte, w / 2.0, 58, "QUI COMPOSE L’ÉQUIPE ?", 34, Charte.IVOIRE, 800, w - 40, HORIZONTAL_ALIGNMENT_CENTER)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "TacticsChoixTitre"
	_bouton(app.model, carte, Rect2(28, 86, w - 56, 148), "Gabi propose, je corrige", "Vingt-trois noms, que tu changes à ta guise", true, "TacticsChoixGabi", app.waiting, func():
		Selection.state(app).vue = "feuille"
		app._command("auto_lineup"))
	_bouton(app.model, carte, Rect2(28, 252, w - 56, 116), "Je compose moi-même", "Poste par poste, du pilier gauche au banc", false, "TacticsChoixSeul", app.waiting, func():
		je_compose(app)
		commencer.call(0))

static func _bouton(model: Dictionary, carte: Control, zone: Rect2, texte: String, suite: String, dore: bool, id: String, occupe: bool, action: Callable) -> void:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = texte
	b.accessibility_description = suite
	Ferme.occupe(b, occupe)
	var fonds := {"normal": Charte.DORE, "hover": Charte.DORE.lightened(.12), "pressed": Charte.DORE.darkened(.12), "disabled": Charte.DORE.darkened(.35)} if dore \
		else {"normal": Charte.PANNEAU_3, "hover": Charte.PANNEAU_3.lightened(.1), "pressed": Charte.PANNEAU_2, "disabled": Charte.PANNEAU_2}
	for look: String in fonds: b.add_theme_stylebox_override(look, C.box(fonds[look], Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	carte.add_child(b)
	D.place(b, zone)
	var encre := Charte.ENCRE if dore else Charte.IVOIRE
	var cote := zone.size.y - 12.0
	if dore:
		var gabi := PortraitGabi.new()
		gabi.name = "Gabi"
		gabi.framing = "visage"
		gabi.set_context("composition")
		b.add_child(gabi)
		D.place(gabi, Rect2(12, 12, cote, cote))
	else:
		# Le maillot du club, n° 1 : la première place à pourvoir.
		Visages.maillot(model, b, Rect2(35, (zone.size.y - 90) / 2.0, 90, 90), 1)
	var x := 160.0
	var place := zone.size.x - x - 14.0
	var taille := 31
	while taille > 22 and Charte.TITRE_FICHE.get_string_size(texte.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density > place: taille -= 1
	var l := D.text(b, x, zone.size.y / 2.0 + 2, texte.to_upper(), taille, encre, 800, place)
	l.add_theme_font_override("font", Charte.TITRE_FICHE)
	l.name = "Texte"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := D.text(b, x, zone.size.y / 2.0 + 32, suite, 18, encre if dore else Charte.IVOIRE_2, 600, place, HORIZONTAL_ALIGNMENT_LEFT, true)
	s.name = "Suite"
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE

# --- Échelle des lettres ------------------------------------------------------------------------------------------------

## « Faible E D C B A S Fort · B = nos 15 meilleurs », à droite du titre du terrain, du plus faible au plus fort.
static func echelle(app: Control, page: Control, gauche: float, droite: float, base: float) -> void:
	if Notation.en_etoiles(): return
	var rond := 27.0
	var pas := 34.0 # 3 px réels au moins entre deux ronds en petite fenêtre
	var fixe := Kit.largeur("Faible", 16) + 8.0 + 6.0 * pas + 4.0 + Kit.largeur("Fort", 16) + 4.0
	var repere := ""
	# En sélection la lettre se lit entre convoqués : pas de repère du club.
	for essai: String in ([] if Selection.nation(app) else ["B = nos 15 meilleurs", "B = notre XV"]):
		if fixe + 16.0 + Kit.largeur(essai, 16) + 4.0 <= droite - gauche:
			repere = essai
			break
	var total := fixe + (16.0 + Kit.largeur(repere, 16) + 4.0 if not repere.is_empty() else 0.0)
	if total > droite - gauche: return
	var bloc := Control.new()
	bloc.name = "TacticsEchelle"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.accessibility_name = "Niveau, du plus faible au plus fort : E, D, C, B, A, S." + (" " + repere if not repere.is_empty() else "")
	page.add_child(bloc)
	D.place(bloc, Rect2(droite - total, base - 24.0, total, 34))
	Kit.texte(bloc, 0, 23, "Faible", Charte.IVOIRE_2, Kit.largeur("Faible", 16) + 4, 16)
	var x := Kit.largeur("Faible", 16) + 8.0
	for famille in 6:
		Notation.pastille(bloc, x, 17, famille * 3 + 1, rond, "TacticsEchelle%d" % famille)
		x += pas
	Kit.texte(bloc, x + 4, 23, "Fort", Charte.IVOIRE_2, Kit.largeur("Fort", 16) + 4, 16)
	if not repere.is_empty():
		Kit.texte(bloc, x + 4 + Kit.largeur("Fort", 16) + 20, 23, repere, Charte.IVOIRE_2, Kit.largeur(repere, 16) + 4, 16).name = "TacticsEchelleRepere"
