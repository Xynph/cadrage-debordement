extends SceneTree
## « Continuer » dans le vrai jeu (Godot réel + worker réel, carrière Monde au 13 juillet 2026).
## Vérifie : bouton principal « Continuer », panneau de progression (date qui défile, « Arrêter »), arrêt sur un
## événement avec son motif, « Arrêter » au milieu d'une avance (carrière sauvegardée), « Jour suivant » (+1 j et
## Ctrl+J) toujours là et d'un seul jour.
## CD_CONTINUER_CAPTURE=<fichier.png> : capture du panneau pendant l'avance (rendu fenêtré requis).
## CD_CONTINUER_MESURE=1 : mesure du 13/07 au jour du premier match, « Continuer » puis « Jour suivant » (long).
const Flow = preload("helpers/contextual_flow.gd")

class AppParTranches extends "res://main.gd":
	var tranche_courte := false

	func _continue_payload(from_date: String) -> Dictionary:
		var payload := super._continue_payload(from_date)
		# Pour l'essai d'arrêt, rendre la main après la première journée sans événement.
		if tranche_courte: payload["budgetMs"] = 1
		return payload

var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	return not app.waiting

func command(id: String, payload: Dictionary = {}) -> bool:
	if not app._command(id, payload):
		check(false, "Commande acceptée · " + id)
		return false
	await wait_idle()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func today() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func button(id: String) -> Button:
	return app.find_child(id, true, false) as Button

func ajouter_app_avec_horloge() -> void:
	# Le vrai worker hérite du préchargement. Le processus suivant, relancé par l'interface, reste ordinaire.
	var fichier := ProjectSettings.globalize_path("res://../../tests/helpers/horloge-continuer.cjs").simplify_path().replace("\\", "/")
	var anciennes_options := OS.get_environment("NODE_OPTIONS")
	var ancienne_horloge := OS.get_environment("CD_TEST_CONTINUER_HORLOGE")
	OS.set_environment("NODE_OPTIONS", (anciennes_options + ' --require "' + fichier + '"').strip_edges())
	OS.set_environment("CD_TEST_CONTINUER_HORLOGE", "1")
	root.add_child(app)
	if anciennes_options.is_empty(): OS.unset_environment("NODE_OPTIONS")
	else: OS.set_environment("NODE_OPTIONS", anciennes_options)
	if ancienne_horloge.is_empty(): OS.unset_environment("CD_TEST_CONTINUER_HORLOGE")
	else: OS.set_environment("CD_TEST_CONTINUER_HORLOGE", ancienne_horloge)

## Clic sur « Continuer » ; renvoie le résumé d'arrêt du moteur (meta.advanceUntilEvent).
func continuer(capture := "") -> Dictionary:
	var action := button("ImmersiveContinue")
	check(action != null and action.text == "CONTINUER" and not action.disabled, "Bouton principal « Continuer » (" + (action.text if action != null else "absent") + ")")
	if action == null: return {}
	var progress = app.continue_progress
	var dates: Array[String] = []
	var seen := func(_p: Dictionary): dates.append(str((app.find_child("BarreJour", true, false) as Label).text) if app.find_child("BarreJour", true, false) is Label else "")
	app.bridge.progressed.connect(seen)
	action.pressed.emit()
	await settle(2)
	check(progress.visible and progress.running, "Panneau de progression affiché dès le clic")
	check(progress.card.visible and progress.card.size.x > 200, "Carte de progression présente")
	check(progress.stop_button.visible and not progress.stop_button.disabled, "« Arrêter » disponible pendant l'avance")
	if not capture.is_empty():
		var until := Time.get_ticks_msec() + 30000
		while dates.size() < 2 and app.waiting and Time.get_ticks_msec() < until: await process_frame
		await settle(6)
		var image := root.get_texture().get_image()
		check(image != null and image.save_png(capture) == OK, "Capture du panneau : " + capture)
	await wait_idle()
	app.bridge.progressed.disconnect(seen)
	var info: Variant = app.model.get("meta", {}).get("advanceUntilEvent")
	check(info is Dictionary, "Le moteur dit pourquoi il s'arrête")
	return info if info is Dictionary else {}

func demarrer_carriere() -> void:
	app = load("res://main.tscn").instantiate()
	app.set_script(AppParTranches)
	ajouter_app_avec_horloge()
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Bureau")
	await settle()
	check(today() == "2026-07-13", "Carrière au lundi 13 juillet 2026 (" + today() + ")")
	check(button("ImmersiveNextDay") != null, "« Jour suivant » (+1 j) reste dans le bandeau")

func run() -> void:
	if OS.get_environment("CD_GODOT_SEED").is_empty(): OS.set_environment("CD_GODOT_SEED", "4242")
	root.size = Vector2i(1920, 1080)
	await demarrer_carriere()
	if OS.get_environment("CD_CONTINUER_MESURE") in ["1", "avant"]:
		await mesure()
		return finish()
	await verifier_arret_et_reprise()
	# Repartir du 13 dans un profil séparé. Le premier « Continuer » garde le budget ordinaire.
	var profil_ordinaire: String = app._profile_path().path_join("recette-continuer-ordinaire")
	app.closing = true
	app.bridge.stop()
	# Même marge que dans main.gd (_close) ; process_frame précède _process : après l'échéance, quelques images encore
	# pour que le pont ait eu son tour et libéré le processus, quelle que soit la vitesse de la machine.
	var fin_moteur := Time.get_ticks_msec() + NativeEngineBridge.STOP_GRACE_MS + 300
	var images_apres_echeance := 0
	while app.bridge.child_pid > 0 and images_apres_echeance < 3:
		await process_frame
		if Time.get_ticks_msec() >= fin_moteur: images_apres_echeance += 1
	check(app.bridge.child_pid <= 0, "Le moteur du premier profil a quitté")
	app.free()
	OS.set_environment("CD_GODOT_DATA_DIR", profil_ordinaire)
	await demarrer_carriere()
	var started := Time.get_ticks_msec()
	var info := await continuer(OS.get_environment("CD_CONTINUER_CAPTURE"))
	var stop: Dictionary = info.get("stop", {})
	print("CD_CONTINUER premier arrêt : ", JSON.stringify(info), " en ", Time.get_ticks_msec() - started, " ms")
	check(str(info.get("from", "")) == "2026-07-13" and int(info.get("days", 0)) > 1, "Plusieurs jours avancés dès le premier « Continuer » du 13 juillet")
	check(today() > "2026-07-13" and today() == str(info.get("to", "")) and today() == _shift("2026-07-13", int(info.get("days", 0))), "La date de carrière a avancé du nombre de jours annoncé jusqu'à l'arrêt")
	check(not str(stop.get("label", "")).is_empty() and stop.get("kind") != "blocage", "Arrêt motivé : " + str(stop.get("label", "")))
	await settle(2)
	check(app.continue_progress.visible and not app.continue_progress.running and app.continue_progress.title.text == str(stop.get("label", "")), "Le panneau affiche le motif d'arrêt")
	check(not app.continue_progress.stop_button.visible, "« Arrêter » disparaît à l'arrêt")
	# Arrivée de « Continuer » (ui/continuer_arrivee.gd) : sur un arrêt ordinaire, l'écran atteint est celui qui a été choisi ;
	# sur un arrêt obligatoire, la mécanique d'avant s'applique sans mémoire neuve.
	var arrivee = load("res://ui/continuer_arrivee.gd")
	check(arrivee.obligatoire(app.model) or not app.has_meta(arrivee.META_DERNIER) or app.route == str(app.get_meta(arrivee.META_DERNIER)), "Arrivée de Continuer : l'écran atteint est l'écran choisi (" + app.route + ")")
	await create_timer(3.4).timeout
	check(app.continue_progress.visible and app.continue_progress.modulate.a == 1.0, "Le panneau reste jusqu'à un geste du joueur")
	var or_rect: Rect2 = app.primary_button.get_global_rect()
	check(not app.continue_progress._has_point(app.continue_progress.get_global_transform().affine_inverse() * or_rect.get_center()), "Le bouton principal allumé reçoit son clic à travers le panneau")
	app.continue_progress.fermer_arrivee()
	check(not app.continue_progress.visible, "Le panneau se ferme au geste du joueur")
	await Flow.settle_club_meetings(app, self, check)
	# « Jour suivant » : un seul jour, par le bouton puis par Ctrl+J.
	app._navigate("Bureau")
	await settle()
	var before := today()
	var single := button("ImmersiveNextDay")
	var single_disponible := single != null and single.is_visible_in_tree() and not single.disabled
	check(single_disponible, "« Jour suivant » reste utilisable après « Continuer »")
	if single_disponible:
		single.pressed.emit()
		await wait_idle()
		check(today() == _shift(before, 1), "+1 j avance d'un seul jour (" + before + " → " + today() + ")")
	await Flow.settle_club_meetings(app, self, check)
	before = today()
	var event := InputEventKey.new()
	event.keycode = KEY_J
	event.ctrl_pressed = true
	event.pressed = true
	check(app.navigation_controller.handle_shortcut(event), "Ctrl+J est reconnu")
	await wait_idle()
	check(today() == _shift(before, 1), "Ctrl+J avance d'un seul jour (" + before + " → " + today() + ")")
	await Flow.settle_club_meetings(app, self, check)
	await verifier_arret_apres_avances()
	finish()

func cliquer_arreter() -> void:
	var arreter: Button = app.continue_progress.stop_button
	var arreter_disponible := is_instance_valid(arreter) and arreter.is_visible_in_tree() and not arreter.disabled
	check(app.waiting and app.continue_progress.running and arreter_disponible, "« Arrêter » est disponible pendant l'avance")
	if arreter_disponible: arreter.pressed.emit()
	check(app.continue_progress.stopping and arreter_disponible and arreter.disabled, "« Arrêter » est pris en compte")

func verifier_clic_arret(apres_progression: bool) -> void:
	app._navigate("Bureau")
	await settle()
	var before := today()
	var jours := 2 if apres_progression else 1
	var dates_attendues: Array[String] = [_shift(before, 1)]
	if apres_progression: dates_attendues.append(_shift(before, 2))
	var cadence: Dictionary = app.model.get("meta", {}).get("calendarCadence", {})
	var prochain: Variant = app.model.get("meta", {}).get("continuePlan")
	check(before == ("2026-07-14" if apres_progression else "2026-07-13") and cadence.get("preseason", false) and cadence.get("canAdvance", false), "Départ de la tranche avant la reprise du club")
	check(app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene") == null, "Rendez-vous de création déjà réglés")
	check(prochain is Dictionary and str(prochain.get("date", "")) > dates_attendues.back(), "Pas d'arrêt prévu avant le dernier jour de l'essai")
	var action := button("ImmersiveContinue")
	var action_disponible := action != null and action.is_visible_in_tree() and not action.disabled
	check(action_disponible, "« Continuer » disponible pour l'essai d'arrêt")
	var dates_tranches: Array[String] = []
	var on_progress := func(progression: Dictionary):
		var date := str(progression.get("today", ""))
		dates_tranches.append(date)
		check(int(progression.get("days", 0)) == dates_tranches.size(), "Une seule journée dans la tranche à 1 ms")
		# Le gestionnaire du jeu est connecté avant ce test et a déjà envoyé la tranche suivante.
		if apres_progression and dates_tranches.size() == 1:
			check(date == dates_attendues[0] and app.find_child("BarreJour", true, false) is Label and (app.find_child("BarreJour", true, false) as Label).text == load("res://ui/barre_temps.gd").jour_de_date(date), "La première progression a changé la date affichée")
			cliquer_arreter()
	app.bridge.progressed.connect(on_progress)
	app.tranche_courte = true
	if action_disponible: action.pressed.emit()
	if not apres_progression: cliquer_arreter()
	var limit := Time.get_ticks_msec() + 60000
	while dates_tranches.is_empty() and app.waiting and Time.get_ticks_msec() < limit: await process_frame
	check(not dates_tranches.is_empty(), "Le moteur a terminé une première tranche en réponse à « Continuer »")
	var termine := await wait_idle()
	check(termine and app.bridge.last_response_ok, "Le moteur confirme l'arrêt : " + app.last_error)
	app.bridge.progressed.disconnect(on_progress)
	app.tranche_courte = false
	var stopped: Dictionary = app.model.get("meta", {}).get("advanceUntilEvent", {})
	check(dates_tranches == dates_attendues and int(stopped.get("days", 0)) == jours and today() == dates_attendues.back() and today() == stopped.get("to"), "Exactement les jours déjà lancés sont gardés après « Arrêter » : " + str(dates_tranches))
	check(stopped.get("stop", {}).get("kind") == "arret", "Motif : arrêt demandé par le joueur · " + JSON.stringify(stopped.get("stop", {})))
	check(not str(app.model.get("meta", {}).get("dataDir", "")).is_empty(), "Profil de carrière présent")

func verifier_arret_et_reprise() -> void:
	# Les 14, 15 et 16 juillet précèdent la reprise du club. Chaque tranche ne fait qu'avancer la date.
	await verifier_clic_arret(false)
	app.continue_progress.close_button.pressed.emit()
	await verifier_clic_arret(true)
	var saved := today()
	# Info-bulle de « Continuer », consultée sans écrire dans la carrière après « Arrêter ».
	app._navigate("Bureau")
	await settle()
	var tip := button("ImmersiveContinue").tooltip_text if button("ImmersiveContinue") != null else ""
	var plan: Variant = app.model.get("meta", {}).get("continuePlan")
	check(tip.begins_with("Jour suivant") and not tip.contains("Continuer jusqu"), "Info-bulle de « Continuer » : " + tip)
	check(not tip.contains("Prochain arrêt") and not tip.contains("prévu"), "Info-bulle : aucun prochain arrêt annoncé (" + JSON.stringify(plan) + ")")
	await verifier_reprise(saved)

func verifier_arret_apres_avances() -> void:
	app._navigate("Bureau")
	await settle()
	var before := today()
	var action := button("ImmersiveContinue")
	var action_disponible := action != null and action.is_visible_in_tree() and not action.disabled
	check(action_disponible, "« Continuer » disponible après les deux avances d'un jour")
	var dates_tranches: Array[String] = []
	var on_progress := func(progression: Dictionary): dates_tranches.append(str(progression.get("today", "")))
	app.bridge.progressed.connect(on_progress)
	app.tranche_courte = true
	if action_disponible:
		action.pressed.emit()
		# À la réponse partielle, le jeu transmettra la demande d'arrêt au moteur.
		cliquer_arreter()
	var termine := await wait_idle()
	app.tranche_courte = false
	app.bridge.progressed.disconnect(on_progress)
	check(termine and app.bridge.last_response_ok, "Réponse du moteur au nouvel arrêt : " + app.last_error)
	var saved := today()
	var stopped: Dictionary = app.model.get("meta", {}).get("advanceUntilEvent", {})
	var stop: Dictionary = stopped.get("stop", {})
	check(saved > before and stopped.get("from") == before and stopped.get("to") == saved, "Les jours écoulés sont conservés au nouvel arrêt")
	check(stop.get("kind") == "arret" and not str(stop.get("label", "")).is_empty(), "Motif du nouvel arrêt demandé par le joueur : " + JSON.stringify(stop))
	check(dates_tranches.size() == 1 and dates_tranches.front() == saved and int(stopped.get("days", 0)) == 1 and saved == _shift(before, 1), "Le nouvel arrêt conserve le seul jour de la première tranche : " + str(dates_tranches))
	check(not str(app.model.get("meta", {}).get("dataDir", "")).is_empty(), "Profil de carrière présent après le nouvel arrêt")
	# Aucun autre ordre moteur entre l'arrêt et la relance, pour contrôler la sauvegarde de cette avance.
	await verifier_reprise(saved)

func verifier_reprise(saved: String) -> void:
	# Simuler l'arrêt inopiné du moteur et reprendre la dernière sauvegarde par le bouton principal.
	var pid: int = app.bridge.child_pid
	check(pid > 0 and OS.kill(pid) == OK, "Le moteur réel est arrêté pour vérifier la réouverture")
	var kill_limit := Time.get_ticks_msec() + 20000
	while (app.bridge.child_pid > 0 or not app.connection_error) and Time.get_ticks_msec() < kill_limit: await process_frame
	await settle(4)
	check(app.connection_error and app.bridge.child_pid <= 0, "Moteur arrêté détecté")
	check(app.primary_text() == "CONTINUER" and app.continue_block() == "Moteur arrêté", "Bouton principal : libellé fixe, état « moteur arrêté » (" + app.primary_text() + " / " + app.continue_block() + ")")
	app._clear_dialogs()
	app.primary_action()
	var termine := await wait_idle()
	check(termine and not app.connection_error and app.bridge.child_pid > 0 and app.bridge.last_response_ok and app.bridge.last_timing.get("command") == "snapshot", "Moteur relancé par le bouton principal et carrière chargée")
	check(today() == saved, "Carrière reprise à la date sauvegardée par « Arrêter » (" + saved + " → " + today() + ")")
	check(app.continue_block() != "Moteur arrêté", "L’état « moteur arrêté » disparaît une fois le moteur relancé")

func mesure() -> void:
	# Du 13/07 au jour du premier match : rendez-vous réglés par la même aide aux deux passages.
	# CD_CONTINUER_MESURE=avant : même parcours en « Jour suivant » (un clic par jour).
	var avant := OS.get_environment("CD_CONTINUER_MESURE") == "avant"
	var t0 := Time.get_ticks_msec()
	var clics := 0
	for i in 150:
		await Flow.settle_club_meetings(app, self, check)
		var cadence: Dictionary = app.model.get("meta", {}).get("calendarCadence", {})
		if cadence.get("matchReady", false): break
		app._navigate("Bureau")
		await settle()
		if avant: await command("advance_day", {"fromDate": today()})
		else: await continuer()
		clics += 1
	print("CD_CONTINUER_MESURE ", "avant " if avant else "apres ", JSON.stringify({"ms": Time.get_ticks_msec() - t0, "clics": clics, "date": today()}))

func _shift(iso: String, days: int) -> String:
	var unix := Time.get_unix_time_from_datetime_string(iso + "T12:00:00") + days * 86400
	return Time.get_datetime_string_from_unix_time(unix).substr(0, 10)

func finish() -> void:
	if failures.is_empty(): print("Continuer Godot · %d contrôles réussis" % checks)
	else: printerr("Continuer Godot · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
