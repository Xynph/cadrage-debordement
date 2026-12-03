extends SceneTree

var app: Control
var staff_id := OS.get_environment("CD_STAFF_REPONSE_ID")
var echecs := 0

func _initialize() -> void:
	executer.call_deferred()

func verifier(ok: bool, message: String) -> bool:
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)
	return ok

func attendre_reponse() -> bool:
	var limite := Time.get_ticks_msec() + 45000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite:
		await process_frame
	return verifier(not app.waiting and not app.model.is_empty(), "Le vrai moteur a répondu")

func noeud(nom: String) -> Node:
	return app.root_content.find_child(nom, true, false)

func moteur_staff() -> Dictionary:
	return app.model.get("clubLife", {}).get("staffCareer", {})

func membre() -> Dictionary:
	for equipe: Dictionary in moteur_staff().get("teams", []):
		if int(equipe.id) != int(app.model.club.id): continue
		for personne: Dictionary in equipe.members:
			if str(personne.id) == staff_id: return personne
	return {}

func ouvrir_devis() -> Button:
	var ligne := noeud("StaffRow_" + staff_id.validate_node_name())
	if not verifier(ligne != null, "Membre à prolonger visible"): return null
	var lien := ligne.find_child("StaffRenew", true, false) as Button
	if not verifier(lien != null and not lien.disabled, "Prolonger disponible"): return null
	lien.pressed.emit()
	return noeud("StaffContractConfirm") as Button

func duree() -> int:
	var choix := noeud("StaffContractYears") as OptionButton
	return int(choix.get_item_metadata(choix.selected)) if choix != null and choix.selected >= 0 else -1

func choisir_duree(saisons: int) -> bool:
	var choix := noeud("StaffContractYears") as OptionButton
	if choix != null:
		for i in choix.item_count:
			if int(choix.get_item_metadata(i)) != saisons: continue
			choix.select(i)
			choix.item_selected.emit(i)
			return true
	return verifier(false, "%d saisons proposées" % saisons)

func scenario() -> void:
	if not (await attendre_reponse()): return
	if not verifier(app.bridge.last_response_ok and not membre().is_empty(), "Profil Monde avec le membre du staff"): return
	var saison := int(moteur_staff().context.season)
	app.management_ui.staff_services_vue = "tous"
	app._navigate("Staff")
	var recherche := noeud("StaffSearch") as LineEdit
	if not verifier(recherche != null, "Tableau Tout le staff"): return
	recherche.text = str(membre().name)
	recherche.text_changed.emit(recherche.text)
	var confirmer := ouvrir_devis()
	if not verifier(confirmer != null, "Premier devis"): return
	if not choisir_duree(2): return
	# Sans céder le fil principal, le clic suivant passe avant le traitement de la réponse du worker.
	confirmer.pressed.emit()
	if not verifier(app.waiting and app.last_command == "staff_renew", "Prolongation en cours"): return
	if not verifier(ouvrir_devis() != null, "Devis rouvert pendant la prolongation"): return
	if not (await attendre_reponse()): return
	verifier(app.bridge.last_response_ok and int(membre().contractEnd) == saison + 1, "Deux saisons effectivement signées")
	verifier(noeud("StaffContractRetryNotice") == null, "Le succès ne déclenche aucun avis de refus dans le devis rouvert")
	verifier(not app.management_ui.get("staff_contract_drafts", {}).has(staff_id + ":renew"), "Le succès efface le brouillon")
	confirmer = noeud("StaffContractConfirm") as Button
	if not verifier(confirmer != null and not confirmer.disabled, "Une seconde prolongation reste proposée"): return
	if not choisir_duree(3): return
	# Le devis garde sa clé d'origine ; seul le contexte transmis au moteur est périmé.
	var contexte: Dictionary = moteur_staff().context
	var semaine: Variant = contexte.week
	contexte.week = int(semaine) + 1
	confirmer.pressed.emit()
	contexte.week = semaine
	if not (await attendre_reponse()): return
	verifier(not app.bridge.last_response_ok and str(app.last_error).contains("contexte périmé"), "Le vrai moteur refuse le devis périmé")
	verifier(int(membre().contractEnd) == saison + 1, "Le refus préserve la première prolongation")
	app._clear_dialogs()
	confirmer = ouvrir_devis()
	if not verifier(confirmer != null and duree() == 3 and noeud("StaffContractRetryNotice") != null, "Le devis en échec garde les trois saisons au réessai"): return
	var envois: int = app.bridge.sent_commands.count("staff_renew")
	confirmer.pressed.emit()
	if verifier(app.waiting, "Réessai en cours"):
		var doublon := ouvrir_devis()
		if verifier(doublon != null, "Devis rouvert pendant le réessai"):
			doublon.pressed.emit()
			verifier(noeud("StaffContractConfirm") == doublon and app.bridge.sent_commands.count("staff_renew") == envois + 1, "Un clic répété garde le devis et ne renvoie pas la commande")
	if not (await attendre_reponse()): return
	verifier(app.bridge.last_response_ok and int(membre().contractEnd) == saison + 2, "La prolongation volontaire réussit au réessai")

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await scenario()
	print("STAFF_REPONSE_CONTRAT: ", echecs, " échec(s)")
	app._close(0 if echecs == 0 else 1)
