extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const Banc = preload("helpers/match-robustesse-banc.gd")
const Vestiaire = preload("helpers/match-robustesse-vestiaire.gd")
const Reprise = preload("helpers/match-robustesse-reprise.gd")
var app: Control
var echecs: Array[String] = []
var commandes_terrain: Array[String] = []

func _initialize() -> void:
	call_deferred("_tester")

func check(ok: bool, texte: String) -> void:
	if not ok:
		echecs.append(texte)
		printerr("ÉCHEC · ", texte)

func attendre(etat: Callable) -> bool:
	var limite := Time.get_ticks_msec() + 30000
	while not etat.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return etat.call()

func touche(code: Key) -> void:
	for pressee: bool in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = code
		evenement.pressed = pressee
		root.push_input(evenement)

func _menu(vue: Control) -> void:
	var terrain: Control = vue.regie.between
	terrain.reprise_demandee.connect(func(): commandes_terrain.append("reprendre"))
	terrain.pause_demandee.connect(func(): commandes_terrain.append("pause"))
	terrain.tiroir_demande.connect(func(nom: String): commandes_terrain.append(nom))
	terrain.montrer_droite("chiffres")
	touche(KEY_ESCAPE)
	var pause: bool = await attendre(func(): return not app.waiting and app.model.live.paused)
	check(pause and is_instance_valid(vue.menu) and vue.menu.visible, "Échap ouvre le menu et met le moteur en pause")
	if not pause or not is_instance_valid(vue.menu): return
	touche(KEY_T)
	check(not vue.equipe.visible and vue.menu.visible, "T laisse le menu au premier plan")
	touche(KEY_SPACE)
	check(not vue.menu.visible, "Espace ferme le menu de pause")
	check(await attendre(func(): return not app.waiting and not app.model.live.paused), "Le menu a repris le direct")
	vue.ouvrir_menu()
	check(await attendre(func(): return not app.waiting and app.model.live.paused), "Deuxième pause confirmée")
	vue.ouvrir_reglages()
	root.gui_release_focus()
	touche(KEY_SPACE)
	touche(KEY_T)
	check(vue.page.visible and not vue.equipe.visible and not app.waiting and app.model.live.paused, "Les réglages gardent le match en pause")
	check(commandes_terrain.is_empty(), "Aucun raccourci du menu ou des réglages ne parvient au terrain : " + str(commandes_terrain))
	vue.fermer_page()
	vue.fermer_menu(false)

## « Valider et reprendre » activé derrière la relecture : la reprise attend « Retour au direct », elle ne se perd pas.
func _reprise_derriere_relecture(vue: Control) -> void:
	vue._relancer()
	check(await attendre(func(): return not app.waiting and not app.model.live.paused), "Direct relancé avant la relecture")
	vue.ouvrir_equipe("consignes")
	check(await attendre(func(): return not app.waiting and app.model.live.paused), "Équipe met le direct en pause")
	vue.ouvrir_relecture(app.model.live.get("events", []), app.model.live.get("teams", []))
	check(vue.page.visible, "La relecture s’ouvre devant Équipe")
	vue.equipe.fermer()
	for image in 12: await process_frame
	check(app.model.live.paused and vue.page.visible, "La relecture garde le match en pause après « Valider et reprendre »")
	vue.fermer_page()
	check(await attendre(func(): return not app.waiting and not app.model.live.paused), "Fermer la relecture reprend le match validé")
	vue.ouvrir_menu()
	check(await attendre(func(): return not app.waiting and app.model.live.paused), "Pause rendue aux contrôles suivants")
	vue.fermer_menu(false)

func _tester() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	check(await attendre(func(): return not app.waiting and not app.model.is_empty()), "Moteur prêt")
	if not echecs.is_empty(): return _fin()
	if not await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 102, "start": "veille"}): return _fin()
	if not await Flow.prepare_match_day(app, self, check): return _fin()
	if not await Flow.command_wait(app, self, check, "auto_lineup"): return _fin()
	if not await Flow.command_wait(app, self, check, "begin_match"): return _fin()
	await Flow.skip_talk(app, self, "pre", check)
	var directeur: Node = app.contextual_director
	var disponible: bool = await attendre(func():
		return directeur.kind == "live" and is_instance_valid(directeur.view) and is_instance_valid(directeur.view.regie) and directeur.view.regie.etat == directeur.view.regie.INTER and directeur.view.regie.between.is_visible_in_tree() and not app.waiting)
	check(disponible, "Terrain 2D disponible")
	if not disponible: return _fin()
	await _menu(directeur.view)
	await _reprise_derriere_relecture(directeur.view)
	var modele: Dictionary = app.model
	await Banc.verifier(self, modele)
	await Vestiaire.verifier(self, modele)
	await Reprise.verifier(self, modele)
	_fin()

func _fin() -> void:
	app.closing = true
	app.bridge.stop()
	if echecs.is_empty(): print("Robustesse des écrans du match · PASS")
	quit(0 if echecs.is_empty() else 1)
