extends RefCounted
## Sous-pages de l'Accueil (« jamais de petite fenêtre » : un clic change d'écran) : Paramètres, Crédits et Mes carrières
## remplacent les anciennes fenêtres. Elles se montrent dans l'écran d'accueil (même photo, même voile) avec « ← Accueil »
## et Échap pour revenir. Depuis la création, Paramètres utilise cette même page et rend la main à l'étape d'origine.
## Exemple : `Pages.ouvrir(app, "credits")` ouvre les crédits ; `Pages.fermer(app)` revient au menu principal.
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const Credits = preload("res://ui/credits_view.gd")
const Entry = preload("res://ui/entry_screens.gd")
const Lecture = preload("res://ui/management_state.gd")
const Apercu = preload("res://ui/creation_options/kit.gd")
const Preferences = preload("res://ui/preferences_dialog.gd")
const Club = preload("res://ui/club_views.gd")
const META := "accueil_sub"
const RETOUR_CREATION := "creation_parametres"
const TITRES := {"parametres": "Paramètres", "credits": "Crédits et licences", "carrieres": "Mes carrières"}

## Retour au menu : Échap, sans autre effet sur l'écran.
class Echap extends Node:
	var retour: Callable
	func _unhandled_key_input(event: InputEvent) -> void:
		var touche := event as InputEventKey
		if touche != null and touche.pressed and not touche.echo and touche.keycode == KEY_ESCAPE and retour.is_valid():
			get_viewport().set_input_as_handled()
			retour.call()

static func courante(app: Control) -> String:
	if depuis_creation(app): return "parametres"
	var quoi := str(app.get_meta(META, ""))
	return quoi if TITRES.has(quoi) else ""

static func depuis_creation(app: Control) -> bool:
	return app.route == "Création" and app.has_meta(RETOUR_CREATION)

static func ouvrir_depuis_creation(app: Control) -> void:
	if app.route != "Création" or depuis_creation(app): return
	var options: bool = app.root_content.find_child("CreationCareerOptions", true, false) != null
	app.set_meta(RETOUR_CREATION, {
		"etape": "Carrière" if options else "Club",
		"lecture": Lecture.reading_controls(app),
		"fichier": app.pack_manager.selected_id("creation"),
	})
	app.set_meta(Preferences.META_ONGLET_ACCUEIL, Preferences.ONGLET_IDENTITES)
	app._render()

static func ouvrir(app: Control, quoi: String, identites: bool = false) -> void:
	if quoi == "parametres":
		app.set_meta(Preferences.META_ONGLET_ACCUEIL, Preferences.ONGLET_IDENTITES if identites else "")
	app.set_meta(META, quoi)
	app._render()

static func fermer(app: Control) -> void:
	app.pack_manager.fermer_selecteur_accueil()
	if depuis_creation(app):
		var origine: Dictionary = app.get_meta(RETOUR_CREATION)
		app.remove_meta(RETOUR_CREATION)
		var club := int(app.management_ui.get(Entry.CREATION_SELECTION, -1))
		var catalogue: Array = app.pack_manager.creation_catalogue()
		if club >= 0 and not catalogue.any(func(c: Dictionary) -> bool: return int(c.id) == club and bool(c.get("playable", true))):
			app.management_ui.erase(Entry.CREATION_SELECTION)
			app.management_ui.erase(Entry.CREATION_STEP)
			app.selected_club = 0
		if str(origine.fichier) != app.pack_manager.selected_id("creation"):
			for cle in [Apercu.PREVIEW_REQUESTED, Apercu.PREVIEW_FAILED, Apercu.PREVIEW_CACHE]: app.management_ui.erase(cle)
		app._render()
		retablir_lecture_creation(app, origine.lecture)
		return
	if app.has_meta(META): app.remove_meta(META)
	app._render()

## Le nouvel aperçu du club peut redessiner la page avant la fin de sa mise en place.
static func retablir_lecture_creation(app: Control, lecture: Dictionary) -> void:
	var page: Control = app.root_content
	var arbre := app.get_tree()
	page.set_meta("creation_lecture", lecture)
	await arbre.process_frame
	await arbre.process_frame
	if not is_instance_valid(app) or not is_instance_valid(page) or page != app.root_content: return
	page.remove_meta("creation_lecture")
	Lecture.restore_reading_controls(app, page, lecture)

## Nouvelle carrière alors qu'une autre est en cours : l'ancienne est rangée dans « Mes carrières », puis le choix du club s'ouvre.
static func nouvelle_carriere(app: Control) -> void:
	if app.waiting: return
	app.bridge.career_slots_changed.connect(func(_slots: Dictionary):
		liberer(app)
		if app.bridge.last_response_ok: Entry.begin_creation(app, true), CONNECT_ONE_SHOT)
	app._command("career_slots", {"action": "new"})

## Sans carrière, le moteur répond « career_slots » sans modèle : l'attente de l'application ne se lèverait jamais.
static func liberer(app: Control) -> void:
	if app.waiting and str(app.last_command) == "career_slots" and app.bridge.last_response_ok: app.waiting = false

static func remplir(app: Control, page: Control, quoi: String) -> void:
	if quoi == "credits":
		_credits(app, page)
		return
	if quoi == "carrieres":
		_carrieres(app, page)
		return
	var marge := MarginContainer.new()
	marge.name = "AccueilSousPage_" + quoi
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_theme_constant_override("margin_left", C.px(128))
	marge.add_theme_constant_override("margin_right", C.px(128))
	marge.add_theme_constant_override("margin_top", C.px(96))
	marge.add_theme_constant_override("margin_bottom", C.px(96))
	page.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var colonne := C.v(16)
	marge.add_child(colonne)
	var retour := Button.new()
	retour.name = "AccueilRetour"
	retour.text = "← Accueil"
	if depuis_creation(app):
		var origine: Dictionary = app.get_meta(RETOUR_CREATION)
		retour.text = "← " + str(origine.etape)
	retour.focus_mode = Control.FOCUS_ALL
	retour.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	retour.pressed.connect(func(): fermer(app))
	C.style_bouton_lien(retour, 24, true)
	colonne.add_child(retour)
	var titre := Label.new()
	titre.text = str(TITRES[quoi]).to_upper()
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.add_theme_font_size_override("font_size", C.font_px(72))
	titre.add_theme_color_override("font_color", Charte.IVOIRE)
	colonne.add_child(titre)
	var surface := PanelContainer.new()
	surface.name = "AccueilSurface"
	surface.set_meta("immersive_style_applied", true)
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(Charte.PANNEAU, .96)
	fond.set_corner_radius_all(Charte.RAYON_PANNEAU)
	for bord in ["left", "right", "top", "bottom"]: fond.set("content_margin_" + bord, C.px(32))
	surface.add_theme_stylebox_override("panel", Charte.ombrer(fond))
	C.fill(surface, true)
	colonne.add_child(surface)
	surface.add_child(Preferences.page(app, app.user_preferences, true))
	if not depuis_creation(app):
		var echap := Echap.new()
		echap.retour = func(): fermer(app)
		page.add_child(echap)
	retour.ready.connect(func(): (func(): if is_instance_valid(retour) and retour.is_inside_tree(): retour.grab_focus()).call_deferred(), CONNECT_ONE_SHOT)

## Le générique prend tout l'écran d'accueil ; « Retour » et Échap ramènent au menu.
static func _credits(app: Control, page: Control) -> void:
	var generique: Control = Credits.new()
	generique.name = "AccueilSousPage_credits"
	generique.nom_retour = "AccueilRetour"
	generique.retour = func(): fermer(app)
	if app.user_preferences != null: generique.en_lecture = not app.user_preferences.data.reduced_motion
	page.add_child(generique)

static func _carrieres(app: Control, page: Control) -> void:
	var cadre := Control.new()
	cadre.name = "AccueilSousPage_carrieres"
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(cadre)
	cadre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cadre.add_child(Carrieres.new(app))

## « Mes carrières » de l'Accueil : l'écran « Reprendre » du menu de la carrière (career_slots_view.gd), dans la page. Sans
## carrière ouverte, la dernière rangée prend la grande place ; sans aucune carrière, le départ : Nouvelle carrière, Importer,
## et quelques clubs à prendre (un clic mène à la création, ce club déjà choisi).
class Carrieres extends "res://ui/career_slots_view.gd":
	const CLUBS_SEULS := 6
	const CLUBS_A_COTE := 3
	## Départ demandé (club choisi, {} pour aucun), gardé sur l'application : la carrière rangée redessine toute la page
	## avant la réponse, c'est donc souvent une autre page que celle du clic qui ouvre la création.
	const DEPART := "accueil_nouvelle_carriere"

	func _init(app: Control) -> void:
		_app = app
		dans_accueil = true
		name = "AccueilCarrieres"

	func _ready() -> void:
		super._ready()
		# Page reconstruite par la réponse « career_slots » elle-même : la liste reçue est à jour. La redemander relançait une
		# réponse, donc une reconstruction, sans fin quand une carrière est ouverte ; un clic (Supprimer) tombait alors à côté.
		if str(_app.last_command) == "career_slots" and _app.bridge.last_response_ok and not _app.bridge.career_slots.is_empty(): return
		_app._command("career_slots", {"action": "list"})

	func _pages() -> GDScript: return load("res://ui/immersive08/accueil_pages.gd")

	func _on_slots(slots: Dictionary) -> void:
		_pages().liberer(_app)
		if not _app.has_meta(DEPART) or not _app.bridge.last_response_ok:
			super._on_slots(slots)
			return
		var club: Dictionary = _app.get_meta(DEPART)
		_app.remove_meta(DEPART)
		Entry.preparer_creation(_app, true)
		if not club.is_empty():
			_app.club_division = str(club.get("division", ""))
			_app.selected_club = int(club.id)
			_app.management_ui[Entry.CREATION_SELECTION] = int(club.id)
		_app._navigate("Création")

	func _on_failure(message: String) -> void:
		if _app.has_meta(DEPART): _app.remove_meta(DEPART)
		super._on_failure(message)

	## Carrière rouverte : la réponse du moteur a déjà changé d'écran.
	func _partie_ouverte(_action: String) -> void:
		pass

	func _start_new() -> void:
		_partir({})

	func _partir(club: Dictionary) -> void:
		if _app.waiting or not _pending.is_empty(): return
		_app.set_meta(DEPART, club)
		super._start_new()

	func _fermer() -> void:
		if _pending.is_empty(): _pages().fermer(_app)

	## La carrière s'ouvre : un second clic pendant le changement d'écran ne fait plus rien.
	func _reprendre() -> void:
		for bouton in find_children("*", "Button", true, false): (bouton as Button).disabled = true
		_app._navigate("Réception")

	func _nom_retour() -> String: return "AccueilRetour"
	func _mot_retour() -> String: return "←  Accueil"

	func _vide() -> bool:
		var slots: Dictionary = _app.bridge.career_slots
		return not slots.is_empty() and _actuelle().is_empty() and (slots.get("saved", []) as Array).is_empty()

	func _en_vedette() -> Dictionary:
		var rangees: Array = _app.bridge.career_slots.get("saved", [])
		return rangees[0] if _actuelle().is_empty() and not rangees.is_empty() else {}

	func _titre_autres(rangees: Array) -> String:
		return super._titre_autres(rangees) if not rangees.is_empty() else "UN AUTRE DÉPART"

	func _sans_autres(colonne: VBoxContainer) -> void:
		colonne.add_child(_espace(16))
		_clubs(colonne, CLUBS_A_COTE)

	func _droite(colonne: VBoxContainer) -> void:
		if not _vide():
			super._droite(colonne)
			return
		var tete := C.h(16)
		colonne.add_child(tete)
		var icone := C.icon("shield", 32, Charte.IVOIRE)
		icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tete.add_child(icone)
		tete.add_child(_texte("UN CLUB POUR COMMENCER", 50, Charte.IVOIRE, Charte.TITRE_FICHE))
		colonne.add_child(_espace(16))
		colonne.add_child(C.rule())
		colonne.add_child(_espace(16))
		_clubs(colonne, CLUBS_SEULS)
		_pied(colonne)

	## Aucune carrière : le départ, avec ce que le monde propose vraiment.
	func _sans_carriere(colonne: VBoxContainer, largeur: float) -> void:
		if not _vide(): return
		colonne.add_child(_pastille("Première carrière", Charte.OR, 19, .2))
		colonne.add_child(_espace(8))
		var taille := 146.0
		while taille > 56.0 and Charte.TITRE_FICHE.get_string_size("UNE SAISON À ÉCRIRE", HORIZONTAL_ALIGNMENT_LEFT, -1, C.px(taille)).x > largeur: taille -= 4.0
		var titre := _texte("UNE SAISON À ÉCRIRE", taille, Charte.IVOIRE, Charte.TITRE_FICHE)
		titre.name = "CareerSlotsCurrentName"
		colonne.add_child(titre)
		colonne.add_child(_espace(32))
		var jouables := _jouables()
		if not jouables.is_empty():
			var divisions := {}
			for club: Dictionary in jouables: divisions[str(club.get("division", ""))] = true
			var base: Dictionary = _app.pack_manager.database("creation")
			var joueurs := int(base.get("startingPlayerCount", base.get("playerCount", 0)))
			var chiffres := [["Clubs à diriger", str(jouables.size())], ["Championnats", str(divisions.size())]]
			if joueurs > 0: chiffres.append(["Joueurs en club", G.euros(joueurs).trim_suffix(" €")])
			colonne.add_child(_monde(chiffres))
			colonne.add_child(_espace(36))
		var bas := C.h(22)
		colonne.add_child(bas)
		var commencer := _bouton_or("CareerSlotsNew", "Nouvelle carrière", _start_new)
		Ferme.occupe(commencer, _app.waiting or not _pending.is_empty())
		bas.add_child(commencer)
		var importer := _contour("CareerSlotsImport", "Importer une carrière", func(): _app.open_file(true))
		importer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bas.add_child(importer)

	func _monde(chiffres: Array) -> PanelContainer:
		var cadre := PanelContainer.new()
		cadre.name = "CareerSlotsWorld"
		cadre.set_meta("immersive_style_applied", true)
		var style := C.box(Color(Charte.PANNEAU, .86), Color(Charte.IVOIRE, .14), 18, 0)
		style.content_margin_top = C.px(24)
		style.content_margin_bottom = C.px(24)
		cadre.add_theme_stylebox_override("panel", style)
		var ligne := C.h(0)
		cadre.add_child(ligne)
		for i in chiffres.size():
			_cellule(ligne, str(chiffres[i][0]), "CareerSlotsWorld%d" % i, i < chiffres.size() - 1).add_child(_texte(str(chiffres[i][1]), 50, Charte.IVOIRE, Charte.TITRE_EXTRA))
		return cadre

	func _jouables() -> Array:
		return _app.pack_manager.creation_catalogue().filter(func(c: Dictionary) -> bool: return bool(c.get("playable", true)))

	## Un club par championnat ; d'un jour à l'autre, ce ne sont pas les mêmes.
	func _propositions(nombre: int) -> Array:
		var divisions := {}
		for club: Dictionary in _jouables():
			var division := str(club.get("division", ""))
			if not divisions.has(division): divisions[division] = []
			divisions[division].append(club)
		var cles := divisions.keys()
		var jour := int(Time.get_unix_time_from_system() / 86400.0)
		var sortie: Array = []
		for i in mini(nombre, cles.size()):
			var clubs: Array = divisions[cles[(jour + i) % cles.size()]]
			sortie.append(clubs[(jour * 7 + i) % clubs.size()])
		return sortie

	func _clubs(colonne: VBoxContainer, nombre: int) -> void:
		var pile := C.v(12)
		pile.name = "CareerSlotsClubs"
		colonne.add_child(pile)
		for club: Dictionary in _propositions(nombre): pile.add_child(_club_ligne(club))

	func _club_ligne(club: Dictionary) -> Button:
		var bouton := Button.new()
		bouton.name = "CareerSlotsClub_%d" % int(club.id)
		bouton.focus_mode = Control.FOCUS_ALL
		bouton.custom_minimum_size.y = C.px(136)
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.accessibility_name = "Nouvelle carrière avec " + G.club_name(club)
		bouton.set_meta("style_charte", true)
		for look in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := C.box(Color(Charte.IVOIRE, .08 if look in ["hover", "pressed"] else .035), Charte.IVOIRE if look == "focus" else Color.TRANSPARENT, 12, 0)
			style.shadow_size = 0
			if look == "focus": style.set_border_width_all(2)
			bouton.add_theme_stylebox_override(look, style)
		bouton.disabled = _app.waiting or not _pending.is_empty()
		bouton.pressed.connect(_partir.bind(club))
		var marge := MarginContainer.new()
		marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for bord in ["left", "right"]: marge.add_theme_constant_override("margin_" + bord, C.px(24))
		bouton.add_child(marge)
		var ligne := C.h(24)
		marge.add_child(ligne)
		var blason := G.crest(club, C.px(96))
		blason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(blason)
		var pile := C.v(8)
		pile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		C.fill(pile)
		ligne.add_child(pile)
		var nom := G.club_name(club).to_upper()
		var taille := 38.0
		while taille > 22.0 and Charte.TITRE_FICHE.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, C.px(taille)).x > C.px(COLONNE - 260): taille -= 2.0
		pile.add_child(_texte(nom, taille, Charte.IVOIRE, Charte.TITRE_FICHE))
		var division := str(club.get("division", ""))
		var titre := str(_app.pack_manager.competition(division, "creation").get("name", Club.competition_name(division)))
		pile.add_child(_pastille(titre, _couleur_division(titre), 18))
		var fleche := C.icon("arrow", 30, Charte.IVOIRE_2)
		fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(fleche)
		_transparent(bouton)
		return bouton
