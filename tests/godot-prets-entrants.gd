extends SceneTree
## Recrutement › Prêts (proposition A, 16/12/2026) : onglet, liste classée autour du blessé (MIEUX / PAREIL / MOINS BIEN, note
## « estimée »), NON avec sa raison, OUI, Effectif et fiche de l'emprunté.
## CD_PRETS_ENTRANTS_CAPTURES=<dossier> (+ CD_PRETS_ENTRANTS_TAILLE=LxH) : prets-entrants-<ecran>-<L>.png.
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_PRETS_ENTRANTS_CAPTURES")
var taille := Vector2i(1920, 1080)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
## La page demande sa lecture en différé : on attend deux fois que le moteur soit au repos.
func wait_worker(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	for tour in 2:
		while app.waiting and Time.get_ticks_msec() < until: await process_frame
		app.timer.stop()
		await settle(10)
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func texte(id: String) -> String:
	var t := found(id) as Label
	return t.text if t != null else ""
func dedans(id: String) -> void:
	var c := found(id)
	check(c != null and c.is_visible_in_tree(), "Présent et visible · " + id)
	if c == null: return
	var r := c.get_global_rect()
	check(r.position.x >= -1 and r.position.y >= -1 and r.end.x <= root.size.x + 1 and r.end.y <= root.size.y + 1, "À l'écran · %s %s" % [id, str(r)])
func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new(); move.position = point; move.global_position = point
	Input.parse_input_event(move); await process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down; event.position = point; event.global_position = point
		Input.parse_input_event(event); await process_frame
	await settle()
## Une touche, comme au clavier (appui puis relâchement).
func touche(code: int) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new(); event.keycode = code; event.physical_keycode = code; event.pressed = down
		Input.parse_input_event(event); await process_frame
	await settle()
func cible() -> String:
	var c := root.gui_get_focus_owner()
	return str(c.name) if c != null else ""
## Flèche répétée jusqu'à ce que le focus réponde à `voulu` (limite d'appuis).
func fleche_vers(code: int, voulu: Callable, limite := 8) -> bool:
	for i in limite:
		if voulu.call(cible()): return true
		await touche(code)
	return voulu.call(cible())
## Rien qu'au clavier : liste, part, durée, poste, demande, Échap.
func clavier(oui2: String) -> void:
	app._navigate("Recrutement", false)
	await wait_worker()
	await create_timer(1.0).timeout
	fermer_guide()
	await click_id("MarketTabPrets")
	await wait_worker()
	await create_timer(0.5).timeout
	(found("MarketTabPrets") as Control).grab_focus()
	await settle()
	check(await fleche_vers(KEY_DOWN, func(n: String) -> bool: return n.begins_with("PretsDemander_")), "Flèche bas : des onglets à la liste (%s)" % cible())
	# La liste se parcourt jusqu'au bout, la ligne ciblée reste visible.
	var vue := found("PretsEntrantsListe").get_global_rect()
	var boutons := found("PretsEntrantsLignes").find_children("PretsDemander_*", "Button", true, false)
	var vus := {}
	var caches: Array[String] = []
	for i in boutons.size() + 4:
		var c := root.gui_get_focus_owner()
		if c == null or not str(c.name).begins_with("PretsDemander_"): break
		vus[str(c.name)] = true
		if not vue.grow(2).encloses(c.get_global_rect()): caches.append(str(c.name))
		await touche(KEY_DOWN)
	check(boutons.size() > 13 and vus.size() == boutons.size(), "Flèches : toutes les lignes demandables atteintes (%d / %d)" % [vus.size(), boutons.size()])
	check(caches.is_empty(), "La ligne ciblée reste à l'écran : " + ", ".join(caches.slice(0, 4)))
	check(await fleche_vers(KEY_DOWN, func(n: String) -> bool: return n.begins_with("PretsPart") or n.begins_with("PretsDuree") or n == "PretsPosteChoix"), "Sous la liste : la barre des choix (%s)" % cible())
	# Part et durée : flèches gauche / droite, Entrée choisit, le focus reste.
	(found("PretsPart75") as Control).grab_focus()
	await touche(KEY_RIGHT)
	check(cible() == "PretsPart100", "Flèche droite : 100 %% (%s)" % cible())
	await touche(KEY_ENTER)
	check(bool(found("PretsPart100").get_meta("choisi")) and cible() == "PretsPart100", "Entrée choisit la part, focus gardé (%s)" % cible())
	await touche(KEY_LEFT)
	await touche(KEY_SPACE)
	check(bool(found("PretsPart75").get_meta("choisi")) and cible() == "PretsPart75", "Espace choisit la part, focus gardé (%s)" % cible())
	check(await fleche_vers(KEY_RIGHT, func(n: String) -> bool: return n == "PretsDuree12"), "Flèche droite : jusqu'à 12 semaines (%s)" % cible())
	await touche(KEY_ENTER)
	check(bool(found("PretsDuree12").get_meta("choisi")) and cible() == "PretsDuree12", "Entrée choisit la durée (%s)" % cible())
	await touche(KEY_LEFT)
	await touche(KEY_ENTER)
	check(bool(found("PretsDuree8").get_meta("choisi")), "Retour à 8 semaines (%s)" % cible())
	# Poste : la liste des postes s'ouvre, se parcourt, Échap la ferme.
	(found("PretsPosteChoix") as Control).grab_focus()
	await touche(KEY_ENTER)
	check(found("PretsPostes") != null and cible().begins_with("PretsPoste_"), "Entrée ouvre les postes, focus dedans (%s)" % cible())
	for i in 3: await touche(KEY_UP)
	check(cible().begins_with("PretsPoste_"), "Flèches : le focus reste dans les postes (%s)" % cible())
	await touche(KEY_ESCAPE)
	check(found("PretsPostes") == null and cible() == "PretsPosteChoix", "Échap ferme les postes (%s)" % cible())
	await touche(KEY_ENTER)
	var depart := cible()
	await touche(KEY_UP)
	if cible() == depart: await touche(KEY_DOWN)
	var voulu := str(root.gui_get_focus_owner().get_meta("poste", ""))
	await touche(KEY_ENTER)
	await wait_worker()
	check(found("PretsPostes") == null and str(found("PretsPosteChoix").get_meta("poste")) == voulu and cible() == "PretsPosteChoix", "Entrée choisit le poste %s (%s)" % [voulu, cible()])
	await touche(KEY_ENTER)
	for b: Button in found("PretsPostes").find_children("PretsPoste_*", "Button", true, false):
		if str(b.get_meta("poste")) == "Troisième ligne": b.grab_focus()
	await touche(KEY_ENTER)
	await wait_worker()
	# Demander au clavier : la réponse laisse le focus sur la suite, pas en haut de l'écran.
	var avant: int = app.model.squad.size()
	var bouton := found("PretsDemander_" + cle(OS.get_environment("CD_PRETS_NON"))) as Control
	check(bouton != null, "Le joueur à refuser est demandable")
	if bouton != null:
		bouton.grab_focus()
		await settle()
		await touche(KEY_ENTER)
		await wait_worker()
		await create_timer(0.5).timeout
		check(texte("PretsReponse") == "NON" and app.model.squad.size() == avant, "Entrée demande : NON")
		check(cible().begins_with("PretsDemander_"), "Après un NON, le focus reste dans la liste (%s)" % cible())
	bouton = found("PretsDemander_" + cle(oui2)) as Control
	check(bouton != null, "Le second joueur est demandable")
	if bouton == null: return
	bouton.grab_focus()
	await settle()
	await touche(KEY_SPACE)
	await wait_worker()
	await create_timer(0.5).timeout
	check(texte("PretsReponse") == "OUI" and app.model.squad.size() == avant + 1 and emprunte(oui2), "Espace demande : OUI, sans avancer le calendrier")
	check(cible() == "PretsRetourListe", "Après un OUI, le focus est sur le retour à la liste (%s)" % cible())
	await touche(KEY_ESCAPE)
	await wait_worker()
	check(found("PretsReponseOui") == null and found("PretsBarre") != null and str(app.route) == "Recrutement", "Échap revient à la liste")

func click_id(id: String) -> void:
	var control := found(id)
	check(control != null and control.is_visible_in_tree(), "Présent et visible · " + id)
	if control == null: return
	var n: Node = control.get_parent()
	while n != null:
		if n is ScrollContainer: (n as ScrollContainer).ensure_control_visible(control)
		n = n.get_parent()
	await settle(6)
	await click(control.get_global_rect().get_center())

func appliquer_taille() -> void:
	# Sans écran (CI) : fenêtre de la même taille, sinon les clics tombent hors de la page.
	if captures.is_empty():
		if root.size != taille:
			root.size = taille
			await settle(8)
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and root.size == taille: return
	# Le jeu démarre en plein écran : attendre le passage en fenêtre avant de la redimensionner (comme qa_runner.gd).
	# Le jeu remet la fenêtre maximisée dès qu'on la réduit (main.gd) : ce gardien est débranché pour les captures.
	var gardien := Callable(app, "_keep_filled_display")
	for signal_fenetre: Signal in [root.size_changed, root.focus_entered]:
		if signal_fenetre.is_connected(gardien): signal_fenetre.disconnect(gardien)
	var limite := Time.get_ticks_msec() + 15000
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	while DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED and Time.get_ticks_msec() < limite: await process_frame
	root.borderless = true
	while root.size != taille and Time.get_ticks_msec() < limite:
		root.size = taille
		DisplayServer.window_set_size(taille)
		await create_timer(0.5).timeout
	check(root.size == taille, "Fenêtre à la taille demandée : %s" % str(root.size))
	app._render(false)
	await wait_worker()

func fermer_guide() -> void:
	if not is_instance_valid(app.coach): return
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	app.coach.close()

func capture(nom: String) -> void:
	if captures.is_empty(): return
	await appliquer_taille()
	fermer_guide()
	await settle(20)
	await create_timer(1.0).timeout
	fermer_guide()
	await settle(10)
	var image := root.get_texture().get_image()
	check(image != null and image.get_size() == taille, "Image à la taille demandée : " + (str(image.get_size()) if image != null else "aucune"))
	if image != null: image.save_png(captures.path_join("prets-entrants-%s-%d.png" % [nom, taille.x]))

func cle(id: String) -> String: return id.replace(":", "_").replace(".", "_")
func lignes() -> Array: return found("PretsEntrantsLignes").get_children().filter(func(n: Node) -> bool: return n.has_meta("genre") and not n.is_queued_for_deletion()) if found("PretsEntrantsLignes") != null else []
## Aucun texte sous 11 px affichés (échelle de la page comprise).
func textes_lisibles(contexte: String) -> void:
	var petits: Array[String] = []
	var page := found("CarnetMarket")
	for c: Control in page.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or str(c.get("text")).is_empty(): continue
		var px := c.get_theme_font_size("font_size") * c.get_global_transform().get_scale().y
		if px < 10.95: petits.append("%s « %s » %.1f px" % [c.name, c.get("text"), px])
	check(petits.is_empty(), "Aucun texte sous 11 px (%s) : %s" % [contexte, ", ".join(petits.slice(0, 6))])
## Aucun texte d'une ligne ne sort de sa place (coupe sans points de suspension, chevauchement du suivant).
func textes_sans_chevauchement(contexte: String) -> void:
	var fautes: Array[String] = []
	for ligne: Control in lignes():
		var zones: Array = []
		for c: Control in ligne.find_children("*", "Label", true, false):
			var l := c as Label
			if l.text.is_empty(): continue
			var police := l.get_theme_font("font")
			var large := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			var r := l.get_global_rect()
			var encre := minf(large * l.get_global_transform().get_scale().x, r.size.x)
			var x := r.position.x + (r.size.x - encre) * (1.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 0.5 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
			zones.append({"r": Rect2(x, r.position.y + r.size.y * .2, encre, r.size.y * .6), "t": l.text})
		for i in zones.size():
			for j in range(i + 1, zones.size()):
				if (zones[i].r as Rect2).intersects(zones[j].r): fautes.append("%s × %s" % [zones[i].t, zones[j].t])
	check(fautes.is_empty(), "Aucun chevauchement dans les lignes (%s) : %s" % [contexte, ", ".join(fautes.slice(0, 6))])
func emprunte(id: String) -> bool:
	return (app.model.get("squad", []) as Array).any(func(p: Dictionary) -> bool: return str(p.id) == id and p.get("pretEntrant") is Dictionary)

func run() -> void:
	var voulu := OS.get_environment("CD_PRETS_ENTRANTS_TAILLE")
	if voulu.contains("x"): taille = Vector2i(int(voulu.get_slice("x", 0)), int(voulu.get_slice("x", 1)))
	var non := OS.get_environment("CD_PRETS_NON")
	var oui := OS.get_environment("CD_PRETS_OUI")
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	# Les captures montrent l'écran sans les conseils du guide.
	if not captures.is_empty(): app.coach.disable()
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await appliquer_taille()
	var export := OS.get_environment("CD_PRETS_EXPORT")
	check(not export.is_empty() and app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière de test importée")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	fermer_guide()
	app._navigate("Recrutement", false)
	await wait_worker()
	await create_timer(1.5).timeout
	fermer_guide()
	dedans("MarketTabPrets")
	await click_id("MarketTabPrets")
	await wait_worker()
	dedans("PretsEntrantsTable")
	dedans("PretsBarre")
	var onglet_prets := found("MarketTabPrets").get_global_rect()
	var table := found("PretsEntrantsTable").get_global_rect()
	check(table.position.y >= onglet_prets.end.y - 1 and found("PretsBarre").get_global_rect().position.y >= table.end.y - 1, "Liste entre les onglets et la barre des choix")
	var ariane := found("ImmersiveCrumb2") as Button
	check(ariane != null and ariane.text == "Prêts", "Fil d'Ariane : « Prêts »")
	check(texte("PretsEntrantsCompte").begins_with("0 /"), "Aucun prêt au départ : " + texte("PretsEntrantsCompte"))
	var Prets: Script = load("res://ui/immersive08/prets_entrants_page.gd")
	var feuille: Dictionary = Prets._lue(app).feuille
	var toutes := lignes()
	var candidats := toutes.filter(func(n: Node) -> bool: return n.get_meta("genre") == "candidat")
	check(candidats.size() == feuille.candidats.size() and candidats.size() > 12, "Tous les candidats du poste, au-delà de l'écran : %d" % candidats.size())
	var vue := found("PretsEntrantsListe").get_global_rect()
	var visibles := toutes.filter(func(n: Control) -> bool: return vue.grow(1).encloses(n.get_global_rect())).size()
	print("INFO ", candidats.size(), " candidats, ", visibles, " lignes visibles")
	check(visibles >= 13, "Au moins 13 lignes visibles d'un coup : %d" % visibles)
	# Le classement : les payables autour du blessé, puis les trop chers.
	var blesse := found("PretsNotreBlesse")
	check(blesse != null and texte("PretsReferenceTexte").begins_with("BLESSÉ · "), "Notre blessé est rangé dans la liste : " + texte("PretsReferenceTexte"))
	var payables := {}
	var salaires := {}
	for c: Dictionary in feuille.candidats:
		payables[str(c.playerId)] = c.parts.any(func(p: Dictionary) -> bool: return int(p.part) == 75 and p.get("blocage") == null)
		salaires[str(c.playerId)] = c
	var avant_blesse: Array = []
	var apres_blesse: Array = []
	var hors: Array = []
	var vu_blesse := false
	var vu_hors := false
	for n: Node in found("PretsEntrantsLignes").get_children():
		if n is Label and (n as Label).text == "HORS BUDGET": vu_hors = true
		if not n.has_meta("genre"): continue
		if n.get_meta("genre") == "blesse": vu_blesse = true
		elif vu_hors: hors.append(n)
		elif vu_blesse: apres_blesse.append(str(n.get_meta("verdict")))
		else: avant_blesse.append(str(n.get_meta("verdict")))
	check(avant_blesse.all(func(v: String) -> bool: return v == "MIEUX"), "Au-dessus du blessé : mieux seulement " + str(avant_blesse))
	check(not apres_blesse.has("MIEUX") and apres_blesse.rfind("PAREIL") <= maxi(-1, apres_blesse.find("MOINS BIEN") - 1 if apres_blesse.has("MOINS BIEN") else apres_blesse.size()), "Dessous : pareil puis moins bien")
	var tous: Array = avant_blesse + apres_blesse
	check(tous.has("MIEUX") and tous.has("PAREIL") and tous.has("MOINS BIEN"), "Les trois verdicts : %d / %d / %d" % [tous.count("MIEUX"), tous.count("PAREIL"), tous.count("MOINS BIEN")])
	var montres := toutes.filter(func(n: Control) -> bool: return vue.grow(1).encloses(n.get_global_rect())).map(func(n: Node) -> String: return str(n.get_meta("verdict")))
	check(montres.has("MIEUX") and montres.has("PAREIL") and montres.has("MOINS BIEN"), "Les trois verdicts visibles sans défiler")
	check(candidats.all(func(n: Node) -> bool: return payables.get(str(n.get_meta("player_id")), false) != hors.has(n)), "Les payables d'abord, les trop chers sous « HORS BUDGET »")
	check(hors.all(func(n: Node) -> bool: return n.find_child("PretsDemander_*", true, false) == null), "Trop cher : pas de bouton")
	# Poste en toutes lettres avec numéro, pour le blessé et chaque joueur.
	check(([blesse] + candidats).all(func(n: Node) -> bool: return n.find_children("PretsLignePoste_*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Troisième ligne · n° "))), "« Troisième ligne · n° … » sur chaque ligne")
	# Note estimée marquée « estimée », jamais sur notre blessé ; un joueur jamais observé ne porte aucun Niveau.
	var estimes := candidats.filter(func(n: Node) -> bool: return n.get_meta("estimee"))
	check(not estimes.is_empty() and estimes.all(func(n: Node) -> bool: return n.find_children("PretsEstimee_*", "Label", true, false).size() == 1), "Notes estimées marquées : %d" % estimes.size())
	check(not blesse.get_meta("estimee") and blesse.find_children("PretsEstimee_*", "Label", true, false).is_empty(), "Notre blessé : note connue")
	check(candidats.all(func(n: Node) -> bool: return str(n.get_meta("lettre")) != "?"), "Une note pour chaque joueur")
	for n: Node in estimes:
		var c: Dictionary = salaires[str(n.get_meta("player_id"))]
		check(c.get("rating") == null and not c.has("niveauCalcule"), "Aucun Niveau vrai envoyé : " + str(c.name))
	var page := found("CarnetMarket")
	var bulles := page.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return (c.name.begins_with("Prets") or c.name.begins_with("MarketTabPrets")) and not c.tooltip_text.is_empty())
	check(bulles.is_empty(), "Aucune bulle au survol sur l'écran des prêts : " + ", ".join(bulles.map(func(c: Control) -> String: return "%s « %s »" % [c.name, c.tooltip_text])))
	textes_lisibles("liste")
	textes_sans_chevauchement("liste")
	await capture("avant")
	# Poste, part, durée : clic direct.
	var lettres := {}
	for n: Node in lignes(): lettres[str(n.get_meta("player_id"))] = str(n.get_meta("lettre"))
	await click_id("PretsPosteChoix")
	dedans("PretsPostes")
	textes_lisibles("choix du poste")
	await capture("postes")
	var autre: Button = null
	var retour: Button = null
	for b: Button in found("PretsPostes").find_children("PretsPoste_*", "Button", true, false):
		if str(b.get_meta("poste")) == "Troisième ligne": retour = b
		elif str(b.get_meta("poste")) == "Demi d’ouverture": autre = b
	check(autre != null and retour != null, "Tous les postes proposés")
	if autre != null:
		await click_id(str(autre.name))
		await wait_worker()
		check(found("PretsPostes") == null and str(found("PretsPosteChoix").get_meta("poste")) == "Demi d’ouverture", "Un clic change de poste")
		check(found("PretsNotreBlesse") == null and texte("PretsReferenceTexte").begins_with("VOTRE "), "Sans blessé : comparé au titulaire : " + texte("PretsReferenceTexte"))
		textes_sans_chevauchement("sans blessé")
		await capture("sans-blesse")
		await click_id("PretsPosteChoix")
		for b: Button in found("PretsPostes").find_children("PretsPoste_*", "Button", true, false):
			if str(b.get_meta("poste")) == "Troisième ligne":
				await click_id(str(b.name))
				break
		await wait_worker()
	check(lignes().all(func(n: Node) -> bool: return lettres.get(str(n.get_meta("player_id")), "") == str(n.get_meta("lettre"))), "Même note à la visite suivante")
	await click_id("PretsPart100")
	check(bool(found("PretsPart100").get_meta("choisi")), "Part choisie en un clic")
	await click_id("PretsPart75")
	var retour8 := texte("PretsRetour")
	await click_id("PretsDuree12")
	check(texte("PretsRetour") != retour8, "Durée choisie en un clic : " + texte("PretsRetour"))
	await click_id("PretsDuree8")
	# NON : la raison en grand, la ligne le dit, rien d'autre ne change.
	var effectif: int = app.model.squad.size()
	await click_id("PretsDemander_" + cle(non))
	await wait_worker()
	check(texte("PretsReponse") == "NON" and not texte("PretsRaison").is_empty(), "NON avec sa raison : " + texte("PretsRaison"))
	check(found("PretsDemander_" + cle(non)) == null and found("PretsNon_" + cle(non)) != null, "Plus de bouton tant que la réponse vaut")
	check(app.model.squad.size() == effectif and not emprunte(non), "Personne n'est arrivé")
	dedans("PretsReponseNon")
	textes_lisibles("NON")
	await capture("non")
	# OUI : le joueur arrive, rangé parmi nos troisièmes lignes ; compteur, masse et onglet suivent.
	var promise := 0.0
	for p: Dictionary in salaires[oui].parts:
		if int(p.part) == 75: promise = float(p.masseApres)
	await click_id("PretsDemander_" + cle(oui))
	await wait_worker()
	await create_timer(0.5).timeout
	check(texte("PretsReponse") == "OUI", "OUI en grand : " + texte("PretsReponse"))
	check(emprunte(oui) and app.model.squad.size() == effectif + 1, "Le joueur est dans l'effectif")
	check(texte("PretsEntrantsCompte").begins_with("1 /"), "Compteur à jour : " + texte("PretsEntrantsCompte"))
	var recrue := found("PretsLigne_" + cle(oui))
	check(recrue != null and recrue.get_meta("genre") == "recrue" and found("PretsNotreBlesse") != null, "Nos joueurs du poste, la recrue dedans, le blessé à sa place")
	check(lignes().all(func(n: Node) -> bool: return not n.get_meta("estimee")), "Nos joueurs : notes connues")
	var lettre_recrue := str(recrue.get_meta("lettre")) if recrue != null else ""
	var onglet := found("MarketTabPrets") as Button
	check(onglet != null and onglet.text.ends_with("1"), "L'onglet compte l'emprunté")
	var jauge: Dictionary = app.model.get("clubLife", {}).get("jauges", {}).get("seasons", [{}])[0]
	check(jauge.has("wageBill") and is_equal_approx(float(jauge.wageBill), promise), "La masse promise (%s) est celle de la jauge (%s)" % [str(promise), str(jauge.get("wageBill"))])
	dedans("PretsReponseOui")
	textes_lisibles("OUI")
	textes_sans_chevauchement("OUI")
	await capture("oui")
	await click_id("PretsRetourListe")
	check(found("PretsReponseOui") == null and found("PretsLigne_" + cle(oui)) == null, "Retour à la liste : il n'est plus à emprunter")
	# Effectif : il se reconnaît, sans prolongation ni vente.
	app._navigate("Effectif", false)
	await wait_worker()
	await create_timer(1.0).timeout
	fermer_guide()
	app.selected_player = oui
	var nom := ""
	for p: Dictionary in app.model.squad:
		if str(p.id) == oui: nom = str(p.name)
	var ligne := app.find_child("SquadOpenPlayer_" + oui.validate_node_name(), true, false) as Control
	check(ligne != null, "Sa ligne est dans l'Effectif : " + nom)
	if ligne != null:
		var n: Node = ligne.get_parent()
		while n != null:
			if n is ScrollContainer: (n as ScrollContainer).ensure_control_visible(ligne)
			n = n.get_parent()
		await settle(10)
		var badge := ligne.get_parent().find_child("RosterBadge_Emprunt", true, false)
		check(badge != null, "Badge « Prêt » sur sa ligne")
		var rond := ligne.get_parent().find_child("RosterLevel", true, false)
		check(rond != null and str(rond.get_meta("lettre", "")) == lettre_recrue, "Même note à l'Effectif qu'après le OUI : " + lettre_recrue)
		await capture("effectif")
	app.navigation_controller.open_entity({"kind": "player", "id": oui})
	await wait_worker()
	await create_timer(1.0).timeout
	fermer_guide()
	check(found("PlayerLoanClub") != null, "La fiche dit d'où il vient")
	var verdict := found("PlayerVerdictContract") as Button
	check(verdict != null and verdict.text.begins_with("en prêt"), "L'en-tête annonce le prêt, pas le contrat de son club")
	check(found("OfferRenewal") == null and found("PlayerSaleOpen") == null, "Ni prolongation ni marché sur la fiche")
	await capture("fiche")
	await click_id("FullPlayerTab3")
	await settle(15)
	check(found("PlayerContractTerms") != null and found("PlayerLoanEnd") != null, "Onglet Contrat : le prêt")
	check(found("OfferRenewal") == null and found("PlayerSaleToggle") == null, "Onglet Contrat : ni prolonger ni vendre")
	await capture("contrat")
	await clavier(OS.get_environment("CD_PRETS_OUI2"))
	print("PRETS ENTRANTS %d controles, %d echec" % [checks, failures.size()])
	app.queue_free()
	await settle(4)
	quit(1 if failures.size() > 0 else 0)
