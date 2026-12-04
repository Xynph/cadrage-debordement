extends SceneTree
## Feuille de match de la sélection « comme FM » (04/12/2026), dans le vrai jeu : sélectionneur seul en « Je fais moi-même ».
## Le jour du match, la feuille vide bloque « Jouer » et « Continuer » mène à l'onglet Feuille de match de la sélection ;
## chaque choix est enregistré par le moteur (compteur n/23) ; le réglage de feuille est sur l'onglet ; à 23, « Jouer » part.
## CD_FEUILLE_SELECTION_CAPTURES=<dossier> (lancement fenêtré) : captures 1280×720 et 2560×1440 de la feuille partielle.

const Parcours = preload("helpers/contextual_flow.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")

var app: Control
var controles := 0
var echecs := 0

func _initialize() -> void:
	call_deferred("run")

func verifier(condition: bool, message: String) -> void:
	controles += 1
	if condition: return
	echecs += 1
	printerr(message)

func attendre_moteur() -> bool:
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite:
		await process_frame
	app.timer.stop()
	for i in 5: await process_frame
	var reponse: bool = not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok
	verifier(reponse, "Réponse du moteur : " + str(app.last_error))
	return reponse

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await attendre_moteur(): await tester()
	print("FEUILLE SELECTION %d controles, %d echec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(1 if echecs else 0)

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func tester() -> void:
	if not await Parcours.command_wait(app, self, verifier, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs", "feuille": "manuel"}): return
	if not await Parcours.settle_club_meetings(app, self, verifier): return
	# Première sélection libre qui joue (même choix que tests/feuille-selection.cjs).
	var today := str(app.model.meta.calendarToday)
	var libres := {}
	for job: Dictionary in app.model.international.get("jobs", []):
		if str(job.get("status", "")) != "en_place": libres[job.nation] = true
	var premier: Dictionary = {}
	for edition: Dictionary in app.model.international.get("editions", []):
		for f: Dictionary in edition.get("fixtures", []):
			if str(f.date) < today or f.get("result") != null or not (libres.has(f.get("homeId")) or libres.has(f.get("awayId"))): continue
			if premier.is_empty() or [str(f.date), str(f.id)] < [str(premier.date), str(premier.id)]: premier = f
	verifier(not premier.is_empty(), "Une sélection libre joue bientôt")
	if premier.is_empty(): return
	var nation: String = premier.homeId if libres.has(premier.homeId) else premier.awayId
	if not await Parcours.command_wait(app, self, verifier, "national_take_job", {"role": "nation", "nation": nation, "confirmed": true}): return
	verifier(app.model.get("meta", {}).get("feuilleMode") == "manuel", "Réglage « Je fais moi-même »")

	# « Continuer » jusqu'au jour du match de la sélection.
	for essai in 30:
		if not app.model.international.get("currentManagedFixture") == null: break
		if not await Parcours.command_wait(app, self, verifier, "advance_until_event", {"fromDate": str(app.model.meta.calendarToday)}): return
		var arret: Variant = app.model.get("meta", {}).get("advanceUntilEvent")
		print("Continuer : ", app.model.meta.calendarToday, " · ", arret.get("stop", {}).get("kind", "") if arret is Dictionary and arret.get("stop") is Dictionary else "")
	var match_du_jour: Variant = app.model.international.get("currentManagedFixture")
	verifier(match_du_jour is Dictionary, "Continuer mène au jour du match de la sélection")
	if not match_du_jour is Dictionary: return
	var statut: Dictionary = app.model.international.get("feuille", {})
	verifier(statut.get("complete") == false and int(statut.get("compte", -1)) == 0, "Jour du match : feuille toujours vide (le staff n'a rien écrit)")

	# Continuer (bouton rouge) mène à l'onglet Feuille de match de la sélection.
	app._navigate("Bureau")
	await process_frame
	var actions := ActionObligatoire.en_attente(app.model)
	verifier(not actions.is_empty() and str(actions[0].ouvrir) == "feuille_selection", "Feuille vide : l'action due est la feuille de la sélection")
	app.primary_action()
	for i in 5: await process_frame
	verifier(app.route == "Sélections" and str(app.management_ui.get("international_section", "")) == "sheet", "Continuer ouvre la Feuille de match de la sélection (" + app.route + ")")
	verifier(noeud("FeuilleMode") is OptionButton and (noeud("FeuilleMode") as OptionButton).get_item_metadata((noeud("FeuilleMode") as OptionButton).selected) == "manuel", "Réglage de feuille affiché sur l'onglet")
	var place := noeud("NationalSheetSlot01") as OptionButton
	verifier(place != null and place.get_item_text(0) == "—" and place.selected == 0, "Place vide visible, sans « Automatique »")
	verifier(noeud("NationalSheetCount") is Label and (noeud("NationalSheetCount") as Label).text == "Feuille 0/23", "Compteur Feuille 0/23")
	var jouer := noeud("NationalPlayMatch") as Button
	verifier(jouer != null and jouer.disabled and jouer.tooltip_text == "Feuille 0/23", "Feuille vide : Jouer inactif")

	# Dix choix, un clic chacun : enregistrés par le moteur, compteur 10/23, Jouer toujours inactif.
	for slot in 10:
		var option := noeud("NationalSheetSlot%02d" % (slot + 1)) as OptionButton
		var item := -1
		for i in range(1, option.item_count):
			if not option.is_item_disabled(i):
				item = i
				break
		verifier(item > 0, "Un joueur proposé à la place %d" % (slot + 1))
		if item < 0: return
		option.select(item)
		option.item_selected.emit(item)
		if not await attendre_moteur(): return
	statut = app.model.international.get("feuille", {})
	verifier(int(statut.get("compte", -1)) == 10 and statut.get("complete") == false, "Dix choix enregistrés par le moteur")
	verifier((noeud("NationalSheetCount") as Label).text == "Feuille 10/23", "Compteur Feuille 10/23")
	jouer = noeud("NationalPlayMatch") as Button
	verifier(jouer != null and jouer.disabled and jouer.tooltip_text == "Feuille 10/23", "Feuille partielle : Jouer inactif")
	await captures()

	# Feuille de 23 (premier joueur libre à chaque place) : Jouer actif et le match part.
	var choix: Dictionary = app.model.international.choicesBySlot
	var pris := {}
	var feuille: Array = []
	for ids: Array in Array(choix.lineup) + Array(choix.reserves):
		var retenu: Variant = null
		for id: Variant in ids:
			if not pris.has(id):
				retenu = id
				break
		if retenu != null: pris[retenu] = true
		feuille.append(retenu)
	if not await Parcours.command_wait(app, self, verifier, "national_set_sheet", {"lineup": feuille.slice(0, 15), "reserves": feuille.slice(15)}): return
	for i in 5: await process_frame
	verifier(app.model.international.feuille.get("complete") == true, "Feuille complète")
	jouer = noeud("NationalPlayMatch") as Button
	verifier(jouer != null and not jouer.disabled, "Feuille complète : Jouer actif")
	if jouer == null or jouer.disabled: return
	jouer.pressed.emit()
	await process_frame
	verifier(app.last_command == "national_play_match", "Jouer lance le match de la sélection")
	if not await attendre_moteur(): return
	var apres: Variant = app.model.international.get("currentManagedFixture")
	verifier(not apres is Dictionary or apres.get("result") != null, "Match de la sélection joué")

func captures() -> void:
	var dossier := OS.get_environment("CD_FEUILLE_SELECTION_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		DisplayServer.window_set_size(taille)
		root.size = taille
		for i in 20: await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		verifier(image.get_size() == taille, "Capture %dx%d (image %s)" % [taille.x, taille.y, str(image.get_size())])
		image.save_png(dossier.path_join("feuille-selection-%dx%d.png" % [taille.x, taille.y]))
	root.size = Vector2i(1920, 1080)
	for i in 5: await process_frame
