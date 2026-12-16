extends SceneTree
## Recrutement › Prêts (maquette A, 16/12/2026) : onglet, liste, NON avec sa raison, OUI, Effectif et fiche de l'emprunté.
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
	dedans("PretsEntrantsVolet")
	# Les pilules de postes ne mordent ni les onglets ni le tableau.
	var onglet_prets := found("MarketTabPrets").get_global_rect()
	var pilule := found("PretsPoste_0")
	check(pilule != null and pilule.get_global_rect().position.y >= onglet_prets.end.y - 1 and pilule.get_global_rect().end.y <= found("PretsEntrantsTable").get_global_rect().position.y + 1, "Pilules de postes entre les onglets et le tableau")
	var ariane := found("ImmersiveCrumb2") as Button
	check(ariane != null and ariane.text == "Prêts", "Fil d'Ariane : « Prêts »")
	check(texte("PretsEntrantsCompte").begins_with("0 /"), "Aucun prêt au départ : " + texte("PretsEntrantsCompte"))
	var lignes: Array = found("PretsEntrantsLignes").get_children() if found("PretsEntrantsLignes") != null else []
	print("INFO ", lignes.size(), " candidats au poste du blessé")
	check(lignes.size() > 12, "La liste dépasse l'écran et défile")
	check(found("PretsNotreBlesse") != null, "Notre blessé au poste est rappelé")
	# Ceux que le club peut payer (part proposée d'office, 75 %) d'abord, les autres après.
	var Prets: Script = load("res://ui/immersive08/prets_entrants_page.gd")
	var payables := {}
	for c: Dictionary in Prets._lue(app).feuille.candidats:
		payables["PretsLigne_" + str(c.playerId).replace(":", "_").replace(".", "_")] = c.parts.any(func(p: Dictionary) -> bool: return int(p.part) == 75 and p.get("blocage") == null)
	var ordre: Array = lignes.map(func(n: Node) -> bool: return payables.get(str(n.name), false))
	check(ordre.has(true) and ordre.has(false), "Des payables et des trop chers au poste")
	check(ordre.rfind(true) < ordre.find(false), "Les joueurs payables d'abord, les trop chers après")
	check(found("PretsDemander") != null, "Le joueur ouvert par défaut est payable : la demande est proposée")
	var page := found("CarnetMarket")
	var bulles := page.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return (c.name.begins_with("Prets") or c.name.begins_with("MarketTabPrets")) and not c.tooltip_text.is_empty())
	check(bulles.is_empty(), "Aucune bulle au survol sur l'écran des prêts : " + ", ".join(bulles.map(func(c: Control) -> String: return "%s « %s »" % [c.name, c.tooltip_text])))
	await capture("avant")
	# NON : la raison remplace le bouton, rien d'autre ne change.
	var effectif: int = app.model.squad.size()
	await click_id("PretsChoisir_" + non.replace(":", "_").replace(".", "_"))
	check(str(found("PretsEntrantsVolet").get_meta("player_id", "")) == non, "Le volet suit le joueur cliqué")
	await click_id("PretsDemander")
	await wait_worker()
	check(texte("PretsReponse") == "NON" and not texte("PretsRaison").is_empty(), "NON avec sa raison : " + texte("PretsRaison"))
	check(found("PretsDemander") == null, "Plus de bouton tant que la réponse vaut")
	check(app.model.squad.size() == effectif and not emprunte(non), "Personne n'est arrivé")
	dedans("PretsReponseNon")
	await capture("non")
	# OUI : le joueur arrive, le compteur, la masse et l'onglet suivent.
	await click_id("PretsChoisir_" + oui.replace(":", "_").replace(".", "_"))
	check(found("PretsDemander") != null, "Un autre joueur : le bouton revient")
	var promise := texte("PretsMasseApres")
	await click_id("PretsDemander")
	await wait_worker()
	await create_timer(0.5).timeout
	check(texte("PretsReponse") == "OUI", "OUI dans le volet : " + texte("PretsReponse"))
	check(emprunte(oui) and app.model.squad.size() == effectif + 1, "Le joueur est dans l'effectif")
	check(texte("PretsEntrantsCompte").begins_with("1 /"), "Compteur à jour : " + texte("PretsEntrantsCompte"))
	check(found("PretsLigne_" + oui.replace(":", "_").replace(".", "_")) == null, "Il n'est plus à emprunter")
	var onglet := found("MarketTabPrets") as Button
	check(onglet != null and onglet.text.ends_with("1"), "L'onglet compte l'emprunté")
	var jauge: Dictionary = app.model.get("clubLife", {}).get("jauges", {}).get("seasons", [{}])[0]
	check(jauge.has("wageBill") and promise.begins_with(("%.2f" % (float(jauge.wageBill) / 1000000.0)).replace(".", ",")), "La masse annoncée (%s) est celle de la jauge (%s)" % [promise, str(jauge.get("wageBill"))])
	dedans("PretsReponseOui")
	await capture("oui")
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
	print("PRETS ENTRANTS %d controles, %d echec" % [checks, failures.size()])
	app.queue_free()
	await settle(4)
	quit(1 if failures.size() > 0 else 0)
