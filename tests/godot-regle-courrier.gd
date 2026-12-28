extends SceneTree
## Règle du courrier (ui/regle_courrier.gd), Godot réel + worker réel, carrière Monde (world-champ), CD_HARNAIS_COURRIER_LU=0 :
## - courrier non lu : Continuer et Espace ouvrent le plus ancien, un par appui, la date ne bouge pas ;
## - aucune avance (jour suivant, avance de plusieurs jours, nouvelle saison) tant qu'il en reste ;
## - un courrier à trancher bloque comme une action obligatoire, son échéance dit « aujourd'hui », Espace y ramène ;
## - Continuer s'arrête au jour où un courrier arrive : rien de non lu n'est jamais antérieur au jour atteint ;
## - le courrier d'avant la mise en place de la règle ne retient pas une carrière en cours.
## Imprime une ligne REGLE {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const Regle = preload("res://ui/regle_courrier.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 240000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func today() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func libelle() -> String:
	var label := app.primary_button.get_node_or_null("ContinueLabel") as Label
	return "" if label == null else label.text

func espace(garder_focus := false) -> void:
	if not garder_focus: root.gui_release_focus()
	for appui in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_SPACE
		event.physical_keycode = KEY_SPACE
		event.pressed = appui
		root.push_input(event)
	await settle(6)
	await wait_engine()

## Lit tout par Continuer, comme le joueur ; rend le nombre d'appuis.
func tout_lire() -> int:
	var appuis := 0
	var date := today()
	while Regle.compte(app) > 0 and appuis < 80:
		var attendu := str(Regle.non_lus(app)[0].id)
		app.primary_action()
		await settle()
		check(str(app.management_ui.reception.selected) == attendu and app.route == "Réception", "Continuer ouvre le plus ancien non lu")
		appuis += 1
	check(Regle.compte(app) == 0, "Tout est lu après " + str(appuis) + " appuis")
	check(today() == date, "Lire n'avance pas le temps")
	return appuis

## Répond à tout ce qui exige une décision (première réponse possible).
func tout_trancher() -> void:
	for essai in 20:
		var ids: Array = Regle.decisions(app.model)
		if ids.is_empty(): return
		var mail: Dictionary = {}
		for item: Dictionary in ClubMail.mails(app.model):
			if str(item.id) == str(ids[0]): mail = item
		if mail.is_empty():
			await command("calendar_mail_decide", {"id": str(ids[0]), "choice": "keep"})
			continue
		for reponse: Dictionary in mail.reponses:
			if reponse.disponible:
				await command("club_mail_reply", {"id": str(mail.id), "choice": str(reponse.id)})
				break

## Un entretien en attente retient aussi « Continuer » (28/12/2026) : décliné, comme depuis son courrier.
func decliner_entretiens() -> void:
	for action: Dictionary in app.actions_obligatoires():
		if action.type == "entretien": await command("scene_invitation_close", {"id": str(action.id).trim_prefix("invitation:"), "dismiss": true})

func run() -> void:
	root.size = Vector2i(1600, 900)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle()
	await non_lu()
	await decision()
	await avance()
	await ancienne_carriere()
	print("REGLE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func non_lu() -> void:
	var attente: Array = Regle.non_lus(app)
	check(attente.size() >= 2, "Du courrier non lu à l'ouverture de la carrière : %d" % attente.size())
	if attente.size() < 2: return
	for i in range(1, attente.size()):
		check(not Reception._plus_recent(attente[i - 1], attente[i]), "Du plus ancien au plus récent")
	check(libelle() == "MESSAGES" and app.primary_text() == "MESSAGES", "Le bouton dit MESSAGES : " + libelle())
	var date := today()
	for commande: Array in [["advance_day", {"fromDate": date}], ["advance_until_event", {"fromDate": date}], ["next_season", {"confirmed": true}]]:
		app._navigate("Bureau")
		app.management_ui.reception.marks.erase(str(attente[0].id))
		check(not app._command(commande[0], commande[1]), "Avance refusée avec du non lu · " + str(commande[0]))
		await wait_engine()
		check(today() == date and app.route == "Réception", "Le courrier s'ouvre à la place · " + str(commande[0]))
	app.management_ui.reception.marks.erase(str(attente[0].id))
	app.next_day_action()
	await wait_engine()
	check(today() == date, "Ctrl+J n'avance pas avec du non lu")
	app.management_ui.reception.marks.erase(str(attente[0].id))
	app.management_ui.reception.marks.erase(str(attente[1].id))
	app._navigate("Bureau")
	await settle()
	var premier := str(Regle.non_lus(app)[0].id)
	await espace()
	check(str(app.management_ui.reception.selected) == premier, "Espace ouvre le plus ancien non lu")
	var second := str(Regle.non_lus(app)[0].id) if Regle.compte(app) > 0 else ""
	await espace()
	check(not second.is_empty() and str(app.management_ui.reception.selected) == second and second != premier, "Espace suivant : le courrier suivant")
	check(today() == date, "Espace n'avance pas le temps")
	# Après un clic sur une ligne de la boîte (elle garde le focus), Espace lit encore le suivant.
	app.management_ui.reception.marks.erase(str(attente[0].id))
	app.management_ui.reception.marks.erase(str(attente[1].id))
	app._navigate("Réception")
	await settle()
	var lignes: Array = app.root_content.find_children("*", "Button", true, false).filter(func(b: Node): return b.has_meta("message_id") and b.is_visible_in_tree())
	check(not lignes.is_empty(), "Une ligne de courrier à l'écran")
	if not lignes.is_empty() and Regle.compte(app) > 0:
		(lignes[0] as Button).grab_focus()
		var attendu := str(Regle.non_lus(app)[0].id)
		await espace(true)
		check(str(app.management_ui.reception.selected) == attendu, "Espace sur une ligne ciblée à la souris : le plus ancien non lu")
	await tout_lire()

## Courrier à trancher posé dans le modèle (le refus précède tout envoi au moteur).
func decision() -> void:
	var date := today()
	var boite: Dictionary = app.model.clubLife.clubMail
	var garde: Array = boite.mails.duplicate(true)
	boite.mails = [{"id": "mail-990100", "type": "discipline", "categorie": "direction", "categorieLabel": "Direction", "date": date, "status": "nouveau", "arret": true, "nature": "action",
		"expediteur": "La commission", "sujet": "Amende à régler", "corps": "La commission attend ta réponse.", "ecran": "Bureau", "joueur": null,
		"reponses": [{"id": "accepter", "libelle": "Accepter", "disponible": true, "effets": ""}, {"id": "appel", "libelle": "Faire appel", "disponible": true, "effets": ""}]}]
	app._navigate("Bureau")
	await settle()
	await tout_lire()
	check(app.actions_obligatoires().any(func(a: Dictionary): return str(a.id) == "mail-990100" and str(a.type) == "courrier"), "Décision comptée comme action obligatoire")
	app._navigate("Bureau")
	await settle()
	check(libelle() == "ACTION À FAIRE", "Bouton rouge quand tout est lu et qu'une décision attend : " + libelle())
	var messages: Array = Reception._messages(app).filter(func(m: Dictionary): return str(m.id) == "mail-990100")
	check(messages.size() == 1 and Reception._deadline(app, messages[0]) == "aujourd'hui", "Échéance « aujourd'hui »")
	# Courrier sur l'adversaire du prochain match : l'échéance est ce match, jamais une date qui le suit.
	var prochain: Dictionary = load("res://guide/gabi_semaine.gd").prochain_match(app.model)
	if not prochain.is_empty():
		var adverse: Dictionary = prochain.away if str(prochain.home.id) == str(app.model.club.id) else prochain.home
		var veille := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(str(prochain.date).left(10) + "T00:00:00")) - 86400)
		var match_vise: String = Reception._match_vise(app, {"date": veille, "club": adverse.id})
		check(match_vise == str(prochain.date).left(10), "Courrier d'arbitre : à répondre avant le match (%s)" % match_vise)
		check(Reception._match_vise(app, {"date": str(prochain.date).left(10).replace(str(prochain.date).left(4), "2099"), "club": adverse.id}).is_empty(), "Courrier d'après ce match : échéance ordinaire")
		check(Reception._match_vise(app, {"date": veille, "club": app.model.club.id}).is_empty(), "Courrier sur notre club : échéance ordinaire")
	for commande: Array in [["advance_day", {"fromDate": date}], ["advance_until_event", {"fromDate": date}]]:
		app._navigate("Bureau")
		check(not app._command(commande[0], commande[1]), "Pas de lendemain avant la décision · " + str(commande[0]))
		await wait_engine()
	app._navigate("Bureau")
	await settle()
	await espace()
	check(str(app.management_ui.reception.selected) == "mail-990100" and app.route == "Réception" and today() == date, "Espace ramène au courrier à trancher : %s %s %s non lus %d bouton %s" % [app.management_ui.reception.selected, app.route, today(), Regle.compte(app), libelle()])
	# Aucune réponse possible : jamais un blocage sans issue.
	for reponse: Dictionary in boite.mails[0].reponses: reponse.disponible = false
	check(Regle.decisions(app.model).is_empty(), "Sans réponse possible, rien ne bloque")
	boite.mails = garde

func avance() -> void:
	var depart := today()
	for tour in 6:
		await tout_lire()
		await tout_trancher()
		await Flow.settle_club_meetings(app, self, check)
		await decliner_entretiens()
		app._navigate("Bureau")
		await settle()
		await tout_lire()
		var date := today()
		var daily: Dictionary = app._daily_progression()
		if str(daily.get("command", "")) != "advance_until_event" or not app.actions_obligatoires().is_empty(): break
		app.primary_action()
		await wait_engine()
		check(today() >= date, "Continuer avance une fois tout lu")
		for message: Dictionary in Regle.non_lus(app):
			check(Reception._day(message) == today(), "L'avance s'arrête au jour où le courrier arrive : %s reçu le %s, jour %s" % [str(message.get("subject", message.id)), Reception._day(message), today()])
	check(today() > depart, "Le temps a avancé : actions %s ; décisions %s ; non lus %d ; commande %s" % [app.actions_obligatoires().map(func(x: Dictionary): return str(x.type) + ":" + str(x.id)), Regle.decisions(app.model), Regle.compte(app), app._daily_progression().get("command", "")])

func ancienne_carriere() -> void:
	await tout_lire()
	var date := today()
	var boite: Dictionary = app.model.clubLife.clubMail
	var veille := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date + "T12:00:00") - 86400)
	var ancien := {"id": "mail-990200", "type": "kine_bilan", "categorie": "infirmerie", "categorieLabel": "Médical", "date": veille, "status": "info", "arret": false, "nature": "routine",
		"expediteur": "Le kiné du club", "sujet": "Bilan", "corps": "Bilan.", "ecran": "Effectif", "joueur": null, "reponses": []}
	boite.mails.push_front(ancien)
	# Carrière en cours qui rencontre la règle aujourd'hui.
	var Memoire = load("res://ui/immersive08/reception_memoire.gd")
	var carriere: Dictionary = Memoire._carriere(app)
	check(not carriere.is_empty(), "Mémoire de la Réception active")
	carriere.regle = date
	check(Regle.compte(app) == 0, "Courrier d'avant la règle : ne retient pas le temps")
	ancien.date = date
	check(Regle.compte(app) == 1, "Courrier du jour : retient le temps")
	boite.mails.erase(ancien)
