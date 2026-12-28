extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
## Accueil sans carrière en cours : « Mes carrières » s'ouvre, la liste est demandée une seule fois et la page n'est
## pas reconstruite en boucle (réponse « list » sans modèle quand aucun club n'est en mémoire).
var app: Control
var checks := 0
var failures: Array[String] = []
var listes := 0

func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)
func settle() -> void:
	for frame in 8: await process_frame
func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
func on_slots(_slots: Dictionary) -> void:
	listes += 1
func finish() -> void:
	var output := OS.get_environment("CD_SLOTS_OUTPUT")
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks, "failures":failures, "listes":listes}))
	file.close()
	print("accueil carrières sans club : %d contrôles, %d échecs, %d réponses de liste" % [checks, failures.size(), listes])
	await app._close(0 if failures.is_empty() else 1)

## « Nouvelle carrière » puis « ← Accueil » : la carrière rangée reste à un clic (audit du 28/12).
func nouvelle_puis_accueil() -> void:
	app._command("new_career", {"club": 0, "mode": "world-champ", "start": "premiers-clubs"})
	await wait_engine()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app._navigate("Accueil")
	await settle()
	var fermeture := app.find_child("AccueilRetour", true, false) as Button
	if fermeture != null:
		fermeture.pressed.emit()
		await settle()
	var nouvelle := app.find_child("EntryNewCareer", true, false) as Button
	check(nouvelle != null, "Accueil avec carrière : « Nouvelle carrière »")
	if nouvelle == null: return
	nouvelle.pressed.emit()
	await wait_engine()
	var retour := app.find_child("CreationBackHome", true, false) as Button
	check(retour != null, "Création ouverte avec « ← Accueil »")
	if retour == null: return
	retour.pressed.emit()
	await settle()
	var reprendre := app.find_child("EntryResume", true, false) as Button
	check(reprendre != null and not reprendre.disabled, "Accueil : « Reprendre la carrière » toujours là")
	if reprendre == null: return
	reprendre.pressed.emit()
	await wait_engine()
	check(app._has_career(), "La carrière rangée se rouvre")

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	check(not app._has_career(), "Profil neuf : aucune carrière en cours")
	app._navigate("Accueil")
	await settle()
	var bouton := app.find_child("EntryCareerSlots", true, false) as Button
	check(bouton != null and not bouton.disabled and bouton.is_visible_in_tree(), "Accueil : « Mes carrières » actif")
	if bouton == null:
		await finish()
		return
	app.bridge.career_slots_changed.connect(on_slots)
	bouton.pressed.emit()
	await wait_engine()
	var page := app.find_child("AccueilCarrieres", true, false)
	check(page != null, "« Mes carrières » affiché dans l'Accueil")
	# Quatre secondes : une boucle redemanderait la liste à chaque réponse (plusieurs fois par seconde).
	var fin := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < fin: await process_frame
	check(listes == 1, "Liste demandée une seule fois (%d réponses)" % listes)
	check(is_instance_valid(page) and app.find_child("AccueilCarrieres", true, false) == page, "Page non reconstruite")
	check(not app.waiting, "Aucune attente du moteur en cours")
	var nouvelle := app.find_child("CareerSlotsNew", true, false) as Button
	check(nouvelle != null and not nouvelle.disabled, "« Nouvelle carrière » proposé et actif")
	await nouvelle_puis_accueil()
	await finish()
