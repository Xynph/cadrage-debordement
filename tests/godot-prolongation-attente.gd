extends SceneTree
## Même fenêtre avant et après le retour de la délégation des prolongations.
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
	return ok

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	check(await rejouer(), "Rejeu de la prolongation terminé")
	print("PROLONGATION_ATTENTE : ", failures, " échec(s)")
	await app._close(0 if failures == 0 else 1)

func attendre_moteur() -> bool:
	var limite := Time.get_ticks_msec() + 45000
	while app.waiting and Time.get_ticks_msec() < limite:
		await process_frame
	app.timer.stop()
	return check(not app.waiting and app.bridge.last_response_ok, "Réponse réelle du moteur : " + str(app.last_error))

func rejouer() -> bool:
	if not await attendre_moteur(): return false
	if not check(app._command("new_career", {"mode":"world-champ", "club":29, "start":"veille"}), "Nouvelle carrière Monde"): return false
	if not await attendre_moteur() or not await ContextualFlow.settle_club_meetings(app, self, check): return false
	app.coach.close()
	app._navigate("Effectif")
	app.management_ui.roster.immersive_tab = 2
	app._render()
	var delegation := app.find_child("ContractDelegationStaff", true, false) as CheckBox
	var prolonger: Button
	for bouton: Node in app.find_children("ContractRenew_*", "Button", true, false):
		if not (bouton as Button).disabled and not bouton.is_queued_for_deletion():
			prolonger = bouton as Button
			break
	if not check(delegation != null and not delegation.disabled and prolonger != null, "Délégation et prolongation disponibles"): return false
	var choix := not delegation.button_pressed
	delegation.button_pressed = choix
	if not check(app.waiting and app.last_command == "set_delegation", "Délégation en attente de réponse"): return false
	prolonger.pressed.emit()
	var dialog := app.get_node_or_null("ContractOffer") as ConfirmationDialog
	if not check(dialog != null and dialog.visible, "Fenêtre ouverte pendant l’attente"): return false

	var role: Button
	for id: String in ["rotation", "titulaire", "espoir", "appoint"]:
		role = dialog.find_child("NegoRole_" + id, true, false) as Button
		if role != null: break
	if not check(role != null, "Rôle proposé dans la fenêtre"): return false
	var salaire := dialog.find_child("OfferSalary", true, false) as SpinBox
	var duree := dialog.find_child("OfferYears", true, false) as SpinBox
	if not check(salaire != null and duree != null, "Salaire et durée présents"): return false
	role.pressed.emit()
	check(dialog.get_ok_button().disabled and not salaire.editable and not duree.editable, "Signature et champs verrouillés pendant l’attente")
	var brouillon := Vector2(salaire.value, duree.value)
	if not await attendre_moteur(): return false
	if not check(is_instance_valid(dialog) and dialog.visible, "Même dialogue après la réponse"): return false
	var delegation_confirmee: Dictionary = app.model.get("decisions", {}).get("delegation", {})
	check(delegation_confirmee.get("contracts") == choix, "Délégation enregistrée")
	check(Vector2(salaire.value, duree.value) == brouillon, "Brouillon gardé sans rouvrir")
	var limite := Time.get_ticks_msec() + 45000
	while dialog.get_ok_button().disabled and Time.get_ticks_msec() < limite:
		await process_frame
	if not check(not dialog.get_ok_button().disabled and salaire.editable and duree.editable, "Signature dégrisée sans nouveau choix"): return false
	dialog.confirmed.emit()
	if not check(app.waiting and app.last_command == "extend_contract", "La proposition part depuis la fenêtre conservée"): return false
	return await attendre_moteur()
