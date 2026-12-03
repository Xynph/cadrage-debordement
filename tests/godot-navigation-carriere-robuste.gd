extends SceneTree
## Carrière Monde, commandes réelles. Les clics qui précèdent un accusé sont émis dans la même image.
const Flow = preload("helpers/contextual_flow.gd")
const Finance = preload("res://ui/immersive08/finance_canvas.gd")
const ClubMail = preload("res://ui/club_mail.gd")

var app: Control
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func attendre_moteur() -> void:
	while app.waiting or app.model.is_empty(): await process_frame
	await process_frame # Laisse reprendre la lecture mise en différé par la réponse.

func salaires() -> Button:
	app.management_ui[Finance.KEY] = "wages"
	app._navigate("Finances")
	var boutons: Array[Node] = app.body.find_children("FinancePlayer_*", "Button", true, false)
	check(not boutons.is_empty(), "Salaires · lien Voir le contrat")
	return null if boutons.is_empty() else boutons[0] as Button

func refus_et_relecture() -> void:
	app._navigate("Bureau")
	var contrat := salaires()
	if contrat == null: return
	check(app._command("club_sheet", {"club":"invalide"}), "Demande invalide envoyée au moteur")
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
	check(not app.navigation_controller._back.disabled, "Précédent est disponible dès la fermeture")
	app.connection_error = true
	contrat.pressed.emit()
	check(app.route == "Finances", "La coupure du moteur bloque toujours la lecture")
	app.connection_error = false
	contrat.pressed.emit()
	check(app.route == "Effectif" and app.management_ui.get("immersive_player_tab", -1) == 3, "Voir le contrat ouvre de nouveau la fiche")
	check(app.last_error == motif and motif in app._status_line_text(), "Motif conservé dans la ligne d’état")
	app.navigation_controller._travel(-1)
	check(app.route == "Finances", "Précédent rouvre les Salaires")

func fiches_differees(club: int) -> void:
	for quitter_salaires: bool in [true, false]:
		app._navigate("Préparation")
		check(app._command("club_sheet", {"club":club}), "Lecture du rapport adverse lancée")
		var contrat := salaires()
		if contrat == null: return
		contrat.pressed.emit()
		check(app.waiting and not app.navigation_controller._differee.is_empty() and app.route == "Finances", "Clic sur le contrat retenu en attendant le moteur")
		if quitter_salaires: app._navigate("Bureau")
		await attendre_moteur()
		check(app.bridge.last_response_ok, "Lecture adverse réussie")
		check(app.route == ("Bureau" if quitter_salaires else "Effectif"), "Bureau prioritaire si demandé, contrat ouvert si les Salaires restent choisis")

func retour_accueil() -> void:
	var mail_id := ""
	for mail: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
		if mail.get("status", "") != "nouveau": continue
		for choix: Dictionary in mail.get("reponses", []):
			if choix.get("id", "") == "consignes" and choix.get("disponible", false): mail_id = str(mail.id)
		if not mail_id.is_empty(): break
	check(not mail_id.is_empty(), "Courrier du plan adverse disponible la veille du match")
	if mail_id.is_empty(): return
	app._navigate("Réception")
	check(ClubMail.reply(app, mail_id, "consignes"), "Réponse Régler les consignes envoyée")
	app.pause_menu()
	var menu := app.find_child("ImmersivePauseMenu", false, false) as AcceptDialog
	check(menu != null and app.waiting, "Menu pause ouvert avant l’accusé")
	if menu == null: return
	menu.custom_action.emit("home")
	check(app.route == "Accueil", "Retour à l’Accueil accepté")
	await attendre_moteur()
	var recu: Dictionary = app.model.get("meta", {}).get("clubMailReply", {})
	check(app.bridge.last_response_ok and recu.get("choice") == "consignes" and recu.get("ouvrir", false), "Choix enregistré et ouverture demandée par le moteur")
	check(app.route == "Accueil", "La réponse au courrier laisse le joueur à l’Accueil")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre_moteur()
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
			await refus_et_relecture()
			await retour_accueil()
	print("NAVIGATION CARRIÈRE · ", failures.size(), " échec(s)")
	quit(0 if failures.is_empty() else 1)
