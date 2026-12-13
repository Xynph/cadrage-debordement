extends SceneTree
## Après-match produit par le worker réel, importé dans une carrière Monde vierge.
const Flow = preload("helpers/contextual_flow.gd")
const Apres = preload("res://ui/contextual/apres_match.gd")
var app: Control
var echecs := 0

func _initialize() -> void: call_deferred("jouer")

func check(ok: bool, message: String) -> void:
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func attendre(predicat: Callable, secondes: int = 120) -> bool:
	var fin := Time.get_ticks_msec() + secondes * 1000
	while not predicat.call() and Time.get_ticks_msec() < fin: await process_frame
	return bool(predicat.call())

func apres() -> Control:
	var directeur: Node = app.contextual_director
	if not directeur.active() or directeur.kind != "live": return null
	var vue: Variant = directeur.view.get("apres_match")
	return vue if vue is Control and is_instance_valid(vue) and vue.is_visible_in_tree() else null

func appuyer(parent: Node, nom: String) -> bool:
	var bouton := parent.find_child(nom, true, false) as BaseButton
	var disponible := bouton != null and not bouton.disabled and bouton.is_visible_in_tree()
	check(disponible, "Bouton accessible · " + nom)
	if disponible:
		check(root.get_visible_rect().encloses(bouton.get_global_rect()), "Action dans l’écran · " + nom)
		bouton.pressed.emit()
	return disponible

func inscrits() -> Array:
	var seances: Array = app.model.get("calendarPlanning", {}).get("sessions", [])
	return seances.filter(func(s: Dictionary): return s.get("label") == "Atelier touche")

func photos(etape: String) -> void:
	var dossier := OS.get_environment("CD_TOUCHE_PREUVES")
	if dossier.is_empty(): return
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	for taille: Vector2i in [Vector2i(1280,720), Vector2i(1920,1080), Vector2i(2560,1440)]:
		for _essai in 5:
			root.mode = Window.MODE_WINDOWED
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			root.size = taille
			DisplayServer.window_set_size(taille)
			await create_timer(0.35).timeout
			await RenderingServer.frame_post_draw
			if Vector2i(root.get_texture().get_size()) == taille: break
		var image := root.get_texture().get_image()
		check(image != null and image.get_size() == taille, "Dimensions de capture " + str(taille) + " · réel " + str(root.get_texture().get_size()))
		if image == null: continue
		var chemin := dossier.path_join("%s-%dp.png" % [etape, taille.y])
		check(image.save_png(chemin) == OK, "Capture " + chemin)
		print("TOUCHE CAPTURE ", chemin)

func ouvrir_apres_match() -> bool:
	var fin := Time.get_ticks_msec() + 180000
	while apres() == null and Time.get_ticks_msec() < fin:
		var causerie: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if not app.waiting and causerie is Dictionary:
			app._command("match_talk_continue", {"key":causerie.key,"phase":causerie.phase,"skip":true})
		await process_frame
	check(apres() != null, "Débrief affiché")
	return apres() != null

func verifier_epreuves() -> void:
	check(Apres.releve_touche({"lineouts":8,"lineoutsWon":5}).is_empty(), "Ancien relevé sans compteur strict")
	check(Apres.releve_touche({"lineoutThrows":3,"lineoutsWon":4}).is_empty(), "Donnée incohérente écartée")
	check(Apres.releve_touche({"lineoutThrows":0,"lineoutsWon":0}).get("lancers") == 0, "Zéro lancers mesuré")
	var ecran: Control = Apres.new()
	ecran.model = {
		"meta":{"mode":"world"},"club":{"id":8},"next":{"date":"2026-09-10"},
		"live":{"finished":true,"pair":[2,8],"stats":[{"lineoutThrows":10,"lineoutsWon":1},{"lineoutThrows":10,"lineoutsWon":10}]},
		"calendarPlanning":{
			"today":"2026-09-10", "fixtures":[{"id":"f2","date":"2026-09-19"}],
			"sessions":[{"id":"s2","fixtureId":"f2","date":"2026-09-16","kind":"team"}]
		}
	}
	var bilan: Dictionary = ecran.bilan_touche()
	check(bilan.actuel.gardes == 10 and not bilan.has("cible"), "Bon bilan à l’extérieur, même si les adversaires ont perdu leurs lancers")
	ecran.model.live.stats[1] = {"lineoutThrows":5,"lineoutsWon":3}
	check(ecran.bilan_touche().get("cible", {}).get("atelier_touche", {}).get("id") == "s2", "5 lancers documentés et 60 % : le créneau existant est proposé")
	ecran.model.live.stats[1] = {"lineoutThrows":2,"lineoutsWon":0}
	check(not ecran.bilan_touche().has("cible"), "Deux mauvais lancers ne déclenchent pas de conseil")
	ecran.model.live.stats[1] = {}
	check(ecran.bilan_touche().actuel.is_empty() and not ecran.bilan_touche().has("cible"), "Données absentes, aucun conseil")
	ecran.free()

func jouer() -> void:
	verifier_epreuves()
	var source := OS.get_environment("CD_TOUCHE_EXPORT")
	if not FileAccess.file_exists(source):
		check(false, "Export du vrai match requis")
		return finir()
	root.size = Vector2i(1920,1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if not OS.get_environment("CD_TOUCHE_PREUVES").is_empty():
		for signal_fenetre: Signal in [root.size_changed, root.focus_entered]:
			if signal_fenetre.is_connected(app._keep_filled_display): signal_fenetre.disconnect(app._keep_filled_display)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	if not await attendre(func(): return not app.model.is_empty() and not app.waiting): return finir(false)
	if not await Flow.command_wait(app,self,check,"import",{"text":FileAccess.get_file_as_string(source)}): return finir()
	if is_instance_valid(app.coach): app.coach.close()
	if OS.get_environment("CD_TOUCHE_DEPART_AVANT") == "1":
		if not await Flow.command_wait(app,self,check,"begin_match",{"delegated":true}): return finir()
		if not await Flow.command_wait(app,self,check,"delegate"): return finir()
	if not await ouvrir_apres_match(): return finir()
	var live: Dictionary = app._live()
	var cote: int = live.pair.find(app.model.club.id)
	var stats: Dictionary = live.stats[cote]
	var mesure := apres().find_child("ApresMatchToucheMesure",true,false) as Label
	var nombres := "%d/%d" % [int(stats.lineoutsWon),int(stats.lineoutThrows)]
	check(mesure != null and mesure.text.contains(nombres), "Le rapport lit les lancers du camp manager")
	check(int(stats.lineouts) > int(stats.lineoutThrows), "La vraie rencontre contient une touche arrêtée avant le lancer")
	check(live.stats[1-cote].lineoutThrows != stats.lineoutThrows, "Les deux camps ont des volumes différents")
	var chiffres: Array = live.get("direct", {}).get("statsRows", [])
	var touche: Array = chiffres.filter(func(r: Dictionary): return r.get("label") == "Touches conservées")
	check(touche.size() == 1 and str(touche[0].get("home" if cote == 0 else "away", "")).replace(" ", "") == nombres,
		"Le détail du débrief utilise les mêmes lancers")
	print("TOUCHE MATCH ", nombres, " phases ", stats.lineouts, " adversaire ", live.stats[1-cote].lineoutThrows)
	await photos("debrief")
	var finance: Dictionary = app.model.get("finance", {}).duplicate(true)
	var avant: Dictionary = app.model.get("calendarPlanning", {}).duplicate(true)
	if not appuyer(apres(),"ApresMatchAtelierTouche"): return finir()
	await process_frame
	check(app.route == "Préparation" and app.find_child("TrainingSessionWindow",true,false) != null, "Fiche du créneau ouverte sur l’Entraînement (écran %s)" % app.route)
	check(app.model.calendarPlanning == avant and app.model.finance == finance and not app._live().is_empty(), "Navigation pure, match toujours à valider")
	check(app.find_child("TrainingSessionPickTouche",true,false) == null, "Le résultat verrouille le choix")
	var apercu := app.find_child("TrainingSessionSheetTitle",true,false) as Label
	check(apercu != null and apercu.text == "APERÇU · ATELIER TOUCHE", "La fiche présente l’atelier proposé")
	check(app.find_child("TrainingSessionInPlace",true,false) != null, "La séance actuelle reste repérée En place")
	if echecs > 0: return finir()
	await photos("atelier-consultation")
	if not appuyer(app,"TrainingSessionWindowFermer"): return finir()
	if not await attendre(func(): return app.find_child("TrainingSessionWindow",true,false) == null, 10): return finir(false)
	check(inscrits().is_empty(), "Fermer sans choisir ne planifie aucun atelier")
	check(app.contextual_director.en_consultation(), "La fermeture laisse le résultat à valider")
	app.primary_action()
	if not await ouvrir_apres_match(): return finir()
	for _i in 8: await process_frame
	if not appuyer(apres(),"ApresMatchAtelierTouche"): return finir()
	if not await attendre(func(): return app.find_child("TrainingSessionValiderPourTouche",true,false) != null, 10):
		print("TOUCHE VALIDATION ABSENTE · route ", app.route, " · attente ", app.waiting, " · commande ", app.last_command, " · état ", app.management_ui.get("immersive_training", {}))
		return finir(false)
	if not appuyer(app,"TrainingSessionValiderPourTouche"): return finir()
	if not await attendre(func(): return not app.waiting and app._live().is_empty() and app.find_child("TrainingSessionPickTouche",true,false) != null, 30):
		print("TOUCHE APRÈS VALIDATION · route ", app.route, " · commande ", app.last_command, " · erreur ", app.last_error, " · direct ", not app._live().is_empty(), " · scène ", app.contextual_director.kind)
		return finir(false)
	check(inscrits().is_empty(), "Valider le résultat garde le choix de séance en attente")
	await photos("atelier-a-choisir")
	if not appuyer(app,"TrainingSessionPickTouche"): return finir()
	if not await attendre(func(): return not app.waiting and inscrits().size() == 1): return finir(false)
	var atelier: Dictionary = inscrits()[0]
	var date := str(atelier.get("date",""))
	check(atelier.get("forwards") == "Touche" and date.length() == 10, "L’atelier des avants est enregistré une seule fois à une date")
	if not await Flow.command_wait(app,self,check,"export"): return finir()
	var export: String = app.model.get("meta", {}).get("exportText","")
	if not await Flow.command_wait(app,self,check,"import",{"text":export}): return finir()
	check(inscrits().size() == 1 and inscrits()[0].get("date") == date, "Reprise du créneau à la même date, sans doublon")
	if not await Flow.prepare_match_day(app,self,check): return finir()
	if not await Flow.command_wait(app,self,check,"auto_lineup"): return finir()
	if not await Flow.command_wait(app,self,check,"begin_match",{"delegated":true}): return finir()
	if not await Flow.command_wait(app,self,check,"delegate"): return finir()
	if not await ouvrir_apres_match(): return finir()
	var suivi: Dictionary = apres().bilan_touche()
	check(suivi.get("atelier") == date and suivi.get("matchs") == 1 and suivi.get("mesures") == 1, "Le match suivant reprend l’atelier daté et couvre un match")
	check(suivi.get("lancers") == suivi.actuel.get("lancers") and not suivi.has("cible") and inscrits().size() == 1, "Même ratio sans doublon de match ou d’atelier")
	await photos("debrief-suivant")
	finir()

func finir(ok: bool = true) -> void:
	check(ok, "Réponse ou écran attendu dans le délai de la recette")
	if echecs == 0: print("TOUCHE OK")
	if is_instance_valid(app):
		app.closing = true
		app.bridge.stop()
	quit(0 if echecs == 0 else 1)
