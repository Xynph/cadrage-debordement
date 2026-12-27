extends SceneTree
## Accueil, direction artistique « Affiche et carnet » (choix de Léo du 19/11/2026), Godot réel + worker réel, carrière Monde :
## - première fois : « Nouvelle carrière » en pilule dorée pleine (seul aplat doré), chiffres du monde lus du pack ;
## - carrière en cours : « Reprendre la carrière » en or (seule exception hors coque), nom du club, classement et prochain
##   match lus du modèle ; classement et prochain match ouvrent leur page ;
## - Paramètres et Personnalisation ouvrent deux onglets du même écran, Crédits et Mes carrières leur propre page ;
##   retour et Échap ramènent à l'Accueil ; la préférence de création absente laisse les étapes accessibles.
## Imprime ACCUEIL_DA {checks, failures, captures}. CD_ACCUEIL_DA_CAPTURES=<dossier> active les captures graphiques.
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const ONGLET_PACKS := "Personnalisation"
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_ACCUEIL_DA_CAPTURES")
var captures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	return app.bridge.last_response_ok

## Plus de conférence de presse (décision de Léo du 29/11, #1410) : le rendez-vous d'arrivée de la direction est le premier
## rendez-vous du club et il bloque la navigation (dont le retour à l'Accueil). Réglé comme le joueur, avant de lire l'Accueil
## d'une carrière en cours. Accord de Léo via le directeur, 30/11 : test périmé, mêmes contrôles.
func regler_rendez_vous() -> void:
	for pas in 6:
		var scene: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if not scene is Dictionary: break
		if not scene.get("completed", false) and scene.get("ackAllowed", false):
			app._command("club_meeting_ack", {"meetingId": scene.get("id")})
			await wait_engine()
			scene = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if scene is Dictionary and scene.get("completed", false):
			app._command("club_meeting_continue", {"meetingId": scene.get("id")})
			await wait_engine()
		else: break

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func shot(name: String, taille := Vector2i.ZERO) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var image := root.get_texture().get_image()
	if taille != Vector2i.ZERO: check(image.get_size() == taille, "Dimensions de la capture " + name)
	var ecrite := image.save_png(capture_dir.path_join(name + ".png")) == OK
	check(ecrite, "Capture " + name)
	if ecrite: captures.append(name)

func windows() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible)

func close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < .01 and absf(a.g - b.g) < .01 and absf(a.b - b.b) < .01

func gold_on(control: Control) -> bool:
	var tones: Array[Color] = []
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		if control.has_theme_color_override(key): tones.append(control.get_theme_color(key))
	for key in ["normal", "hover", "pressed", "focus", "disabled", "panel"]:
		if control.has_theme_stylebox_override(key):
			var box := control.get_theme_stylebox(key) as StyleBoxFlat
			if box != null: tones.append_array([box.bg_color, box.border_color])
	for tone in tones:
		for reference: Color in [Charte.OR, Charte.OR_VIF]:
			if close(tone, reference) and tone.a > .05: return true
	return false

## Contrôles dont un fond (normal, survol, pression, focus, désactivé) est un aplat doré : un bouton = une entrée.
func aplats_or() -> Array[String]:
	var found: Array[String] = []
	for control: Node in app.root_content.find_children("*", "Control", true, false):
		var ctrl := control as Control
		if ctrl == null or not ctrl.is_visible_in_tree(): continue
		for key in ["normal", "hover", "pressed", "focus", "disabled", "panel"]:
			var box := ctrl.get_theme_stylebox(key) as StyleBoxFlat if ctrl.has_theme_stylebox_override(key) else null
			if box != null and box.bg_color.a > .05 and (close(box.bg_color, Charte.OR) or close(box.bg_color, Charte.OR_VIF)):
				found.append(str(ctrl.name))
				break
	return found

## Noms des contrôles en or dans l'accueil.
func golds() -> Array[String]:
	var found: Array[String] = []
	for control: Node in app.root_content.find_children("*", "Control", true, false):
		if control is Control and gold_on(control) and (control as Control).is_visible_in_tree(): found.append(str(control.name))
	return found

func press(name: String) -> bool:
	var button := node(name) as Button
	if button == null or button.disabled or not button.is_visible_in_tree(): return false
	button.pressed.emit()
	return true

func home() -> void:
	app._navigate("Accueil")
	await settle(8)

func taille_fenetre(taille: Vector2i) -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	root.size = taille
	await settle()
	check(root.size == taille, "Fenêtre aux dimensions demandées · %dx%d" % [taille.x, taille.y])

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await settle()

func sub_pages() -> void:
	for pair in [["EntryCredits", "AccueilSousPage_credits", "Crédits"], ["EntryCareerSlots", "AccueilSousPage_carrieres", "Mes carrières"]]:
		await home()
		check(press(pair[0]), "%s : le lien agit" % pair[2])
		await settle(8)
		await wait_engine()
		check(node(pair[1]) != null and app.route == "Accueil", "%s : un écran, pas une fenêtre" % pair[2])
		check(windows().is_empty(), "%s : aucune Window ouverte" % pair[2])
		check(node("AccueilRetour") != null, "%s : « ← Accueil » présent" % pair[2])
		if pair[0] == "EntryCredits":
			var text := node("CreditsRoll")
			check(text != null and text.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains("personne réelle")), "Crédits : le texte est lu des données")
			shot("accueil-credits")
		if pair[0] == "EntryCareerSlots": check(node("CareerSlotsNew") != null, "Mes carrières : nouvelle carrière proposée dans la page")
		check(press("AccueilRetour"), "%s : retour" % pair[2])
		await settle(8)
		check(node("AccueilSousPage_" + str(pair[1]).trim_prefix("AccueilSousPage_")) == null and node("EntryCareerCard") != null, "%s : retour au menu" % pair[2])
		# Échap revient aussi.
		var rouvert := press(pair[0])
		await settle(8)
		await wait_engine()
		await key(KEY_ESCAPE)
		await settle(8)
		check(rouvert and node("EntryCareerCard") != null, "%s : Échap revient au menu (rouvert %s, meta %s, attente %s, voile %s)" % [pair[2], str(rouvert), str(app.get_meta("accueil_sub", "")), str(app.waiting), str(app.command_wait_overlay.blocks_input())])

func onglet_actif(onglets: TabContainer) -> String:
	return onglets.get_tab_title(onglets.current_tab) if onglets != null and onglets.current_tab >= 0 else ""

func verifier_cadre_parametres(onglets: TabContainer, entree: String) -> void:
	var zone := app.get_global_rect()
	var surface := node("AccueilSurface")
	var retour := node("AccueilRetour")
	var barre := onglets.get_tab_bar()
	check(surface != null and zone.encloses(surface.get_global_rect()), entree + " : panneau entier dans l'écran")
	check(retour != null and zone.encloses(retour.get_global_rect()), entree + " : bouton Accueil entier dans l'écran")
	check(zone.encloses(barre.get_global_rect()), entree + " : barre d'onglets entière dans l'écran")
	for index in onglets.get_tab_count():
		check(Rect2(Vector2.ZERO, barre.size).encloses(barre.get_tab_rect(index)), entree + " : onglet entier · " + onglets.get_tab_title(index))

func verifier_largeur(controle: Control) -> void:
	if controle == null: return
	var rectangle := controle.get_global_rect()
	var defile := controle.get_parent()
	while defile != null and not defile is ScrollContainer:
		defile = defile.get_parent()
	var cadre := (defile as ScrollContainer).get_global_rect() if defile != null else app.get_global_rect()
	check(rectangle.position.x >= cadre.position.x and rectangle.end.x <= cadre.end.x, "%s : commande entière en largeur" % controle.name)

func pack_pages(taille_capture := Vector2i.ZERO, verifier_reponse := false) -> void:
	var portee := "CARRIÈRE EN COURS  /  MONDE" if app._has_career() else "NOUVELLE CARRIÈRE  /  MONDE"
	var dimensions := "%dx%d" % [root.size.x, root.size.y]
	var premiere_vue: Array[String] = []
	for entree: String in ["EntrySettings", "EntryPacks"]:
		await home()
		check(press(entree), entree + " : le lien agit")
		await wait_engine()
		var onglets := node("PreferencesTabs") as TabContainer
		var retour := node("AccueilRetour") as Button
		var titre_attendu := "Confort" if entree == "EntrySettings" else ONGLET_PACKS
		check(node("AccueilSousPage_parametres") != null and node("PreferencesPage") != null and app.route == "Accueil", entree + " : les réglages sont dans la page Paramètres de l'Accueil")
		check(onglet_actif(onglets) == titre_attendu, entree + " : ouvre l'onglet « " + titre_attendu + " »")
		check(windows().is_empty(), entree + " : aucune Window ouverte")
		check(retour != null and retour.text == "← Accueil", entree + " : bouton Retour présent")
		check(retour != null and retour.focus_mode == Control.FOCUS_ALL and retour.has_focus(), entree + " : focus clavier sur le retour")
		if onglets != null: verifier_cadre_parametres(onglets, entree + " · " + dimensions)
		if entree == "EntrySettings":
			check(onglets != null and onglets.current_tab == 0, "Paramètres : premier onglet sélectionné")
			var volume := node("PreferencesVolume") as SpinBox
			var calme := node("PreferencesMotion") as CheckButton
			# Musique et son rétablis (#1939, 20/12/2026) : le volume global est de nouveau un réglage visible de Confort.
			check(volume != null and volume.is_visible_in_tree(), "Paramètres : réglage du volume visible (son rétabli)")
			check(calme != null and calme.is_visible_in_tree() and not calme.disabled, "Paramètres : mode calme accessible")
			var libelles := app.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree() and l.text == "Mouvement réduit · mode calme")
			check(libelles.size() == 1 and (libelles[0] as Label).get_theme_color("font_color").get_luminance() > 0.5, "Paramètres : libellés lisibles sur le fond sombre")
			verifier_largeur(calme)
			# Cartes de l'écran Réglages (27/12/2026) : le curseur suit le champ du volume et inversement.
			var curseur := node("PreferencesVolumeCurseur") as HSlider
			check(curseur != null and curseur.is_visible_in_tree() and volume != null and int(curseur.value) == int(volume.value), "Paramètres : curseur du volume à la valeur du profil")
			if curseur != null and volume != null:
				var volume_avant := int(volume.value)
				curseur.value = 40
				await settle(4)
				check(int(volume.value) == 40 and int(app.user_preferences.data.volume) == 40, "Paramètres : le curseur règle et enregistre le volume")
				volume.value = volume_avant
				await settle(4)
				check(int(curseur.value) == volume_avant and int(app.user_preferences.data.volume) == volume_avant, "Paramètres : le champ ramène le curseur")
			var etoiles := app.find_child("LeagueDetailStars", true, false) as Control
			check(etoiles == null or not etoiles.is_visible_in_tree(), "Paramètres : vitesse du monde en cadran, sans étoiles")
			if taille_capture != Vector2i.ZERO: shot("accueil-parametres-" + dimensions, taille_capture)
			if onglets != null:
				for index in onglets.get_tab_count():
					if onglets.get_tab_title(index) == ONGLET_PACKS:
						onglets.current_tab = index
						break
			await settle()
			if verifier_reponse:
				var avant := onglets.get_instance_id() if is_instance_valid(onglets) else 0
				var reponse := await command("snapshot")
				onglets = node("PreferencesTabs") as TabContainer
				check(reponse and not app.waiting and onglets != null and onglets.get_instance_id() != avant, "Le moteur a réellement redessiné la page Paramètres")
				check(app.route == "Accueil" and onglet_actif(onglets) == ONGLET_PACKS, "La réponse du moteur conserve la page et l'onglet Personnalisation")
		# Une réponse du moteur (mesure de fond) peut redessiner la page entre-temps : on relit les onglets affichés.
		await wait_engine()
		onglets = node("PreferencesTabs") as TabContainer
		var page := node("CarnetPacks")
		check(page != null and page.is_visible_in_tree() and onglet_actif(onglets) == ONGLET_PACKS, entree + " : la vue existante est affichée dans l'onglet")
		var importer := node("PackImportZip") as Button
		var base := node("PackUseBase") as Button
		check(importer != null and importer.is_visible_in_tree() and not importer.disabled, entree + " : import disponible")
		check(base != null and base.is_visible_in_tree() and base.disabled, entree + " : le jeu de base déjà actif ne peut pas être choisi à nouveau")
		verifier_largeur(importer)
		verifier_largeur(base)
		var contenu: Array[String] = []
		var bonne_portee := false
		if page != null:
			for element in page.find_children("*", "Control", true, false):
				var controle := element as Control
				if not controle.is_visible_in_tree(): continue
				if controle is Label or controle is Button:
					var libelle := str(controle.get("text"))
					contenu.append(libelle + "\n" + controle.tooltip_text)
					if controle is Label and libelle == portee: bonne_portee = true
		check(bonne_portee, entree + " : portée affichée « " + portee + " »")
		if entree == "EntrySettings":
			premiere_vue = contenu
		else:
			check(not contenu.is_empty() and contenu == premiere_vue, "Contenu et actions identiques via les deux entrées")
			if taille_capture != Vector2i.ZERO: shot("accueil-identites-packs-" + dimensions, taille_capture)
		check(press("AccueilRetour"), entree + " : le retour agit")
		await settle(8)
		check(node("AccueilSousPage_parametres") == null and node("CarnetPacks") == null and node("EntryCareerCard") != null and windows().is_empty(), entree + " : retour au menu")
		var rouvert := press(entree)
		await wait_engine()
		check(onglet_actif(node("PreferencesTabs") as TabContainer) == titre_attendu, entree + " : la réouverture reprend l'onglet du lien")
		await key(KEY_ESCAPE)
		check(rouvert and app.route == "Accueil" and node("AccueilSousPage_parametres") == null and node("EntryCareerCard") != null and windows().is_empty(), entree + " : Échap revient au menu")

func packs_sans_profil() -> void:
	var profil: RefCounted = app.user_preferences
	app.user_preferences = null
	check(press("EntryPacks"), "Profil de réglages illisible : le lien Personnalisation agit")
	await wait_engine()
	var page := node("CarnetPacks")
	check(app.route == "Accueil" and node("AccueilSousPage_parametres") != null and onglet_actif(node("PreferencesTabs") as TabContainer) == ONGLET_PACKS and page != null and page.is_visible_in_tree(), "Les identités restent accessibles sans profil de réglages")
	app.user_preferences = profil
	await key(KEY_ESCAPE)
	check(node("AccueilSousPage_parametres") == null and node("EntryCareerCard") != null and windows().is_empty(), "Sans profil : Échap ramène au menu")

func creation_sans_pack() -> void:
	await home()
	var donnees := str(app.model.get("meta", {}).get("dataDir", "")).path_join("donnees.json")
	var profil: Variant = JSON.parse_string(FileAccess.get_file_as_string(donnees))
	check(profil is Dictionary and profil.get("store", {}).get("identity-pack-champ-creation") == "recette-pack-retire", "La préférence de recette absente est bien chargée")
	check(app.pack_manager.mode("creation") == "world-champ" and app.pack_manager.selected_id("creation") == "base", "Le modèle présente effectivement la base en mode Monde")
	check(press("EntryNewCareer"), "La préférence absente laisse Nouvelle carrière utilisable")
	await wait_engine()
	# Étape « 1 Toi » d'abord (qui es-tu ?, 07/12/2026) ; le catalogue des clubs suit (étape 2).
	check(app.route == "Création" and node("CreationIdentityTitle") != null, "Nouvelle carrière ouvre d'abord l'étape 1 Toi")
	app.management_ui["creation_step"] = "club"
	app._render()
	await settle()
	await wait_engine()
	var attente := Time.get_ticks_msec() + 60000
	while node("CreationClubGrid") == null and Time.get_ticks_msec() < attente: await process_frame
	await settle()
	var grille := node("CreationClubGrid")
	var clubs: Array[Node] = []
	if grille != null: clubs = grille.find_children("CreationClub*", "Button", true, false)
	check(not clubs.is_empty(), "Le catalogue de clubs de base est disponible")
	if clubs.is_empty(): return
	check(press(str(clubs[0].name)), "Une ligne du catalogue de base reste sélectionnable")
	await wait_engine()
	check(press("CreationNext"), "Un club choisi ouvre les options de carrière")
	await wait_engine()
	var debut := node("CreationStart") as Button
	check(debut != null and not debut.disabled, "Prendre les rênes est disponible avec la préférence absente")
	await home()

func action_pack(texte: String) -> bool:
	var page := node("CarnetPacks")
	if page == null: return false
	for enfant in page.find_children("*", "Button", true, false):
		var bouton := enfant as Button
		if bouton.text == texte and bouton.is_visible_in_tree() and not bouton.disabled:
			bouton.pressed.emit()
			return true
	return false

func import_et_choix() -> void:
	var id := "temoin-parametres"
	var chemin := str(app.model.meta.dataDir).path_join(id + ".zip")
	var manifeste := {"schema":"cd-identity-pack-v2", "id":id, "name":"Pack témoin Paramètres", "version":"1",
		"databaseId":app.model.meta.champDatabase.id, "rightsStatus":"test-local",
		"clubs":[{"id":102, "city":"Ville témoin"}], "players":[], "staff":[], "assets":[]}
	var archive := ZIPPacker.new()
	var zip_ok := archive.open(chemin) == OK and archive.start_file("pack.json") == OK
	if zip_ok:
		zip_ok = archive.write_file(JSON.stringify(manifeste).to_utf8_buffer()) == OK
		zip_ok = archive.close_file() == OK and zip_ok
	zip_ok = archive.close() == OK and zip_ok
	check(zip_ok, "Archive de recette Monde créée")
	if not zip_ok: return
	var ouvert := press("EntryPacks")
	# Le bouton reste grisé tant que le jeu calcule en fond (estimation de la création) : le joueur attend aussi.
	await wait_engine()
	check(ouvert and press("PackImportZip"), "Import de pack depuis l'onglet de l'Accueil")
	var picker: FileDialog = app.pack_manager.picker
	check(picker.visible, "Le sélecteur de ZIP s'ouvre")
	picker.hide()
	picker.file_selected.emit(chemin)
	await wait_engine()
	var apercu: Variant = app.model.get("packs", {}).get("preview")
	var pack_id := str(apercu.get("id", "")) if apercu is Dictionary else ""
	check(app.last_command == "pack_inspect" and app.bridge.last_response_ok and pack_id.begins_with(id + "-") and onglet_actif(node("PreferencesTabs") as TabContainer) == ONGLET_PACKS and windows().is_empty(), "L'analyse du ZIP revient dans l'onglet sans fenêtre orpheline")
	var titres: Array[String] = []
	var page := node("CarnetPacks")
	if page != null:
		for enfant in page.find_children("*", "Label", true, false):
			var etiquette := enfant as Label
			if etiquette.is_visible_in_tree(): titres.append(etiquette.text)
	check("Ma personnalisation" in titres and not titres.any(func(texte: String) -> bool: return texte.contains("témoin")), "La carte s'intitule « Ma personnalisation », jamais le nom du fichier : %s" % [titres])
	check(action_pack("INSTALLER CE FICHIER"), "L'aperçu du pack offre l'installation")
	await wait_engine()
	check(app.last_command == "pack_install" and app.bridge.last_response_ok and onglet_actif(node("PreferencesTabs") as TabContainer) == ONGLET_PACKS, "L'installation conserve l'onglet")
	check(action_pack("UTILISER CE FICHIER  →"), "Le pack installé peut être choisi")
	await wait_engine()
	check(app.bridge.last_response_ok and app.pack_manager.selected_id("creation") == pack_id and onglet_actif(node("PreferencesTabs") as TabContainer) == ONGLET_PACKS, "Le choix s'applique à la création Monde et conserve l'onglet")
	await fichier_actif_sans_defilement()
	check(press("PackUseBase"), "Le jeu de base redevient sélectionnable quand le pack est actif")
	await wait_engine()
	var base := node("PackUseBase") as Button
	check(app.bridge.last_response_ok and app.pack_manager.selected_id("creation") == "base" and base != null and base.disabled and onglet_actif(node("PreferencesTabs") as TabContainer) == ONGLET_PACKS, "Le retour au jeu de base conserve l'onglet et désactive le choix déjà actif")
	check(press("AccueilRetour"), "Le retour reste disponible après l'import et les choix")
	await settle()

## Avec un fichier actif, l'onglet tient sans défiler aux deux tailles (demande du directeur, 03/12).
func fichier_actif_sans_defilement() -> void:
	var initiale := root.size
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille_fenetre(taille)
		press("AccueilRetour")
		await settle()
		check(press("EntryPacks"), "Personnalisation rouverte à %dx%d" % [taille.x, taille.y])
		await wait_engine()
		# Fiche la plus haute : toutes les rubriques facultatives (compétitions, staff, lieux, presse).
		for pack: Dictionary in app.model.get("packs", {}).get("installed", []):
			pack.counts.merge({"competitions":12, "competitionLogos":12, "staff":40, "cityPhotos":30, "stadiumPhotos":30, "journalists":25, "outlets":8}, true)
		app._render()
		await settle(12)
		var page := node("CarnetPacks")
		check(page != null and page.is_visible_in_tree() and ["Lieux", "Presse"].all(func(titre: String) -> bool: return page.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == titre)), "Fichier actif : fiche complète affichée à %dx%d" % [taille.x, taille.y])
		var zone: Node = page.get_parent() if page != null else null
		while zone != null and not zone is ScrollContainer: zone = zone.get_parent()
		check(zone != null and not (zone as ScrollContainer).get_v_scroll_bar().visible, "Fichier actif : aucun défilement à %dx%d" % [taille.x, taille.y])
		shot("accueil-fichier-actif-%dx%d" % [taille.x, taille.y])
	await taille_fenetre(initiale)
	press("AccueilRetour")
	await settle()
	check(press("EntryPacks"), "Personnalisation rouverte à la taille de départ")
	await wait_engine()

func first_time() -> void:
	check(app.route == "Accueil", "Le jeu s'ouvre sur l'Accueil")
	check(node("ImmersiveWelcome") != null and node("EntryTagline") != null, "Affiche : accroche présente")
	check(node("EntryResume") == null, "Aucune reprise sans carrière")
	var principal := node("EntryNewCareer") as Button
	check(principal != null, "« Nouvelle carrière » présent")
	if principal != null:
		var style := principal.get_theme_stylebox("normal") as StyleBoxFlat
		check(style != null and close(style.bg_color, Charte.OR), "Première fois : bouton principal en aplat doré")
		check(style != null and style.corner_radius_top_left >= 999, "Bouton principal : pilule (rayon 999)")
	check(aplats_or() == ["EntryNewCareer"], "Première fois : un seul aplat doré, « Nouvelle carrière » (%s)" % ", ".join(aplats_or()))
	var catalogue: Array = app.pack_manager.creation_catalogue()
	if not catalogue.is_empty():
		var monde := node("EntryWorldCount") as Label
		check(monde != null and monde.text == "Monde · %d clubs jouables" % app.pack_manager.playable_club_count("creation"), "Chiffre du monde lu du pack chargé")
	check(windows().is_empty(), "Accueil : aucune Window ouverte")
	shot("accueil-premiere-fois")
	await sub_pages()
	var taille_initiale := root.size
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille_fenetre(taille)
		await pack_pages(taille, taille.x == 1280)
	await taille_fenetre(taille_initiale)
	await packs_sans_profil()

func parametres_depuis_pause() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	var menu := app.find_child("ImmersivePauseMenu", true, false) as AcceptDialog
	check(menu != null and menu.visible, "Échap ouvre le menu depuis l'Accueil avec une carrière chargée")
	var parametres: Button
	if menu != null:
		for enfant in menu.find_children("*", "Button", true, false):
			var bouton := enfant as Button
			if bouton.text == "Paramètres":
				parametres = bouton
				break
	var actif := parametres != null and parametres.is_visible_in_tree() and not parametres.disabled
	check(actif, "Le bouton Paramètres du menu est visible et actif")
	if actif: parametres.pressed.emit()
	await process_frame
	var onglets := node("PreferencesTabs") as TabContainer
	check(app.route == "Accueil" and node("AccueilSousPage_parametres") != null and node("PreferencesPage") != null,
		"Échap puis Paramètres ouvre la page commune de l'Accueil")
	check(onglets != null and onglets.current_tab == 0 and onglet_actif(onglets) == "Confort", "Le premier onglet Confort est sélectionné")
	check(node("CarnetPacks") != null and windows().is_empty(), "L'onglet Personnalisation est présent et le menu est fermé")
	if node("AccueilRetour") != null: press("AccueilRetour")
	app._clear_dialogs()
	await process_frame

func resume() -> void:
	await home()
	var club: Dictionary = app.model.club
	var reprise := node("EntryResume") as Button
	check(reprise != null and not reprise.disabled, "« Reprendre la carrière » présent")
	check(golds() == ["EntryResume"], "Or : uniquement la reprise (%s)" % ", ".join(golds()))
	var nom := node("EntryClubName") as Label
	check(nom != null and nom.text == G.club_name(club), "Nom du club lu du modèle (%s)" % (nom.text if nom != null else "absent"))
	var rang := int(club.get("rank", 0))
	var classement := node("EntryRank") as Button
	if rang > 0:
		check(classement != null and classement.text.begins_with("1er" if rang == 1 else "%de" % rang), "Classement lu du modèle")
	check(node("EntrySaveLine") != null, "Ligne de sauvegarde présente")
	check(node("EntrySeasonLine") != null and (node("EntrySeasonLine") as Label).text.begins_with("Saison "), "Saison · division · journée présents")
	if app.model.get("next") is Dictionary: check(node("EntryNextMatch") != null, "Prochain match lu du modèle")
	check(windows().is_empty(), "Carrière en cours : aucune Window ouverte")
	shot("accueil-reprise")
	# L'emplacement de Gabi (« Gabi · ? », « Visite ») dans le pied ne recouvre ni le lieu, ni l'aide clavier, ni un lien.
	# (Ce test tourne sans Gabi : la place réservée est vérifiée ici, ses pastilles dans la capture filmée.)
	var emplacement := node("CoachCompactDock")
	check(emplacement != null and emplacement.is_visible_in_tree(), "Emplacement de Gabi dans le pied de l'Accueil")
	if emplacement != null:
		var zone := emplacement.get_global_rect()
		check(Rect2(Vector2.ZERO, app.size).encloses(zone), "L'emplacement de Gabi reste dans l'écran")
		for nom_lien in ["EntryNewCareer", "EntryCareerSlots", "EntryImportCareer", "EntrySettings", "EntryQuit", "EntryPacks", "EntryPlace", "EntryResume"]:
			var autre := node(nom_lien)
			if autre == null or not autre.is_visible_in_tree(): continue
			check(not zone.intersects(autre.get_global_rect()), "L'emplacement de Gabi ne recouvre pas " + nom_lien)
	if classement != null:
		check(press("EntryRank"), "Le classement agit")
		await settle(10)
		check(app.route == "Classements", "Le classement ouvre sa page (%s)" % app.route)
		await home()
	if node("EntryNextMatch") != null:
		check(press("EntryNextMatch"), "Le prochain match agit")
		await settle(10)
		check(app.route == "Calendrier", "Le prochain match ouvre le calendrier (%s)" % app.route)
		await home()
	await sub_pages()
	await pack_pages()
	await home()
	await parametres_depuis_pause()
	check(press("EntryResume"), "Reprendre agit")
	await settle(10)
	check(app.route != "Accueil", "Reprendre ouvre la carrière (%s)" % app.route)
	await home()
	check(press("EntryNewCareer"), "Nouvelle carrière agit")
	await wait_engine()
	# La réponse tardive d'une mesure de fond peut lever l'attente avant celle de « Nouvelle carrière » : on attend la page.
	var limite := Time.get_ticks_msec() + 120000
	while app.route != "Création" and Time.get_ticks_msec() < limite: await process_frame
	await wait_engine()
	check(app.route == "Création" and windows().is_empty(), "Nouvelle carrière ouvre le choix du club, sans fenêtre (%s)" % app.route)

func run() -> void:
	var size := OS.get_environment("CD_ACCUEIL_DA_SIZE")
	var parts := size.split("x") if not size.is_empty() else PackedStringArray(["1920", "1080"])
	root.size = Vector2i(int(parts[0]), int(parts[1]))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(10)
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		# En jeu la fenêtre se maximise au redimensionnement. La recette fixe chaque taille de capture.
		var maximiser := Callable(app, "_keep_filled_display")
		if root.size_changed.is_connected(maximiser): root.size_changed.disconnect(maximiser)
		if root.focus_entered.is_connected(maximiser): root.focus_entered.disconnect(maximiser)
		root.mode = Window.MODE_WINDOWED
		await taille_fenetre(Vector2i(int(parts[0]), int(parts[1])))
		if app.route == "Accueil": app._render()
		await settle()
	await first_time()
	await creation_sans_pack()
	await import_et_choix()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await regler_rendez_vous()
	await resume()
	print("ACCUEIL_DA ", JSON.stringify({"checks": checks, "failures": failures, "captures": captures}))
	quit(0 if failures.is_empty() else 1)
