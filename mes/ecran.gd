extends SceneTree
## Mesure clic → écran posé dans le vrai jeu. CD_MES_IMPORT=<export.json>, CD_MES_CLICS, CD_MES_SORTIE.
const Flow = preload("../tests/helpers/contextual_flow.gd")
var app: Control
var failures := 0
var recu_fin := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; print("FAIL: ", message)
func fini(_m: Dictionary) -> void: recu_fin = Time.get_ticks_usec()
func attendre() -> bool:
	var fin := Time.get_ticks_msec() + 300000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	for i in 4: await process_frame
	return app.bridge.last_response_ok
func commande(id: String, p: Dictionary = {}) -> bool:
	if not app._command(id, p): print("REFUS ", id); return false
	return await attendre()
func dormir(ms: int) -> void:
	var fin := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < fin: await process_frame
func compter(n: Node) -> int:
	var k := 1
	for e: Node in n.get_children(): k += compter(e)
	return k
func passer() -> void:
	var s: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if s is Dictionary: await commande("match_talk_continue", {"key": s.key, "phase": s.phase, "skip": true})
func regler() -> void:
	for i in 3:
		await Flow.settle_club_meetings(app, self, check)
		await Flow.settle_mandatory_actions(app, self, check)
func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	while app.model.is_empty(): await process_frame
	app.timer.stop(); app.bridge.model_changed.connect(fini)
	if OS.get_environment("CD_MES_IMPORT").is_empty() or OS.get_environment("CD_MES_IMPORT") == "neuf": await commande("new_career", {"mode": "world-champ", "club": 29, "feuille": "staff", "start": "premiers-clubs", "varyCurrent": true, "detailedLeagues": ["elite", "accession", "nationale"]})
	else:
		app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_MES_IMPORT")), "confirmed": true}); await attendre(); print("import ", app.bridge.last_response_ok, " ", app.last_error)
	var lignes: Array = []
	var n := 0
	var tours := 0
	while n < OS.get_environment("CD_MES_CLICS").to_int() and tours < 120:
		tours += 1
		await regler(); await dormir(2500)
		var meta: Dictionary = app.model.meta
		if meta.get("phase") == "ended" and meta.get("canAdvanceSeason", false):
			lignes.append(await mesurer("saison suivante", "next_season", {"confirmed": true})); n += 1; continue
		var cad: Dictionary = meta.get("calendarCadence", {})
		if cad.get("matchReady", false):
			if Flow.friendly_day(app.model): await commande("advance_day", {"fromDate": meta.calendarToday}); continue
			if not app.model.selection.get("valid", false): await commande("auto_lineup")
			if not app.model.selection.get("valid", false): await commande("promote_cover", {"confirmed": true})
			if not await commande("begin_match"): await regler(); await commande("auto_lineup"); await commande("begin_match")
			await passer(); await commande("delegate"); await passer()
			if app.model.get("live") is Dictionary: await commande("finish_round"); await passer()
			continue
		var l := await mesurer("continuer", "advance_until_event", {"fromDate": str(meta.calendarToday)})
		lignes.append(l); n += 1
		if not l.ok: await commande("advance_day", {"fromDate": str(app.model.meta.calendarToday)})
	var f := FileAccess.open(OS.get_environment("CD_MES_SORTIE"), FileAccess.WRITE); f.store_string(JSON.stringify(lignes)); f.close()
	app.bridge.stop(); while app.bridge.child_pid > 0: await process_frame
	quit(0)
func mesurer(type: String, c: String, p: Dictionary) -> Dictionary:
	if is_instance_valid(app.continue_progress): app.continue_progress.dismiss()
	var de := str(app.model.meta.calendarToday); var route := str(app.route)
	var t0 := Time.get_ticks_usec()
	if not app._command(c, p): print("refus ", c); return {"type": type, "ok": false}
	var clic := (Time.get_ticks_usec() - t0) / 1000.0
	await process_frame; await process_frame
	var premiere := (Time.get_ticks_usec() - t0) / 1000.0
	while app.waiting: await process_frame
	var recu := recu_fin
	var t: Dictionary = app.bridge.last_timing.duplicate()
	var reception := (recu - int(t.recu_us)) / 1000.0 - float(t.get("file_ms", 0)) - float(t.get("composition_ms", 0))
	await process_frame; await process_frame
	var affiche := (Time.get_ticks_usec() - t0) / 1000.0
	var complet := affiche; var avant := -1; var egal := 0
	while egal < 12:
		await process_frame
		var k := compter(app)
		if k != avant: complet = (Time.get_ticks_usec() - t0) / 1000.0; egal = 0
		else: egal += 1
		avant = k
	app.timer.stop()
	var a: Variant = app.model.meta.get("advanceUntilEvent")
	var l := {"type": type, "ok": app.bridge.last_response_ok, "de": de, "au": str(app.model.meta.calendarToday), "jours": a.days if a is Dictionary else -1, "arret": str(a.stop.kind) if a is Dictionary and a.get("stop") is Dictionary else "", "depart": route, "ecran": str(app.route), "clic": snappedf(clic, .1), "premiere": snappedf(premiere, .1), "total": snappedf(affiche, .1), "complet": snappedf(complet, .1), "moteurDerniereTranche": t.get("moteur_ms"), "analyse": t.get("analyse_ms"), "composition": t.get("composition_ms"), "file": t.get("file_ms"), "reception": snappedf(reception, .1), "octets": t.get("octets"), "noeuds": avant}
	print("MES ", JSON.stringify(l))
	return l
