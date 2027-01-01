extends SceneTree
# Fiche joueur complète et mini-fiche au survol (décisions de Léo du 19/11/2026), carrière Monde réelle :
# 36 attributs sur la première page, couleur de chaque palier, chiffre toujours écrit, drapeau d'un flagCode connu,
# survol du (i) du nom (0,5 s) = mini-fiche Control (aucune Window), clic sur le nom = fiche complète, attributs inconnus = « — ».
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const PlayerAttributes = preload("res://ui/player_attributes.gd")
const Identity = preload("res://ui/player_identity.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Notation = preload("res://ui/notation_staff.gd")
const MiniFiche = preload("res://ui/immersive08/mini_fiche.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const FicheRoles = preload("res://ui/immersive08/fiche_roles.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("FICHE JOUEUR : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func windows(node: Node) -> Array:
	var found: Array = []
	for child in node.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion(): found.append(child)
		found.append_array(windows(child))
	return found

func color_of(label: Label) -> Color:
	return label.get_theme_color("font_color")

## Petite fenêtre « Terrain » (maquette B, 08/12/2026) : maillots, légende, « À portée », poste en cours encadré avec
## « Arrêter », aux trois tailles, sans rien de coupé. CD_FICHE_CAPTURES=<dossier> : captures apprendre-<nom>-<largeur>.png.
func joueur_de(id: String) -> Dictionary:
	for p: Dictionary in app.model.squad:
		if str(p.id) == id: return p
	return {}

func presser(nom: String) -> bool:
	var b := app.find_child(nom, true, false) as Button
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Bouton présent : " + nom)
	if b == null: return false
	b.pressed.emit()
	await settle(4)
	await wait_idle()
	await settle(6)
	return true

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
		DisplayServer.window_set_size(v)
	root.size = v
	if DisplayServer.get_name() != "headless": await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_FICHE_CAPTURES")
	if dossier.is_empty(): return
	if is_instance_valid(app.coach): app.coach.close()
	await settle(20)
	await create_timer(1.5).timeout
	root.get_texture().get_image().save_png(dossier.path_join("apprendre-%s-%d.png" % [nom, root.size.x]))

func controle_fenetre(id: String, largeur: int, cible: int) -> void:
	var panneau := app.find_child("ApprendrePosteFenetrePanneau", true, false) as Control
	check(panneau != null and panneau.is_visible_in_tree(), "%d : fenêtre Terrain ouverte" % largeur)
	if panneau == null: return
	var cadre := panneau.get_global_rect()
	check(Rect2(Vector2.ZERO, app.get_viewport_rect().size).grow(1.0).encloses(cadre), "%d : fenêtre entière à l'écran (%s)" % [largeur, cadre])
	for n: Node in panneau.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button): continue
		check(cadre.grow(1.0).encloses(c.get_global_rect()), "%d : %s dans la fenêtre (%s)" % [largeur, c.name, c.get_global_rect()])
		var texte := str(c.get("text"))
		if not texte.is_empty() and (c is Label or c is Button):
			var large := c.get_theme_font("font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
			check(large <= c.size.x + 1.5, "%d : texte entier « %s » (%.0f / %.0f)" % [largeur, texte, large, c.size.x])
	var terrain := panneau.find_child("ApprendreTerrain", true, false) as Control
	var maillots: Array = terrain.get_children() if terrain != null else []
	check(maillots.size() == 15, "%d : quinze maillots sur le terrain (%d)" % [largeur, maillots.size()])
	if largeur == 1280: check(absf(terrain.size.x - 440.0) <= 1.0, "1280 : terrain de 440 px (%.0f)" % terrain.size.x)
	for i in maillots.size():
		check(terrain.get_global_rect().grow(1.0).encloses(maillots[i].get_global_rect()), "%d : maillot %s sur le terrain" % [largeur, maillots[i].name])
		for j in range(i + 1, maillots.size()):
			check(not maillots[i].get_global_rect().grow(-1.0).intersects(maillots[j].get_global_rect()), "%d : maillots séparés %s / %s" % [largeur, maillots[i].name, maillots[j].name])
	var joueur := joueur_de(id)
	# Chaque compte = les maillots qui portent ce libellé (« ★ Son poste » compte à son niveau) ; total des lignes = 15.
	var portes := [0, 0, 0, 0, 0]
	var non_qualifies := 0
	for n in range(1, 16):
		var mot := panneau.find_child("ApprendreMot_%d" % n, true, false) as Label
		var texte := mot.text if mot != null else ""
		if texte == "NON QUALIFIÉ": non_qualifies += 1
		for niveau in 5:
			if texte == Familiarite.mot(niveau).to_upper() or (texte == "★ SON POSTE" and Familiarite.niveau(joueur, n) == niveau): portes[niveau] += 1
	var total := 0
	for niveau in 5:
		var legende := panneau.find_child("ApprendreLegende_%d" % niveau, true, false) as Label
		check(legende != null and legende.text == "%s · %d" % [Familiarite.mot(niveau).to_upper(), portes[niveau]], "%d : légende %s · %d (%s)" % [largeur, Familiarite.mot(niveau), portes[niveau], legende.text if legende != null else "absente"])
		if legende != null: total += int(legende.text.get_slice(" · ", 1))
	var bloques := panneau.find_child("ApprendreLegendeNonQualifie", true, false) as Label
	check((bloques != null) == (non_qualifies > 0), "%d : ligne « Non qualifié » seulement s'il y en a (%d)" % [largeur, non_qualifies])
	if bloques != null:
		check(bloques.text == "NON QUALIFIÉ · %d" % non_qualifies, "%d : légende Non qualifié · %d (%s)" % [largeur, non_qualifies, bloques.text])
		total += int(bloques.text.get_slice(" · ", 1))
	check(total == 15, "%d : compteurs = 15 maillots (%d)" % [largeur, total])
	for n in range(1, 16):
		var libre: bool = n in FicheRoles.postes_a_apprendre(joueur)
		check((panneau.find_child("ApprendreRang_%d" % n, true, false) != null) == (libre and Familiarite.niveau(joueur, n) >= 1), "%d : « À portée » %d" % [largeur, n])
	var encadre := panneau.find_child("ApprendreEnCours", true, false)
	check((encadre != null) == (cible > 0), "%d : poste en cours encadré seulement avec une cible" % largeur)
	if cible > 0 and encadre != null:
		check((panneau.find_child("ApprendreEnCoursPoste", true, false) as Label).text == preload("res://ui/immersive08/liste_etoiles.gd").nom_poste(cible).to_upper(), "%d : encadré au nom du poste" % largeur)
		check(panneau.find_child("ApprendrePosteCible", true, false) != null and panneau.find_child("ApprendrePosteArret", true, false) != null, "%d : maillot cerclé et « Arrêter »" % largeur)
		var vitesse := panneau.find_child("ApprendreVitesse", true, false) as Label
		if vitesse != null:
			var chiffres := RegEx.create_from_string("[0-9]")
			check(chiffres.search(vitesse.text) == null, "%d : estimation du staff en mots, sans chiffre (%s)" % [largeur, vitesse.text])

func check_terrain(id: String) -> void:
	var base := {"age": 27, "injury": 0, "primaryPositions": [8], "positionFamiliarityLevels": [0, 0, 0, 2, 2, 3, 3, 4, 0, 0, 1, 1, 1, 0, 0]}
	check(FicheRoles.vitesse(base, 6)[0] == "▲▲ rapide" and FicheRoles.vitesse(base, 4)[0] == "▲ moyen" and FicheRoles.vitesse(base, 12)[0] == "▲ lent" and FicheRoles.vitesse(base, 1)[0] == "▲ très lent", "Estimation selon la familiarité")
	check(FicheRoles.vitesse(base.merged({"age": 22}, true), 4)[0] == "▲▲ rapide" and FicheRoles.vitesse(base.merged({"age": 33}, true), 6)[0] == "▲ moyen", "Estimation selon l'âge")
	check(FicheRoles.vitesse(base.merged({"injury": 2}, true), 6)[0] == "En pause · blessé" and FicheRoles.vitesse(base, 8).is_empty(), "Blessé : en pause ; poste acquis : rien")
	for v: Vector2i in [Vector2i(2560, 1440), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(v)
		check(root.size.x == v.x, "Fenêtre de jeu en %d (%s)" % [v.x, root.size])
		if not await presser("PlayerLearnPosition"): continue
		controle_fenetre(id, v.x, 0)
		await capture("choix")
		# Clic sur une ligne « À portée » : même effet qu'un clic sur le maillot.
		var cible := 0
		for n in range(15, 0, -1):
			if app.find_child("ApprendreRang_%d" % n, true, false) != null: cible = n
		check(cible > 0, "%d : au moins un poste à portée" % v.x)
		if cible == 0: continue
		await presser("ApprendreRang_%d" % cible)
		check(int(joueur_de(id).get("positionLearning", 0)) == cible, "%d : clic dans « À portée » appliqué au moteur" % v.x)
		await presser("PlayerLearnPosition")
		controle_fenetre(id, v.x, cible)
		await capture("en-cours")
		await presser("ApprendrePosteArret")
		check(joueur_de(id).get("positionLearning") == null and app.find_child("ApprendrePosteFenetrePanneau", true, false) == null, "%d : « Arrêter » arrête et ferme" % v.x)
	# Rôle de l'encadré : la fiche montre ce rôle.
	await presser("PlayerLearnPosition")
	var maillot := 0
	for n in range(15, 3, -1):
		if app.find_child("ApprendrePoste_%d" % n, true, false) != null: maillot = n
	await presser("ApprendrePoste_%d" % maillot)
	await presser("PlayerLearnPosition")
	var puces := app.find_child("ApprendreEnCours", true, false).find_children("ApprendreRole_*", "Button", true, false)
	check(not puces.is_empty(), "Encadré : rôles du poste")
	if not puces.is_empty():
		var role := str(puces[0].name).trim_prefix("ApprendreRole_")
		(puces[0] as Button).pressed.emit()
		await settle(8)
		check(str(app.management_ui.get("fiche_roles", {}).get("role", "")) == role and app.find_child("ApprendrePosteFenetrePanneau", true, false) == null, "Clic sur un rôle : choisi sur la fiche, fenêtre fermée")
	await presser("PlayerLearnPositionStop")
	app.management_ui.erase("fiche_roles")
	app._render(false)
	await settle(8)

## Les 36 valeurs d'une grille : chiffre écrit (ou « — » ivoire-3 si inconnu) et couleur du barème.
func check_grid(root: Node, prefix: String, values: Dictionary, label: String) -> void:
	var count := 0
	var good := 0
	for group: Array in PlayerAttributes.GROUPS:
		for pair: Array in group[1]:
			var node := root.find_child(prefix + str(pair[0]), true, false) as Label
			if node == null: continue
			count += 1
			var value: Variant = values.get(pair[0])
			var expected := PlayerAttributes.caption(value)
			if node.text == expected and not node.text.is_empty() and color_of(node).is_equal_approx(Charte.couleur_attribut(value)) and node.is_visible_in_tree(): good += 1
			else: printerr("  ", label, " ", pair[0], " : « ", node.text, " » ", color_of(node), " attendu « ", expected, " »")
	check(count == 36, label + " : 36 attributs affichés (" + str(count) + ")")
	check(good == 36, label + " : chiffre écrit et couleur du barème pour chacun (" + str(good) + "/36)")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()

	# Barème : six paliers, bornes exactes, inconnu en ivoire-3.
	var paliers := {0:Charte.ATTRIBUT_0, 39:Charte.ATTRIBUT_0, 40:Charte.ATTRIBUT_40, 54:Charte.ATTRIBUT_40, 55:Charte.ATTRIBUT_55, 64:Charte.ATTRIBUT_55,
		65:Charte.ATTRIBUT_65, 74:Charte.ATTRIBUT_65, 75:Charte.ATTRIBUT_75, 84:Charte.ATTRIBUT_75, 85:Charte.ATTRIBUT_85, 99:Charte.ATTRIBUT_85}
	for value: int in paliers: check(Charte.couleur_attribut(value) == paliers[value], "Palier de %d" % value)
	check(Charte.couleur_attribut(null) == Charte.IVOIRE_3, "Valeur inconnue : ivoire-3")
	check([Charte.ATTRIBUT_0, Charte.ATTRIBUT_40, Charte.ATTRIBUT_55, Charte.ATTRIBUT_65, Charte.ATTRIBUT_75, Charte.ATTRIBUT_85] == [Color("ee6f5f"), Color("f2a04a"), Color("d4e35c"), Color("a8d878"), Color("4fcb78"), Color("3debb4")], "Jetons exacts du barème")
	check(Identity.flag_texture("fr") != null and Identity.flag_texture("gb-eng") != null, "Drapeaux en couleur chargés pour un flagCode connu")

	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Effectif")
	await settle(10)
	check(app.find_child("PlayerDossier", true, false) == null and app.find_child("SelectedPlayerCard", true, false) == null, "Effectif : plus de fiche fixe à droite")
	var table := app.find_child("ImmersiveRosterTable", true, false) as Control
	# Panneaux XV / SEMAINE / GROUPE à gauche (21/11/2026) : le tableau prend toute la largeur restante.
	var reserve: float = preload("res://ui/immersive08/panneaux_effectif.gd").reserve(app)
	check(table != null and table.size.x >= (2200 - reserve) * preload("res://ui/immersive08/components.gd").density, "Effectif : le tableau prend la largeur restante")

	# Joueur de l'effectif dont le drapeau existe.
	var target: Dictionary = {}
	for player: Dictionary in app.model.squad:
		var facts: Dictionary = player.get("playerFacts", {})
		if Identity.flag_texture(str(facts.get("flagCode", ""))) != null and PlayerAttributes.detail(player, true).size() == 36:
			target = player
			break
	check(not target.is_empty(), "Un joueur de l'effectif avec drapeau et 36 attributs")
	if target.is_empty(): return finish()
	var id := str(target.id)
	var link := app.find_child("SquadOpenPlayer_" + id.validate_node_name(), true, false) as Button
	var scroll := app.find_child("SquadScroll", true, false) as ScrollContainer
	for frame in 30:
		if link != null: break
		await process_frame
		link = app.find_child("SquadOpenPlayer_" + id.validate_node_name(), true, false) as Button
	check(link != null, "Nom cliquable du joueur dans l'effectif")
	if link == null: return finish()
	if scroll != null: scroll.ensure_control_visible(link)
	await settle()
	check(link.tooltip_text.is_empty(), "Nom : pas d'info-bulle système par-dessus la mini-fiche")

	# Survol du nom : carte joueur (demande de Léo du 21/11/2026, même composant que le direct), Control posé dans la
	# coque, aucune fenêtre, entière à l'écran. Le vrai survol à la souris est contrôlé par godot-poste-carte-survol.
	check(link.get_meta("carte_joueur", "") == id, "Survol du nom : carte joueur branchée")
	var noeud: Node = Carte.montrer(app, id, "squad", link)
	await settle(2)
	var mini := noeud as Control
	check(mini != null and not (noeud is Window) and mini.is_visible_in_tree(), "Survol du nom : la carte joueur apparaît (Control)")
	check(windows(app).is_empty() and windows(root).is_empty(), "Survol : aucune fenêtre ouverte")
	if mini != null:
		var screen := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
		check(screen.encloses(mini.get_global_rect()), "Carte joueur entièrement dans l'écran")
		check_grid(mini, "CarteJoueurAttribut_", PlayerAttributes.detail(target, true), "Carte joueur")
		var nom := mini.find_child("CarteJoueurNom", true, false) as Label
		check(nom != null and nom.text == str(target.name).to_upper(), "Carte joueur : nom du joueur")
		check(mini.find_child("CarteJoueurEtat", true, false) != null and mini.find_child("CarteJoueurPolyvalence", true, false) != null, "Carte joueur : état et postes")
	Carte.cacher(app)
	await settle(2)
	check(Carte.actuelle(app) == null, "La souris quitte le nom : la carte disparaît")

	# Le « i » voisin : même carte.
	var info := app.find_child("CarteJoueurInfo_" + id.validate_node_name(), true, false) as Control
	check(info != null and info.get_meta("carte_joueur", "") == id and info.has_meta("carte_info"), "Petit « i » à côté du nom : seul à ouvrir la carte joueur (survol 0,5 s)")
	check(not link.has_meta("carte_info"), "Le nom lui-même n'ouvre rien au survol")

	# Clavier : focus sur le nom + I.
	link.grab_focus()
	var touche := InputEventKey.new()
	touche.keycode = KEY_I
	touche.pressed = true
	link.gui_input.emit(touche)
	await settle(2)
	check(Carte.actuelle(app) != null, "Focus sur le nom + I : carte joueur")
	link.gui_input.emit(touche)
	await settle(2)
	check(Carte.actuelle(app) == null, "I de nouveau : la carte se ferme")

	# Clic sur le nom : route de la fiche complète.
	link.pressed.emit()
	await settle(8)
	var full := app.find_child("ImmersivePlayerFull", true, false) as Control
	check(app.route == "Effectif" and app.get_meta("immersive08_full_player", false) and app.selected_player == id and full != null, "Clic sur le nom : fiche complète du joueur")
	check(Carte.actuelle(app) == null, "Fiche ouverte : plus de carte joueur")
	if full == null: return finish()
	check(full.find_child("FullPlayerTab1", true, false) == null and full.find_child("FullPlayerTab0", true, false) != null, "Plus d'onglet Attributs : Vue d'ensemble en premier")
	check_grid(full, "PlayerDetailedAttribute_", PlayerAttributes.detail(target, true), "Fiche complète, première page")
	check(full.find_child("LegendeBaremeAttributs", true, false) != null, "Fiche complète : légende du barème")
	for i in 4:
		var moyenne := full.find_child("PlayerDetailedAttributeMoyenne" + str(i), true, false) as Label
		check(moyenne != null and color_of(moyenne).is_equal_approx(Charte.couleur_attribut(int(moyenne.text))), "Moyenne colorée de la famille " + str(i))
	var flag := full.find_child("PlayerOriginFlag", true, false) as TextureRect
	check(flag != null and flag.texture != null, "Bandeau : drapeau du pays chargé")
	var heading := full.find_child("ProfilePlayerName", true, false) as Label
	check(heading != null and heading.text == str(target.name).to_upper(), "Bandeau : nom du joueur")
	# Agent nommé (retour de Léo du 23/11/2026) : « Agent : <nom> » dans le bandeau, clic = sa petite fenêtre.
	var agent_lien := full.find_child("PlayerAgentLink", true, false) as Button
	check(agent_lien != null and agent_lien.text.begins_with("Agent : ") and agent_lien.text.length() > 9, "Bandeau : « Agent : <nom> » cliquable")
	if agent_lien != null:
		agent_lien.pressed.emit()
		await settle(4)
		check(app.find_child("FenetreAgentJoueur", true, false) != null and app.find_child("FenetreAgentClientVise", true, false) != null and windows(app).is_empty(), "Clic sur l'agent : petite fenêtre (Control), joueur surligné")
		preload("res://ui/petite_fenetre.gd").fermer_derniere(self)
		await settle(4)
	check(windows(app).is_empty(), "Fiche complète : aucune fenêtre")

	# Apprendre un poste (choix de Léo du 23/11/2026) : clic = petite fenêtre des postes, un clic sur un poste l'applique
	# (sans Valider), re-clic sur la cible ou ✕ arrête ; ni poste principal ni 1re ligne non qualifiée dans la liste.
	var apprendre := full.find_child("PlayerLearnPosition", true, false) as Button
	check(apprendre != null and (apprendre.find_child("PlayerLearnPositionTexte", true, false) as Label).text == "Apprendre un poste", "Apprendre un poste : bouton sans cible")
	if apprendre != null:
		apprendre.pressed.emit()
		await settle(4)
		var fenetre := app.find_child("ApprendrePosteFenetre", true, false) as Control
		check(fenetre != null and windows(app).is_empty(), "Apprendre un poste : petite fenêtre (Control, pas de fenêtre système)")
		var principaux: Array = target.get("primaryPositions", [])
		var lignes := 0
		var premier := 0
		for n in range(1, 16):
			var l := app.find_child("ApprendrePoste_%d" % n, true, false)
			if l != null:
				lignes += 1
				if premier == 0 and n > 3: premier = n
				check(not (n in principaux), "Apprendre : pas le poste principal %d" % n)
		check(lignes >= 10 and premier > 0, "Apprendre : postes proposés (%d)" % lignes)
		var ligne := app.find_child("ApprendrePoste_%d" % premier, true, false) as Button
		if ligne != null:
			ligne.pressed.emit()
			await wait_idle()
			await settle(6)
			var joueur: Dictionary = {}
			for p: Dictionary in app.model.squad:
				if str(p.id) == id: joueur = p
			check(int(joueur.get("positionLearning", 0)) == premier, "Clic sur un poste : appliqué au moteur sans Valider")
			check(app.find_child("ApprendrePosteFenetre", true, false) == null or not (app.find_child("ApprendrePosteFenetre", true, false) as Control).is_visible_in_tree(), "Clic sur un poste : la fenêtre se ferme")
			var texte := app.find_child("PlayerLearnPositionTexte", true, false) as Label
			check(texte != null and texte.text == "Apprendre un poste : %d · %s" % [premier, preload("res://ui/immersive08/liste_etoiles.gd").nom_poste(premier)], "Cible affichée sur la fiche")
			# Re-clic sur la cible dans la fenêtre : arrêt.
			(app.find_child("PlayerLearnPosition", true, false) as Button).pressed.emit()
			await settle(4)
			(app.find_child("ApprendrePoste_%d" % premier, true, false) as Button).pressed.emit()
			await wait_idle()
			await settle(6)
			for p: Dictionary in app.model.squad:
				if str(p.id) == id: joueur = p
			check(joueur.get("positionLearning") == null, "Re-clic sur la cible : arrêt")
			# ✕ sur la fiche : arrêt.
			(app.find_child("PlayerLearnPosition", true, false) as Button).pressed.emit()
			await settle(4)
			(app.find_child("ApprendrePoste_%d" % premier, true, false) as Button).pressed.emit()
			await wait_idle()
			await settle(6)
			var arret := app.find_child("PlayerLearnPositionStop", true, false) as Button
			check(arret != null, "✕ à côté de la cible")
			if arret != null:
				arret.pressed.emit()
				await wait_idle()
				await settle(6)
				for p: Dictionary in app.model.squad:
					if str(p.id) == id: joueur = p
				check(joueur.get("positionLearning") == null and app.find_child("PlayerLearnPositionStop", true, false) == null, "✕ : arrêt")
		await check_terrain(id)
		full = app.find_child("ImmersivePlayerFull", true, false) as Control

	# Joueur suivant (liste d'origine), puis Échap.
	var ids := Commune.liste(app, "squad")
	var rang := ids.find(id)
	var suivant := app.find_child("FicheSuivant", true, false) as Button
	check(suivant != null and rang >= 0, "Barre : joueur suivant")
	if suivant != null and rang >= 0 and rang < ids.size() - 1:
		suivant.pressed.emit()
		await settle(8)
		check(app.selected_player == ids[rang + 1] and app.find_child("ImmersivePlayerFull", true, false) != null, "Joueur suivant de la liste d'origine")
	var retour := app.find_child("PlayerBackToSquad", true, false) as Button
	retour.pressed.emit()
	await settle(6)
	check(not app.get_meta("immersive08_full_player", false) and app.route == "Effectif", "Retour à l'effectif")

	# Option « Précises » (défaut, 25/11/2026) : une piste d'un autre club montre ses 36 qualités.
	# Jamais observée comprise (Léo, 09/12/2026) : des chiffres ; Niveau et Potentiel inconnus.
	var visible_piste: Dictionary = {}
	for player: Dictionary in app.model.get("market", []):
		if Commune.valeurs(player, "market").size() == 36:
			visible_piste = player
			break
	check(not visible_piste.is_empty(), "Précises : une piste du marché montre ses 36 qualités")
	if not visible_piste.is_empty():
		check(PlayerAttributes.detail(visible_piste).size() == 36 and Notation.texte_champ(visible_piste, "rating", false, app.model) == "?" and Notation.texte_champ(visible_piste, "potential", false, app.model) == "?", "Précises, jamais observée : Niveau et Potentiel inconnus")
		var principaux: Array = visible_piste.get("primaryPositions", [])
		# Jamais observée : sa note au poste est masquée comme son Niveau (Léo, 10/12/2026) ; observée : en lettre.
		var jamais: bool = str(visible_piste.get("knowledge", {}).get("stage", "")) == "unobserved"
		if not principaux.is_empty(): check((int(Notation.lettre_poste(app.model, visible_piste, int(principaux[0]), false).bas) < 0) == jamais, "Précises : note au poste de la piste masquée si jamais observée, en lettre sinon")
	# Option « En fourchette », joueur pas observé : le moteur ne publie aucune qualité, on retire ce qu'il ne publierait pas.
	var piste: Dictionary = {}
	for player: Dictionary in app.model.get("market", []):
		if player != visible_piste:
			piste = player
			break
	if not piste.is_empty():
		piste.attributesV2 = {}
		piste.positionRatings = {}
		piste.erase("niveauCalcule")
		piste.erase("attributesV2Range")
		piste.knowledge = {"owned": false, "stage": "unobserved"}
	check(not piste.is_empty() and Commune.valeurs(piste, "market").is_empty(), "Une piste du marché aux attributs inconnus (En fourchette, pas observée)")
	if not piste.is_empty():
		check(app.navigation_controller.open_entity({"kind":"market", "id":str(piste.id)}), "Lien de la piste disponible")
		await settle(10)
		var page := app.find_child("ImmersivePlayerFull", true, false) as Control
		check(app.route == "Recrutement" and page != null and page.get_meta("fiche_source", "") == "market", "Piste : fiche complète dans Recrutement")
		if page != null:
			check_grid(page, "PlayerDetailedAttribute_", {}, "Piste inconnue")
			var observe := page.find_child("PlayerObserveAttributes", true, false) as Button
			check(observe != null and observe.text == "Fais-le observer pour connaître son niveau et son potentiel", "Phrase cliquable « Fais-le observer… »")
		var back := app.find_child("PlayerBackToSquad", true, false) as Button
		if back != null:
			back.pressed.emit()
			await settle(10)
		check(app.route == "Recrutement" and app.find_child("ImmersivePlayerFull", true, false) == null, "Retour à la liste du recrutement")
		var nom_piste := app.find_child("MarketEntity_" + str(piste.id).validate_node_name(), true, false) as Button
		if nom_piste != null:
			var mini_piste := Carte.montrer(app, str(piste.id), "market", nom_piste)
			await settle(2)
			check(mini_piste != null and nom_piste.has_meta("carte_joueur"), "Recrutement : survol du nom = carte joueur")
			if mini_piste != null: check_grid(mini_piste, "CarteJoueurAttribut_", {}, "Carte d'une piste inconnue")
			Carte.cacher(app)
			await settle(2)
	# Fiche d'un joueur d'un AUTRE club (25/11/2026) : ses qualités sont affichées, Niveau et Potentiel jamais en chiffre.
	if not visible_piste.is_empty():
		# Jamais observé : ses 36 qualités en chiffres, tels que le moteur le publie.
		var jamais_vu: Dictionary = visible_piste.duplicate(true)
		check(str(jamais_vu.get("knowledge", {}).get("stage", "")) == "unobserved" and not jamais_vu.has("attributesV2Range"), "Piste jamais observée, aucune fourchette")
		var pagef: Control = load("res://ui/immersive08/player_canvas.gd").build(app, jamais_vu, "adverse")
		app.add_child(pagef)
		await settle(4)
		check_grid(pagef, "PlayerDetailedAttribute_", jamais_vu.attributesV2, "Autre club jamais observé")
		pagef.queue_free()
		await settle(2)
		# Observé : le moteur le publie précis (knowledge.exact, aucune fourchette ; tests/vedettes-petits-clubs.cjs).
		var autre: Dictionary = visible_piste.duplicate(true)
		autre.erase("attributesV2Range")
		autre.knowledge = {"owned": false, "stage": "observed", "exact": true}
		var pagea: Control = load("res://ui/immersive08/player_canvas.gd").build(app, autre, "adverse")
		app.add_child(pagea)
		await settle(4)
		check_grid(pagea, "PlayerDetailedAttribute_", autre.attributesV2, "Autre club")
		check(pagea.find_child("PlayerObserveAttributes", true, false) == null, "Autre club : pas de « Fais-le observer »")
		check(not Notation.texte_champ(autre, "rating", false, app.model).is_valid_int() and not Notation.texte_champ(autre, "potential", false, app.model).is_valid_int(), "Autre club : Niveau et Potentiel en lettre, pas en chiffre")
		pagea.queue_free()
	# Repères (31/12/2026) : « Niveau joueur / moyenne » se lit en lettres des deux côtés, jamais « C+ / 57,7 ».
	app.management_ui.immersive_player_tab = 5
	var reperes: Control = load("res://ui/immersive08/player_canvas.gd").build(app, target, "squad")
	app.add_child(reperes)
	await settle(4)
	var moyenne_niveau := reperes.find_child("ProfileMean_rating", true, false) as Label
	var chiffree := RegEx.create_from_string("\\d,\\d")
	check(moyenne_niveau != null and moyenne_niveau.text.contains("/") and chiffree.search(moyenne_niveau.text) == null, "Repères : niveau moyen en lettre (%s)" % (moyenne_niveau.text if moyenne_niveau != null else "absent"))
	reperes.queue_free()
	finish()
