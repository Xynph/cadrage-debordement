extends SceneTree
## Remplacement forcé : Espace valide le joueur visé au clavier (décision du 03/12) au lieu de reprendre
## le match en laissant le choix du staff ; sans option visée, Espace garde son effet (reprise).
## Sans moteur : écran intermédiaire du match, application factice, vraies touches.
const Between = preload("res://ui/contextual/match_between.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func espace() -> void:
	for appuye in [true, false]:
		var touche := InputEventKey.new()
		touche.keycode = KEY_SPACE
		touche.physical_keycode = KEY_SPACE
		touche.pressed = appuye
		root.push_input(touche)
		for i in 3: await process_frame

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	var script := GDScript.new()
	script.source_code = "extends Node\nvar envois: Array = []\nfunc _command(command: String, payload: Dictionary = {}, _route: String = \"\") -> bool:\n\tenvois.append([command, payload])\n\treturn true\n"
	script.reload()
	var app := Node.new()
	app.set_script(script)
	root.add_child(app)
	var script_vue := GDScript.new()
	script_vue.source_code = "extends Control\nvar app: Node\n"
	script_vue.reload()
	var vue := Control.new()
	vue.set_script(script_vue)
	vue.set("app", app)
	vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(vue)
	var ecran: Control = Between.new()
	ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vue.add_child(ecran)
	for i in 4: await process_frame
	var reprises: Array[int] = []
	ecran.reprise_demandee.connect(func(): reprises.append(1))
	var equipes := [{"id": 7, "name": "Meadowbridge Rovers", "abbr": "MBR", "color": "#2a5bd7"}, {"id": 102, "name": "Votre club", "abbr": "VOT", "color": "#d43e47"}]
	var live := {"teams": equipes, "events": [], "finished": false, "paused": true, "lineup": [], "incidentChoix": {"cle": "incident-m42-118"}}
	ecran.update_frame({}, live, {"camp": 1, "score": [3, 7], "borne": 0, "fil": []}, func(_c): pass)
	for i in 3: await process_frame
	ecran.montrer_arret({"cle": "incident-m42-118", "raison": "blessure", "rouge": false, "pourNous": false, "horloge": "34′",
		"texte": "VOT · Blessure.", "choix": {"type": "entrant", "options": [
			{"id": "p17", "nom": "Jules Dupont", "poste": "talonneur", "energie": 82, "actuel": true},
			{"id": "p18", "nom": "Bastien Rey", "poste": "Pilier gauche", "energie": 91, "actuel": false}]}})
	for i in 4: await process_frame
	var boutons: Array = ecran.arret_options.get_children()
	check(boutons.size() == 2, "deux joueurs proposés (%d)" % boutons.size())
	if boutons.size() == 2:
		(boutons[1] as Button).grab_focus()
		await process_frame
		await espace()
		var envois: Array = app.get("envois")
		check(envois.size() == 1 and envois[0][1].get("id") == "p18", "Espace valide le joueur visé (%s)" % [envois])
		check(reprises.is_empty(), "le match ne reprend pas sur ce même appui (%d)" % reprises.size())
		await espace()
		check((app.get("envois") as Array).size() == 1, "un seul choix envoyé")
		check(reprises.size() == 1, "l’appui suivant reprend le match (%d)" % reprises.size())
		# Aucune option visée : Espace garde son effet.
		ecran.montrer_arret({"cle": "incident-m42-150", "raison": "blessure", "horloge": "40′", "texte": "VOT · Blessure.",
			"choix": {"type": "entrant", "options": [
				{"id": "p19", "nom": "Noa Ferrand", "poste": "Troisième ligne", "energie": 76, "actuel": true},
				{"id": "p20", "nom": "Hugo Marchal", "poste": "talonneur", "energie": 70, "actuel": false}]}})
		for i in 4: await process_frame
		root.gui_release_focus()
		await process_frame
		reprises.clear()
		await espace()
		check((app.get("envois") as Array).size() == 1 and reprises.size() == 1, "sans option visée : reprise, choix laissé au staff (%d, %d)" % [(app.get("envois") as Array).size(), reprises.size()])
	print("INCIDENT_ESPACE_CHECKS %d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
