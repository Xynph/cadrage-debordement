extends RefCounted
const SonPrefs := preload("res://audio/sound_preferences.gd")
const Ferme = preload("res://ui/ferme.gd")
const FocusLater := preload("res://ui/focus_later.gd")
const G = preload("res://ui/carnet_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Dialogs = preload("res://ui/immersive08/dialogs.gd")
const Raccourcis = preload("res://ui/raccourcis_clavier.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const PremiersPasGuide = preload("res://guide/gabi_premiers_pas.gd")
const LeagueDetail = preload("res://ui/league_detail_view.gd")
const PackViews = preload("res://ui/pack_views.gd")
const Match3D = preload("res://match_3d.gd")
const Legacy = preload("res://ui/immersive08/legacy_style.gd")
const ONGLET_IDENTITES := "Personnalisation"
const META_ONGLET_ACCUEIL := "accueil_parametres_onglet"

static func open(app: Control, profile: RefCounted) -> AcceptDialog:
	for child in app.get_children():
		if child is ConfirmationDialog and child.visible: return null
	app._clear_dialogs()
	var dialog := AcceptDialog.new()
	dialog.name = "PreferencesDialog"
	var width := 880 if app.get_window().size.x>=1920 else 740
	app._prepare_dialog(dialog,width)
	dialog.title = "Paramètres"
	dialog.get_ok_button().text = "FERMER"
	# Les onglets restent fixes en haut : seul le contenu de chaque onglet défile (jamais la rangée d'onglets).
	var content := C.v(10)
	content.custom_minimum_size = Vector2(width-62,400)
	C.fill(content,true)
	dialog.add_child(content)
	Dialogs.dress_title(dialog)
	var parts := _fill(app, profile, content, func(): dialog.hide(); dialog.queue_free())
	# Pied de fenêtre : filet puis bouton principal aligné à droite (plus de bouton flottant au milieu).
	content.add_child(C.rule())
	var footer := dialog.get_ok_button().get_parent()
	if footer is BoxContainer: (footer as BoxContainer).alignment = BoxContainer.ALIGNMENT_END
	dialog.get_ok_button().custom_minimum_size = Vector2(maxi(150,C.px(240)),maxi(36,C.px(52)))
	# Dans le pied, à côté de FERMER : la réinitialisation vaut pour tous les onglets et reste visible quand
	# l'onglet Confort s'allonge en carrière (vitesse du monde).
	var reset := dialog.add_button("Réinitialiser ces préférences")
	reset.name = "PreferencesReset"
	reset.custom_minimum_size.y = dialog.get_ok_button().custom_minimum_size.y
	reset.pressed.connect(parts.reset)
	var initial_salary_period := str(profile.data.salary_period) + str(profile.data.get("attributs_echelle","100"))
	var close := func():
		if initial_salary_period != str(profile.data.salary_period) + str(profile.data.get("attributs_echelle","100")): app.call_deferred("_render",false)
		dialog.queue_free()
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	app.add_child(dialog)
	parts.refresh.call()
	# Grands écrans : le dialogue gagne en hauteur pour que l'onglet Affichage tienne entier dans sa zone défilante.
	Dialogs.show_centered(dialog,Vector2i(width,680 if app.get_window().size.y>=1080 else 600))
	FocusLater.grab(parts.focus)
	return dialog

## Écran « Réglages » de la coque (règle « jamais de petite fenêtre ») : mêmes onglets et mêmes réglages que la
## fenêtre des paramètres (encore ouverte hors carrière), montés dans la zone de contenu. Les réglages s'appliquent
## aussitôt ; « Réinitialiser » est au pied de l'écran.
static func page(app: Control, profile: RefCounted, depuis_accueil: bool = false) -> Control:
	var content := C.v(10)
	content.name = "PreferencesPage"
	C.fill(content,true)
	if profile == null:
		var indisponible := C.wrap("Les réglages locaux sont indisponibles : le profil n'a pas pu être lu.",20,C.ALERT)
		if depuis_accueil:
			var tabs := _tabs(content)
			_page(tabs, "Confort").add_child(indisponible)
			_ajouter_identites(app, tabs)
		else:
			content.add_child(indisponible)
		return content
	var parts := _fill(app, profile, content, Callable(), true, depuis_accueil)
	var filet := C.rule()
	content.add_child(filet)
	var footer := C.h(12)
	footer.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(footer)
	var reset := G.button("Réinitialiser ces préférences", parts.reset)
	reset.name = "PreferencesReset"
	reset.custom_minimum_size.y = maxi(36,C.px(52))
	footer.add_child(reset)
	if depuis_accueil:
		var tabs: TabContainer = parts.tabs
		# Même habillage que les Réglages en carrière : sans lui, les libellés restent foncés sur le fond foncé.
		Legacy.apply(content, PackViews.Editorial.BRASS)
		_ajouter_identites(app, tabs)
		var afficher_reglages := func(index: int):
			var reglages := tabs.get_tab_title(index) != ONGLET_IDENTITES
			parts.introduction.visible = reglages
			filet.visible = reglages
			footer.visible = reglages
			if reglages: parts.refresh.call()
			else: parts.error.hide()
		tabs.tab_changed.connect(afficher_reglages)
		afficher_reglages.call(tabs.current_tab)
	else:
		parts.refresh.call()
	return content

## Contenu commun à la fenêtre et à l'écran Réglages. `quitter` referme la fenêtre avant d'ouvrir un autre écran
## (sans effet sur l'écran Réglages) ; `en_page` redessine la coque quand l'unité des salaires change.
static func _fill(app: Control, profile: RefCounted, content: VBoxContainer, quitter: Callable, en_page: bool = false, depuis_accueil: bool = false) -> Dictionary:
	var leave := func():
		if quitter.is_valid(): quitter.call()
	var introduction := C.card("")
	content.add_child(introduction)
	var masthead := C.h(16)
	C.content(introduction).add_child(masthead)
	var description := C.v(5)
	C.fill(description)
	masthead.add_child(description)
	description.add_child(C.label("TON POSTE DE MANAGER",18,C.GOLD,true,700))
	description.add_child(C.label("Confort de jeu",32,C.IVORY,true,700))
	masthead.add_child(C.photo("club-forest",Vector2(190,78)))
	var tabs := _tabs(content)
	var comfort := _page(tabs,"Confort")
	var sound := _page(tabs,"Son")
	var display := _page(tabs,"Affichage")
	var shortcuts := _page(tabs,"Raccourcis clavier")
	# L'onglet choisi survit au redessin de la page (réponse du moteur, mesure de la machine) : retenu comme les autres écrans.
	if not depuis_accueil:
		tabs.current_tab = clampi(int(app.management_ui.get("reglages_onglet",0)),0,tabs.get_tab_count() - 1)
		tabs.tab_changed.connect(func(index: int): app.management_ui["reglages_onglet"] = index)
	# Section « Son » en tête de Confort (le volume global n'est plus rangé sous la caméra) ; les canaux détaillés sont dans l'onglet Son.
	var titre_son := C.label("SON",20,C.GOLD,true,700)
	comfort.add_child(titre_son)
	var volume := _volume(comfort,"Volume global","PreferencesVolume")
	comfort.add_child(C.label("CAMÉRA ET ACCESSIBILITÉ" if Match3D.actif() else "ACCESSIBILITÉ",20,C.GOLD,true,700))
	# Même ligne « libellé à gauche, réglage à droite » que les autres réglages (police et taille identiques).
	var motion_row := G.h(12); comfort.add_child(motion_row)
	var motion_label := G.label("Mouvement réduit · mode calme",14); G.fill(motion_label); motion_row.add_child(motion_label)
	var motion := CheckButton.new()
	motion.name = "PreferencesMotion"; motion.custom_minimum_size.y = 36
	motion.accessibility_name = "Mouvement réduit · mode calme"
	motion_row.add_child(motion)
	# Plus de phrase d'aide : le mode calme s'explique en infobulle (ligne et case).
	var calme := "Le mode calme garde une caméra tactique fixe. Les joueurs, les sons et les bulles restent disponibles." if Match3D.actif() else ""
	motion_label.tooltip_text = calme
	motion.tooltip_text = calme
	var camera := _choice(comfort,"Caméra préférée",["TV","Vue de dessus","Action"],"PreferencesCamera")
	var camera_ferme := Ferme.etiquette(camera.get_parent(), Rect2(), "mode_calme", "PreferencesCameraClosed")
	var quality := _choice(comfort,"Qualité de la scène",["Économie","Équilibrée","Détaillée"],"PreferencesQuality")
	# Réglages du match 3D (match_3d.gd) : leur ligne entière disparaît avec lui.
	for reglage: Control in [camera,quality]: reglage.get_parent().visible = Match3D.actif()
	# Carrière Monde : championnats en détail complet ou en consultation, modifiables en cours
	# de partie (effet dès la semaine suivante, comme le niveau de détail de FM).
	var leagues: Variant = app.model.get("clubLife", {}).get("leagueDetail", {})
	if leagues is Dictionary and bool(leagues.get("available", false)):
		comfort.add_child(C.label("VITESSE DU MONDE",20,C.GOLD,true,700))
		var detailed: Array = []
		for league: Dictionary in leagues.get("leagues", []):
			if bool(league.get("next", league.get("detailed", true))): detailed.append(str(league.get("id", "")))
		var detail_count := C.label("%d championnat%s en détail" % [detailed.size(), "s" if detailed.size() > 1 else ""],17,C.MUTED)
		detail_count.tooltip_text = "Les autres championnats sont suivis en consultation."
		comfort.add_child(detail_count)
		LeagueDetail.request_benchmark(app)
		var gauge_box := G.v(4)
		gauge_box.name = "PreferencesLeagueSpeed"
		comfort.add_child(gauge_box)
		var refresh_gauge := LeagueDetail.gauge(gauge_box, app, detailed, true)
		LeagueDetail.watch_benchmark(app, gauge_box, refresh_gauge)
		var choose := G.button("Championnats suivis…", func():
			leave.call()
			LeagueDetail.open_career(app))
		choose.name = "PreferencesLeagueDetail"
		comfort.add_child(choose)
	# Réglage de la carrière (envoyé au moteur, pas au profil) : absent hors carrière, grisé en match ou en fin de partie.
	var decisions: Variant = app.model.get("decisions") if not depuis_accueil and app._has_career() else null
	var difficulty: Variant = decisions.get("difficulty") if decisions is Dictionary else null
	if difficulty is Dictionary and not difficulty.get("options", []).is_empty():
		comfort.add_child(C.label("ADVERSAIRES",20,C.GOLD,true,700))
		var options: Array = difficulty.options
		var opponent := _choice(comfort,"Entraîneurs adverses",options.map(func(option: Dictionary): return str(option.get("label", ""))),"PreferencesOpponentLevel")
		var ids: Array = options.map(func(option: Dictionary): return option.get("id"))
		opponent.select(ids.find(difficulty.get("selected")))
		if Ferme.si(opponent, not difficulty.get("available", false), Ferme.periode(app), "", Ferme.ECRAN): Ferme.etiquette(opponent.get_parent(), Rect2(), Ferme.periode(app), "PreferencesOpponentLevelClosed")
		opponent.item_selected.connect(func(index: int):
			if not app._command("set_opponent_level", {"level":ids[index]}): opponent.select(ids.find(app.model.get("decisions", {}).get("difficulty", {}).get("selected"))))
	# Conseil exigeant ou détente (native/engine/renvoi-manager.cjs) : même réglage que l'écran Réglages (ui/reglages_images.gd, _conseil).
	var renvoi: Variant = app.model.get("clubLife", {}).get("renvoiManager") if not depuis_accueil and app._has_career() else null
	if renvoi is Dictionary:
		var conseil := _choice(comfort,"Conseil",["Exigeant","Détente"],"PreferencesConseil")
		conseil.select(1 if bool(renvoi.get("detente", false)) else 0)
		if Ferme.si(conseil, str(renvoi.get("etape", "")) == "sans_club", "sans_club", "", Ferme.ECRAN): Ferme.etiquette(conseil.get_parent(), Rect2(), "sans_club", "PreferencesConseilClosed")
		conseil.item_selected.connect(func(index: int):
			if not app._command("renvoi_detente", {"oui":index == 1}): conseil.select(1 - index))
	comfort.add_child(C.label("SAUVEGARDE",20,C.GOLD,true,700))
	var autosave := _choice(comfort,"Sauvegarde automatique",["Chaque jour","Chaque semaine","Chaque mois"],"PreferencesAutosave")
	# Guide des premiers pas de Gabi : pastille pour le masquer ou le remettre (profil du guide, hors carrière).
	var guide_profile: Variant = app.coach.profile if is_instance_valid(app.get("coach")) and app.coach.get("profile") != null else null
	var premiers_pas: CheckButton = null
	if guide_profile != null:
		comfort.add_child(C.label("GABI",20,C.GOLD,true,700))
		var pas_row := G.h(12); comfort.add_child(pas_row)
		var pas_label := G.label("Premiers pas",14); G.fill(pas_label); pas_row.add_child(pas_label)
		premiers_pas = CheckButton.new()
		premiers_pas.name = "PreferencesPremiersPas"; premiers_pas.custom_minimum_size.y = 36
		premiers_pas.accessibility_name = "Premiers pas · Gabi"
		pas_row.add_child(premiers_pas)
		premiers_pas.set_pressed_no_signal(str(PremiersPasGuide.etat(guide_profile.data).fin) != "masque")
		premiers_pas.toggled.connect(func(value: bool):
			if value: PremiersPasGuide.remettre(guide_profile)
			else: PremiersPasGuide.masquer(guide_profile))
	var voix_gabi := G.h(12); comfort.add_child(voix_gabi)
	var voix_label := G.label("Voix de Gabi",14); G.fill(voix_label); voix_gabi.add_child(voix_label)
	var voix_bouton := CheckButton.new()
	voix_bouton.name = "PreferencesGabiVoice"; voix_bouton.custom_minimum_size.y = 36
	voix_bouton.accessibility_name = "Voix de Gabi"
	voix_gabi.add_child(voix_bouton)
	voix_bouton.set_pressed_no_signal(bool(profile.data.get("gabi_voice",true)))
	voix_bouton.toggled.connect(func(value: bool): profile.set_value("gabi_voice",value))
	if app.route != "Match":
		var revoir_accueil := Button.new()
		revoir_accueil.name = "PreferencesRevoirAccueil"; revoir_accueil.text = "Revoir l'accueil de Gabi"
		revoir_accueil.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		revoir_accueil.pressed.connect(func(): app.call_deferred("_revoir_accueil"))
		comfort.add_child(revoir_accueil)
	autosave.tooltip_text = "Sauvegarde complète à la fin d’une avance du calendrier. Chaque décision est notée aussitôt ; la fermeture et « Sauvegarder » enregistrent toujours tout."
	var sound_profile: RefCounted = app.soundscape.preferences if is_instance_valid(app.soundscape) else null
	_titre_info(sound,"MIXAGE DE L’INTERFACE ET DU STADE","Les sons d’interface et l’ambiance du stade ont chacun leur volume. 0 coupe le canal. L’ambiance accompagne le direct visible. Le volume global garde son réglage.")
	var interface_volume := _volume(sound,"Sons d’interface","PreferencesInterfaceVolume")
	var stadium_volume := _volume(sound,"Ambiance du stade","PreferencesStadiumVolume")
	var match_sounds := _flag(sound,"Sons de match (public, sifflets, ambiance du stade)","PreferencesMatchSounds")
	var music_volume := _volume(sound,"Musique","PreferencesMusicVolume")
	var music_on := _flag(sound,"Musique","PreferencesMusicOn")
	if SonPrefs.coupe():
		titre_son.visible = false
		(volume.get_parent() as Control).visible = false
		var rang_son := sound.get_parent().get_index()
		tabs.set_tab_hidden(rang_son, true)
		if tabs.current_tab == rang_son: tabs.current_tab = 0
	display.add_child(C.label("AFFICHAGE ET UNITÉS",20,C.GOLD,true,700))
	var screen_count := 0 if DisplayServer.get_name() == "headless" else DisplayServer.get_screen_count()
	var screen_labels := ["Automatique"]
	if screen_count > 0:
		var primary := DisplayServer.get_primary_screen()
		for index in range(screen_count):
			var size := DisplayServer.screen_get_size(index)
			var suffix := " (principal)" if index == primary else ""
			screen_labels.append("Écran %d%s · %d × %d" % [index+1,suffix,size.x,size.y])
	var screen := _choice(display,"Écran de jeu",screen_labels,"PreferencesDisplayScreen")
	screen.disabled = screen_count == 0
	screen.tooltip_text = "Automatique conserve l’écran choisi au lancement. Un écran sélectionné est mémorisé."
	var salary_period := _choice(display,"Affichage des salaires",["Hebdomadaire","Mensuel","Annuel"],"PreferencesSalaryPeriod")
	var attribute_scale := _choice(display,"Échelle des qualités",["Sur 100","Sur 20"],"PreferencesAttributeScale")
	var stadium := _choice(display,"Éclairage du stade",["Jour","Soirée"],"PreferencesStadiumLighting")
	stadium.get_parent().visible = Match3D.actif()
	# « Continuer » s'arrête toujours sur un match, un rendez-vous ou une décision obligatoire ; en plus :
	# Les deux arrêts de « Continuer » partagent une ligne : l'onglet tient sans défilement dans le dialogue
	# (recette Windows : boutons de mode de fenêtre entièrement visibles en 2560 × 1440).
	var continue_row := G.h(12); display.add_child(continue_row)
	var continue_label := G.label("Continuer s’arrête sur",14); G.fill(continue_label); continue_row.add_child(continue_label)
	var continue_aide := "Les matchs, rendez-vous et décisions obligatoires arrêtent toujours « Continuer », comme les moments à savoir (veille et lendemain de match, rapport médical, fin de phase, mi-saison, marché, recruteur), parfois plusieurs fois le même jour."
	# Rythme d'avancée : Express et Complet décident seuls des arrêts, « Blessures » ne reste qu'en Équilibré.
	var continue_rythme := _option(continue_row,["Rythme : Express","Rythme : Équilibré","Rythme : Complet"],"PreferencesContinueRythme")
	continue_rythme.custom_minimum_size.x = 170
	var continue_injuries := _option(continue_row,["Blessures : titulaires","Blessures : tout l’effectif"],"PreferencesContinueInjuries")
	continue_injuries.tooltip_text = continue_aide
	stadium.tooltip_text = "Le réglage s’applique au stade 3D et est conservé pour les prochains matchs."
	# Même table que le pied de page et l'aide F1 (ui/raccourcis_clavier.gd).
	var shortcuts_title := C.label("RACCOURCIS CLAVIER",20,C.GOLD,true,700)
	shortcuts_title.name = "PreferencesShortcuts"
	shortcuts.add_child(shortcuts_title)
	shortcuts.add_child(C.wrap("\n".join(Raccourcis.lignes_aide()),17,C.IVORY))
	var error := C.wrap("",18,C.ALERT)
	error.name = "PreferencesError"
	error.max_lines_visible = 3
	error.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(error)
	var refresh := func():
		volume.set_value_no_signal(profile.data.volume)
		motion.set_pressed_no_signal(profile.data.reduced_motion)
		voix_bouton.set_pressed_no_signal(bool(profile.data.get("gabi_voice",true)))
		camera.select(["tv","tactical","action"].find(profile.data.camera))
		camera_ferme.visible = Ferme.si(camera, profile.data.reduced_motion, "mode_calme", "Le mode calme utilise une caméra tactique fixe.", Ferme.ECRAN)
		if not profile.data.reduced_motion: camera.tooltip_text = "Caméra appliquée à la scène du match."
		quality.select(["economy","balanced","detail"].find(profile.data.quality))
		salary_period.select(["weekly","monthly","annual"].find(profile.data.salary_period))
		attribute_scale.select(maxi(0,["100","20"].find(str(profile.data.get("attributs_echelle","100")))))
		stadium.select(1 if profile.data.stadium == "evening" else 0)
		continue_injuries.select(1 if profile.data.get("continue_injuries") == "effectif" else 0)
		continue_rythme.select(maxi(0,["express","equilibre","complet"].find(str(profile.data.get("continue_rythme","equilibre")))))
		continue_injuries.visible = str(profile.data.get("continue_rythme","equilibre")) == "equilibre"
		autosave.select(maxi(0,profile.AUTOSAVE.find(str(profile.data.get("autosave","semaine")))))
		if screen.item_count > screen_labels.size(): screen.remove_item(screen.item_count-1)
		var saved_screen: int = profile.data.display_screen
		if saved_screen >= screen_count:
			screen.add_item("Écran %d · indisponible" % (saved_screen+1))
			screen.select(screen.item_count-1)
			screen.set_item_disabled(screen.selected,true)
		else:
			screen.select(saved_screen+1)
		interface_volume.editable = sound_profile != null
		stadium_volume.editable = sound_profile != null
		match_sounds.disabled = sound_profile == null
		music_volume.editable = sound_profile != null
		music_on.disabled = sound_profile == null
		if sound_profile != null:
			music_volume.set_value_no_signal(sound_profile.get_value("music_volume"))
			music_on.set_pressed_no_signal(sound_profile.get_flag("music_on"))
			interface_volume.set_value_no_signal(sound_profile.get_value("interface_volume"))
			stadium_volume.set_value_no_signal(sound_profile.get_value("stadium_volume"))
			match_sounds.set_pressed_no_signal(sound_profile.get_flag("match_sounds"))
		var reasons: Array[String] = []
		if not profile.last_error.is_empty(): reasons.append(profile.last_error)
		if sound_profile != null and not sound_profile.last_error.is_empty(): reasons.append(sound_profile.last_error)
		if is_instance_valid(app.soundscape) and not app.soundscape.last_error.is_empty() and not app.soundscape.last_error in reasons: reasons.append(app.soundscape.last_error)
		error.text = "\n".join(reasons)
		error.tooltip_text = error.text
		error.visible = not error.text.is_empty()
	volume.value_changed.connect(func(value: float): profile.set_value("volume",int(value)); refresh.call())
	motion.toggled.connect(func(value: bool): profile.set_value("reduced_motion",value); refresh.call())
	camera.item_selected.connect(func(index: int): profile.set_value("camera",["tv","tactical","action"][index]); refresh.call())
	salary_period.item_selected.connect(func(index: int):
		profile.set_value("salary_period",["weekly","monthly","annual"][index])
		refresh.call()
		if en_page: app.call_deferred("_render",false))
	attribute_scale.item_selected.connect(func(index: int):
		profile.set_value("attributs_echelle",["100","20"][index])
		refresh.call()
		if en_page: app.call_deferred("_render",false))
	quality.item_selected.connect(func(index: int): profile.set_value("quality",["economy","balanced","detail"][index]); refresh.call())
	screen.item_selected.connect(func(index: int): profile.set_value("display_screen",index-1); refresh.call())
	stadium.item_selected.connect(func(index: int): profile.set_value("stadium",["day","evening"][index]); refresh.call())
	continue_rythme.item_selected.connect(func(index: int): profile.set_value("continue_rythme",["express","equilibre","complet"][index]); refresh.call())
	continue_injuries.item_selected.connect(func(index: int): profile.set_value("continue_injuries",["titulaires","effectif"][index]); refresh.call())
	autosave.item_selected.connect(func(index: int): profile.set_value("autosave",profile.AUTOSAVE[index]); refresh.call())
	interface_volume.value_changed.connect(func(value: float):
		if sound_profile != null: sound_profile.set_value("interface_volume",int(value))
		refresh.call())
	stadium_volume.value_changed.connect(func(value: float):
		if sound_profile != null: sound_profile.set_value("stadium_volume",int(value))
		refresh.call())
	match_sounds.toggled.connect(func(value: bool):
		if sound_profile != null: sound_profile.set_value("match_sounds",value)
		refresh.call())
	music_volume.value_changed.connect(func(value: float):
		if sound_profile != null: sound_profile.set_value("music_volume",int(value))
		refresh.call())
	music_on.toggled.connect(func(value: bool):
		if sound_profile != null: sound_profile.set_value("music_on",value)
		refresh.call())
	var display_row := G.h(8); display.add_child(display_row)
	var fullscreen := G.button("Plein écran",app._set_display_mode.bind(Window.MODE_FULLSCREEN),true)
	fullscreen.name = "PreferencesFullscreen"
	fullscreen.tooltip_text = "Mode par défaut à chaque lancement du jeu. Le mode de fenêtre s’applique à cette session."
	display_row.add_child(fullscreen)
	var windowed := G.button("Fenêtré maximisé",app._set_display_mode.bind(Window.MODE_MAXIMIZED))
	windowed.name = "PreferencesWindowed"
	windowed.tooltip_text = "Occupe tout l’espace disponible sur l’écran choisi, avec la barre des tâches accessible."
	display_row.add_child(windowed)
	var links := G.h(8); display.add_child(links)
	links.add_child(G.button("Personnalisation",func():
		if depuis_accueil:
			tabs.current_tab = tabs.get_tab_count() - 1
		else:
			leave.call()
			app.pack_manager.open("career" if app._has_career() else "creation")))
	links.add_child(G.button("Aide du coach",func():
		leave.call()
		app.call_deferred("_open_coach")))
	links.get_child(0).name = "PreferencesPack"; links.get_child(1).name = "PreferencesCoachHelp"
	for button in display_row.get_children() + links.get_children(): G.fill(button)
	# Réglages ouverts pendant un match (menu Échap du direct) : ces écrans attendent la fin du match. Écrit sur le
	# bouton, grisé : aucun clic sans réponse, aucune fenêtre par-dessus le match.
	var director: Variant = app.get("contextual_director")
	if director is Node and is_instance_valid(director) and director.has_method("match_immersed") and director.match_immersed():
		for nom in ["PreferencesLeagueDetail", "PreferencesPack", "PreferencesCoachHelp"]:
			var bouton := content.find_child(nom, true, false) as Button
			if bouton == null: continue
			bouton.text = bouton.text.trim_suffix("…") + " · disponible après le match"
			bouton.tooltip_text = "Disponible après le match."
			bouton.disabled = true
	return {"refresh":refresh, "focus":motion if SonPrefs.coupe() else volume.get_line_edit(), "reset":func(): profile.reset_defaults(); refresh.call(), "tabs":tabs, "introduction":introduction, "error":error}

static func _tabs(content: VBoxContainer) -> TabContainer:
	var tabs := TabContainer.new()
	tabs.name = "PreferencesTabs"
	G.fill(tabs, true)
	content.add_child(tabs)
	tabs.custom_minimum_size.y = 280
	return tabs

static func _ajouter_identites(app: Control, tabs: TabContainer) -> void:
	var portee: String = app.pack_manager.accueil_scope()
	var packs := PackViews.page(app, portee)
	Legacy.apply(packs, PackViews.Editorial.BRASS)
	# Les affiches prennent toute la hauteur de l'onglet.
	var colonne := _page(tabs, ONGLET_IDENTITES)
	colonne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(packs)
	var onglet := str(app.get_meta(META_ONGLET_ACCUEIL, ""))
	for index in tabs.get_tab_count():
		if tabs.get_tab_title(index) == onglet:
			tabs.current_tab = index
			break
	tabs.tab_changed.connect(func(index: int):
		var titre := tabs.get_tab_title(index)
		app.set_meta(META_ONGLET_ACCUEIL, titre)
		if titre != ONGLET_IDENTITES: app.pack_manager.fermer_selecteur_accueil()
		app.call_deferred("_refresh_coach"))

## Page d'onglet : zone défilante propre à l'onglet (la rangée d'onglets ne défile jamais). Retourne la colonne de contenu.
static func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	tabs.add_child(scroll)
	var column := G.v(10)
	column.name = "Contenu"
	C.fill(column)
	scroll.add_child(column)
	return column

## Titre de rubrique suivi d'un petit « i » : la règle est en infobulle, plus en phrase.
static func _titre_info(parent: Node, titre: String, aide: String) -> void:
	var ligne := G.h(8)
	parent.add_child(ligne)
	ligne.add_child(C.label(titre,20,C.GOLD,true,700))
	var info := PastillesClub.info(aide,"i","PreferencesSoundInfo")
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(info)

static func _volume(parent: Node, caption: String, id: String) -> SpinBox:
	var row := G.h(12); parent.add_child(row)
	var label := G.label(caption,14); G.fill(label); row.add_child(label)
	var volume := SpinBox.new()
	volume.name = id; volume.min_value = 0; volume.max_value = 100; volume.step = 1
	# SpinBox commits typed text on Enter/focus exit; arrows are discrete commits.
	volume.update_on_text_changed = false
	volume.suffix = "%"; volume.custom_minimum_size = Vector2(150,36); row.add_child(volume)
	return volume

static func _flag(parent: Node, caption: String, id: String) -> CheckBox:
	var box := CheckBox.new()
	box.name = id; box.text = caption; parent.add_child(box)
	return box

static func _choice(parent: Node, caption: String, values: Array, id: String) -> OptionButton:
	var row := G.h(12); parent.add_child(row)
	var label := G.label(caption,14); G.fill(label); row.add_child(label)
	return _option(row,values,id)

static func _option(row: Node, values: Array, id: String) -> OptionButton:
	var option := OptionButton.new(); option.name = id; option.custom_minimum_size = Vector2(220,36)
	for value in values: option.add_item(value)
	row.add_child(option)
	return option
