extends SceneTree
## Groupe du sélectionneur (22/12/2026) dans le vrai jeu : bouton « Groupe » de la feuille de match de la sélection, petite
## fenêtre (convoqués, appelables), échange en deux clics puis par glisser-déposer, enregistré par le moteur.

const Parcours = preload("helpers/contextual_flow.gd")

var app: Control
var controles := 0
var echecs := 0
var sortie := OS.get_environment("CD_GROUPE_SELECTION_OUTPUT")

func capturer(nom: String) -> void:
	if sortie.is_empty(): return
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [nom, root.size.x, root.size.y])) == OK, "Capture " + nom)

func _initialize() -> void:
	call_deferred("run")

func verifier(condition: bool, message: String) -> void:
	controles += 1
	if condition: return
	echecs += 1
	print("ECHEC : ", message)

func attendre_moteur() -> bool:
	var limite := Time.get_ticks_msec() + 180000
	# La fenêtre enchaîne deux demandes (échange, puis relecture) : attente jusqu'au calme.
	var calme := 0
	while calme < 8 and Time.get_ticks_msec() < limite:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	var reponse: bool = calme >= 8 and app.bridge.last_response_ok
	verifier(reponse, "Réponse du moteur : " + str(app.last_error))
	return reponse

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await attendre_moteur(): await tester()
	print("GROUPE SELECTION %d controles, %d echec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(1 if echecs else 0)

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func convoques() -> Array:
	return Array(load("res://ui/selections_echange.gd").rassemblement(app.model.international).get("playerIds", []))

func lignes(prefixe: String) -> Array:
	return app.find_children(prefixe + "*", "Button", true, false)

func dans(zone: Control, contenant: Rect2, quoi: String) -> void:
	verifier(zone != null and contenant.grow(1).encloses(zone.get_global_rect()), quoi + (" : " + str(zone.get_global_rect()) if zone != null else " : absent"))

func tester() -> void:
	if not await Parcours.command_wait(app, self, verifier, "new_career", {"mode": "world-champ", "nationalRole": "nation", "nation": "ENG"}): return
	for essai in 20:
		if not convoques().is_empty() and app.model.international.get("choicesBySlot") is Dictionary: break
		if not await Parcours.command_wait(app, self, verifier, "advance_until_event", {"fromDate": str(app.model.meta.calendarToday)}): return
	verifier(convoques().size() == 30, "Rassemblement de 30 joueurs (%d)" % convoques().size())
	app.management_ui.international_section = "sheet"
	app._navigate("Sélections")
	for i in 8: await process_frame

	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		root.size = taille
		app._render()
		for i in 8: await process_frame
		var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
		var bouton := noeud("NationalSheetGroup") as Button
		dans(bouton, ecran, "%s : bouton Groupe à l'écran" % str(taille))
		if bouton == null: return
		# Sélectionneur sans club : le menu de gauche remplace les onglets de section (menu_selection.gd).
		verifier(noeud("NationalSection_sheet") == null, "%s : plus d'onglets de section au-dessus de la feuille" % str(taille))
		for voisin: String in ["NationalSheetMode_manuel", "NationalSheetMode_vides", "NationalSheetReset", "NationalSheetStaff", "TacticsFeuille"]:
			verifier(noeud(voisin) != null and not bouton.get_global_rect().grow(-1).intersects(noeud(voisin).get_global_rect()), "%s : Groupe ne couvre pas %s" % [str(taille), voisin])
		verifier(noeud("NationalGroupCard").find_children("*", "TextureRect", true, false).size() == 6, "%s : cinq visages et le geste d'échange" % str(taille))
		var voisin := noeud("NationalSheetMode_manuel").get_global_rect()
		var vider := noeud("NationalSheetReset") as Button
		verifier(absf(vider.get_global_rect().get_center().y - voisin.get_center().y) <= 1.0, "%s : réglages alignés" % str(taille))
		var texte := vider.get_theme_font("font").get_string_size(vider.text, HORIZONTAL_ALIGNMENT_LEFT, -1, vider.get_theme_font_size("font_size")).x
		verifier(texte + vider.get_theme_stylebox("disabled" if vider.disabled else "normal").get_minimum_size().x <= vider.size.x, "%s : « Vider la feuille » en entier" % str(taille))
		await capturer("feuille")
		bouton.pressed.emit()
		if not await attendre_moteur(): return
		for i in 5: await process_frame
		dans(noeud("SelectionsPetiteFenetreCadre"), ecran, "%s : fenêtre entière à l'écran" % str(taille))
		verifier(lignes("GroupeConvoque_").size() == 30 and not lignes("GroupeAppelable_").is_empty(), "%s : convoqués et appelables" % str(taille))
		# Le sélectionneur connaît les joueurs de son pays : chaque appelable porte la note estimée par le staff.
		for ligne: Button in lignes("GroupeAppelable_"):
			var pastille := ligne.find_child("GroupeNiveau", true, false)
			verifier(pastille != null and str(pastille.get_meta("lettre", "?")) != "?", "%s : note estimée de l'appelable %s" % [str(taille), str(ligne.get_meta("joueur"))])
		await capturer("groupe")
		if taille.x != 1920: load("res://ui/petite_fenetre.gd").fermer_derniere(self)
		for i in 20: await process_frame

	# Deux clics : un convoqué, puis un appelable du même poste (placé en tête de liste).
	var avant := convoques()
	(lignes("GroupeConvoque_")[0] as Button).pressed.emit()
	for i in 3: await process_frame
	verifier(convoques() == avant, "Un seul choix : rien n'est changé")
	await capturer("groupe-choisi")
	var sortant := str(lignes("GroupeConvoque_")[0].get_meta("joueur"))
	var entrant := str(lignes("GroupeAppelable_")[0].get_meta("joueur"))
	(lignes("GroupeAppelable_")[0] as Button).pressed.emit()
	if not await attendre_moteur(): return
	var apres := convoques()
	verifier(apres.size() == 30 and entrant in apres and not sortant in apres, "Deux clics : échange enregistré par le moteur")
	verifier(noeud("SelectionsPetiteFenetre") != null and lignes("GroupeConvoque_").any(func(b: Button): return str(b.get_meta("joueur")) == entrant), "Fenêtre toujours ouverte, à jour")

	# Glisser le joueur libéré sur son remplaçant : groupe du staff retrouvé.
	var source: Button = null
	var cible: Button = null
	for b: Button in lignes("GroupeAppelable_"): if str(b.get_meta("joueur")) == sortant: source = b
	for b: Button in lignes("GroupeConvoque_"): if str(b.get_meta("joueur")) == entrant: cible = b
	verifier(source != null and cible != null, "Le joueur libéré redevient appelable")
	if source == null or cible == null: return
	await souris(source.get_global_rect().get_center(), false)
	(source.find_parent("GroupeEntrantListe") as ScrollContainer).ensure_control_visible(source)
	(cible.find_parent("GroupeSortantListe") as ScrollContainer).ensure_control_visible(cible)
	for i in 3: await process_frame
	await glisser(source.get_global_rect().get_center(), cible.get_global_rect().get_center())
	if not await attendre_moteur(): return
	var retour := convoques()
	verifier(sortant in retour and not entrant in retour, "Glisser-déposer : échange enregistré par le moteur")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	for i in 20: await process_frame
	verifier(noeud("SelectionsPetiteFenetre") == null, "Échap ferme la fenêtre")
	await liste_annoncee()

## Avant le rassemblement : la liste annoncée s'ouvre depuis l'accueil des Sélections et depuis son courrier.
func liste_annoncee() -> bool:
	var Echange: Script = load("res://ui/selections_echange.gd")
	# Matchs du rassemblement en cours confiés au staff, puis avance jusqu'à la liste suivante.
	if not await Parcours.command_wait(app, self, verifier, "national_set_feuille_mode", {"mode": "vides"}): return false
	# Trois mois à passer : rien à dessiner pendant l'avance (le rendu logiciel des captures dépassait le délai).
	RenderingServer.render_loop_enabled = false
	for essai in 60:
		if not Echange.annonce(app.model.international).is_empty(): break
		var jour := str(app.model.meta.calendarToday)
		var match_du_jour: Variant = app.model.international.get("currentManagedFixture")
		# Sans club, rien d'autre que le match de la sélection ne retient le temps.
		var retenu: Array = load("res://ui/action_obligatoire.gd").en_attente(app.model).filter(func(a: Dictionary): return str(a.type) != "selection")
		verifier(retenu.is_empty(), "%s : aucune décision de club pour un sélectionneur seul : %s · %s" % [jour, str(retenu), str(app.model.get("clubLife", {}).get("dilemmes", {}))])
		var suite: bool = await Parcours.command_wait(app, self, verifier, "national_play_match", {"fromDate": jour, "fixtureId": match_du_jour.id}) if match_du_jour is Dictionary else await Parcours.command_wait(app, self, verifier, "advance_until_event", {"fromDate": jour})
		if not suite: return false
	RenderingServer.render_loop_enabled = true
	var liste: Dictionary = Echange.annonce(app.model.international)
	verifier(Array(liste.get("playerIds", [])).size() == 30 and convoques().is_empty(), "Liste de 30 joueurs, rassemblement pas commencé")
	if liste.is_empty(): return false
	# La fenêtre de l'avance du temps est fermée avant de regarder l'écran.
	if is_instance_valid(app.continue_progress): app.continue_progress.dismiss()
	app.management_ui.international_section = "callups"
	app._navigate("Sélections")
	for i in 8: await process_frame
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		root.size = taille
		app._render()
		for i in 8: await process_frame
		var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
		var bouton := noeud("NationalAnnounceGroup") as Button
		var chiffre := noeud("InternationalFigureCalled")
		verifier(chiffre != null and not chiffre.find_children("*", "Label", true, false).filter(func(l: Label): return l.text == "30").is_empty(), "%s : la carte « Joueurs convoqués » porte la liste de 30" % str(taille))
		dans(bouton, ecran, "%s : bouton de la liste à l'écran" % str(taille))
		if bouton == null: return false
		# « Ma liste » et « Rassemblement … » : au-dessus du plancher de 12 px, même en 720p.
		var petits: Array = app.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and (l.text == "Ma liste" or l.text.begins_with("Rassemblement ")))
		verifier(petits.size() == 2 and petits.all(func(l: Label): return l.get_theme_font_size("font_size") >= 13), "%s : « Ma liste » et « Rassemblement » lisibles (%s)" % [str(taille), str(petits.map(func(l: Label): return [l.text, l.get_theme_font_size("font_size")]))])
		await capturer("annonce-accueil")
		bouton.pressed.emit()
		if not await attendre_moteur(): return false
		for i in 5: await process_frame
		dans(noeud("SelectionsPetiteFenetreCadre"), ecran, "%s : liste entière à l'écran" % str(taille))
		verifier(lignes("GroupeConvoque_").size() == 30 and not lignes("GroupeAppelable_").is_empty(), "%s : liste et appelables" % str(taille))
		await capturer("annonce-liste")
		if taille.x != 1920: load("res://ui/petite_fenetre.gd").fermer_derniere(self)
		for i in 20: await process_frame
	(lignes("GroupeConvoque_")[0] as Button).pressed.emit()
	for i in 3: await process_frame
	var sortant := str(lignes("GroupeConvoque_")[0].get_meta("joueur"))
	var entrant := str(lignes("GroupeAppelable_")[0].get_meta("joueur"))
	(lignes("GroupeAppelable_")[0] as Button).pressed.emit()
	if not await attendre_moteur(): return false
	var choisis: Array = Echange.annonce(app.model.international).get("playerIds", [])
	verifier(choisis.size() == 30 and entrant in choisis and not sortant in choisis, "Liste retouchée, enregistrée par le moteur")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	for i in 20: await process_frame
	# Le courrier de la liste ouvre la même fenêtre.
	var Reponses: Script = load("res://ui/immersive08/reception_reponses.gd")
	var courriers: Array = Array(app.model.international.mail).filter(func(m: Dictionary): return str(m.id).begins_with("annonce/"))
	verifier(courriers.size() == 1 and Reponses._est_annonce(app, courriers[0]), "Un seul courrier, reconnu")
	if courriers.is_empty(): return false
	Reponses._open_international(app, courriers[0])
	if not await attendre_moteur(): return false
	for i in 5: await process_frame
	verifier(lignes("GroupeConvoque_").any(func(b: Button): return str(b.get_meta("joueur")) == entrant), "Courrier : la liste s'ouvre, à jour")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	for i in 20: await process_frame
	return true

func souris(ou: Vector2, appui: bool) -> void:
	var m := InputEventMouseMotion.new()
	m.position = ou
	m.global_position = ou
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if appui else 0
	m.relative = Vector2(12, 12)
	root.push_input(m, true)
	await process_frame

func glisser(de: Vector2, vers: Vector2) -> void:
	await souris(de, false)
	for appui in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = appui
		b.position = de if appui else vers
		b.global_position = b.position
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if appui else 0
		root.push_input(b, true)
		await process_frame
		if appui:
			await souris(de.lerp(vers, .3), true)
			await souris(vers, true)
			await souris(vers, true)
