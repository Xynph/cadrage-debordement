extends SceneTree

const Parcours = preload("helpers/contextual_flow.gd")
const LIBELLES := [
	"Je fais moi-même",
	"Le staff comble les blessés et postes vides",
	"Le staff fait la composition",
]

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
	var reponse: bool = not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok
	verifier(reponse, "Réponse du moteur : " + str(app.last_error))
	return reponse

func ouvrir_delegation() -> OptionButton:
	app._navigate("Match")
	await process_frame
	var bouton := app.find_child("MatchOpenDelegation", true, false) as Button
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "Délégation accessible avec une feuille prête")
	if bouton == null or bouton.disabled: return null
	bouton.pressed.emit()
	await process_frame
	var page := app.find_child("MatchDelegationPage", true, false) as Control
	return page.find_child("FeuilleMode", true, false) as OptionButton if page != null else null

func verifier_liste(liste: OptionButton, selection: int, ecran: String) -> bool:
	var correcte := liste != null and liste.is_visible_in_tree() and liste.item_count == LIBELLES.size()
	verifier(correcte, ecran + " affiche la liste des trois modes")
	if not correcte: return false
	for index in LIBELLES.size():
		verifier(liste.get_item_text(index) == LIBELLES[index], ecran + " affiche " + LIBELLES[index])
	verifier(liste.selected == selection, ecran + " sélectionne " + LIBELLES[selection])
	verifier(liste.tooltip_text == LIBELLES[selection], ecran + " : libellé complet au survol de la liste fermée")
	for index in LIBELLES.size():
		verifier(liste.get_item_tooltip(index) == LIBELLES[index], ecran + " : libellé complet au survol de " + LIBELLES[index])
	return true

# Captures (hors CI) : CD_FEUILLE_CAPTURES=<dossier> sous un affichage réel, CD_FEUILLE_TAILLE=<largeur>x<hauteur>.
func capture(id: String, liste: OptionButton = null) -> void:
	var dossier := OS.get_environment("CD_FEUILLE_CAPTURES")
	if dossier.is_empty(): return
	if liste != null: liste.show_popup()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join("%s-%dx%d.png" % [id, root.size.x, root.size.y]))
	if liste != null: liste.get_popup().hide()
	await process_frame

func choisir(liste: OptionButton, index: int, mode: String) -> bool:
	# Le menu d'un OptionButton émet index_pressed quand on active une entrée.
	liste.get_popup().index_pressed.emit(index)
	verifier(app.last_command == "set_delegation", "Le clic envoie le réglage sans confirmation")
	if not await attendre_moteur(): return false
	var enregistre: bool = app.model.meta.get("feuilleMode") == mode
	verifier(enregistre, "Le moteur mémorise le mode " + mode)
	return enregistre

func run() -> void:
	var taille := OS.get_environment("CD_FEUILLE_TAILLE").split("x")
	root.size = Vector2i(int(taille[0]), int(taille[1])) if taille.size() == 2 else Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await attendre_moteur(): await tester()
	print("FEUILLE FM %d controles, %d echec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(1 if echecs else 0)

func tester() -> void:
	# Vraie règle du jeu (décision du 03/12) : nouvelle carrière en « Je fais moi-même », feuille vide.
	if not await Parcours.command_wait(app, self, verifier, "new_career", {"mode": "world-champ", "club": 7}): return
	verifier(app.model.meta.get("feuilleMode") == "manuel", "Nouvelle carrière : Je fais moi-même")
	if not await Parcours.prepare_match_day(app, self, verifier): return
	var vide: Dictionary = app.model.meta.get("feuille", {})
	verifier(vide.get("complete") == false and int(vide.get("compte", -1)) == 0, "Jour de match : feuille vide 0/23")
	app._navigate("Préparation")
	verifier(app.primary_text() == "COMPOSITION  →", "Feuille vide : Continuer annonce la Composition")
	app._navigate("Match")
	await process_frame
	var coup := app.find_child("MatchKickoff", true, false) as Button
	verifier(coup != null and coup.disabled and coup.accessibility_description == "Fermé : Feuille 0/23", "Feuille vide : coup d’envoi inactif")
	app._navigate("Composition")
	await process_frame
	var composition := app.find_child("FeuilleMode", true, false) as OptionButton
	var composition_valide := verifier_liste(composition, 0, "Composition")
	if composition_valide: await capture("composition-fermee")
	if composition_valide: await capture("composition-liste", composition)
	if not await Parcours.command_wait(app, self, verifier, "auto_lineup"): return
	var derniere_commande: String = app.last_command
	app._navigate("Bureau")
	app.primary_action()
	verifier(app.route == "Préparation", "Feuille complète : Continuer ouvre la Préparation")
	app.primary_action()
	verifier(app.route == "Match", "Feuille complète : la Préparation ouvre l’Avant-match")
	coup = app.find_child("MatchKickoff", true, false) as Button
	verifier(coup != null and coup.is_visible_in_tree() and not coup.disabled, "Feuille complète : coup d’envoi actif")
	var delegation := await ouvrir_delegation()
	var valide := verifier_liste(delegation, 0, "Déléguer le match")
	if valide: await capture("deleguer-liste", delegation)
	verifier(app.last_command == derniere_commande and app.model.meta.get("feuilleMode") == "manuel", "L’affichage seul ne change pas le réglage")
	if not valide or not composition_valide: return

	delegation = await ouvrir_delegation()
	if delegation == null or not await choisir(delegation, 1, "vides"): return
	app._navigate("Composition")
	await process_frame
	composition = app.find_child("FeuilleMode", true, false) as OptionButton
	if not verifier_liste(composition, 1, "Composition après l’Avant-match"): return
	await capture("composition-fermee-vides")
	if not await choisir(composition, 0, "manuel"): return
	delegation = await ouvrir_delegation()
	verifier_liste(delegation, 0, "Avant-match après la Composition")

	var postes_vides := []
	for poste in range(19, 23):
		postes_vides.append({"slot": poste, "playerId": null})
	if not await Parcours.command_wait(app, self, verifier, "set_lineup", {"changes": postes_vides}): return
	var statut: Dictionary = app.model.meta.get("feuille", {})
	verifier(statut.get("complete") == false and int(statut.get("compte", 0)) == 19 and int(statut.get("requis", 0)) == 23, "Le moteur annonce une feuille à 19/23")
	app._navigate("Préparation")
	verifier(app.primary_text() == "COMPOSITION  →", "Continuer annonce la Composition")
	app.primary_action()
	verifier(app.route == "Composition", "Continuer ouvre la Composition")
	app._navigate("Match")
	await process_frame
	coup = app.find_child("MatchKickoff", true, false) as Button
	var deleguer := app.find_child("MatchOpenDelegation", true, false) as Button
	verifier(coup != null and coup.disabled and coup.accessibility_description == "Fermé : Feuille 19/23", "Coup d’envoi inactif avec le compteur de places")
	verifier(deleguer != null and deleguer.disabled and deleguer.accessibility_description == "Fermé : Feuille 19/23", "Délégation inactive avec le compteur de places")
	await capture("jour-de-match-feuille-incomplete")
	# Pastille « Incomplète » du bandeau (14/12/2026) : rouge avec « Je fais moi-même » ; neutre quand le staff compose.
	app._navigate("Composition")
	await process_frame
	var vides_staff := []
	for poste in range(19, 23): vides_staff.append({"slot": poste, "playerId": null})
	var manuel_rouge := _couleur_validite()
	verifier(manuel_rouge == Color("e8736a") or manuel_rouge.r > manuel_rouge.b + .15, "Je fais moi-même : « Incomplète » en alerte (rouge)")
	var liste_staff := app.find_child("FeuilleMode", true, false) as OptionButton
	if liste_staff != null and await choisir(liste_staff, 2, "staff"):
		# Le moteur peut compléter la feuille dès le réglage : on la revide pour juger la pastille d'une feuille incomplète.
		if not await Parcours.command_wait(app, self, verifier, "set_lineup", {"changes": vides_staff}): return
		app._navigate("Composition")
		await process_frame
		var pastille := app.find_child("TacticsValidity", true, false)
		var staff_couleur := _couleur_validite()
		verifier(pastille != null and staff_couleur.b > staff_couleur.r, "Le staff compose : « Incomplète » sans alerte rouge")
		verifier(app.find_child("TacticsCorriger", true, false) != null, "Le staff compose : le clic mène toujours à la place à corriger")
		liste_staff = app.find_child("FeuilleMode", true, false) as OptionButton
		if liste_staff != null and await choisir(liste_staff, 0, "manuel"):
			app._navigate("Composition")
			await process_frame
			verifier(_couleur_validite() == manuel_rouge, "Retour à « Je fais moi-même » : alerte rouge identique")

func _couleur_validite() -> Color:
	var mot := app.find_child("TacticsValidityTexte", true, false) as Label
	return mot.get_theme_color("font_color") if mot != null else Color.BLACK
