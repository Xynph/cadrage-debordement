extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const Roles = preload("res://ui/immersive08/tactics_roles.gd")
var app: Control
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
	return ok

func attendre() -> void:
	while app.waiting or not app.queued_action.is_empty(): await process_frame

func selection(model: Dictionary) -> Dictionary:
	var resultat := {}
	for ligne: Dictionary in Roles.rows(model):
		resultat[ligne.id] = ligne.ids[int(ligne.selected)]
	return resultat

func parcourir() -> void:
	app._navigate("Composition")
	var ouvrir := app.root_content.find_child("LineupRoles", true, false) as Button
	if not check(ouvrir != null and not ouvrir.disabled, "Tireurs et lanceur accessible"): return
	ouvrir.pressed.emit()
	var lignes := Roles.rows(app.model)
	if not check(lignes.size() >= 3, "Buteur, suppléant et lanceur disponibles"): return
	var listes: Array[OptionButton] = []
	var indices: Array[int] = []
	var joueurs: Array[String] = []
	for i in 3:
		var ligne: Dictionary = lignes[i]
		var choix := app.root_content.find_child("TacticsRole_" + str(ligne.id), true, false) as OptionButton
		if not check(choix != null and not choix.disabled, "Liste active · " + str(ligne.id)): return
		listes.append(choix)
		var ids: Array = ligne.ids
		for j in range(1, ids.size()):
			var id := str(ids[j])
			if j == int(ligne.selected) or id in joueurs: continue
			indices.append(j)
			joueurs.append(id)
			break
		if not check(indices.size() == i + 1, "Un candidat distinct à désigner · " + str(ligne.id)): return
	var historique: Array[Dictionary] = []
	app.bridge.model_changed.connect(func(model: Dictionary): historique.append(selection(model)))
	var attendu := selection(app.model)
	var etapes: Array[Dictionary] = []
	var tactique: Dictionary = app.model.tactics
	# Aucune image entre les trois clics : le pont ne peut livrer la première réponse entre eux.
	for i in 3:
		listes[i].select(indices[i])
		listes[i].item_selected.emit(indices[i])
		check(app.waiting and app.last_command == "set_tactics", "Première réponse encore en attente")
		attendu[lignes[i].id] = joueurs[i]
		etapes.append(attendu.duplicate())
	await attendre()
	check(app.bridge.last_response_ok and historique == etapes, "Trois désignations confirmées dans l’ordre des clics · " + str(historique))
	check(app.model.tactics.attack == tactique.attack and app.model.tactics.defense == tactique.defense, "Consignes d’équipe conservées")
	var buteur := str(lignes[0].id)
	var choix := app.root_content.find_child("TacticsRole_" + buteur, true, false) as OptionButton
	if not check(choix != null and not choix.disabled, "La désignation peut être revue"): return
	choix.select(0)
	choix.item_selected.emit(0)
	await attendre()
	attendu[buteur] = ""
	check(app.bridge.last_response_ok and selection(app.model) == attendu, "Nouvelle désignation volontaire enregistrée")
	await rival_en_un_clic(attendu)
	await choix_apres_refus(joueurs[0])

## Un clic sur un concurrent de la carte lui donne le rôle ; l'ancien tenant le reprend par la liste.
func rival_en_un_clic(attendu: Dictionary) -> void:
	var role: Dictionary = Roles.view(app.model).roles.filter(func(r: Dictionary) -> bool: return r.id == "pied")[0]
	var rivaux := Roles.rivaux(app.model, role, 3)
	var bouton := app.root_content.find_child("TacticsRoleRival_pied_0", true, false) as Button
	if not check(bouton != null and not rivaux.is_empty() and not str(rivaux[0][1]).is_empty(), "Concurrents montrés sous le tenant"): return
	bouton.pressed.emit()
	await attendre()
	check(app.bridge.last_response_ok and selection(app.model).pied == str(rivaux[0][1]), "Concurrent désigné d’un clic")
	app._command("set_tactics", Roles.payload(app.model, "pied", str(attendu.pied)))
	await attendre()
	check(selection(app.model) == attendu, "Rôle rendu")

func choix_apres_refus(joueur: String) -> void:
	var listes: Array[OptionButton] = []
	var indices: Array[int] = []
	for ligne: Dictionary in Roles.rows(app.model):
		if ligne.id not in ["buteur", "lanceur"]: continue
		var liste := app.root_content.find_child("TacticsRole_" + str(ligne.id), true, false) as OptionButton
		var index: int = ligne.ids.find(joueur) if ligne.id == "buteur" else 0
		if not check(liste != null and not liste.disabled and index >= 0 and index != ligne.selected, "Choix disponible après le premier rejeu · " + str(ligne.id)): return
		listes.append(liste)
		indices.append(index)
	if not check(listes.size() == 2, "Buteur et lanceur sélectionnables"): return
	var erreurs: Array[String] = []
	var etapes: Array[Dictionary] = []
	app.bridge.command_failed.connect(func(message: String): erreurs.append(message))
	app.bridge.model_changed.connect(func(model: Dictionary):
		if app.bridge.last_response_ok: etapes.append(selection(model)))
	var debut: int = app.bridge.sent_commands.size()
	var attendu := selection(app.model)
	var tactique: Dictionary = app.model.tactics
	if not check(app._command("extend_contract", {"playerId":"hors-effectif", "confirmed":true, "salary":100000, "years":3}), "Proposition périmée envoyée avant les désignations"): return
	check(app._command("set_tactics", Roles.payload(app.model, "buteur", "hors-effectif")), "Choix périmé mis en file pour revalidation")
	for i in listes.size():
		listes[i].select(indices[i])
		listes[i].item_selected.emit(indices[i])
	check(app.waiting and app.last_command == "extend_contract" and app.queued_action.get("suite_roles", []).size() == 2, "Les deux clics attendent encore le refus de la prolongation")
	await attendre()
	check(erreurs.size() == 1 and "Joueur indisponible ou offre périmée" in erreurs[0], "Seul le refus métier de la prolongation est affiché")
	check(app.bridge.sent_commands.slice(debut) == PackedStringArray(["extend_contract", "set_tactics", "set_tactics"]), "Seules les deux désignations valides sont transmises")
	attendu.buteur = joueur
	var apres_buteur := attendu.duplicate()
	attendu.lanceur = ""
	check(app.bridge.last_response_ok and etapes == [apres_buteur, attendu], "Buteur puis lanceur confirmés malgré le refus précédent")
	check(app.model.tactics.attack == tactique.attack and app.model.tactics.defense == tactique.defense, "Les consignes d’équipe restent les mêmes après le refus")

## Désignations remises au staff pendant l'ouverture d'une autre carrière : jamais envoyées à la nouvelle.
func designations_carriere_quittee() -> void:
	var listes: Array[OptionButton] = []
	for ligne: Dictionary in Roles.rows(app.model):
		var liste := app.root_content.find_child("TacticsRole_" + str(ligne.id), true, false) as OptionButton
		if liste != null and not liste.disabled and int(ligne.selected) != 0: listes.append(liste)
	if not check(listes.size() >= 2, "Deux désignations à remettre au staff"): return
	var debut: int = app.bridge.sent_commands.size()
	# Rejoue l'attente de « Mes carrières » (ouverture d'une copie de la carrière) avec deux clics en file.
	app.waiting = true
	app.last_command = "career_slots"
	for i in 2:
		listes[i].select(0)
		listes[i].item_selected.emit(0)
	if not check(not app.queued_action.is_empty() and app.bridge.sent_commands.size() == debut, "Les deux clics attendent l'ouverture de l'autre carrière"): return
	var copie: Dictionary = app.model.duplicate(true)
	app.bridge.last_response_ok = true
	app.bridge.career_reopened = true
	app.bridge.last_response_reopened = true
	app.bridge.model_changed.emit(copie)
	await process_frame
	await process_frame
	app.bridge.career_reopened = false
	app.bridge.last_response_reopened = false
	check(app.queued_action.is_empty() and app.bridge.sent_commands.slice(debut).is_empty(), "Aucune désignation de l'ancienne carrière envoyée à la nouvelle · " + str(app.bridge.sent_commands.slice(debut)))

## « Sauvegarder » cliqué pendant l'ouverture d'une autre carrière : rien n'est envoyé et le panneau d'attente se retire.
func sauvegarde_carriere_quittee() -> void:
	if not check(not app.waiting and app.queued_action.is_empty(), "Moteur libre avant la sauvegarde en file"): return
	var debut: int = app.bridge.sent_commands.size()
	app.waiting = true
	app.last_command = "career_slots"
	if not check(app._command("save") and str(app.queued_action.get("command", "")) == "save" and app.command_wait_overlay.blocks_input(), "Sauvegarde en file avec son panneau d'attente"): return
	var copie: Dictionary = app.model.duplicate(true)
	app.bridge.last_response_ok = true
	app.bridge.career_reopened = true
	app.bridge.last_response_reopened = true
	app.bridge.model_changed.emit(copie)
	await process_frame
	await process_frame
	app.bridge.career_reopened = false
	app.bridge.last_response_reopened = false
	check(app.queued_action.is_empty() and app.bridge.sent_commands.slice(debut).is_empty(), "Sauvegarde de l'ancienne carrière jamais envoyée à la nouvelle · " + str(app.bridge.sent_commands.slice(debut)))
	check(not app.command_wait_overlay.blocks_input(), "Panneau d'attente retiré : les clics reviennent")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre()
	if check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"}), "Création Monde envoyée"):
		await attendre()
		if check(app.bridge.last_response_ok, "Création Monde réussie"):
			if check(await Flow.settle_club_meetings(app, self, check), "Rendez-vous réglés"):
				await parcourir()
				await designations_carriere_quittee()
				await sauvegarde_carriere_quittee()
	app.bridge.stop()
	print("COMPOSITION_DESIGNATIONS ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
