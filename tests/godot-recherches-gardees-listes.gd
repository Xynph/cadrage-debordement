extends SceneTree
## Recherches gardées de l'Effectif et des Statistiques (recherches_gardees.gd, gardees_rangee.gd) : Godot réel + worker réel,
## carrière Monde. Lancement « garder » : filtres posés au clic, « Garder », rappel, suppression, plafond (huit à l'Effectif,
## quatre aux Statistiques), mise en page à 1280 et 1920. Lancement « relancer » (même profil) : les recherches sont toujours
## là, et le Recrutement n'a rien gardé. Ligne RECHERCHES_LISTES {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const Gardees = preload("res://ui/immersive08/recherches_gardees.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_RECHERCHES_CAPTURES")
var partie := OS.get_environment("CD_RECHERCHES_PARTIE")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty() or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func node(name: String) -> Control:
	return app.find_child(name, true, false) as Control
func press(name: String) -> bool:
	var b := node(name) as Button
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Bouton " + name)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle(12)
	return true
## Choix dans le menu « Poste » de la bande de filtres (postes et groupes, comme au clic).
func choisir_poste(valeur: String) -> bool:
	var menu := app.find_child("RosterPosition", true, false) as OptionButton
	check(menu != null and menu.is_visible_in_tree(), "Menu Poste présent")
	if menu == null: return false
	for i in menu.item_count:
		if str(menu.get_item_metadata(i)) != valeur: continue
		menu.select(i)
		menu.item_selected.emit(i)
		await settle(12)
		return true
	check(false, "Entrée du menu Poste : " + valeur)
	return false
func focus() -> String:
	var f := app.get_viewport().gui_get_focus_owner()
	return str(f.name) if f != null else ""
func eteint(nom: String) -> bool:
	var b := node(nom) as Button
	return b != null and b.disabled
func effectif() -> Dictionary: return app.management_ui.roster
func stats() -> Dictionary: return app.management_ui.competition
func liste_effectif() -> Array: return Gardees.liste(app, Gardees.EFFECTIF)
func liste_stats() -> Array: return Gardees.liste(app, Gardees.STATS)
func joueurs() -> Array: return (node("CarnetSquad")._players() as Array).map(func(p: Dictionary): return str(p.id))

func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	app.coach.close()
	await settle(12)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(sortie)
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
	app._render(false)
	await settle(12)

## Pastilles de la zone : dans la fenêtre, sans bulle, texte jamais sous 11 px affichés, sans chevauchement.
func rien_ne_se_chevauche(cle: String, page: String, prefixes: Array, table: String) -> void:
	var racine := node(page)
	var boutons: Array = racine.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		if not b.is_visible_in_tree(): return false
		for p: String in prefixes:
			if str(b.name).begins_with(p): return true
		return false)
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var tableau := node(table) if not table.is_empty() else null
	for i in boutons.size():
		var a: Rect2 = boutons[i].get_global_rect()
		check(fenetre.encloses(a), "%s : %s dans la fenêtre" % [cle, boutons[i].name])
		if tableau != null: check(not a.intersects(tableau.get_global_rect()), "%s : %s au-dessus du tableau" % [cle, boutons[i].name])
		check(str(boutons[i].tooltip_text).is_empty(), "%s : aucune bulle (%s)" % [cle, boutons[i].name])
		if str(boutons[i].name).begins_with("SavedSearchDelete"):
			# Croix collée à sa pastille, et ordre du clavier : pastille → croix → pastille suivante.
			var rang := str(boutons[i].name).trim_prefix("SavedSearchDelete_")
			var pastille := node("SavedSearch_" + rang)
			var ecart: float = boutons[i].get_global_rect().position.x - pastille.get_global_rect().end.x
			check(ecart >= -1.0 and ecart <= 6.0, "%s : croix %s collée à sa pastille (%.1f px)" % [cle, rang, ecart])
			check(pastille.get_node((pastille as Button).focus_neighbor_right) == boutons[i], "%s : flèche droite, pastille %s → sa croix" % [cle, rang])
			if node("SavedSearch_%d" % (int(rang) + 1)) != null: check((boutons[i] as Button).get_node((boutons[i] as Button).focus_neighbor_right) == node("SavedSearch_%d" % (int(rang) + 1)), "%s : flèche droite, croix %s → pastille suivante" % [cle, rang])
			# Croix lisible à toute taille : icône d'au moins 12 px, centrée dans la pastille, zone d'au moins 20 px.
			var croix := boutons[i] as Button
			var icone := croix.get_theme_constant("icon_max_width")
			var marge := croix.get_theme_stylebox("normal").content_margin_left
			check(icone >= 12 and croix.size.x >= 20.0 and croix.size.y >= 20.0 and 2.0 * marge + float(icone) <= croix.size.x + 1.0, "%s : croix lisible (icône %d, marge %.1f, zone %s)" % [cle, icone, marge, str(croix.size)])
		if str(boutons[i].name).begins_with("SavedSearch") and not str(boutons[i].name).begins_with("SavedSearchDelete"): check(boutons[i].get_theme_font_size("font_size") >= 11 or str(boutons[i].text).is_empty(), "%s : texte ≥ 11 px (%s)" % [cle, boutons[i].name])
		for j in range(i + 1, boutons.size()):
			check(not a.grow(-1).intersects((boutons[j] as Button).get_global_rect().grow(-1)), "%s : %s ne chevauche pas %s" % [cle, boutons[i].name, boutons[j].name])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	await wait_engine()
	if partie == "garder":
		check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
		await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	app.coach.close()
	if partie == "garder": await garder()
	else: await relancer()
	print("RECHERCHES_LISTES ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func ouvrir_effectif() -> void:
	app._navigate("Effectif", false)
	await settle(15)

## Compétitions › Statistiques sur la vue voulue, projection du moteur reçue.
func ouvrir_stats(vue: String) -> void:
	app._clear_dialogs()
	app.management_ui.erase("competition_page")
	if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
	app.management_ui.competition.tab = "stats"
	app.management_ui.competition.stats_vue = vue
	app._navigate("Classements")
	await settle(12)
	var until := Time.get_ticks_msec() + 90000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(12)

func garder() -> void:
	# --- Effectif
	await ouvrir_effectif()
	check(liste_effectif().is_empty() and node("RosterSavedSearches") == null, "Effectif : aucune recherche au départ, aucune rangée")
	check(eteint("RosterSaveSearch"), "Effectif : sans filtre, « Garder » éteint %s" % str(Gardees.criteres(effectif(), Gardees.EFFECTIF)))
	var haut: float = node("ImmersiveRosterTable").position.y
	await press("RosterChip_avants")
	var avants := joueurs()
	check(not eteint("RosterSaveSearch"), "Effectif : filtre posé, « Garder » allumé")
	await press("RosterSaveSearch")
	check(liste_effectif().size() == 1 and liste_effectif()[0] == Gardees.criteres(effectif(), Gardees.EFFECTIF), "Effectif : recherche gardée %s" % str(liste_effectif()))
	var rappel := node("SavedSearch_0") as Button
	check(rappel != null and rappel.text.contains("Avants"), "Effectif : pastille nommée (%s)" % (rappel.text if rappel != null else "absente"))
	check(eteint("RosterSaveSearch"), "Effectif : déjà gardée, « Garder » éteint")
	check(node("ImmersiveRosterTable").position.y > haut, "Effectif : la rangée prend sa place au-dessus du tableau")
	await press("RosterChip_tous")
	check(str(effectif().family) == "Tous", "Effectif : filtre retiré")
	await press("SavedSearch_0")
	check(str(effectif().family) == "Avants" and app.roster_filter == "Avants", "Effectif : un clic rappelle le filtre (%s)" % str(effectif().family))
	check(joueurs() == avants, "Effectif : même liste")
	# Sens du tri puis texte : chacun rallume « Garder » sans reconstruire l'écran.
	node("CarnetSquad")._choix_menu(500)
	await settle()
	check(not eteint("RosterSaveSearch"), "Effectif : tri changé, « Garder » rallumé")
	await press("RosterSaveSearch")
	check(liste_effectif().size() == 2 and (node("SavedSearch_1") as Button).text.contains("▼"), "Effectif : deuxième recherche (tri)")
	var champ := node("RosterSearch") as LineEdit
	champ.text = "a"
	champ.text_changed.emit("a")
	await settle()
	check(not eteint("RosterSaveSearch"), "Effectif : saisie, « Garder » rallumé")
	await press("RosterSaveSearch")
	check(liste_effectif().size() == 3, "Effectif : troisième recherche (texte)")
	champ = node("RosterSearch") as LineEdit
	champ.text = ""
	champ.text_changed.emit("")
	await settle()
	for puce: String in ["arrieres", "indisponibles", "fin", "surveiller"]:
		await press("RosterChip_" + puce)
		await press("RosterSaveSearch")
	check(liste_effectif().size() == 7, "Effectif : sept recherches (%d)" % liste_effectif().size())
	await choisir_poste("groupe=" + str(load("res://ui/immersive08/listes_joueurs.gd").GROUPES[0][0]))
	await press("RosterSaveSearch")
	check(liste_effectif().size() == Gardees.MAX, "Effectif : huit recherches")
	await press("RosterChip_tous")
	var plein := node("RosterSaveSearch") as Button
	check(plein.disabled and plein.text == "Garder 8/8", "Effectif : rangée pleine, « Garder 8/8 » éteint")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(t)
		rien_ne_se_chevauche("Effectif %d, huit recherches" % t.x, "CarnetSquad", ["SavedSearch", "RosterSaveSearch", "RosterChip_", "RosterPosition", "OpenComparison", "RosterOpenLocker"], "ImmersiveRosterTable")
		for i in 8: check(not (node("SavedSearch_%d" % i) as Button).text.contains("…"), "Effectif %d : pastille gardée %d entière, aucun mot coupé (%s)" % [t.x, i, (node("SavedSearch_%d" % i) as Button).text])
		await capture("effectif-huit-%d" % t.x)
	for i in 6: await press("SavedSearchDelete_%d" % (liste_effectif().size() - 1))
	check(liste_effectif().size() == 2 and node("SavedSearch_2") == null, "Effectif : supprimées d'un clic")
	# --- Statistiques
	await ouvrir_stats("joueurs")
	check(liste_stats().is_empty() and node("StatsSavedSearches") == null, "Stats : aucune recherche au départ")
	check(eteint("StatsGarder"), "Stats : vue par défaut, « Garder » éteint")
	await press("StatsFamille_defense")
	check(not eteint("StatsGarder"), "Stats : famille choisie, « Garder » allumé")
	await press("StatsGarder")
	check(liste_stats().size() == 1 and liste_stats()[0] == Gardees.criteres(stats(), Gardees.STATS), "Stats : vue gardée %s" % str(liste_stats()))
	check(focus() == "SavedSearch_0", "Stats : après « Garder », le focus passe à la pastille (%s)" % focus())
	rappel = node("SavedSearch_0") as Button
	check(rappel != null and rappel.text.contains("Défense") and rappel.text.contains("Joueurs"), "Stats : pastille nommée (%s)" % (rappel.text if rappel != null else "absente"))
	check(eteint("StatsGarder"), "Stats : déjà gardée, « Garder » éteint")
	await press("StatsVue_clubs")
	await press("StatsPaire_2")
	await press("StatsGarder")
	check(liste_stats().size() == 2 and (node("SavedSearch_1") as Button).text.contains("Conquête"), "Stats : vue Clubs gardée (%s)" % str(liste_stats()))
	await press("SavedSearch_0")
	check(focus() == "SavedSearch_0", "Stats : après un rappel, le focus reste sur la pastille (%s)" % focus())
	check(str(stats().stats_vue) == "joueurs" and stats().stats_colonnes == ["plaquages", "recuperations", "plaquagesManques"] and node("StatsClassements") != null, "Stats : un clic rappelle la vue et la famille")
	await press("StatsVue_saison")
	await press("StatsGarder")
	await press("StatsVue_clubs")
	await press("StatsPaire_3")
	await press("StatsGarder")
	check(liste_stats().size() == 4, "Stats : quatre vues")
	await press("StatsPaire_1")
	var plein_stats := node("StatsGarder") as Button
	check(plein_stats.disabled and plein_stats.text == "Garder 4/4", "Stats : rangée pleine, « Garder 4/4 » éteint")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(t)
		rien_ne_se_chevauche("Stats %d, quatre vues" % t.x, "CarnetStandings", ["SavedSearch", "StatsGarder", "StatsVue_"], "")
		for i in 4: check(not (node("SavedSearch_%d" % i) as Button).text.contains("…"), "Stats %d : libellé %d lisible, sans mot coupé (%s)" % [t.x, i, (node("SavedSearch_%d" % i) as Button).text])
		await capture("stats-quatre-%d" % t.x)
	for i in 2: await press("SavedSearchDelete_%d" % (liste_stats().size() - 1))
	check(liste_stats().size() == 2 and node("SavedSearch_2") == null, "Stats : supprimées d'un clic")
	check(Gardees.liste(app).is_empty(), "Le Recrutement n'a rien gardé")

func relancer() -> void:
	check(liste_effectif().size() == 2, "Après fermeture : deux recherches d'Effectif (%d)" % liste_effectif().size())
	check(liste_stats().size() == 2, "Après fermeture : deux vues de Statistiques (%d)" % liste_stats().size())
	if liste_effectif().size() == 2:
		await ouvrir_effectif()
		await press("SavedSearch_0")
		check(Gardees.criteres(effectif(), Gardees.EFFECTIF) == liste_effectif()[0] and str(effectif().family) == "Avants", "Effectif : filtre retrouvé")
		await capture("effectif-apres-relance-1920")
		for i in 2: await press("SavedSearchDelete_0")
		check(liste_effectif().is_empty() and node("RosterSavedSearches") == null, "Effectif : plus aucune, la rangée disparaît")
	if liste_stats().size() == 2:
		await ouvrir_stats("joueurs")
		await press("SavedSearch_0")
		check(Gardees.criteres(stats(), Gardees.STATS) == liste_stats()[0] and stats().stats_colonnes == ["plaquages", "recuperations", "plaquagesManques"], "Stats : vue retrouvée")
		await capture("stats-apres-relance-1920")
		for i in 2: await press("SavedSearchDelete_0")
		check(liste_stats().is_empty() and node("StatsSavedSearches") == null, "Stats : plus aucune, la rangée disparaît")
	check(Gardees.liste(app).is_empty(), "Le Recrutement n'a rien gardé")
	# Fichier abîmé : aucune recherche, pas d'erreur.
	for famille: String in [Gardees.EFFECTIF, Gardees.STATS]:
		var fichier := FileAccess.open(str(app.call("_profile_path")).path_join(str(Gardees.FAMILLES[famille].fichier)), FileAccess.WRITE)
		fichier.store_string("{abîmé")
		fichier.close()
		app.remove_meta(str(Gardees.FAMILLES[famille].meta))
		check(Gardees.liste(app, famille).is_empty(), "Fichier abîmé ignoré (%s)" % famille)
