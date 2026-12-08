extends SceneTree
# Pastilles de tendance (ui/fleches_progression.gd, choix de Léo du 07/12/2026), carrière Monde réelle. Un relevé connu
# (un mois il y a six mois, écarts choisis) est posé sur les joueurs du modèle : chaque pastille doit montrer son cran.
const Flow = preload("helpers/contextual_flow.gd")
const Tendances = preload("res://ui/fleches_progression.gd")
const Progression = preload("res://ui/immersive08/progression_fiche.gd")
const ECARTS := [3, 1, 0, -1, -3]
const CRANS := [2, 1, 0, -1, -2]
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

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("CHEVRONS : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func b2(n: int) -> String:
	return Progression.ALPHA[n >> 6] + Progression.ALPHA[n & 63]

## Relevé d'un seul mois, six mois plus tôt : qualité n° i à `valeur − ECARTS[i % 5]`, niveau à `note − 1`.
func poser_releve(p: Dictionary) -> void:
	var today := str(app.model.meta.calendarToday)
	var mois := today.substr(0, 4).to_int() * 12 + today.substr(5, 2).to_int() - 1 - 6
	var texte := "%04d-%02d:" % [mois / 12, mois % 12 + 1] + b2(roundi(float(p.rating)) - 1)
	for i in 36: texte += b2(roundi((float(p.attributesV2[Progression.CLES[i]]) - ECARTS[i % 5]) * 10.0))
	p.releve = texte

func attendu(cle: String) -> int:
	return CRANS[Progression.CLES.find(cle) % 5]

func serie(avant: Variant, aujourdhui: float) -> Array:
	var s: Array = []
	s.resize(13)
	s.fill(null)
	s[5] = avant
	s[12] = aujourdhui
	return s

func visibles(racine: Node, motif: String) -> Array:
	return racine.find_children(motif, "", true, false).filter(func(n: Node): return n is Control and not n.is_queued_for_deletion() and (n as Control).is_visible_in_tree() and montre(n))

## Faux pour une ligne d'une liste défilante qui n'est pas entièrement dans sa liste (rognée par elle, normal).
func montre(n: Control) -> bool:
	var parent := n.get_parent()
	while parent != null:
		if parent is ScrollContainer and parent != app.body_scroll:
			return (parent as Control).get_global_rect().grow(2.0).encloses(n.get_global_rect()) or not (parent as ScrollContainer).get_v_scroll_bar().visible
		parent = parent.get_parent()
	return true

## Rectangle réel du texte d'un Label (selon son alignement).
func encre(l: Label) -> Rect2:
	var police := l.get_theme_font("font")
	var taille := l.get_theme_font_size("font_size")
	var w := minf(police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x, l.size.x)
	var r := l.get_global_rect()
	var x := r.position.x
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: x = r.end.x - w
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: x = r.position.x + (r.size.x - w) / 2.0
	return Rect2(x, r.position.y, w, r.size.y)

## Écran entier : aucun texte coupé ni sous 12 px, rien hors de la fenêtre, aucune pastille sur un texte.
func mise_en_page(racine: Node, tag: String) -> void:
	var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size).grow(1.0)
	var coupes: Array = []
	var petits: Array = []
	var dehors: Array = []
	var chevauchements: Array = []
	var textes: Array = visibles(racine, "*").filter(func(n: Node): return n is Label and not (n as Label).text.is_empty())
	for l: Label in textes:
		var police := l.get_theme_font("font")
		var taille := l.get_theme_font_size("font_size")
		if taille < 12: petits.append(l.text)
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > l.size.x + 1.5: coupes.append(l.text)
		if not ecran.encloses(encre(l)): dehors.append(l.text)
	for p: Node in visibles(racine, "*"):
		if not p is Tendances.Pastille: continue
		var r := (p as Control).get_global_rect()
		if not ecran.encloses(r): dehors.append(str(p.name))
		for l: Label in textes:
			if r.grow(-1.0).intersects(encre(l).grow_individual(0, -3, 0, -3)): chevauchements.append("%s / %s" % [p.name, l.text])
	check(petits.is_empty(), "%s : polices d'au moins 12 px %s" % [tag, str(petits.slice(0, 6))])
	check(coupes.is_empty(), "%s : aucun texte coupé %s" % [tag, str(coupes.slice(0, 6))])
	check(dehors.is_empty(), "%s : rien hors de la fenêtre %s" % [tag, str(dehors.slice(0, 6))])
	check(chevauchements.is_empty(), "%s : aucune pastille sur un texte %s" % [tag, str(chevauchements.slice(0, 6))])

func sans_defilement(tag: String) -> void:
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value <= barre.page + 1.0, "%s : pas de défilement de page (%.0f / %.0f)" % [tag, barre.max_value, barre.page])

## Bas de la Formation : la bande de décision garde tout dans son panneau, les cartes « À décider » gardent leurs pastilles,
## et rien ne passe sur le pied de page.
func formation_bas(tag: String) -> void:
	var bande := app.find_child("AcademyDecision", true, false) as Control
	if bande == null or bande.get_child_count() == 0:
		check(false, tag + " : bande de décision présente")
		return
	var panneau := (bande.get_child(0) as Control).get_global_rect()
	var contenu := func(racine: Node) -> Array:
		return visibles(racine, "*").filter(func(n: Node): return n is Label or n is Button or n is PanelContainer or n is Tendances.Pastille)
	var sortis: Array = []
	for c: Control in contenu.call(bande):
		var r: Rect2 = encre(c) if c is Label else c.get_global_rect()
		if not panneau.grow(1.0).encloses(r): sortis.append("%s %s" % [c.name, r])
	check(sortis.is_empty(), "%s : tout tient dans la bande de décision %s %s" % [tag, panneau, str(sortis.slice(0, 4))])
	var pied: Array = []
	for nom: String in ["AcademyCount", "AcademyStarLegend", "AcademyLegendInfo", "AcademyShortcuts"]:
		var p := app.find_child(nom, true, false) as Control
		if p != null: pied.append(p)
	check(pied.size() == 4, "%s : pied de page présent (%d / 4)" % [tag, pied.size()])
	var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size).grow(1.0)
	var hors: Array = []
	var sur_pied: Array = []
	var cartes: Array = visibles(app, "AcademyDecisionCard_*")
	for carte: Control in cartes:
		var zone := carte.get_global_rect()
		if zone.grow(-1.0).intersects(panneau): sur_pied.append("%s sur la bande" % carte.name)
		for p: Control in pied:
			if zone.grow(-1.0).intersects(p.get_global_rect()): sur_pied.append("%s sur %s" % [carte.name, p.name])
		for c: Control in contenu.call(carte):
			var r: Rect2 = encre(c) if c is Label else c.get_global_rect()
			if not zone.grow(1.0).encloses(r): hors.append("%s %s hors de %s" % [c.name, r, zone])
	for p: Control in pied:
		if not ecran.encloses(p.get_global_rect()) or p.get_global_rect().intersects(panneau): sur_pied.append(str(p.name))
	check(not cartes.is_empty() and hors.is_empty(), "%s : pastilles dans leur carte « À décider » (%d cartes) %s" % [tag, cartes.size(), str(hors.slice(0, 4))])
	check(sur_pied.is_empty(), "%s : aucune carte sur la bande ni sur le pied de page %s" % [tag, str(sur_pied.slice(0, 6))])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()

	# Composant : seuils sur l'écart arrondi, rien sans relevé passé.
	var lus: Array = [[50.0, 52.0], [50.0, 51.0], [50.0, 50.4], [50.0, 49.0], [50.0, 44.0], [50.0, 51.5]].map(func(c: Array): return Tendances.lire(serie(c[0], c[1])))
	check(lus == [2, 1, 0, -1, -2, 2], "Seuils des cinq crans " + str(lus))
	check(Tendances.lire(serie(null, 50.0)) == null, "Aucun relevé passé : aucun cran")
	var mois: Array = Tendances.mois_par_mois(serie(50.0, 52.0))
	check(mois.size() == 12 and mois.count(null) == 11 and mois[11] == 2, "Mois par mois : seuls les mois relevés ont un cran " + str(mois))

	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()

	var joueur: Dictionary = {}
	for p: Dictionary in app.model.squad:
		if p.get("attributesV2") is Dictionary and p.attributesV2.size() == 36 and joueur.is_empty(): joueur = p
	check(not joueur.is_empty(), "Un joueur de l'effectif avec 36 attributs")
	if joueur.is_empty(): return finish()
	for p: Dictionary in app.model.squad:
		if p.get("attributesV2") is Dictionary and p.attributesV2.size() == 36: poser_releve(p)
	var developpement: Dictionary = app.model.decisions.development
	for p: Dictionary in developpement.academy:
		if p.get("attributesV2") is Dictionary and p.attributesV2.size() == 36: poser_releve(p)
	# Pire cas des cartes « À décider » : quatre jeunes à la fois à trancher, pépites et blessés.
	for i in mini(4, developpement.academy.size()):
		var jeune: Dictionary = developpement.academy[i]
		jeune.contractEnd = int(app.model.meta.season)
		jeune.potential = 99
		jeune.injury = 3
	var id := str(joueur.id)
	var donnees := Tendances.donnees(app, joueur)
	check(donnees.get("qualites", {}).size() == 36 and Progression.CLES.all(func(k: String): return int(donnees.qualites[k].cran) == attendu(k)), "Données : le cran de chaque qualité suit le relevé")
	check(int(donnees.get("niveau", {}).get("cran", 9)) == 1, "Données : tendance du Niveau +1")
	var flou := joueur.duplicate(true)
	flou.attributesV2Range = {"passing": {"min": 40, "max": 50}}
	check(Tendances.donnees(app, flou).is_empty(), "Qualités en fourchette : aucune tendance")
	var neuf := joueur.duplicate(true)
	neuf.erase("releve")
	check(Tendances.donnees(app, neuf).is_empty(), "Sans relevé : aucune tendance")

	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		var tag := str(taille.x)
		# Fiche, vue d'ensemble.
		app.management_ui.immersive_player_tab = 0
		check(app.navigation_controller.open_entity({"kind": "player", "id": id}), tag + " : fiche ouverte")
		app.management_ui.immersive_player_tab = 0
		app._render()
		await settle(14)
		var bons := 0
		for k: String in Progression.CLES:
			var p := app.find_child("Fleche_Qualite_" + k, true, false)
			if p != null and int(p.get_meta("cran")) == attendu(k): bons += 1
		check(bons == 36, "%s : 36 pastilles au bon cran dans la fiche (%d)" % [tag, bons])
		check(app.find_child("LegendeTendances", true, false) != null and app.find_child("Fleche_NiveauFiche", true, false) != null, tag + " : légende et tendance du Niveau")
		mise_en_page(app.find_child("PlayerDetailedAttributes", true, false), tag + " fiche attributs")
		mise_en_page(app.find_child("FullPlayerHero", true, false) if app.find_child("FullPlayerHero", true, false) != null else app.find_child("ImmersivePlayerFull", true, false), tag + " fiche entière")
		sans_defilement(tag + " fiche")
		# Petite carte au survol d'une pastille.
		var q: Dictionary = donnees.qualites.passing
		var bulle: Control = Tendances.courbe(app, q.serie, "Passe", int(q.cran))
		app.add_child(bulle)
		await settle(3)
		check(visibles(bulle, "FlecheCourbeMois*").size() == 12 and int(bulle.find_child("FlecheCourbeEcart", true, false).get_meta("cran")) == int(q.cran), tag + " : carte au survol, 12 mois et le même cran")
		mise_en_page(bulle, tag + " carte au survol")
		bulle.queue_free()
		# Développement.
		app.management_ui.immersive_player_tab = 4
		app.management_ui.erase("progression")
		app._render()
		await settle(14)
		bons = 0
		for k: String in Progression.CLES:
			var p := app.find_child("ProgressionTendance_" + k, true, false)
			if p != null and int(p.get_meta("cran")) == attendu(k): bons += 1
		check(bons == 36, "%s : 36 pastilles au bon cran dans Développement (%d)" % [tag, bons])
		var comptes: Array = CRANS.map(func(n: int): return int((app.find_child("BilanCompte%d" % (n + 2), true, false) as Label).text) if app.find_child("BilanCompte%d" % (n + 2), true, false) != null else -1)
		check(comptes == [8, 7, 7, 7, 7], "%s : bilan des 36 tendances %s" % [tag, str(comptes)])
		check(app.find_child("ProgressionIndividuel", true, false) != null and not visibles(app, "ProgressionIndividuelPastille_*").is_empty(), tag + " : cartes d'entraînement avec pastilles")
		check(visibles(app, "ProgressionCoche_*").size() == 36, tag + " : 36 attributs à cocher")
		mise_en_page(app.find_child("ImmersivePlayerFull", true, false), tag + " Développement")
		sans_defilement(tag + " Développement")
		# Formation : colonne Tendance.
		app._navigate("Formation")
		await settle(14)
		var lignes: Array = visibles(app, "AcademyRow_*")
		var avec := 0
		var justes := 0
		for ligne: Control in lignes:
			var pid := str(ligne.get_meta("development_id", "")).replace(":", "_")
			var p := ligne.find_child("Fleche_Niveau_" + pid, true, false)
			if p == null: continue
			avec += 1
			if int(p.get_meta("cran")) == 1: justes += 1
		check(not lignes.is_empty() and avec > 0 and justes == avec, "%s : Formation, tendance du Niveau par ligne (%d / %d lignes)" % [tag, justes, lignes.size()])
		check(app.find_child("AcademyPhrasePotentiel", true, false) != null and not str((app.find_child("AcademyPhrasePotentiel", true, false) as Control).tooltip_text).is_empty(), tag + " : marge en points, avis en infobulle")
		mise_en_page(app.find_child("AcademyImmersiveTable", true, false), tag + " Formation tableau")
		var cartes: Node = app.find_child("AcademyDecisionsTitle", true, false)
		if cartes != null: mise_en_page(cartes.get_parent(), tag + " Formation décisions")
		if app.find_child("AcademyDecisionName", true, false) != null: mise_en_page(app.find_child("AcademyDecisionName", true, false).get_parent(), tag + " Formation décision")
		sans_defilement(tag + " Formation")
		formation_bas(tag + " Formation")
		var onglet := app.find_child("AcademyImmersiveTab1", true, false) as Button
		check(onglet != null, tag + " : onglet Progression de la Formation")
		if onglet != null:
			onglet.pressed.emit()
			await settle(10)
			formation_bas(tag + " Formation · Progression")
			(app.find_child("AcademyImmersiveTab0", true, false) as Button).pressed.emit()
			await settle(6)
		# Effectif : tendance contre la lettre du Niveau.
		app._navigate("Effectif")
		await settle(14)
		var fleches: Array = visibles(app, "Fleche_Niveau_*")
		check(not fleches.is_empty() and fleches.all(func(n: Node): return int(n.get_meta("cran")) == 1), "%s : Effectif, pastilles du Niveau (%d)" % [tag, fleches.size()])
		mise_en_page(app.find_child("ImmersiveRosterTable", true, false), tag + " Effectif")
	finish()
