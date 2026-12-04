extends SceneTree
## Feuille de match de la sélection « comme FM » (04/12/2026), dans le vrai jeu : sélectionneur seul en « Je fais moi-même ».
## Le jour du match, la feuille vide bloque « Jouer » et « Continuer » mène à l'onglet Feuille de match de la sélection ;
## chaque choix est enregistré par le moteur (compteur n/23) ; à 23, « Jouer » part. L'onglet est l'écran Composition du club
## (terrain, banc, candidats, glisser-déposer) paramétré pour la sélection, avec un réglage de feuille en deux choix propre à
## la sélection, et le Niveau des convoqués lisible (04/12/2026).
## CD_FEUILLE_SELECTION_CAPTURES=<dossier> (lancement fenêtré) : captures 1280×720 et 2560×1440 de la feuille partielle.

const Parcours = preload("helpers/contextual_flow.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")
const G = preload("res://ui/game_skin.gd")

var app: Control
var controles := 0
var echecs := 0

func _initialize() -> void:
	call_deferred("run")

func verifier(condition: bool, message: String) -> void:
	controles += 1
	if condition: return
	echecs += 1
	printerr(message)

func attendre_moteur() -> bool:
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite:
		await process_frame
	app.timer.stop()
	for i in 5: await process_frame
	var reponse: bool = not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok
	verifier(reponse, "Réponse du moteur : " + str(app.last_error))
	return reponse

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await attendre_moteur(): await tester()
	print("FEUILLE SELECTION %d controles, %d echec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(1 if echecs else 0)

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func tester() -> void:
	if not await Parcours.command_wait(app, self, verifier, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs", "feuille": "manuel"}): return
	if not await Parcours.settle_club_meetings(app, self, verifier): return
	# Première sélection libre qui joue (même choix que tests/feuille-selection.cjs).
	var today := str(app.model.meta.calendarToday)
	var libres := {}
	for job: Dictionary in app.model.international.get("jobs", []):
		if str(job.get("status", "")) != "en_place": libres[job.nation] = true
	var premier: Dictionary = {}
	for edition: Dictionary in app.model.international.get("editions", []):
		for f: Dictionary in edition.get("fixtures", []):
			if str(f.date) < today or f.get("result") != null or not (libres.has(f.get("homeId")) or libres.has(f.get("awayId"))): continue
			if premier.is_empty() or [str(f.date), str(f.id)] < [str(premier.date), str(premier.id)]: premier = f
	verifier(not premier.is_empty(), "Une sélection libre joue bientôt")
	if premier.is_empty(): return
	var nation: String = premier.homeId if libres.has(premier.homeId) else premier.awayId
	if not await Parcours.command_wait(app, self, verifier, "national_take_job", {"role": "nation", "nation": nation, "confirmed": true}): return
	verifier(app.model.get("meta", {}).get("feuilleMode") == "manuel", "Réglage « Je fais moi-même »")

	# « Continuer » jusqu'au jour du match de la sélection.
	for essai in 30:
		if not app.model.international.get("currentManagedFixture") == null: break
		if not await Parcours.command_wait(app, self, verifier, "advance_until_event", {"fromDate": str(app.model.meta.calendarToday)}): return
		var arret: Variant = app.model.get("meta", {}).get("advanceUntilEvent")
		print("Continuer : ", app.model.meta.calendarToday, " · ", arret.get("stop", {}).get("kind", "") if arret is Dictionary and arret.get("stop") is Dictionary else "")
	var match_du_jour: Variant = app.model.international.get("currentManagedFixture")
	verifier(match_du_jour is Dictionary, "Continuer mène au jour du match de la sélection")
	if not match_du_jour is Dictionary: return
	var statut: Dictionary = app.model.international.get("feuille", {})
	verifier(statut.get("complete") == false and int(statut.get("compte", -1)) == 0, "Jour du match : feuille toujours vide (le staff n'a rien écrit)")

	# Continuer (bouton rouge) mène à l'onglet Feuille de match de la sélection.
	app._navigate("Bureau")
	await process_frame
	var actions := ActionObligatoire.en_attente(app.model)
	verifier(not actions.is_empty() and str(actions[0].ouvrir) == "feuille_selection", "Feuille vide : l'action due est la feuille de la sélection")
	app.primary_action()
	for i in 5: await process_frame
	verifier(app.route == "Sélections" and str(app.management_ui.get("international_section", "")) == "sheet", "Continuer ouvre la Feuille de match de la sélection (" + app.route + ")")
	# Écran Composition du club pour la sélection : terrain (15 maillots), banc, candidats ; plus aucune liste déroulante.
	verifier(noeud("ImmersiveTactics") != null and noeud("NationalSheetRelay") != null, "Écran de composition du club ouvert pour la sélection")
	verifier(noeud("LineupSlot01") != null and noeud("LineupSlot15") != null and noeud("TacticsBench") != null and noeud("TacticsCandidateRows") != null, "Terrain, banc et candidats")
	verifier(noeud("NationalSheetSlot01") == null and app.root_content.find_children("*", "OptionButton", true, false).is_empty(), "Plus de listes déroulantes")
	verifier(noeud("TacticsTab1") == null and noeud("LineupRoles") == null and noeud("TacticsValidate") == null, "Consignes, rôles et validation du club masqués")
	# Réglage propre à la sélection : deux choix, « Je fais moi-même » actif.
	var moi := noeud("NationalSheetMode_manuel") as Button
	verifier(moi != null and moi.button_pressed and noeud("NationalSheetMode_vides") is Button and noeud("NationalSheetMode_staff") == null and noeud("FeuilleMode") == null, "Réglage en deux choix, « Je fais moi-même »")
	verifier(noeud("NationalSheetCount") != null and str(noeud("NationalSheetCount").get_meta("texte", "")) == "Feuille 0/23", "Compteur Feuille 0/23")
	# Niveau des convoqués lisible (plus de « ? ») ; un renfort non convoqué reste inconnu.
	var camp := {}
	for c: Dictionary in app.model.international.get("callups", []):
		if c.get("nation") == app.model.international.get("nation"):
			for id: String in c.get("playerIds", []): camp[id] = true
	var lisibles := 0
	for p: Dictionary in app.model.international.get("squad", []):
		if camp.has(p.id) and G.rating_text(p) != "?": lisibles += 1
	verifier(lisibles >= 23, "Niveau des convoqués lisible (%d)" % lisibles)
	# Fiche complète ouverte depuis la feuille (piste du marché, « ? ») : même Niveau que la feuille pour un convoqué ;
	# un joueur sans la marque du moteur reste « ? ».
	var FichePage: Script = load("res://ui/immersive08/fiche_page.gd")
	var vus := 0
	for p: Dictionary in app.model.international.get("squad", []):
		if not camp.has(p.id): continue
		var piste := {"id": p.id, "name": p.get("name", ""), "rating": null, "ratingRange": null, "knowledge": {"owned": false, "stage": "unobserved"}}
		var fiche: Dictionary = FichePage.convoque(app, piste)
		if G.rating_text(fiche) == G.rating_text(p) and G.rating_text(fiche) != "?": vus += 1
	verifier(vus >= 23, "Fiche ouverte depuis la feuille : Niveau du convoqué comme sur la feuille (%d)" % vus)
	verifier(FichePage.convoque(app, {"id": "inconnu-hors-selection", "rating": null}).get("rating") == null, "Fiche d'un autre joueur : Niveau inchangé")
	var jouer := noeud("NationalPlayMatch") as Button
	verifier(jouer != null and jouer.disabled and jouer.tooltip_text == "Feuille 0/23", "Feuille vide : Jouer inactif")

	# Dix choix, un clic sur la place puis un clic sur un candidat : enregistrés par le moteur, compteur 10/23.
	for slot in 10:
		(noeud("LineupSlot%02d" % (slot + 1)) as Button).pressed.emit()
		for i in 3: await process_frame
		var lignes := noeud("TacticsCandidateRows")
		var candidat: Button = null
		for ligne in lignes.get_children() if lignes != null else []:
			if ligne is Button and ligne.get_meta("eligible", false) and ligne.get("source_slot") == -1:
				candidat = ligne
				break
		verifier(candidat != null, "Un candidat proposé à la place %d" % (slot + 1))
		if candidat == null: return
		candidat.pressed.emit()
		if not await attendre_moteur(): return
	statut = app.model.international.get("feuille", {})
	verifier(int(statut.get("compte", -1)) == 10 and statut.get("complete") == false, "Dix choix enregistrés par le moteur")
	verifier(str(noeud("NationalSheetCount").get_meta("texte", "")) == "Feuille 10/23", "Compteur Feuille 10/23")
	# Cliqué-déposé : le n° 1 glissé vers une place du banc où il est permis.
	var premier_id := str(Array(statut.lineup)[0])
	var depart := noeud("LineupSlot01") as Button
	var donnees: Variant = depart.make_payload.call(premier_id, 0) if depart != null and depart.make_payload.is_valid() else null
	var arrivee: Button = null
	for index in range(15, 23):
		var bouton := noeud("LineupSlot%02d" % (index + 1)) as Button
		if bouton != null and Array(statut.reserves)[index - 15] == null and bouton._can_drop_data(Vector2.ZERO, donnees):
			arrivee = bouton
			break
	verifier(donnees != null and arrivee != null, "Une place du banc accepte le n° 1 glissé")
	if arrivee != null:
		arrivee._drop_data(Vector2.ZERO, donnees)
		if not await attendre_moteur(): return
		statut = app.model.international.get("feuille", {})
		verifier(Array(statut.lineup)[0] == null and premier_id in Array(statut.reserves) and int(statut.compte) == 10, "Glisser-déposer enregistré par le moteur")
		(noeud("LineupSlot01") as Button).pressed.emit()
		for i in 3: await process_frame
		var remis := noeud("TacticsCandidate_" + premier_id.validate_node_name()) as Button
		verifier(remis != null and remis.get_meta("eligible", false), "Le n° 1 reste proposé à sa place")
		if remis != null:
			remis.pressed.emit()
			if not await attendre_moteur(): return
			statut = app.model.international.get("feuille", {})
			verifier(Array(statut.lineup)[0] == premier_id and int(statut.compte) == 10, "Le n° 1 reposé au XV (échange, compteur inchangé)")
	jouer = noeud("NationalPlayMatch") as Button
	verifier(jouer != null and jouer.disabled and jouer.tooltip_text == "Feuille 10/23", "Feuille partielle : Jouer inactif")
	await mini_fiche_et_liberer()
	await captures()

	# Feuille de 23 (premier joueur libre à chaque place) : Jouer actif et le match part.
	var choix: Dictionary = app.model.international.choicesBySlot
	var pris := {}
	var feuille: Array = []
	for ids: Array in Array(choix.lineup) + Array(choix.reserves):
		var retenu: Variant = null
		for id: Variant in ids:
			if not pris.has(id):
				retenu = id
				break
		if retenu != null: pris[retenu] = true
		feuille.append(retenu)
	if not await Parcours.command_wait(app, self, verifier, "national_set_sheet", {"lineup": feuille.slice(0, 15), "reserves": feuille.slice(15)}): return
	for i in 5: await process_frame
	verifier(app.model.international.feuille.get("complete") == true, "Feuille complète")
	jouer = noeud("NationalPlayMatch") as Button
	verifier(jouer != null and not jouer.disabled, "Feuille complète : Jouer actif")
	if jouer == null or jouer.disabled: return
	jouer.pressed.emit()
	await process_frame
	verifier(app.last_command == "national_play_match", "Jouer lance le match de la sélection")
	if not await attendre_moteur(): return
	var apres: Variant = app.model.international.get("currentManagedFixture")
	verifier(not apres is Dictionary or apres.get("result") != null, "Match de la sélection joué")

## Mini-fiche joueur VISIBLE sur la feuille de la sélection (touche I sur un maillot, survol 0,5 s du (i) d'un candidat),
## et « Libérer » (Suppr) : fenêtre « LIBÉRER », fermée si l'écran est redessiné pendant qu'elle est ouverte.
func mini_fiche_et_liberer() -> void:
	var Carte: Script = load("res://ui/carte_joueur_survol.gd")
	var statut: Dictionary = app.model.international.get("feuille", {})
	var premier := str(Array(statut.lineup)[0])
	var maillot := noeud("LineupSlot01") as Button
	maillot.grab_focus()
	for i in 3: await process_frame
	await touche(KEY_I)
	var carte := root.find_child(Carte.NOM, true, false) as Control
	verifier(carte != null and carte.is_visible_in_tree() and str(carte.get_meta("player_id", "")) == premier, "Touche I sur le n° 1 : mini-fiche visible")
	(noeud("LineupSlot01") as Button).grab_focus()
	await touche(KEY_I)
	for i in 3: await process_frame
	carte = root.find_child(Carte.NOM, true, false) as Control
	verifier(carte == null or not carte.is_visible_in_tree(), "Touche I de nouveau : mini-fiche fermée")
	# Survol 0,5 s du (i) d'un candidat (place n° 2 choisie : sa liste de candidats).
	(noeud("LineupSlot02") as Button).pressed.emit()
	for i in 5: await process_frame
	var lignes := noeud("TacticsCandidateRows")
	var info: Control = null
	for trouve: Node in (lignes.find_children("CarteJoueurInfo_*", "Control", true, false) if lignes != null else []):
		if (trouve as Control).is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(root.size)).encloses((trouve as Control).get_global_rect()):
			info = trouve
			break
	verifier(info != null, "Candidat : bouton (i) visible")
	if info != null:
		await souris(Vector2(4, 4))
		await attendre_ms(100)
		await souris(info.get_global_rect().get_center())
		var limite := Time.get_ticks_msec() + 3000
		carte = null
		while Time.get_ticks_msec() < limite:
			carte = root.find_child(Carte.NOM, true, false) as Control
			if carte != null and not carte.is_queued_for_deletion(): break
			await process_frame
		verifier(carte != null and carte.is_visible_in_tree() and str(carte.get_meta("player_id", "")) == str(info.get_meta("carte_joueur", "")), "Survol 0,5 s du (i) d'un candidat : mini-fiche visible")
		await souris(Vector2(4, 4))
		await attendre_ms(300)
	# « Libérer » (Suppr sur le n° 1) : fenêtre « LIBÉRER » ; l'écran redessiné la ferme (pas de rappel sur un relais libéré).
	(noeud("LineupSlot01") as Button).grab_focus()
	for i in 3: await process_frame
	await touche(KEY_DELETE)
	var fenetre := root.find_child("LineupReleaseConfirm", true, false) as ConfirmationDialog
	verifier(fenetre != null and fenetre.visible and fenetre.get_ok_button().text == "LIBÉRER", "Suppr sur le n° 1 : fenêtre « LIBÉRER »")
	var quelconque: ConfirmationDialog = fenetre
	if quelconque == null:
		for enfant in app.get_children():
			if enfant is ConfirmationDialog and enfant.visible: quelconque = enfant
	if quelconque != null:
		app._render()
		for i in 5: await process_frame
		var orphelins := 0
		for n: Node in root.get_children():
			if str(n.name).contains(Carte.GUETTEUR) and not is_instance_valid(n.get("app")): orphelins += 1
		verifier(orphelins == 0, "Écran redessiné : guetteur de mini-fiche du relais libéré (%d restants)" % orphelins)
		verifier(not is_instance_valid(quelconque) or quelconque.is_queued_for_deletion() or not quelconque.visible, "Écran redessiné : la fenêtre « Libérer » se ferme")
		if is_instance_valid(quelconque): quelconque.queue_free()
	for i in 3: await process_frame
	statut = app.model.international.get("feuille", {})
	verifier(Array(statut.lineup)[0] == premier and int(statut.compte) == 10, "Feuille inchangée (rien libéré)")

func touche(code: Key) -> void:
	for appui in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = code
		evenement.pressed = appui
		root.push_input(evenement, true)
		await process_frame
	for i in 4: await process_frame

var _souris_avant := Vector2.ZERO
func souris(position: Vector2) -> void:
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = position
	mouvement.global_position = position
	mouvement.relative = position - _souris_avant
	_souris_avant = position
	root.push_input(mouvement)
	await process_frame

## Attente en horloge réelle (le délai de la carte ne dépend pas de la cadence d'images).
func attendre_ms(ms: int) -> void:
	var fin := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < fin: await process_frame

func captures() -> void:
	var dossier := OS.get_environment("CD_FEUILLE_SELECTION_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		DisplayServer.window_set_size(taille)
		root.size = taille
		for i in 20: await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		verifier(image.get_size() == taille, "Capture %dx%d (image %s)" % [taille.x, taille.y, str(image.get_size())])
		image.save_png(dossier.path_join("feuille-selection-%dx%d.png" % [taille.x, taille.y]))
		if taille.x == 1280:
			# Mini-fiche ouverte (touche I sur le n° 1).
			(noeud("LineupSlot01") as Button).grab_focus()
			for i in 3: await process_frame
			await touche(KEY_I)
			for i in 10: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(dossier.path_join("feuille-selection-minifiche-1280x720.png"))
			(noeud("LineupSlot01") as Button).grab_focus()
			await touche(KEY_I)
	root.size = Vector2i(1920, 1080)
	for i in 5: await process_frame
