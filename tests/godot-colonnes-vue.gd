extends SceneTree
## Vue de colonnes des listes de joueurs (Effectif, Tactique) sur une vraie carrière Monde : cliqué-déposé des en-têtes,
## tri au clic conservé, fenêtre « Colonnes », « Vue par défaut », une vue par écran, gardée après fermeture du jeu.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 14: await process_frame

func wait_worker() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	await settle()

func ouvrir_jeu() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_worker()
	app.timer.stop()

func fermer_jeu() -> void:
	app.closing = true
	app.bridge.stop()
	await settle()
	root.remove_child(app)
	app.queue_free()
	await settle()

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func fichier() -> Dictionary:
	var chemin := str(app._profile_path()).path_join("colonnes.json")
	if not FileAccess.file_exists(chemin): return {}
	return JSON.parse_string(FileAccess.get_file_as_string(chemin)).vues

func souris(point: Vector2, bouton: MouseButton, appuye: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = bouton
	e.pressed = appuye
	e.position = point
	e.global_position = point
	if appuye and bouton == MOUSE_BUTTON_LEFT: e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)
	await process_frame

var pointeur := Vector2.ZERO

func survol(point: Vector2, appuye: bool) -> void:
	var e := InputEventMouseMotion.new()
	# Godot ne commence un glisser qu'après un déplacement relatif cumulé.
	e.relative = point - pointeur
	pointeur = point
	e.position = point
	e.global_position = point
	if appuye: e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)
	await process_frame

func cliquer(nom: String, bouton: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var c := noeud(nom)
	check(c != null and c.is_visible_in_tree(), "Cible présente : " + nom)
	if c == null: return
	var point := c.get_global_rect().get_center()
	await survol(point, false)
	await souris(point, bouton, true)
	await souris(point, bouton, false)
	await settle()

func glisser(source: String, cible: String) -> void:
	var a := noeud(source)
	var b := noeud(cible)
	check(a != null and b != null, "Glisser %s sur %s" % [source, cible])
	if a == null or b == null: return
	var depart := a.get_global_rect().get_center()
	var arrivee := b.get_global_rect().get_center()
	await survol(depart, false)
	await souris(depart, MOUSE_BUTTON_LEFT, true)
	for i in range(1, 9): await survol(depart.lerp(arrivee, i / 8.0), true)
	await souris(arrivee, MOUSE_BUTTON_LEFT, false)
	await settle()

## Clés des colonnes de l'Effectif, de gauche à droite.
func colonnes_effectif() -> Array:
	var page: Node = noeud("ImmersiveRosterTable").get_parent()
	var liste: Array = page._colonnes_actives.duplicate()
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return a.x < b.x)
	return liste.map(func(c: Dictionary): return str(c.k))

func colonnes_tactique() -> Array:
	var Liste: Script = load("res://ui/immersive08/tactics_liste.gd")
	var places: Dictionary = Liste.places(app)
	var cles: Array = places.keys().filter(func(c: String): return c not in ["grip", "slot", "face"])
	cles.sort_custom(func(a: String, b: String): return places[a][0] < places[b][0])
	return cles

## Aucune colonne ne mord sur la suivante.
func sans_chevauchement(contexte: String) -> void:
	var page: Node = noeud("ImmersiveRosterTable").get_parent()
	var liste: Array = page._colonnes_actives.duplicate()
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return a.x < b.x)
	for i in range(1, liste.size()):
		check(liste[i - 1].x + liste[i - 1].w <= liste[i].x + 1.0, "%s : %s ne mord pas sur %s" % [contexte, liste[i - 1].k, liste[i].k])
	check(liste[-1].x + liste[-1].w <= page._lt - 70.0, "%s : la dernière colonne laisse le comparateur" % contexte)

## Composition : aucune valeur d'une colonne ajoutée n'est coupée (vérificateur du lot A, 10/12/2026 : « 200 cm »
## affiché « 200 c » à 1280 sans la colonne « État »). Les lignes hors écran sont posées aussi.
func valeurs_entieres(contexte: String) -> void:
	var liste := noeud("TacticsListe")
	var lues := 0
	var coupees: Array = []
	for e: Node in liste.find_children("TacticsRow_*", "Label", true, false):
		var l := e as Label
		if l.is_queued_for_deletion(): continue
		lues += 1
		var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if voulu > l.size.x + 0.5: coupees.append("%s (%.0f pour %.0f)" % [l.text, voulu, l.size.x])
	check(lues > 20 and coupees.is_empty(), "%s : valeurs entières (%d lues, coupées : %s)" % [contexte, lues, coupees.slice(0, 6)])

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_COLONNES_CAPTURES")
	if DisplayServer.get_name() == "headless" or dossier.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func composition_chargee() -> void:
	var Vue: Script = load("res://ui/immersive08/colonnes_vue.gd")
	var grands := 0
	for p: Dictionary in app.model.squad:
		var faits: Variant = p.get("playerFacts")
		if faits is Dictionary:
			faits["heightCm"] = [200, 202, 208][grands % 3]
			faits["weightKg"] = 148
			grands += 1
	var vues := {
		"sans-etat": ["pos", "name", "info", "note", "condition", "forme", "salaire", "taille", "poids"],
		"avec-etat": ["pos", "name", "info", "note", "condition", "salaire", "taille", "poids", "etat"],
		"tout": ["pos", "autres", "name", "info", "note", "potentiel", "condition", "forme", "moral", "moyenne", "fatigue", "minutes", "age", "contrat", "salaire", "taille", "poids"],
	}
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		await settle()
		for nom: String in vues:
			Vue.enregistrer(app, "tactique", vues[nom])
			app._navigate("Bureau")
			await settle()
			app._navigate("Composition")
			await settle()
			var contexte := "%d %s" % [taille.x, nom]
			var montrees := colonnes_tactique()
			# « tout » demande plus que la place : les dernières colonnes s'effacent, celles qui restent sont entières.
			if nom != "tout": check(vues[nom].all(func(c: String): return c in montrees), "%s : toutes les colonnes demandées (%s)" % [contexte, montrees])
			valeurs_entieres(contexte)
			await capture("composition-%d-%s" % [taille.x, nom])
	Vue.oublier(app, "tactique")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	await ouvrir_jeu()
	app._command("new_career", {"mode": "world-champ", "club": 102})
	await wait_worker()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	var club := int(app.model.club.id)

	# Effectif : vue d'origine, puis cliqué-déposé d'un en-tête ; le tri au clic reste.
	app._navigate("Effectif")
	await settle()
	var origine := colonnes_effectif()
	check(fichier().is_empty(), "Aucune vue enregistrée au départ")
	check(origine.find("autres") == origine.find("poste") + 1, "Origine : autres postes à droite du poste")
	check(origine.find("niveau") < origine.find("age"), "Origine : Niveau avant Âge")
	var tri_avant := [app.management_ui.roster.sort, app.management_ui.roster.descending]
	await glisser("Sort_Âge", "Sort_Niveau")
	var apres := colonnes_effectif()
	check(apres.find("age") == apres.find("niveau") - 1, "Âge déposé à la place de Niveau : " + str(apres))
	check([app.management_ui.roster.sort, app.management_ui.roster.descending] == tri_avant, "Un glisser ne trie pas")
	check(fichier().get("effectif_0", []).find("age") >= 0, "Vue écrite dans le profil")
	sans_chevauchement("1920 déplacée")
	await cliquer("Sort_Âge")
	check(app.management_ui.roster.sort == "Âge", "Le clic sur l'en-tête trie toujours")
	await cliquer("Sort_Âge")
	check(app.management_ui.roster.descending, "Deuxième clic : sens inverse")

	# Fenêtre « Colonnes » : retirer, ajouter, nom toujours là.
	await cliquer("RosterColumnsOpen")
	check(noeud("ColonnesFenetre") != null, "La fenêtre des colonnes s'ouvre")
	check((noeud("ColonnesTuile_joueur") as Button).disabled, "La colonne du nom ne se retire pas")
	await cliquer("ColonnesTuile_age")
	check(noeud("ColonnesFenetre") != null, "La fenêtre reste ouverte après un choix")
	check("age" not in colonnes_effectif(), "Âge retiré")
	check(app.management_ui.roster.sort == "Poste", "Tri d'une colonne retirée : retour au poste")
	# Le salaire est une colonne de départ depuis le tableau commun (choix A de Léo, 28/12/2026) : retiré, puis ajouté.
	check("salaire" in colonnes_effectif(), "Salaire présent au départ")
	await cliquer("ColonnesTuile_salaire")
	check("salaire" not in colonnes_effectif() and noeud("RosterSalary") == null, "Salaire retiré")
	await cliquer("ColonnesTuile_salaire")
	check("salaire" in colonnes_effectif(), "Salaire ajouté")
	check(noeud("RosterSalary") != null, "Les lignes montrent le salaire")
	await cliquer("ColonnesTuile_autres")
	check("autres" not in colonnes_effectif(), "Autres postes retiré")
	await cliquer("ColonnesTuile_autres")
	var avec_autres := colonnes_effectif()
	check(avec_autres.find("autres") == avec_autres.find("poste") + 1, "Autres postes juste à côté du poste : " + str(avec_autres))
	sans_chevauchement("1920 composée")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	await settle()
	check(noeud("ColonnesFenetre") == null, "Échap ferme la fenêtre")
	await cliquer("Sort_Poste", MOUSE_BUTTON_RIGHT)
	check(noeud("ColonnesFenetre") != null, "Clic droit sur un en-tête : la fenêtre")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	await settle()
	var composee := colonnes_effectif()

	# Une vue par écran : Condition garde la sienne, la Tactique aussi.
	app.management_ui.roster.immersive_tab = 1
	app._render(false)
	await settle()
	check("salaire" not in colonnes_effectif() and "fat" in colonnes_effectif(), "L'onglet Condition n'a pas changé")
	app.management_ui.roster.immersive_tab = 0
	app._render(false)
	await settle()
	app._navigate("Composition")
	await settle()
	var tactique := colonnes_tactique()
	check(tactique.find("autres") == tactique.find("pos") + 1, "Tactique : autres postes juste à côté du poste : " + str(tactique))
	await glisser("BenchSort_condition", "BenchSort_note")
	var deplacee := colonnes_tactique()
	check(deplacee.find("condition") == deplacee.find("note") - 1, "Tactique : Condition déposée avant Niveau : " + str(deplacee))
	await cliquer("BenchSort_condition")
	check(app.management_ui.bench_reading.key == "condition", "Tactique : le clic trie toujours")
	await cliquer("TacticsColumnsOpen")
	check((noeud("ColonnesTuile_name") as Button).disabled, "Tactique : le nom ne se retire pas")
	await cliquer("ColonnesTuile_etat")
	await cliquer("ColonnesTuile_moral")
	await cliquer("ColonnesTuile_age")
	check("etat" not in colonnes_tactique() and "age" in colonnes_tactique(), "Tactique : État retiré, Âge ajouté")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	await settle()
	check(noeud("TacticsRowCandidates") != null and noeud("TacticsRow_age") != null, "Sans la colonne État, la place choisie garde « Candidats »")
	var tactique_composee := colonnes_tactique()

	# Fermeture du jeu puis nouvelle partie rechargée : les deux vues sont là.
	await fermer_jeu()
	await ouvrir_jeu()
	if is_instance_valid(app.coach): app.coach.close()
	check(int(app.model.club.id) == club, "La même carrière est rechargée")
	app._navigate("Effectif")
	await settle()
	check(colonnes_effectif() == composee, "Effectif après fermeture : %s / %s" % [colonnes_effectif(), composee])
	app._navigate("Composition")
	await settle()
	check(colonnes_tactique() == tactique_composee, "Tactique après fermeture : %s / %s" % [colonnes_tactique(), tactique_composee])

	# Petite fenêtre : la même vue tient sans chevauchement.
	root.size = Vector2i(1280, 720)
	await settle()
	app._navigate("Bureau")
	await settle()
	app._navigate("Effectif")
	await settle()
	sans_chevauchement("1280 composée")

	# « Vue par défaut » : écran d'origine, sans toucher à l'autre écran.
	await cliquer("RosterColumnsOpen")
	await cliquer("ColonnesDefaut")
	check(not fichier().has("effectif_0") and fichier().has("tactique"), "Seule la vue de l'Effectif est oubliée")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	root.size = Vector2i(1920, 1080)
	await settle()
	app._navigate("Bureau")
	await settle()
	app._navigate("Effectif")
	await settle()
	check(colonnes_effectif() == origine, "Colonnes d'origine retrouvées : %s" % str(colonnes_effectif()))
	app._navigate("Composition")
	await settle()
	await cliquer("TacticsColumnsOpen")
	await cliquer("ColonnesDefaut")
	check(fichier().is_empty(), "Vue de la Tactique oubliée")
	check(colonnes_tactique() == tactique, "Tactique d'origine retrouvée")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	await composition_chargee()
	await fermer_jeu()
	print("COLONNES %d vérifications, %d échec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
