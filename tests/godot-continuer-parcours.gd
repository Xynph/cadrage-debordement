extends SceneTree
## Parcours de « Continuer » dans le vrai jeu (Godot réel + worker réel, carrière Monde) : du 13/07 au premier jour de match,
## chaque clic arrive là où `ui/continuer_arrivee.gd` l'a décidé ; le bouton garde son libellé fixe, sans flèche ni destination ;
## l'arrivée varie (plusieurs écrans, jamais un écran inconnu de la table) ; un arrêt obligatoire n'est jamais détourné.
## CD_CONTINUER_CLUBS=<ids séparés par des virgules> : clubs parcourus l'un après l'autre dans le même processus (défaut 29,7,102,55,77,13,41,17 : les « graines » de la
## vérification) ; CD_CONTINUER_CLUB=<id> pour un seul club (la répartition d'ensemble n'est alors pas jugée).
## CD_CONTINUER_ARRIVEES=<fichier> : écrit les arrivées ordinaires de ces clubs ; tests/godot-continuer.cjs partage les huit clubs entre
## deux jeux simultanés et juge la répartition sur les huit réunis. CD_CONTINUER_BALAYAGE=0 : pas de balayage des écrans (fait par l'autre jeu).
## CD_CONTINUER_SEQUENCE=<fichier> : écrit la suite des arrivées (comparaison entre deux lancements : même sauvegarde, même suite).
## Accord de Léo via le directeur, 30/11/2026. Vitesse maximale : aucune attente en temps réel.
const Flow = preload("helpers/contextual_flow.gd")
const Arrivee = preload("res://ui/continuer_arrivee.gd")
const MAX_CLICS := 60
## Clics de plus après le match du jour : la variété se mesure sur un parcours assez long (création → match → clics après).
const POST_MATCH := 10
var app: Control
var table: Array = []
var suite: Array = []
var tirages: Array = []
var ordinaires: Array = []
var club := 102
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	return not app.waiting

func command(id: String, payload: Dictionary = {}) -> bool:
	if not app._command(id, payload):
		check(false, "Commande acceptée · " + id)
		return false
	await wait_idle()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

## Textes « rien à voir » (écran vide) visibles à l'écran : un écran d'arrivée tiré ne doit en montrer aucun.
const TEXTES_VIDES := ["Aucun résultat", "Aucun fait sportif", "Infirmerie vide", "Pas encore de classement", "Aucune offre", "Aucun message", "Aucun courrier", "Aucune rencontre", "Aucun joueur"]
func textes_vides() -> Array:
	var trouves: Array = []
	for noeud: Node in app.find_children("*", "Label", true, false):
		var etiquette := noeud as Label
		if etiquette == null or not etiquette.is_visible_in_tree(): continue
		for vide: String in TEXTES_VIDES:
			# Le Calendrier garde son encart de classement même fermé : son contenu neuf est l'affiche, pas le classement.
			if app.route == "Calendrier" and vide == "Pas encore de classement": continue
			if etiquette.text.contains(vide): trouves.append(etiquette.text)
	return trouves

## Tous les boutons qui reprennent l'action principale (Continuer de la barre et ses doublons dans les écrans).
func boutons_continuer() -> Array[Button]:
	var out: Array[Button] = []
	for noeud: Node in app.find_children("*", "Button", true, false):
		var bouton := noeud as Button
		if bouton == null or not bouton.is_visible_in_tree(): continue
		for connexion: Dictionary in bouton.pressed.get_connections():
			if connexion.callable == Callable(app, "primary_action"):
				out.append(bouton)
				break
	return out

## Avance ordinaire : « CONTINUER » seul, ni flèche dans le texte ni icône flèche, sur TOUS les écrans ; arrêt obligatoire :
## le nom de l'écran (« AVANT-MATCH → »). Parcourt les écrans qui portent un doublon de Continuer.
func balayage(etat: String) -> void:
	var trouves := 0
	for route: String in ["Bureau", "Classements", "Calendrier", "Rivalités", "Préparation", "Effectif", "Réception", "Finances"]:
		app._navigate(route)
		await settle(3)
		var nom: String = app.continue_name()
		for bouton: Button in boutons_continuer():
			trouves += 1
			var textes: Array[String] = [bouton.text]
			for etiquette: Node in bouton.find_children("*", "Label", true, false): textes.append((etiquette as Label).text)
			if nom.is_empty():
				check(bouton.icon == null, "%s · %s · %s : aucune icône flèche sur un Continuer ordinaire" % [etat, route, bouton.name])
				check(bouton.text.to_upper() == "CONTINUER", "%s · %s · %s : texte « CONTINUER » seul (« %s »)" % [etat, route, bouton.name, bouton.text])
				for texte: String in textes:
					check(not texte.contains("→") and (not texte.to_upper().contains("CONTINUER") or texte.to_upper() == "CONTINUER"), "%s · %s · %s : « CONTINUER » seul, sans flèche (« %s »)" % [etat, route, bouton.name, texte])
			else:
				check(bouton.text.to_upper().begins_with(nom) or bouton.text.to_upper().contains(nom), "%s · %s · %s : le bouton nomme « %s » (« %s »)" % [etat, route, bouton.name, nom, bouton.text])
	check(trouves >= 3, "%s : au moins 3 boutons Continuer repérés sur les écrans (%d)" % [etat, trouves])
	# Le jour de match, les boutons qui mènent au même écran portent le même nom que la barre.
	if etat == "jour de match":
		for paire: Array in [["Bureau", "OfficePreparationAction", "PRÉPARATION"], ["Classements", "CompetitionPrepareMatch", "PRÉPARATION"], ["Calendrier", "CompetitionFixturePrepare", "PRÉPARATION"], ["Préparation", "PreparationGoMatch", "AVANT-MATCH"]]:
			app._navigate(paire[0])
			await settle(3)
			var doublon := app.find_child(paire[1], true, false) as Button
			if doublon != null and doublon.is_visible_in_tree():
				# Bureau C2 : la porte « Préparation » du XV est une ligne cliquable dont le nom est dessiné (texte vide, nom accessible).
				var nom_bouton := doublon.text if not doublon.text.is_empty() else doublon.accessibility_name
				check(nom_bouton.to_upper().begins_with(paire[2]) and app.continue_name() == paire[2], "Jour de match · %s · %s : même nom que la barre (« %s » / « %s »)" % [paire[0], paire[1], nom_bouton, app.continue_name()])

## Des clics sur « Continuer » jusqu'au jour de match (`jusqu_au_match`) ou pour un nombre de clics donné.
func parcours(limite: int, jusqu_au_match: bool) -> void:
	for clic in limite:
		await Flow.settle_club_meetings(app, self, check)
		# Jour d'amical : confié au staff, le parcours vise le match officiel.
		if Flow.friendly_day(app.model):
			await Flow.pass_friendly(app, self, check)
			await Flow.settle_club_meetings(app, self, check)
		var cadence: Dictionary = app.model.get("meta", {}).get("calendarCadence", {})
		if (jusqu_au_match and cadence.get("matchReady", false)) or not cadence.get("canAdvance", false): break
		var bouton := app.find_child("ImmersiveContinue", true, false) as Button
		# MESSAGES (le temps qui défile, L2 ; accord du directeur, 04/12/2026) : l'appui ouvre vraiment la Réception, sans avancer,
		# puis « CONTINUER » revient ; tous les contrôles ci-dessous s'appliquent ensuite comme à tout autre arrêt.
		var etiquette_messages := bouton.find_child("ContinueLabel", true, false) as Label if bouton != null else null
		if etiquette_messages != null and etiquette_messages.text == "MESSAGES":
			var jour_messages := str(app.model.meta.get("calendarToday", ""))
			app.primary_action()
			await settle(3)
			check(app.route == "Réception" and str(app.model.meta.get("calendarToday", "")) == jour_messages, "MESSAGES ouvre la Réception sans avancer (" + app.route + ")")
			bouton = app.find_child("ImmersiveContinue", true, false) as Button
			var apres := bouton.find_child("ContinueLabel", true, false) as Label if bouton != null else null
			check(apres != null and apres.text == "CONTINUER", "Après MESSAGES, « CONTINUER » revient (" + (apres.text if apres != null else "?") + ")")
		check(bouton != null and bouton.text == "CONTINUER" and not bouton.disabled, "Bouton « CONTINUER » pour une avance ordinaire (" + (bouton.text if bouton != null else "absent") + ")")
		var etiquette := bouton.find_child("ContinueLabel", true, false) as Label if bouton != null else null
		var pastille := bouton.find_child("ContinueHint", true, false) as Label if bouton != null else null
		check(etiquette != null and etiquette.text == "CONTINUER" and pastille != null and not pastille.text.contains("→") and not pastille.text.contains("Courrier de match"), "Libellé « Continuer » sans destination (%s / %s)" % [etiquette.text if etiquette != null else "?", pastille.text if pastille != null else "?"])
		check(bouton != null and not bouton.tooltip_text.contains("Prochain arrêt") and not bouton.tooltip_text.contains("→"), "Info-bulle sans destination : " + (bouton.tooltip_text if bouton != null else ""))
		var date_avant := str(app.model.meta.get("calendarToday", ""))
		var route_avant: String = app.route
		app.primary_action()
		await wait_idle()
		if is_instance_valid(app.continue_progress): app.continue_progress.dismiss()
		await settle(2)
		var date_apres := str(app.model.meta.get("calendarToday", ""))
		var arret: Dictionary = app.model.meta.get("advanceUntilEvent", {}).get("stop", {}) if app.model.meta.get("advanceUntilEvent") is Dictionary else {}
		var obligatoire: bool = Arrivee.obligatoire(app.model)
		print("CD_ARRIVEE ", JSON.stringify({"du": date_avant, "au": date_apres, "arret": str(arret.get("kind", "")) + "/" + str(arret.get("type", "")), "ecran": app.route, "obligatoire": obligatoire, "raison": str(app.get_meta(Arrivee.META_RAISON, "")), "candidats": app.get_meta(Arrivee.META_CANDIDATS, []), "detail": str(arret.get("detail", "")).left(70)}))
		suite.append(date_apres + " " + str(arret.get("kind", "")) + " " + app.route)
		check(date_apres >= date_avant, "Continuer ne recule jamais le calendrier (" + date_avant + " → " + date_apres + ")")
		check(app.route in table or app.route in ["Bureau", "Préparation", "Match", "Réception", "Composition", "Classements", "Recrutement", "Formation", "Centre", "Club", "Presse", "Finances", "Effectif", "infirmerie", "fiche"], "Écran d'arrivée connu : " + app.route)
		# Tirage varié : seulement un arrêt ni obligatoire ni imposé par le moteur (courrier, « à noter », écran désigné) ; chaque arrivée est une destination de la table.
		var libre: bool = str(app.get_meta(Arrivee.META_RAISON, "")) == "libre"
		if libre and app.route != "Bureau":
			check(app.route in table or app.route in ["Formation", "Club", "Calendrier", "Recrutement", "Effectif", "Presse", "Finances", "Classements"], "Arrivée tirée : une destination de la table ou le sujet du courrier (" + app.route + ")")
			tirages.append(app.route)
		# Arrivée ordinaire : ni arrêt obligatoire ni arrêt imposé par le moteur (courrier prioritaire, écran désigné).
		if libre: ordinaires.append(app.route)
		# Jamais un écran vide : l'écran où l'on arrive par tirage ne montre aucun des textes « rien à voir ».
		if libre and app.route != "Bureau":
			await settle(3)
			var vides := textes_vides()
			check(vides.is_empty(), "Écran d'arrivée sans rien de neuf (%s, %s) : %s" % [app.route, str(arret.get("kind", "")), str(vides)])
		# Un arrêt obligatoire n'est jamais détourné : rendez-vous / décision / entretien => la scène ou La reprise s'ouvre.
		if str(arret.get("kind", "")) in ["rendez_vous", "decision", "conversation"]:
			check(obligatoire, "Arrêt obligatoire reconnu : " + str(arret.get("kind", "")))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	for ligne: Dictionary in Arrivee.DESTINATIONS: table.append(str(ligne.route))
	var clubs := (OS.get_environment("CD_CONTINUER_CLUBS") if not OS.get_environment("CD_CONTINUER_CLUBS").is_empty() else OS.get_environment("CD_CONTINUER_CLUB") if not OS.get_environment("CD_CONTINUER_CLUB").is_empty() else "29,7,102,55,77,13,41,17").split(",")
	var tous: Array = []
	var premier := OS.get_environment("CD_CONTINUER_BALAYAGE") != "0"
	for identifiant: String in clubs:
		club = int(identifiant)
		suite = []
		tirages = []
		ordinaires = []
		for cle: String in [Arrivee.META_DERNIER, Arrivee.META_SERIE_BUREAU, Arrivee.META_RAISON]:
			if app.has_meta(cle): app.remove_meta(cle)
		await un_club(premier)
		premier = false
		tous.append_array(ordinaires)
		var part_club := float(ordinaires.count("Bureau")) / maxf(1.0, float(ordinaires.size()))
		print("CD_ARRIVEE_VARIETE ", JSON.stringify({"club": club, "clics": suite.size(), "ordinaires": ordinaires, "part_bureau": part_club, "tirages": tirages}))
		check(suite.size() >= 8, "Parcours assez long pour juger la variété (%d clics, club %d)" % [suite.size(), club])
		var sortie := OS.get_environment("CD_CONTINUER_SEQUENCE")
		if not sortie.is_empty() and clubs.size() == 1:
			var fichier := FileAccess.open(sortie, FileAccess.WRITE)
			if fichier != null: fichier.store_string("
".join(suite))
	# Variété (décision de Léo via le directeur, 30/11/2026), comme dans Football Manager : après Continuer, le Bureau environ une
	# fois sur deux (entre 40 % et 60 % des arrivées ordinaires sur l'ensemble des clubs), la Réception au plus 45 % des
	# arrivées occasionnelles, au moins cinq écrans occasionnels différents et au moins 25 % des clics ailleurs qu'au Bureau ou
	# à la Réception. En dessous de six clubs, le test ne juge pas la répartition (l'échantillon est trop court : les mesures varient d'un lancement à l'autre).
	var autres := {}
	for ecran: String in tous:
		if ecran != "Bureau": autres[ecran] = true
	var part_bureau := float(tous.count("Bureau")) / maxf(1.0, float(tous.size()))
	print("CD_ARRIVEE_REPARTITION ", JSON.stringify({"clubs": clubs, "arrivees": tous.size(), "part_bureau": part_bureau, "autres": autres.keys()}))
	var occasionnelles := tous.filter(func(e: String): return e != "Bureau")
	var part_reception := float(occasionnelles.count("Réception")) / maxf(1.0, float(occasionnelles.size()))
	var ailleurs := occasionnelles.filter(func(e: String): return e != "Réception")
	var part_ailleurs := float(ailleurs.size()) / maxf(1.0, float(tous.size()))
	print("CD_ARRIVEE_REPARTITION2 ", JSON.stringify({"reception_dans_occasionnelles": part_reception, "ailleurs_dans_tous": part_ailleurs}))
	var arrivees := OS.get_environment("CD_CONTINUER_ARRIVEES")
	if not arrivees.is_empty():
		var releve := FileAccess.open(arrivees, FileAccess.WRITE)
		check(releve != null, "Relevé des arrivées écrit")
		if releve != null: releve.store_string(JSON.stringify(tous))
	if clubs.size() >= 6:
		check(part_bureau >= 0.4 and part_bureau <= 0.6, "Bureau : %.0f %% des %d arrivées ordinaires (entre 40 %% et 60 %%)" % [part_bureau * 100.0, tous.size()])
		check(part_reception <= 0.45, "Réception : %.0f %% des %d arrivées occasionnelles (≤ 45 %%)" % [part_reception * 100.0, occasionnelles.size()])
		check(autres.size() >= 5, "Au moins 5 écrans occasionnels différents : %s" % str(autres.keys()))
		check(part_ailleurs >= 0.25, "Au moins 25 %% des clics ailleurs qu'au Bureau ou à la Réception : %.0f %%" % [part_ailleurs * 100.0])
	finish()

## Huit carrières de suite dans le même profil atteignent la limite des copies de sécurité (8) : le joueur les supprime, le test aussi.
func vider_copies() -> void:
	var dossier := str(app.model.get("meta", {}).get("dataDir", "")).path_join("Copies-securite")
	if dossier.length() <= "Copies-securite".length() + 1 or not DirAccess.dir_exists_absolute(dossier): return
	for sous: String in DirAccess.get_directories_at(dossier): supprimer_dossier(dossier.path_join(sous))

func supprimer_dossier(chemin: String) -> void:
	for sous: String in DirAccess.get_directories_at(chemin): supprimer_dossier(chemin.path_join(sous))
	for fichier: String in DirAccess.get_files_at(chemin): DirAccess.remove_absolute(chemin.path_join(fichier))
	DirAccess.remove_absolute(chemin)

## Un club : carrière neuve, clics jusqu'au match, match joué, clics après (et match suivant si le calendrier est serré).
func un_club(avec_balayage: bool) -> void:
	vider_copies()
	await command("new_career", {"mode": "world-champ", "club": club, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Bureau")
	await settle()
	if avec_balayage: await balayage("ordinaire")
	await parcours(MAX_CLICS, true)
	if app.model.meta.get("calendarCadence", {}).get("matchReady", false):
		check(app.continue_name() == "PRÉPARATION", "Jour de match : le bouton nomme la préparation (" + app.continue_name() + ")")
		if avec_balayage: await balayage("jour de match")
		# Le match est joué (délégué, résultat validé), puis dix clics de plus : la variété se mesure aussi après le match.
		check(await Flow.play_to_result(app, self, check), "Match du jour joué jusqu'au résultat")
		await Flow.settle_club_meetings(app, self, check)
		app._navigate("Bureau")
		await settle()
		await parcours(POST_MATCH, true)
		# Calendrier serré (club 29 : match toutes les semaines) : le match suivant est joué aussi, puis dix clics de plus.
		if app.model.meta.get("calendarCadence", {}).get("matchReady", false):
			check(await Flow.play_to_result(app, self, check), "Deuxième match joué jusqu'au résultat")
			await Flow.settle_club_meetings(app, self, check)
			app._navigate("Bureau")
			await settle()
			await parcours(POST_MATCH, true)

func finish() -> void:
	if failures.is_empty(): print("Parcours de Continuer · %d contrôles réussis" % checks)
	else: printerr("Parcours de Continuer · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
