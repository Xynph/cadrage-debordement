extends "godot-guide-integration.gd"
## Clic tenu sur « Aide du coach » pendant la vraie mesure de la machine (accord de Léo via le directeur, 03/12/2026),
## à part de godot-guide-integration-2 : la mesure réelle peut durer jusqu'à 60 s, hors du budget de cette suite.
func tailles_creation() -> Array:
	return [Vector2i(1920,1080)]
## Geste réel : la page Réglages ouverte, la mesure de la machine
## (league_benchmark) lancée pour de bon, un appui souris tenu sur « Aide du coach » jusqu'à l'arrivée de la réponse
## (qui redessine la page et détruit le bouton), puis le relâchement : l'aide doit s'ouvrir. Le contrôle simulé de
## godot-guide-integration-2 (état d'attente posé à la main) restait vert sans le correctif de render_on_release.
func appui_souris(point: Vector2, enfonce: bool) -> void:
	var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.position = point; event.global_position = point
	event.pressed = enfonce; event.button_mask = MOUSE_BUTTON_MASK_LEFT if enfonce else 0
	root.push_input(event, true); await process_frame
func aide_sous_clic_tenu() -> void:
	app.coach.close(); await settle()
	app._navigate("Bureau"); await settle(); await moteur_libre()
	app.management_ui.erase("league_benchmark"); app.management_ui.erase("league_benchmark_requested")
	# Cache de la mesure (profil du moteur et modèle) retiré : la page déclenche une vraie mesure, pas une relecture.
	for dossier in [OS.get_environment("CD_GODOT_DATA_DIR"), OS.get_environment("CD_GODOT_DATA_DIR").path_join("PrototypeGodot"), str(app.model.get("meta", {}).get("dataDir", ""))]:
		if not dossier.is_empty(): DirAccess.remove_absolute(dossier.path_join("banc-essai.json"))
	app.model.get("meta", {}).erase("leagueBenchmark")
	app._navigate("Réglages"); await settle()
	var tabs := app.find_child("PreferencesTabs", true, false) as TabContainer
	check(tabs != null, "Page Réglages ouverte pour le clic tenu")
	if tabs == null: return
	var attente := Time.get_ticks_msec() + 5000
	while not app.waiting and Time.get_ticks_msec() < attente: await process_frame
	check(app.waiting and app.last_command == "league_benchmark", "Vraie mesure de la machine en cours")
	var barre := tabs.get_tab_bar()
	var onglet: Vector2 = barre.get_global_transform() * barre.get_tab_rect(2).get_center()
	await appui_souris(onglet, true); await appui_souris(onglet, false)
	check(tabs.current_tab == 2, "Clic réel sur l'onglet Affichage")
	await settle()
	var bouton := app.find_child("PreferencesCoachHelp", true, false) as Button
	check(bouton != null and bouton.is_visible_in_tree(), "Aide du coach visible dans l'onglet Affichage")
	if bouton == null: return
	var defilement: Node = bouton.get_parent()
	while defilement != null and not defilement is ScrollContainer: defilement = defilement.get_parent()
	if defilement != null: (defilement as ScrollContainer).ensure_control_visible(bouton); await settle()
	var point := bouton.get_global_rect().get_center()
	var mesure_finie: bool = not app.waiting
	await appui_souris(point, true)
	check(app.pointer_held, "Appui souris tenu sur Aide du coach")
	var limite := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	await settle()
	check(not mesure_finie, "Le clic a bien eu lieu pendant la mesure")
	await appui_souris(point, false)
	await settle(); await settle()
	check(app.coach.visible and app.coach.expanded, "Aide du coach tenue pendant la mesure : l'aide s'ouvre au relâchement")
	var apres := app.find_child("PreferencesTabs", true, false) as TabContainer
	check(apres != null and apres.current_tab == 2, "Après la mesure, la page Réglages garde l'onglet Affichage choisi")
	app.coach.close(); await settle()
func corps() -> void:
	await aide_sous_clic_tenu()
