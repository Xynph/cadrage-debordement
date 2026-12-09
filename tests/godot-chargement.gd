extends SceneTree
## Panneau d’attente : aucun affichage pour une attente courte, panneau centré
## (≈ 40 % de la largeur) au passage de jour, décisions légères non bloquantes,
## réponses différentielles du moteur reconstruites à l’identique.
const Overlay = preload("res://ui/command_wait_overlay.gd")
const Flow = preload("helpers/contextual_flow.gd")
const Main = preload("res://main.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func overlay_cases() -> void:
	var host := Control.new()
	host.size = Vector2(1600, 900)
	root.add_child(host)
	var overlay: Control = Overlay.new()
	host.add_child(overlay)
	overlay.set_context({"kicker": "Passage au jour suivant", "date": "2026-09-07", "flip": true, "club": "TCX", "notes": [{"kind": "tip", "title": "Le conseil de Gabi", "text": "Conseil."}]})
	# Attente courte : rien ne s’affiche, jamais de flash (seuil unique du jeu : 500 ms).
	var delay: float = Main.COMMAND_WAIT_REVEAL_SECONDS
	check(is_equal_approx(delay, 0.5), "Seuil du panneau : 500 ms (%.2f s)" % delay)
	overlay.present("Passage au jour suivant…", true, delay)
	await wait(0.4)
	check(overlay.visible and not overlay.panel_visible(), "Délai : le panneau n’apparaît pas avant 500 ms (400 ms écoulées)")
	overlay.dismiss()
	await wait(0.3)
	check(not overlay.visible and not overlay.panel_visible(), "Réponse < 500 ms : aucun panneau, aucun voile")
	# Attente longue : panneau centré, ≈ 40 % de la largeur, voile léger.
	overlay.present("Passage au jour suivant…", true, delay)
	await wait(delay + 0.25)
	check(overlay.panel_visible(), "Attente > 500 ms : le panneau apparaît")
	var frame: Control = overlay.get_node("CommandWaitFrame")
	# Passage de jour : la semaine qui défile (option C, 08/12/2026), plus large que le panneau court.
	var affiche: Vector2 = frame.size * frame.scale
	var ratio: float = affiche.x / overlay.size.x
	check(overlay.week_mode() and ratio > 0.55 and ratio < 0.85, "Passage de jour : la semaine sur l’écran (%.2f de la largeur)" % ratio)
	check(absf(frame.position.x + affiche.x * 0.5 - overlay.size.x * 0.5) < 2.0 and absf(frame.position.y + affiche.y * 0.5 - overlay.size.y * 0.5) < 2.0, "Panneau centré sur l’écran en cours")
	var jours: Array = overlay.find_children("CommandWaitDay_*", "PanelContainer", true, false)
	check(jours.size() == 7 and str(jours[0].get_meta("iso")) == "2026-09-07" and bool(jours[0].get_meta("courant")), "Semaine : 7 jours, le jour en cours éclairé (%d)" % jours.size())
	check(overlay.SCRIM.a < 0.5, "L’écran derrière n’est que légèrement assombri")
	check(str(overlay.get_node("CommandWaitFrame/CommandWaitStatus").text) == "Passage au jour suivant…", "Message lisible et annoncé")
	overlay.dismiss()
	check(overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Fondu de sortie sans retenir les clics")
	await wait(0.3)
	check(not overlay.visible, "Panneau retiré après le fondu")
	# Mouvements réduits : image fixe.
	overlay.present("Sauvegarde…", false, 0.0)
	await wait(0.2)
	check(overlay.panel_visible() and overlay._elapsed == 0.0, "Mouvements réduits : aucune animation")
	check(not overlay._grille.barre.is_processing(), "Mouvements réduits : barre du jour immobile")
	# Hors passage de jour : le panneau court reste à ≈ 40 % de la largeur.
	overlay.set_context({"kicker": "Sauvegarde"})
	await wait(0.1)
	var court: float = frame.size.x * frame.scale.x / overlay.size.x
	check(not overlay.week_mode() and court > 0.36 and court < 0.44, "Panneau court ≈ 40 %% de la largeur (%.2f)" % court)
	overlay.dismiss()
	await wait(0.2)
	# Dates : calendrier qui tourne au lendemain, changement de mois.
	check(Overlay._shift_date("2026-09-30", 1) == "2026-10-01" and Overlay._date_parts("2026-10-01").month == "OCT.", "Lendemain et mois du calendrier")
	check(Overlay._date_parts("2026-09-07").weekday == "LUNDI", "Jour de la semaine exact")
	check(Overlay._date_parts("n/a").is_empty(), "Date absente : calendrier neutre")
	host.queue_free()

func command(id: String, payload: Dictionary = {}) -> Dictionary:
	var started := Time.get_ticks_msec()
	var seen_panel := false
	var seen_blocking := false
	check(app._command(id, payload), "Commande acceptée · " + id)
	var until := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < until:
		if app.command_wait_overlay.panel_visible() and not seen_panel:
			var shown_at := Time.get_ticks_msec() - started
			print("CHARGEMENT ", id, " : panneau affiché à ", shown_at, " ms")
			check(shown_at >= 495, "Aucun panneau avant 500 ms d’attente · %s (%d ms)" % [id, shown_at])
		seen_panel = seen_panel or app.command_wait_overlay.panel_visible()
		seen_blocking = seen_blocking or app.command_wait_overlay.visible
		check(not is_instance_valid(app.status) or not str(app.status.text).contains("Traitement de votre décision"), "Plus de texte « Traitement de votre décision »")
		await process_frame
	app.timer.stop()
	var elapsed := Time.get_ticks_msec() - started
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	for frame in 4: await process_frame
	return {"elapsed": elapsed, "panel": seen_panel, "blocking": seen_blocking}

func run() -> void:
	root.size = Vector2i(1600, 900)
	await overlay_cases()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "common", "club": 0})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Préparation")
	# Décision légère : ni panneau ni voile, quelle que soit la durée.
	var tactics: Dictionary = app.model.tactics
	var light := await command("set_tactics", {"attack": tactics.attacks[1].id, "defense": tactics.defense})
	check(not light.panel and not light.blocking, "Décision légère : aucun panneau ni blocage (%d ms)" % light.elapsed)
	# Deux décisions rapprochées : la seconde attend son tour au lieu d’être refusée.
	var dialogs_before := app.find_children("*", "AcceptDialog", true, false).size()
	check(app._command("set_tactics", {"attack": tactics.attacks[2].id, "defense": tactics.defense}), "Première décision envoyée")
	check(app._command("auto_lineup"), "Seconde décision mise en file, pas refusée")
	until = Time.get_ticks_msec() + 60000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(app.bridge.last_response_ok and app.model.tactics.attack == tactics.attacks[2].id, "Les deux décisions sont appliquées dans l’ordre")
	check(app.find_children("*", "AcceptDialog", true, false).size() == dialogs_before, "Aucune fenêtre de refus")
	# Réponses différentielles : le modèle reconstruit est identique à une réponse complète.
	var reconstructed := JSON.stringify(app.model)
	app.bridge._base_revision = -999
	await command("snapshot")
	check(JSON.stringify(app.model) == reconstructed, "Modèle différentiel identique au modèle complet")
	# Passage de jour : le panneau apparaît si l’attente dépasse le délai.
	var cadence: Dictionary = app.model.meta.get("calendarCadence", {})
	check(cadence.get("canAdvance", false), "Journée réelle disponible")
	var day := await command("advance_day", {"fromDate": app.model.meta.calendarToday})
	if day.elapsed < 480: check(not day.panel, "Passage de jour < 500 ms (%d ms) : aucun panneau" % day.elapsed)
	check(day.blocking, "Passage de jour : l’écran est protégé pendant le traitement")
	# Attente longue simulée (le vrai passage de jour dure souvent ≈ 0,45 s) : même
	# chemin que le jeu, sans réponse du moteur avant 0,75 s.
	app._present_command_wait("advance_day")
	await wait(0.4)
	check(app.command_wait_overlay.visible and not app.command_wait_overlay.panel_visible(), "Attente longue : rien d’affiché à 400 ms")
	await wait(0.35)
	check(app.command_wait_overlay.panel_visible(), "Attente longue (> 500 ms) : panneau du passage de jour affiché")
	app.command_wait_overlay.dismiss()
	await wait(0.3)
	check(not app.command_wait_overlay.visible, "Attente longue : panneau retiré à la réponse")
	print("CHARGEMENT durées : décision légère %d ms (panneau %s), passage de jour %d ms (panneau %s)" % [light.elapsed, light.panel, day.elapsed, day.panel])
	print("CHARGEMENT : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
