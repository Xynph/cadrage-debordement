extends RefCounted
## Écran « Réglages » de la carrière, choix 55 B de Léo (07/12/2026) : « Commandes en images ». Bandes de couleur
## (Son, Continuer, Image, Monde, Partie), curseurs verticaux, vignettes de caméra et de qualité, jauge de vitesse,
## drapeaux des championnats. Un clic choisit et enregistre. Mêmes préférences que le formulaire de
## ui/preferences_dialog.gd (gardé pour l'Accueil, la fenêtre et le match) et mêmes noms de commandes.
## Toutes les mesures sont des unités du gabarit 2560 × 1440 (C.px).
## Exemple : `app.body.add_child(Reglages.page(app, app.user_preferences))`.
const SonPrefs := preload("res://audio/sound_preferences.gd")
const Ferme = preload("res://ui/ferme.gd")
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Preferences = preload("res://ui/preferences_dialog.gd")
const Raccourcis = preload("res://ui/raccourcis_clavier.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const PremiersPasGuide = preload("res://guide/gabi_premiers_pas.gd")
const GabiPortrait = preload("res://guide/coach_portrait.gd")
const Match3D = preload("res://match_3d.gd")
const LeagueDetail = preload("res://ui/league_detail_view.gd")
const Pays = preload("res://ui/creation_options/leagues.gd")
const PlayerIdentity = preload("res://ui/player_identity.gd")
const ShellBarre = preload("res://ui/immersive08/shell_barre.gd")

const BLEU := Color("64aefc")
const ORANGE := Color("f4a24c")
const VIOLET := Color("b391ff")
const VERT := Color("5fd690")
const TURQUOISE := Color("3fcdbd")
const ROUGE := Color("f0705f")
const LARGEUR_TITRE := 270.0
const CALME := "Le mode calme garde une caméra tactique fixe. Les joueurs, les sons et les bulles restent disponibles."
const SVG_SON := "M4 9h4l5-4v14l-5-4H4z M16.5 9a4 4 0 0 1 0 6 M19 6.5a7.5 7.5 0 0 1 0 11"
const SVG_MUET := "M4 9h4l5-4v14l-5-4H4z M16.5 9.5l5 5 M21.5 9.5l-5 5"
const SVG_STADE := "M3 20v-8l9-6 9 6v8z M8 20v-5h8v5"
const SVG_MAIN := "M9 12V5a1.5 1.5 0 0 1 3 0v6l5 1.2a2 2 0 0 1 1.5 2.3L17.5 21h-7L6 15a1.5 1.5 0 0 1 2.3-1.9z"
const SVG_CAMERA := "M3 7h12v10H3z M15 10l6-3v10l-6-3"
const SVG_AVANCE := "M5 5l9 7-9 7z M18 5v14"
const SVG_ECRAN := "M3 5h18v11H3z M9 20h6 M12 16v4"
const SVG_PLEIN := "M4 9V4h5 M15 4h5v5 M20 15v5h-5 M9 20H4v-5"
const SVG_GLOBE := "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18z M3 12h18 M12 3c3 3 3 15 0 18 M12 3c-3 3-3 15 0 18"

static var _images: Dictionary = {}

## Vignette dessinée (caméra ou qualité de la scène) : un terrain vu comme le choix le montrera.
class Vignette extends Control:
	var sorte := ""
	var teinte := Color.WHITE
	var choisie := false
	func _draw() -> void:
		var k := Vector2(size.x / 190.0, size.y / 104.0)
		var pts := func(liste: Array) -> PackedVector2Array: return PackedVector2Array(liste.map(func(p: Array): return Vector2(p[0], p[1]) * k))
		var zone := func(x: float, y: float, w: float, h: float, couleur: Color) -> void: draw_rect(Rect2(Vector2(x, y) * k, Vector2(w, h) * k), couleur)
		var trait_ := func(x1: float, y1: float, x2: float, y2: float) -> void: draw_line(Vector2(x1, y1) * k, Vector2(x2, y2) * k, Color(1, 1, 1, .35), maxf(1.0, 2.0 * k.y))
		var point := func(x: float, y: float, r: float, couleur: Color) -> void: draw_circle(Vector2(x, y) * k, r * k.y, couleur)
		var pelouse := Color("1f5a3f")
		match sorte:
			"tv":
				zone.call(0, 0, 190, 104, pelouse)
				trait_.call(0, 60, 190, 60); trait_.call(60, 0, 60, 104); trait_.call(130, 0, 130, 104)
				zone.call(0, 0, 190, 22, Color(0, 0, 0, .45)); zone.call(8, 6, 60, 10, Charte.DORE)
				point.call(95, 60, 4, Color.WHITE); point.call(78, 48, 3.5, Color("64aefc")); point.call(112, 74, 3.5, Color("f0705f"))
			"tactical":
				zone.call(0, 0, 190, 104, pelouse)
				trait_.call(25, 10, 165, 10); trait_.call(25, 94, 165, 94); trait_.call(25, 10, 25, 94); trait_.call(165, 10, 165, 94)
				trait_.call(95, 10, 95, 94); trait_.call(25, 52, 165, 52)
				for p: Array in [[70, 40], [80, 60], [110, 48], [120, 70], [60, 74]]: point.call(p[0], p[1], 3.5, Color("64aefc"))
				for p: Array in [[100, 30], [136, 55], [90, 82]]: point.call(p[0], p[1], 3.5, Color("f0705f"))
			"action":
				zone.call(0, 0, 190, 104, Color("2b2f45"))
				draw_colored_polygon(pts.call([[0, 104], [45, 34], [145, 34], [190, 104]]), pelouse)
				trait_.call(22, 70, 168, 70); trait_.call(95, 34, 95, 104)
				point.call(95, 76, 6, Color.WHITE); point.call(64, 62, 9, Color("64aefc")); point.call(128, 86, 11, Color("f0705f"))
			_:
				zone.call(0, 0, 190, 104, Color("16252a"))
				draw_colored_polygon(pts.call([[0, 104], [45, 46], [145, 46], [190, 104]]), pelouse)
				var arbre := Color("2f6b4a")
				if sorte == "economy":
					draw_colored_polygon(pts.call([[60, 46], [70, 20], [80, 46]]), arbre)
					draw_colored_polygon(pts.call([[110, 46], [122, 14], [134, 46]]), arbre)
				else:
					draw_colored_polygon(pts.call([[60, 46], [61, 32], [66, 24], [70, 22], [74, 24], [79, 32], [80, 46]]), arbre)
					draw_colored_polygon(pts.call([[110, 46], [111, 28], [117, 18], [122, 15], [128, 18], [133, 28], [134, 46]]), arbre)
					point.call(160, 20, 9, Color(0.957, 0.753, 0.298, .7))
				if sorte == "detail":
					point.call(160, 20, 14, Color(0.957, 0.753, 0.298, .3))
					draw_polygon(pts.call([[0, 104], [45, 46], [145, 46], [190, 104]]), PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, .2), Color(1, 1, 1, .2), Color(1, 1, 1, 0)]))
					for x: float in [8.0, 176.0]:
						zone.call(x + 2, 24, 2, 40, Color(1, 1, 1, .5)); zone.call(x - 2, 18, 10, 7, Color(1, 1, 1, .85))
		if choisie: draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), teinte, false, maxf(2.0, 4.0 * k.y))

## Cadran de la vitesse du monde : cinq crans (rouge lent, vert rapide), l'aiguille lit le cran estimé.
class Cadran extends Control:
	var crans := 0
	func _draw() -> void:
		var centre := Vector2(size.x / 2.0, size.y * .92)
		var rayon := minf(size.x / 2.0, size.y * .9)
		var teintes := [Color("f0705f"), Color("f4a24c"), Color("d8df5c"), Color("8fdc6a"), Color("5fd690")]
		for i in 5:
			var debut := PI * (1.0 + i / 5.0)
			draw_arc(centre, rayon * .82, debut + .02, debut + PI / 5.0 - .02, 12, Color(teintes[i], 1.0 if i < crans else .2), rayon * .3, true)
		if crans > 0:
			var angle := PI * (1.0 + (crans - .5) / 5.0)
			draw_line(centre, centre + Vector2(cos(angle), sin(angle)) * rayon * .68, Charte.CREME, maxf(2.0, rayon * .055), true)
		draw_circle(centre, maxf(3.0, rayon * .09), Charte.CREME)

static func page(app: Control, profile: RefCounted) -> Control:
	if profile == null: return Preferences.page(app, profile)
	var racine := C.v(8)
	racine.name = "PreferencesPage"
	C.fill(racine, true)
	var panneau := PanelContainer.new()
	panneau.name = "ReglagesBandes"
	panneau.set_meta("immersive_style_applied", true)
	panneau.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 0))
	panneau.clip_contents = false
	C.fill(panneau, true)
	racine.add_child(panneau)
	var bandes := C.v(0)
	panneau.add_child(bandes)
	var majs: Array[Callable] = []
	var erreur := C.wrap("", 20, Charte.DORE)
	erreur.name = "PreferencesError"
	erreur.max_lines_visible = 2
	erreur.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var son: RefCounted = app.soundscape.preferences if is_instance_valid(app.soundscape) else null
	var rafraichir := func():
		for maj: Callable in majs: maj.call()
		var raisons: Array[String] = []
		if not profile.last_error.is_empty(): raisons.append(profile.last_error)
		if son != null and not son.last_error.is_empty(): raisons.append(son.last_error)
		if is_instance_valid(app.soundscape) and not app.soundscape.last_error.is_empty() and not app.soundscape.last_error in raisons: raisons.append(app.soundscape.last_error)
		erreur.text = "\n".join(raisons)
		erreur.tooltip_text = erreur.text
		erreur.visible = not raisons.is_empty()
	var regler := func(cle: String, valeur: Variant):
		profile.set_value(cle, valeur)
		rafraichir.call()

	var haut := C.h(0)
	# Son coupé : Continuer reste seule sur sa rangée, plus basse.
	C.fill(haut, true, 0.62 if SonPrefs.coupe() else 1.18)
	bandes.add_child(haut)
	_bande_son(haut, profile, son, majs, rafraichir)
	var apres_son := _filet_vertical(0)
	haut.add_child(apres_son)
	if SonPrefs.coupe():
		(haut.get_child(0) as Control).visible = false
		apres_son.visible = false
	_bande_continuer(haut, app, profile, majs, regler)
	bandes.add_child(C.rule())
	_bande_image(bandes, app, profile, majs, regler)
	bandes.add_child(C.rule())
	var ligues: Variant = app.model.get("clubLife", {}).get("leagueDetail", {})
	if ligues is Dictionary and bool(ligues.get("available", false)):
		_bande_monde(bandes, app, ligues)
		bandes.add_child(C.rule())
	_bande_partie(bandes, app, profile, majs, regler)
	racine.add_child(erreur)

	var reinitialiser := func():
		var salaires := str(profile.data.salary_period) + str(profile.data.get("attributs_echelle", "100"))
		profile.reset_defaults()
		rafraichir.call()
		if salaires != str(profile.data.salary_period) + str(profile.data.get("attributs_echelle", "100")): app.call_deferred("_render", false)
	_entete(app, racine, reinitialiser)
	rafraichir.call()
	return racine

## Titre de la coque : pastille « Ton poste de manager » à côté, « Personnalisation » et « Réinitialiser » à droite.
static func _entete(app: Control, racine: VBoxContainer, reinitialiser: Callable) -> void:
	var ligne := C.h(16)
	ligne.name = "ReglagesEntete"
	var titre: Label = app.heading
	var sous_le_titre := is_instance_valid(titre)
	if sous_le_titre:
		var cale := Control.new()
		cale.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var police := titre.get_theme_font("font")
		cale.custom_minimum_size.x = police.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x + C.px(18)
		ligne.add_child(cale)
	var pastille := C.chip("TON POSTE DE MANAGER", Charte.DORE)
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(pastille)
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(vide)
	ligne.add_child(vide)
	var perso := _action("Personnalisation", "PreferencesPack", func(): app.pack_manager.open("career" if app._has_career() else "creation"))
	ligne.add_child(perso)
	ligne.add_child(_action("↺  Réinitialiser", "PreferencesReset", reinitialiser))
	if sous_le_titre:
		var rangee: Control = titre.get_parent()
		rangee.add_child(ligne)
		ligne.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		racine.add_child(ligne)
		racine.move_child(ligne, 0)

# --- Bandes ---------------------------------------------------------------------------------------------------------

## Bande : colonne de couleur (pictogramme, nom, pastille d'état) puis la zone des commandes.
static func _bande(parent: Node, nom: String, svg: String, titre: String, teinte: Color, largeur: float = LARGEUR_TITRE) -> Array:
	var bande := C.h(0)
	bande.name = "ReglagesBande" + nom
	C.fill(bande, true)
	parent.add_child(bande)
	var cadre := PanelContainer.new()
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(teinte, .09)
	fond.border_color = teinte
	fond.border_width_left = maxi(3, C.px(7))
	fond.content_margin_left = C.px(24)
	fond.content_margin_right = C.px(12)
	cadre.add_theme_stylebox_override("panel", fond)
	cadre.custom_minimum_size.x = C.px(largeur)
	bande.add_child(cadre)
	var colonne := C.v(6)
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	cadre.add_child(colonne)
	var picto := _image(svg, teinte, 42)
	picto.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	colonne.add_child(picto)
	colonne.add_child(C.label(titre, 38, teinte, true, 800))
	var zone := C.h(30)
	C.fill(zone, true)
	var marge := C.margin(12)
	marge.add_theme_constant_override("margin_left", C.px(32))
	C.fill(marge, true)
	marge.add_child(zone)
	bande.add_child(marge)
	return [bande, colonne, zone]

static func _bande_son(parent: Node, profile: RefCounted, son: RefCounted, majs: Array[Callable], rafraichir: Callable) -> void:
	var parts := _bande(parent, "Son", SVG_SON, "SON", BLEU)
	var colonne: VBoxContainer = parts[1]
	var zone: HBoxContainer = parts[2]
	var pied := C.h(8)
	colonne.add_child(pied)
	var muet := C.chip("MUET", ROUGE)
	muet.name = "ReglagesMuet"
	pied.add_child(muet)
	var info := PastillesClub.info("Les sons d’interface et l’ambiance du stade ont chacun leur volume. 0 coupe le canal. L’ambiance accompagne le direct visible. Le volume global garde son réglage.", "i", "PreferencesSoundInfo")
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pied.add_child(info)
	majs.append(func(): muet.visible = int(profile.data.volume) == 0)
	_curseur(zone, "PreferencesVolume", "Général", SVG_SON, majs,
		func() -> int: return int(profile.data.volume),
		func(v: int): profile.set_value("volume", v); rafraichir.call(), true)
	_curseur(zone, "PreferencesStadiumVolume", "Stade", SVG_STADE, majs,
		func() -> int: return int(son.get_value("stadium_volume")) if son != null else 0,
		func(v: int): son.set_value("stadium_volume", v); rafraichir.call(), son != null)
	_curseur(zone, "PreferencesInterfaceVolume", "Interface", SVG_MAIN, majs,
		func() -> int: return int(son.get_value("interface_volume")) if son != null else 0,
		func(v: int): son.set_value("interface_volume", v); rafraichir.call(), son != null)
	_curseur(zone, "PreferencesMusicVolume", "Musique", SVG_SON, majs,
		func() -> int: return int(son.get_value("music_volume")) if son != null else 0,
		func(v: int): son.set_value("music_volume", v); rafraichir.call(), son != null)
	zone.add_child(_filet_vertical())
	var match_sons := _interrupteur("PreferencesMatchSounds", "Sons de match (public, sifflets, ambiance du stade)")
	match_sons.disabled = son == null
	if son != null: match_sons.toggled.connect(func(v: bool): son.set_value("match_sounds", v); rafraichir.call())
	majs.append(func():
		if son != null: match_sons.set_pressed_no_signal(son.get_flag("match_sounds")))
	var rang := _groupe(zone, "SONS DE MATCH")
	match_sons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rang.add_child(match_sons)
	var musique := _interrupteur("PreferencesMusicOn", "Musique")
	musique.disabled = son == null
	if son != null: musique.toggled.connect(func(v: bool): son.set_value("music_on", v); rafraichir.call())
	majs.append(func():
		if son != null: musique.set_pressed_no_signal(son.get_flag("music_on")))
	musique.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_groupe(zone, "MUSIQUE").add_child(musique)

static func _bande_continuer(parent: Node, app: Control, profile: RefCounted, majs: Array[Callable], regler: Callable) -> void:
	var parts := _bande(parent, "Continuer", SVG_AVANCE, "CONTINUER", ORANGE, 240)
	var zone: HBoxContainer = parts[2]
	var colonne: Control = zone
	var cote_a_cote := SonPrefs.coupe()
	if cote_a_cote:
		# Un seul réglage sur la bande restée seule : au milieu, pas dans un coin.
		zone.alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		colonne = C.v(10)
		(colonne as BoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		zone.add_child(colonne)
	var aide := "Les matchs, rendez-vous et décisions obligatoires arrêtent toujours « Continuer », comme les moments à savoir (veille et lendemain de match, rapport médical, fin de phase, mi-saison, marché, recruteur), parfois plusieurs fois le même jour."
	# Rythme d'avancée : Express et Complet décident seuls des arrêts, la rangée « Blessures » ne reste qu'en Équilibré.
	var rythme := _groupe(colonne, "RYTHME")
	_segments(rythme, "PreferencesContinueRythme", ["Express", "Équilibré", "Complet"], ["express", "equilibre", "complet"], majs,
		func() -> String: return str(profile.data.get("continue_rythme", "equilibre")),
		func(v: String): regler.call("continue_rythme", v))
	var blessures := _groupe(colonne, "ARRÊT SUR BLESSURES")
	blessures.name = "PreferencesContinueBlessures"
	# Place réservée quand la rangée se masque : la rangée « Rythme » ne bouge pas (colonne centrée).
	var reserve := Control.new()
	reserve.name = "PreferencesContinueReserve"
	reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(reserve)
	majs.append(func():
		var visible_ := str(profile.data.get("continue_rythme", "equilibre")) == "equilibre"
		blessures.visible = visible_
		reserve.visible = not visible_
		if not visible_: reserve.custom_minimum_size = blessures.get_combined_minimum_size())
	_segments(blessures, "PreferencesContinueInjuries", ["Titulaires", "Tout l’effectif"], ["titulaires", "effectif"], majs,
		func() -> String: return str(profile.data.get("continue_injuries", "titulaires")),
		func(v: String): regler.call("continue_injuries", v)).tooltip_text = aide

static func _bande_image(parent: Node, app: Control, profile: RefCounted, majs: Array[Callable], regler: Callable) -> void:
	# Match en 2D seulement (match_3d.gd) : ni caméra, ni qualité de scène, ni stade ; la bande, plus basse, répartit
	# la fenêtre, les salaires et le mode calme en trois colonnes.
	var en_3d := Match3D.actif()
	var parts := _bande(parent, "Image", SVG_CAMERA if en_3d else SVG_ECRAN, "IMAGE", VIOLET)
	C.fill(parts[0], true, 1.14 if en_3d else 0.55)
	var zone: HBoxContainer = parts[2]
	# Six colonnes : en 1280 × 720, l’écart ordinaire pousse « Mouvement réduit » et « Réinitialiser » hors de l’écran.
	if C.dense() and not en_3d: zone.add_theme_constant_override("separation", C.px(16))
	if en_3d: _images_3d(zone, profile, majs, regler)
	var droite: VBoxContainer = null
	if en_3d:
		droite = C.v(10)
		droite.alignment = BoxContainer.ALIGNMENT_CENTER
		C.fill(droite)
		zone.add_child(droite)
	# Mode de fenêtre (session) et écran de jeu.
	var fenetre := C.h(10)
	if en_3d: droite.add_child(fenetre)
	else:
		var colonne := _groupe(zone, "FENÊTRE")
		C.fill(colonne)
		colonne.add_child(fenetre)
		zone.add_child(_filet_vertical())
	var piste := _piste(fenetre)
	var plein := _segment("", SVG_PLEIN)
	plein.name = "PreferencesFullscreen"
	plein.tooltip_text = "Plein écran. Mode par défaut à chaque lancement du jeu."
	plein.accessibility_name = "Plein écran"
	piste.add_child(plein)
	var maximise := _segment("", SVG_ECRAN)
	maximise.name = "PreferencesWindowed"
	maximise.tooltip_text = "Fenêtré maximisé : tout l’écran choisi, avec la barre des tâches accessible."
	maximise.accessibility_name = "Fenêtré maximisé"
	piste.add_child(maximise)
	var montrer_mode := func():
		var entier: bool = app.get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		_choisir(plein, entier, SVG_PLEIN)
		_choisir(maximise, not entier, SVG_ECRAN)
	for paire: Array in [[plein, Window.MODE_FULLSCREEN], [maximise, Window.MODE_MAXIMIZED]]:
		(paire[0] as Button).pressed.connect(func():
			app._set_display_mode(paire[1])
			montrer_mode.call())
	majs.append(montrer_mode)
	_ecran_de_jeu(fenetre, profile, majs, regler)
	if en_3d:
		var stade := C.h(10)
		droite.add_child(stade)
		stade.add_child(_legende("STADE", 120))
		_segments(stade, "PreferencesStadiumLighting", ["Jour", "Soirée"], ["day", "evening"], majs,
			func() -> String: return str(profile.data.stadium),
			func(v: String): regler.call("stadium", v)).tooltip_text = "Le réglage s’applique au stade 3D et est conservé pour les prochains matchs."
	var salaires := C.h(10)
	if en_3d:
		droite.add_child(salaires)
		salaires.add_child(_legende("SALAIRES", 120))
	else:
		_groupe(zone, "SALAIRES").add_child(salaires)
		zone.add_child(_filet_vertical())
	_segments(salaires, "PreferencesSalaryPeriod", ["Semaine", "Mois", "An"], ["weekly", "monthly", "annual"], majs,
		func() -> String: return str(profile.data.salary_period),
		func(v: String):
			regler.call("salary_period", v)
			app.call_deferred("_render", false))
	# Niveau et Potentiel : lettres ou étoiles (clé notation_affichage).
	var notation := C.h(10)
	if en_3d:
		droite.add_child(notation)
		notation.add_child(_legende("NIVEAU ET POTENTIEL", 120))
	else:
		_groupe(zone, "NIVEAU ET POTENTIEL").add_child(notation)
		zone.add_child(_filet_vertical())
	_segments(notation, "PreferencesNotationAffichage", ["Lettres", "Étoiles"], ["lettres", "etoiles"], majs,
		func() -> String: return str(profile.data.get("notation_affichage", "lettres")),
		func(v: String):
			regler.call("notation_affichage", v)
			app.call_deferred("_render", false)).tooltip_text = "Niveau et Potentiel en une lettre ou en étoiles dorées."
	# Échelle des qualités (Sur 100 / Sur 20, comme FM) : affichage seulement, après « Niveau et potentiel » quand il existe.
	var qualites := C.h(10)
	if en_3d:
		droite.add_child(qualites)
		qualites.add_child(_legende("QUALITÉS", 120))
	else:
		_groupe(zone, "QUALITÉS").add_child(qualites)
		zone.add_child(_filet_vertical())
	_segments(qualites, "PreferencesAttributeScale", ["Sur 100", "Sur 20"], ["100", "20"], majs,
		func() -> String: return str(profile.data.get("attributs_echelle", "100")),
		func(v: String):
			regler.call("attributs_echelle", v)
			app.call_deferred("_render", false))
	# Vue du direct : « Complète » ou « Grand terrain » (même choix qu'au vestiaire et dans les réglages du match).
	var vue_match := C.h(10)
	if en_3d:
		droite.add_child(vue_match)
		vue_match.add_child(_legende("VUE DU MATCH", 120))
	else:
		_groupe(zone, "VUE DU MATCH").add_child(vue_match)
		zone.add_child(_filet_vertical())
	_segments(vue_match, "PreferencesMatchView", ["Complète", "Grand terrain"], ["complete", "terrain"], majs,
		func() -> String: return str(profile.data.get("vue_direct", "complete")),
		func(v: String): regler.call("vue_direct", v))
	var calme_rang := C.h(10)
	if en_3d: droite.add_child(calme_rang)
	else: _groupe(zone, "ACCESSIBILITÉ").add_child(calme_rang)
	var calme := _interrupteur("PreferencesMotion", "Mouvement réduit · mode calme")
	calme_rang.add_child(calme)
	var libelle := _legende("MOUVEMENT RÉDUIT", 0)
	libelle.mouse_filter = Control.MOUSE_FILTER_STOP
	# L'infobulle parle de la caméra : elle part avec le match 3D.
	if en_3d:
		libelle.tooltip_text = CALME
		calme.tooltip_text = CALME
	calme_rang.add_child(libelle)
	calme.toggled.connect(func(v: bool): regler.call("reduced_motion", v))
	majs.append(func(): calme.set_pressed_no_signal(profile.data.reduced_motion))

## Réglages du match 3D : caméra et qualité de la scène, en vignettes.
static func _images_3d(zone: HBoxContainer, profile: RefCounted, majs: Array[Callable], regler: Callable) -> void:
	var cameras := _groupe(zone, "CAMÉRA DU MATCH")
	var rang := C.h(12)
	rang.name = "PreferencesCamera"
	cameras.add_child(rang)
	for choix: Array in [["tv", "TV"], ["tactical", "Vue de dessus"], ["action", "Action"]]:
		_vignette(rang, "PreferencesCamera_" + choix[0], choix[0], choix[1], 220, majs,
			func() -> bool: return str(profile.data.camera) == choix[0],
			func(): regler.call("camera", choix[0]),
			func() -> String: return "Choix différé : le mode calme utilise une caméra tactique fixe." if bool(profile.data.reduced_motion) else "")
	var camera_ferme := Ferme.etiquette(cameras, Rect2(), "mode_calme", "PreferencesCameraClosed")
	camera_ferme.visible = bool(profile.data.reduced_motion)
	majs.append(func(): camera_ferme.visible = bool(profile.data.reduced_motion))
	zone.add_child(_filet_vertical())
	var qualites := _groupe(zone, "QUALITÉ DE LA SCÈNE")
	var rang_q := C.h(12)
	rang_q.name = "PreferencesQuality"
	qualites.add_child(rang_q)
	for choix: Array in [["economy", "Économie"], ["balanced", "Équilibrée"], ["detail", "Détaillée"]]:
		_vignette(rang_q, "PreferencesQuality_" + choix[0], choix[0], choix[1], 168, majs,
			func() -> bool: return str(profile.data.quality) == choix[0],
			func(): regler.call("quality", choix[0]))
	zone.add_child(_filet_vertical())

static func _ecran_de_jeu(parent: Node, profile: RefCounted, majs: Array[Callable], regler: Callable) -> void:
	var nombre := 0 if DisplayServer.get_name() == "headless" else DisplayServer.get_screen_count()
	var libelles: Array[String] = ["Écran auto"]
	for index in nombre:
		var taille := DisplayServer.screen_get_size(index)
		libelles.append("Écran %d · %d × %d%s" % [index + 1, taille.x, taille.y, " (principal)" if index == DisplayServer.get_primary_screen() else ""])
	var liste := _liste("PreferencesDisplayScreen", 250)
	for valeur: String in libelles: liste.add_item(valeur)
	liste.disabled = nombre == 0
	liste.tooltip_text = "Automatique conserve l’écran choisi au lancement. Un écran sélectionné est mémorisé."
	liste.item_selected.connect(func(index: int): regler.call("display_screen", index - 1))
	parent.add_child(liste)
	majs.append(func():
		if liste.item_count > libelles.size(): liste.remove_item(liste.item_count - 1)
		var memorise: int = profile.data.display_screen
		if memorise >= nombre:
			liste.add_item("Écran %d · indisponible" % (memorise + 1))
			liste.select(liste.item_count - 1)
			liste.set_item_disabled(liste.selected, true)
		else:
			liste.select(memorise + 1))

## Liste déroulante en pastille, aux couleurs de la charte.
static func _liste(nom: String, largeur: float) -> OptionButton:
	var liste := OptionButton.new()
	liste.name = nom
	habiller_liste(liste, largeur)
	return liste

static func habiller_liste(liste: OptionButton, largeur: float) -> void:
	liste.set_meta("immersive_style_applied", true)
	liste.fit_to_longest_item = false
	liste.clip_text = true
	liste.custom_minimum_size = Vector2(C.px(largeur), maxi(25, C.px(50)))
	C.fill(liste)
	_police(liste, 22)
	var fond := _pastille(Charte.PANNEAU_2, 18)
	for etat: String in ["normal", "hover", "pressed", "disabled"]: liste.add_theme_stylebox_override(etat, fond)
	liste.add_theme_stylebox_override("focus", _anneau())
	_styler_menu(liste.get_popup())

## Liste déroulée aux couleurs de la charte : cadre net, lignes à la taille du bouton, ronds de choix visibles.
static func _styler_menu(menu: PopupMenu) -> void:
	var cadre := C.box(Charte.PANNEAU_3, Charte.IVOIRE_3, Charte.RAYON_CARTE, 6)
	cadre.set_border_width_all(maxi(1, C.px(2)))
	menu.add_theme_stylebox_override("panel", Charte.sans_ombre(cadre))
	menu.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PETIT, 4))
	menu.add_theme_font_override("font", C.BOLD)
	menu.add_theme_font_size_override("font_size", C.font_px(22))
	for etat: String in ["font_color", "font_hover_color"]: menu.add_theme_color_override(etat, Charte.IVOIRE)
	menu.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	menu.add_theme_icon_override("radio_checked", _rond(true))
	menu.add_theme_icon_override("radio_checked_disabled", _rond(true))
	menu.add_theme_icon_override("radio_unchecked", _rond(false))
	menu.add_theme_icon_override("radio_unchecked_disabled", _rond(false))
	menu.add_theme_constant_override("v_separation", maxi(4, C.px(18)))
	menu.add_theme_constant_override("h_separation", maxi(4, C.px(14)))
	menu.add_theme_constant_override("item_start_padding", maxi(4, C.px(14)))
	menu.add_theme_constant_override("item_end_padding", maxi(4, C.px(18)))

## Rond de choix à sa taille d'affichage (une icône de menu ne se redimensionne pas).
static func _rond(plein: bool) -> Texture2D:
	var cote := maxi(10, C.px(24))
	var teinte := (VIOLET if plein else Charte.IVOIRE_2).to_html(false)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24"><circle cx="12" cy="12" r="9.5" fill="none" stroke="#%s" stroke-width="2.4"/>%s</svg>' % [cote, cote, teinte, '<circle cx="12" cy="12" r="5" fill="#%s"/>' % teinte if plein else ""]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	return ImageTexture.create_from_image(image)

## Cadran de la vitesse posé au-dessus de la jauge commune, dont les étoiles se cachent ; rend la relecture.
static func cadran_vitesse(vitesse: Control, jauge: Callable) -> Callable:
	var etoiles := vitesse.find_child("LeagueDetailStars", true, false) as Control
	etoiles.visible = false
	var cadran := Cadran.new()
	cadran.name = "ReglagesCadran"
	cadran.custom_minimum_size = Vector2(C.px(220), C.px(112))
	cadran.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cadran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitesse.add_child(cadran)
	vitesse.move_child(cadran, 0)
	var lire := func():
		jauge.call()
		cadran.crans = int(etoiles.get_meta("stars", 0))
		cadran.queue_redraw()
	lire.call()
	return lire

static func _bande_monde(parent: Node, app: Control, ligues: Dictionary) -> void:
	var parts := _bande(parent, "Monde", SVG_GLOBE, "MONDE", VERT)
	var colonne: VBoxContainer = parts[1]
	var zone: HBoxContainer = parts[2]
	var toutes: Array = ligues.get("leagues", [])
	var detaillees: Array = []
	for ligue: Dictionary in toutes:
		if bool(ligue.get("next", ligue.get("detailed", true))): detaillees.append(str(ligue.get("id", "")))
	var compte := C.chip("%d EN DÉTAIL" % detaillees.size(), VERT)
	compte.tooltip_text = "Les autres championnats sont suivis en consultation."
	compte.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	colonne.add_child(compte)
	LeagueDetail.request_benchmark(app)
	var vitesse := C.v(2)
	vitesse.name = "PreferencesLeagueSpeed"
	vitesse.alignment = BoxContainer.ALIGNMENT_CENTER
	zone.add_child(vitesse)
	# La jauge commune garde le calcul ; ses étoiles sont remplacées à l'écran par le cadran.
	var legende := _legende("", 0)
	legende.text = "Vitesse de jeu estimée"
	legende.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var jauge := LeagueDetail.gauge(vitesse, app, detaillees, true, false, legende)
	LeagueDetail.watch_benchmark(app, vitesse, cadran_vitesse(vitesse, jauge))
	zone.add_child(_filet_vertical())
	var liste := C.v(10)
	liste.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(liste)
	zone.add_child(liste)
	var entete := C.h(18)
	liste.add_child(entete)
	entete.add_child(_legende("CHAMPIONNATS SUIVIS", 0))
	entete.add_child(C.label("● Détail", 19, VERT, true, 700))
	entete.add_child(C.label("● Consultation", 19, Charte.IVOIRE_2, true, 700))
	var puces := HFlowContainer.new()
	puces.name = "ReglagesChampionnats"
	puces.add_theme_constant_override("h_separation", C.px(12))
	puces.add_theme_constant_override("v_separation", C.px(8))
	liste.add_child(puces)
	var mien := str(ligues.get("own", ""))
	for ligue: Dictionary in toutes:
		puces.add_child(_championnat(app, ligue, mien, detaillees))
	var gerer := _action("Gérer…", "PreferencesLeagueDetail", func(): LeagueDetail.open_career(app))
	gerer.tooltip_text = "Choix automatique selon ton PC, tout en détail, mesure de la machine."
	puces.add_child(gerer)

## Puce d'un championnat : drapeau et nom ; verte en détail complet, grise en consultation. Un clic bascule.
static func _championnat(app: Control, ligue: Dictionary, mien: String, detaillees: Array) -> Button:
	var id := str(ligue.get("id", ""))
	var en_detail := id in detaillees
	var puce := Button.new()
	puce.name = "ReglagesLigue_" + id
	puce.set_meta("immersive_style_applied", true)
	puce.set_meta("detail", en_detail)
	puce.text = str(ligue.get("name", id))
	_police(puce, 22)
	var teinte := VERT if en_detail else Charte.IVOIRE_2
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]: puce.add_theme_color_override(etat, teinte)
	var fond := _pastille(Color(VERT, .14) if en_detail else Charte.PANNEAU_2, 16)
	var survol := _pastille(Color(VERT, .26) if en_detail else Charte.PANNEAU_3, 16)
	for etat: String in ["normal", "disabled"]: puce.add_theme_stylebox_override(etat, fond)
	for etat: String in ["hover", "pressed"]: puce.add_theme_stylebox_override(etat, survol)
	puce.add_theme_stylebox_override("focus", _anneau())
	puce.custom_minimum_size.y = maxi(25, C.px(46))
	for groupe: Array in Pays.GROUPS:
		if id in groupe[3]:
			puce.icon = PlayerIdentity.flag_texture(str(groupe[2][0]))
			puce.expand_icon = true
			puce.add_theme_constant_override("icon_max_width", C.px(32))
			puce.add_theme_constant_override("h_separation", C.px(8))
			var police := puce.get_theme_font("font")
			puce.custom_minimum_size.x = police.get_string_size(puce.text, HORIZONTAL_ALIGNMENT_LEFT, -1, puce.get_theme_font_size("font_size")).x + C.px(32 + 10 + 36) + 4
	var attente := en_detail != bool(ligue.get("detailed", en_detail))
	puce.tooltip_text = "%d clubs%s" % [int(ligue.get("clubs", 0)), " · à partir de la semaine prochaine" if attente else ""]
	if attente: puce.add_theme_stylebox_override("normal", _contour(fond, teinte))
	if id == mien:
		puce.disabled = true
		puce.add_theme_color_override("icon_disabled_color", Color.WHITE)
		puce.add_theme_stylebox_override("disabled", _contour(fond, VERT))
		puce.tooltip_text = "Ton championnat · toujours en détail complet"
		return puce
	puce.pressed.connect(func():
		if app.waiting: return
		var suivantes := detaillees.duplicate()
		if en_detail: suivantes.erase(id)
		else: suivantes.append(id)
		app._command("league_detail_set", {"detailed": suivantes}))
	return puce

static func _bande_partie(parent: Node, app: Control, profile: RefCounted, majs: Array[Callable], regler: Callable) -> void:
	var parts := _bande(parent, "Partie", "M5 4h12l3 3v13H4V4z M8 4v6h8V4 M8 20v-6h8v6", "PARTIE", TURQUOISE)
	_derniere_sauvegarde(parts[1], app)
	var zone: HBoxContainer = parts[2]
	var sauvegarde := _groupe(zone, "SAUVEGARDE AUTOMATIQUE")
	var tuiles := C.h(10)
	tuiles.name = "PreferencesAutosave"
	tuiles.tooltip_text = "Sauvegarde complète à la fin d’une avance du calendrier. Chaque décision est notée aussitôt ; la fermeture et « Sauvegarder » enregistrent toujours tout."
	sauvegarde.add_child(tuiles)
	for choix: Array in [["jour", "Chaque jour", "clock"], ["semaine", "Chaque semaine", "calendar"], ["mois", "Chaque mois", "hourglass"]]:
		var tuile := _tuile(choix[1], choix[2])
		tuile.name = "PreferencesAutosave_" + choix[0]
		tuile.tooltip_text = tuiles.tooltip_text
		tuiles.add_child(tuile)
		tuile.pressed.connect(func(): regler.call("autosave", choix[0]))
		majs.append(func(): _choisir_tuile(tuile, str(profile.data.get("autosave", "semaine")) == choix[0], choix[2]))
	_conseil(sauvegarde, app)
	zone.add_child(_filet_vertical())
	_gabi(zone, app)
	zone.add_child(_filet_vertical())
	var raccourcis := _groupe(zone, "RACCOURCIS CLAVIER")
	(raccourcis.get_child(0) as Control).name = "PreferencesShortcuts"
	touches(raccourcis, 3)

## Raccourcis en touches dessinées, `colonnes` par ligne.
static func touches(parent: Node, colonnes: int) -> void:
	var grille := GridContainer.new()
	grille.name = "ReglagesTouches"
	grille.columns = colonnes
	grille.add_theme_constant_override("h_separation", C.px(24))
	grille.add_theme_constant_override("v_separation", C.px(8))
	parent.add_child(grille)
	for ligne: Array in Raccourcis.TABLE:
		var rang := C.h(8)
		rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var touche := PanelContainer.new()
		var cle := _pastille(Charte.PANNEAU_3, 10)
		cle.set_corner_radius_all(maxi(3, C.px(8)))
		cle.border_color = Charte.IVOIRE_3
		cle.border_width_bottom = maxi(1, C.px(3))
		cle.content_margin_top = 0
		cle.content_margin_bottom = C.px(2)
		touche.add_theme_stylebox_override("panel", cle)
		touche.mouse_filter = Control.MOUSE_FILTER_IGNORE
		touche.add_child(C.label(str(ligne[0]), 20, Charte.IVOIRE, true, 700))
		rang.add_child(touche)
		rang.add_child(C.label(str(ligne[1]), 21, Charte.IVOIRE_2))
		grille.add_child(rang)

## Conseil exigeant ou détente (native/engine/renvoi-manager.cjs) : en détente, le manager n'est jamais renvoyé. Réglage de la carrière,
## absent d'une carrière créée avant la règle, grisé tant que le manager est sans club.
static func _conseil(parent: Node, app: Control) -> void:
	var renvoi: Variant = app.model.get("clubLife", {}).get("renvoiManager") if app._has_career() else null
	if not renvoi is Dictionary: return
	var ligne := C.h(10)
	parent.add_child(ligne)
	ligne.add_child(_legende("CONSEIL", 0))
	var choix := {"detente": bool(renvoi.get("detente", false))}
	var majs: Array[Callable] = []
	var rang := _segments(ligne, "PreferencesConseil", ["Exigeant", "Détente"], ["exigeant", "detente"], majs, func(): return "detente" if choix.detente else "exigeant", func(valeur: String):
		if (valeur == "detente") == choix.detente or not app._command("renvoi_detente", {"oui":valeur == "detente"}): return
		choix.detente = valeur == "detente"
		for maj: Callable in majs: maj.call())
	var sans_club := str(renvoi.get("etape", "")) == "sans_club"
	for bouton: Button in rang.find_children("*", "Button", true, false): Ferme.si(bouton, sans_club, "sans_club", "", Ferme.ECRAN)
	if sans_club: Ferme.etiquette(ligne, Rect2(), "sans_club", "PreferencesConseilClosed")
	for maj: Callable in majs: maj.call()

## Pastille « ✓ date » de la dernière sauvegarde complète ; elle suit une sauvegarde faite depuis la page.
static func _derniere_sauvegarde(parent: Node, app: Control) -> void:
	var pastille := C.chip("", TURQUOISE)
	pastille.name = "ReglagesSauvegarde"
	pastille.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pastille.tooltip_text = "Dernière sauvegarde complète"
	var texte := pastille.get_child(0) as Label
	texte.name = "ReglagesSauvegardeDate"
	pastille.remove_child(texte)
	var rang := C.h(8)
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pastille.add_child(rang)
	rang.add_child(_image("M5 12.5l4.5 4.5L19 7.5", TURQUOISE, 22))
	rang.add_child(texte)
	parent.add_child(pastille)
	var lire := func():
		var info: Variant = app.model.get("meta", {}).get("autosave")
		var date := str(info.get("lastSave", "")) if info is Dictionary and info.get("lastSave") != null else ""
		texte.text = ShellBarre._short_date(date)
		pastille.visible = not texte.text.is_empty()
	lire.call()
	var suivi := Timer.new()
	suivi.wait_time = .5
	suivi.autostart = true
	suivi.timeout.connect(lire)
	pastille.add_child(suivi)

## Gabi : son visage, la pastille « Premiers pas » et l'accès à son aide.
static func _gabi(parent: Node, app: Control) -> void:
	var bloc := C.h(14)
	bloc.name = "ReglagesGabi"
	parent.add_child(bloc)
	var coach: Variant = app.get("coach")
	if is_instance_valid(coach) and coach.get("portrait") != null:
		var cote := C.px(104)
		var rond := Panel.new()
		rond.custom_minimum_size = Vector2(cote, cote)
		rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		rond.add_theme_stylebox_override("panel", _pastille(Charte.VERT_FRANC, 0))
		bloc.add_child(rond)
		var visage := GabiPortrait.new()
		visage.name = "ReglagesGabiVisage"
		visage.framing = "medaillon"
		rond.add_child(visage)
		visage.size = Vector2(cote, cote)
	var colonne := C.v(8)
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	bloc.add_child(colonne)
	colonne.add_child(C.label("Gabi", 30, Charte.IVOIRE, true, 700))
	var guide: Variant = coach.profile if is_instance_valid(coach) and coach.get("profile") != null else null
	if guide != null:
		var rang := C.h(10)
		colonne.add_child(rang)
		var pas := _interrupteur("PreferencesPremiersPas", "Premiers pas · Gabi")
		rang.add_child(pas)
		rang.add_child(_legende("PREMIERS PAS", 0))
		pas.set_pressed_no_signal(str(PremiersPasGuide.etat(guide.data).fin) != "masque")
		pas.toggled.connect(func(v: bool):
			if v: PremiersPasGuide.remettre(guide)
			else: PremiersPasGuide.masquer(guide))
		# Voix de Gabi : active par défaut (Léo, 19/12/2026) ; un clic la coupe ou la rétablit, retenu dans les préférences.
		if app.get("user_preferences") != null:
			var rang_voix := C.h(10)
			colonne.add_child(rang_voix)
			var voix := _interrupteur("PreferencesGabiVoice", "Voix de Gabi")
			rang_voix.add_child(voix)
			voix.tooltip_text = ""  # Règle de Léo : ni son ni bulle au survol.
			rang_voix.add_child(_legende("VOIX", 0))
			voix.set_pressed_no_signal(bool(app.user_preferences.data.get("gabi_voice", true)))
			voix.toggled.connect(func(v: bool): app.user_preferences.set_value("gabi_voice", v))
		# « Je connais la maison » les a masqués : un bouton les ramène, Gabi les remontre au Bureau.
		if str(PremiersPasGuide.etat(guide.data).fin) == "masque" and PremiersPasGuide.avant_premiere_journee(app.model):
			var revoir := _action("Revoir les premiers pas", "PreferencesRevoirPremiersPas", func():
				PremiersPasGuide.remettre(guide)
				app.call_deferred("_navigate", "Bureau"))
			revoir.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			colonne.add_child(revoir)
	var aide := _action("Aide du coach", "PreferencesCoachHelp", func(): app.call_deferred("_open_coach"))
	aide.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	colonne.add_child(aide)
	if app.route != "Match":
		var accueil := _action("Revoir l'accueil de Gabi", "PreferencesRevoirAccueil", func(): app.call_deferred("_revoir_accueil"))
		accueil.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		colonne.add_child(accueil)

# --- Pièces ---------------------------------------------------------------------------------------------------------

static func _image(svg: String, teinte: Color, cote: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = _texture(svg, teinte)
	image.custom_minimum_size = Vector2(C.px(cote), C.px(cote))
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

static func _texture(trace: String, teinte: Color) -> Texture2D:
	var cle := trace + teinte.to_html()
	if _images.has(cle): return _images[cle]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [trace, teinte.to_html(false)]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	_images[cle] = ImageTexture.create_from_image(image)
	return _images[cle]

static func _filet_vertical(marge: float = 8) -> Control:
	var filet := ColorRect.new()
	filet.color = Color(Charte.CREME, .1)
	filet.custom_minimum_size.x = 1
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if marge <= 0: filet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return filet

static func _legende(texte: String, largeur: float) -> Label:
	var label := C.label(texte, 19, Charte.IVOIRE_2, true, 700)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if largeur > 0: label.custom_minimum_size.x = C.px(largeur)
	return label

## Petit titre au-dessus d'une famille de commandes ; rend la colonne.
static func _groupe(parent: Node, titre: String) -> VBoxContainer:
	var colonne := C.v(10)
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(colonne)
	colonne.add_child(_legende(titre, 0))
	return colonne

static func _pastille(couleur: Color, marge: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(Charte.RAYON_PILULE)
	style.anti_aliasing = true
	style.content_margin_left = C.px(marge)
	style.content_margin_right = C.px(marge)
	return style

static func _contour(base: StyleBoxFlat, couleur: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = base.duplicate()
	style.border_color = Color(couleur, .8)
	style.set_border_width_all(maxi(1, C.px(2)))
	return style

static func _anneau() -> StyleBoxFlat:
	var style := _pastille(Color.TRANSPARENT, 0)
	style.draw_center = false
	style.border_color = Charte.OR
	style.set_border_width_all(2)
	style.set_expand_margin_all(2)
	return style

static func _police(controle: Control, taille: float) -> void:
	controle.add_theme_font_override("font", C.BOLD)
	controle.add_theme_font_size_override("font_size", C.font_px(taille))

## Bouton secondaire en pilule à contour.
static func _action(texte: String, nom: String, appel: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = texte
	habiller_action(bouton)
	bouton.pressed.connect(appel)
	return bouton

static func habiller_action(bouton: Button) -> void:
	bouton.set_meta("immersive_style_applied", true)
	_police(bouton, 22)
	bouton.custom_minimum_size.y = maxi(25, C.px(46))
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bouton.add_theme_stylebox_override("normal", _contour(_pastille(Color(Charte.PANNEAU, 0.0), 22), Color(Charte.CREME, .25)))
	bouton.add_theme_stylebox_override("hover", _contour(_pastille(Charte.PANNEAU_3, 22), Charte.IVOIRE_3))
	bouton.add_theme_stylebox_override("pressed", _contour(_pastille(Charte.SELECTION, 22), Charte.CREME))
	bouton.add_theme_stylebox_override("disabled", _pastille(Charte.PANNEAU_2, 22))
	bouton.add_theme_stylebox_override("focus", _anneau())
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: bouton.add_theme_color_override(etat, Charte.IVOIRE)

## Rail sombre d'un choix à plusieurs pastilles.
static func _piste(parent: Node) -> HBoxContainer:
	var cadre := PanelContainer.new()
	cadre.set_meta("immersive_style_applied", true)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_theme_stylebox_override("panel", _pastille(Charte.PANNEAU_2, 4))
	cadre.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(cadre)
	var rang := C.h(2)
	cadre.add_child(rang)
	return rang

static func _segment(texte: String, svg: String = "") -> Button:
	var bouton := Button.new()
	bouton.text = texte
	bouton.set_meta("immersive_style_applied", true)
	_police(bouton, 21)
	bouton.custom_minimum_size.y = maxi(25, C.px(44))
	if not svg.is_empty():
		bouton.icon = _texture(svg, Charte.IVOIRE_2)
		bouton.expand_icon = true
		bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.custom_minimum_size.x = maxi(34, C.px(76))
		bouton.add_theme_constant_override("icon_max_width", C.px(28))
	bouton.add_theme_stylebox_override("focus", _anneau())
	_choisir(bouton, false, svg)
	return bouton

## Pastille choisie : aplat crème, texte sombre ; sinon texte gris-vert sur le rail.
static func _choisir(bouton: Button, choisi: bool, svg: String = "") -> void:
	bouton.set_meta("choisi", choisi)
	var encre := Charte.ENCRE if choisi else Charte.IVOIRE_2
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: bouton.add_theme_color_override(etat, encre if choisi or etat != "font_hover_color" else Charte.IVOIRE)
	var fond := _pastille(Charte.CREME if choisi else Color(Charte.CREME, 0.0), 16)
	var survol := _pastille(Charte.CREME if choisi else Charte.PANNEAU_3, 16)
	bouton.add_theme_stylebox_override("normal", fond)
	for etat: String in ["hover", "pressed", "hover_pressed"]: bouton.add_theme_stylebox_override(etat, survol)
	if not svg.is_empty(): bouton.icon = _texture(svg, encre)

## Choix en pastilles : le rail porte le nom de la préférence, chaque pastille `<nom>_<valeur>`.
static func _segments(parent: Node, nom: String, libelles: Array, valeurs: Array, majs: Array[Callable], lire: Callable, ecrire: Callable) -> Control:
	var rang := _piste(parent)
	rang.name = nom
	for i in valeurs.size():
		var valeur: String = valeurs[i]
		var bouton := _segment(libelles[i])
		bouton.name = nom + "_" + valeur
		rang.add_child(bouton)
		bouton.pressed.connect(func(): ecrire.call(valeur))
		majs.append(func():
			_choisir(bouton, lire.call() == valeur)
			if rang.tooltip_text != "": bouton.tooltip_text = rang.tooltip_text)
	return rang

## Curseur vertical façon table de mixage : valeur au-dessus, pictogramme et nom dessous ; rouge à zéro.
static func _curseur(parent: Node, nom: String, libelle: String, svg: String, majs: Array[Callable], lire: Callable, ecrire: Callable, actif: bool) -> void:
	var colonne := C.v(4)
	colonne.custom_minimum_size.x = C.px(164)
	parent.add_child(colonne)
	var valeur := C.label("", 28, BLEU, true, 800)
	valeur.name = nom + "Valeur"
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(valeur)
	var curseur := VSlider.new()
	curseur.name = nom
	curseur.min_value = 0
	curseur.max_value = 100
	curseur.step = 1
	curseur.editable = actif
	curseur.focus_mode = Control.FOCUS_ALL
	curseur.accessibility_name = "Volume " + libelle.to_lower()
	curseur.custom_minimum_size = Vector2(C.px(64), C.px(96))
	curseur.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	curseur.size_flags_vertical = Control.SIZE_EXPAND_FILL
	curseur.set_meta("immersive_style_applied", true)
	curseur.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var rail := _pastille(Charte.PANNEAU_3, 7)
	curseur.add_theme_stylebox_override("slider", rail)
	colonne.add_child(curseur)
	var picto := _image(svg, Charte.IVOIRE_2, 28)
	picto.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	colonne.add_child(picto)
	var texte := C.label(libelle, 21, Charte.IVOIRE_2)
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(texte)
	var peindre := func(v: int):
		var teinte := ROUGE if v == 0 else BLEU
		valeur.text = "%d %%" % v
		valeur.add_theme_color_override("font_color", teinte)
		texte.add_theme_color_override("font_color", ROUGE if v == 0 else Charte.IVOIRE_2)
		picto.texture = _texture(SVG_MUET if v == 0 and svg == SVG_SON else svg, ROUGE if v == 0 else Charte.IVOIRE_2)
		var plein := _pastille(teinte, 7)
		curseur.add_theme_stylebox_override("grabber_area", plein)
		curseur.add_theme_stylebox_override("grabber_area_highlight", plein)
	var bouton := _curseur_poignee(Charte.CREME)
	curseur.add_theme_icon_override("grabber", bouton)
	curseur.add_theme_icon_override("grabber_highlight", _curseur_poignee(Color.WHITE))
	curseur.add_theme_icon_override("grabber_disabled", _curseur_poignee(Charte.IVOIRE_3))
	curseur.focus_entered.connect(func(): curseur.add_theme_icon_override("grabber", _curseur_poignee(Charte.OR)))
	curseur.focus_exited.connect(func(): curseur.add_theme_icon_override("grabber", bouton))
	# Pendant le glissement, seul le chiffre suit ; l'enregistrement a lieu au lâcher (un clic, une flèche : aussitôt).
	var glisse := [false]
	curseur.drag_started.connect(func(): glisse[0] = true)
	curseur.drag_ended.connect(func(_change: bool):
		glisse[0] = false
		if int(curseur.value) != int(lire.call()): ecrire.call(int(curseur.value)))
	curseur.value_changed.connect(func(v: float):
		peindre.call(int(v))
		if not glisse[0]: ecrire.call(int(v)))
	majs.append(func():
		curseur.set_value_no_signal(lire.call())
		peindre.call(int(lire.call())))

static func _curseur_poignee(couleur: Color) -> Texture2D:
	var l := maxi(18, C.px(48))
	var h := maxi(8, C.px(20))
	var cle := "poignee%d_%d%s" % [l, h, couleur.to_html()]
	if _images.has(cle): return _images[cle]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><rect width="%d" height="%d" rx="%d" fill="#%s"/></svg>' % [l, h, l, h, h / 3, couleur.to_html(false)]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	_images[cle] = ImageTexture.create_from_image(image)
	return _images[cle]

static func _interrupteur(nom: String, accessible: String) -> CheckButton:
	var bouton := CheckButton.new()
	bouton.name = nom
	bouton.accessibility_name = accessible
	bouton.tooltip_text = accessible
	habiller_interrupteur(bouton)
	return bouton

## Bascule verte ou grise, sur une case à cocher ou un interrupteur.
static func habiller_interrupteur(bouton: Button) -> void:
	bouton.set_meta("immersive_style_applied", true)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	bouton.add_theme_stylebox_override("focus", _anneau())
	var l := maxi(36, C.px(76))
	var h := maxi(20, C.px(40))
	for paire: Array in [["checked", true, 1.0], ["unchecked", false, 1.0], ["checked_disabled", true, .45], ["unchecked_disabled", false, .45]]:
		var cle := "bascule%d_%d_%s" % [l, h, paire[0]]
		if not _images.has(cle):
			var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><rect width="%d" height="%d" rx="%d" fill="#%s" opacity="%s"/><circle cx="%d" cy="%d" r="%d" fill="#%s" opacity="%s"/></svg>' % [l, h, l, h, h / 2,
				VERT.to_html(false) if paire[1] else "3a4647", str(paire[2]), l - h / 2 if paire[1] else h / 2, h / 2, h / 2 - 3, Charte.CREME.to_html(false), str(paire[2])]
			var image := Image.new()
			if image.load_svg_from_string(svg) == OK: _images[cle] = ImageTexture.create_from_image(image)
		bouton.add_theme_icon_override(paire[0], _images.get(cle))
		bouton.add_theme_icon_override(str(paire[0]) + "_mirrored", _images.get(cle))
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER

## Vignette cliquable : le dessin, son nom dessous, entourée de la couleur de la bande quand elle est choisie.
static func _vignette(parent: Node, nom: String, sorte: String, libelle: String, largeur: float, majs: Array[Callable], choisie: Callable, appel: Callable, differe: Callable = Callable()) -> void:
	var dessin_h := C.px(122)
	var texte_h := maxi(18, C.px(34))
	var bouton := Button.new()
	bouton.name = nom
	bouton.set_meta("immersive_style_applied", true)
	bouton.accessibility_name = libelle
	bouton.custom_minimum_size = Vector2(C.px(largeur), dessin_h + texte_h)
	for etat: String in ["normal", "hover", "pressed", "disabled"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	var focus := _anneau()
	focus.set_corner_radius_all(maxi(3, C.px(12)))
	bouton.add_theme_stylebox_override("focus", focus)
	parent.add_child(bouton)
	var dessin := Vignette.new()
	dessin.sorte = sorte
	dessin.teinte = VIOLET
	dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dessin.size = Vector2(C.px(largeur), dessin_h)
	bouton.add_child(dessin)
	var texte := C.label(libelle, 23, Charte.IVOIRE_2, true, 700)
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.position = Vector2(0, dessin_h + 1)
	texte.size = Vector2(C.px(largeur), texte_h)
	bouton.add_child(texte)
	bouton.mouse_entered.connect(func(): if not bouton.disabled: dessin.modulate = Color(1.15, 1.15, 1.15))
	bouton.mouse_exited.connect(func(): dessin.modulate = Color.WHITE)
	bouton.pressed.connect(appel)
	majs.append(func():
		var oui: bool = choisie.call()
		bouton.set_meta("choisi", oui)
		dessin.choisie = oui
		dessin.queue_redraw()
		texte.add_theme_color_override("font_color", VIOLET if oui else Charte.IVOIRE_2)
		if differe.is_valid():
			var raison: String = differe.call()
			Ferme.si(bouton, not raison.is_empty(), "mode_calme", raison, Ferme.ECRAN)
			bouton.modulate.a = .45 if bouton.disabled else 1.0)

static func _tuile(libelle: String, icone: String) -> Button:
	var bouton := Button.new()
	bouton.set_meta("immersive_style_applied", true)
	bouton.text = libelle
	_police(bouton, 21)
	bouton.icon = C.icon_texture(icone, Charte.IVOIRE_2)
	bouton.expand_icon = true
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	bouton.add_theme_constant_override("icon_max_width", C.px(38))
	# Un peu plus large quand le plancher de 12 px grossit le libellé (1280 × 720).
	bouton.custom_minimum_size = Vector2(C.px(184 if C.plancher > C.px(21) else 170), C.px(112))
	bouton.add_theme_stylebox_override("focus", _anneau())
	return bouton

static func _choisir_tuile(bouton: Button, choisie: bool, icone: String) -> void:
	bouton.set_meta("choisi", choisie)
	var encre := TURQUOISE if choisie else Charte.IVOIRE_2
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(TURQUOISE, .14) if choisie else Charte.PANNEAU_2
	fond.set_corner_radius_all(maxi(3, C.px(16)))
	fond.border_color = TURQUOISE
	fond.set_border_width_all(maxi(1, C.px(3)) if choisie else 0)
	for cote: String in ["left", "right", "top", "bottom"]: fond.set("content_margin_" + cote, C.px(10))
	var survol: StyleBoxFlat = fond.duplicate()
	if not choisie: survol.bg_color = Charte.PANNEAU_3
	bouton.add_theme_stylebox_override("normal", fond)
	for etat: String in ["hover", "pressed"]: bouton.add_theme_stylebox_override(etat, survol)
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: bouton.add_theme_color_override(etat, encre)
	bouton.icon = C.icon_texture(icone, encre)
