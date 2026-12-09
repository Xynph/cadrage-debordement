extends SceneTree
## Aucune infobulle ni carte au survol, aucun réglage de son (profil préparé par tests/godot-silence.cjs).
var app: Control
var echecs: Array[String] = []
var controles := 0
var survols := {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	await poser(10)

func souris(point: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = point
	e.global_position = point
	root.push_input(e, true)
	await process_frame

## Infobulle système affichée : une fenêtre PopupPanel (nœud interne compris).
func infobulle(noeud: Node) -> bool:
	if noeud is PopupPanel and (noeud as PopupPanel).visible and (noeud as PopupPanel).theme_type_variation == &"TooltipPanel": return true
	for enfant in noeud.get_children(true):
		if infobulle(enfant): return true
	return false

func carte_maison() -> bool:
	return not root.find_children("BulleSurvol", "Control", true, false).is_empty() or app.get_node_or_null("MiniFicheJoueur") != null or app.get_node_or_null("CarteJoueurSurvol") != null

func survoler(controle: Control) -> void:
	await souris(Vector2(1, 1))
	var t := controle.get_global_transform_with_canvas()
	var centre: Vector2 = t * (controle.size / 2.0)
	await souris(centre - Vector2(1, 1))
	await souris(centre)
	await create_timer(1.1).timeout

## Contrôles qui, avant, ouvraient quelque chose au survol : texte d'infobulle ou carte maison, hors (i).
func cibles() -> Array:
	var sortie: Array = []
	var bulles := 0
	var textes := 0
	# Le contenu de l'écran d'abord (les lignes, les tuiles), puis la coque (menu, en-tête).
	var coque := 0
	for noeud: Node in app.root_content.find_children("*", "Control", true, false) + app.find_children("*", "Control", true, false):
		var c := noeud as Control
		if c in sortie: continue
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE or c.size.x < 6 or c.size.y < 6 or c.has_meta("carte_info"): continue
		if not Rect2(Vector2.ZERO, Vector2(root.size)).has_point(c.get_global_rect().get_center()): continue
		var dedans: bool = app.root_content.is_ancestor_of(c)
		if c.has_meta("bulle_survol") and bulles < 2:
			bulles += 1
			sortie.append(c)
		elif not c.tooltip_text.is_empty() and ((dedans and textes < 4) or (not dedans and coque < 2)):
			if dedans: textes += 1
			else: coque += 1
			sortie.append(c)
	return sortie

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	verifier(bool(ProjectSettings.get_setting("audio/rl27/son_coupe", false)), "son coupé dans le projet")
	var gabi: Script = load("res://guide/guide_speech.gd")
	verifier(gabi.has_method("voix_systeme_permise") and not gabi.voix_systeme_permise(), "la voix du système (Gabi) reste muette au démarrage")
	var carte_du_i := false
	for route: String in ["Bureau", "Effectif", "Sélections", "Recrutement", "Compétitions", "Club", "Réglages"]:
		app._navigate(route); await poser(10); await attendre_moteur()
		var essais := cibles()
		survols[route] = essais.size()
		for c: Variant in essais:
			if not is_instance_valid(c): continue
			var qui := "%s « %s »" % [c.name, str(c.tooltip_text).left(40)]
			await survoler(c)
			verifier(not infobulle(root), route + " : aucune infobulle sur " + qui)
			verifier(not carte_maison(), route + " : aucune carte au survol de " + qui)
		if not carte_du_i:
			for i: Node in app.find_children("CarteJoueurInfo_*", "Control", true, false):
				var info := i as Control
				if not info.is_visible_in_tree() or not Rect2(Vector2.ZERO, Vector2(root.size)).has_point(info.get_global_rect().get_center()): continue
				await survoler(info)
				verifier(app.get_node_or_null("CarteJoueurSurvol") != null, route + " : la carte du (i) s'ouvre toujours")
				carte_du_i = true
				await souris(Vector2(1, 1))
				await poser(3)
				break
	verifier(carte_du_i, "un (i) de joueur a été survolé")
	verifier(survols.values().reduce(func(a, b): return a + b, 0) >= 12, "assez de survols : " + str(survols))
	# Réglages : plus rien de sonore à l'écran.
	var page := app.root_content.find_child("PreferencesPage", true, false) as Control
	verifier(page != null, "écran Réglages ouvert")
	for nom: String in ["PreferencesVolume", "PreferencesStadiumVolume", "PreferencesInterfaceVolume", "PreferencesMatchSounds", "PreferencesSoundInfo"]:
		var c := app.root_content.find_child(nom, true, false) as Control
		verifier(c == null or not c.is_visible_in_tree(), "Réglages : " + nom + " absent de l'écran")
	if page != null:
		for l: Node in page.find_children("*", "Label", true, false):
			if (l as Label).is_visible_in_tree(): verifier(not (l as Label).text.to_upper() in ["SON", "SONS DE MATCH", "MUET"], "Réglages : plus de rubrique " + (l as Label).text)
	print("SILENCE ", JSON.stringify({"checks": controles, "failures": echecs, "survols": survols}))
	app.queue_free()
	await poser(5)
	quit(0 if echecs.is_empty() else 1)
