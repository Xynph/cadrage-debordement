extends RefCounted
## Club › Notre jeu avant le premier match de championnat (refonte du 01/01/2027, accord de Léo) : le conseil n'a encore
## rien à juger, la page montre donc ce qui se règle et ce qui vient. Notre plan de jeu et ce que notre XV vaut dans chaque
## style (lettre du staff, comme Effectif › Style de jeu), le prochain match, puis ce que le conseil regardera : six
## familles à « ? ». Ses priorités ne sont pas dévoilées avant son premier avis. Lecture seule.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Style = preload("res://ui/style_lecture.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Office = preload("res://ui/immersive08/office.gd")

## Familles et chiffres que le conseil suivra (mêmes noms que l'avis rempli, native/engine/conseil-jeu.cjs).
const FAMILLES := [
	["Plan de jeu", "tactic", ["Victoires", "Écart de points"]],
	["Conquête", "people", ["Mêlées gagnées", "Touches gagnées", "Possession"]],
	["Spectacle", "star", ["Essais par match", "Matchs à 4 essais"]],
	["Attaque", "ball", ["Points marqués", "Entrées dans les 22 m", "Territoire", "Réussite au but"]],
	["Défense", "shield", ["Points encaissés", "Essais encaissés", "Pénalités concédées", "Cartons jaunes"]],
	["Formation", "school", ["Jeunes titulaires"]],
]

static func construire(app: Control, panneau: Control) -> void:
	_plan(app, _carte(panneau, Rect2(0, 0, 1112, 470), "NOTRE PLAN DE JEU", "ConseilJeuAttentePlan"))
	var prochain: Dictionary = load("res://ui/immersive08/office_bureau_socle.gd").prochain_match(app.model)
	var officiel := premier_championnat(app.model)
	_match(app, _carte(panneau, Rect2(1136, 0, 1112, 470), "PROCHAIN MATCH", "ConseilJeuAttenteMatch"), prochain)
	_conseil(app, _carte(panneau, Rect2(0, 494, 2248, 536), "", "ConseilJeuAttenteConseil"), officiel)

static func _carte(parent: Control, zone: Rect2, titre: String, id: String) -> Panel:
	var carte := D.rect(parent, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = id
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	if not titre.is_empty(): D.text(carte, 28, 54, titre, 30, Charte.IVOIRE, 800, zone.size.x - 56).add_theme_font_override("font", Charte.TITRE_FICHE)
	return carte

## Première rencontre de championnat encore à jouer : celle après laquelle le conseil rendra son premier avis.
static func premier_championnat(model: Dictionary) -> Dictionary:
	for f: Variant in model.get("calendar", []):
		if f is Dictionary and not f.get("played", false) and str(f.get("phase", "")) == "league": return f
	return {}

# --- Notre plan -----------------------------------------------------------------------------------------------------------

static func _plan(app: Control, carte: Control) -> void:
	var plan := Style.plan(app.model)
	var s := Style.style(plan)
	Notation.pastille(carte, 28, 150, Style.lettre_style(app.model, plan), 124, "ConseilJeuAttenteLettre")
	D.text(carte, 180, 156, str(s.nom).to_upper(), 54, s.couleur, 800, 560).add_theme_font_override("font", Charte.TITRE_FICHE)
	D.text(carte, 182, 196, "Notre XV dans ce style", 22, Charte.IVOIRE_2, 600, 500, HORIZONTAL_ALIGNMENT_LEFT, true)
	var defense := ""
	var tactique: Dictionary = app.model.get("tactics", {})
	for o: Variant in tactique.get("defenses", []):
		if o is Dictionary and str(o.get("id", "")) == str(tactique.get("defense", "")): defense = str(o.get("label", ""))
	if not defense.is_empty():
		Pastilles.poser_a_droite(carte, Pastilles.pastille("Défense · " + defense, Pastilles.VIOLET, "shield", "", 21, "ConseilJeuPlan_defense", func(): app._navigate("Plan de jeu")), 1084, 30)
	# Les trois autres styles : ce que le même XV y vaudrait.
	var autres: Array = Style.STYLES.filter(func(x: Dictionary): return x.id != plan)
	var l := (1112.0 - 56.0 - 2.0 * 14.0) / 3.0
	for i in autres.size():
		var a: Dictionary = autres[i]
		var bloc := D.rect(carte, Rect2(28 + i * (l + 14), 240, l, 96), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		bloc.name = "ConseilJeuAttenteStyle_" + str(a.id)
		bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.rect(bloc, Rect2(8, 90, l - 16, 6), a.couleur, 3)
		Notation.pastille(bloc, 18, 46, Style.lettre_style(app.model, a.id), 56, "ConseilJeuAttenteLettre_" + str(a.id))
		D.text(bloc, 92, 56, str(a.nom).to_upper(), 27, a.couleur, 800, l - 104).add_theme_font_override("font", Charte.TITRE_FICHE)
	var b := Button.new()
	b.name = "ConseilJeuAttenteRegler"
	b.text = "Régler le plan de jeu"
	# Page du Club : aucun or (Continuer porte le seul aplat doré), le bouton est une pilule pleine ivoire.
	C.style_bouton_ivoire_plein(b, 25)
	for etat in ["normal", "hover", "pressed", "focus"]:
		var fond := b.get_theme_stylebox(etat).duplicate() as StyleBoxFlat
		fond.bg_color = Charte.PAPIER_SURVOL if etat in ["hover", "pressed"] else Charte.IVOIRE
		if etat == "focus":
			fond.border_color = Charte.VERT_FRANC
			fond.set_border_width_all(3)
		b.add_theme_stylebox_override(etat, fond)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): app._navigate("Plan de jeu"))
	carte.add_child(b)
	D.place(b, Rect2(28, 372, 440, 68))

# --- Prochain match -------------------------------------------------------------------------------------------------------

static func _match(app: Control, carte: Control, f: Dictionary) -> void:
	if f.is_empty():
		D.text(carte, 28, 130, "Calendrier à venir", 26, Charte.IVOIRE_2, 600, 900)
		return
	var domicile: Dictionary = f.get("home", {})
	var exterieur: Dictionary = f.get("away", {})
	for duo: Array in [[domicile, 190.0], [exterieur, 922.0]]:
		_blason(app, carte, duo[0], Rect2(duo[1] - 74, 84, 148, 148), "ConseilJeuAttenteClub" + str(duo[0].get("id", "")))
		var nom := D.text(carte, duo[1], 276, G.club_name(duo[0]), 29, Charte.IVOIRE, 700, 350, HORIZONTAL_ALIGNMENT_CENTER)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var Transfert: Script = load("res://ui/immersive08/transfert_kit.gd")
	var jours: int = Transfert.jours_avant(app, f.get("date"))
	var compte := "J-%d" % jours if jours > 1 else "DEMAIN" if jours == 1 else "AUJOURD’HUI" if jours == 0 else "VS"
	D.text(carte, 556, 168, compte, 70, Charte.IVOIRE, 800, 360, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_FICHE)
	D.text(carte, 556, 212, P.fixture_date(f), 23, Charte.IVOIRE, 600, 400, HORIZONTAL_ALIGNMENT_CENTER)
	var amical: bool = load("res://ui/immersive08/office_bureau_socle.gd").est_amical(app.model, f)
	D.text(carte, 556, 246, "Match amical" if amical else Office.fixture_competition(app.model, f), 21, Charte.IVOIRE_2, 600, 380, HORIZONTAL_ALIGNMENT_CENTER)
	var lieu := P.fixture_venue(f)
	if not lieu.is_empty(): D.text(carte, 556, 310, lieu, 22, Charte.IVOIRE_2, 600, 1000, HORIZONTAL_ALIGNMENT_CENTER)
	D.line(carte, Vector2(28, 342), Vector2(1084, 342), Charte.FILET)
	_ensuite(app, carte, f)

## Les trois rencontres qui suivent, écusson, adversaire et date.
static func _ensuite(app: Control, carte: Control, prochain: Dictionary) -> void:
	var suite: Array = load("res://ui/amicaux.gd").avec(app.model, app.model.get("calendar", [])).filter(func(f: Variant):
		return f is Dictionary and not f.get("played", false) and f.get("id") != prochain.get("id") and str(f.get("date", "")) > str(prochain.get("date", "")))
	var l := 1056.0 / 3.0
	for i in mini(3, suite.size()):
		var f: Dictionary = suite[i]
		var adversaire := Office.fixture_opponent(app.model, f)
		var x := 28.0 + i * l
		_blason(app, carte, adversaire, Rect2(x, 366, 72, 72), "ConseilJeuAttenteEnsuite_%d" % i)
		var nom := D.text(carte, x + 84, 396, G.club_name(adversaire), 24, Charte.IVOIRE, 700, l - 96)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lieu: String = {"home": "domicile", "away": "extérieur", "neutral": "terrain neutre"}.get(P.fixture_location_kind(f, app.model.club.id), "")
		var jour: String = load("res://ui/immersive08/transfert_kit.gd").date_courte(f.get("date"))
		D.text(carte, x + 84, 428, jour + (" · " + lieu if not lieu.is_empty() else ""), 20, Charte.IVOIRE_2, 600, l - 96)

static func _blason(app: Control, parent: Control, club: Dictionary, zone: Rect2, id: String) -> void:
	var image: Control = G.crest(club, C.px(zone.size.x), 7.5)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)
	if club.get("id") == null: return
	load("res://ui/immersive08/petites_pieces.gd").rendre_cliquable(image, zone.size, func(): load("res://ui/immersive08/transfert_kit.gd").ouvrir_club(app, club.id), id, G.club_name(club), "", Charte.RAYON_CARTE)

# --- Le conseil ------------------------------------------------------------------------------------------------------------

static func _conseil(app: Control, carte: Control, officiel: Dictionary) -> void:
	var president: Dictionary = load("res://ui/immersive08/organigramme_donnees.gd").president(app).p.duplicate()
	president["portraitRole"] = "staff"
	load("res://ui/immersive08/office_priorites_groupe.gd")._portrait_cercle(carte, Rect2(103, 36, 194, 194), president, Charte.VERT_CLAIR)
	var nom := str(president.get("name", ""))
	D.text(carte, 200, 282, "Le président" if nom == "Président" else Kit.casse(nom), 31, Charte.IVOIRE, 700, 380, HORIZONTAL_ALIGNMENT_CENTER)
	if nom != "Président": D.text(carte, 200, 316, "Président", 22, Charte.IVOIRE_2, 600, 380, HORIZONTAL_ALIGNMENT_CENTER)
	D.line(carte, Vector2(55, 346), Vector2(345, 346), Charte.FILET)
	D.text(carte, 200, 388, "Son premier avis", 22, Charte.IVOIRE_2, 600, 380, HORIZONTAL_ALIGNMENT_CENTER)
	var apres := "après notre premier match"
	if not officiel.is_empty(): apres = "après " + G.club_name(Office.fixture_opponent(app.model, officiel))
	var l := D.text(carte, 200, 426, apres, 26, Charte.VERT_CLAIR, 700, 360, HORIZONTAL_ALIGNMENT_CENTER, true)
	l.name = "ConseilJeuVide"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.size.y = C.px(90)
	D.text(carte, 396, 60, "CE QUE LE CONSEIL REGARDERA", 30, Charte.IVOIRE, 800, 1200).add_theme_font_override("font", Charte.TITRE_FICHE)
	var large := (2248.0 - 396.0 - 28.0 - 5.0 * 14.0) / 6.0
	for i in FAMILLES.size():
		var f: Array = FAMILLES[i]
		var bloc := D.rect(carte, Rect2(396 + i * (large + 14), 88, large, 420), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		bloc.name = "ConseilJeuAttenteFamille_%d" % i
		bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var image := C.icon(str(f[1]), 34, Charte.IVOIRE)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bloc.add_child(image)
		D.place(image, Rect2(20, 22, 34, 34))
		D.text(bloc, 66, 49, str(f[0]), 27, Charte.IVOIRE, 700, large - 76)
		Notation.pastille(bloc, (large - 104.0) / 2.0, 138, -1, 104, "ConseilJeuAttenteNote_%d" % i)
		var y := 236.0
		for chiffre: String in f[2]:
			D.line(bloc, Vector2(20, y - 24), Vector2(large - 20, y - 24), Charte.FILET)
			D.text(bloc, 16, y + 9, chiffre, 21, Charte.IVOIRE_2, 600, large - 22, HORIZONTAL_ALIGNMENT_LEFT, true)
			y += 50.0
