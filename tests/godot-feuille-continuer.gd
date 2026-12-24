extends SceneTree
## Vraie règle de la composition « comme FM », dans le vrai jeu : une carrière créée par le jeu commence en
## « Je fais moi-même » avec une feuille vide ; « Continuer » mène au jour du match et, du même appui, à la
## Composition (avant : un jour passé sans changer d'écran, puis un second appui) ; la feuille vide bloque le coup d'envoi ; une fois la feuille faite, le coup d'envoi part.

const Parcours = preload("helpers/contextual_flow.gd")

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
	print("FEUILLE CONTINUER %d controles, %d echec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(1 if echecs else 0)

func tester() -> void:
	if not await Parcours.command_wait(app, self, verifier, "new_career", {"mode": "world-champ", "club": 7}): return
	verifier(app.model.meta.get("feuilleMode") == "manuel", "Carrière du jeu : Je fais moi-même")
	var depart: Dictionary = app.model.meta.get("feuille", {})
	verifier(depart.get("complete") == false and int(depart.get("compte", -1)) == 0, "Carrière du jeu : feuille vide")

	# « Continuer » jusqu'au jour du match, rendez-vous du club réglés en chemin.
	var jour_de_match := false
	var route_arrivee := ""
	for essai in 40:
		if not await Parcours.settle_club_meetings(app, self, verifier): return
		if not await Parcours.settle_mandatory_actions(app, self, verifier): return
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			jour_de_match = true
			break
		# Appui depuis le Bureau : l'écran d'arrivée vient de l'appui lui-même, pas d'un arrêt précédent (veille → Composition).
		app._navigate("Bureau")
		await process_frame
		if not await Parcours.command_wait(app, self, verifier, "advance_until_event", {"fromDate": str(app.model.meta.calendarToday)}): return
		route_arrivee = app.route
	verifier(jour_de_match, "Continuer mène au jour du match")
	if not jour_de_match: return
	var statut: Dictionary = app.model.meta.get("feuille", {})
	verifier(statut.get("complete") == false and int(statut.get("compte", -1)) == 0, "Jour du match : feuille toujours vide (le staff n'a rien écrit)")
	# Le même appui qui arrive au jour du match ouvre la Composition (l'arrêt « match » du moteur la désigne).
	var avance: Variant = app.model.meta.get("advanceUntilEvent")
	var arret: Variant = avance.get("stop") if avance is Dictionary else null
	verifier(arret is Dictionary and str(arret.get("kind", "")) == "match" and str(arret.get("ecran", "")) == "Composition", "Arrêt du moteur : jour de match, écran Composition (%s)" % str(arret))
	verifier(route_arrivee == "Composition", "Feuille vide : l'appui qui arrive au jour du match ouvre la Composition (route %s)" % route_arrivee)

	# Blocage visible : Continuer annonce la Composition et y mène ; coup d'envoi et délégation inactifs.
	app._navigate("Bureau")
	await process_frame
	verifier(app.primary_text() == "COMPOSITION  →", "Feuille vide : Continuer annonce la Composition")
	app.primary_action()
	await process_frame
	verifier(app.route == "Composition", "Feuille vide : Continuer ouvre la Composition")
	# Déjà sur la composition, le bouton n'est pas inerte : il ouvre les candidats de la place à remplir.
	app.selected_slot = 9
	app.primary_action()
	await process_frame
	verifier(app.route == "Composition" and app.selected_slot == 0, "Sur la Composition : Continuer ouvre la première place vide")
	verifier(app.find_child("TacticsCandidates", true, false) != null, "Sur la Composition : candidats de la place affichés")
	app._navigate("Match")
	await process_frame
	var coup := app.find_child("MatchKickoff", true, false) as Button
	verifier(coup != null and coup.disabled and coup.accessibility_description == "Fermé : Feuille 0/23", "Feuille vide : coup d’envoi inactif")
	var deleguer := app.find_child("MatchOpenDelegation", true, false) as Button
	verifier(deleguer != null and deleguer.disabled, "Feuille vide : délégation inactive")

	# Composition faite (proposition du staff demandée par le manager) : Continuer mène au coup d'envoi, qui part.
	if not await Parcours.command_wait(app, self, verifier, "auto_lineup"): return
	verifier(app.model.meta.get("feuille", {}).get("complete") == true, "Feuille complète après la Composition")
	verifier(app.model.meta.get("feuilleMode") == "manuel", "Composer ne change pas le réglage")
	await joueur_parti()
	app._navigate("Bureau")
	await process_frame
	app.primary_action()
	await process_frame
	verifier(app.route == "Préparation", "Feuille complète : Continuer ouvre la Préparation")
	app.primary_action()
	await process_frame
	verifier(app.route == "Match", "Feuille complète : la Préparation ouvre l’Avant-match")
	coup = app.find_child("MatchKickoff", true, false) as Button
	verifier(coup != null and coup.is_visible_in_tree() and not coup.disabled, "Feuille complète : coup d’envoi actif")
	if coup == null or coup.disabled: return
	coup.pressed.emit()
	await process_frame
	verifier(app.last_command == "begin_match", "Le coup d’envoi lance le match")
	if not await attendre_moteur(): return
	verifier(app.model.get("live") is Dictionary, "Match en cours après le coup d’envoi")

## Feuille pleine mais un joueur parti le jour du match (convoqué, absent de l'amical) : le moteur ne le compte pas et
## ne le propose plus à sa place (tests/feuille-fm-11.cjs). L'écran ne dit pas « Valide », Valider est inactif, et
## Continuer, déjà sur la Composition, ouvre les candidats de sa place (avant : rien ne bougeait).
func joueur_parti() -> void:
	var copie: Dictionary = app.model.duplicate(true)
	var place: Dictionary = app.model.selection.slots[10]
	(place.eligibleIds as Array).erase(place.playerId)
	app.model.meta.feuille = {"complete": false, "compte": 22, "requis": 23}
	app._navigate("Composition")
	for i in 3: await process_frame
	verifier(app.primary_text() == "COMPOSITION  →", "Joueur parti : Continuer annonce la Composition")
	var valider := app.find_child("TacticsValidate", true, false) as Button
	verifier(valider != null and valider.disabled, "Joueur parti : Valider la feuille inactif")
	verifier(app.find_child("TacticsCorriger", true, false) != null, "Joueur parti : la feuille n'est pas « Valide »")
	app.selected_slot = 3
	app.primary_action()
	await process_frame
	verifier(app.route == "Composition" and app.selected_slot == 10, "Joueur parti : Continuer ouvre sa place (%d)" % app.selected_slot)
	verifier(app.find_child("TacticsCandidates", true, false) != null, "Joueur parti : candidats de sa place affichés")
	app.model = copie
	app.selected_slot = -1
