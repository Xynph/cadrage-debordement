extends SceneTree
## Même fenêtre avant et après le retour de la délégation des prolongations.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const ProjectionJoueurs = preload("res://ui/immersive08/projection.gd")
const Negotiation = preload("res://ui/negociation_agent.gd")
const Salary = preload("res://ui/salary_display.gd")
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
	print("PROLONGATION ATTENTE MOTEUR · ", app.last_command)
	while app.waiting:
		await process_frame
	app.timer.stop()
	# Les contrôles de la fenêtre sont actualisés par le signal différé du modèle.
	await process_frame
	return check(not app.waiting and app.bridge.last_response_ok, "Réponse réelle du moteur : " + str(app.last_error))

func prolongation_avec_ecart() -> Dictionary:
	for bouton: Button in app.find_children("ContractRenew_*", "Button", true, false):
		if bouton.disabled or bouton.is_queued_for_deletion(): continue
		var id := str(bouton.get_meta("player_id", ""))
		var joueur := ProjectionJoueurs.player(app.model, id)
		var devis: Dictionary = joueur.get("renewal", {})
		if not bool(devis.get("available", false)): continue
		var demande := int(devis.get("salary", -1))
		var roles := Negotiation.roles_offre(devis)
		for role: String in ["titulaire", "rotation", "espoir", "appoint"]:
			var details: Dictionary = roles.get(role, {})
			var salaire := int(details.get("salary", -1))
			var seuils: Array = details.get("seuils", [])
			# Le rôle doit changer la demande quelle que soit la durée (seuils du moteur).
			if salaire >= 0 and salaire != demande and seuils.size() == 3 and not seuils.any(func(s: Variant): return int(s) == demande) and str(details.get("refus", "")).is_empty():
				return {"bouton": bouton, "id": id, "role": role, "salaire": salaire}
	return {}

## Demande attendue : seuil réel de l'agent pour ce rôle ET cette durée, jamais sous le plancher.
func seuil_attendu(id: String, role: String, annees: int, plancher: int) -> int:
	var devis: Dictionary = ProjectionJoueurs.player(app.model, id).get("renewal", {})
	var seuils: Array = Negotiation.roles_offre(devis).get(role, {}).get("seuils", [])
	if not check(annees >= 1 and annees <= seuils.size(), "Seuil du moteur pour la durée choisie"): return -1
	return maxi(int(seuils[annees - 1]), plancher)

## Demande écrite dans la fenêtre (montant exact, celui qui part au moteur).
func demande_affichee(dialog: ConfirmationDialog, role: String) -> String:
	var libelle := dialog.find_child("NegoRoleDemande_" + role, true, false) as Label
	return libelle.text if libelle != null else "(absente)"

func rejouer() -> bool:
	if not await attendre_moteur(): return false
	if not check(app._command("new_career", {"mode":"world-champ", "club":29, "start":"veille"}), "Nouvelle carrière Monde"): return false
	if not await attendre_moteur() or not await ContextualFlow.settle_club_meetings(app, self, check): return false
	app.coach.close()
	app._navigate("Effectif")
	app.management_ui.roster.immersive_tab = 2
	app._render()
	var delegation := app.find_child("ContractDelegationStaff", true, false) as CheckBox
	var cible := prolongation_avec_ecart()
	if not check(delegation != null and not delegation.disabled and not cible.is_empty(), "Délégation et prolongation disponibles, avec un rôle qui change la demande salariale"): return false
	var choix := not delegation.button_pressed
	delegation.button_pressed = choix
	if not check(app.waiting and app.last_command == "set_delegation", "Délégation en attente de réponse"): return false
	var prolonger: Button = cible.bouton
	prolonger.pressed.emit()
	var dialog := app.get_node_or_null("ContractOffer") as ConfirmationDialog
	if not check(dialog != null and dialog.visible, "Fenêtre ouverte pendant l’attente"): return false

	var role := dialog.find_child("NegoRole_" + str(cible.role), true, false) as Button
	if not check(role != null, "Rôle proposé dans la fenêtre"): return false
	var salaire := dialog.find_child("OfferSalary", true, false) as SpinBox
	var duree := dialog.find_child("OfferYears", true, false) as SpinBox
	if not check(salaire != null and duree != null, "Salaire et durée présents"): return false
	var brouillon := Vector2(salaire.value, duree.value)
	role.pressed.emit()
	check(dialog.get_ok_button().disabled and not salaire.editable and not duree.editable, "Signature et champs verrouillés pendant l’attente")
	check(Vector2(salaire.value, duree.value) == brouillon, "Brouillon gardé pendant l’attente")
	if not await attendre_moteur(): return false
	if not check(is_instance_valid(dialog) and dialog.visible, "Même dialogue après la réponse"): return false
	var delegation_confirmee: Dictionary = app.model.get("decisions", {}).get("delegation", {})
	check(delegation_confirmee.get("contracts") == choix, "Délégation enregistrée")
	var plancher := roundi(float(salaire.get_meta("salary_minimum_weekly")))
	var maximum := roundi(float(salaire.get_meta("salary_maximum_weekly")))
	var demande := mini(seuil_attendu(str(cible.id), str(cible.role), int(brouillon.y), plancher), maximum)
	check(demande != int(brouillon.x), "Le rôle choisi change réellement le montant prérempli")
	check(Salary.input_weekly(salaire) == demande and duree.value == brouillon.y, "Le salaire prérempli suit le rôle au déverrouillage, durée gardée (%d attendu, %d obtenu)" % [demande, Salary.input_weekly(salaire)])
	check(demande_affichee(dialog, str(cible.role)) == Salary.exact_amount(demande), "La demande affichée est le seuil du rôle et de la durée")
	if not check(not dialog.get_ok_button().disabled and salaire.editable and duree.editable, "Signature dégrisée sans nouveau choix"): return false
	await verifier_durees(dialog, salaire, duree, str(cible.id), str(cible.role))
	await verifier_demande_actualisee(dialog, salaire, duree, str(cible.id), str(cible.role))
	if not await verifier_devis_perime(dialog, salaire, duree, str(cible.id)): return false
	dialog.confirmed.emit()
	if not check(app.waiting and app.last_command == "extend_contract", "La proposition part depuis la fenêtre conservée"): return false
	if not await attendre_moteur(): return false
	return await verifier_autre_carriere()

## Devis ouvert dans une carrière, puis copie de cette carrière ouverte (même club, mêmes joueurs) : plus de signature.
func verifier_autre_carriere() -> bool:
	for ancien: Node in app.find_children("ContractOffer", "ConfirmationDialog", true, false): ancien.free()
	app._navigate("Effectif")
	app.management_ui.roster.immersive_tab = 2
	app._render()
	var cible := prolongation_avec_ecart()
	if not check(not cible.is_empty(), "Autre prolongation disponible"): return false
	(cible.bouton as Button).pressed.emit()
	var dialog := app.get_node_or_null("ContractOffer") as ConfirmationDialog
	if not check(dialog != null and dialog.visible, "Devis ouvert dans la carrière A"): return false
	var role := dialog.find_child("NegoRole_" + str(cible.role), true, false) as Button
	if not check(role != null, "Rôle proposé dans le devis de A"): return false
	role.pressed.emit()
	if not check(not dialog.get_ok_button().disabled, "Signature possible dans A"): return false
	# Rejoue la réponse du moteur à l'ouverture d'une copie B de la même carrière (même graine, même joueur, même échéance).
	var copie: Dictionary = app.model.duplicate(true)
	app.last_command = "career_slots"
	app.bridge.last_response_ok = true
	app.bridge.career_reopened = true
	app.bridge.last_response_reopened = true
	app.bridge.model_changed.emit(copie)
	await process_frame
	await process_frame
	app.bridge.career_reopened = false
	app.bridge.last_response_reopened = false
	if not check(is_instance_valid(dialog) and not dialog.is_queued_for_deletion() and dialog.visible, "Devis de A encore affiché à l'ouverture de B"): return false
	check(dialog.get_ok_button().disabled, "Le devis ouvert dans A ne se signe plus dans B")
	dialog.confirmed.emit()
	return check(not app.waiting and app.last_command == "career_slots", "La confirmation du devis de A ne part pas au moteur de B")

## Chaque durée proposée a son seuil : la demande affichée et le salaire non touché le suivent.
func verifier_durees(dialog: ConfirmationDialog, salaire: SpinBox, duree: SpinBox, id: String, role: String) -> void:
	var depart := int(duree.value)
	var plancher := roundi(float(salaire.get_meta("salary_minimum_weekly")))
	var maximum := roundi(float(salaire.get_meta("salary_maximum_weekly")))
	var essayees := 0
	for annees in [1, 2, 3, depart]:
		if annees < duree.min_value or annees > duree.max_value: continue
		duree.value = annees
		await process_frame
		var attendu := mini(seuil_attendu(id, role, annees, plancher), maximum)
		check(Salary.input_weekly(salaire) == attendu and demande_affichee(dialog, role) == Salary.exact_amount(attendu), "Salaire et demande suivent le seuil à %d an(s) (%d attendu, %d obtenu, affiché %s)" % [annees, attendu, Salary.input_weekly(salaire), demande_affichee(dialog, role)])
		essayees += 1
	check(essayees >= 2 and int(duree.value) == depart, "Au moins une autre durée essayée, puis la durée de départ rétablie")

## Copie du modèle où le devis du joueur porte, pour ce rôle et cette durée, la demande `montant`.
func modele_avec_demande(confirme: Dictionary, id: String, role: String, annees: int, montant: int) -> Dictionary:
	var maj := confirme.duplicate()
	var joueurs: Array = confirme.get("squad", []).duplicate()
	maj["squad"] = joueurs
	for index in joueurs.size():
		var joueur: Dictionary = joueurs[index]
		if str(joueur.get("id", "")) != id: continue
		var actualise := joueur.duplicate(true)
		actualise.renewal["salary"] = int(actualise.renewal.get("salary", 0)) - 200
		var details: Dictionary = Negotiation.roles_offre(actualise.renewal)[role]
		details["salary"] = int(details.salary) - 200
		var seuils: Array = (details.seuils as Array).duplicate()
		seuils[annees - 1] = montant
		details["seuils"] = seuils
		joueurs[index] = actualise
		break
	return maj

func verifier_demande_actualisee(dialog: ConfirmationDialog, salaire: SpinBox, duree: SpinBox, id: String, role: String) -> void:
	var confirme: Dictionary = app.model
	var minimum := roundi(float(salaire.get_meta("salary_minimum_weekly")))
	var maximum := roundi(float(salaire.get_meta("salary_maximum_weekly")))
	var annees := duree.value
	var avant := seuil_attendu(id, role, int(annees), minimum)
	# Rejoue sur le modèle Monde une baisse de la demande après le débit du repérage, à échéance inchangée.
	var apres := maxi(avant - 200, minimum)
	if apres == avant: apres = avant + 200
	if not check(apres >= minimum and apres != avant and maxi(apres, avant) <= maximum, "Demandes salariales distinctes dans les limites du champ"): return
	var maj := modele_avec_demande(confirme, id, role, int(annees), apres)
	app.last_command = "snapshot"
	app.bridge.model_changed.emit(maj)
	await process_frame
	check(demande_affichee(dialog, role) == Salary.exact_amount(apres), "La demande affichée suit le devis actualisé (%s attendu, %s obtenu)" % [Salary.exact_amount(apres), demande_affichee(dialog, role)])
	check(Salary.input_weekly(salaire) == apres and duree.value == annees and not dialog.get_ok_button().disabled, "Le salaire prérempli suit la nouvelle demande, durée gardée")
	# Seuil sous le plancher : ni la demande affichée ni le champ ne descendent sous lui.
	app.bridge.model_changed.emit(modele_avec_demande(confirme, id, role, int(annees), minimum / 2))
	await process_frame
	check(demande_affichee(dialog, role) == Salary.exact_amount(minimum) and Salary.input_weekly(salaire) == minimum, "La demande n'est jamais sous le plancher")
	app.bridge.model_changed.emit(maj)
	await process_frame
	salaire.value += salaire.step
	var manuel := Salary.input_weekly(salaire)
	check(manuel != apres and manuel != avant, "La saisie manuelle diffère des deux demandes")
	app.bridge.model_changed.emit(confirme)
	await process_frame
	check(demande_affichee(dialog, role) == Salary.exact_amount(avant) and Salary.input_weekly(salaire) == manuel and duree.value == annees, "La demande affichée évolue en conservant la saisie manuelle et la durée")

func verifier_devis_perime(dialog: ConfirmationDialog, salaire: SpinBox, duree: SpinBox, id: String) -> bool:
	var confirme: Dictionary = app.model
	var perime := confirme.duplicate()
	var joueurs: Array = confirme.get("squad", []).duplicate()
	perime["squad"] = joueurs
	for index in joueurs.size():
		var joueur: Dictionary = joueurs[index]
		if str(joueur.get("id", "")) != id: continue
		var prolonge := joueur.duplicate(true)
		prolonge["contractEnd"] = int(joueur.contractEnd) + 2
		prolonge.renewal["available"] = false
		joueurs[index] = prolonge
		break
	# Rejoue sur le modèle Monde le retour reçu après une prolongation du directeur sportif.
	var offre_role := salaire.value
	salaire.value += -salaire.step if offre_role == salaire.max_value else salaire.step
	var personnalise := Vector2(salaire.value, duree.value)
	check(personnalise.x != offre_role, "Salaire personnalisé dans le brouillon")
	app.last_command = "snapshot"
	app.bridge.model_changed.emit(perime)
	await process_frame
	if not check(is_instance_valid(dialog) and dialog.visible, "Même dialogue quand le devis devient périmé"): return false
	if not check(dialog.get_ok_button().disabled and not salaire.editable and not duree.editable, "Le joueur prolongé par le staff ne peut plus signer l’ancien devis"): return false
	dialog.confirmed.emit()
	if not check(not app.waiting and app.last_command == "snapshot", "La confirmation du devis périmé ne part pas au moteur"): return false
	# Rétablit le dernier modèle réellement confirmé avant la signature testée avec le vrai moteur.
	app.bridge.model_changed.emit(confirme)
	await process_frame
	return check(not dialog.get_ok_button().disabled and salaire.editable and duree.editable and Vector2(salaire.value, duree.value) == personnalise, "Le brouillon personnalisé et sa durée sont conservés")
