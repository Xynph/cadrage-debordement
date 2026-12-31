extends SceneTree
## Règle du courrier (ui/regle_courrier.gd), Godot réel + worker réel, carrière Monde (world-champ), CD_HARNAIS_COURRIER_LU=0 :
## - courrier non lu : Continuer et Espace ouvrent le plus ancien, un par appui, la date ne bouge pas ;
## - aucune avance (jour suivant, avance de plusieurs jours, nouvelle saison) tant qu'il en reste ;
## - un courrier à trancher bloque comme une action obligatoire, son échéance dit « aujourd'hui », Espace y ramène ;
## - Continuer s'arrête au jour où un courrier arrive : rien de non lu n'est jamais antérieur au jour atteint ;
## - la routine du jour (météo, pelouse, affluence…) se lit en un appui sur une page, tout autre courrier garde son arrêt ;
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
	await matin()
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

func lettre(numero: int, type: String, expediteur: String, sujet: String, corps: String, reponses: Array = []) -> Dictionary:
	return {"id": "mail-%d" % numero, "type": type, "categorie": "meteo" if type == "meteo" else "direction", "categorieLabel": "Club", "date": today(), "status": "info" if reponses.is_empty() else "nouveau",
		"arret": false, "nature": "routine", "expediteur": expediteur, "sujet": sujet, "corps": corps, "ecran": "Bureau", "joueur": null, "reponses": reponses}

## Page « courrier du matin » (ui/immersive08/reception_matin.gd) : la routine du jour lue en un appui, tout le reste un par un.
func matin() -> void:
	await tout_lire()
	var Matin = load("res://ui/immersive08/reception_matin.gd")
	var boite: Dictionary = app.model.clubLife.clubMail
	var garde: Array = boite.mails.duplicate(true)
	var facultative := [{"id": "operation", "libelle": "Opération", "disponible": true, "effets": ""}, {"id": "rien", "libelle": "Rien", "disponible": true, "effets": ""}]
	# Boîte du plus récent au plus ancien, comme celle du moteur.
	boite.mails = [
		lettre(990307, "echos_mercato", "La revue de presse du club", "Échos du mercato", "Ouverture.\n\n• Un joueur signe.\n• Un autre discute.\n• Un troisième part.\n\nFin."),
		lettre(990306, "renvoi_fin_saison", "Le président", "Ton poste se joue maintenant", "Il faut finir plus haut."),
		lettre(990305, "affluence", "Le responsable de la billetterie", "Une affluence honnête", "Le stade était bien garni.", facultative),
		lettre(990304, "souvenir", "Gabi, ton adjoint", "Il y a un an", "Tu t’en souviens ?"),
		lettre(990303, "pelouse", "Le responsable de la pelouse", "Le terrain est prêt", "La pelouse est belle."),
		lettre(990302, "type_inconnu", "Le staff", "Nouveau type", "Un type que la page ne connaît pas."),
		lettre(990301, "meteo", "Le staff technique", "Temps sec", "Rien à changer.", facultative)]
	app._navigate("Bureau")
	await settle()
	var date := today()
	check(Regle.compte(app) == 7, "Sept lettres retiennent le temps : %d" % Regle.compte(app))
	var ouvertures: Array = []
	var pages := 0
	while Regle.compte(app) > 0 and ouvertures.size() < 12:
		var avant := Regle.compte(app)
		await espace()
		var state: Dictionary = app.management_ui.reception
		ouvertures.append(str(state.selected))
		if Matin.ouverte(state):
			pages += 1
			check(avant - Regle.compte(app) == 4, "La page lit les quatre lettres de routine")
			check(app.root_content.find_child("InboxMatinTitre", true, false) != null, "Page à l'écran")
			var lignes: Array = app.root_content.find_children("InboxMatinLigne_*", "Button", true, false).map(func(b: Node): return str(b.get_meta("message_id")))
			lignes.sort()
			check(lignes == ["mail-990301", "mail-990303", "mail-990305", "mail-990307"], "Une ligne par lettre de routine, rien d'autre : " + str(lignes))
			check(Reception._messages(app).any(func(m: Dictionary): return str(m.id) == "mail-990305" and Reception.Reading.status(m, app.model).key == "todo"), "L'opération de la billetterie reste à traiter")
			# Chaque ligne s'ouvre en entier, et la page se retrouve d'un clic.
			(app.root_content.find_child("InboxMatinLigne_mail-990303", true, false) as Button).pressed.emit()
			await settle()
			check(str(app.management_ui.reception.selected) == "mail-990303" and not Matin.ouverte(app.management_ui.reception) and app.root_content.find_child("InboxTitle", true, false) != null, "Une ligne ouvre sa lettre")
			var retour := app.root_content.find_child("InboxMatinRetour", true, false) as Button
			check(retour != null, "Retour à la page")
			if retour != null:
				retour.pressed.emit()
				await settle()
				check(Matin.ouverte(app.management_ui.reception) and app.root_content.find_child("InboxMatinTitre", true, false) != null, "La page revient")
		else: check(avant - Regle.compte(app) == 1, "Une lettre hors routine se lit seule : " + str(state.selected))
	check(pages == 1 and ouvertures.size() == 4, "Une page et trois lettres seules : " + str(ouvertures))
	for seule: String in ["mail-990302", "mail-990304", "mail-990306"]: check(seule in ouvertures, "Arrêt propre : " + seule)
	check(today() == date, "Lire n'avance pas le temps")
	# Tour des championnats, article, arbitre et anniversaires (décision de Léo du 30/12/2026) : dans la page, sauf réponse attendue ;
	# séance, kiné, vidéo, plan adverse et entraîneurs gardent leur arrêt.
	for type: String in ["tour_championnats", "article", "arbitre", "anniversaire"]:
		var routine := lettre(1, type, "Le club", "Objet", "Texte", facultative)
		check(Matin.famille(app, {"id": "x", "day": date, "club_mail": routine}) == "routine", "Sur la page du matin : " + type)
		check(Matin.famille(app, {"id": "x", "day": date, "club_mail": routine.merged({"arret": true}, true)}) == "", "Réponse attendue, arrêt gardé : " + type)
	for type: String in ["seance_adjoint", "kine_bilan", "analyse_video", "analyste", "plan_adverse", "entraineur_avants", "entraineur_arrieres"]:
		check(Matin.famille(app, {"id": "x", "day": date, "club_mail": lettre(1, type, "Le staff", "Objet", "Texte", facultative)}) == "", "À part : " + type)
	# Réponse facultative (bilan du staff, 31/12/2026) : ni « À faire », ni date butoir, ni arrêt de Continuer.
	var bilan := {"id": "x", "day": date, "club_mail": lettre(1, "ds_staff", "Le directeur sportif", "Le staff : ce que j’ai réglé", "Texte", facultative).merged({"arret": false, "facultative": true, "nature": "action"}, true)}
	check(load("res://ui/immersive08/reception_reading.gd").status(bilan, app.model).key == "info", "Réponse facultative : rien à faire")
	check(load("res://ui/immersive08/reception_canvas.gd")._deadline(app, bilan) == "", "Réponse facultative : pas de date butoir")
	check(not Regle.exige_decision(app.model, bilan.club_mail), "Réponse facultative : Continuer n'attend pas")
	boite.mails = [lettre(990322, "article", "Le quotidien régional", "« Mission accomplie »", "Le journal titre ce matin.", facultative),
		lettre(990321, "anniversaire", "L'intendant", "C’est l’anniversaire d’un joueur", "Le gâteau est prêt.", facultative)]
	app._navigate("Bureau")
	await settle()
	await espace()
	check(Matin.ouverte(app.management_ui.reception) and Regle.compte(app) == 0, "Article et anniversaire lus en un appui")
	for id: String in ["mail-990321", "mail-990322"]:
		var ligne: Node = app.root_content.find_child("InboxMatinLigne_" + id, true, false)
		check(ligne != null and (ligne.find_child("InboxMatinExpediteur", true, false) as Label).text.ends_with("réponse possible"), "La ligne dit la réponse possible : " + id)
		check(Reception._messages(app).any(func(m: Dictionary): return str(m.id) == id and Reception.Reading.status(m, app.model).key == "todo"), "Reste à traiter : " + id)
	# Lettres du conseil : jamais dans la page, quel que soit leur type.
	for type: String in Regle.TOUJOURS_VUS + ["president", "defi_conseil", "defi_conseil_bilan", "investissements", "pret_actionnaire", "proprietaire_depart", "reprise_president"]:
		check(Matin.famille(app, {"id": "x", "day": date, "club_mail": lettre(1, type, "Le président", "Objet", "Texte")}) == "", "Lettre du conseil à part : " + type)
	# Actualités : l'homme du match et le XV de la journée sont de la routine ; un résultat, une blessure, le conseil jamais.
	for cas: Array in [["Homme du match : Jean Martin (9,3), Alder Fen XV.", true], ["XV de la 2e journée · Accession : aucun joueur de ton club.", true], ["Défaite : AFN 22 – 42 TWA.", false],
			["Jean Martin est blessé après la rencontre : 13 semaines d’indisponibilité.", false], ["Bilan de direction : -15 confiance.", false], ["Le conseil fixe le budget salaires à 18 700 € par semaine.", false]]:
		check(Matin.nouvelle({"id": "x", "text": cas[0]}) == cas[1] and not Matin.installation({"id": "x", "text": cas[0]}), "Routine ou non : " + str(cas[0]))
	# Accroche : la même au même jour, jamais deux fois tant que les autres n'ont pas servi, et une seule lettre s'ouvre sans page.
	var Memoire = load("res://ui/immersive08/reception_memoire.gd")
	var servies: Array = []
	for i in 8: servies.append(Memoire.accroche(app, "2031-01-%02d" % (i + 1), "essai", 8))
	check(servies.duplicate().reduce(func(a: Array, x: int): return a if x in a else a + [x], []).size() == 8, "Huit jours, huit accroches : " + str(servies))
	check(Memoire.accroche(app, "2031-01-03", "essai", 8) == servies[2] and Memoire.accroche(app, "2031-01-09", "essai", 8) == servies[0], "Stable au même jour, puis la plus ancienne")
	boite.mails = [lettre(990310, "pelouse", "Le responsable de la pelouse", "Le terrain est prêt", "La pelouse est belle.")]
	app._navigate("Bureau")
	await settle()
	await espace()
	check(not Matin.ouverte(app.management_ui.reception) and Regle.compte(app) == 0, "Une seule lettre de routine : pas de page")
	boite.mails = garde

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
