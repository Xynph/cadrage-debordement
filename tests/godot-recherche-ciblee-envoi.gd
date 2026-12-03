extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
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

func bouton(nom: String) -> Button:
	var page: Node = app.root_content
	if nom != "RechercheCibleeOuvrir":
		page = page.find_child("RechercheCibleeFenetre", true, false)
	return page.find_child(nom, true, false) as Button if page != null else null

func presser(nom: String) -> bool:
	var b := bouton(nom)
	if not check(b != null and not b.disabled, nom + " cliquable"): return false
	b.pressed.emit()
	return true

func caisse() -> float:
	if not check(app._command("export"), "Lecture de la caisse envoyée"): return -1.0
	await attendre()
	var sauvegarde: Variant = JSON.parse_string(str(app.model.get("meta", {}).get("exportText", "")))
	if not check(app.bridge.last_response_ok and sauvegarde is Dictionary, "Carrière exportée"): return -1.0
	var etat: Dictionary = sauvegarde.state
	return float(etat.clubs[int(etat.club)].cash)

func missions() -> int:
	return app.model.get("clubLife", {}).get("rechercheCiblee", {}).get("missions", []).size()

func fermer_refus() -> void:
	for d: AcceptDialog in app.find_children("*", "AcceptDialog", true, false):
		if d.title == "Ta décision n'a pas été appliquée":
			d.hide()
			d.confirmed.emit()

func parcourir() -> void:
	app._navigate("Recrutement", false)
	if not presser("RechercheCibleeOuvrir") or not presser("RecherchePosteChoisir_8"): return
	var avant := missions()
	var montant: float = await caisse()
	# Le brouillon conserve un choix périmé, refusé par le vrai moteur.
	var etat: Dictionary = app.management_ui.recherche_ciblee
	etat.role = "role-invalide"
	for tentative in 2:
		if not presser("RechercheLancer"): return
		check(app.waiting and app.last_command == "scout_mission", "Tentative %d envoyée" % (tentative + 1))
		await attendre()
		check(not app.bridge.last_response_ok and missions() == avant and etat.role == "role-invalide", "Refus sans mission avec le brouillon intact")
		fermer_refus()
	if not presser("RechercheRoleChoisir_1") or not presser("RechercheLancer"): return
	await attendre()
	if not check(app.bridge.last_response_ok and missions() == avant + 1, "Première mission enregistrée"): return
	var envoi := bouton("RechercheLancer")
	if not check(envoi != null, "Formulaire conservé après le succès"): return
	# Deuxième clic à la même place, sur le formulaire reconstruit.
	envoi.pressed.emit()
	check(not app.waiting, "Brouillon déjà envoyé : aucun second départ")
	await attendre()
	check(missions() == avant + 1, "Le deuxième clic ne crée pas de mission")
	var apres: float = await caisse()
	check(is_equal_approx(montant - apres, 5000.0), "Un seul débit de 5 000 €")
	if not presser("RecherchePrioriteChoisir_prioritaire") or not presser("RechercheLancer"): return
	await attendre()
	check(app.bridge.last_response_ok and missions() == avant + 2, "Nouvelle mission volontaire enregistrée")
	apres = await caisse()
	check(is_equal_approx(montant - apres, 10000.0), "Deux missions volontaires : 10 000 € débités")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre()
	if check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Création Monde envoyée"):
		await attendre()
		if check(app.bridge.last_response_ok, "Création Monde réussie"):
			if check(await Flow.settle_club_meetings(app, self, check), "Rendez-vous réglés"):
				await parcourir()
	app.bridge.stop()
	print("RECHERCHE_CIBLEE_ENVOI ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
