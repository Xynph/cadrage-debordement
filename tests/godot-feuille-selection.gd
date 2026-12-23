extends SceneTree
## Feuille de match de la sélection « comme FM » (04/12/2026), dans le vrai jeu : sélectionneur seul en « Je fais moi-même ».
## Le jour du match, la feuille vide bloque « Jouer » et « Continuer » mène à l'onglet Feuille de match de la sélection ;
## chaque choix est enregistré par le moteur (compteur n/23) ; à 23, « Jouer » part. L'onglet est l'écran Composition du club
## (terrain, banc, candidats, glisser-déposer) paramétré pour la sélection, avec un réglage de feuille en deux choix propre à
## la sélection, et le Niveau des convoqués lisible (04/12/2026).
## CD_FEUILLE_SELECTION_CAPTURES=<dossier> (lancement fenêtré) : captures 1280×720, 1920×1080 et 2560×1440 de la feuille
## partielle puis de la proposition du staff.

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
	print("ECHEC : ", message)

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
	# Première sélection libre qui joue (même choix que tests/feuille-selection.cjs). Avant-saison : à partir de l'ouverture
	# (meta.preseason.opening, date de la carrière internationale), où le sélectionneur seul arrive au premier Continuer.
	var today := str(app.model.meta.preseason.get("opening", app.model.meta.calendarToday)) if app.model.meta.get("preseason") is Dictionary else str(app.model.meta.calendarToday)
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
	verifier(app.model.international.get("role") == "nation", "Sélectionneur seul (%s)" % str(app.model.international.get("role")))

	# « Continuer » jusqu'au jour du match de la sélection.
	for essai in 30:
		if not app.model.international.get("currentManagedFixture") == null: break
		if not await Parcours.command_wait(app, self, verifier, "advance_until_event", {"fromDate": str(app.model.meta.calendarToday)}): return
		var arret: Variant = app.model.get("meta", {}).get("advanceUntilEvent")
		print("Continuer : ", app.model.meta.calendarToday, " · ", arret.get("stop", {}).get("kind", "") if arret is Dictionary and arret.get("stop") is Dictionary else "")
	var match_du_jour: Variant = app.model.international.get("currentManagedFixture")
	verifier(match_du_jour is Dictionary, "Continuer mène au jour du match de la sélection")
	if not match_du_jour is Dictionary: return
	print("Parcours : nation %s, match du %s" % [nation, str(app.model.meta.calendarToday)])
	# Parcours déterministe (graine figée par godot-feuille-selection.cjs ; autre graine : CD_FEUILLE_SELECTION_GRAINE).
	# Nommé le 13/07, avant l'ouverture, le sélectionneur seul joue les matchs d'été (lot B, 07/12/2026) : USA le 18/07.
	if OS.get_environment("CD_GODOT_SEED") == "99":
		verifier(nation == "USA" and str(app.model.meta.calendarToday) == "2026-07-18", "Graine 99 : États-Unis, match du 18/07 (%s, %s)" % [nation, str(app.model.meta.calendarToday)])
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
	# Second clic, Feuille déjà ouverte et vide : la première case à remplir s'allume (le bouton n'est pas inerte).
	app.primary_action()
	for i in 12: await process_frame
	verifier(app.route == "Sélections" and app.get_node_or_null("SigneDecision") != null, "« Action à faire » depuis la Feuille vide allume la première case à remplir")
	# Écran Composition du club pour la sélection : terrain (15 maillots), banc, candidats ; plus aucune liste déroulante.
	verifier(noeud("ImmersiveTactics") != null and noeud("NationalSheetRelay") != null, "Écran de composition du club ouvert pour la sélection")
	verifier(noeud("LineupSlot01") != null and noeud("LineupSlot15") != null and noeud("TacticsBench") != null and noeud("TacticsHorsGroupe") != null, "Terrain, banc et liste des joueurs")
	await choisir_poste(1)
	verifier(noeud("TacticsCandidateRows") != null, "Candidats d'une place")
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
		var fiche: Dictionary = FichePage.convoque(app, piste, false)
		if G.rating_text(fiche) == G.rating_text(p) and G.rating_text(fiche) != "?": vus += 1
	verifier(vus >= 23, "Fiche ouverte depuis la feuille : Niveau du convoqué comme sur la feuille (%d)" % vus)
	verifier(FichePage.convoque(app, {"id": "inconnu-hors-selection", "rating": null}).get("rating") == null, "Fiche d'un autre joueur : Niveau inchangé")
	var jouer := noeud("NationalPlayMatch") as Button
	verifier(jouer != null and jouer.disabled and jouer.text.to_lower() == "jouer · feuille" and jouer.tooltip_text.is_empty(), "Feuille vide : Jouer inactif, motif « Feuille » sur le bouton")

	# Dix choix, un clic sur la place puis un clic sur un candidat : enregistrés par le moteur, compteur 10/23.
	for slot in 10:
		await choisir_poste(slot + 1)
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
	await vue_feuille()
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
		await choisir_poste(1)
		var remis := noeud("TacticsCandidate_" + premier_id.validate_node_name()) as Button
		verifier(remis != null and remis.get_meta("eligible", false), "Le n° 1 reste proposé à sa place")
		if remis != null:
			remis.pressed.emit()
			if not await attendre_moteur(): return
			statut = app.model.international.get("feuille", {})
			verifier(Array(statut.lineup)[0] == premier_id and int(statut.compte) == 10, "Le n° 1 reposé au XV (échange, compteur inchangé)")
	jouer = noeud("NationalPlayMatch") as Button
	verifier(jouer != null and jouer.disabled and jouer.text.to_lower() == "jouer · feuille" and jouer.tooltip_text.is_empty(), "Feuille partielle : Jouer inactif, motif « Feuille » sur le bouton")
	lettres_avant_survol()
	await noms_des_convoques()
	await mini_fiche_et_liberer()
	await donnees_convoques()
	await captures()
	await fiche_convoque()
	await xv_de_la_fiche_nation()
	await entete_comme_au_club()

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
	# Sélectionneur sans club (22/12/2026) : « Jouer » ouvre l'avant-match, le match se joue en direct.
	verifier(app.route == "Match" and app.model.get("next") is Dictionary and app.model.next.get("international") is Dictionary, "Jouer ouvre l'avant-match de la sélection")
	for commande: String in ["begin_match", "delegate", "finish_round"]:
		if not await Parcours.command_wait(app, self, verifier, commande, {}): return
	if not await attendre_moteur(): return
	verifier(not app.model.get("live") is Dictionary, "Direct terminé")
	var apres: Variant = app.model.international.get("currentManagedFixture")
	verifier(not apres is Dictionary or apres.get("result") != null, "Match de la sélection joué")

## En-tête comme au club (07/12/2026) : pastilles de la feuille, bandeau du match, « Proposition du staff » en un clic ; la
## saison du club close ne fige pas la feuille de la sélection.
func entete_comme_au_club() -> void:
	await vue_feuille()
	for nom: String in ["TacticsValidity", "TacticsCountStarters", "TacticsCountBench", "TacticsCountFrontRow", "TacticsFixtureHome", "TacticsFixtureAway", "TacticsFixtureCompetition", "TacticsFixtureDate", "TacticsFixturePlace"]:
		verifier(noeud(nom) != null, "En-tête de la feuille : " + nom)
	verifier(_contient(noeud("TacticsValidity"), "Incomplète"), "Feuille partielle : « Incomplète »")
	verifier(noeud("LineupJiffNotice") == null, "Pas de quota du championnat sur la feuille de la sélection")
	var phase: Variant = app.model.meta.get("phase")
	app.model.meta.phase = "ended"
	app._render()
	for i in 5: await process_frame
	var staff := noeud("NationalSheetStaff") as Button
	var maillot := noeud("LineupSlot01") as Button
	var premier := str(Array(app.model.international.feuille.lineup)[0])
	verifier(staff != null and not staff.disabled, "Saison du club close : « Proposition du staff » active")
	verifier(maillot != null and maillot.make_payload.is_valid() and maillot.make_payload.call(premier, 0) != null, "Saison du club close : un maillot se glisse encore")
	app.model.meta.phase = phase
	app._render()
	for i in 5: await process_frame
	staff = noeud("NationalSheetStaff") as Button
	if staff == null: return
	var propose: Dictionary = app.model.international.sheet
	var attendu: Array = Array(propose.lineup) + Array(propose.reserves)
	staff.pressed.emit()
	if not await attendre_moteur(): return
	var statut: Dictionary = app.model.international.get("feuille", {})
	verifier(Array(statut.lineup) + Array(statut.reserves) == attendu, "Un clic : la proposition du staff est enregistrée")
	await vue_feuille()
	verifier(int(statut.compte) == 23 and _contient(noeud("TacticsValidity"), "Valide") and _contient(noeud("TacticsCountStarters"), "XV 15/15") and _contient(noeud("TacticsCountBench"), "Banc 8/8"), "Proposition complète : pastilles Valide, XV 15/15, Banc 8/8 (%d)" % int(statut.compte))
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await capture_unique("feuille-selection-staff-%dx%d.png" % [taille.x, taille.y], taille)

func _contient(racine: Node, texte: String) -> bool:
	if racine == null: return false
	return racine.find_children("*", "Label", true, false).any(func(l: Node): return (l as Label).text == texte)

## Maquette A (07/12/2026) : la liste de la feuille (banc et hors groupe) est le premier onglet du panneau.
func vue_feuille() -> void:
	(noeud("TacticsVue_feuille") as Button).pressed.emit()
	for i in 5: await process_frame

## Un appui sur une place la choisit, un second ouvre ses candidats (onglet Doublures) ; le banc est dans la liste.
func choisir_poste(numero: int) -> void:
	var nom := "LineupSlot%02d" % numero
	if noeud(nom) == null: await vue_feuille()
	for essai in 2:
		(noeud(nom) as Button).pressed.emit()
		for i in 5: await process_frame
		if noeud("TacticsCandidateRows") != null: return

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
	await choisir_poste(2)
	# La touche I a demandé la fiche du club du n° 1 : sa réponse redessine l'écran. Arrivée entre l'entrée de la souris et les
	# 0,5 s de survol, elle retirait le (i) sous une souris immobile (machine lente). On l'attend avant de survoler.
	if app.waiting: await attendre_moteur()
	if noeud("TacticsCandidateRows") == null: await choisir_poste(2)
	var lignes := noeud("TacticsCandidateRows")
	var info: Control = null
	for trouve: Node in (lignes.find_children("CarteJoueurInfo_*", "Control", true, false) if lignes != null else []):
		if (trouve as Control).is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(root.size)).encloses((trouve as Control).get_global_rect()):
			info = trouve
			break
	verifier(info != null, "Candidat : bouton (i) visible")
	if info != null:
		var cible_info := str(info.get_meta("carte_joueur", ""))
		await souris(Vector2(4, 4))
		await attendre_ms(100)
		# Liste redessinée entre-temps (réponse du moteur plus lente sur la CI) : le même (i), relu dans la nouvelle liste.
		if not is_instance_valid(info):
			info = null
			lignes = noeud("TacticsCandidateRows")
			for trouve: Node in (lignes.find_children("CarteJoueurInfo_*", "Control", true, false) if lignes != null else []):
				if str(trouve.get_meta("carte_joueur", "")) == cible_info and (trouve as Control).is_visible_in_tree():
					info = trouve
					break
			verifier(info != null, "Candidat : bouton (i) retrouvé après le redessin de la liste")
	if info != null:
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
	# Le survol du (i) demande la fiche du club du candidat. Machine chargée, la réponse arrivait après Suppr : la feuille
	# n'est pas modifiable pendant l'attente (Selection.editable), Suppr était ignoré. On attend la réponse, comme le joueur.
	if app.waiting: await attendre_moteur()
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

## Données complètes des vrais convoqués (décision de Léo, 04/12/2026) : la mini-fiche d'un convoqué d'un autre club
## montre ses qualités, son contrat, son salaire et sa valeur exactement comme sa mini-fiche lue dans la fiche de son
## club (source « adverse », commande `club_sheet`) ; un renfort du vivier reste à « — » ; un non-convoqué ne gagne rien.
var _convoque_autre := ""
var _renfort := ""
var _lettre_maillot := ""
func donnees_convoques() -> void:
	var Carte: Script = load("res://ui/carte_joueur_survol.gd")
	var Commune: Script = load("res://ui/immersive08/fiche_commune.gd")
	var ClubSheet: Script = load("res://ui/immersive08/club_sheet_canvas.gd")
	var camp := _camp()
	var notre := {}
	for p: Variant in app.model.get("squad", []): if p is Dictionary: notre[str(p.get("id", ""))] = true
	var autre: Dictionary = {}
	var renfort: Dictionary = {}
	for p: Dictionary in app.model.international.get("squad", []):
		if not camp.has(p.id): continue
		if p.get("nationalReserve", false) == true:
			if renfort.is_empty(): renfort = p
		elif not notre.has(str(p.id)) and autre.is_empty(): autre = p
	var bilan := "camp %d, effectif du club %d, renforts %d" % [camp.size(), notre.size(), app.model.international.get("squad", []).filter(func(p: Dictionary): return p.get("nationalReserve", false) == true).size()]
	verifier(not autre.is_empty(), "Feuille : un convoqué d'un autre club (%s)" % bilan)
	if autre.is_empty(): return
	var id := str(autre.id)
	_convoque_autre = id
	# Mini-fiche (chemin du survol et de la touche I : Carte.montrer sur le relais) ; la fiche du club est demandée à la volée.
	var carte := await mini_fiche(id)
	verifier(carte != null, "Mini-fiche du convoqué d'un autre club ouverte")
	var club := int(float(str(autre.get("clubId", -1))))
	verifier(club >= 0, "Convoqué d'un autre club : son club est connu (%s)" % str(autre.get("clubId")))
	if club >= 0 and ClubSheet.cached(app, club).is_empty():
		await Parcours.command_wait(app, self, verifier, "club_sheet", {"club": club})
		carte = await mini_fiche(id)
	var reference_joueur: Dictionary = Commune.adverse(app, id).get("joueur", {})
	verifier(not reference_joueur.is_empty(), "Le convoqué figure dans la fiche de son club")
	if carte == null or reference_joueur.is_empty(): return
	var reference: Control = Carte.construire(app, reference_joueur, "adverse")
	for i in 3:
		var nom := "CarteJoueurContrat%d" % i
		verifier(_texte(carte, nom) == _texte(reference, nom), "%s : « %s » comme la fiche de son club (« %s »)" % [nom, _texte(carte, nom), _texte(reference, nom)])
	var connues := 0
	var differentes: Array[String] = []
	for cle: String in _cles_qualites():
		var vu := _texte(carte, "CarteJoueurAttribut_" + cle)
		if vu != "—" and vu != "<absent>": connues += 1
		if vu != _texte(reference, "CarteJoueurAttribut_" + cle): differentes.append(cle)
	verifier(connues > 0, "Mini-fiche du convoqué : qualités visibles (%d)" % connues)
	verifier(differentes.is_empty(), "Mini-fiche du convoqué : qualités comme la fiche de son club (écarts : %s)" % str(differentes))
	reference.free()
	# Renfort du vivier : rien de plus (« — » partout). Graine figée (godot-feuille-selection.cjs) : le rassemblement en compte.
	verifier(not renfort.is_empty(), "Feuille : un renfort du vivier convoqué (%s)" % bilan)
	_renfort = str(renfort.get("id", ""))
	carte = await mini_fiche(str(renfort.id)) if not renfort.is_empty() else null
	verifier(carte != null, "Mini-fiche d'un renfort ouverte")
	if carte != null:
		var renseigne := 0
		for i in 3: if _texte(carte, "CarteJoueurContrat%d" % i) != "—": renseigne += 1
		for cle: String in _cles_qualites(): if _texte(carte, "CarteJoueurAttribut_" + cle) not in ["—", "<absent>"]: renseigne += 1
		verifier(renseigne == 0, "Renfort du vivier : contrat, salaire, valeur et qualités à « — » (%d renseignés)" % renseigne)
	# Joueur du même club non convoqué : aucune mini-fiche sur la feuille, aucune donnée ajoutée à sa fiche.
	var hors := ""
	for ligne: Variant in ClubSheet.cached(app, club).get("squad", []):
		if ligne is Dictionary and not camp.has(str(ligne.get("id", ""))): hors = str(ligne.id)
	verifier(not hors.is_empty(), "Un coéquipier non convoqué")
	if not hors.is_empty():
		var relais := noeud("NationalSheetRelay")
		verifier(Carte.montrer(relais, hors, "squad", noeud("LineupSlot01")) == null, "Non-convoqué : pas de mini-fiche sur la feuille")
		var FichePage: Script = load("res://ui/immersive08/fiche_page.gd")
		var vu: Dictionary = FichePage.convoque(app, {"id": hors, "rating": null})
		verifier(not vu.has("attributesV2") and not vu.has("salary") and vu.get("rating") == null, "Non-convoqué : rien ajouté à sa fiche")
	var relais_fin := noeud("NationalSheetRelay")
	if relais_fin != null: Carte.cacher(relais_fin)
	await lettre_maillot_convoque(id)

## Même lettre partout pour un convoqué (constat du 04/12/2026 : « A » sur le maillot, « B+ » en Niveau actuel de sa
## mini-fiche) : posé sur le terrain par le vrai chemin (place, puis candidat), la lettre de son maillot est le Niveau
## de sa mini-fiche, comme pour un joueur du club à son poste dans la Composition du club.
## Lettres des maillots de la feuille AVANT tout survol (aucune fiche de club chargée) : id du joueur → lettre.
var _lettres_avant := {}
func lettres_avant_survol() -> void:
	var cache: Variant = app.get_meta("club_sheet_cache", {})
	var chargees: int = cache.get("sheets", {}).size() if cache is Dictionary and cache.get("sheets") is Dictionary else 0
	verifier(chargees == 0 and not app.model.get("clubSheet") is Dictionary, "Avant tout survol : aucune fiche de club chargée (%d)" % chargees)
	_lettres_avant = _lettres_maillots()
	verifier(_lettres_avant.size() >= 10, "Lettres des maillots lues avant tout survol (%d)" % _lettres_avant.size())

## Lettre de chaque maillot occupé de la feuille : id → lettre.
func _lettres_maillots() -> Dictionary:
	var feuille: Dictionary = app.model.international.get("feuille", {})
	var ids: Array = Array(feuille.get("lineup", [])) + Array(feuille.get("reserves", []))
	var lettres := {}
	for place in ids.size():
		var pastille := noeud("TacticsPositionRating%02d" % (place + 1))
		if ids[place] != null and pastille != null: lettres[str(ids[place])] = str(pastille.get_meta("lettre", "<absent>"))
	return lettres

## Ce que voit le manager à l'ouverture de la feuille ou le lendemain (fiches de club plus en cache) : cache vidé, redessin.
func _sans_fiches_de_club() -> void:
	load("res://ui/immersive08/club_sheet_canvas.gd").invalidate(app)
	# Copie de surface : le pont du moteur garde son modèle entier. Effacée chez lui, une fiche « inchangée » dans la réponse
	# suivante ne pouvait plus être recomposée (« Réponse différentielle du moteur illisible », moteur arrêté, 23/12/2026).
	app.model = app.model.duplicate()
	app.model.erase("clubSheet")
	app._render()
	for i in 5: await process_frame

func lettre_maillot_convoque(id: String) -> void:
	var relais := noeud("NationalSheetRelay")
	var place := -1
	for slot: Dictionary in relais.get("model").selection.slots:
		if int(slot.slot) < 15 and id in Array(slot.eligibleIds) and place < 0: place = int(slot.slot)
	verifier(place >= 0, "Une place du XV propose le convoqué d'un autre club")
	if place < 0: return
	if str(Array(app.model.international.feuille.lineup)[place]) != id:
		await choisir_poste(place + 1)
		var candidat := noeud("TacticsCandidate_" + id.validate_node_name()) as Button
		verifier(candidat != null, "Le convoqué figure parmi les candidats de sa place")
		if candidat == null: return
		candidat.pressed.emit()
		if not await attendre_moteur(): return
	verifier(str(Array(app.model.international.feuille.lineup)[place]) == id, "Convoqué posé sur le terrain")
	# Lettre lue AVANT le survol, sans aucune fiche de club en cache (ouverture de la feuille, ou le lendemain).
	await _sans_fiches_de_club()
	var pastille_avant := noeud("TacticsPositionRating%02d" % (place + 1))
	var avant := str(pastille_avant.get_meta("lettre", "<absent>")) if pastille_avant != null else "<absent>"
	# Survol de sa mini-fiche : la fiche de son club est demandée, arrive, l'écran est redessiné.
	var carte := await mini_fiche(id)
	for i in 5: await process_frame
	var club_id := -1
	for p: Dictionary in app.model.international.get("squad", []): if str(p.id) == id: club_id = int(float(str(p.get("clubId", -1))))
	verifier(club_id >= 0 and not load("res://ui/immersive08/club_sheet_canvas.gd").cached(app, club_id).is_empty(), "Survol : fiche du club du convoqué chargée (club %d)" % club_id)
	var pastille := noeud("TacticsPositionRating%02d" % (place + 1))
	var maillot := str(pastille.get_meta("lettre", "<absent>")) if pastille != null else "<absent>"
	print("Lettre du maillot du convoqué %s : avant survol %s, après la fiche de son club %s" % [id, avant, maillot])
	verifier(avant != "<absent>" and avant == maillot, "Convoqué : lettre du maillot avant survol (%s) = après la fiche de son club (%s)" % [avant, maillot])
	# Les autres maillots lus avant tout survol (début du parcours) ne bougent pas non plus.
	var apres := _lettres_maillots()
	var bouges: Array[String] = []
	for autre_id: String in _lettres_avant:
		if apres.has(autre_id) and apres[autre_id] != _lettres_avant[autre_id]: bouges.append("%s %s→%s" % [autre_id, _lettres_avant[autre_id], apres[autre_id]])
	verifier(bouges.is_empty(), "Maillots lus avant tout survol inchangés après les fiches de club (%s)" % str(bouges))
	carte = load("res://ui/carte_joueur_survol.gd").actuelle(noeud("NationalSheetRelay")) if carte == null or not is_instance_valid(carte) else carte
	var tuile := carte.find_child("CarteJoueurTuileNiveau", true, false) if carte != null else null
	var niveau := str(tuile.get_meta("lettre", "<absent>")) if tuile != null else "<absent>"
	var brut: Dictionary = {}
	for p: Dictionary in app.model.international.get("squad", []): if str(p.id) == id: brut = p
	var vu: Dictionary = load("res://ui/immersive08/fiche_page.gd").convoque(app, brut, false)
	print("Lettres du convoqué %s (place %d) : maillot %s, mini-fiche %s ; rating sélection %s, niveauCalcule de son club %s" % [id, place + 1, maillot, niveau, str(brut.get("rating")), str(vu.get("niveauCalcule", {}).get("niveau") if vu.get("niveauCalcule") is Dictionary else null)])
	verifier(maillot != "<absent>" and maillot != "—" and maillot == niveau, "Convoqué : lettre du maillot (%s) = Niveau de sa mini-fiche (%s)" % [maillot, niveau])
	_lettre_maillot = maillot
	var relais_fin := noeud("NationalSheetRelay")
	if relais_fin != null: load("res://ui/carte_joueur_survol.gd").cacher(relais_fin)

## Fiche complète d'un convoqué par le vrai chemin (clic sur son nom dans les candidats, puis Maj+Entrée sur un maillot),
## ouverte dans Sélections (le sélectionneur seul n'a pas de Recrutement) : qualités visibles, puis retour à la feuille.
func fiche_convoque() -> void:
	if _convoque_autre.is_empty(): return
	var id := _convoque_autre
	var relais := noeud("NationalSheetRelay")
	var place := -1
	for slot: Dictionary in relais.get("model").selection.slots:
		if id in Array(slot.eligibleIds) and place < 0: place = int(slot.slot)
	verifier(place >= 0, "Une place propose le convoqué")
	if place < 0: return
	await choisir_poste(place + 1)
	var nom := noeud("TacticsCandidateName_" + id.validate_node_name()) as Button
	verifier(nom != null, "Nom du convoqué cliquable dans les candidats")
	if nom == null: return
	nom.pressed.emit()
	var page: Control = null
	for essai in 3:
		for i in 5: await process_frame
		if app.waiting: await attendre_moteur()
		page = app.find_child("ImmersivePlayerFull", true, false) as Control
		if page != null and _texte(page, "PlayerDetailedAttribute_passing") not in ["—", "<absent>"]: break
	verifier(page != null and str(page.get_meta("player_id", "")) == id, "Clic sur le nom : fiche complète du convoqué (%s)" % app.route)
	if page != null:
		var connues := 0
		for cle: String in _cles_qualites(): if _texte(page, "PlayerDetailedAttribute_" + cle) not in ["—", "<absent>"]: connues += 1
		verifier(connues > 0, "Fiche complète du convoqué : qualités visibles (%d)" % connues)
		var globale := page.find_child("PlayerGlobalRating", true, false)
		var lettre_fiche := str(globale.get_meta("lettre", "?")) if globale != null else "<absent>"
		print("Fiche complète du convoqué : Niveau %s" % lettre_fiche)
		# Même référence que la feuille (convoqués de la sélection, pas le XV du club) : même lettre que son maillot.
		verifier(not _lettre_maillot.is_empty() and lettre_fiche == _lettre_maillot, "Fiche complète du convoqué : Niveau (%s) = lettre du maillot (%s)" % [lettre_fiche, _lettre_maillot])
		# Postes et rôles : même référence (« son rôle » a la lettre du Niveau) ; aucune note au rôle lettrée contre le club.
		var notes_roles: Array[String] = []
		for n: Node in page.find_children("PlayerRoleNote_*", "", true, false): notes_roles.append(str((n as Control).tooltip_text).get_slice(" · ", 1))
		verifier(notes_roles.any(func(t: String): return _lettre_maillot in t.split("/")), "Fiche complète du convoqué : une note au rôle à la lettre du maillot (%s ; %s)" % [_lettre_maillot, str(notes_roles)])
		verifier(_actions_recrutement(page).is_empty(), "Sélectionneur seul : fiche du convoqué sans action du Recrutement (%s)" % str(_actions_recrutement(page)))
		# Ligne d'identité : une donnée absente (nationalité) ne s'affiche jamais « <null> ».
		var identite := page.find_child("PlayerIdentityFacts", true, false)
		var textes_identite := ""
		if identite != null:
			for l: Node in identite.find_children("*", "Label", true, false): textes_identite += (l as Label).text + " | "
		verifier(identite != null and not textes_identite.is_empty() and not textes_identite.contains("<null>"), "Fiche complète du convoqué : identité sans « <null> » (%s)" % textes_identite)
		# Taille et poids : ceux que montre la fiche de son club (ligne club_sheet), recopiés.
		var ligne_club: Dictionary = {}
		for fiche_club: Variant in app.get_meta("club_sheet_cache", {}).get("sheets", {}).values():
			for l: Variant in (fiche_club.get("squad", []) if fiche_club is Dictionary else []):
				if l is Dictionary and str(l.get("id", "")) == id: ligne_club = l
		for cle: String in ["heightCm", "weightKg"]:
			var v: Variant = ligne_club.get(cle)
			if v is int or v is float: verifier(textes_identite.contains("%d %s" % [int(v), "cm" if cle == "heightCm" else "kg"]), "Fiche complète du convoqué : %s de la fiche de son club (%s)" % [cle, textes_identite])
		# Capture (redessine l'écran : la page vérifiée ci-dessus est libérée).
		await capture_unique("fiche-convoque-1280x720.png", Vector2i(1280, 720))
	await retour_feuille()
	# Fiche d'un renfort du vivier (attributs inconnus) : pas d'action du Recrutement non plus.
	if not _renfort.is_empty():
		verifier(app.navigation_controller.open_entity({"kind": "player", "id": _renfort, "selection": true}), "Fiche d'un renfort ouverte")
		for i in 5: await process_frame
		if app.waiting: await attendre_moteur()
		var fiche_r := app.find_child("ImmersivePlayerFull", true, false) as Control
		verifier(fiche_r != null and str(fiche_r.get_meta("player_id", "")) == _renfort, "Fiche complète du renfort (%s)" % app.route)
		if fiche_r != null: verifier(_actions_recrutement(fiche_r).is_empty(), "Sélectionneur seul : fiche du renfort sans action du Recrutement (%s)" % str(_actions_recrutement(fiche_r)))
		if fiche_r != null: verifier(_invitations_observer(fiche_r).is_empty(), "Sélectionneur seul : aucune invitation à observer sur la fiche du renfort (%s)" % str(_invitations_observer(fiche_r)))
		await capture_unique("fiche-renfort-1280x720.png", Vector2i(1280, 720))
	await retour_feuille()
	# Maj+Entrée sur le n° 1 : même fiche, marquée « sélection ».
	var premier := str(Array(app.model.international.feuille.lineup)[0])
	var maillot := noeud("LineupSlot01") as Button
	maillot.grab_focus()
	for i in 3: await process_frame
	for appui in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = KEY_ENTER
		evenement.shift_pressed = true
		evenement.pressed = appui
		root.push_input(evenement, true)
		await process_frame
	for i in 5: await process_frame
	var notre: bool = Array(app.model.get("squad", [])).any(func(p: Variant): return p is Dictionary and str(p.get("id", "")) == premier)
	if not notre:
		var cible: Variant = app.management_ui.get("fiche_joueur")
		verifier(cible is Dictionary and str(cible.get("id", "")) == premier and str(cible.get("source", "")) == "selection", "Maj+Entrée sur le n° 1 : fiche du convoqué dans Sélections (%s)" % str(cible))
	if app.waiting: await attendre_moteur()
	await retour_feuille()

## Fiche de la sélection dirigée, bloc « Mon XV » : chaque joueur posé est cliquable (vraie souris) et a sa mini-fiche
## au (i) ; chaque place vide mène à la Feuille de match.
func xv_de_la_fiche_nation() -> void:
	var nation := str(app.model.international.nation)
	var poses: Array = Array(app.model.international.feuille.lineup).filter(func(id: Variant): return id != null)
	if not await ouvrir_fiche_nation(nation): return
	var titre := noeud("NationXVTitre") as Label
	verifier(titre != null and titre.text == "MON XV", "Fiche de la sélection : « Mon XV »")
	var liens := app.find_children("NationXVJoueur_*", "Button", true, false)
	verifier(liens.size() == poses.size() and not poses.is_empty(), "Mon XV : chaque joueur posé est cliquable (%d/%d)" % [liens.size(), poses.size()])
	var vides := app.find_children("NationXVVide_*", "Button", true, false)
	verifier(vides.size() == 15 - poses.size(), "Mon XV : chaque place vide est cliquable (%d)" % vides.size())
	if liens.is_empty(): return
	var id := str(poses[0])
	var lien := noeud("NationXVJoueur_" + id.validate_node_name()) as Button
	var info := lien.find_child("CarteJoueurInfo_*", true, false) as Control if lien != null else null
	verifier(info != null, "Mon XV : bouton (i) sur le joueur")
	if info != null:
		var Carte: Script = load("res://ui/carte_joueur_survol.gd")
		await souris(Vector2(4, 4))
		await attendre_ms(100)
		await souris(info.get_global_rect().get_center())
		var limite := Time.get_ticks_msec() + 6000
		var carte: Control = null
		while Time.get_ticks_msec() < limite:
			carte = root.find_child(Carte.NOM, true, false) as Control
			if carte != null and not carte.is_queued_for_deletion(): break
			await process_frame
		verifier(carte != null and carte.is_visible_in_tree() and str(carte.get_meta("player_id", "")) == id, "Mon XV : survol 0,5 s du (i), mini-fiche visible")
		await souris(Vector2(4, 4))
		await attendre_ms(300)
		if app.waiting: await attendre_moteur()
		for i in 5: await process_frame
	lien = noeud("NationXVJoueur_" + id.validate_node_name()) as Button
	if lien != null: await cliquer(lien.get_global_rect().get_center())
	var notre: bool = Array(app.model.get("squad", [])).any(func(p: Variant): return p is Dictionary and str(p.get("id", "")) == id)
	var cible: Variant = app.management_ui.get("fiche_joueur")
	verifier(notre or (cible is Dictionary and str(cible.get("id", "")) == id and str(cible.get("source", "")) == "selection"), "Mon XV : un clic ouvre la fiche du joueur (%s, %s)" % [app.route, str(cible)])
	if app.waiting: await attendre_moteur()
	app.set_meta("immersive08_full_player", false)
	app.management_ui.erase("fiche_joueur")
	if not await ouvrir_fiche_nation(nation): return
	var rond := app.find_child("NationXVVide_*", true, false) as Button
	if rond != null:
		await cliquer(rond.get_global_rect().get_center())
		verifier(app.route == "Sélections" and noeud("NationalSheetRelay") != null, "Mon XV : un clic sur un rond vide ouvre la Feuille de match (%s)" % app.route)
	await retour_feuille()

func ouvrir_fiche_nation(nation: String) -> bool:
	app.navigation_controller.open_entity({"kind": "nation", "id": nation})
	var limite := Time.get_ticks_msec() + 60000
	while (app.waiting or noeud("NationMaillot_1") == null) and Time.get_ticks_msec() < limite: await process_frame
	for i in 8: await process_frame
	verifier(noeud("NationMaillot_1") != null, "Fiche de la sélection ouverte, XV affiché")
	return noeud("NationMaillot_1") != null

func cliquer(point: Vector2) -> void:
	await souris(point)
	for appui in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = point
		e.global_position = point
		root.push_input(e)
		await process_frame
	for i in 8: await process_frame

## Actions du Recrutement visibles sur une fiche (« Suivre cette piste », « Observer », « Approcher », « Fais-le
## observer ») : le sélectionneur seul n'a pas de Recrutement (rôle « nation »).
func _actions_recrutement(page: Node) -> Array[String]:
	var vues: Array[String] = []
	for b: Node in page.find_children("*", "BaseButton", true, false):
		var nom := str(b.name)
		var texte := str(b.get("text")) + " " + str(b.get("tooltip_text"))
		if (b as Control).is_visible_in_tree() and (nom.begins_with("Follow") or nom in ["ObserveRecruitment", "OfferRecruitment", "PlayerObserveAttributes"] or texte.contains("Suivre cette piste") or texte.containsn("observer")):
			vues.append(nom)
	return vues

## Textes visibles qui invitent à faire observer le joueur (« Attributs inconnus : fais-le observer. »).
func _invitations_observer(page: Node) -> Array[String]:
	var vus: Array[String] = []
	for l: Node in page.find_children("*", "Label", true, false):
		if (l as Control).is_visible_in_tree() and str((l as Label).text).containsn("observer"): vus.append(str((l as Label).text))
	return vus

func retour_feuille() -> void:
	app.set_meta("immersive08_full_player", false)
	app.management_ui.erase("fiche_joueur")
	app.management_ui.international_section = "sheet"
	app._navigate("Sélections")
	for i in 5: await process_frame
	verifier(noeud("NationalSheetRelay") != null, "Retour à la feuille de la sélection")

## Mini-fiche du joueur sur la feuille (Carte.montrer sur le relais, comme le guetteur) ; si elle demande la fiche du club,
## on attend la réponse (écran redessiné) puis on la rouvre.
func mini_fiche(id: String) -> Control:
	var Carte: Script = load("res://ui/carte_joueur_survol.gd")
	var carte: Control = null
	for essai in 3:
		# Réponse du moteur encore attendue (fiche de club demandée plus tôt, machine chargée) : la feuille n'est pas
		# modifiable et sa réponse redessinerait l'écran ; on la laisse arriver avant d'ouvrir.
		if app.waiting: await attendre_moteur()
		var relais := noeud("NationalSheetRelay")
		var ancre := noeud("LineupSlot01")
		if relais == null or ancre == null: return null
		carte = Carte.montrer(relais, id, "squad", ancre)
		for i in 5: await process_frame
		if not app.waiting: return carte if is_instance_valid(carte) else null
		await attendre_moteur()
	return carte if is_instance_valid(carte) else null

func _camp() -> Dictionary:
	var camp := {}
	for c: Dictionary in app.model.international.get("callups", []):
		if c.get("nation") == app.model.international.get("nation"):
			for id: String in c.get("playerIds", []): camp[id] = true
	return camp

func _cles_qualites() -> Array[String]:
	var cles: Array[String] = []
	for groupe: Array in load("res://ui/player_attributes.gd").GROUPS:
		for paire: Array in groupe[1]: cles.append(str(paire[0]))
	return cles

func _texte(racine: Node, nom: String) -> String:
	var n := racine.find_child(nom, true, false)
	return str(n.text) if n is Label else "<absent>"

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

## Capture de l'écran affiché à une taille (lancement fenêtré avec CD_FEUILLE_SELECTION_CAPTURES), puis retour en 1920.
func capture_unique(nom: String, taille: Vector2i) -> void:
	var dossier := OS.get_environment("CD_FEUILLE_SELECTION_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_size(taille)
	root.size = taille
	app._render()
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom))
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	app._render()
	for i in 5: await process_frame

func captures() -> void:
	var dossier := OS.get_environment("CD_FEUILLE_SELECTION_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await vue_feuille()
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		DisplayServer.window_set_size(taille)
		root.size = taille
		for i in 20: await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		verifier(image.get_size() == taille, "Capture %dx%d (image %s)" % [taille.x, taille.y, str(image.get_size())])
		image.save_png(dossier.path_join("feuille-selection-%dx%d.png" % [taille.x, taille.y]))
		# Mini-fiche ouverte sur un VRAI convoqué d'un autre club (pas un renfort du vivier).
		if not _convoque_autre.is_empty():
			var carte := await mini_fiche(_convoque_autre)
			verifier(carte != null, "Capture : mini-fiche du convoqué ouverte (%dx%d)" % [taille.x, taille.y])
			for i in 10: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(dossier.path_join("feuille-selection-minifiche-%dx%d.png" % [taille.x, taille.y]))
			var relais := noeud("NationalSheetRelay")
			if relais != null: load("res://ui/carte_joueur_survol.gd").cacher(relais)
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	for i in 5: await process_frame

## Convocations > « Mes convoqués » du sélectionneur seul : chaque ligne montre le nom du joueur (colonne JOUEUR vide
## jusqu'au 08/12/2026 pour un joueur hors effectif et hors marché).
func noms_des_convoques() -> void:
	app.management_ui["international_section"] = "callups"
	app._navigate("Sélections")
	for i in 10: await process_frame
	var noms := {}
	for camp_nation: Dictionary in app.model.international.get("callups", []):
		for p: Dictionary in camp_nation.get("players", []):
			noms["ConvocJoueur_" + str(p.id).replace(":", "_").validate_node_name()] = str(p.name)
	var lignes := app.find_children("ConvocJoueur_*", "Control", true, false)
	var lisibles := 0
	for ligne: Node in lignes:
		for n: Node in ligne.find_children("*", "Control", true, false):
			if (n is Label or n is Button) and str(n.get("text")) == str(noms.get(str(ligne.name), "")) and (n as Control).size.x >= 60:
				lisibles += 1
				break
	verifier(not lignes.is_empty() and lisibles == lignes.size(), "Mes convoqués : nom lisible sur chaque ligne (%d/%d)" % [lisibles, lignes.size()])
	await retour_feuille()
