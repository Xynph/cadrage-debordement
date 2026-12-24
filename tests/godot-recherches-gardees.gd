extends SceneTree
## Recrutement, recherches gardées (recherches_gardees.gd) : Godot réel + worker réel, carrière Monde.
## Lancement « garder » : filtres et tri posés au clic, « Garder », rappel après « Réinitialiser », suppression, huit au plus.
## Lancement « relancer » (même profil) : les recherches sont toujours là. Ligne RECHERCHES_GARDEES {checks, failures}.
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
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null
func press(name: String) -> bool:
	var b := node(name) as Button
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Bouton " + name)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle(12)
	return true
func etat() -> Dictionary: return app.management_ui.market
func eteint() -> bool:
	var b := node("MarketSaveSearch") as Button
	return b != null and b.disabled
func lignes() -> Array: return (node("CarnetMarket")._filtered() as Array).map(func(p: Dictionary): return str(p.id))

func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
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

## Rien ne sort de l'écran et aucune pastille ne chevauche une autre dans la zone des filtres.
func rien_ne_se_chevauche(cle: String) -> void:
	var page := node("CarnetMarket")
	var boutons: Array = page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		return b.is_visible_in_tree() and (str(b.name).begins_with("SavedSearch") or str(b.name).begins_with("PostePastille_") or str(b.name) in ["MarketSaveSearch", "CompareMarket", "RechercheCibleeOuvrir", "MarketReset", "OpenScoutMission", "OpenPlayerSales", "OpenTransferAffairs", "OpenExpiringContracts"]))
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var table := node("ImmersiveMarketTable")
	for i in boutons.size():
		var a: Rect2 = boutons[i].get_global_rect()
		check(fenetre.encloses(a), "%s : %s dans la fenêtre" % [cle, boutons[i].name])
		check(not a.intersects(table.get_global_rect()), "%s : %s au-dessus du tableau" % [cle, boutons[i].name])
		check(str(boutons[i].tooltip_text).is_empty() or not str(boutons[i].name).begins_with("SavedSearch"), "%s : aucune bulle (%s)" % [cle, boutons[i].name])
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
	# Le Recrutement s'ouvre sur la Base des joueurs : le tableau (et son entrée « Recherche ciblée ») est un cran plus loin.
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(15)
	if partie == "garder": await garder()
	else: await relancer()
	print("RECHERCHES_GARDEES ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func garder() -> void:
	await press("MarketTab1")
	check(Gardees.liste(app).is_empty() and node("MarketSavedSearches") == null, "Aucune recherche au départ, aucune rangée")
	# À l’ouverture, le poste du besoin du club est déjà choisi : « Réinitialiser » enlève tout.
	if node("MarketReset") != null and not (node("MarketReset") as Button).disabled: await press("MarketReset")
	check(eteint(), "Sans filtre ni tri : « Garder » éteint %s" % str(Gardees.criteres(etat())))
	var haut: float = node("ImmersiveMarketTable").position.y
	await press("MarketAge_0")
	await press("PostePastille_" + str(load("res://ui/immersive08/listes_joueurs.gd").GROUPES[0][0]))
	await press("MarketSort_Âge")
	check(not eteint(), "Filtres posés : « Garder » allumé")
	var attendu := Gardees.criteres(etat())
	var visibles := lignes()
	await press("MarketSaveSearch")
	check(Gardees.liste(app).size() == 1 and Gardees.liste(app)[0] == attendu, "Recherche gardée : %s" % str(Gardees.liste(app)))
	var rappel := node("SavedSearch_0") as Button
	check(rappel != null and rappel.text.contains("≤ 22 ans") and rappel.text.contains("Âge"), "Pastille : filtres et tri (%s)" % (rappel.text if rappel != null else "absente"))
	check(eteint(), "Déjà gardée : « Garder » éteint")
	check(node("ImmersiveMarketTable").position.y > haut, "La rangée prend sa place au-dessus du tableau")
	await press("MarketReset")
	await press("MarketTab0")
	check(Gardees.criteres(etat()) != attendu, "Filtres changés")
	await press("SavedSearch_0")
	check(Gardees.criteres(etat()) == attendu and int(etat().immersive_tab) == 1, "Un clic rappelle filtres et tri, sur « Recherche »")
	check(lignes() == visibles, "Même liste, même ordre")
	# La saisie et le tri tiennent la rangée à jour sans reconstruire l'écran.
	var champ := node("MarketSearch") as LineEdit
	champ.text = "a"
	champ.text_changed.emit("a")
	await settle()
	check(not eteint(), "Saisie : « Garder » rallumé")
	await press("MarketSaveSearch")
	check(Gardees.liste(app).size() == 2, "Deuxième recherche (texte)")
	for budget in 3:
		await press("MarketBudget_%d" % budget)
		await press("MarketSaveSearch")
	for dispo in 2:
		await press("MarketAvailability_%d" % dispo)
		await press("MarketSaveSearch")
	await press("MarketObservation_1")
	await press("MarketSaveSearch")
	check(Gardees.liste(app).size() == Gardees.MAX, "Huit recherches")
	await press("MarketObservation_0")
	var plein := node("MarketSaveSearch") as Button
	check(plein.disabled and plein.text == "Garder 8/8", "Rangée pleine : « Garder 8/8 » éteint")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(t)
		rien_ne_se_chevauche("%d, huit recherches" % t.x)
		await capture("recherches-huit-%d" % t.x)
	for i in 5: await press("SavedSearchDelete_%d" % (Gardees.liste(app).size() - 1))
	check(Gardees.liste(app).size() == 3 and node("SavedSearch_3") == null, "Supprimées d'un clic")
	await press("SavedSearch_0")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(t)
		rien_ne_se_chevauche("%d, trois recherches" % t.x)
		await capture("recherches-trois-%d" % t.x)

func relancer() -> void:
	var recherches := Gardees.liste(app)
	check(recherches.size() == 3, "Après fermeture : trois recherches (%d)" % recherches.size())
	if recherches.size() != 3: return
	await press("SavedSearch_0")
	check(Gardees.criteres(etat()) == recherches[0] and str(recherches[0].age_filter) == "≤ 22 ans" and str(recherches[0].sort) == "Âge", "Filtres et tri retrouvés")
	await capture("recherches-apres-relance-1920")
	for i in 3: await press("SavedSearchDelete_0")
	check(Gardees.liste(app).is_empty() and node("MarketSavedSearches") == null, "Plus aucune : la rangée disparaît")
	app.remove_meta(Gardees.META)
	check(Gardees.liste(app).is_empty(), "Suppression écrite")
	# Fichier abîmé : aucune recherche, pas d'erreur.
	var fichier := FileAccess.open(str(app.call("_profile_path")).path_join(Gardees.FICHIER), FileAccess.WRITE)
	fichier.store_string("{abîmé")
	fichier.close()
	app.remove_meta(Gardees.META)
	check(Gardees.liste(app).is_empty(), "Fichier abîmé ignoré")
