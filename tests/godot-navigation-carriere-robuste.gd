extends SceneTree
## Carrière Monde, commandes réelles. Les clics qui précèdent un accusé sont émis dans la même image.
const Flow = preload("helpers/contextual_flow.gd")
const Finance = preload("res://ui/immersive08/finance_canvas.gd")

signal lecture_differee_declenchee

var app: Control
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func attendre_moteur() -> void:
	while app.waiting: await process_frame
	await process_frame # Laisse reprendre la lecture mise en différé par la réponse.

func salaires() -> Button:
	app.management_ui[Finance.KEY] = "wages"
	app._navigate("Finances")
	var boutons: Array[Node] = app.body.find_children("FinancePlayer_*", "Button", true, false)
	check(not boutons.is_empty(), "Salaires · lien Voir le contrat")
	return null if boutons.is_empty() else boutons[0] as Button

func coupure_et_avis_de_refus() -> void:
	app._navigate("Bureau")
	var contrat := salaires()
	if contrat == null: return
	await process_frame # La coque inscrit les Salaires dans l’historique en différé.
	app.connection_error = true
	contrat.pressed.emit()
	check(app.route == "Finances", "La coupure du moteur bloque toujours la lecture")
	app.connection_error = false
	contrat.pressed.emit()
	check(app.route == "Effectif" and app.management_ui.get("immersive_player_tab", -1) == 3, "Voir le contrat ouvre l’onglet du contrat")
	check(not app.navigation_controller._back.disabled, "Précédent est disponible depuis le contrat")
	app.navigation_controller._travel(-1)
	check(app.route == "Finances", "Précédent rouvre les Salaires")
	var envoyee: bool = app._command("club_sheet", {"club":"invalide"})
	check(envoyee, "Demande invalide envoyée au moteur")
	if not envoyee: return
	await attendre_moteur()
	var motif: String = app.last_error
	check(not app.bridge.last_response_ok and not motif.is_empty(), "Motif de refus du moteur reçu")
	var avis: AcceptDialog
	for enfant: Node in app.get_children():
		if enfant is AcceptDialog and enfant.visible and enfant.title == "Ta décision n'a pas été appliquée":
			avis = enfant
			break
	check(avis != null and app.navigation_controller._blocked(), "Avis de refus modal avant fermeture")
	if avis == null: return
	avis.get_ok_button().pressed.emit()
	check(app.last_error == motif and motif in app._status_line_text(), "Motif conservé dans la ligne d’état")

func fiches_differees(club: int) -> void:
	for quitter_salaires: bool in [true, false]:
		var lectures: int = app.bridge.sent_commands.count("club_sheet")
		if quitter_salaires:
			app._navigate("Préparation")
			# L'écran a programmé sa demande. Notre signal la suit dans la même file, avant l'accusé du pont.
			call_deferred("emit_signal", "lecture_differee_declenchee")
			await lecture_differee_declenchee
		else:
			# Le premier rejeu a rempli le cache. Une nouvelle lecture indépendante suffit à tenir le moteur occupé.
			app._command("club_sheet", {"club":club})
		var lancee: bool = app.waiting and app.last_command == "club_sheet" and app.bridge.sent_commands.count("club_sheet") == lectures + 1
		check(lancee, "Une seule lecture du rapport adverse lancée")
		if not lancee: return
		var contrat := salaires()
		if contrat == null: return
		contrat.pressed.emit()
		check(app.waiting and not app.navigation_controller._differee.is_empty() and app.route == "Finances", "Clic sur le contrat retenu en attendant le moteur")
		if quitter_salaires: app._navigate("Bureau")
		await attendre_moteur()
		check(app.bridge.last_response_ok, "Lecture adverse réussie")
		check(app.route == ("Bureau" if quitter_salaires else "Effectif"), "Bureau prioritaire si demandé, contrat ouvert si les Salaires restent choisis")

func fiche_differee_annulee_par_onglet(club: int) -> void:
	app._navigate("Finances")
	var classement := app.root_content.find_child("FinanceTab_clubs", true, false) as Button
	check(classement != null and not classement.disabled, "Onglet Classement accessible")
	if classement == null or classement.disabled: return
	classement.pressed.emit()
	var lien: Button
	var club_du_manager := str(int(app.model.club.id))
	for bouton: Button in app.body.find_children("FinanceClubName*", "Button", true, false):
		if str(bouton.get_meta("entity_id", "")) != club_du_manager:
			lien = bouton
			break
	var tresorerie := app.root_content.find_child("FinanceTab_cash", true, false) as Button
	check(lien != null and not lien.disabled and tresorerie != null and not tresorerie.disabled, "Lien d’un club adverse et onglet Trésorerie accessibles")
	if lien == null or lien.disabled or tresorerie == null or tresorerie.disabled: return
	var lancee: bool = app._command("club_sheet", {"club":club})
	check(lancee, "Lecture moteur en cours à l’ouverture du classement financier")
	if not lancee: return
	lien.pressed.emit()
	check(app.waiting and not app.navigation_controller._differee.is_empty() and app.route == "Finances", "Fiche club retenue pendant la lecture moteur")
	tresorerie.pressed.emit()
	check(app.navigation_controller._differee.is_empty(), "Trésorerie annule immédiatement l’ouverture différée")
	await attendre_moteur()
	check(app.bridge.last_response_ok and app.route == "Finances" and app.management_ui.get(Finance.KEY) == "cash", "La réponse moteur laisse Trésorerie affichée")

func ouvrir_courrier_consignes() -> String:
	var mail_id := ""
	for mail: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
		if mail.get("status", "") != "nouveau": continue
		for choix: Dictionary in mail.get("reponses", []):
			if choix.get("id", "") == "consignes" and choix.get("disponible", false): mail_id = str(mail.id)
		if not mail_id.is_empty(): break
	check(not mail_id.is_empty(), "Courrier du plan adverse disponible la veille du match")
	if mail_id.is_empty(): return ""
	app._reset_reception(mail_id)
	app._navigate("Réception")
	var selectionnee: bool = app.management_ui.get("reception", {}).get("selected") == mail_id
	check(selectionnee, "Le courrier auquel on répond est affiché")
	return mail_id if selectionnee else ""

func repondre_consignes() -> bool:
	var reponse := app.root_content.find_child("InboxClubMailReply_consignes", true, false) as Button
	check(reponse != null and not reponse.disabled, "Bouton Régler les consignes disponible")
	if reponse == null or reponse.disabled: return false
	reponse.pressed.emit()
	var envoyee: bool = app.waiting and app.last_command == "club_mail_reply"
	check(envoyee, "Réponse Régler les consignes envoyée")
	return envoyee

func verifier_reponse_consignes(mail_id: String) -> void:
	var recu: Dictionary = app.model.get("meta", {}).get("clubMailReply", {})
	check(app.bridge.last_response_ok and recu.get("id") == mail_id and recu.get("choice") == "consignes" and recu.get("ouvrir", false), "Choix enregistré et ouverture demandée par le moteur")

func autre_courrier() -> void:
	var mail_id := ouvrir_courrier_consignes()
	if mail_id.is_empty(): return
	var autre: Button
	var autre_id := ""
	for ligne: Button in app.root_content.find_children("*", "Button", true, false):
		var id := str(ligne.get_meta("message_id", ""))
		if not id.is_empty() and id != mail_id and ligne.is_visible_in_tree() and not ligne.disabled:
			autre = ligne
			autre_id = id
			break
	check(autre != null, "Autre courrier disponible en Réception")
	if autre == null or not repondre_consignes(): return
	autre.pressed.emit()
	check(app.waiting and app.management_ui.reception.selected == autre_id, "Autre courrier ouvert avant l’accusé")
	await attendre_moteur()
	verifier_reponse_consignes(mail_id)
	check(app.route == "Réception" and app.management_ui.reception.selected == autre_id, "Le nouveau courrier garde sa place à la réponse")

func retour_accueil() -> void:
	var mail_id := ouvrir_courrier_consignes()
	if mail_id.is_empty() or not repondre_consignes(): return
	app.pause_menu()
	var menu := app.find_child("ImmersivePauseMenu", false, false) as AcceptDialog
	check(menu != null and app.waiting, "Menu pause ouvert avant l’accusé")
	if menu == null: return
	menu.custom_action.emit("home")
	check(app.route == "Accueil", "Retour à l’Accueil accepté")
	await attendre_moteur()
	verifier_reponse_consignes(mail_id)
	check(app.route == "Accueil", "La réponse au courrier laisse le joueur à l’Accueil")

## Réponse depuis la file « À faire » : le courrier suivant s'ouvre au clic, le Plan de jeu s'ouvre quand même à l'accusé.
func file_a_faire() -> void:
	var mail_id := ouvrir_courrier_consignes()
	if mail_id.is_empty(): return
	app.management_ui.reception.activity_filter = "todo"
	app._render()
	check(app.management_ui.reception.selected == mail_id, "Courrier du plan adverse affiché dans « À faire »")
	if not repondre_consignes(): return
	check(app.management_ui.reception.get("selected") != mail_id, "La file ouvre le courrier suivant avant l’accusé")
	await attendre_moteur()
	verifier_reponse_consignes(mail_id)
	check(app.route == "Plan de jeu", "« Régler les consignes » depuis « À faire » ouvre le Plan de jeu · " + app.route)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre_moteur()
	check(app.bridge.last_response_ok and not app.model.is_empty(), "Premier modèle du moteur reçu")
	if not failures.is_empty():
		quit(1)
		return
	var sauvegarde := FileAccess.get_file_as_string(OS.get_environment("CD_NAVIGATION_CARRIERE"))
	check(not sauvegarde.is_empty(), "Sauvegarde préparée en Monde")
	check(app._command("import", {"text":sauvegarde}), "Chargement de la carrière Monde la veille")
	await attendre_moteur()
	check(app.bridge.last_response_ok and app._has_career(), "Carrière Monde reçue")
	var pret := false
	if app._has_career(): pret = await Flow.settle_club_meetings(app, self, check)
	if pret:
		var prochain: Variant = app.model.get("next")
		check(prochain is Dictionary, "Match prévu dans la carrière")
		if prochain is Dictionary:
			var club := int(prochain.away.id if prochain.home.id == app.model.club.id else prochain.home.id)
			await fiches_differees(club)
			await fiche_differee_annulee_par_onglet(club)
			await autre_courrier()
			await retour_accueil()
			await file_a_faire()
			await coupure_et_avis_de_refus()
	print("NAVIGATION CARRIÈRE · ", failures.size(), " échec(s)")
	quit(0 if failures.is_empty() else 1)
