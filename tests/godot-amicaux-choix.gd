extends SceneTree
# Choisir ses adversaires amicaux (maquette B, 08/12/2026), carrière Monde réelle, vrais clics : onglet « Matchs
# amicaux » de La reprise, une colonne par date, quatre propositions, un clic choisit, « Gabi choisit » rend le choix,
# calendrier à jour ; trois amicaux puis quatre, à 1280x720 et 2560x1440 sans rien de coupé.
# CD_AMICAUX_CHOIX_CAPTURES=<dossier> (et un rendu graphique) : captures du résultat.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 10) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 180000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("CHOIX DES AMICAUX : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func degager() -> void:
	if is_instance_valid(app.coach): app.coach.close()
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.queue_free()
	await settle(4)

func resolution(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await settle(12)
	app._render()
	await settle(12)
	await degager()

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_AMICAUX_CHOIX_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(.6).timeout
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture : " + nom)

func noeud(nom: String) -> Control:
	var n := app.root_content.find_child(nom, true, false) as Control
	return n if n != null and n.is_visible_in_tree() else null

func rect(n: Control) -> Rect2:
	var t := n.get_global_transform_with_canvas()
	return Rect2(t * Vector2.ZERO, t.basis_xform(n.size))

func souris(point: Vector2) -> void:
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	mouvement.global_position = point
	root.push_input(mouvement)
	await process_frame

## Vrai clic à un point du contrôle (centre par défaut).
func cliquer(nom: String, part := Vector2(.5, .5)) -> bool:
	var n := noeud(nom)
	check(n != null, "Contrôle présent : " + nom)
	if n == null: return false
	var r := rect(n)
	var point := r.position + r.size * part
	check(Rect2(Vector2.ZERO, Vector2(root.size)).has_point(point), "« %s » à l'écran (%s)" % [nom, point])
	await souris(point)
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		clic.position = point
		clic.global_position = point
		root.push_input(clic)
		await process_frame
	await settle()
	await wait_idle()
	await degager()
	return true

func amicaux() -> Array:
	var r: Variant = app.model.get("clubLife", {}).get("reprise", {}).get("amicaux")
	return r.matches if r is Dictionary else []

func texte(nom: String) -> String:
	var n := noeud(nom)
	if n is Label: return (n as Label).text
	if n is Button: return (n as Button).text
	return ""

## Rien de coupé ni hors de la fenêtre : chaque texte de chaque colonne tient dans sa colonne et dans sa largeur.
func mise_en_page(cle: String, colonnes: int) -> void:
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	check(noeud("AmicalColonne_%d" % (colonnes - 1)) != null and noeud("AmicalColonne_%d" % colonnes) == null, "%s : %d colonnes" % [cle, colonnes])
	for i in colonnes:
		var colonne := noeud("AmicalColonne_%d" % i)
		if colonne == null: continue
		var cadre := rect(colonne)
		check(fenetre.encloses(cadre), "%s : colonne %d entière à l'écran %s" % [cle, i, cadre])
		for l: Label in colonne.find_children("*", "Label", true, false):
			if not l.is_visible_in_tree() or l.text.is_empty(): continue
			check(cadre.grow(1).encloses(rect(l)), "%s : « %s » dans sa colonne" % [cle, l.text])
			var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			check(l.size.x + 1.5 >= voulu, "%s : « %s » non coupé (%.0f pour %.0f)" % [cle, l.text, l.size.x, voulu])
		for k in 4:
			var nom_club := noeud("AmicalNom_%d_%d" % [i, k])
			var info := noeud("AmicalInfo_%d_%d" % [i, k])
			if nom_club == null or info == null: continue
			var dessin := info.get_node("Pictogramme") as Control
			check(absf(rect(dessin).get_center().y - rect(nom_club).get_center().y) <= 2.0, "%s : (i) à la hauteur du nom (%.1f)" % [cle, rect(dessin).get_center().y - rect(nom_club).get_center().y])
		for b: Button in colonne.find_children("AmicalNom_*", "Button", true, false) + colonne.find_children("AmicalAffiche_*", "Button", true, false):
			var voulu := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			check(b.size.x + 1.5 >= voulu, "%s : nom « %s » non coupé" % [cle, b.text])
			check(b.tooltip_text.is_empty(), "%s : rien au survol de « %s »" % [cle, b.text])
	var tout := noeud("AmicalGabiTout")
	check(tout != null and fenetre.encloses(rect(tout)), cle + " : « Gabi choisit tout » à l'écran")
	check(noeud("RepriseDecisionOptions_amicaux") != null and not rect(noeud("RepriseDecisionOptions_amicaux")).intersects(rect(noeud("RepriseOnglet_stage"))), cle + " : programme sans chevaucher les onglets")

func nouvelle_carriere(club: int) -> void:
	app._command("new_career", {"mode": "world-champ", "club": club, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	await degager()

func ouvrir() -> void:
	app._navigate("Préparation")
	await settle()
	await degager()
	await cliquer("PreparationReprise")
	check(noeud("RepriseDialog") != null, "La reprise ouverte")
	if noeud("AmicalColonne_0") == null: await cliquer("RepriseOnglet_amicaux")

func run() -> void:
	create_timer(450.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 450 s")
		finish())
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await nouvelle_carriere(9)
	var tour := 0
	for t: Vector2i in [Vector2i(2560, 1440), Vector2i(1280, 720)]:
		var cle := str(t.x)
		await resolution(t)
		await ouvrir()
		var m := amicaux()
		check(m.size() == 3, "%s : trois amicaux (%d)" % [cle, m.size()])
		check(texte("AmicalFatigueTitre_0") == "FATIGUE" and not texte("AmicalFatigue_0_0").is_empty(), cle + " : la colonne dit que c'est la fatigue (« %s », « %s »)" % [texte("AmicalFatigueTitre_0"), texte("AmicalFatigue_0_0")])
		if m.size() != 3:
			finish()
			return
		await mise_en_page(cle, 3)
		var habituel := int(m[1].adv)
		# Un clic sur une proposition (hors du nom) la choisit et la valide.
		var voulu := int(m[1].proposals[2].adv)
		await cliquer("AmicalProposition_1_2", Vector2(.05, .5))
		check(int(amicaux()[1].adv) == voulu and bool(amicaux()[1].chosen), cle + " : un clic choisit l'adversaire")
		check(noeud("AmicalColonne_1") != null, cle + " : on reste sur les matchs amicaux")
		check(texte("AmicalAffiche_1_0") == str(amicaux()[1].selected.name) or texte("AmicalAffiche_1_1") == str(amicaux()[1].selected.name), cle + " : l'affiche suit le choix")
		var calendrier: Array = app.model.get("amicaux", [])
		check(calendrier.size() == 3 and (int(calendrier[1].home.id) == voulu or int(calendrier[1].away.id) == voulu), cle + " : calendrier à jour")
		await capture("amicaux-choix-%d" % t.x)
		# (i) : mini-fiche après une demi-seconde, rien au survol du nom.
		var nom := noeud("AmicalNom_0_1")
		await souris(rect(nom).get_center())
		await create_timer(.9).timeout
		check(app.get_node_or_null(load("res://ui/immersive08/mini_fiche.gd").NOM) == null, cle + " : rien au survol du nom")
		await souris(rect(noeud("AmicalInfo_0_1")).get_center())
		await create_timer(.9).timeout
		var fiche := app.find_child(load("res://ui/immersive08/mini_fiche.gd").NOM, false, false) as Control
		check(fiche != null and Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(rect(fiche)), cle + " : mini-fiche du club au (i)")
		await souris(Vector2(4, 4))
		await settle()
		check(app.get_node_or_null(load("res://ui/immersive08/mini_fiche.gd").NOM) == null, cle + " : la mini-fiche part avec la souris")
		await cliquer("AmicalGabi_1")
		check(int(amicaux()[1].adv) == habituel and not bool(amicaux()[1].chosen), cle + " : Gabi choisit ce match")
		await cliquer("AmicalProposition_0_1", Vector2(.05, .5))
		await cliquer("AmicalProposition_2_3", Vector2(.05, .5))
		await cliquer("AmicalGabiTout")
		check(amicaux().all(func(x: Dictionary): return not bool(x.chosen)), cle + " : Gabi choisit tout")
		if tour == 0:
			await cliquer("RepriseDecisionOption_amicaux_releve")
			check(str(app.model.clubLife.reprise.amicaux.programme) == "releve", cle + " : le programme se change d'un clic")
			await cliquer("RepriseDecisionOption_amicaux_equilibre")
		# Nom de club : fiche complète.
		await cliquer("AmicalNom_0_1")
		check(str(app.route) != "Préparation", cle + " : le nom ouvre la fiche du club (%s)" % app.route)
		tour += 1
	await nouvelle_carriere(30)
	for t: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await resolution(t)
		await ouvrir()
		check(amicaux().size() == 4, "Quatre amicaux (%d)" % amicaux().size())
		await mise_en_page("4 col. %d" % t.x, 4)
		var voulu := int(amicaux()[3].proposals[1].adv)
		await cliquer("AmicalProposition_3_1", Vector2(.05, .5))
		check(int(amicaux()[3].adv) == voulu, "4 col. %d : un clic choisit" % t.x)
		await capture("amicaux-choix-4-%d" % t.x)
	await toulouse()
	await joue()
	finish()

func attendu() -> bool:
	for d: Dictionary in app.model.clubLife.reprise.get("decisions", []):
		if str(d.get("key", "")) == "amicaux": return bool(d.get("pending", false))
	return false

## Programme pas encore arrêté : rien n'est coché, et un clic sur la proposition par défaut la valide (25/12/2026 : déjà
## cochée, son clic ne faisait rien et « Continuer » ramenait ici sans fin).
func a_valider(cle: String) -> void:
	check(attendu(), cle + " : programme encore à valider")
	check(noeud("AmicalAValider_1") != null, cle + " : « À valider » dans la colonne")
	var m: Dictionary = amicaux()[1]
	var k := -1
	for n in m.proposals.size():
		if int(m.proposals[n].adv) == int(m.adv) and bool(m.proposals[n].dom) == bool(m.dom): k = n
	check(k >= 0, cle + " : la proposition par défaut est dans la liste")
	if k < 0: return
	var rond := noeud("AmicalRond_1_%d" % k) as Panel
	var fond := rond.get_theme_stylebox("panel") as StyleBoxFlat if rond != null else null
	check(fond != null and fond.bg_color.a < .01, cle + " : proposition cerclée, pas cochée")
	await cliquer("AmicalProposition_1_%d" % k, Vector2(.05, .5))
	check(not attendu() and int(amicaux()[1].adv) == int(m.adv), cle + " : un clic sur la proposition par défaut valide")
	check(noeud("AmicalAValider_1") == null, cle + " : plus rien à valider")
	rond = noeud("AmicalRond_1_%d" % k) as Panel
	fond = rond.get_theme_stylebox("panel") as StyleBoxFlat if rond != null else null
	check(fond != null and fond.bg_color.a > .9, cle + " : l'adversaire est coché une fois validé")

## Toulouse porte l'identifiant 0 : un clic le choisit, aucune date ne se perd.
func toulouse() -> void:
	await nouvelle_carriere(1)
	await resolution(Vector2i(1920, 1080))
	await ouvrir()
	# Reprise plus tard que l'ouverture de la carrière : le programme n'est pas encore arrêté (l'aide de test ne tranche que l'échéance du jour).
	await a_valider("Bordeaux")
	# L'adversaire par défaut dépend des effectifs de la partie : on prend Toulouse là où il est proposé.
	var i := -1
	var j := -1
	for k in amicaux().size():
		for n in amicaux()[k].proposals.size():
			if int(amicaux()[k].proposals[n].adv) == 0: i = k; j = n
	check(amicaux().size() == 3 and i >= 0, "Toulouse : proposé à Bordeaux (%d dates)" % amicaux().size())
	if i < 0: return
	if int(amicaux()[i].adv) == 0: await cliquer("AmicalProposition_%d_%d" % [i, (j + 1) % 4], Vector2(.05, .5))
	await cliquer("AmicalProposition_%d_%d" % [i, j], Vector2(.05, .5))
	check(amicaux().size() == 3 and int(amicaux()[i].adv) == 0, "Toulouse : choisi d'un clic, trois dates")
	var autre := (i + 1) % 3
	await cliquer("AmicalProposition_%d_1" % autre, Vector2(.05, .5))
	check(amicaux().size() == 3 and int(amicaux()[i].adv) == 0 and bool(amicaux()[autre].chosen), "Toulouse : un choix ailleurs garde les trois dates")
	await cliquer("AmicalNom_%d_%d" % [i, j])
	check(str(app.route) != "Préparation", "Toulouse : son nom ouvre sa fiche (%s)" % app.route)

## Premier amical joué : la colonne montre l'issue, les blessés et les jeunes.
func joue() -> void:
	await nouvelle_carriere(9)
	await ouvrir()
	var date := str(amicaux()[0].date)
	app._command("reprise_decide", {"decision": "amicaux", "option": "equilibre"})
	await wait_idle()
	for essai in 60:
		# L'amical attend son jour : « Jour suivant » ce jour-là le confie au staff.
		if str(app.model.meta.calendarToday) > date: break
		for d: Dictionary in app.model.clubLife.reprise.get("decisions", []):
			if bool(d.get("pending", false)):
				app._command("reprise_decide", {"decision": d.key, "option": "staff"})
				await wait_idle()
		await Flow.settle_club_meetings(app, self, check)
		if not app._command("advance_day", {"fromDate": str(app.model.meta.calendarToday)}): break
		await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	await degager()
	check(amicaux()[0].get("score") != null, "Premier amical joué (%s)" % date)
	for t: Vector2i in [Vector2i(2560, 1440), Vector2i(1280, 720)]:
		await resolution(t)
		await ouvrir()
		await mise_en_page("joué %d" % t.x, 3)
		check(noeud("AmicalIssue_0") != null, "joué %d : issue affichée" % t.x)
		check(noeud("AmicalVide_blesses_0") != null or noeud("AmicalJoueur_blesses_0_0") != null, "joué %d : blessés" % t.x)
		check(noeud("AmicalVide_jeunes_0") != null or noeud("AmicalJoueur_jeunes_0_0") != null, "joué %d : jeunes" % t.x)
		await capture("amicaux-joue-%d" % t.x)
