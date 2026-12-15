extends RefCounted
## Compétitions › Calendrier : deux vues au choix, mémorisé dans le profil. « liste » = liste enrichie de la saison et colonne
## de droite ; « mois » = frise de la saison, calendrier du mois (ui/calendrier_mois.gd) et fiche du jour cliqué.
## `page` est l'écran Compétitions (competition_canvas.gd) : ses outils de lecture servent tels quels. Lecture seule.

const Socle = preload("res://ui/immersive08/competition_socle.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Link = preload("res://ui/entity_link.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const Agenda = preload("res://ui/immersive08/calendar_agenda.gd")
const CompetitionTag = preload("res://ui/competition_tag.gd")
const Bandeau = preload("res://ui/bandeau_filtres.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const Zones = preload("res://ui/immersive08/standings_zones.gd")
const Dispo = preload("res://ui/international_availability.gd")
const S = preload("res://ui/data_semantics.gd")
const CalendrierMois = preload("res://ui/calendrier_mois.gd")

const MOIS := ["JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN", "JUILLET", "AOÛT", "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE"]
const MOIS_COURTS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const JOURS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const HAUT := 150.0
const BAS := 1268.0
const FICHIER := "calendrier-vue.cfg"
const VUES := ["liste", "mois"]

# --- choix de la vue ----------------------------------------------------------------------------------------------

static func _chemin() -> String:
	var profil := OS.get_environment("CD_GODOT_DATA_DIR")
	return (profil if not profil.is_empty() else OS.get_user_data_dir()).path_join(FICHIER)

static func vue_memorisee() -> String:
	var reglage := ConfigFile.new()
	if reglage.load(_chemin()) != OK: return VUES[0]
	var vue := str(reglage.get_value("calendrier", "vue", VUES[0]))
	return vue if vue in VUES else VUES[0]

static func memoriser(vue: String) -> void:
	var reglage := ConfigFile.new()
	reglage.set_value("calendrier", "vue", vue)
	var erreur := reglage.save(_chemin())
	if erreur != OK: push_warning("Vue du calendrier non enregistrée : %d" % erreur)

static func construire(page: Control) -> void:
	var data := donnees(page)
	var dates: bool = not data.datees.is_empty()
	var vue := vue_memorisee() if dates else VUES[0]
	if dates: _bascule(page, vue)
	if vue == "mois": _vue_mois(page, data)
	else: _vue_liste(page, data)
	page.left_bottom = BAS
	page.right_bottom = BAS

static func _bascule(page: Control, vue: String) -> void:
	var x := 1790.0
	for spec: Array in [["liste", "LISTE", 140.0], ["mois", "MOIS", 140.0]]:
		var cle: String = spec[0]
		var bouton: Button = page._onglet(Rect2(x, 8, spec[2], 52), spec[1], vue == cle, func():
			memoriser(cle)
			page.app._render(false), "CalendarView_" + cle)
		bouton.set_meta("selected", vue == cle)
		x += float(spec[2]) + 8

# --- données ------------------------------------------------------------------------------------------------------

static func donnees(page: Control) -> Dictionary:
	var app: Control = page.app
	var planning: Dictionary = app.model.get("calendarPlanning") if app.model.get("calendarPlanning") is Dictionary else {}
	var today := str(planning.get("today", app.model.get("meta", {}).get("calendarToday", "")))
	if not Agenda.valid_date(today): today = ""
	var toutes: Array = Amicaux.avec(app.model, page.fixtures)
	var datees: Array = toutes.filter(func(f: Dictionary): return Agenda.valid_date(str(f.get("date", ""))))
	var competitions: Array[String] = []
	for f: Dictionary in toutes:
		var id := _competition(f)
		if not id.is_empty() and id not in competitions: competitions.append(id)
	var prochain := {}
	for f: Dictionary in datees:
		if not f.get("played", false) and (today.is_empty() or str(f.date) >= today):
			prochain = f
			break
	var dispo: Dictionary = Dispo.data(app.model)
	var fenetres: Array = []
	var brutes: Array = dispo.get("windows", []) if dispo.get("windows") is Array else []
	for w: Dictionary in brutes:
		var debut := str(w.get("from", ""))
		var fin := str(w.get("through", ""))
		if not Agenda.valid_date(debut) or not Agenda.valid_date(fin): continue
		if not fenetres.is_empty() and debut <= Agenda.shift(str(fenetres[-1].fin), 1):
			if fin > str(fenetres[-1].fin): fenetres[-1].fin = fin
		else: fenetres.append({"debut": debut, "fin": fin, "nom": str(w.get("competitionName", ""))})
	return {"today": today, "toutes": toutes, "datees": datees, "competitions": competitions, "prochain": prochain,
		"planning": planning, "dispo": dispo, "fenetres": fenetres}

static func _competition(f: Dictionary) -> String:
	return Socle._competition_id(f)

## Rencontres retenues par les filtres (état de la page).
static func _filtrees(page: Control, data: Dictionary) -> Array:
	var etat := str(page.state.get("calendar_filter", "all"))
	var competition := str(page.state.get("calendar_competition", ""))
	if competition not in data.competitions: competition = ""
	return data.toutes.filter(func(f: Dictionary):
		return (etat == "all" or bool(f.get("played", false)) == (etat == "played")) and (competition.is_empty() or _competition(f) == competition))

static func _adversaire(page: Control, f: Dictionary) -> Dictionary:
	return f.get("away", {}) if f.get("home", {}).get("id") == page.own.get("id") else f.get("home", {})

static func _rang(page: Control, club: Dictionary) -> Dictionary:
	for ligne: Dictionary in page._own_league_rows():
		if ligne.get("id") == club.get("id"): return ligne
	return {}

static func _mot_lieu(genre: String) -> String:
	return {"home": "Dom.", "away": "Ext.", "neutral": "Neutre"}.get(genre, "—")

static func _couleur_lieu(genre: String) -> Color:
	return {"home": Charte.GAIN, "away": Charte.MORAL}.get(genre, Charte.IVOIRE_2)

static func _heure(f: Dictionary) -> String:
	var heure: Variant = f.get("kickoffLocal")
	return heure if heure is String else ""

static func _jour_court(date: String) -> String:
	var info := Time.get_datetime_dict_from_datetime_string(date + "T00:00:00", true)
	return "%s %d %s" % [JOURS[int(info.get("weekday", 0))], int(date.substr(8, 2)), MOIS_COURTS[int(date.substr(5, 2)) - 1]]

## Pastilles du composant calendrier : matchs, séances du programme, rendez-vous des fenêtres internationales.
static func jours(page: Control, data: Dictionary, mois: String, compact: bool, rencontres: Array) -> Dictionary:
	var resultat := {}
	var poser := func(date: String, pastille: Dictionary):
		if not date.begins_with(mois): return
		if not resultat.has(date): resultat[date] = []
		resultat[date].append(pastille)
	for f: Dictionary in rencontres:
		var date := str(f.get("date", ""))
		if not Agenda.valid_date(date) or not date.begins_with(mois): continue
		var club := _adversaire(page, f)
		var genre: String = page._location_kind(f)
		var couleur := _couleur_lieu(genre)
		var detail := _mot_lieu(genre) + ("" if _heure(f).is_empty() else " · " + _heure(f))
		if f.get("played", false):
			var code: String = page._fixture_outcome(f)
			couleur = Socle.RESULT_TINTS.get(code, Charte.IVOIRE_2)
			detail = (code + " " if code != "—" else "") + page._score(f, page.own.get("id"))
		var pastille := {"genre": "match", "titre": G.club_name(club), "detail": detail, "couleur": couleur}
		if not compact: pastille.ecusson = G.crest(club, C.px(30))
		poser.call(date, pastille)
	if compact: return resultat
	var mois_entrainement: Script = load("res://ui/immersive08/training_mois.gd")
	for s: Variant in data.planning.get("sessions", []):
		if not s is Dictionary or not Agenda.valid_date(str(s.get("date", ""))) or not str(s.date).begins_with(mois): continue
		var kind := str(s.get("kind", ""))
		var famille: Array = mois_entrainement.FAMILLES.get(mois_entrainement.FAMILLE_DE.get(kind, "technique"))
		var icone: TextureRect = mois_entrainement.icone_seance(kind, 18)
		poser.call(str(s.date), {"genre": "seance", "titre": str(s.get("label", famille[0])), "couleur": famille[1], "texture": icone.texture})
		icone.free()
	for fenetre: Dictionary in data.fenetres:
		poser.call(str(fenetre.debut), {"genre": "rdv", "titre": "Sélections", "couleur": Charte.REPOS, "texture": C.icon_texture("flag", Charte.IVOIRE)})
	var retours := {}
	var absents: Array = data.dispo.get("players", []) if data.dispo.get("players") is Array else []
	for joueur: Dictionary in absents:
		var date := str(joueur.get("returnDate", ""))
		if Agenda.valid_date(date): retours[date] = int(retours.get(date, 0)) + 1
	for date: String in retours:
		poser.call(date, {"genre": "rdv", "titre": "Retour · %d" % retours[date], "couleur": Charte.REPOS, "texture": C.icon_texture("flag", Charte.IVOIRE)})
	return resultat

# --- petites pièces -----------------------------------------------------------------------------------------------

static func _bouton(parent: Node, zone: Rect2, texte: String, nom: String, action: Callable, taille: int = 18, fort: bool = false) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = texte
	bouton.set_meta("immersive_style_applied", true)
	C.style_bouton_contour(bouton, taille)
	for look in ["normal", "hover", "pressed", "disabled"]:
		var style := bouton.get_theme_stylebox(look).duplicate() as StyleBoxFlat
		style.content_margin_left = C.px(6)
		style.content_margin_right = C.px(6)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		if fort: style.border_color = Charte.OR
		bouton.add_theme_stylebox_override(look, style)
	if fort:
		for cle in ["font_color", "font_hover_color", "font_focus_color"]: bouton.add_theme_color_override(cle, Charte.OR)
	bouton.clip_text = true
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton

static func _pilule(parent: Node, zone: Rect2, texte: String, couleur: Color, taille: int = 18) -> Panel:
	var fond := D.rect(parent, zone, Color(couleur, .18), Charte.RAYON_PILULE)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(fond, zone.size.x / 2.0, zone.size.y / 2.0 + taille * .36, texte, taille, couleur.lightened(.15), 800, zone.size.x - 4, HORIZONTAL_ALIGNMENT_CENTER)
	return fond

## Forme récente : cinq points de couleur, du plus ancien au plus récent.
static func _forme(parent: Node, valeurs: Variant, x: float, y: float) -> void:
	var suite: Array = valeurs.slice(-5) if valeurs is Array and valeurs.size() > 5 else valeurs if valeurs is Array else []
	for i in suite.size():
		var point := D.rect(parent, Rect2(x + i * 19, y, 14, 14), Socle.RESULT_TINTS.get(str(suite[i]), Charte.IVOIRE_3), 7)
		point.name = "CalendarForm"
		point.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Filtres par compétition : un clic la retient, un second la relâche. Rend l'abscisse suivante.
static func _filtres_competitions(page: Control, data: Dictionary, parent: Control, x: float, y: float, noms: bool) -> float:
	if data.competitions.size() < 2: return x
	var courant := str(page.state.get("calendar_competition", ""))
	var large: bool = noms and not C.dense() and data.competitions.size() <= 2
	var i := 0
	for id: String in data.competitions:
		var choisi: bool = courant == id
		var nom := CompetitionTag.texte(id, page.app.model) if id == "amical" else World.short_name(id, World.name_for(page.app.model, id), page.app.model)
		var largeur := 190.0 if large else 58.0
		var bouton := _bouton(parent, Rect2(x, y, largeur, 40), nom if large else "", "CalendarCompetitionFilter_%d" % i, func():
			page.state.calendar_competition = "" if choisi else id
			page.app._render(false), 17, choisi)
		bouton.tooltip_text = nom
		bouton.accessibility_name = nom
		bouton.set_meta("selected", choisi)
		bouton.set_meta("competition_id", id)
		var logo := CompetitionTag.logo(id, page.app.model)
		if logo != null:
			bouton.icon = logo
			bouton.expand_icon = true
			bouton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if large else HORIZONTAL_ALIGNMENT_CENTER
			bouton.add_theme_constant_override("icon_max_width", C.px(30))
		elif not large: bouton.text = nom.left(3)
		x += largeur + 8
		i += 1
	return x

## Chip des convoqués et accès aux fenêtres internationales (outil commun de la page), posés à la hauteur `y`.
static func _absences(page: Control, parent: Control, x: float, y: float, droite: float) -> void:
	var calque := Control.new()
	calque.name = "CalendarAbsences"
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(calque)
	D.place(calque, Rect2(0, y - 62, parent.size.x / C.density, 120))
	page._selections_du_club(calque, x, droite)

# --- vue liste ----------------------------------------------------------------------------------------------------

static func _vue_liste(page: Control, data: Dictionary) -> void:
	var large := float(Socle.LEFT)
	var panneau := D.rect(page, Rect2(0, HAUT, large, BAS - HAUT), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "CalendarScroll"
	var compact := C.dense()
	Bandeau.poser(panneau, Rect2(8, 8, large - 16, 92), 36.0)
	var choisi := str(page.state.get("calendar_filter", "all"))
	var joues: int = data.toutes.filter(func(f: Dictionary): return f.get("played", false)).size()
	var x := 24.0
	for spec: Array in [["all", "Tous %d" % data.toutes.size(), 108.0], ["upcoming", "À jouer %d" % (data.toutes.size() - joues), 136.0], ["played", "Résultats %d" % joues, 146.0]]:
		var cle: String = spec[0]
		page._filtre(panneau, Rect2(x, 16, spec[2], 40), spec[1], choisi == cle, func():
			page.state.calendar_filter = cle
			page.app._render(false), "CalendarFilter_" + cle)
		x += float(spec[2]) + 6
	x = _filtres_competitions(page, data, panneau, x + 8, 16, true)
	_absences(page, panneau, x + 8, 16, large - 72) # le « ? » occupe les 64 dernières unités
	page._aide_calendrier(panneau)
	# Colonnes : en petite fenêtre, le stade disparaît et l'adversaire prend sa place.
	var col := {"nom": 324.0, "rang": 748.0, "forme": 838.0, "comp": 952.0} if compact else {"nom": 324.0, "rang": 612.0, "forme": 682.0, "comp": 1012.0}
	var entetes: Array = [[24, "J."], [88, "DATE"], [200, "LIEU"], [col.nom, "ADVERSAIRE"], [col.rang, "RANG"], [col.forme, "FORME"], [col.comp, "COMPÉTITION"]]
	if not compact: entetes.append([788, "STADE"])
	for spec: Array in entetes: D.text(panneau, spec[0], 90, spec[1], 15, C.MUTED, 700, 190)
	D.text(panneau, large - 28, 90, "RÉSULTAT", 15, C.MUTED, 700, 160, HORIZONTAL_ALIGNMENT_RIGHT)
	var defile := ScrollContainer.new()
	defile.name = "CalendarList"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(defile)
	D.place(defile, Rect2(2, 102, large - 4, BAS - HAUT - 110))
	var corps := Control.new()
	corps.name = "CalendarRows"
	corps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(corps)
	var visibles := _filtrees(page, data)
	var fenetres: Array = data.fenetres.duplicate() if choisi != "played" and str(page.state.get("calendar_competition", "")).is_empty() else []
	var y := 0.0
	var mois := ""
	var repere := -1.0
	var largeur := large - 20.0
	for f: Dictionary in visibles:
		var date := str(f.get("date", ""))
		var valide := Agenda.valid_date(date)
		while valide and not fenetres.is_empty() and str(fenetres[0].debut) < date:
			var fenetre: Dictionary = fenetres.pop_front()
			if str(fenetre.debut).substr(0, 7) != mois:
				mois = str(fenetre.debut).substr(0, 7)
				y = _intertitre(corps, mois, y, largeur)
			y = _ligne_fenetre(page, data, corps, fenetre, y, largeur)
		if valide and date.substr(0, 7) != mois:
			mois = date.substr(0, 7)
			y = _intertitre(corps, mois, y, largeur)
		if page._is_next(f) or f.get("id") == data.prochain.get("id") and repere < 0: repere = y
		_ligne(page, corps, f, y, largeur, col, compact)
		y += 60.0
	for fenetre: Dictionary in fenetres: y = _ligne_fenetre(page, data, corps, fenetre, y, largeur)
	if visibles.is_empty(): D.text(corps, 24, 52, "Aucune rencontre", 24, C.MUTED, 500, largeur - 48, HORIZONTAL_ALIGNMENT_LEFT, true)
	corps.custom_minimum_size = Vector2(0, C.px(maxf(y, 70.0)))
	# La liste s'ouvre sur le prochain match, avec le résultat précédent au-dessus.
	if repere > 0:
		var depart := C.px(maxf(0.0, repere - 96.0))
		(func():
			if is_instance_valid(defile): defile.scroll_vertical = depart).call_deferred()
	_colonne(page, data, compact)

static func _intertitre(corps: Control, mois: String, y: float, largeur: float) -> float:
	D.text(corps, 22, y + 28, MOIS[int(mois.substr(5, 2)) - 1], 18, Charte.OR, 800, 300)
	D.line(corps, Vector2(8, y + 35), Vector2(largeur, y + 35), Charte.FILET)
	return y + 38.0

## Bande hachurée d'une fenêtre internationale annoncée, avec l'accès aux absences.
static func _ligne_fenetre(page: Control, data: Dictionary, corps: Control, fenetre: Dictionary, y: float, largeur: float) -> float:
	var bande := Control.new()
	bande.name = "CalendarWindow_" + str(fenetre.debut)
	bande.clip_contents = true
	corps.add_child(bande)
	D.place(bande, Rect2(2, y, largeur - 4, 50))
	bande.draw.connect(func(): _hachures(bande, Rect2(Vector2.ZERO, bande.size)))
	D.text(bande, 20, 33, "%s/%s → %s/%s" % [str(fenetre.debut).substr(8, 2), str(fenetre.debut).substr(5, 2), str(fenetre.fin).substr(8, 2), str(fenetre.fin).substr(5, 2)], 19, C.IVORY, 700, 280)
	D.text(bande, 322, 33, "FENÊTRE INTERNATIONALE", 20, Charte.REPOS.lightened(.2), 800, 300)
	D.text(bande, 640, 33, str(fenetre.nom), 19, C.IVORY, 600, 420)
	_bouton(bande, Rect2(largeur - 196, 5, 180, 40), "Absences →", "CalendarWindowOpen", func(): Dispo.open(page.app))
	return y + 52.0

static func _hachures(cible: Control, zone: Rect2) -> void:
	cible.draw_rect(zone, Color(Charte.REPOS, .10))
	var pas := maxf(10.0, C.px(26))
	var x := zone.position.x - zone.size.y
	while x < zone.end.x:
		var a := Vector2(x, zone.end.y)
		var b := Vector2(x + zone.size.y, zone.position.y)
		# Trait coupé aux bords de la zone.
		if a.x < zone.position.x: a = a.lerp(b, (zone.position.x - a.x) / (b.x - a.x))
		if b.x > zone.end.x: b = a.lerp(b, (zone.end.x - a.x) / (b.x - a.x))
		if b.x > a.x: cible.draw_line(a, b, Color(Charte.REPOS, .28), maxf(2.0, C.px(7)))
		x += pas

static func _ligne(page: Control, corps: Control, f: Dictionary, y: float, largeur: float, col: Dictionary, compact: bool) -> void:
	var app: Control = page.app
	var id := str(f.get("id", y))
	var fid := id.validate_node_name()
	var club := _adversaire(page, f)
	var joue: bool = f.get("played", false)
	var suivant: bool = page._is_next(f)
	var amical := str(f.get("competitionId", "")) == "amical"
	var competition_id := _competition(f)
	var competition: String = CompetitionTag.texte("amical", app.model) if amical else page._competition_name(f)
	var date: String = Socle._date(f)
	var lieu: String = Socle._venue_name(f)
	var ligne := Button.new()
	ligne.name = "CalendarFixture_" + id
	ligne.set_meta("fixture_id", str(f.get("id", "")))
	ligne.set_meta("immersive_style_applied", true)
	var quand: String = Socle._fixture_label(f) if date.is_empty() else P.fixture_date(f, true) + " · " + Socle._dated_phase(f)
	ligne.accessibility_name = "%s · %s · %s · %s" % [quand, G.club_name(club), page._location(f), competition]
	if not lieu.is_empty(): ligne.accessibility_name += " · " + lieu
	ligne.tooltip_text = ligne.accessibility_name
	var fond := Charte.PANNEAU_3 if suivant else Charte.PANNEAU
	load("res://ui/survol_ligne.gd").appliquer(ligne, false, fond, app.accent)
	if suivant:
		var style := StyleBoxFlat.new()
		style.bg_color = fond
		style.set_corner_radius_all(Charte.RAYON_PETIT)
		style.border_color = Charte.OR
		style.border_width_left = maxi(3, C.px(5))
		ligne.add_theme_stylebox_override("normal", style)
	if Socle.target_available(app, "fixture", f.get("id", "")):
		Link.bind(ligne, app, {"kind": "fixture", "id": str(f.get("id", ""))}, "Ouvrir la rencontre · " + ligne.accessibility_name)
	else:
		ligne.focus_mode = Control.FOCUS_NONE
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(ligne)
	D.place(ligne, Rect2(2, y, largeur - 4, 60))
	D.line(ligne, Vector2(9, 59), Vector2(largeur - 12, 59), Color(C.LINE, .75))
	D.text(ligne, 20, 38, "A%d" % int(f.get("numero", 1)) if amical else page._round_code(f), 21, CompetitionTag.couleur(competition_id, app.model), 800, 62)
	var court: String = page._short_date(f)
	var jour := D.text(ligne, 86, 28, court if not court.is_empty() else Socle._fixture_label(f), 21, C.IVORY, 700, 108)
	jour.name = "CalendarFixtureDate"
	var dessous := "Amical · %d/%d" % [int(f.get("numero", 1)), int(f.get("total", 1))] if amical else _heure(f)
	if not dessous.is_empty(): D.text(ligne, 86, 50, dessous, 15, C.MUTED, 600, 110)
	if not court.is_empty() and not amical:
		page._entity_area(ligne, Rect2(80, 0, 114, 60), {"kind": "date", "id": str(f.get("date", ""))}, "CalendarDate_" + fid, "Voir la date dans le calendrier · " + date)
	var genre: String = page._location_kind(f)
	var pilule := _pilule(ligne, Rect2(200, 16, 96, 28), _mot_lieu(genre), _couleur_lieu(genre))
	pilule.name = "CalendarPlace"
	page._crest(ligne, club, Rect2(col.nom - 4, 13, 34, 34))
	var nom_adverse := D.text(ligne, col.nom + 40, 38, G.club_name(club), 23, C.IVORY, 700, col.rang - col.nom - 52)
	# Nom long (« Clermont-Ferrand Volcans XV ») : la police rétrécit d'un cran à la fois jusqu'à tenir sur une ligne.
	var police_adverse: Font = nom_adverse.get_theme_font("font")
	var taille_adverse := nom_adverse.get_theme_font_size("font_size")
	var plancher_adverse := maxi(12, roundi(taille_adverse * 0.72))
	while taille_adverse > plancher_adverse and police_adverse.get_string_size(nom_adverse.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_adverse).x > nom_adverse.size.x:
		taille_adverse -= 1
	nom_adverse.add_theme_font_size_override("font_size", taille_adverse)
	page._entity_area(ligne, Rect2(col.nom - 6, 0, col.rang - col.nom - 2, 60), {"kind": "club", "id": str(club.get("id", ""))}, "CalendarOpponent_" + fid, "Ouvrir le club · " + G.club_name(club))
	var rang := {} if amical else _rang(page, club)
	if not rang.is_empty() and P.standings_open(rang) and int(rang.get("rank", 0)) > 0:
		var zone: Dictionary = Zones.of(rang)
		_pilule(ligne, Rect2(col.rang, 16, 58, 28), page._ordinal(int(rang.rank)), Zones.tint(str(zone.get("kind", ""))) if not zone.is_empty() else Charte.IVOIRE_2).name = "CalendarRank"
	if not rang.is_empty(): _forme(ligne, rang.get("form"), col.forme, 23)
	if not compact: D.text(ligne, 786, 38, lieu if not lieu.is_empty() else "—", 18, C.MUTED, 500, 216)
	var large_comp: float = 1166.0 - col.comp if compact else 190.0
	CompetitionTag.build(ligne, Rect2(col.comp, 0, large_comp, 60), competition_id, app.model, {"texte": competition if amical else World.short_name(competition_id, competition, app.model), "taille": 18, "poids": 700, "logo": 30, "nom": "CalendarCompetitionTag_" + fid})
	page._entity_area(ligne, Rect2(col.comp, 0, large_comp, 60), {"kind": "competition", "id": competition_id}, "CalendarCompetition_" + fid, "Voir le classement · " + competition)
	var droite := largeur - 14.0
	var dossier := not amical and Socle.target_available(app, "club", club.get("id", ""))
	if joue:
		var code: String = page._fixture_outcome(f)
		var score: String = page._score(f, page.own.get("id"))
		if Socle.target_available(app, "fixture", f.get("id", "")):
			_bouton(ligne, Rect2(droite - 104, 10, 104, 40), "Revoir", "CalendarReview_" + fid, func(): Socle.open_target(app, "fixture", str(f.get("id", ""))))
		page._result_badge(ligne, Rect2(droite - 252, 14, 140, 32), code, code + " " + score if code != "—" else score)
	elif suivant and not amical:
		var direct: bool = not app._live().is_empty()
		if dossier: _bouton(ligne, Rect2(droite - 118, 10, 118, 40), "Dossier", "CalendarDossier_" + fid, func(): Socle.open_target(app, "club", str(club.id)))
		_bouton(ligne, Rect2(droite - 284, 10, 160, 40), "Rejoindre →" if direct else "Préparer →", "CalendarPrepare_" + fid, func(): app._navigate("Match" if direct else "Préparation"), 18, true)
	elif dossier:
		_bouton(ligne, Rect2(droite - 118, 10, 118, 40), "Dossier", "CalendarDossier_" + fid, func(): Socle.open_target(app, "club", str(club.id)))
	else:
		D.text(ligne, droite, 38, "À jouer", 18, C.MUTED, 700, 140, HORIZONTAL_ALIGNMENT_RIGHT)

## Colonne de droite : en petite fenêtre, le mini calendrier passe sous « Ta place ».
static func _colonne(page: Control, data: Dictionary, compact: bool) -> void:
	var y: float = page._ta_place(HAUT) + Socle.GAP
	if data.datees.is_empty():
		_prochain_complet(page, y)
		return
	if compact:
		_mini(page, data, y, 340.0)
		_prochain_complet(page, y + 340.0 + Socle.GAP)
	else:
		var suite := _prochain_complet(page, y) + Socle.GAP
		_mini(page, data, suite, BAS - suite)

## Carte « Prochain rendez-vous » commune, avec la composition à côté de la préparation.
static func _prochain_complet(page: Control, y: float) -> float:
	var fin: float = page._prochain(y)
	var carte := page.find_child("CompetitionNextFixture", false, false) as Control
	if carte == null: return fin
	var preparer := carte.find_child("CompetitionPrepareMatch", false, false) as Button
	if preparer == null: return fin
	var dossier := carte.find_child("CompetitionOpponentFile", false, false) as Button
	D.place(preparer, Rect2(24, 368, 300, 52))
	if dossier != null:
		dossier.text = "Dossier"
		dossier.alignment = HORIZONTAL_ALIGNMENT_CENTER
		D.place(dossier, Rect2(340, 374, 150, 40))
	_bouton(carte, Rect2(506, 372, 194, 44), "Composition", "CalendarNextLineup", func(): page.app._navigate("Composition"), 19)
	return fin

static func _mini(page: Control, data: Dictionary, y: float, hauteur: float) -> void:
	var reference := str(data.prochain.get("date", data.today if not data.today.is_empty() else data.datees[-1].date))
	var mois := reference.substr(0, 7)
	var carte := D.rect(page, Rect2(Socle.LEFT + Socle.GAP, y, Socle.RIGHT, hauteur), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "CalendarMiniMonth"
	var titre := D.text(carte, 24, 40, MOIS[int(mois.substr(5, 2)) - 1], 30, C.IVORY, 800, 300)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	_programme(page, carte, Rect2(Socle.RIGHT - 304, 10, 290, 40), mois + "-01")
	var grille: Control = CalendrierMois.new()
	grille.name = "CalendarMiniGrid"
	carte.add_child(grille)
	D.place(grille, Rect2(18, 54, Socle.RIGHT - 36, hauteur - 68))
	grille.configurer({"mois": mois, "jours": jours(page, data, mois, true, data.toutes), "aujourdhui": data.today, "compact": true})
	grille.jour_clique.connect(func(date: String):
		page.state.calendar_day = date
		page.state.calendar_month = date.substr(0, 7)
		memoriser("mois")
		page.app._render(false))

static func _programme(page: Control, parent: Control, zone: Rect2, date: String) -> void:
	page._lien(parent, zone, "Entraînement →", func(): load("res://ui/immersive08/training_mois.gd").ouvrir(page.app, date), "CalendarShowMonth", 19, false, HORIZONTAL_ALIGNMENT_RIGHT)

# --- vue mois -----------------------------------------------------------------------------------------------------

static func _vue_mois(page: Control, data: Dictionary) -> void:
	var rencontres := _filtrees_competition(page, data)
	var mois_saison: Array[String] = []
	for f: Dictionary in data.datees:
		var m := str(f.date).substr(0, 7)
		if m not in mois_saison: mois_saison.append(m)
	if not data.today.is_empty() and str(data.today).substr(0, 7) not in mois_saison: mois_saison.append(str(data.today).substr(0, 7))
	mois_saison.sort()
	var jour := str(page.state.get("calendar_day", ""))
	if not Agenda.valid_date(jour): jour = str(data.prochain.get("date", data.datees[-1].date))
	var mois := str(page.state.get("calendar_month", jour.substr(0, 7)))
	var premier: String = mois_saison[0]
	var dernier: String = mois_saison[-1]
	if not Agenda.valid_date(mois + "-01") or mois < premier or mois > dernier: mois = jour.substr(0, 7)
	_frise(page, data, rencontres, premier, dernier, jour)
	var haut := 370.0
	var carte := D.rect(page, Rect2(0, haut, Socle.LEFT, BAS - haut), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "CalendarMonthCard"
	var aller := func(sens: int):
		var annee := mois.substr(0, 4).to_int()
		var numero := mois.substr(5, 2).to_int() + sens
		if numero < 1: annee -= 1
		if numero > 12: annee += 1
		page.state.calendar_month = "%04d-%02d" % [annee, posmod(numero - 1, 12) + 1]
		page.app._render(false)
	var precedent := _bouton(carte, Rect2(20, 14, 52, 44), "←", "CalendarMonthPrev", aller.bind(-1), 22)
	precedent.disabled = mois <= premier
	var titre := D.text(carte, 250, 48, "%s %s" % [MOIS[int(mois.substr(5, 2)) - 1], mois.substr(0, 4)], 34, C.IVORY, 800, 320, HORIZONTAL_ALIGNMENT_CENTER)
	titre.name = "CalendarMonthTitle"
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	var suivant := _bouton(carte, Rect2(428, 14, 52, 44), "→", "CalendarMonthNext", aller.bind(1), 22)
	suivant.disabled = mois >= dernier
	_programme(page, carte, Rect2(Socle.LEFT - 320, 16, 300, 40), mois + "-01")
	var grille: Control = CalendrierMois.new()
	grille.name = "CalendarMonth"
	carte.add_child(grille)
	D.place(grille, Rect2(16, 66, Socle.LEFT - 32, BAS - haut - 80))
	grille.configurer({"mois": mois, "jours": jours(page, data, mois, false, rencontres), "aujourdhui": data.today, "selection": jour})
	grille.jour_clique.connect(func(date: String):
		page.state.calendar_day = date
		page.state.calendar_month = date.substr(0, 7)
		page.app._render(false))
	var x := float(Socle.LEFT + Socle.GAP)
	_fiche_jour(page, data, rencontres, jour, Rect2(x, haut, Socle.RIGHT, 460))
	_prochain_court(page, Rect2(x, haut + 484, Socle.RIGHT, 190))
	_place_courte(page, Rect2(x, haut + 698, Socle.RIGHT, BAS - haut - 698))

static func _filtrees_competition(page: Control, data: Dictionary) -> Array:
	var competition := str(page.state.get("calendar_competition", ""))
	if competition not in data.competitions: return data.toutes
	return data.toutes.filter(func(f: Dictionary): return _competition(f) == competition)

static func _rang_jour(date: String) -> float:
	return Time.get_unix_time_from_datetime_string(date + "T00:00:00") / 86400.0

## Frise de la saison : une barre par match (résultat, domicile, extérieur, prochain), fenêtres hachurées, aujourd'hui.
static func _frise(page: Control, data: Dictionary, rencontres: Array, premier: String, dernier: String, jour: String) -> void:
	var carte := D.rect(page, Rect2(0, HAUT, Socle.WIDTH, 204), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "CalendarSeason"
	var titre := D.text(carte, 24, 44, "LA SAISON", 30, C.IVORY, 800, 180)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	var domicile: int = rencontres.filter(func(f: Dictionary): return page._location_kind(f) == "home").size()
	var dehors: int = rencontres.filter(func(f: Dictionary): return page._location_kind(f) == "away").size()
	_pilule(carte, Rect2(210, 16, 130, 36), "Dom. %d" % domicile, Charte.GAIN, 19)
	_pilule(carte, Rect2(350, 16, 130, 36), "Ext. %d" % dehors, Charte.MORAL, 19)
	var x := 490.0
	if not data.fenetres.is_empty():
		var n: int = data.fenetres.size()
		_pilule(carte, Rect2(x, 16, 300, 36), P.plural(n, "fenêtre internationale", "fenêtres internationales"), Charte.REPOS, 18)
		x += 310
	x = _filtres_competitions(page, data, carte, maxf(x, Socle.WIDTH - 900.0 - data.competitions.size() * 66.0), 14, false)
	_absences(page, carte, x + 8, 14, Socle.WIDTH - 16.0)
	var debut := _rang_jour(premier + "-01")
	var fin := _rang_jour(dernier + "-%02d" % CalendrierMois.longueur(dernier.substr(0, 4).to_int(), dernier.substr(5, 2).to_int()))
	var gauche := 24.0
	var largeur := Socle.WIDTH - 48.0
	var abscisse := func(date: String) -> float: return gauche + (clampf(_rang_jour(date), debut, fin) - debut) / maxf(1.0, fin - debut) * largeur
	var annee := premier.substr(0, 4).to_int()
	var numero := premier.substr(5, 2).to_int()
	while "%04d-%02d" % [annee, numero] <= dernier:
		var debut_mois: float = abscisse.call("%04d-%02d-01" % [annee, numero])
		D.line(carte, Vector2(debut_mois, 66), Vector2(debut_mois, 166), Charte.FILET)
		D.text(carte, debut_mois + 6, 192, MOIS_COURTS[numero - 1], 15, C.MUTED, 700, 90)
		numero += 1
		if numero > 12:
			numero = 1
			annee += 1
	for fenetre: Dictionary in data.fenetres:
		var a: float = abscisse.call(str(fenetre.debut))
		var b: float = abscisse.call(Agenda.shift(str(fenetre.fin), 1))
		if b - a < 2: continue
		var bande := Control.new()
		bande.name = "CalendarSeasonWindow"
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(bande)
		D.place(bande, Rect2(a, 66, b - a, 100))
		bande.draw.connect(func(): _hachures(bande, Rect2(Vector2.ZERO, bande.size)))
	if not data.today.is_empty():
		var t: float = abscisse.call(data.today)
		D.line(carte, Vector2(t, 62), Vector2(t, 166), Charte.IVOIRE, 3)
		D.text(carte, minf(t + 8, Socle.WIDTH - 190.0), 76, "AUJOURD’HUI", 14, C.IVORY, 800, 170)
	for f: Dictionary in rencontres:
		var date := str(f.get("date", ""))
		if not Agenda.valid_date(date): continue
		var genre: String = page._location_kind(f)
		var couleur := _couleur_lieu(genre)
		var hauteur := 58.0
		if f.get("played", false):
			couleur = Socle.RESULT_TINTS.get(page._fixture_outcome(f), Charte.IVOIRE_3)
			hauteur = 80.0
		elif f.get("id") == data.prochain.get("id"):
			couleur = Charte.OR
			hauteur = 72.0
		var barre := Button.new()
		barre.name = "CalendarSeasonMatch_" + str(f.get("id", "")).validate_node_name()
		barre.set_meta("immersive_style_applied", true)
		barre.set_meta("date", date)
		barre.accessibility_name = "%s · %s · %s" % [_jour_court(date), G.club_name(_adversaire(page, f)), _mot_lieu(genre)]
		barre.tooltip_text = barre.accessibility_name
		barre.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for look in ["normal", "hover", "pressed", "focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = couleur.lightened(.25) if look == "hover" else couleur
			style.set_corner_radius_all(Charte.RAYON_PETIT)
			if date == jour or look == "focus":
				style.border_color = Charte.IVOIRE
				style.set_border_width_all(maxi(2, C.px(3)))
			barre.add_theme_stylebox_override(look, style)
		barre.pressed.connect(func():
			page.state.calendar_day = date
			page.state.calendar_month = date.substr(0, 7)
			page.app._render(false))
		carte.add_child(barre)
		D.place(barre, Rect2(float(abscisse.call(date)) - 10, 166 - hauteur, 20, hauteur))

## Fiche du jour cliqué : le match, sinon les séances et rendez-vous du jour.
static func _fiche_jour(page: Control, data: Dictionary, rencontres: Array, jour: String, zone: Rect2) -> void:
	var app: Control = page.app
	var carte := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "CalendarDayCard"
	carte.set_meta("date", jour)
	var f := {}
	for candidat: Dictionary in rencontres:
		if str(candidat.get("date", "")) == jour: f = candidat
	var large := zone.size.x
	if f.is_empty():
		D.text(carte, 24, 40, _jour_court(jour), 22, Charte.OR, 800, large - 48)
		var du_jour: Array = jours(page, data, jour.substr(0, 7), false, []).get(jour, [])
		var y := 68.0
		for i in mini(du_jour.size(), 6):
			var p: Dictionary = du_jour[i]
			var bande := D.rect(carte, Rect2(24, y, large - 48, 52), Color(p.couleur, .16), Charte.RAYON_PETIT)
			bande.name = "CalendarDayItem_%d" % i
			D.rect(bande, Rect2(0, 0, 5, 52), p.couleur)
			D.text(bande, 20, 34, str(p.titre), 22, C.IVORY, 700, large - 90)
			y += 60
		if du_jour.is_empty(): D.text(carte, 24, 104, "Libre", 28, C.MUTED, 700, large - 48)
		return
	var fid := str(f.get("id", "")).validate_node_name()
	carte.set_meta("fixture_id", str(f.get("id", "")))
	var club := _adversaire(page, f)
	var amical := str(f.get("competitionId", "")) == "amical"
	var code_journee: String = "A%d" % int(f.get("numero", 1)) if amical else page._round_code(f)
	D.text(carte, 24, 40, " · ".join(PackedStringArray([_jour_court(jour), _heure(f), code_journee])).replace(" ·  · ", " · "), 20, Charte.OR, 800, large - 48)
	page._crest(carte, club, Rect2(24, 56, 72, 72))
	var nom := D.text(carte, 112, 88, G.club_name(club), 32, C.IVORY, 800, large - 136)
	nom.name = "CalendarDayOpponent"
	nom.add_theme_font_override("font", Charte.TITRE_GRAS)
	page._entity_area(carte, Rect2(24, 56, large - 48, 72), {"kind": "club", "id": str(club.get("id", ""))}, "CalendarDayClub_" + fid, "Ouvrir le club · " + G.club_name(club))
	var genre: String = page._location_kind(f)
	_pilule(carte, Rect2(112, 100, 96, 28), _mot_lieu(genre), _couleur_lieu(genre))
	D.text(carte, 220, 122, Socle._venue_name(f), 19, C.MUTED, 500, large - 244)
	var y := 164.0
	var rang := {} if amical else _rang(page, club)
	if not rang.is_empty() and P.standings_open(rang) and int(rang.get("rank", 0)) > 0:
		D.text(carte, 24, y + 20, "RANG", 15, C.MUTED, 700, 140)
		_pilule(carte, Rect2(190, y, 64, 30), page._ordinal(int(rang.rank)), Charte.IVOIRE)
		y += 42
		D.text(carte, 24, y + 20, "FORME", 15, C.MUTED, 700, 140)
		_forme(carte, rang.get("form"), 190, y + 8)
		y += 42
	if f.get("played", false):
		var code: String = page._fixture_outcome(f)
		var score: String = page._score(f, page.own.get("id"))
		D.text(carte, 24, y + 20, "RÉSULTAT", 15, C.MUTED, 700, 140)
		page._result_badge(carte, Rect2(190, y, 150, 32), code, code + " " + score if code != "—" else score)
		y += 42
	else:
		var duel: Dictionary = page._previous_meeting(f.get("home", {}), f.get("away", {}))
		if not duel.is_empty():
			var pair: Array = duel.get("pair", [])
			var score: Array = duel.get("score", [])
			var nous := 0 if pair[0] == page.own.get("id") else 1
			var code := "V" if score[nous] > score[1 - nous] else "D" if score[nous] < score[1 - nous] else "N"
			D.text(carte, 24, y + 20, "DERNIER DUEL", 15, C.MUTED, 700, 160)
			page._result_badge(carte, Rect2(190, y, 150, 32), code, "%s %d – %d" % [code, int(score[nous]), int(score[1 - nous])])
			y += 42
	var competition_id := _competition(f)
	D.text(carte, 24, y + 20, "COMPÉTITION", 15, C.MUTED, 700, 160)
	var competition: String = CompetitionTag.texte("amical", app.model) if amical else page._competition_name(f)
	CompetitionTag.build(carte, Rect2(190, y - 4, large - 214, 40), competition_id, app.model, {"texte": competition if amical else World.short_name(competition_id, competition, app.model), "taille": 19, "poids": 800, "logo": 30, "nom": "CalendarDayCompetitionTag"})
	var liens: Array = []
	if Socle.target_available(app, "fixture", f.get("id", "")): liens.append(["Fiche du match →", "CalendarDayOpen", {"kind": "fixture", "id": str(f.get("id", ""))}])
	if not amical and Socle.target_available(app, "club", club.get("id", "")): liens.append(["Dossier adverse →", "CalendarDayDossier", {"kind": "club", "id": str(club.get("id", ""))}])
	if Socle.target_available(app, "competition", competition_id): liens.append(["Classement →", "CalendarDayStandings", {"kind": "competition", "id": competition_id}])
	var bas := zone.size.y - 14 - liens.size() * 44.0
	for i in liens.size():
		var lien: Array = liens[i]
		D.line(carte, Vector2(24, bas + i * 44), Vector2(large - 24, bas + i * 44), Charte.FILET)
		page._lien(carte, Rect2(24, bas + i * 44 + 2, large - 48, 40), lien[0], func(): Socle.open_target(app, lien[2].kind, lien[2].id), lien[1], 21)

static func _prochain_court(page: Control, zone: Rect2) -> void:
	var app: Control = page.app
	var carte := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "CompetitionNextFixture"
	var amical: Dictionary = {} if not app._live().is_empty() else Amicaux.prochain(app.model)
	if not amical.is_empty() or page.next_fixture.is_empty():
		var info: Dictionary = page._rendez_vous_sans_match() if amical.is_empty() else page._rendez_vous_amical(amical)
		D.text(carte, 24, 40, "PROCHAIN RENDEZ-VOUS", 18, Charte.OR, 800, zone.size.x - 48)
		D.text(carte, 24, 90, str(info.title), 28, C.IVORY, 800, zone.size.x - 48)
		page._principal(carte, Rect2(24, 118, zone.size.x - 48, 52), str(info.button).to_upper(), info.action, str(info.id))
		return
	var f: Dictionary = page.next_fixture
	var club := _adversaire(page, f)
	var date := str(f.get("date", ""))
	D.text(carte, 24, 40, "PROCHAIN" + (" · " + _jour_court(date) if Agenda.valid_date(date) else ""), 18, Charte.OR, 800, zone.size.x - 48)
	page._crest(carte, club, Rect2(24, 56, 52, 52))
	D.text(carte, 90, 92, G.club_name(club), 28, C.IVORY, 800, zone.size.x - 114)
	page._entity_area(carte, Rect2(24, 56, zone.size.x - 48, 52), {"kind": "club", "id": str(club.get("id", ""))}, "CalendarNextOpponent", "Ouvrir le club · " + G.club_name(club))
	var direct: bool = not app._live().is_empty()
	page._principal(carte, Rect2(24, 122, zone.size.x - 260, 52), app.match_day_caption(("Rejoindre le match" if direct else "Préparer le match").to_upper() + "  →"), func(): app._navigate("Match" if direct else "Préparation"), "CompetitionPrepareMatch")
	_bouton(carte, Rect2(zone.size.x - 220, 126, 196, 44), "Composition", "CalendarNextLineup", func(): app._navigate("Composition"), 19)

static func _place_courte(page: Control, zone: Rect2) -> void:
	var carte := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "CompetitionPlace"
	var titre := D.text(carte, 24, 42, "TA PLACE", 28, C.IVORY, 800, 300)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	page._lien(carte, Rect2(zone.size.x - 224, 12, 200, 40), "Classement →", func(): page._switch("league"), "CalendarPlaceStandings", 19, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var ligne: Dictionary = page._own_row()
	if ligne.is_empty() or not P.standings_open(ligne):
		D.text(carte, 24, 104, "—", 40, C.MUTED, 800, 200)
		return
	var rang := D.text(carte, 24, 126, page._ordinal(int(ligne.get("rank", 0))), 68, Charte.OR, 800, 0)
	rang.add_theme_font_override("font", Charte.TITRE_EXTRA)
	rang.name = "CompetitionPlaceRank"
	D.text(carte, 44 + rang.size.x / C.density, 122, "%s pts" % S.number_text(ligne.get("points")), 36, C.IVORY, 800, 240)
