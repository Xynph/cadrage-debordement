extends SceneTree
## Effectif › Capitaines (capitaine, vice, suppléants, discipline), rappel C / V sur les maillots de la Composition et sur le
## terrain 2D du direct, « Consignes de match » de la Préparation (11 consignes, « Revenir au neutre »), avec le vrai moteur ;
## bouton « Revenir au neutre » de la fenêtre du match. CD_CAPITAINES_CAPTURES=<dossier> : captures (affichage réel).
## 1920×1080 et 1280×720 : textes d'au moins 12 px, rien hors de l'écran ni l'un sur l'autre.
const Flow = preload("helpers/contextual_flow.gd")
const Brassard = preload("res://ui/immersive08/consignes_brassard.gd")
const Fenetre = preload("res://ui/contextual/match_consignes_fenetre.gd")
const Pilotage = preload("res://ui/contextual/match_consignes.gd")
var app: Control
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
	return ok

func attendre() -> void:
	while app.waiting or not app.queued_action.is_empty(): await process_frame
	for i in 4: await process_frame

func noeud(nom: String) -> Control: return app.root_content.find_child(nom, true, false) as Control
func vue() -> Dictionary: return Brassard.vue(app.model)

func lisible(racine: Node, ou: String) -> void:
	for n: Node in racine.find_children("*", "", true, false):
		if not (n is Label or n is Button) or not (n as Control).is_visible_in_tree() or str(n.get("text")).is_empty(): continue
		check((n as Control).get_theme_font_size("font_size") >= 12, "%s : texte sous 12 px · %s" % [ou, n.get("text")])

func capture(nom: String) -> void:
	var sortie := OS.get_environment("CD_CAPITAINES_CAPTURES")
	if sortie.is_empty(): return
	DirAccess.make_dir_recursive_absolute(sortie)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s.png" % [sortie, nom])

func capitaines_ouvrir() -> void:
	app._navigate("Effectif")
	await attendre()
	var onglet := noeud("RosterTab7") as Button
	if not check(onglet != null and onglet.text == "Capitaines", "Onglet Capitaines dans l'Effectif"): return
	onglet.pressed.emit()
	await attendre()
	for i in 6: await process_frame

func choisir_liste(role: String, id: String, taille: String) -> void:
	var liste := noeud("Capitaines_" + role) as OptionButton
	if not check(liste != null and not liste.disabled, taille + " : liste « Changer » · " + role): return
	check(liste.item_count == vue().candidats.size() + 1, taille + " : tout l'effectif et « — » dans la liste")
	var index := -1
	for i in liste.item_count:
		if i > 0 and str(tries[i - 1]) == id: index = i
	if not check(index > 0, "Joueur dans la liste"): return
	liste.select(index)
	liste.item_selected.emit(index)
	await attendre()
	for i in 6: await process_frame
	check(app.bridge.last_response_ok and str(vue()[role]) == id, taille + " : " + role + " enregistré")

var tries: Array = []

## Effectif › Capitaines : capitaine, vice, suppléants (cocher, ajouter, monter, retirer), discipline, lisibilité.
func capitaines(taille: String) -> void:
	await capitaines_ouvrir()
	var table := noeud("CapitainesTable")
	var ordre := noeud("CapitainesOrdre")
	if not check(table != null and ordre != null, taille + " : tableau de l'effectif et ordre du brassard"): return
	var lignes := table.find_children("CapitainesLigne_*", "", true, false)
	check(lignes.size() == (app.model.squad as Array).size() and lignes.size() == (vue().candidats as Array).size(), taille + " : tout l'effectif en lignes · %d" % lignes.size())
	# Même ordre que la liste « Changer » : Leadership du staff, puis nom.
	tries = lignes.map(func(l: Node) -> String: return str(l.get_meta("player_id")))
	var xv: Array = tries.filter(func(id: String) -> bool: return (vue().candidats as Array).any(func(c: Dictionary) -> bool: return str(c.id) == id and bool(c.xv)))
	if not check(xv.size() == 15, taille + " : quinze titulaires repérés · %d" % xv.size()): return
	# Remise à zéro (second passage).
	app._command("brassard", {"role": "suppleants", "playerIds": []})
	await attendre()
	await choisir_liste("capitaine", str(xv[0]), taille)
	await choisir_liste("vice", str(xv[1]), taille)
	# Discipline : jauge du porteur du jour, signe par ligne, chiffre seulement si le Leadership est connu.
	var valeur := noeud("CapitainesDisciplineValeur") as Label
	var curseur := noeud("CapitainesDisciplineCurseur")
	if check(valeur != null and curseur != null, taille + " : jauge de discipline"):
		var penalites := int(vue().discipline.penalites)
		check(int(curseur.get_meta("penalites")) == penalites and penalites <= 0, taille + " : le meilleur Leadership du XV ne coûte pas de pénalités · %d" % penalites)
		check(valeur.text.contains("−") or penalites == 0, taille + " : moins de pénalités · " + valeur.text)
		check(bool(valeur.get_meta("sur")) == valeur.text.contains("%") or penalites == 0, taille + " : chiffre seulement si le staff connaît le Leadership")
	var avant := float(noeud("CapitainesDisciplineCurseur").position.x)
	await choisir_liste("capitaine", str(xv[14]), taille)
	check(float(noeud("CapitainesDisciplineCurseur").position.x) < avant, taille + " : la jauge descend avec un capitaine au Leadership plus faible")
	await choisir_liste("capitaine", str(xv[0]), taille)
	await choisir_liste("vice", str(xv[1]), taille)
	check(noeud("CapitainesCeMatch") != null and (noeud("CapitainesCarte_capitaine") as Control).is_ancestor_of(noeud("CapitainesCeMatch")), taille + " : « CE MATCH » sur le capitaine titulaire")
	# Suppléants : deux cases cochées, « Ajouter aux suppléants », descendre, retirer.
	for i in [2, 3, 4]:
		var case_ := noeud("CapitainesCase_" + str(xv[i]).validate_node_name()) as CheckBox
		if not check(case_ != null and not case_.disabled, taille + " : case à cocher"): return
		case_.button_pressed = true
		await attendre()
		for k in 6: await process_frame
	var ajouter := noeud("CapitainesAjouter") as Button
	if not check(ajouter != null and not ajouter.disabled and ajouter.text.contains("3"), taille + " : « Ajouter aux suppléants · 3 »"): return
	ajouter.pressed.emit()
	await attendre()
	for k in 6: await process_frame
	check(vue().suppleants == [str(xv[2]), str(xv[3]), str(xv[4])], taille + " : trois suppléants dans l'ordre coché · " + str(vue().suppleants))
	(noeud("CapitainesDescendre_0") as Button).pressed.emit()
	await attendre()
	for k in 6: await process_frame
	check(vue().suppleants == [str(xv[3]), str(xv[2]), str(xv[4])], taille + " : descendre échange les deux premiers")
	check((noeud("CapitainesMonter_0") as Button).disabled and (noeud("CapitainesDescendre_2") as Button).disabled, taille + " : bouts de liste éteints")
	(noeud("CapitainesRetirer_2") as Button).pressed.emit()
	await attendre()
	for k in 6: await process_frame
	check(vue().suppleants == [str(xv[3]), str(xv[2])], taille + " : retirer")
	check(noeud("CapitainesCase_" + str(xv[0]).validate_node_name()) == null and noeud("CapitainesMarque_" + str(xv[0]).validate_node_name()) != null, taille + " : « C » à la place de la case du capitaine")
	# Tri par en-tête.
	(noeud("CapitainesTri_age") as Button).pressed.emit()
	await attendre()
	for k in 6: await process_frame
	var ages: Array = noeud("CapitainesTable").find_children("CapitainesLigne_*", "", true, false).map(func(l: Node) -> int:
		for p: Dictionary in app.model.squad:
			if str(p.id) == str(l.get_meta("player_id")): return int(p.age)
		return 0)
	var decroissant := true
	for i in range(1, ages.size()): decroissant = decroissant and ages[i - 1] >= ages[i]
	check(decroissant, taille + " : tri par âge")
	(noeud("CapitainesTri_leadership") as Button).pressed.emit()
	await attendre()
	for k in 6: await process_frame
	# Lisible, à l'écran, sans chevauchement ; ni bulle ni doré en double.
	table = noeud("CapitainesTable")
	ordre = noeud("CapitainesOrdre")
	lisible(table, taille + " tableau")
	lisible(ordre, taille + " ordre")
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	check(not table.get_global_rect().intersects(ordre.get_global_rect()), taille + " : tableau et ordre côte à côte")
	check(ecran.grow(1).encloses(ordre.get_global_rect()) and ecran.grow(1).encloses(table.get_global_rect()), "%s : tout tient à l'écran · %s / %s" % [taille, table.get_global_rect(), ordre.get_global_rect()])
	for n: Node in ordre.find_children("*", "Control", true, false):
		var c := n as Control
		if (c is Button or c is OptionButton or c is Label) and c.is_visible_in_tree(): check(ordre.get_global_rect().grow(2).encloses(c.get_global_rect()), "%s : %s dans le panneau · %s" % [taille, c.name, c.get_global_rect()])
	var entetes := table.find_children("CapitainesEntete_*", "Label", true, false)
	for i in entetes.size():
		var e := entetes[i] as Label
		var large := e.get_theme_font("font").get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.get_theme_font_size("font_size")).x
		check(large <= e.size.x + 1.0, "%s : en-tête entier · %s (%d > %d)" % [taille, e.text, large, e.size.x])
	for nom: String in ["CapitainesAjouter", "Capitaines_capitaine", "Capitaines_vice", "CapitainesRetirer_0"]:
		check((noeud(nom) as Control).tooltip_text.is_empty(), taille + " : pas de bulle · " + nom)
	if not OS.get_environment("CD_CAPITAINES_CAPTURES").is_empty():
		# Image de choix : quatre suppléants et deux joueurs cochés.
		app._command("brassard", {"role": "suppleants", "playerIds": [str(xv[3]), str(xv[2]), str(xv[5]), str(xv[4])]})
		await attendre()
		for i in [6, 8]:
			(noeud("CapitainesCase_" + str(xv[i]).validate_node_name()) as CheckBox).button_pressed = true
			await attendre()
			for k in 6: await process_frame
		await capture("capitaines-%s" % taille)
		for i in [6, 8]:
			(noeud("CapitainesCase_" + str(xv[i]).validate_node_name()) as CheckBox).button_pressed = false
			await attendre()
		app._command("brassard", {"role": "suppleants", "playerIds": [str(xv[3]), str(xv[2])]})
		await attendre()

## Composition : simple rappel du brassard sur les maillots ; plus aucune liste (le choix se fait à l'Effectif).
func composition(taille: String) -> void:
	app._navigate("Composition")
	await attendre()
	var ouvrir := noeud("LineupRoles") as Button
	check(ouvrir != null and ouvrir.text == "Tireurs et lanceur", taille + " : « Tireurs et lanceur » inchangé dans l'en-tête")
	check(noeud("Brassard_capitaine") == null and noeud("BrassardLignes") == null, taille + " : aucune liste de brassard dans la Composition")
	var v := vue()
	var marques := {}
	for m: Node in app.root_content.find_children("TacticsBrassard*", "", true, false):
		var carte := m.get_parent() as Control
		var slot := int(str(m.name).right(2)) - 1
		marques[(m.get_child(0) as Label).text] = str(app.model.lineup[slot] if app.model.lineup[slot] != null else "")
		var lettre := m.get_child(0) as Label
		check((m as Control).size.y >= lettre.get_theme_font_size("font_size"), taille + " : la lettre tient dans le brassard")
		check(carte.get_global_rect().encloses((m as Control).get_global_rect()), taille + " : brassard dans la carte")
		lisible(m, taille + " marque")
		for autre: String in ["TacticsPositionRating", "TacticsCardPlate", "TacticsName", "TacticsCondition", "TacticsMood"]:
			var a := carte.find_child(autre + "%02d" % (slot + 1), true, false) as Control
			if a != null: check(not a.get_global_rect().grow(-1).intersects((m as Control).get_global_rect()), "%s : brassard sur %s · %s / %s" % [taille, autre, m.get_global_rect(), a.get_global_rect()])
	check(marques == {"C": str(v.porteur), "V": str(v.vice)} and str(v.porteur) == str(v.capitaine), taille + " : C et V sur les bons maillots · " + str(marques))
	await capture("composition-%s" % taille)

## Terrain 2D du direct : « C » sur le porteur, « V » sur le vice, rien chez l'adversaire ni sans brassard.
func terrain_direct() -> void:
	var terrain: Control = load("res://ui/contextual/match_terrain_2d.gd").new()
	root.add_child(terrain)
	terrain.set_process(false)
	terrain.visible = false
	terrain.camp = 0
	terrain.cibles = {"0:7": {"id": "a"}, "0:8": {"id": "b"}, "1:7": {"id": "a"}, "0:9": {"id": ""}}
	terrain.regler_brassard({"lineup": [{"id": "x"}, {"id": "z"}], "pilotage": {"brassard": {"porteur": "a", "vice": "b"}}})
	check(terrain.lettre_brassard("0:7") == "C" and terrain.lettre_brassard("0:8") == "V", "Direct : C et V sur nos joueurs")
	check(terrain.lettre_brassard("1:7") == "" and terrain.lettre_brassard("0:9") == "", "Direct : rien chez l'adversaire ni sur les autres")
	terrain.regler_brassard({"lineup": [{"id": "x"}, {"id": "z"}], "pilotage": {"brassard": {"porteur": "z", "vice": null}}})
	terrain.cibles = {"0:1": {}}
	check(terrain.lettre_brassard("0:1") == "C", "Direct : scène sans identifiants, repli sur le poste de la feuille")
	terrain.regler_brassard({"lineup": [], "pilotage": {}})
	check(terrain.lettre_brassard("0:1") == "", "Direct : carrière sans brassard, rien")
	terrain.queue_free()

func consignes(taille: String) -> void:
	app._navigate("Préparation")
	await attendre()
	var onglet := noeud("PreparationTabconsignes") as Button
	if onglet == null:
		for b: Node in app.root_content.find_children("PreparationTab*", "Button", true, false):
			if (b as Button).text == "Consignes": onglet = b
	if not check(onglet != null, "Onglet Consignes"): return
	onglet.pressed.emit()
	await attendre()
	var ouvrir := noeud("PreparationConsignesMatch") as Button
	if not check(ouvrir != null, taille + " : accès aux consignes de match"): return
	ouvrir.pressed.emit()
	await attendre()
	var section := noeud("PreparationConsignes")
	var crans := section.find_children("Consigne_*", "Button", true, false)
	check(crans.size() == 33, taille + " : 11 consignes à trois crans · %d" % crans.size())
	lisible(section, taille + " consignes")
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	for b: Button in crans:
		check(ecran.encloses(b.get_global_rect()) or app.body_scroll != null and app.body_scroll.get_v_scroll_bar().visible, "%s : cran hors de l'écran · %s %s" % [taille, b.name, b.get_global_rect()])
		check(b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x <= b.size.x, taille + " : libellé entier · " + b.text)
		check(b.tooltip_text.is_empty(), "Pas de bulle au survol")
	var cartes: Array = section.find_children("ConsignesMatch_*", "", true, false)
	for i in cartes.size():
		for j in range(i + 1, cartes.size()): check(not cartes[i].get_global_rect().intersects(cartes[j].get_global_rect()), "Cartes séparées")
	var barre := app.root_content.find_child("PreparationQuiMene", true, false) as Control
	if barre != null and barre.get_child_count() > 0:
		for c: Control in cartes: check(not c.get_global_rect().grow(-2).intersects((barre.get_child(0) as Control).get_global_rect()), "%s : cartes au-dessus de « Qui mène le match ? » · %s / %s" % [taille, c.get_global_rect(), (barre.get_child(0) as Control).get_global_rect()])
	check((noeud("ConsignesMatchNeutre") as Button).disabled, "Déjà au neutre : bouton éteint")
	(noeud("Consigne_rythme_rapide") as Button).pressed.emit()
	await attendre()
	check(app.bridge.last_response_ok and str(vue().consignes.rythme) == "rapide", taille + " : consigne gardée par le moteur")
	check(noeud("Consigne_rythme_rapide") != null and (noeud("Consigne_rythme_rapide") as Button).button_pressed, "Cran allumé après la réponse")
	(noeud("ConsignesMatchNeutre") as Button).pressed.emit()
	await attendre()
	check(bool(vue().neutre) and (noeud("Consigne_rythme_normal") as Button).button_pressed, taille + " : retour au neutre")
	(noeud("ConsignesMatchRetour") as Button).pressed.emit()
	await attendre()
	check(noeud("PreparationConsignesMatch") != null and noeud("ConsignesMatchRetour") == null, "Retour au plan de jeu")

## Fenêtre du match : le bouton n'apparaît que hors du neutre et ne recouvre aucune pastille de l'en-tête.
func fenetre_match() -> void:
	var v := vue()
	var p := {"axes": v.axes, "groupes": v.groupes, "consignes": v.consignes.duplicate(), "avisCrans": {"fiabilite": "approximatif", "axes": {}}, "adversaire": {"consignes": v.consignes.merged({"piedJeu": "plus"}, true)}}
	var appels: Array = []
	for hors in [false, true]:
		p.consignes.piedJeu = "plus" if hors else "normal"
		var fond := Control.new()
		root.add_child(fond)
		Fenetre.construire(fond, p, "piedJeu", func(_a): pass, func(_a, _v): pass, 34, func(): appels.append(1))
		await process_frame
		var bouton := fond.find_child("MatchFenetreConsignesNeutreZone", true, false) as Button
		check((bouton != null) == hors, "Match : « Revenir au neutre » seulement hors du neutre")
		if bouton != null:
			var zone := bouton.get_global_rect()
			for n: Node in fond.get_children():
				if not (n is Panel or n is Label) or str(n.name) == "MatchFenetreConsignesNeutre": continue
				var r := (n as Control).get_global_rect()
				if n is Label: r.size.x = minf(r.size.x, (n as Label).get_theme_font("font").get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, (n as Label).get_theme_font_size("font_size")).x)
				check(not r.grow(-2).intersects(zone), "Match : bouton sur %s · %s / %s" % [n.get("text") if n is Label else n.name, r, zone])
			bouton.pressed.emit()
		fond.queue_free()
	check(appels.size() == 1, "Match : un clic demande le neutre")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre()
	if check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"}), "Création Monde envoyée"):
		await attendre()
		if check(app.bridge.last_response_ok, "Création Monde réussie") and check(await Flow.settle_club_meetings(app, self, check), "Rendez-vous réglés"):
			check(app._command("auto_lineup"), "Feuille du staff")
			await attendre()
			for t: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
				root.size = t
				await attendre()
				app._render()
				await attendre()
				await capitaines(str(t.x))
				await composition(str(t.x))
				await consignes(str(t.x))
			await fenetre_match()
			await terrain_direct()
			# Carrière d'avant (projection absente) : écrans d'avant.
			app.model.clubLife.erase("consignesCapitaine")
			app._navigate("Composition")
			await process_frame
			check((noeud("LineupRoles") as Button).text == "Tireurs et lanceur" and app.root_content.find_children("TacticsBrassard*", "", true, false).is_empty(), "Sans la marque : en-tête et maillots d'avant")
			app.management_ui.roster.immersive_tab = 7
			app._navigate("Effectif")
			await attendre()
			check(noeud("RosterTab7") == null and noeud("CapitainesTable") == null and int(app.management_ui.roster.get("immersive_tab", 0)) == 0, "Sans la marque : pas d'onglet Capitaines")
	app.bridge.stop()
	print("CONSIGNES_CAPITAINE ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
