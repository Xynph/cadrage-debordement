extends SceneTree
## Arrêt-décision (carton, blessure) sur l'écran 2D livré, match 3D coupé (aucun CD_MATCH_3D) : second passage de
## godot-match-arrets-ecran.cjs, vrai jeu, vrai moteur, carrière Monde, graine 3.
## Cas du joueur corrigé par #2142. Le fait tombe, le terrain 2D ne l'a pas encore montré : la régie arrête le moteur
## (marque `_pause_arret`) et laisse le terrain jouer jusqu'au fait, puis ouvre le panneau. Si l'écran redonne l'ancien
## modèle à la régie pendant que cette pause attend sa réponse, la marque ne doit pas être oubliée : sinon la pause est
## redemandée et refusée (« Une décision est déjà en cours », son d'erreur) et, moteur plus vif que le terrain, le match
## reste arrêté, terrain figé avant le fait, panneau jamais ouvert.
## Ici, à chaque pause de la régie en route pour un arrêt attendu :
##   - le temps du jeu est tenu (Engine.time_scale très bas) : le moteur répond toujours avant le terrain ;
##   - l'écran est resynchronisé comme le fait le jeu : `director.sync()` (rappel de la régie), puis réponse discrète
##     reçue (`recevoir_discret` de main_moteur.gd, chemin des consignes « Express ») ;
##   - attendu : marque gardée, aucun refus d'action, terrain 2D non figé, panneau ouvert, « Reprendre le match » relance.
## CD_ARRET_2D_GESTES=sync ou discret : un seul des deux (preuve séparée). CD_ARRET_2D_MINUTES : minute limite pour rencontrer l'arrêt (40).
const TENU := 0.02
const ALLURE := 4.0
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("ECHEC : ", message)

func settle(frames: int = 8) -> void:
	for i in frames: await process_frame

func wait_command(limit_ms: int = 60000) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle(3)

func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await wait_command()

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func live() -> Dictionary:
	return app.model.get("live", {}) if app.model.get("live") is Dictionary else {}

func etat_regie(regie: Node) -> String:
	return "min %s état %d attente %s cmd %s file %s pause %s arrêt %s attendu %s marque %s envoyée %s gel2d %s retard %s montré %s erreur « %s »" % [str(live().get("minute")), regie.etat,
		str(app.waiting), str(app.last_command), str(app.queued_action.get("command", "")), str(live().get("paused")), str(regie.arret.get("cle", "")), str(regie._arret_attendu.get("cle", "")),
		str(regie._pause_arret), str(regie._pause_envoyee), str(regie.between.terrain.gel), str(regie._image_en_retard()), str(regie.between.limite_montree(regie._live)), str(app.last_error)]

func run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = root.size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_MATCH_ARRETS_ARTIFACTS").path_join("monde.json"))})
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite and (surface() == null or surface().regie == null):
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		await settle(2)
	var view := surface()
	check(view != null and view.regie != null, "Le direct s'ouvre")
	if view == null or view.regie == null:
		finir()
		return
	var regie: Node = view.regie
	check(str(regie.niveau) == "aucun" and view.get("_viewport").disable_3d and regie.between.is_visible_in_tree(), "Écran 2D livré : match 3D coupé, terrain 2D à l'écran (niveau %s)" % str(regie.niveau))
	if live().get("paused", false): await command("pause", {"paused": false})

	var gestes: Array[String] = ["sync", "discret"]
	if OS.get_environment("CD_ARRET_2D_GESTES") in gestes: gestes = [OS.get_environment("CD_ARRET_2D_GESTES")]
	var fin := int(OS.get_environment("CD_ARRET_2D_MINUTES")) if OS.get_environment("CD_ARRET_2D_MINUTES").is_valid_int() else 40
	var etape := ""
	var depuis := 0
	var images := 0
	var cle := ""
	var tenues := 0
	var reprises := 0
	var directs := 0
	var minute_reprise := 0
	var refus: Array[String] = []
	var vu := ""
	var vu_depuis := Time.get_ticks_msec()
	var fil: Array[String] = []
	Engine.time_scale = ALLURE
	deadline = Time.get_ticks_msec() + 600000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		view = surface()
		var vie := live()
		if view == null or view.regie == null or vie.is_empty() or bool(vie.get("finished", false)) or bool(vie.get("atBreak", false)): break
		# Après la reprise, deux minutes de jeu de plus : le match est vraiment reparti.
		if etape == "" and (int(vie.get("minute", 0)) >= fin or (reprises > 0 and int(vie.get("minute", 0)) >= minute_reprise + 2)): break
		regie = view.regie
		# Blocage : plus rien ne change pendant 75 s réelles. Échec avec l'état de la régie et ses derniers changements.
		var maintenant := etape + " " + etat_regie(regie)
		if maintenant != vu:
			vu = maintenant
			vu_depuis = Time.get_ticks_msec()
			fil.append("%d ms %s" % [vu_depuis, maintenant])
			if fil.size() > 30: fil.pop_front()
		elif Time.get_ticks_msec() - vu_depuis > 75000:
			check(false, "Match figé : rien ne change depuis 75 s.\n" + "\n".join(fil))
			break
		var bouton := regie.between.find_child("MatchBetweenStopResume", true, false) as Button
		var utilisable: bool = bouton != null and bouton.is_visible_in_tree() and not bouton.disabled
		match etape:
			"":
				# Pause de la régie en route pour un arrêt-décision que le terrain 2D n'a pas encore montré.
				if app.waiting and str(app.last_command) == "pause" and regie.etat == regie.INTER and regie.arret.is_empty() and not regie._arret_attendu.is_empty() and not bool(vie.get("paused", false)):
					Engine.time_scale = TENU
					tenues += 1
					cle = str(regie._arret_attendu.get("cle", ""))
					print("ARRET_2D pause de la régie en route : ", etat_regie(regie))
					check(not cle.is_empty() and str(regie._pause_arret) == cle, "Arrêt %s : la régie a marqué sa pause (%s)" % [cle, str(regie._pause_arret)])
					check(regie._image_en_retard(), "Arrêt %s : le terrain 2D n'a pas encore montré le fait" % cle)
					app.set_meta("refus_acquitte", true)
					for geste: String in gestes:
						# L'écran redonne l'ancien modèle (moteur pas encore en pause) à la régie.
						if geste == "sync": view.director.sync()
						else: app.bridge.discret_recu.emit("")
						check(surface() == view and view.regie == regie, "Arrêt %s, %s : le même écran du match reste ouvert" % [cle, geste])
						check(str(regie._pause_arret) == cle and not regie._arret_attendu.is_empty() and app.waiting and str(app.last_command) == "pause",
							"Arrêt %s, écran resynchronisé (%s) pendant la pause de la régie : la marque de la pause est gardée. %s" % [cle, geste, etat_regie(regie)])
					etape = "reponse"
				elif not regie.arret.is_empty() and bool(vie.get("paused", false)) and not app.waiting and utilisable:
					# Arrêt ouvert sans attente du terrain (fait déjà montré) : repris comme le joueur.
					directs += 1
					print("ARRET_2D arrêt ouvert directement, repris : ", str(regie.arret.get("cle", "")))
					bouton.pressed.emit()
					await wait_command()
			"reponse":
				# Jusqu'à la réponse du moteur : aucune demande refusée (elle sonnerait et s'afficherait « ACTION NON EFFECTUÉE »).
				if not str(app.last_error).is_empty() and refus.size() < 3: refus.append(str(app.last_error))
				if not app.waiting:
					Engine.time_scale = ALLURE
					check(refus.is_empty() and bool(app.get_meta("refus_acquitte", false)), "Arrêt %s : aucune action refusée pendant la pause de la régie %s" % [cle, str(refus)])
					check(bool(vie.get("paused", false)), "Arrêt %s : le moteur est arrêté par la pause de la régie. %s" % [cle, etat_regie(regie)])
					etape = "terrain"
					images = 0
			"terrain":
				images += 1
				if images >= 3:
					# Panneau déjà ouvert : le terrain est arrivé au fait. Sinon il doit jouer encore, moteur arrêté.
					check(str(regie.arret.get("cle", "")) == cle or (not regie._arret_attendu.is_empty() and str(regie._pause_arret) == cle and not regie.between.terrain.gel and regie._image_en_retard()),
						"Arrêt %s, moteur arrêté avant le terrain : le terrain 2D joue jusqu'au fait (sinon le panneau ne s'ouvre jamais). %s" % [cle, etat_regie(regie)])
					etape = "panneau"
					depuis = Time.get_ticks_msec()
			"panneau":
				if str(regie.arret.get("cle", "")) == cle and bool(vie.get("paused", false)) and not app.waiting and utilisable:
					var titre := str(regie.between.arret_titre.text) if is_instance_valid(regie.between.arret_titre) else ""
					check(not titre.is_empty() and regie._arret_attendu.is_empty() and bool(app.get_meta("refus_acquitte", false)) and str(app.last_error).is_empty(),
						"Arrêt %s : le panneau s'ouvre quand le terrain arrive au fait, sans action refusée (« %s », erreur « %s »)" % [cle, titre, str(app.last_error)])
					print("ARRET_2D panneau ouvert : ", titre, " ; ", etat_regie(regie))
					bouton.pressed.emit()
					etape = "relance"
					depuis = Time.get_ticks_msec()
				elif Time.get_ticks_msec() - depuis > 60000:
					check(false, "Arrêt %s : panneau jamais ouvert, ou sans « Reprendre le match » utilisable. %s\n%s" % [cle, etat_regie(regie), "\n".join(fil)])
					break
			"relance":
				if not bool(vie.get("paused", false)) and regie.arret.is_empty() and not app.waiting:
					reprises += 1
					check(str(app.last_error).is_empty(), "Arrêt %s : « Reprendre le match » relance le match (erreur « %s »)" % [cle, str(app.last_error)])
					print("ARRET_2D match relancé après ", cle, ", minute ", vie.get("minute"))
					minute_reprise = int(vie.get("minute", 0))
					etape = ""
				elif Time.get_ticks_msec() - depuis > 30000:
					check(false, "Arrêt %s : « Reprendre le match » ne relance pas le match. %s" % [cle, etat_regie(regie)])
					break
	Engine.time_scale = 1.0
	check(tenues > 0, "Un arrêt-décision attendu par le terrain 2D est rencontré avant la %de minute (graine 3 : carton)" % fin)
	check(tenues > 0 and reprises == tenues, "Chaque arrêt tenu va jusqu'au panneau et à la reprise (%d sur %d ; étape « %s »)" % [reprises, tenues, etape])
	check(reprises > 0 and int(live().get("minute", 0)) >= minute_reprise + 2, "Après la reprise, le match avance (minute %s, repris à la %d′)" % [str(live().get("minute")), minute_reprise])
	print("ARRET_2D minute %s : %d pause(s) de la régie tenue(s), %d reprise(s), %d arrêt(s) direct(s), gestes %s" % [str(live().get("minute")), tenues, reprises, directs, str(gestes)])
	finir()

func finir() -> void:
	print("MATCH_ARRETS_ECRAN_2D %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
