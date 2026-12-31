extends SceneTree
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL : " + message)

func settle() -> void:
	for i in 8: await process_frame

func wait_command() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting and app.bridge.last_response_ok, "Commande réelle acceptée")
	app.timer.stop()
	await settle()

func shot(label: String) -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		for i in 6: await process_frame
		app.model.squad = decor
		app._render()
		for i in 25: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("CD_SORTIE").path_join("%s-%d.png" % [label, taille.y]))

var decor: Array = []

func poser(m: int, slot: int, id: String) -> void:
	app._command("manager_plan_lineup", {"context":app.model.managerPlanning.context.duplicate(true), "fixtureId":app.model.managerPlanning.fixtures[m].id, "slot":slot, "playerId":id})
	await wait_command()

func composer(m: int, eviter: Array, sauter: Array) -> void:
	var pris: Array = []
	var ordre := range(23)
	for slot: int in ordre:
		if slot in sauter: continue
		var meilleur := ""
		var note := -1000.0
		for p: Dictionary in app.model.managerPlanning.players:
			if p.id in pris or not p.eligible.any(func(v): return int(v) == slot): continue
			var plein: Dictionary = app.model.squad.filter(func(q): return q.id == p.id)[0]
			var numero := slot + 1 if slot < 15 else int(plein.primaryPosition)
			var n := float(plein.positionRatings.get(str(numero), 0))
			if slot < 15 and int(plein.primaryPosition) != numero: n -= 12
			if p.id in eviter: n -= 40
			if n > note:
				note = n
				meilleur = p.id
		if meilleur.is_empty(): continue
		pris.append(meilleur)
		await poser(m, slot, meilleur)

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.bridge.command_failed.connect(func(message: String): printerr("REFUS MOTEUR : ", message))
	var deadline := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.model.is_empty(), "Vrai worker prêt")
	app.timer.stop()
	app._command("new_career", {"mode":"world-champ","club":0})
	await wait_command()
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Préparation")
	await settle()
	print("RENCONTRES ", app.model.managerPlanning.fixtures.map(func(f): return [f.date, f.home.name, f.away.name]))
	await composer(0, [], [])
	var un: Array = app.model.managerPlanning.fixtures[0].slots
	await composer(1, [un[1], un[4], un[6], un[8], un[12], un[13]], [2, 9, 18, 21])
	var deux: Array = app.model.managerPlanning.fixtures[1].slots
	await composer(2, [un[3], un[0]], [1, 5, 6, 8, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22])
	app._command("manager_plan_goal", {"context":app.model.managerPlanning.context.duplicate(true), "metric":"lineouts", "target":85})
	await wait_command()
	check(app.model.managerPlanning.fixtures[0].filled == 23, "XV 1 complet")
	# Décor : condition variée d'un milieu de saison (affichage seul).
	decor = app.model.squad.duplicate(true)
	for i in decor.size():
		var debuts := 0
		for f in app.model.managerPlanning.fixtures: if f.slots.slice(0, 15).has(decor[i].id): debuts += 1
		decor[i].condition = [97, 92, 83, 71][debuts] - (i * 7) % 6
	load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(app, "planning")
	var e: Dictionary = load("res://ui/immersive08/proto_preparer_suite.gd").etat(app)
	e.match = 1
	await shot("preparer-suite-trois-rencontres")
	e.slot = 9
	await shot("preparer-suite-place-choisie")
	e.slot = -1
	e.tab = 1
	await shot("preparer-suite-effectif-futur")
	e.tab = 2
	await shot("preparer-suite-objectif")
	app.bridge.stop()
	quit(1 if failures.size() else 0)
