extends "../tests/godot-courrier-arrivee.gd"
## Lettre du prédécesseur dans trois écritures, courte puis au plus long (branche de captures seulement).
const Lettre = preload("res://ui/immersive08/reception_arrivee_groupe.gd")
const ESSAIS := [["1-caveat", "Caveat.ttf", 42], ["2-kalam", "Kalam-Regular.ttf", 31], ["3-marck", "MarckScript-Regular.ttf", 37]]

func longue(x: Dictionary) -> Dictionary:
	var y := x.duplicate(true)
	y.arrivee.mot = "Tu trouveras tes marques tout seul. Voilà quand même de quoi gagner du temps, Łukasz, Žiga et les autres."
	y.arrivee.auteur = "Maximilien de La Rochefoucauld"
	var textes := ["Demande son avis à Christophe-Alexandre Vaea-Tuipulotu. Il ne te dira pas ce que tu veux entendre : « ça, c’est sûr »…",
		"Ne prends pas Saint-Germain-en-Laye Rugby Club à la légère. Chez nous, on n’a pas le droit de se rater le 28 août 2026.",
		"Ne laisse pas traîner la troisième ligne : c’est là qu’on souffre en fin de match, Șerban Ţurcanu le sait."]
	for i in mini(3, y.arrivee.conseils.size()): y.arrivee.conseils[i].texte = textes[i]
	return y

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 100, "start": "veille"}), "Carrière créée")
	await attendre()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	var bruts: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../../tests/fixtures/courriers-arrivee.json")))
	var x: Dictionary = (bruts.map(placer) as Array).filter(func(m: Dictionary): return m.type == "arrivee_predecesseur")[0]
	for v: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(v)
		for e: Array in ESSAIS:
			Lettre.POLICE = load("res://ui/immersive08/fonts/" + e[1])
			Lettre.MAIN = e[2]
			for cas: Array in [["courte", x], ["longue", longue(x)]]:
				await controler(cas[1], "%s %s %d" % [e[0], cas[0], v.y])
				await prendre("%s-%s" % [e[0], cas[0]])
	print("COURRIER_ARRIVEE %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## La publication des résultats ne garde que les PNG.
func prendre(nom: String) -> void:
	if is_instance_valid(app.coach): app.coach.visible = false
	await settle(20)
	await create_timer(1.5).timeout
	for passe in 2: RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(captures.path_join("lettre-%s-%d.png" % [nom, root.size.y]))
	print("CAPTURE ", nom, " ", root.size)
