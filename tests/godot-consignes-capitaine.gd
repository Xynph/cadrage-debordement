extends SceneTree
## Brassard (listes « Capitaine » et « Vice », marque C / V sur les maillots) et « Consignes de match » de la Préparation
## (11 consignes, « Revenir au neutre »), avec le vrai moteur ; bouton « Revenir au neutre » de la fenêtre du match.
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

func brassard(taille: String) -> void:
	app._navigate("Composition")
	await attendre()
	var ouvrir := noeud("LineupRoles") as Button
	if not check(ouvrir != null and ouvrir.text.contains("Capitaine"), taille + " : « Capitaine et tireurs » dans l'en-tête"): return
	ouvrir.pressed.emit()
	await attendre()
	var v := vue()
	var xv: Array = v.candidats.filter(func(c: Dictionary) -> bool: return bool(c.xv))
	for i in 2:
		var role: String = ["capitaine", "vice"][i]
		var liste := noeud("Brassard_" + role) as OptionButton
		if not check(liste != null and not liste.disabled, taille + " : liste " + role): return
		var ids: Array = Brassard.choix(vue(), role)[0]
		check(liste.item_count == ids.size() and liste.item_count == v.candidats.size() + 1, "Tout l'effectif et « — »")
		var index := ids.find(str(xv[i].id))
		liste.select(index)
		liste.item_selected.emit(index)
		await attendre()
		check(app.bridge.last_response_ok and str(vue()[role]) == str(xv[i].id), taille + " : " + role + " enregistré")
	var page := noeud("CompositionSubpage_roles")
	if check(page != null, "Sous-page toujours ouverte"):
		lisible(page, taille + " brassard")
		var roles := noeud("TacticsRoles")
		var lignes := noeud("BrassardLignes")
		check(not lignes.get_global_rect().intersects(roles.get_global_rect()), "Brassard au-dessus des tireurs")
		check(page.get_global_rect().grow(2).encloses(roles.get_global_rect()), "%s : les listes tiennent dans le panneau · %s / %s" % [taille, page.get_global_rect(), roles.get_global_rect()])
	load("res://ui/immersive08/tactics_sous_pages.gd").fermer(app)
	await attendre()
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
	check(marques == {"C": str(xv[0].id), "V": str(xv[1].id)}, taille + " : C et V sur les bons maillots · " + str(marques))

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
				await brassard(str(t.x))
				await consignes(str(t.x))
			await fenetre_match()
			# Carrière d'avant (projection absente) : écrans d'avant.
			app.model.clubLife.erase("consignesCapitaine")
			app._navigate("Composition")
			await process_frame
			check((noeud("LineupRoles") as Button).text == "Tireurs et lanceur" and app.root_content.find_children("TacticsBrassard*", "", true, false).is_empty(), "Sans la marque : en-tête et maillots d'avant")
	app.bridge.stop()
	print("CONSIGNES_CAPITAINE ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
