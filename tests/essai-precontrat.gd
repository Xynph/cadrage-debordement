extends SceneTree
const Scene = preload("res://ui/immersive08/signature_joueur.gd")
var app: Control
func _initialize() -> void:
	create_timer(500.0).timeout.connect(func(): quit(2))
	call_deferred("run")
func attendre() -> void:
	var fin := Time.get_ticks_msec() + 180000
	while (app.waiting or not app.queued_action.is_empty() or app.model.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	for i in 10: await process_frame
func run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await attendre()
	app.timer.stop()
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	Scene.forcer = true
	var id := OS.get_environment("PRE_ID")
	app._navigate("Recrutement")
	await attendre()
	load("res://ui/interclub_market_view.gd").open(app)
	load("res://ui/immersive08/marche_entre_clubs.gd").ouvrir_precontrat(app, id)
	app._render(false)
	await attendre()
	var cran := app.find_child("PreContractCran_0", true, false) as Button
	print("PRE cran ", cran != null, " ", cran != null and not cran.disabled)
	if cran == null or cran.disabled:
		print("PRE FAIL cran"); quit(1); return
	cran.pressed.emit()
	await attendre()
	print("PRE réponse ", app.last_command, " ", app.bridge.last_response_ok, " ", app.last_error, " ", app.model.meta.calendarToday)
	var s := Scene.a_l_ecran(app)
	if s == null:
		print("PRE sans scène, hors seuil : ouverte à la main avec la vraie réponse")
		var avant: Dictionary = app.model.duplicate(true)
		avant.mutations.preContracts.arrivals = []
		var signe := Scene.situation(app, "precontract_offer", avant)
		print("PRE rang ", Scene.rang_salaire(app.model, id, float(signe.get("salaire", 0))))
		s = Scene.ouvrir(app, signe, 0)
	s.set_process(false)
	var mots := ""
	for l: Label in s.find_children("*", "Label", true, false): mots += l.text + " | "
	print("PRE textes ", mots)
	s._peindre(4.55)
	for i in 6: await process_frame
	root.get_texture().get_image().save_jpg(OS.get_environment("CD_SIGNATURE_CAPTURES").path_join("precontrat-vrai-720.jpg"), .92)
	print("PRE OK" if "Pré-contrat" in mots and mots.count("1er juillet 2027") + mots.count("1ER JUILLET 2027") >= 2 else "PRE FAIL textes")
	quit(0)
