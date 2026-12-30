extends SceneTree
# Jouer un amical (lot 5), carrière Monde réelle, vrais clics. 1er amical : « Moi » (Bureau → préparation → avant-match →
# composition → « Qui mène le match ? » → causerie → direct → après-match → Bureau). 2e : « Gabi ». 3e : « Jour suivant »
# le laisse au staff. Jamais de classement, de rang, de conférence ni du nom du championnat.
# CD_AMICAUX_DIRECT_CAPTURES=<dossier> (et un rendu graphique) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const MainMoteur = preload("res://main_moteur.gd")
## Colonne de droite du direct (tests/helpers/direct_colonne.gd).
const Colonne = preload("helpers/direct_colonne.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 10) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 180000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	await settle()

func finish() -> void:
	print("AMICAL EN DIRECT : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null:
		app.closing = true
		app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func degager() -> void:
	if is_instance_valid(app.coach): app.coach.close()
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.queue_free()
	await settle(4)

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "Control", true, false):
		if (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion(): return n
	return null

func rect(n: Control) -> Rect2:
	var t := n.get_global_transform_with_canvas()
	return Rect2(t * Vector2.ZERO, t.basis_xform(n.size))

## Vrai clic au centre du contrôle.
func cliquer(nom: String) -> bool:
	var n := noeud(nom)
	check(n != null, "Contrôle présent : " + nom)
	if n == null: return false
	var point := rect(n).get_center()
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	mouvement.global_position = point
	root.push_input(mouvement)
	await process_frame
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		clic.position = point
		clic.global_position = point
		root.push_input(clic)
		await process_frame
	await settle()
	return true

## Vrai clic de souris poussé tout de suite (dans l'image où l'état vient d'être lu : pas d'image de plus avant l'appui).
func clic_immediat(point: Vector2) -> void:
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	mouvement.global_position = point
	root.push_input(mouvement, true)
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		clic.position = point
		clic.global_position = point
		root.push_input(clic, true)

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_AMICAUX_DIRECT_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture : " + nom)

## Tous les textes à l'écran.
func textes(sous: Node) -> Array[String]:
	var out: Array[String] = []
	for n: Node in sous.find_children("*", "Control", true, false):
		if not (n as Control).is_visible_in_tree(): continue
		if n is Label: out.append((n as Label).text)
		elif n is Button: out.append((n as Button).text)
	return out

## Noms du championnat du club (aucun ne doit paraître sur un écran de l'amical).
func championnat() -> Array[String]:
	var id := str(app.model.meta.get("leagueId", ""))
	var noms: Array[String] = []
	var identite: Dictionary = app.model.meta.get("competitionIdentities", {}).get(id, {})
	for nom: Variant in [identite.get("name"), identite.get("shortName")]:
		if nom is String and not nom.is_empty(): noms.append(str(nom).to_upper())
	for ligue: Dictionary in app.model.get("leagues", []):
		if str(ligue.get("id", "")) == id and not str(ligue.get("name", "")).is_empty(): noms.append(str(ligue.name).to_upper())
	return noms

func sans_championnat(sous: Node, ecran: String) -> void:
	var noms := championnat()
	check(not noms.is_empty(), ecran + " : nom du championnat connu")
	var rang := RegEx.create_from_string("\\b(1er|\\d+e) · \\d+ pts?\\b|CLASSEMENT|JOURNÉE|\\bJ\\d+\\b")
	for texte: String in textes(sous):
		var haut := texte.to_upper()
		for nom: String in noms:
			check(not RegEx.create_from_string("\\b" + nom + "\\b").search(haut), "%s : pas de « %s » (%s)" % [ecran, nom, texte])
		check(rang.search(haut) == null, "%s : ni classement, ni rang, ni journée (%s)" % [ecran, texte])

func amicaux() -> Array:
	return app.model.get("amicaux", [])

func causerie() -> Variant:
	return app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")

func apres() -> Control:
	var director: Node = app.contextual_director
	if not director.active() or director.kind != "live": return null
	var vue: Variant = director.view.get("apres_match")
	return vue if vue is Control and is_instance_valid(vue) and (vue as Control).is_visible_in_tree() else null

## Passe la causerie affichée comme un joueur (« Sans prendre la parole » ou « Continuer »).
func passer_causerie() -> void:
	var nom := "TalkSkip" if noeud("TalkSkip") != null else "TalkContinue"
	if noeud(nom) == null: return
	await cliquer(nom)
	await wait_idle()

func attendre_apres(limite_ms := 300000) -> Control:
	var limite := Time.get_ticks_msec() + limite_ms
	while Time.get_ticks_msec() < limite:
		if apres() != null: return apres()
		if not app.waiting and causerie() is Dictionary: await passer_causerie()
		await settle(10)
	print("DIAG route=", app.route, " dernier=", app.last_command, " en direct=", app.model.get("live") is Dictionary, " confirmation=", noeud("ConfirmationStaff") != null, " erreur=", app.last_error)
	return null

## Avance jour par jour (commandes publiques) jusqu'à la date de l'amical.
func jusquau(date: String) -> bool:
	for essai in 80:
		await Flow.settle_club_meetings(app, self, check)
		if str(app.model.meta.calendarToday) >= date: break
		if not await Flow.settle_mandatory_actions(app, self, check): return false
		if not await Flow.command_wait(app, self, check, "advance_day", {"fromDate": str(app.model.meta.calendarToday)}): return false
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle(20)
	await degager()
	check(str(app.model.meta.calendarToday) == date, "Jour de l'amical atteint : " + date)
	return str(app.model.meta.calendarToday) == date

## Du Bureau à l'avant-match par le bouton principal : composition d'abord si la feuille est à faire.
func vers_avant_match(cle: String) -> bool:
	check(str(app.model.next.competitionId) == "amical", cle + " : la rencontre du jour est l'amical")
	check(app.next_day_available(), cle + " : « Jour suivant » reste permis")
	check(app.primary_text() != "CONTINUER", cle + " : le bouton principal propose le match (%s)" % app.primary_text())
	var numero := 1 if cle == "moi" else 2
	check(textes(app.root_content).any(func(t: String): return t.to_lower().contains("match amical %d/3" % numero)), cle + " : le Bureau annonce l'amical %d/3" % numero)
	await capture("amical-jour-" + cle)
	if app.primary_text() == "COMPOSITION  →":
		app.primary_action()
		await wait_idle()
		await degager()
		check(app.route == "Composition", cle + " : composition (%s)" % app.route)
		sans_championnat(app.root_content, cle + " composition")
		await capture("amical-composition-" + cle)
		await Flow.command_wait(app, self, check, "auto_lineup")
		await degager()
	check(app.primary_text() == "PRÉPARATION  →", cle + " : puis la préparation (%s)" % app.primary_text())
	app.primary_action()
	await wait_idle()
	await degager()
	check(app.route == "Préparation", cle + " : préparation (%s)" % app.route)
	sans_championnat(app.root_content, cle + " préparation")
	await capture("amical-preparation-" + cle)
	check(app.primary_text() == "AVANT-MATCH  →", cle + " : puis l'avant-match (%s)" % app.primary_text())
	# La préparation lit encore des fiches : le bouton principal les attend, comme un joueur.
	await wait_idle()
	app.primary_action()
	await wait_idle()
	await settle(30)
	await degager()
	check(app.route == "Match" and noeud("MatchOpening") != null, cle + " : avant-match ouvert (%s)" % app.route)
	return noeud("MatchOpening") != null

func avant_match(cle: String) -> void:
	check(noeud("MatchPosterStanding0") == null and noeud("MatchPosterStanding1") == null, cle + " : ni classement ni rang")
	var haut := noeud("MatchFixtureCompetition")
	check(haut != null and str(haut.get_meta("competition_id", "")) == "amical", cle + " : logo et couleur « Match amical »")
	sans_championnat(noeud("MatchOpening"), cle + " avant-match")
	check(noeud("MatchOpening").overflows().is_empty(), cle + " : rien ne déborde %s" % [noeud("MatchOpening").overflows()])

## Après-match : ni classement ni autres matchs ; « Valider le résultat » revient au Bureau.
func apres_match(cle: String, numero: int) -> void:
	var ecran := await attendre_apres()
	check(ecran != null, cle + " : après-match affiché")
	if ecran == null: return
	await settle(20)
	ecran = apres()
	for nom: String in ["ApresMatchClassement", "ApresMatchAutresMatchs", "ApresMatchRang"]:
		check(ecran.find_child(nom, true, false) == null, cle + " : pas de " + nom)
	var tag := ecran.find_child("ApresMatchCompetition", true, false)
	check(tag != null and str(tag.get_meta("competition_id", "")) == "amical", cle + " : logo et couleur « Match amical » à l'après-match")
	sans_championnat(ecran, cle + " après-match")
	await capture("amical-apres-match-" + cle)
	await cliquer("ApresMatchValider")
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.get("live") is Dictionary or causerie() is Dictionary) and Time.get_ticks_msec() < limite:
		if not app.waiting and causerie() is Dictionary: await passer_causerie()
		await settle(10)
	await settle(30)
	check(not app.model.get("live") is Dictionary, cle + " : amical clos")
	check(app.route == "Bureau", cle + " : retour au Bureau (%s)" % app.route)
	# Un blessé peut ouvrir le point médical, comme après tout match ; jamais la salle de presse.
	check(not app.contextual_director.active() or app.contextual_director.kind == "medical", cle + " : aucune conférence après l'amical (%s)" % app.contextual_director.kind)
	check(bool(amicaux()[numero].get("played", false)), cle + " : résultat de l'amical enregistré")
	check(not bool(app.model.get("clubLife", {}).get("press", {}).get("conference", {}).get("available", false)), cle + " : pas de conférence de presse")
	await degager()
	await capture("amical-bureau-" + cle)

func run() -> void:
	create_timer(2000.0 if OS.get_environment("CD_AMICAUX_DIRECT_FIN") == "1" else 1050.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 1050 s")
		finish())
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 9, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, check)
	await Flow.command_wait(app, self, check, "reprise_decide", {"decision": "amicaux", "option": "equilibre"})
	await degager()
	check(amicaux().size() == 3, "Trois amicaux")
	if amicaux().size() != 3: return finish()

	# 1er amical : « Moi ».
	if not await jusquau(str(amicaux()[0].date)): return finish()
	check(app.model.meta.get("preseason") != null, "Avant-saison en cours")
	check(bool(app.model.meta.calendarCadence.matchReady) and bool(app.model.meta.calendarCadence.canAdvance), "Jour d'amical : coup d'envoi et jour suivant permis")
	if not await vers_avant_match("moi"): return finish()
	avant_match("moi")
	await capture("amical-avant-match-moi")
	await cliquer("MatchOpenDelegation")
	await settle(20)
	sans_championnat(noeud("MatchOpening"), "page « Qui mène le match ? »")
	await capture("amical-qui-mene")
	await cliquer("MatchDelegationMoi")
	await wait_idle()
	check(causerie() is Dictionary and str(causerie().get("phase", "")) == "pre", "moi : causerie d'avant-match")
	await settle(20)
	await capture("amical-causerie-moi")
	await passer_causerie()
	await settle(40)
	var live: Variant = app.model.get("live")
	check(live is Dictionary and not bool(live.get("finished", false)), "moi : match en direct")
	check(str(app.model.next.competitionId) == "amical" and str(app.model.meta.calendarToday) == str(amicaux()[0].date), "moi : l'amical reste la rencontre pendant le direct")
	check(app.contextual_director.active() and app.contextual_director.kind == "live", "moi : écran du direct")
	if not (live is Dictionary): return finish()
	# Quelques instants joués, puis « Plus » → « Confier la fin à l'adjoint » et sa confirmation.
	var limite := Time.get_ticks_msec() + 60000
	while noeud("MatchBetweenMore") == null and Time.get_ticks_msec() < limite:
		if not app.waiting and causerie() is Dictionary: await passer_causerie()
		await settle(10)
	if OS.get_environment("CD_AMICAUX_DIRECT_FIN") == "1":
		await direct_entier()
		return finish()
	await create_timer(3.0).timeout
	sans_championnat(app.contextual_director.view, "direct")
	if noeud("MatchBetweenStandingsColumn") != null: colonne_entiere("direct", root.size)
	await capture("amical-direct-moi")
	var plus := noeud("MatchBetweenMore") as MenuButton
	check(plus != null, "moi : menu Plus du direct")
	if plus == null: return finish()
	# « Confier la fin » cliqué (vrai clic) pendant qu'une minute du direct est en route : le bouton n'est pas grisé, l'ordre est
	# retenu et joué dès la réponse (plus de redonne), une seule fois, même redonné ; jamais envoyé quand le match est fini.
	# Un temps fort peut recouvrir l'écran intermédiaire à cet instant : l'option « Confier la fin » prend alors le chemin du menu
	# du match (écran caché), pas le panneau. Le test attend donc que l'écran intermédiaire soit de retour, puis choisit l'option
	# dans la même image (vérification et choix sans attente entre les deux), puis attend l'apparition réelle du panneau.
	var retour := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < retour:
		plus = noeud("MatchBetweenMore") as MenuButton
		if plus != null: break
		await settle(2)
	check(plus != null, "moi : l'écran intermédiaire est revenu (menu Plus) avant « Confier la fin »")
	if plus == null: return finish()
	plus.get_popup().id_pressed.emit(2)
	var confirmer: Button = null
	for image in 90:
		confirmer = noeud("MatchBetweenHandOverConfirm") as Button
		if confirmer != null: break
		await process_frame
	await settle(2)
	confirmer = noeud("MatchBetweenHandOverConfirm") as Button
	check(confirmer != null, "moi : panneau « Confier la fin à l'adjoint »")
	if confirmer == null: return finish()
	var delegations := func() -> int: return Array(app.bridge.sent_commands).count("delegate")
	check(delegations.call() == 0, "moi : aucun ordre envoyé avant le clic")
	var fenetre := Time.get_ticks_msec() + 90000
	while not (app.waiting and str(app.last_command) == "tick" and app.queued_action.is_empty()) and Time.get_ticks_msec() < fenetre: await process_frame
	check(app.waiting and str(app.last_command) == "tick", "moi : une minute du direct est en route (%s)" % str(app.last_command))
	check(not confirmer.disabled, "moi : « Confier la fin à l'adjoint → » n'est pas grisé pendant la minute en route")
	clic_immediat(rect(confirmer).get_center())
	# Le même ordre redonné aussitôt (double clic) ne part pas deux fois.
	if app.waiting: app.contextual_director.command("delegate")
	var retenu := func() -> bool: return delegations.call() > 0 or str(app.queued_action.get("command", "")) == "delegate" or str(app.last_command) == "delegate"
	fenetre = Time.get_ticks_msec() + 5000
	while not retenu.call() and Time.get_ticks_msec() < fenetre: await process_frame
	check(retenu.call(), "moi : l'ordre cliqué pendant la minute en route est retenu")
	await wait_idle()
	if await attendre_apres(60000) != null:
		check(delegations.call() == 1, "moi : l'ordre n'est envoyé qu'une fois (%d)" % delegations.call())
		# Un ordre resté en file alors que le match est fini n'est jamais envoyé.
		app.queued_action = {"command": "delegate", "payload": {}, "target_route": ""}
		MainMoteur._send_queued_action(app)
		await settle(10)
		check(delegations.call() == 1 and app.queued_action.is_empty(), "moi : un ordre en file après la fin du match n'est pas envoyé")
	await apres_match("moi", 0)

	# 2e amical : « Gabi ».
	if not await jusquau(str(amicaux()[1].date)): return finish()
	if not await vers_avant_match("gabi"): return finish()
	avant_match("gabi")
	await cliquer("MatchOpenDelegation")
	await settle(20)
	await cliquer("MatchDelegationConfirm")
	await settle(20)
	check(noeud("ConfirmationStaff") != null, "gabi : confirmation avant de confier le match")
	sans_championnat(noeud("ConfirmationStaff"), "confirmation de Gabi")
	await capture("amical-confirmation-gabi")
	# La fenêtre ignore la souris à son ouverture (garde contre le double clic) et pendant une lecture en cours.
	await create_timer(0.8).timeout
	await wait_idle()
	await cliquer("ConfirmationStaffOui")
	await wait_idle()
	await apres_match("gabi", 1)

	# 3e amical : « Jour suivant » le confie au staff.
	if not await jusquau(str(amicaux()[2].date)): return finish()
	check(app.next_day_available(), "3e : « Jour suivant » disponible")
	app.next_day_action()
	await wait_idle()
	check(bool(amicaux()[2].get("played", false)) and not app.model.get("live") is Dictionary, "3e : « Jour suivant » l'a laissé au staff")
	finish()

func colonne_entiere(moment: String, taille: Vector2i) -> void:
	var between: Control = app.contextual_director.view.regie.between
	var defauts := Colonne.defauts(between, taille)
	check(defauts.is_empty(), "moi : colonne de droite du direct, %s, %s (%s)" % [moment, str(taille), str(defauts)])

## Le direct de l'amical jusqu'à la fin du match, relevé à la 4e minute, après la pause, en fin de match et au coup de sifflet final.
func direct_entier() -> void:
	root.size = Vector2i(1280, 720)
	for minute: int in [4, 44, 78, 200]:
		var limite := Time.get_ticks_msec() + 600000
		while Time.get_ticks_msec() < limite:
			var live: Variant = app.model.get("live")
			if not live is Dictionary: return
			if noeud("MatchBetweenStandingsColumn") != null and (releve_du(minute, live) or bool(live.get("finished", false))): break
			var reprendre := noeud("MatchBetweenStopResume") as Button
			if app.waiting: pass
			elif causerie() is Dictionary: await passer_causerie()
			elif reprendre != null and not reprendre.disabled: reprendre.pressed.emit()
			elif noeud("MatchBetweenStandingsColumn") != null and bool(live.get("paused", false)) and not bool(live.get("finished", false)): await basculer_pause(false)
			await settle(4)
		if noeud("MatchBetweenStandingsColumn") == null: return check(false, "moi : écran 2D du direct à la %de minute" % minute)
		if not app.model.get("live") is Dictionary: return
		var fini := bool(app.model.live.get("finished", false))
		# Le terrain tient l'image de l'enjeu le temps que la pause arrive au moteur (sinon un fait de plus se joue).
		var tenu: Control = app.contextual_director.view.regie.between.terrain if minute == 78 and enjeu_au_bandeau() != null else null
		if tenu != null: tenu.set_process(false)
		if not fini and not bool(app.model.live.get("paused", false)): await basculer_pause(true)
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			root.size = taille
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
			await settle(40)
			if noeud("MatchBetweenStandingsColumn") == null: break
			colonne_entiere("fin du match" if fini else "%de minute" % minute, taille)
			var enjeu := enjeu_au_bandeau()
			if enjeu != null:
				print("ENJEU_AU_BANDEAU %s %s « %s »" % [str(taille), str(app.model.live.get("minute")), enjeu.text])
				check(enjeu.get_theme_font_size("font_size") >= 12 and enjeu.get_visible_line_count() == enjeu.get_line_count() and rect(app.contextual_director.view.regie.between.phrase_fm).grow(1.0).encloses(rect(enjeu)), "moi : enjeu entier au bandeau, %s" % str(taille))
			await capture("amical-direct-%s-%d" % ["fin" if fini else str(minute), taille.y])
		root.size = Vector2i(1280, 720)
		if is_instance_valid(tenu): tenu.set_process(true)
		if fini: return

## Minute du relevé atteinte ; en fin de match serrée (7 points ou moins), le relevé attend l'enjeu au bandeau.
func releve_du(minute: int, live: Dictionary) -> bool:
	if minute != 78: return int(live.get("minute", 0)) >= minute
	var score: Array = live.get("score", [0, 0])
	return enjeu_au_bandeau() != null or (int(live.get("minute", 0)) >= minute and absi(int(score[0]) - int(score[1])) > 7)

## L'enjeu d'une fin de match serrée, tel qu'il est écrit au bandeau (null : un fait ou l'état du match le tient).
func enjeu_au_bandeau() -> Label:
	var view: Variant = app.contextual_director.view
	if view == null or not is_instance_valid(view) or view.get("regie") == null: return null
	for l: Node in view.regie.between.fil.get_children():
		if str(l.name).begins_with("MatchBetweenStake") and not l.is_queued_for_deletion() and (l as Label).is_visible_in_tree(): return l
	return null

## Pause ou reprise ; un arrêt de jeu ou la sirène peut l'avoir devancée dans la même image : la boucle relit alors l'état.
func basculer_pause(arret: bool) -> void:
	app._command("pause", {"paused": arret})
	await wait_idle()
	await settle(4)
