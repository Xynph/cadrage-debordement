extends SceneTree

const EngineBridge = preload("res://engine_bridge.gd")
const REPONSE_MAX_MS := 45000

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
	var limite := Time.get_ticks_msec() + REPONSE_MAX_MS
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < limite:
		await process_frame
	var repondu: bool = not app.waiting and app.queued_action.is_empty() and not app.model.is_empty()
	await process_frame
	return verifier(repondu, "Le vrai moteur a répondu")

func noeud(nom: String) -> Node:
	return app.root_content.find_child(nom, true, false)

func moteur_staff() -> Dictionary:
	return app.model.get("clubLife", {}).get("staffCareer", {})

func membre(id: String = "") -> Dictionary:
	return membre_dans(app.model, staff_id if id.is_empty() else id)

func membre_dans(modele: Dictionary, cible: String) -> Dictionary:
	var staff: Dictionary = modele.get("clubLife", {}).get("staffCareer", {})
	for equipe: Dictionary in staff.get("teams", []):
		if int(equipe.id) != int(modele.club.id): continue
		for personne: Dictionary in equipe.members:
			if str(personne.id) == cible: return personne
	return {}

func ouvrir_devis(id: String = "", embauche: bool = false) -> Button:
	# Cette suite éprouve le transport du devis à durée seule (saison close, contrats non rémunérés) : le fil de négociation
	# qui le remplace en saison a sa propre suite (godot-staff-negociation).
	app.management_ui["staff_devis_simple"] = true
	var cible := staff_id if id.is_empty() else id
	var ligne := noeud("StaffRow_" + cible.validate_node_name())
	if not verifier(ligne != null, "Candidat à recruter visible" if embauche else "Membre à prolonger visible"): return null
	var lien := ligne.find_child("StaffHire" if embauche else "StaffRenew", true, false) as Button
	if not verifier(lien != null and not lien.disabled, "Recruter disponible" if embauche else "Prolonger disponible"): return null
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
	var rouvert := ouvrir_devis()
	if not verifier(rouvert != null, "Devis rouvert pendant la prolongation"): return
	var choix := noeud("StaffContractYears") as OptionButton
	verifier(choix != null and choix.disabled and duree() == 2, "Durée demandée verrouillée pendant l'envoi")
	verifier(rouvert.disabled, "Confirmation verrouillée pendant l'envoi")
	# Enregistre le rendu avant son remplacement, comme le ferait l’appel différé de la coque.
	app._observe_navigation()
	app._navigate("Bureau")
	if not verifier(app.route == "Bureau", "Bureau ouvert pendant la prolongation"): return
	if not (await attendre_reponse()): return
	verifier(app.bridge.last_response_ok and int(membre().contractEnd) == saison + 1, "Deux saisons effectivement signées")
	verifier(app.route == "Bureau", "La réponse laisse le manager au Bureau")
	app.navigation_controller.revenir()
	if not verifier(app.route == "Staff", "Précédent revient au devis"): return
	verifier(noeud("StaffContractRetryNotice") == null, "Le succès ne déclenche aucun avis de refus dans le devis rouvert")
	verifier(not app.management_ui.get("staff_contract_drafts", {}).has(staff_id + ":renew"), "Le succès efface le brouillon")
	confirmer = noeud("StaffContractConfirm") as Button
	if not verifier(confirmer != null and not confirmer.disabled, "Une seconde prolongation reste proposée"): return
	if not choisir_duree(3): return
	# Le devis garde sa clé d'origine ; seul le contexte transmis au moteur est périmé.
	var contexte: Dictionary = moteur_staff().context
	var semaine: Variant = contexte.week
	contexte.week = int(semaine) + 1
	var avant_refus: int = app.bridge.sent_commands.count("staff_renew")
	confirmer.pressed.emit()
	contexte.week = semaine
	if not verifier(app.waiting and app.bridge.sent_commands.count("staff_renew") == avant_refus + 1, "Le devis restauré envoie une nouvelle confirmation"): return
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

func chercher_staff(onglet: int, nom: String) -> bool:
	app._navigate("Staff")
	var choix := noeud("StaffCareerTab") as OptionButton
	var recherche := noeud("StaffSearch") as LineEdit
	if not verifier(choix != null and recherche != null, "Onglets et recherche du tableau du staff"): return false
	choix.select(onglet)
	choix.item_selected.emit(onglet)
	recherche.text = nom
	recherche.text_changed.emit(nom)
	return true

func scenario_embauche() -> void:
	if not (await attendre_reponse()): return
	var candidat: Dictionary = {}
	for personne: Dictionary in moteur_staff().get("candidates", []):
		if personne.get("canHire", false) and int(personne.maxYears) >= 2:
			candidat = personne
			break
	if not verifier(not candidat.is_empty(), "Candidat libre pouvant signer au moins deux saisons"): return
	var id := str(candidat.id)
	var fin_attendue := int(moteur_staff().context.season)
	if app.model.get("meta", {}).get("phase", "") == "ended": fin_attendue += 1
	if not chercher_staff(1, str(candidat.name)): return
	var confirmer := ouvrir_devis(id, true)
	if not verifier(confirmer != null and not confirmer.disabled, "Devis d'embauche ouvert"): return
	if not choisir_duree(1): return
	var envois: int = app.bridge.sent_commands.count("staff_hire")
	confirmer.pressed.emit()
	if not verifier(app.waiting and app.last_command == "staff_hire", "Embauche d'une saison en cours"): return
	var rouvert := ouvrir_devis(id, true)
	if not verifier(rouvert != null and rouvert.disabled, "Devis d'embauche rouvert pendant l'envoi"): return
	app._observe_navigation()
	app._navigate("Bureau")
	if not (await attendre_reponse()): return
	var engage := membre(id)
	if not verifier(app.bridge.last_response_ok and int(engage.get("contractEnd", -1)) == fin_attendue and engage.get("canRenew", false), "Une saison signée et une prolongation encore possible"): return
	app.navigation_controller.revenir()
	if not verifier(app.route == "Staff", "Précédent revient au devis d'embauche"): return
	confirmer = noeud("StaffContractConfirm") as Button
	var durees := noeud("StaffContractYears") as OptionButton
	if not verifier(confirmer != null and durees != null, "Devis d'embauche restauré"): return
	verifier(confirmer.disabled and durees.disabled, "Le devis signé ne permet plus une seconde embauche")
	confirmer.pressed.emit()
	verifier(not app.waiting and app.bridge.sent_commands.count("staff_hire") == envois + 1, "Le clic sur l'ancien devis ne renvoie rien au moteur")
	if app.waiting:
		if not (await attendre_reponse()): return
		app._clear_dialogs()
	await scenario_coupure(id, str(candidat.name))

func couper_sans_accuse(reception: Callable, derniere: String) -> bool:
	# Les écritures de la dernière commande sont finies (le pont a sa réponse, la coque non), puis le processus
	# est tué : seul le pont, en le constatant lui-même, peut prévenir la coque.
	var limite := Time.get_ticks_msec() + REPONSE_MAX_MS
	while app.bridge.last_timing.get("command", "") != derniere and Time.get_ticks_msec() < limite:
		await process_frame
	var ecrit: bool = app.bridge.last_timing.get("command", "") == derniere and app.bridge.last_response_ok
	var pannes: Array[String] = []
	var noter := func(message: String) -> void: pannes.append(message)
	app.bridge.command_failed.connect(noter)
	# Coupure venue de l'extérieur, comme un vrai plantage : sous Linux, OS.kill de Godot récupère le processus et le pont
	# interrogerait ensuite un numéro devenu inconnu.
	var pid: int = app.bridge.child_pid
	var tue := false
	if pid > 0:
		tue = OS.kill(pid) == OK if OS.get_name() == "Windows" else OS.execute("kill", ["-9", str(pid)]) == 0
	limite = Time.get_ticks_msec() + EngineBridge.STOP_GRACE_MS
	while (app.bridge.child_pid > 0 or pannes.is_empty()) and Time.get_ticks_msec() < limite:
		await process_frame
	app.bridge.command_failed.disconnect(noter)
	app.bridge.model_changed.connect(reception)
	app._clear_dialogs()
	return verifier(ecrit and tue and app.bridge.child_pid <= 0 and pannes.size() == 1, "Moteur tué après ses écritures, arrêt signalé une fois par le pont (écrit %s, tué %s, pid %d, dernier %s, signaux %s)" % [ecrit, tue, app.bridge.child_pid, app.bridge.last_timing.get("command", ""), str(pannes)])

func relancer() -> bool:
	app.primary_action()
	if not verifier(app.waiting and app.last_command == "snapshot", "Relancer demande le modèle sauvegardé"): return false
	if not (await attendre_reponse()): return false
	return verifier(not app.connection_error and app.bridge.last_response_ok and app.bridge.last_timing.get("command", "") == "snapshot", "Relancer restaure le modèle du vrai moteur")

func scenario_coupure(id: String, nom: String) -> void:
	if not chercher_staff(0, nom): return
	var confirmer := ouvrir_devis(id)
	if not verifier(confirmer != null and not confirmer.disabled, "Devis de prolongation de la nouvelle recrue"): return
	if not choisir_duree(2): return
	var modele: Dictionary = app.model
	var fin_initiale := int(membre(id).contractEnd)
	var envois: int = app.bridge.sent_commands.count("staff_renew")
	# La signature attend derrière une lecture (un tick hors match est refusé par le moteur). La coupure arrive
	# avant qu'elle puisse atteindre le worker.
	if not verifier(app._command("club_sheet", {"club": int(app.model.club.id)}), "Lecture en cours avant la coupure"): return
	confirmer.pressed.emit()
	if not verifier(app.queued_action.get("command", "") == "staff_renew", "Prolongation en file avant la coupure"): return
	var rouvert := ouvrir_devis(id)
	if not verifier(rouvert != null and rouvert.disabled and duree() == 2, "Devis rouvert et verrouillé avant la coupure"): return
	var reception := Callable(app, "_receive_model")
	app.bridge.model_changed.disconnect(reception)
	if not (await couper_sans_accuse(reception, "club_sheet")): return
	verifier(app.connection_error and not app.waiting and app.queued_action.is_empty() and is_same(app.model, modele), "La coupure solde l'envoi sans nouveau modèle")
	confirmer = noeud("StaffContractConfirm") as Button
	var durees := noeud("StaffContractYears") as OptionButton
	verifier(confirmer != null and not confirmer.disabled and durees != null and not durees.disabled and duree() == 2, "Le devis affiché se déverrouille et garde deux saisons après la coupure")
	verifier(noeud("StaffContractRetryNotice") != null, "Le devis affiche l'avis de réessai après la coupure")
	if not (await relancer()): return
	verifier(int(membre(id).contractEnd) == fin_initiale and app.bridge.sent_commands.count("staff_renew") == envois, "La prolongation restée en file ne touche pas à l'échéance et n'est pas réémise")
	confirmer = noeud("StaffContractConfirm") as Button
	if not verifier(confirmer != null and not confirmer.disabled and duree() == 2 and noeud("StaffContractRetryNotice") != null, "Le réessai de deux saisons reste possible après Relancer"): return
	await scenario_coupure_apres_signature(id, nom, confirmer, fin_initiale)

func scenario_coupure_apres_signature(id: String, nom: String, confirmer: Button, fin_initiale: int) -> void:
	var envois: int = app.bridge.sent_commands.count("staff_renew")
	var reception := Callable(app, "_receive_model")
	app.bridge.model_changed.disconnect(reception)
	confirmer.pressed.emit()
	var envoye := verifier(app.waiting and app.last_command == "staff_renew" and app.bridge.sent_commands.count("staff_renew") == envois + 1, "La prolongation de deux saisons est envoyée au vrai moteur")
	if not envoye:
		app.bridge.model_changed.connect(reception)
		return
	# La confirmation referme le devis : le manager le rouvre avant que la coupure ne soit constatée.
	var rouvert := ouvrir_devis(id)
	if not verifier(rouvert != null and rouvert.disabled and duree() == 2, "Devis rouvert et verrouillé après l'expédition"):
		app.bridge.model_changed.connect(reception)
		return
	var limite := Time.get_ticks_msec() + REPONSE_MAX_MS
	while app.bridge.last_timing.get("command", "") != "staff_renew" and Time.get_ticks_msec() < limite:
		await process_frame
	verifier(app.bridge.last_timing.get("command", "") == "staff_renew" and app.bridge.last_response_ok and int(membre_dans(app.bridge.model, id).get("contractEnd", -1)) == fin_initiale + 1, "Le pont reçoit la prolongation signée")
	verifier(app.waiting and int(membre(id).contractEnd) == fin_initiale, "La coque n'a pas reçu l'accusé de la prolongation")
	app.bridge._report_stderr("Diagnostic simulé après la signature")
	verifier(app.waiting and not app.connection_error and app.has_meta("staff_contract_observer"), "Le diagnostic seul conserve le suivi de la signature")
	if not (await couper_sans_accuse(reception, "staff_renew")): return
	var verrouille := noeud("StaffContractConfirm") as Button
	verifier(app.connection_error and verrouille != null and verrouille.disabled and duree() == 2, "La durée demandée reste verrouillée tant que la sauvegarde n'a pas été relue")
	verifier(noeud("StaffContractRetryNotice") == null, "La coupure après expédition n'affiche pas de refus avant Relancer")
	if not (await relancer()): return
	var signe := membre(id)
	verifier(int(signe.get("contractEnd", -1)) == fin_initiale + 1, "Relancer retrouve les deux saisons déjà signées")
	verifier(noeud("StaffContractRetryNotice") == null and not app.management_ui.get("staff_contract_drafts", {}).has(id + ":renew"), "La signature retrouvée efface le brouillon sans avis de refus")
	verifier(app.bridge.sent_commands.count("staff_renew") == envois + 1, "Relancer ne réémet pas la prolongation signée")
	if not chercher_staff(0, nom): return
	var ligne := noeud("StaffRow_" + id.validate_node_name())
	if not verifier(ligne != null, "Membre prolongé visible dans le tableau du staff"): return
	var prolonger := ligne.find_child("StaffRenew", true, false) as Button
	if signe.get("canRenew", false):
		var nouveau_devis := ouvrir_devis(id)
		verifier(nouveau_devis != null and not nouveau_devis.disabled and duree() == 3, "Un nouveau devis de trois saisons est accessible si le moteur le permet")
	else:
		verifier(prolonger == null or prolonger.disabled, "Le tableau respecte l'absence de nouvelle durée autorisée")

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await scenario()
	await scenario_embauche()
	print("STAFF_REPONSE_CONTRAT: ", echecs, " échec(s)")
	app._close(0 if echecs == 0 else 1)
