extends SceneTree
## Effectif › Planificateur › « Après le 1er juillet » (suite de l'alerte « Effectif au 1er juillet », maquette A').
## 1. Calculs purs (planificateur_juillet.gd, groupes) : qui part / arrive / reste / monte du centre, chaque joueur une seule fois même
##    à plusieurs postes, filtre par poste, mot de chaque départ, « Prolonger » seulement pour une fin de contrat ou une négociation.
## 2. Vrai jeu (carrière Monde importée, négociation et pré-contrat réels) : le mode n'existe que sur PROCHAINE, un vrai clic l'ouvre, le
##    tableau lit la projection du moteur (mêmes chiffres que l'alerte, hors de sa fenêtre), les départs / arrivées / restants s'additionnent
##    exactement, « Prolonger » ouvre la négociation existante puis le tableau se relit au retour, 1280×720 et 1920×1080 : rien de coupé,
##    texte ≥ 11 px, ni bulle ni son, aucun aplat doré, une seule lettre par joueur (celle de sa fiche).
## CD_PJ_CAPTURES=<dossier> (rendu graphique) : captures 1280×720 et 1920×1080.
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const Juillet = preload("res://ui/immersive08/planificateur_juillet.gd")
const Nego = preload("res://ui/immersive08/nego_donnant.gd")
const Notation = preload("res://ui/notation_staff.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var captures := OS.get_environment("CD_PJ_CAPTURES")

func _initialize() -> void: call_deferred("run")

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
	print("PLANIFICATEUR JUILLET : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func found(id: String) -> Control:
	for n: Node in app.find_children(id, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion(): return n
	return null

## Vrai clic de souris au centre d'une commande.
func cliquer(c: Control) -> void:
	var centre := c.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = centre
	move.global_position = centre
	Input.parse_input_event(move)
	await settle(3)
	for appui: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = centre
		e.global_position = centre
		Input.parse_input_event(e)
		await settle(3)

func resolution(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await settle(10)
	app._render(false)
	await settle(14)

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(10)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(captures.path_join(nom + ".png")) == OK, "Capture : " + nom)

# ---------------------------------------------------------------- 1. calculs purs

func projection_fabriquee() -> Dictionary:
	var membre := func(id: String, pos: String, extra := {}) -> Dictionary:
		var d := {"id": id, "nom": id.to_upper(), "pos": pos, "age": 26}
		d.merge(extra, true)
		return d
	return {
		"total": {"aujourdhui": 7, "juillet": 4}, "trous": 1, "justes": 1, "ouverts": 1,
		"partants": [membre.call("a", "Talonneur", {"motif": "fin", "ds": true}), membre.call("b", "Centre", {"motif": "retraite"}), membre.call("c", "Ailier", {"motif": "vente"}), membre.call("d", "Arrière", {"motif": "libre"}), membre.call("k", "Ailier", {"motif": "fin", "nego": true})],
		"restent": [membre.call("e", "Centre"), membre.call("f", "Centre")],
		"arrivants": [membre.call("g", "Ailier", {"source": "transfert", "precontrat": true}), membre.call("h", "Arrière", {"source": "pret"})],
		"postes": [
			{"id": "talonneur", "nom": "Talonneur", "repere": "trou", "partent": [{"id": "a", "nom": "A", "motif": "fin", "ds": true}], "restent": [], "arrivent": [], "jeunes": ["j"]},
			{"id": "centre", "nom": "Centre", "repere": "couvert", "partent": [{"id": "b", "nom": "B", "motif": "retraite"}], "restent": ["e", "f"], "arrivent": [], "jeunes": []},
			# « a » est aussi capable à la troisième ligne : il y figure, mais n'est qu'un départ.
			{"id": "troisieme", "nom": "3e ligne", "repere": "juste", "partent": [{"id": "a", "nom": "A", "motif": "fin", "ds": true}, {"id": "b", "nom": "B", "motif": "retraite"}], "restent": ["f"], "arrivent": ["g"], "jeunes": ["j"]},
		],
		"joueurs": {"j": {"nom": "J", "pos": "Centre", "age": 19}},
	}

func calculs() -> void:
	var modele := {"squad": [{"id": "a", "name": "Aa", "age": 30}], "decisions": {"development": {"academy": []}}}
	var p := projection_fabriquee()
	var g := Juillet.groupes(modele, p)
	check(g.size() == 4 and (g[0].etat == "part" and g[1].etat == "arrive" and g[2].etat == "reste" and g[3].etat == "jeune"), "Quatre groupes : partent, arrivent, restent, du centre")
	check([g[0].lignes.size(), g[1].lignes.size(), g[2].lignes.size(), g[3].lignes.size()] == [5, 2, 2, 1], "Effectifs des groupes : 5 partent, 2 arrivent, 2 restent, 1 du centre (%s)" % str([g[0].lignes.size(), g[1].lignes.size(), g[2].lignes.size(), g[3].lignes.size()]))
	var ids := {}
	var doublons := 0
	for groupe: Dictionary in g:
		for l: Dictionary in groupe.lignes:
			if ids.has(str(l.id)): doublons += 1
			ids[str(l.id)] = true
	check(doublons == 0, "Chaque joueur une seule fois (le polyvalent « a » est dans deux postes, une seule ligne) : %d doublon(s)" % doublons)
	check(g[0].lignes.size() + g[2].lignes.size() == int(p.total.aujourdhui) and g[2].lignes.size() + g[1].lignes.size() == int(p.total.juillet), "restent + partent = aujourd'hui ; restent + arrivent = juillet")
	check(str(g[0].lignes[0].motif) == "fin" and str(g[0].lignes[0].id) == "a", "Les fins de contrat d'abord (c'est là que « Prolonger » sert)")
	var motifs: Array = g[0].lignes.map(func(l: Dictionary) -> String: return str(l.motif))
	check(motifs.has("fin") and motifs.has("retraite") and motifs.has("vente") and motifs.has("libre"), "Les quatre motifs de départ lus (fin, retraite, vente, libre)")
	var ds: Array = g[0].lignes.filter(func(l: Dictionary) -> bool: return bool(l.ds))
	var discussion: Array = g[0].lignes.filter(func(l: Dictionary) -> bool: return bool(l.nego))
	check(ds.size() == 1 and str(ds[0].id) == "a" and discussion.size() == 1 and str(discussion[0].id) == "k", "Au directeur sportif (a) et en discussion (k) : deux marques distinctes, tous deux parmi ceux qui partent")
	check(not g[2].lignes.any(func(l: Dictionary) -> bool: return bool(l.nego)), "Une prolongation en discussion n'est jamais parmi ceux qui restent")
	check(Juillet.MOT_VOULU == "PROLONGATION VOULUE", "Mot du « Prolonger » choisi au récap")
	check(Juillet.MOTIFS.libre == "PRÉ-CONTRAT" and Juillet.MOTIFS.vente == "VENDU" and Juillet.MOTIFS.pret == "FIN DE PRÊT", "Pré-contrat = départ libre, jamais « vendu » ; prêt fini")
	check(int(g[2].lignes[0].age) == 27 and int(g[0].lignes[0].age) == 27, "Âge à la bascule : un an de plus (27 lus pour 26)")
	# Sans âge dans la projection, l'âge de la fiche (+1).
	var sans_age := {"id": "a", "pos": "Talonneur", "motif": "fin"}
	check(int(Juillet._ligne(Juillet._index(modele), sans_age, "part").age) == 31, "Âge repris de la fiche : 30 lus 31")
	var arrive: Dictionary = g[1].lignes[0]
	check(bool(arrive.precontrat) and str(g[1].lignes[1].source) == "pret", "Arrivée par pré-contrat marquée ; retour de prêt distingué")
	# Prolonger : joueur de l'effectif en fin de contrat, ou dont la prolongation est en discussion ; jamais un retraité, un vendu ni un arrivant.
	var avec_fiche := {"id": "x", "name": "X"}
	check(Juillet.prolongeable({"etat": "part", "motif": "fin", "nego": false, "joueur": avec_fiche}), "Prolonger : fin de contrat")
	check(Juillet.prolongeable({"etat": "part", "motif": "fin", "nego": true, "ds": false, "joueur": avec_fiche}) and Juillet.prolongeable({"etat": "part", "motif": "fin", "nego": false, "ds": true, "joueur": avec_fiche}), "Prolonger : prolongation déjà en discussion, ou fin ouverte au directeur sportif")
	check(not Juillet.prolongeable({"etat": "reste", "motif": "", "nego": false, "joueur": avec_fiche}), "Pas de Prolonger pour qui reste")
	check(not Juillet.prolongeable({"etat": "part", "motif": "retraite", "nego": false, "joueur": avec_fiche}) and not Juillet.prolongeable({"etat": "part", "motif": "vente", "nego": false, "joueur": avec_fiche}), "Pas de Prolonger pour un retraité ni un vendu")
	check(not Juillet.prolongeable({"etat": "arrive", "motif": "", "nego": false, "joueur": {}}) and not Juillet.prolongeable({"etat": "part", "motif": "fin", "nego": false, "joueur": {}}), "Pas de Prolonger sans fiche dans l'effectif (arrivant)")
	# Filtre par poste : seulement les joueurs de ce poste, toujours une ligne chacun.
	var f := Juillet.groupes(modele, p, 2)
	var vus: Array = []
	for groupe: Dictionary in f:
		for l: Dictionary in groupe.lignes: vus.append(str(l.id))
	vus.sort()
	check(vus == ["a", "b", "f", "g", "j"], "Filtre « 3e ligne » : a, b, f, g, j, chacun une fois (%s)" % str(vus))
	var plein := Juillet.groupes(modele, p, -1)
	check(plein[0].lignes.size() == 5, "Sans filtre : tout l'effectif")

# ---------------------------------------------------------------- 2. vrai jeu

func noms_lignes() -> Dictionary:
	var sortie := {"part": [], "arrive": [], "reste": [], "jeune": []}
	var pile := found("PlanJuilletPile")
	if pile == null: return sortie
	var courant := ""
	for n: Node in pile.get_children():
		var nom := str(n.name)
		if nom.begins_with("PlanJuilletGroupe_"): courant = nom.trim_prefix("PlanJuilletGroupe_")
		elif nom.begins_with("PlanJuilletLigne_") and sortie.has(courant): (sortie[courant] as Array).append(nom.trim_prefix("PlanJuilletLigne_"))
	return sortie

func ligne(id: String) -> Control:
	var l := app.find_child("PlanJuilletLigne_" + id.validate_node_name(), true, false)
	return l as Control

func texte_de(noeud: Node, nom: String) -> String:
	var l := noeud.find_child(nom, true, false) if noeud != null else null
	return (l as Label).text if l is Label else ""

func ouvrir_planificateur() -> void:
	app._clear_dialogs()
	app._navigate("Effectif")
	await settle(10)
	app.management_ui.roster.immersive_tab = 4
	app._render(false)
	await settle(8)

func ouvrir_mode() -> void:
	app.management_ui.roster[Plan.CLE_SAISON] = 1
	app.management_ui.roster[Plan.CLE_MODE] = 1
	app._render(false)
	await settle(10)
	await wait_idle()
	await settle(10)

func lisible(cle: String) -> void:
	var zone := app.find_child("PlanCorps", true, false) as Control
	check(zone != null, cle + " : corps du Planificateur présent")
	if zone == null: return
	var petits: Array[String] = []
	var coupes: Array[String] = []
	var avec_bulle: Array[String] = []
	for n: Node in zone.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		# Une bulle ne peut sortir que d'une commande qui reçoit la souris (les portraits sont transparents au clic).
		if not c.tooltip_text.is_empty() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE: avec_bulle.append("%s « %s »" % [c.name, c.tooltip_text.left(24)])
		var texte := ""
		var taille := 0
		if c is Label:
			texte = (c as Label).text
			taille = c.get_theme_font_size("font_size")
		elif c is Button:
			texte = (c as Button).text
			taille = c.get_theme_font_size("font_size")
		if texte.strip_edges().is_empty() or taille <= 0: continue
		var px := float(taille) * c.get_global_transform_with_canvas().get_scale().y
		if px < 11.0: petits.append("%s « %s » %.1f px" % [c.name, texte.left(24), px])
		if c is Label and c.size.x > 1.0:
			var police: Font = c.get_theme_font("font")
			if police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > c.size.x + 1.5: coupes.append("%s « %s »" % [c.name, texte.left(24)])
		check(not texte.to_lower().contains("fictif"), cle + " : jamais le mot « fictif »")
	check(petits.is_empty(), cle + " : texte ≥ 11 px (%d : %s)" % [petits.size(), str(petits.slice(0, 4))])
	check(coupes.is_empty(), cle + " : aucun texte coupé (%d : %s)" % [coupes.size(), str(coupes.slice(0, 4))])
	check(avec_bulle.is_empty(), cle + " : aucune bulle au survol (%d : %s)" % [avec_bulle.size(), str(avec_bulle.slice(0, 4))])
	var pilule := found("PlanModeJuilletOuvrir")
	check(pilule != null and pilule.tooltip_text.is_empty(), cle + " : la pastille du mode sans bulle")
	var fond := app.find_child("PlanJuilletTableau", true, false) as Control
	var postes := app.find_child("PlanJuilletPostes", true, false) as Control
	var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.5)
	check(fond != null and postes != null and vue.encloses(fond.get_global_rect()) and vue.encloses(postes.get_global_rect()), cle + " : tableau et postes entiers à l'écran")
	check(app.body.get_combined_minimum_size().y <= app.body_scroll.size.y + 1.0, cle + " : page sans défilement (%d > %d)" % [app.body.get_combined_minimum_size().y, app.body_scroll.size.y])
	# Les textes d'une ligne restent dans la ligne ; les colonnes ne se chevauchent pas.
	var l1 := app.find_children("PlanJuilletLigne_*", "Control", true, false)
	var hors: Array[String] = []
	for ligne_c: Node in l1:
		var lc := ligne_c as Control
		if not lc.is_visible_in_tree(): continue
		var r := lc.get_global_rect().grow(1.5)
		for l: Node in lc.find_children("*", "Label", true, false):
			if (l as Label).text.is_empty() or not (l as Label).is_visible_in_tree(): continue
			if not r.encloses((l as Label).get_global_rect()): hors.append("%s « %s »" % [lc.name, (l as Label).text.left(18)])
	check(hors.is_empty(), cle + " : le texte reste dans sa ligne (%d : %s)" % [hors.size(), str(hors.slice(0, 3))])
	# Aucun aplat doré sur la page (le doré est à « Continuer » de la coque).
	var dores := 0
	for n: Node in app.body.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		for etat: String in ["panel", "normal", "hover", "pressed"]:
			var s := c.get_theme_stylebox(etat) if c.has_theme_stylebox_override(etat) else null
			if s is StyleBoxFlat and (s as StyleBoxFlat).bg_color.a > .95 and ((s as StyleBoxFlat).bg_color.is_equal_approx(Charte.OR) or (s as StyleBoxFlat).bg_color.is_equal_approx(Charte.OR_VIF)): dores += 1
	check(dores == 0, cle + " : aucun aplat doré sur la page (%d)" % dores)
	# Une seule note par joueur, en lettre du staff (jamais un chiffre), celle de sa fiche.
	var notes := app.find_children("PlanJuilletNote", "", true, false)
	var mauvaises: Array[String] = []
	for n: Node in notes:
		var lettre := str(n.get_meta("lettre", ""))
		if not (lettre == "?" or Array(lettre.split("/")).all(func(t: String) -> bool: return t in Notation.LETTRES)): mauvaises.append(lettre)
	check(not notes.is_empty() and mauvaises.is_empty(), cle + " : notes en lettres du staff, jamais un chiffre (%d notes, mauvaises : %s)" % [notes.size(), str(mauvaises.slice(0, 3))])
	for l1c: Node in l1:
		check(l1c.find_children("PlanJuilletNote", "", true, false).size() <= 1, cle + " : une seule note sur la ligne " + str(l1c.name))

func jeu() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var export := OS.get_environment("CD_PJ_EXPORT")
	check(not export.is_empty() and app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière de test importée")
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()
	if guidage != null: guidage.queue_free()
	var nego := OS.get_environment("CD_PJ_NEGO")
	var pre := OS.get_environment("CD_PJ_PRE")
	var libre := OS.get_environment("CD_PJ_LIBRE")
	if captures.is_empty() or DisplayServer.get_name() != "headless": await resolution(Vector2i(1280, 720))
	await ouvrir_planificateur()
	# Le mode n'existe que sur la saison PROCHAINE.
	app.management_ui.roster[Plan.CLE_MODE] = 0
	app.management_ui.roster[Plan.CLE_SAISON] = 0
	app._render(false)
	await settle(10)
	check(found("PlanModeJuilletOuvrir") == null, "Saison actuelle : pas de mode « Après le 1er juillet »")
	app.management_ui.roster[Plan.CLE_SAISON] = 2
	app._render(false)
	await settle(10)
	check(found("PlanModeJuilletOuvrir") == null, "Saison suivante : pas de mode « Après le 1er juillet »")
	app.management_ui.roster[Plan.CLE_SAISON] = 1
	app._render(false)
	await settle(10)
	var pilule := found("PlanModeJuilletOuvrir")
	check(pilule != null, "Saison prochaine : le mode « Après le 1er juillet » est proposé")
	check(found("PlanModeJuillet") != null and (found("PlanModeJuillet") as Label).text == "APRÈS LE 1ER JUILLET", "Le mode porte son nom : APRÈS LE 1ER JUILLET")
	check(found("PlanTerrainPanneau") != null and found("PlanJuilletTableau") == null, "Terrain tant que le mode n'est pas choisi (rien n'a changé pour qui ne s'en sert pas)")
	# Un vrai clic ouvre le mode ; le tableau lit le moteur.
	var avant_sauvegarde: Dictionary = app.model.duplicate(true)
	await cliquer(pilule)
	await wait_idle()
	await settle(14)
	check(int(app.management_ui.roster.get(Plan.CLE_MODE, 0)) == 1, "Un clic sur la pastille ouvre le mode")
	check(found("PlanJuilletTableau") != null and found("PlanTerrainPanneau") == null, "Le tableau remplace le terrain")
	var p: Dictionary = Juillet.lue(app)
	check(not p.is_empty() and not bool(p.get("indisponible", false)), "Projection lue sur le moteur (commande effectif_juillet)")
	if p.is_empty():
		finish()
		return
	check(int(p.jours) > 42, "Lue hors de la fenêtre de l'alerte : %d jours avant le 1er juillet" % int(p.jours))
	check(int(app.model.get("squad", []).size()) == int(p.total.aujourdhui), "Effectif d'aujourd'hui = celui de la carrière (%d / %d)" % [app.model.squad.size(), int(p.total.aujourdhui)])
	check(texte_de(found("PlanJuilletTableau"), "PlanJuilletAujourdhui") == str(int(p.total.aujourdhui)) and texte_de(found("PlanJuilletTableau"), "PlanJuilletJuillet") == str(int(p.total.juillet)) + ("+" if int(p.get("ouverts", 0)) > 0 else ""), "Total « %d → %d » affiché, une seule fois, avec « + » quand des fins de contrat restent au directeur sportif (%d)" % [int(p.total.aujourdhui), int(p.total.juillet), int(p.get("ouverts", 0))])
	var lignes := noms_lignes()
	check((lignes.part as Array).size() == (p.partants as Array).size(), "Qui part : %d lignes pour %d départs" % [(lignes.part as Array).size(), (p.partants as Array).size()])
	check((lignes.reste as Array).size() == (p.restent as Array).size(), "Qui reste : %d lignes pour %d" % [(lignes.reste as Array).size(), (p.restent as Array).size()])
	check((lignes.arrive as Array).size() == (p.arrivants as Array).size(), "Qui arrive : %d lignes pour %d arrivants" % [(lignes.arrive as Array).size(), (p.arrivants as Array).size()])
	check((lignes.reste as Array).size() + (lignes.part as Array).size() == int(p.total.aujourdhui), "Restent + partent = effectif d'aujourd'hui")
	check((lignes.reste as Array).size() + (lignes.arrive as Array).size() == int(p.total.juillet), "Restent + arrivent = effectif de juillet : les chiffres de l'alerte")
	var tous: Array = []
	for g: String in lignes: tous.append_array(lignes[g])
	var uniques := {}
	for t: String in tous: uniques[t] = true
	check(uniques.size() == tous.size(), "Chaque joueur une seule ligne, polyvalents compris (%d lignes, %d différents)" % [tous.size(), uniques.size()])
	# Joueurs réels : la négociation reste dans l'effectif, le pré-contrat arrive, le joueur en fin de contrat part.
	var id_nego := nego.validate_node_name()
	var id_pre := pre.validate_node_name()
	var id_libre := libre.validate_node_name()
	check((lignes.part as Array).has(id_nego) and not (lignes.reste as Array).has(id_nego), "Prolongation en discussion non signée : il part encore (vérifié par la vraie bascule côté moteur)")
	check(texte_de(ligne(nego), "PlanJuilletStatutSecond") == "EN DISCUSSION", "…et la ligne le dit : « %s »" % texte_de(ligne(nego), "PlanJuilletStatutSecond"))
	check((lignes.arrive as Array).has(id_pre), "Pré-contrat signé : il arrive")
	check(texte_de(ligne(pre), "PlanJuilletStatut").contains("PRÉ-CONTRAT"), "…marqué pré-contrat : « %s »" % texte_de(ligne(pre), "PlanJuilletStatut"))
	check((lignes.part as Array).has(id_libre), "Fin de contrat sans prolongation : il part")
	check(texte_de(ligne(libre), "PlanJuilletStatut").contains("FIN DE CONTRAT"), "…« %s »" % texte_de(ligne(libre), "PlanJuilletStatut"))
	check(int(p.get("ouverts", 0)) >= 1 and texte_de(ligne(libre), "PlanJuilletStatutSecond") == "AU DIRECTEUR SPORTIF", "…fin de contrat que le directeur sportif n'a pas tranchée : marquée « %s »" % texte_de(ligne(libre), "PlanJuilletStatutSecond"))
	check(app.find_child("PlanJuilletProlonger_" + id_libre, true, false) != null, "« Prolonger » sur la ligne du joueur en fin de contrat")
	check(app.find_child("PlanJuilletProlonger_" + id_nego, true, false) != null, "« Prolonger » aussi sur la ligne de la prolongation en discussion (il part tant que rien n'est signé)")
	check(app.find_child("PlanJuilletProlonger_" + id_pre, true, false) == null, "Pas de « Prolonger » pour un arrivant")
	# Les trous par poste : les mêmes repères que l'alerte, un par poste du moteur.
	var postes: Array = p.postes
	var trous := 0
	var justes := 0
	for q: Dictionary in postes:
		var ligne_poste := found("PlanJuilletPoste_" + str(q.id))
		check(ligne_poste != null, "Poste présent : " + str(q.nom))
		if ligne_poste == null: continue
		var repere := texte_de(ligne_poste, "PlanJuilletPosteRepere")
		check(repere == str(Juillet.REPERES[str(q.repere)].mot).to_upper(), "%s : repère %s (%s)" % [q.nom, q.repere, repere])
		if str(q.repere) == "trou": trous += 1
		if str(q.repere) == "juste": justes += 1
	check(trous == int(p.trous) and justes == int(p.justes), "Trous et justes comptés comme l'alerte (%d, %d)" % [trous, justes])
	check(int(p.trous) >= 1 and app.find_child("PlanJuilletRepere_trou", true, false) != null, "Un trou à l'arrière, lu comme à l'alerte : repère ▲ trou en tête (%d)" % int(p.trous))
	var arriere := found("PlanJuilletPoste_arriere")
	check(arriere != null and texte_de(arriere, "PlanJuilletPosteRepere") == "TROU" and texte_de(arriere, "PlanJuilletPosteSigne") == "▲", "Arrière : ▲ TROU dans la colonne des postes")
	lisible("1280×720")
	await capture("juillet-1280x720")
	# Filtre par poste : un vrai clic ; un second clic rend tout l'effectif.
	var choix := found("PlanJuilletPosteOuvrir_" + str(postes[8].id))
	if choix != null:
		await cliquer(choix)
		await wait_idle()
		var filtre := noms_lignes()
		var n_filtre := 0
		for g: String in filtre: n_filtre += (filtre[g] as Array).size()
		check(int(app.management_ui.roster.get(Juillet.CLE_FILTRE, -1)) == 8 and n_filtre > 0 and n_filtre < tous.size(), "Un clic sur un poste ne garde que ses joueurs (%d sur %d)" % [n_filtre, tous.size()])
		await cliquer(found("PlanJuilletPosteOuvrir_" + str(postes[8].id)))
		await wait_idle()
		var plein := noms_lignes()
		var n_plein := 0
		for g: String in plein: n_plein += (plein[g] as Array).size()
		check(n_plein == tous.size(), "Un second clic rend tout l'effectif (%d)" % n_plein)
	# 1920×1080.
	await resolution(Vector2i(1920, 1080))
	check(found("PlanJuilletTableau") != null, "1920×1080 : le tableau est affiché")
	lisible("1920×1080")
	await capture("juillet-1920x1080")
	await resolution(Vector2i(1280, 720))
	# « Prolonger » : la négociation existante s'ouvre pour ce joueur ; au retour le tableau se relit.
	var bouton := found("PlanJuilletProlonger_" + id_libre) as Button
	check(bouton != null and not bouton.disabled, "« Prolonger » actif sur la fin de contrat")
	if bouton != null:
		await cliquer(bouton)
		await wait_idle()
		await settle(10)
		var dossier: Variant = app.management_ui.get("nego_donnant")
		check(app.selected_player == libre and dossier is Dictionary and str(dossier.get("cle", "")) == "renew:" + libre, "« Prolonger » ouvre la négociation existante pour ce joueur (%s)" % str(dossier))
		check(not Nego.actuelle(app).is_empty() or app.get_node_or_null("ContractNegotiationDialog") != null or found("NegoDonnant") != null or app.find_child("Nego*", true, false) != null, "La négociation est à l'écran")
		await capture("juillet-prolonger-1280x720")
		Nego.fermer(app)
		await wait_idle()
		await settle(8)
		check(app.management_ui.get("nego_donnant") == null, "Retour de la négociation")
		await ouvrir_planificateur()
		await ouvrir_mode()
		check(found("PlanJuilletTableau") != null, "Retour : le mode « Après le 1er juillet » est rouvert")
		check((noms_lignes().part as Array).has(id_libre), "Rien signé : il part toujours")
	# Une prolongation signée (la même commande que la négociation) : le tableau se met à jour au retour, avec les nouveaux chiffres.
	var avant: Dictionary = Juillet.lue(app)
	var sal := int(OS.get_environment("CD_PJ_SALAIRE"))
	var ans := int(OS.get_environment("CD_PJ_ANNEES"))
	check(app._command("extend_contract", {"playerId": libre, "salary": sal, "years": ans, "confirmed": true}), "Prolongation envoyée au moteur")
	await wait_idle()
	await ouvrir_planificateur()
	await ouvrir_mode()
	var apres: Dictionary = Juillet.lue(app)
	check(not apres.is_empty() and apres != avant, "Le tableau s'est relu au retour (nouvelle projection)")
	check(int(apres.total.juillet) == int(avant.total.juillet) + 1 and int(apres.total.aujourdhui) == int(avant.total.aujourdhui), "Total de juillet +1 : le joueur prolongé reste (%d → %d)" % [int(avant.total.juillet), int(apres.total.juillet)])
	var lignes2 := noms_lignes()
	check((lignes2.reste as Array).has(id_libre) and not (lignes2.part as Array).has(id_libre), "Le joueur prolongé est passé de « partent » à « restent »")
	check(app.find_child("PlanJuilletProlonger_" + id_libre, true, false) == null, "Plus de « Prolonger » sur sa ligne")
	check(texte_de(found("PlanJuilletTableau"), "PlanJuilletJuillet") == str(int(apres.total.juillet)) + ("+" if int(apres.get("ouverts", 0)) > 0 else ""), "Le total affiché suit (%s)" % texte_de(found("PlanJuilletTableau"), "PlanJuilletJuillet"))
	# Lecture seule : ouvrir le mode n'a rien écrit (le même modèle de carrière, hors la lecture ajoutée).
	var sans_lecture: Dictionary = app.model.duplicate(true)
	sans_lecture.erase("effectifJuillet")
	avant_sauvegarde.erase("effectifJuillet")
	check(int(sans_lecture.squad.size()) == int(avant_sauvegarde.squad.size()), "Rien ne change dans l'effectif en ouvrant le mode")
	# Délégation des prolongations retirée : l'affichage ne reste pas périmé (la projection est relue, plus de « + » ni de marque).
	var delegue: Dictionary = Juillet.lue(app)
	check(int(delegue.get("ouverts", 0)) >= 1 and found("PlanJuilletTableau") != null, "Directeur sportif actif : des fins de contrat lui restent (%d)" % int(delegue.get("ouverts", 0)))
	check(app._command("set_delegation", {"key": "contracts", "enabled": false}), "Délégation des prolongations retirée")
	await wait_idle()
	await ouvrir_planificateur()
	await ouvrir_mode()
	var retiree: Dictionary = Juillet.lue(app)
	check(not retiree.is_empty() and int(retiree.get("ouverts", -1)) == 0, "Délégation retirée : la projection est relue, plus rien d'ouvert (%s)" % str(retiree.get("ouverts", "?")))
	check(found("PlanJuilletStatutSecond") == null or texte_de(found("PlanJuilletTableau"), "PlanJuilletStatutSecond") != "AU DIRECTEUR SPORTIF", "Délégation retirée : plus de « AU DIRECTEUR SPORTIF » à l'écran")
	var marques: Array = app.find_children("PlanJuilletStatutSecond", "Label", true, false).filter(func(l: Node) -> bool: return (l as Label).text == "AU DIRECTEUR SPORTIF")
	check(marques.is_empty(), "Délégation retirée : aucune ligne « AU DIRECTEUR SPORTIF » (%d)" % marques.size())
	check(texte_de(found("PlanJuilletTableau"), "PlanJuilletJuillet") == str(int(retiree.total.juillet)), "Délégation retirée : total exact, sans « + » (%s)" % texte_de(found("PlanJuilletTableau"), "PlanJuilletJuillet"))
	# « Prolonger » choisi au récap : marqué « PROLONGATION VOULUE », total en plancher (projection posée comme le moteur la rendrait).
	var voulue: Dictionary = retiree.duplicate(true)
	var fin_id := ""
	for d: Dictionary in voulue.partants:
		if str(d.motif) == "fin" and not str(d.id).is_empty():
			d["voulu"] = true
			fin_id = str(d.id)
			break
	voulue["ouverts"] = 1
	app.model["effectifJuillet"] = voulue
	app.remove_meta("plan_juillet")
	app._render(false)
	await settle(14)
	check(not fin_id.is_empty() and texte_de(ligne(fin_id), "PlanJuilletStatutSecond") == "PROLONGATION VOULUE", "Choix « Prolonger » du récap : la ligne dit « %s »" % texte_de(ligne(fin_id), "PlanJuilletStatutSecond"))
	check(texte_de(found("PlanJuilletTableau"), "PlanJuilletJuillet") == str(int(voulue.total.juillet)) + "+", "Choix du récap : le total est un plancher « + » (%s)" % texte_de(found("PlanJuilletTableau"), "PlanJuilletJuillet"))
	lisible("1280×720, choix du récap")
	# Lecture en échec : un seul appel, puis « Réessayer » (jamais une demande en boucle). La réponse en échec d'une lecture pure
	# ne doit pas effacer la marque de demande.
	app.remove_meta("plan_juillet")
	app.model.erase("effectifJuillet")
	app.set_meta("plan_juillet_demande", Juillet.instant(app))
	var appels_avant: int = (app.bridge.sent_commands as Array).count("effectif_juillet")
	app.bridge.last_response_ok = false
	app.last_command = "effectif_juillet"
	load("res://main_moteur.gd").receive(app, app.model, false)
	await settle(14)
	check(app.has_meta("plan_juillet_demande") and app.get_meta("plan_juillet_demande") == Juillet.instant(app), "Lecture en échec : la marque de demande est gardée")
	app._render(false)
	await settle(20)
	check(not app.waiting and (app.bridge.sent_commands as Array).count("effectif_juillet") == appels_avant, "Lecture en échec : aucun nouvel appel au moteur, malgré les rendus (%d appels de plus)" % ((app.bridge.sent_commands as Array).count("effectif_juillet") - appels_avant))
	check(found("PlanJuilletReessayer") != null, "Lecture en échec : « Réessayer » est visible")
	var essai := found("PlanJuilletReessayer")
	if essai != null:
		await cliquer(essai)
		await settle(10)
		check((app.bridge.sent_commands as Array).count("effectif_juillet") == appels_avant + 1, "« Réessayer » : un seul appel de plus (%d)" % ((app.bridge.sent_commands as Array).count("effectif_juillet") - appels_avant))
	# Lien de l'alerte : « Après le 1er juillet → » ouvre ce mode.
	app.management_ui.roster[Plan.CLE_MODE] = 0
	app.management_ui.roster[Plan.CLE_SAISON] = 0
	app._navigate("Bureau")
	await settle(6)
	load("res://main_demarrage.gd").ouvrir_depuis_traitement({"route": "Effectif", "planificateur": 1}, app)
	await settle(14)
	await wait_idle()
	check(int(app.management_ui.roster.get(Plan.CLE_MODE, 0)) == 1 and int(app.management_ui.roster.get(Plan.CLE_SAISON, -1)) == 1, "Le lien de l'alerte ouvre « Après le 1er juillet » sur la saison prochaine")
	check(found("PlanJuilletTableau") != null, "…et le tableau est là")
	finish()

func run() -> void:
	create_timer(420.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 420 s")
		finish())
	root.size = Vector2i(1280, 720)
	calculs()
	await jeu()
