extends SceneTree
## Réception (demande de Léo du 05/12/2026), carrière Monde world-champ, départ « veille » :
## 1) un courrier ouvert passe en lu tout de suite, dans tous les filtres ; sous « Non lus » il reste à sa place jusqu'au
##    changement de filtre ou d'écran, puis disparaît ; un courrier à décision ouvert est lu mais reste « À faire » ;
## 3) les marques (lu, favori) survivent à quitter-relancer et à « Mes carrières », jamais à une sauvegarde plus
##    ancienne pour les jours suivants ni à une nouvelle carrière ; un fichier de marques abîmé ne bloque rien ;
## 2) la liste va strictement du plus récent au plus ancien (jour puis heure) : plus de bloc épinglé au-dessus.
## Imprime une ligne LUSORDRE {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const BarreTemps = preload("res://ui/barre_temps.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func reception() -> Variant: return app.Immersive.Reception

func row_ids() -> Array:
	var ids := []
	for node in app.root_content.find_children("*", "Button", true, false):
		if node.has_meta("message_id"): ids.append(str(node.get_meta("message_id")))
	return ids

func row(id: String) -> Button:
	for node in app.root_content.find_children("*", "Button", true, false):
		if node.has_meta("message_id") and str(node.get_meta("message_id")) == id: return node
	return null

func press(name: String) -> void:
	var button: Button = app.root_content.find_child(name, true, false)
	check(button != null, "Bouton " + name)
	if button != null: button.pressed.emit()
	await settle()

func is_read(id: String) -> bool:
	return reception()._state(app).marks.get(id, {}).get("read", false)

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	# Quelques jours de calendrier : courriers sur plusieurs jours, dont au moins un qui attend une réponse.
	for day in 8:
		var waiting := false
		for item: Dictionary in ClubMail.mails(app.model):
			if ClubMail.awaiting(app.model, item): waiting = true
		var days := {}
		for message: Dictionary in reception()._messages(app):
			if not reception()._day(message).is_empty(): days[reception()._day(message)] = true
		if waiting and days.size() >= 3: break
		# Jour de match : on joue la rencontre (déléguée) avant de continuer.
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if not await Flow.play_to_result(app, self, check): break
			await Flow.settle_club_meetings(app, self, check)
			continue
		await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	app._reset_reception()
	app.management_ui.reception.marks = {}
	app._navigate("Réception", false)
	await settle()
	await ordre()
	heures_moteur()
	heures_jamais_futures()
	ordre_arrivee_selections()
	await non_lus()
	await persistance()
	finish()

## 2) Ordre : jour puis heure, du plus récent au plus ancien ; aucun en-tête « à traiter » épinglé.
func ordre() -> void:
	var order: Array = reception().display_order(app)
	# Courriers de sélection : réunis en une ligne « Sélections » à la date du plus récent (tests/godot-reception-liste-a).
	var dated := order.filter(func(message: Dictionary): return not reception()._day(message).is_empty() and not message.has("international_event"))
	check(dated.size() >= 4, "Plusieurs courriers datés (%d)" % dated.size())
	var previous := {}
	var ok := true
	for message: Dictionary in dated:
		if not previous.is_empty():
			var key_prev: String = reception()._day(previous) + " " + str(previous.get("hour", ""))
			var key: String = reception()._day(message) + " " + str(message.get("hour", ""))
			if key > key_prev: ok = false; printerr("ordre : ", key, " après ", key_prev)
		previous = message
	check(ok, "Liste strictement du plus récent au plus ancien (jour puis heure)")
	# Les courriers sans date ne passent jamais devant un courrier daté.
	var first_undated := order.find_custom(func(message: Dictionary): return reception()._day(message).is_empty())
	var last_dated := -1
	for index in order.size():
		if not reception()._day(order[index]).is_empty(): last_dated = index
	check(first_undated < 0 or first_undated > last_dated, "Courriers sans date après les courriers datés")
	# Le dernier arrivé en tête de la liste affichée.
	var shown := row_ids()
	check(not shown.is_empty() and not dated.is_empty() and shown[0] == str(dated[0].id), "Dernier arrivé tout en haut de la liste")
	var labels := []
	for node in app.root_content.find_children("*", "Label", true, false): labels.append(str(node.text))
	check(not labels.any(func(text: String): return "TRAITER EN PRIORIT" in text.to_upper()), "Plus de bloc « à traiter en priorité » épinglé")

## Défaut de Léo (07/12/2026, « la Réception calcule ses propres heures ») : un courrier du club porte dans la Réception
## (liste et lettre) l'heure du moteur (`meta.horloge.courriers`, horloge.cjs), la même que la fenêtre TRAITEMENT et que
## celle sur laquelle s'arrête l'horloge de la barre ; jamais une heure recalculée par l'écran.
func heures_moteur() -> void:
	var heures: Dictionary = app.model.get("meta", {}).get("horloge", {}).get("courriers", {})
	check(not heures.is_empty(), "Heures des courriers du club fournies par le moteur")
	var compares := 0
	var ecarts: Array = []
	for message: Dictionary in reception()._messages(app):
		if not message.has("club_mail") or not heures.has(str(message.id)): continue
		compares += 1
		if str(message.get("hour", "")) != str(heures[str(message.id)]):
			ecarts.append("%s %s : Réception %s, moteur %s" % [message.id, reception()._day(message), message.get("hour", ""), heures[str(message.id)]])
	check(compares >= 3, "Plusieurs courriers du club horodatés (%d)" % compares)
	if not ecarts.is_empty(): printerr("heures : ", ecarts.slice(0, 5))
	check(ecarts.is_empty(), "Réception à l'heure du moteur pour chaque courrier du club (%d écarts sur %d)" % [ecarts.size(), compares])
	# L'heure affichée sur la ligne de la liste est bien celle-là.
	var lignes := 0
	for node in app.root_content.find_children("*", "Button", true, false):
		if not node.has_meta("message_id") or not heures.has(str(node.get_meta("message_id"))): continue
		var etiquette := node.find_child("InboxRowHour", true, false) as Label
		if etiquette == null: continue
		lignes += 1
		check(etiquette.text == str(heures[str(node.get_meta("message_id"))]), "Ligne %s à l'heure du moteur (%s / %s)" % [node.get_meta("message_id"), etiquette.text, heures[str(node.get_meta("message_id"))]])
	check(lignes >= 1, "Au moins une ligne de courrier du club avec son heure")

## Défaut de Léo (07/12/2026) : aucun courrier sans heure du moteur n'est daté avant le début de journée du moteur
## (09:00, horloge.json) ni, le jour même, après l'heure montrée par la barre du haut.
func heures_jamais_futures() -> void:
	var barre := BarreTemps.heure_du_modele(app.model)
	check(barre.length() == 5, "Horloge de la barre (%s)" % barre)
	var heures: Dictionary = app.model.get("meta", {}).get("horloge", {}).get("courriers", {})
	var ecarts: Array = []
	var vus := 0
	for message: Dictionary in reception()._messages(app):
		var jour: String = reception()._day(message)
		if jour.is_empty(): continue
		var heure := str(message.get("hour", ""))
		var moteur := message.has("club_mail") and heures.has(str(message.id))
		if jour == aujourd_hui() and heure > barre: ecarts.append("%s %s après la barre %s" % [message.id, heure, barre])
		if moteur: continue
		vus += 1
		if heure < "09:00" and not (jour == aujourd_hui() and heure == barre): ecarts.append("%s %s avant 09:00" % [message.id, heure])
	if not ecarts.is_empty(): printerr("heures futures : ", ecarts.slice(0, 6))
	check(vus >= 1, "Courriers datés sans heure du moteur (%d)" % vus)
	check(ecarts.is_empty(), "Aucune heure avant 09:00 ni après la barre (%d écarts)" % ecarts.size())

## Défaut reproduit (club 102, graine 4242, nommé sélectionneur des USA le 15/07) : « Mandat international confirmé »
## à 09:19 puis les offres reçues AVANT lui affichées après (14:07, 17:07). Courriers de sélection du jour posés comme
## le moteur les donne (international-native.cjs : du plus récent au plus ancien) ; heures et liste suivent l'arrivée.
func ordre_arrivee_selections() -> void:
	var avant: Variant = app.model.get("international")
	var jour := aujourd_hui()
	var annee := jour.left(4)
	var recus := [ # ordre d'arrivée : offres annoncées, puis la nomination
		{"id":"national-offer/%s/USA" % annee, "kind":"international_job", "title":"Offre : USA", "body":"Offre.", "date":jour, "action":"national_job", "nation":"USA"},
		{"id":"national-offer/%s/TGA" % annee, "kind":"international_job", "title":"Offre : Tonga", "body":"Offre.", "date":jour, "action":"national_job", "nation":"TGA"},
		{"id":"national-offer/%s/FJI" % annee, "kind":"international_job", "title":"Offre : Fidji", "body":"Offre.", "date":jour, "action":"national_job", "nation":"FJI"},
		{"id":"national-job/%s/0/USA" % jour, "kind":"international_job", "title":"Mandat international confirmé", "body":"Mandat.", "date":jour, "action":"international", "nation":"USA"},
	]
	var international: Dictionary = avant.duplicate(true) if avant is Dictionary else {"role":"club"}
	var mail: Array = recus.duplicate(true)
	mail.reverse()
	international.mail = mail + (international.get("mail", []) if international.get("mail") is Array else [])
	app.model.international = international
	var messages: Array = reception()._messages(app).filter(func(message: Dictionary): return message.has("international_event") and str(message.international_event.get("id", "")) in recus.map(func(r: Dictionary): return r.id))
	var ordre: Array = reception()._display_order(app, messages, {}).items.map(func(message: Dictionary): return str(message.international_event.id))
	var attendu: Array = recus.map(func(r: Dictionary): return r.id)
	attendu.reverse()
	if ordre != attendu: printerr("ordre sélections : ", ordre, " / attendu ", attendu, " / heures ", messages.map(func(message: Dictionary): return str(message.international_event.id) + " " + str(message.get("hour", ""))))
	check(ordre == attendu, "Courriers de sélection du jour du plus récent au plus ancien, dans leur ordre d'arrivée")
	var heures_ok := true
	for index in range(1, recus.size()):
		var plus_tot: Dictionary = messages.filter(func(message: Dictionary): return message.international_event.id == recus[index - 1].id)[0]
		var plus_tard: Dictionary = messages.filter(func(message: Dictionary): return message.international_event.id == recus[index].id)[0]
		if str(plus_tard.get("hour", "")) < str(plus_tot.get("hour", "")): heures_ok = false
	check(heures_ok, "Heure d'un courrier de sélection jamais avant celle d'un courrier arrivé plus tôt")
	if avant is Dictionary: app.model.international = avant
	else: app.model.erase("international")

## 1) Lu au clic, y compris sous « Non lus ».
func non_lus() -> void:
	await press("InboxFolder1")
	var state: Dictionary = reception()._state(app)
	check(int(state.folder) == 1, "Filtre « Non lus » actif")
	var visible := row_ids()
	check(visible.size() >= 2, "Plusieurs non lus visibles (%d)" % visible.size())
	var todo_id := ""
	var info_id := ""
	for message: Dictionary in reception()._messages(app):
		if not str(message.id) in visible: continue
		var key: String = Reading.status(message, app.model).key
		if key == "todo" and todo_id.is_empty(): todo_id = str(message.id)
		elif key == "info" and info_id.is_empty(): info_id = str(message.id)
	check(not info_id.is_empty(), "Un courrier d'information non lu")
	var before: int = reception().unread(app)
	var line := row(info_id)
	check(line != null, "Ligne du courrier d'information")
	if line != null: line.pressed.emit()
	await settle()
	check(is_read(info_id), "Ouvert sous « Non lus » : lu tout de suite")
	check(reception().unread(app) == before - 1, "Compteur des non lus à jour (%d → %d)" % [before, reception().unread(app)])
	check(info_id in row_ids(), "La ligne reste à sa place tant qu'on ne change pas de filtre")
	if not todo_id.is_empty():
		var task := row(todo_id)
		if task != null: task.pressed.emit()
		await settle()
		check(is_read(todo_id), "Courrier à décision ouvert : lu")
		for message: Dictionary in reception()._messages(app):
			if str(message.id) == todo_id: check(Reading.status(message, app.model).key == "todo", "Courrier à décision : toujours « À faire »")
	# Changement de filtre : les courriers lus quittent « Non lus ».
	await press("InboxFolder0")
	await press("InboxFolder1")
	check(not info_id in row_ids(), "Après changement de filtre, le courrier lu n'est plus dans « Non lus »")
	# Changement d'écran : idem.
	var other := ""
	for id: String in row_ids():
		if id != info_id: other = id; break
	if not other.is_empty():
		var again := row(other)
		if again != null: again.pressed.emit()
		await settle()
		check(other in row_ids(), "Second courrier lu, encore affiché")
		app._navigate("Bureau", false)
		await settle()
		app._navigate("Réception", false)
		await settle()
		check(not other in row_ids(), "Après un changement d'écran, il n'est plus dans « Non lus »")
	# « Tous » : la ligne lue ne porte plus la marque non lue.
	await press("InboxActivity_info")
	var tous := row(info_id)
	check(tous != null and not str(tous.accessibility_name).begins_with("Non lu"), "Sous « À savoir » : marqué lu")

func finish() -> void:
	print("LUSORDRE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func aujourd_hui() -> String: return str(app.model.get("meta", {}).get("calendarToday", "")).left(10)

func etat() -> Dictionary: return reception()._state(app)

## Marques de la session par contenu de courrier (clé de la mémoire).
func marques_par_cle() -> Dictionary:
	var result := {}
	var marks: Dictionary = etat().marks
	for message: Dictionary in reception()._messages(app):
		var mark: Dictionary = marks.get(message.id, {})
		result[Memoire.cle(message)] = [mark.get("read", false), mark.get("favorite", false), mark.get("archived", false)]
	return result

func avancer(jours: int) -> void:
	var fait := 0
	for essai in jours * 3:
		if fait >= jours: break
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if not await Flow.play_to_result(app, self, check): return
		else:
			await command("advance_day", {"fromDate": app.model.meta.calendarToday})
			fait += 1
		await Flow.settle_club_meetings(app, self, check)

func quitter() -> void:
	app.closing = true
	app.bridge.stop()
	app.queue_free()
	var until := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < until: await process_frame

func lancer() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func bouton_app(name: String) -> bool:
	var button := app.find_child(name, true, false) as Button
	if button == null or button.disabled: return false
	button.pressed.emit()
	return true

func memoire_disque() -> Dictionary:
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_GODOT_DATA_DIR").path_join(Memoire.FICHIER)))
	return lu if lu is Dictionary else {}

## 3) Mémoire des marques entre deux lancements (fichier à part dans le profil de test jetable).
func persistance() -> void:
	var dossier := OS.get_environment("CD_GODOT_DATA_DIR")
	check(not dossier.is_empty() and dossier.contains("rl27-courriers-lus-ordre-"), "Profil de test jetable")
	if dossier.is_empty(): return
	app._navigate("Réception", false)
	await settle()
	var marks: Dictionary = etat().marks
	var favori := {}
	var laisse := {}
	for message: Dictionary in reception()._messages(app):
		if marks.get(message.id, {}).get("read", false) or message.id == etat().selected: continue
		if favori.is_empty(): favori = message
		elif laisse.is_empty(): laisse = message
	check(not favori.is_empty() and not laisse.is_empty(), "Deux courriers non lus pour la mémoire")
	if favori.is_empty() or laisse.is_empty(): return
	reception()._mark_members(etat(), favori, "favorite", true)
	app._render()
	await settle()
	var avant := marques_par_cle()
	var lus_avant: int = avant.values().filter(func(m: Array): return m[0]).size()
	var jour0 := aujourd_hui()
	var sauvegarde := str(app.model.get("meta", {}).get("dataDir", dossier)).path_join("donnees.json")
	check(FileAccess.file_exists(dossier.path_join(Memoire.FICHIER)), "Fichier de marques écrit à part")
	var copie := dossier.path_join("rl27-courriers-sauvegarde-jour0.json")
	check(DirAccess.copy_absolute(sauvegarde, copie) == OK, "Copie de la sauvegarde du jour")
	# Quitter puis relancer : mêmes marques.
	await quitter()
	await lancer()
	check(app._has_career() and aujourd_hui() == jour0, "Relance : même carrière, même jour (%s)" % aujourd_hui())
	var apres := marques_par_cle()
	var communs: Array = avant.keys().filter(func(cle: String): return apres.has(cle))
	check(communs.size() >= avant.size() - 2, "Relance : mêmes courriers (%d/%d)" % [communs.size(), avant.size()])
	check(communs.all(func(cle: String): return apres[cle] == avant[cle]), "Relance : lus, favoris et archives retrouvés")
	check(apres.values().filter(func(m: Array): return m[0]).size() == lus_avant, "Relance : même nombre de lus (%d)" % lus_avant)
	check(apres.get(Memoire.cle(favori), [false, false])[1], "Relance : favori retrouvé")
	check(not apres.get(Memoire.cle(laisse), [true])[0], "Relance : un courrier non lu reste non lu")
	# Jours suivants lus et mis en favori, puis la sauvegarde du jour rouverte.
	await avancer(2)
	app._navigate("Réception", false)
	await settle()
	var suivants: Array[String] = []
	for message: Dictionary in reception()._messages(app):
		if reception()._day(message) <= jour0: continue
		suivants.append(Memoire.cle(message))
		reception()._mark_members(etat(), message, "read", true)
		reception()._mark_members(etat(), message, "favorite", true)
	app._render()
	await settle()
	check(suivants.size() >= 1, "Courriers des jours suivants (%d)" % suivants.size())
	check(suivants.any(func(cle: String): return memoire_disque().get("carrieres", {}).values().any(func(c: Dictionary): return c.marques.has(cle))), "Marques des jours suivants enregistrées")
	await quitter()
	check(DirAccess.copy_absolute(copie, sauvegarde) == OK, "Sauvegarde plus ancienne remise")
	await lancer()
	# La sauvegarde sur disque peut retarder d'un jour sur l'écran : l'essentiel est que la date recule.
	check(app._has_career() and aujourd_hui() <= jour0, "Sauvegarde plus ancienne rouverte (%s, copie du %s)" % [aujourd_hui(), jour0])
	var rouvert := aujourd_hui()
	var restes := 0
	for carriere: Dictionary in memoire_disque().get("carrieres", {}).values():
		restes += suivants.filter(func(cle: String): return carriere.marques.has(cle)).size()
	check(restes == 0, "Marques des jours qui n'ont pas eu lieu oubliées (%d)" % restes)
	if not reception()._day(favori).is_empty() and reception()._day(favori) <= rouvert: check(marques_par_cle().get(Memoire.cle(favori), [false, false])[1], "Sauvegarde plus ancienne : favori d'un jour déjà passé gardé")
	await Flow.settle_club_meetings(app, self, check)
	await avancer(2)
	var herites := 0
	for message: Dictionary in reception()._messages(app):
		if reception()._day(message) <= rouvert: continue
		var mark: Dictionary = etat().marks.get(message.id, {})
		if mark.get("read", false) or mark.get("favorite", false) or mark.get("archived", false): herites += 1
	check(herites == 0, "Partie rejouée : aucun nouveau courrier déjà lu, favori ou archivé (%d)" % herites)
	# Mes carrières : nouvelle carrière sans aucune marque, puis la première rouverte avec les siennes.
	var premiere := marques_par_cle()
	app.open_career_slots()
	await wait_engine()
	check(bouton_app("CareerSlotsNew"), "Mes carrières : Nouvelle carrière")
	await wait_engine()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Réception", false)
	await settle()
	var marquees: int = etat().marks.values().filter(func(m: Dictionary): return m.get("read", false) or m.get("favorite", false) or m.get("archived", false)).size()
	check(marquees == 0, "Nouvelle carrière : aucune marque héritée (%d)" % marquees)
	app.open_career_slots()
	await wait_engine()
	var rangees: Array = app.bridge.career_slots.get("saved", [])
	var ouverte: bool = rangees.size() == 1 and bouton_app("CareerSlotsOpen_" + str(rangees[0].get("id", "")))
	check(ouverte, "Mes carrières : la première se rouvre")
	await wait_engine()
	var rouverte := marques_par_cle()
	var retrouves: int = premiere.keys().filter(func(cle: String): return rouverte.has(cle) and rouverte[cle] == premiere[cle]).size()
	check(retrouves >= premiere.size() - 2 and rouverte.get(Memoire.cle(favori), [false, false])[1], "Charger : marques de la carrière retrouvées (%d/%d)" % [retrouves, premiere.size()])
	# Fichier de marques abîmé : la partie se charge, la Réception s'affiche.
	await quitter()
	var abime := FileAccess.open(dossier.path_join(Memoire.FICHIER), FileAccess.WRITE)
	abime.store_string("{abîmé")
	abime.close()
	await lancer()
	check(app._has_career(), "Fichier abîmé : la carrière se charge")
	app._navigate("Réception", false)
	await settle()
	check(app.root_content.find_child("ImmersiveInbox", true, false) != null, "Fichier abîmé : Réception affichée")
	check(FileAccess.file_exists(dossier.path_join(Memoire.ABIME)), "Fichier abîmé gardé de côté, rien d'effacé")
