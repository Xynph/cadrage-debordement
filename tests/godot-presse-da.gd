extends SceneTree
# Revue de presse (onglet de Compétitions après « Dans le monde », décision de Léo du 30/11/2026, accord de Léo via le directeur ;
# elle remplace l'écran Presse), carrière Monde réelle : aucun aplat doré hors Continuer (qui porte le seul), aucun bouton sans
# effet, tout est cliquable (article = petite fenêtre, journaliste = sa fiche), Échap ferme la petite fenêtre avant le menu,
# plus d'entrée Presse ni d'onglet Portraits, aucune pastille d'effet ni mot de tonalité rattaché à un article.
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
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
	print("REVUE DE PRESSE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func windows(node: Node) -> Array:
	var found: Array = []
	for child in node.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion(): found.append(child)
		found.append_array(windows(child))
	return found

func page() -> Control:
	return app.find_child("CarnetStandings", true, false) as Control

func visible_buttons() -> Array:
	var found: Array = []
	for button: Button in page().find_children("*", "Button", true, false):
		if button.is_visible_in_tree(): found.append(button)
	return found

func fill_of(button: Button, state: String) -> Color:
	var style := button.get_theme_stylebox(state) as StyleBoxFlat
	return style.bg_color if style != null else Color(0, 0, 0, 0)

## Charte finale : aucun aplat doré dans la page (Continuer, dans la coque, porte le seul) ; le texte doré reste permis ;
## aucun bouton visible sans effet.
func check_buttons(label: String) -> void:
	var aplats: Array[String] = []
	var morts: Array[String] = []
	for button: Button in visible_buttons():
		for state in ["normal", "hover", "pressed"]:
			var fond := fill_of(button, state)
			if fond.a > .05 and (fond.is_equal_approx(Charte.OR) or fond.is_equal_approx(Charte.OR_VIF)):
				aplats.append(str(button.name))
				break
		if not button.disabled and button.get_signal_connection_list("pressed").is_empty(): morts.append(str(button.name))
	check(aplats.is_empty(), label + " : aucun aplat doré dans la page, Continuer le porte seul " + str(aplats))
	check(morts.is_empty(), label + " : aucun bouton sans effet " + str(morts))

# ---- Données de la revue de presse (modèle synthétique : calculs vérifiés à la main, hors moteur) -----------------------------
## Quatre clubs, six semaines. RESULTATS_SYN : [identifiant, date, semaine, club domicile, club extérieur, points d, points e, essais d,
## essais e, essais [minute, côté, origine, joueur]]. LIGNES_SYN : classement final calculé à part (barème 4/2/0, bonus offensif à
## quatre essais, bonus défensif à sept points ou moins) : [club, points, matchs, pour, contre, victoires, rang du moteur : points, puis victoires,
## puis différence, puis points marqués]. Delta et Beta finissent à 13 points : le moteur met Beta (3 victoires) devant Delta, un tri par la
## seule différence de points les inverserait. Dernier élément de chaque résultat : possession brute [domicile, extérieur] (ne fait pas 100).
const NOMS_SYN := {1: "Alpha XV", 2: "Beta XV", 3: "Gamma XV", 4: "Delta XV"}
const RESULTATS_SYN := [["t1:1", "2026-10-02", 0, 1, 2, 30, 10, 4, 1, [[3, 0, "j", 1], [13, 0, "j", 1], [25, 0, "j", 1], [34, 1, "j", 2], [67, 0, "j", 1]], [40, 36]], ["t1:2", "2026-10-02", 0, 3, 4, 20, 20, 2, 2, [[37, 1, "j", 2], [49, 0, "j", 1], [72, 1, "j", 2], [74, 0, "j", 1]], [38, 38]], ["t1:3", "2026-10-09", 1, 1, 3, 3, 23, 0, 4, [[34, 1, "j", 2], [47, 1, "j", 2], [52, 1, "j", 2], [53, 1, "j", 2]], [20, 30]], ["t1:4", "2026-10-09", 1, 2, 4, 15, 11, 3, 1, [[29, 0, "j", 1], [40, 1, "j", 2], [66, 0, "j", 1], [70, 0, "j", 1]], [44, 41]], ["t1:5", "2026-10-16", 2, 1, 4, 11, 21, 1, 3, [[3, 1, "j", 2], [24, 1, "j", 2], [44, 0, "j", 1], [73, 1, "j", 2]], [39, 39]], ["t1:6", "2026-10-16", 2, 2, 3, 23, 15, 4, 3, [[7, 1, "j", 2], [29, 0, "j", 1], [30, 0, "j", 1], [35, 1, "j", 2], [50, 0, "j", 1], [56, 0, "j", 1], [66, 1, "j", 2]], [28, 35]], ["t1:7", "2026-10-23", 3, 2, 1, 11, 28, 1, 5, [[13, 1, "j", 2], [33, 1, "j", 2], [40, 1, "j", 2], [41, 1, "j", 2], [60, 1, "j", 2], [67, 0, "j", 1]], [33, 33]], ["t1:8", "2026-10-23", 3, 4, 3, 5, 20, 1, 4, [[11, 0, "j", 1], [33, 1, "j", 2], [50, 1, "j", 2], [58, 1, "j", 2], [72, 1, "j", 2]], [47, 31]], ["t1:9", "2026-10-30", 4, 3, 1, 3, 23, 0, 4, [[24, 1, "j", 2], [65, 1, "j", 2], [71, 1, "j", 2], [75, 1, "j", 2]], [36, 40]], ["t1:10", "2026-10-30", 4, 4, 2, 25, 10, 5, 2, [[20, 1, "j", 2], [21, 0, "j", 1], [26, 1, "j", 2], [29, 0, "j", 1], [31, 0, "j", 1], [48, 0, "j", 1], [61, 0, "j", 1]], [50, 50]], ["t1:11", "2026-11-06", 5, 4, 1, 20, 28, 4, 5, [[3, 0, "j", 1], [10, 1, "j", 2], [38, 0, "j", 1], [38, 0, "j", 1], [40, 0, "j", 1], [41, 1, "j", 2], [41, 1, "j", 2], [72, 1, "j", 2], [74, 1, "j", 2]], [42, 43]], ["t1:12", "2026-11-06", 5, 3, 2, 6, 15, 0, 3, [[18, 1, "j", 2], [41, 1, "j", 2], [51, 1, "j", 2]], [41, 34]]]
const LIGNES_SYN := [[1, 20, 6, 123, 88, 4, 1], [2, 13, 6, 84, 115, 3, 2], [4, 13, 6, 102, 104, 2, 3], [3, 12, 6, 87, 89, 2, 4]]

func modele_synthetique(fausser_classement: bool = false) -> Dictionary:
	var historique: Array = []
	for r: Array in RESULTATS_SYN:
		historique.append({"pair": [r[3], r[4]], "score": [r[5], r[6]], "tries": [r[7], r[8]], "essais": r[9], "fixtureId": r[0], "competitionId": "t1",
			"leagueId": "t1", "season": 1, "week": r[2], "date": r[1], "phase": "league", "affluence": 2340,
			"stats": [stats_syn(r[10][0]), stats_syn(r[10][1])]})
	var lignes: Array = []
	for l: Array in LIGNES_SYN:
		lignes.append({"id": l[0], "name": NOMS_SYN[l[0]], "points": l[1] + (3 if fausser_classement and l[0] == 1 else 0), "played": l[2], "pf": l[3], "pa": l[4], "won": l[5], "rank": l[6], "form": []})
	return {"meta": {"leagueId": "t1", "calendarToday": "2026-11-07", "season": 1, "week": 6}, "club": {"id": 1, "name": "Alpha XV"},
		"leagues": [{"id": "t1", "name": "Ligue d'essai", "rows": lignes}], "history": historique, "clubNext": {}, "catalogue": [],
		"monde": {"presse": {"t1": [{"id": "p1", "name": "Ana Test", "outlet": "Radio Test", "style": "analyse"}, {"id": "p2", "name": "Bob Test", "outlet": "Journal Test", "style": "technique"}]}}}

func stats_syn(possession: int) -> Dictionary:
	return {"possession": possession, "territory": 50, "scrums": 3, "scrumsWon": 2, "lineouts": 5, "lineoutsWon": 4, "penalties": 7, "yellows": 0}

func texte_article(a: Dictionary) -> String:
	var morceaux: Array[String] = [str(a.titre), str(a.chapo), str(a.citation)]
	for p: Variant in a.corps: morceaux.append(str(p))
	return " ".join(morceaux).replace(" ", " ")

func article_de(archives: Array, fixture: String) -> Dictionary:
	for s: Dictionary in archives:
		for a: Dictionary in s.articles:
			if str(a.get("resultat", {}).get("fixtureId", "")) == fixture: return a
	return {}

## Contrôles du texte et de la recherche, sans partie jouée : rang et points recalculés à la semaine de l'article, aucun fait de
## déroulé sans donnée, recherche et filtres sur toutes les archives, numérotation unique, espaces insécables.
func controles_donnees() -> void:
	var D := load("res://ui/immersive08/revue_de_presse_donnees.gd")
	var archives: Array = D.archives(modele_synthetique())
	check(archives.size() == 6, "Six semaines d'archives pour six journées (%d)" % archives.size())
	# Rang et points d'un article ancien : ceux de sa semaine, jamais ceux d'aujourd'hui (Alpha : 1re avec 5 points après la 1re journée).
	var premier := article_de(archives, "t1:1")
	var t1 := texte_article(premier)
	check(not premier.is_empty() and t1.contains("1re") and t1.contains("5 points"), "Article de la semaine 1 : rang et points de la semaine 1 (1re, 5 points) : " + t1.substr(0, 400))
	check(not t1.contains("avec 20 points") and not t1.contains("(20 points)") and not t1.contains("2e ") and not t1.contains("6 matchs"), "Article de la semaine 1 : rien du classement d'aujourd'hui (2e, 20 points, 6 matchs) : " + t1.substr(0, 400))
	var dernier := article_de(archives, "t1:11")
	var t11 := texte_article(dernier)
	check(not dernier.is_empty() and t11.contains("1re") and t11.contains("20 points"), "Article de la semaine 6 : classement de la semaine 6 (Alpha 1re avec 20 points) : " + t11.substr(0, 400))
	# Rang du MOTEUR (points, puis victoires, puis différence) : Beta et Delta à 13 points, Beta (3 victoires) 2e, Delta 3e ; un tri par la
	# seule différence les inverserait. Le recalcul est comparé au rang du moteur, pas à son propre tri.
	var ctx: Dictionary = D._contexte(modele_synthetique())
	var tableau: Dictionary = D._classement_au(ctx, "2026-11-06")
	check(bool(D._recalcul_fiable(ctx)) and int(tableau.get("2", {}).get("rang", 0)) == 2 and int(tableau.get("4", {}).get("rang", 0)) == 3, "Classement recalculé : Beta 2e, Delta 3e comme le moteur (%s)" % str(tableau))
	check(int(D._ligne(ctx, "t1", 2).get("rang", 0)) == 2 and int(D._ligne(ctx, "t1", 4).get("rang", 0)) == 3, "Rang courant lu sur le moteur : Beta 2e, Delta 3e")
	# Le recalcul s'aligne sur le moteur : si le moteur classait Delta devant Beta (tri par la différence), c'est ce tri-là qui serait retenu ;
	# et un classement du moteur qu'aucun tri connu n'explique rend le recalcul non fiable (aucun rang d'article ancien).
	var inverse := modele_synthetique()
	for ligne: Dictionary in inverse.leagues[0].rows:
		if int(ligne.id) == 2: ligne["rank"] = 3
		elif int(ligne.id) == 4: ligne["rank"] = 2
	var ctx_inverse: Dictionary = D._contexte(inverse)
	check(bool(D._recalcul_fiable(ctx_inverse)) and ctx_inverse.criteres == ["points", "diff", "pf"] and int(D._classement_au(ctx_inverse, "2026-11-06").get("4", {}).get("rang", 0)) == 2, "Rang du moteur inversé : le tri retenu est celui du moteur (différence), Delta 2e")
	var inexplique := modele_synthetique()
	for ligne: Dictionary in inexplique.leagues[0].rows:
		if int(ligne.id) == 3: ligne["rank"] = 1
	check(not D._recalcul_fiable(D._contexte(inexplique)), "Un classement du moteur qu'aucun tri connu n'explique rend le recalcul non fiable")
	# Recalcul non fiable (classement affiché qui ne correspond pas aux résultats) : aucun rang dans les articles anciens.
	var douteux: Array = D.archives(modele_synthetique(true))
	var td := texte_article(article_de(douteux, "t1:1"))
	check(not td.contains("classement") and not td.contains(" place") and not td.contains("position") and not td.contains("points en"), "Classement affiché incohérent avec les résultats : aucun rang écrit : " + td.substr(0, 300))
	# Aucune « prochaine affiche » dans un article qui n'est pas la dernière rencontre du club.
	for s: Dictionary in archives:
		for a: Dictionary in s.articles:
			check(not texte_article(a).contains("Prochain rendez-vous"), "Aucune prochaine affiche dans un article d'archive (%s)" % str(a.titre))
	# Égalité parfaite (Gamma et Delta : 2 points, 0 victoire, même différence, mêmes points marqués après la 1re journée) : aucun rang net.
	var egal := texte_article(article_de(archives, "t1:2"))
	check(egal.contains("2 points") and not egal.contains(" place") and not egal.contains("position") and not egal.contains("2e") and not egal.contains("3e"), "Égalité parfaite : les points sans rang net : " + egal.substr(0, 300))
	# Le rang ne s'accorde pas avec le club : « à la 1re place », jamais « est 1re ».
	for s: Dictionary in archives:
		for a: Dictionary in s.articles:
			var tr := texte_article(a)
			check(not (" est 1re" in tr) and not (" est 1er" in tr) and not (" est 2e" in tr) and not ("est 3e" in tr), "Rang accordé avec « place » (%s)" % str(a.titre))
	# Un nul s'écrit comme un nul.
	var nul := article_de(archives, "t1:2")
	var titre_nul := str(nul.get("titre", ""))
	check(not nul.is_empty() and ("nul" in titre_nul.to_lower() or "dos à dos" in titre_nul or "accroche" in titre_nul or "Rien ne sépare" in titre_nul or "neutralisent" in titre_nul), "Un 20-20 a un titre de match nul : " + titre_nul)
	# Aucun fait de déroulé sans donnée : phrases tirées au sort retirées, essais par période conformes aux minutes du moteur.
	var interdits := ["break", "sans trembler", "bout en bout", "du début à la fin", "toute la rencontre", "a poussé", "a cru à l'exploit", "suspense", "au finish", "fait la différence", "fait le plein", "de la semaine"]
	var re := RegEx.new()
	re.compile("[0-9]+")
	var avec_periode := 0
	for s: Dictionary in archives:
		for a: Dictionary in s.articles:
			var texte := texte_article(a)
			for mot: String in interdits: check(not texte.to_lower().contains(mot.to_lower()), "Aucune affirmation sans donnée « %s » (%s)" % [mot, str(a.titre)])
			for p: Variant in a.corps:
				if not str(p).contains("période"): continue
				avec_periode += 1
				var res: Dictionary = a.resultat
				var k := 0 if str(res.pair[0]) == str(a.clubs[0]) else 1
				var attendu: Array[int] = [0, 0, 0, 0]
				for e: Array in res.essais: attendu[(0 if int(e[0]) <= 40 else 2) + (0 if int(e[1]) == k else 1)] += 1
				var lus: Array[int] = []
				for m in re.search_all(str(p).replace(" ", " ")): lus.append(int(m.get_string()))
				check(lus == attendu, "Essais par période conformes aux minutes du moteur : %s (lus %s, attendus %s)" % [str(a.titre), str(lus), str(attendu)])
	check(avec_periode >= 6, "Des paragraphes d'essais par période sont écrits quand les minutes existent (%d)" % avec_periode)
	# Possession : exactement le chiffre de l'écran des statistiques du même match (part du total a / (a + b), arrondi du domicile), jamais
	# les nombres bruts du moteur ; « avantage » seulement sur un écart net, le club cité est le dominant.
	var CR := load("res://ui/immersive08/compte_rendu_carte.gd")
	var re_pct := RegEx.new()
	re_pct.compile("[0-9]+ %")
	var phrases_possession := 0
	for s: Dictionary in archives:
		for a: Dictionary in s.articles:
			for p: Variant in a.corps:
				var ph := str(p).replace(char(160), " ")
				if not ph.to_lower().contains("possession"): continue
				phrases_possession += 1
				var res: Dictionary = a.resultat
				var ecran := 0
				var gauche := 0
				for ligne: Array in CR._stats({"report": res, "essais": []}):
					if str(ligne[0]) == "Possession": gauche = int(ligne[1])
				var k := 0 if str(res.pair[0]) == str(a.clubs[0]) else 1
				var part_a := gauche if k == 0 else 100 - gauche
				var lus: Array[int] = []
				for m in re_pct.search_all(ph): lus.append(int(m.get_string().replace(" %", "")))
				lus.sort()
				var attendus: Array[int] = [mini(part_a, 100 - part_a), maxi(part_a, 100 - part_a)]
				check(lus == attendus, "Possession exacte (écran des statistiques) : %s (lus %s, écran %s)" % [str(a.titre), str(lus), str(attendus)])
				var net := absi(2 * part_a - 100) >= 4
				var cite_a := ph.contains(str(a.noms[0]))
				var cite_b := ph.contains(str(a.noms[1]))
				if net: check(cite_a != cite_b and cite_a == (part_a > 50), "Le club cité pour la possession est le dominant (%s)" % ph)
				else: check(cite_a and cite_b and not ph.contains("avantage") and not ph.contains("penché") and not ph.contains("plus longtemps"), "Pas d'« avantage » sur une possession équilibrée (%s)" % ph)
	check(phrases_possession >= 10, "Des phrases de possession sont écrites (%d)" % phrases_possession)
	# Numérotation unique : la semaine d'un article est celle de sa colonne.
	for s: Dictionary in archives:
		for a: Dictionary in s.articles: check(int(a.semaine) == int(s.numero), "Même numéro de semaine dans la fenêtre et dans l'historique (%s : %s / %s)" % [str(a.titre), str(a.semaine), str(s.numero)])
	# Recherche et filtre sur TOUTES les archives (pas seulement la page affichée), semaines vides retirées.
	var tout: Array = D.filtrer(archives, "", "")
	check(tout.size() == 6, "Sans filtre : les six semaines")
	var trouve: Array = D.filtrer(archives, "", "delta")
	var attendus := 0
	for s: Dictionary in archives:
		for a: Dictionary in s.articles:
			if str(a.titre).to_lower().contains("delta"): attendus += 1
	var obtenus := 0
	var plus_ancienne := 99
	for s: Dictionary in trouve:
		obtenus += s.articles.size()
		plus_ancienne = mini(plus_ancienne, int(s.numero))
	check(attendus > 0 and obtenus == attendus, "La recherche « delta » trouve tous les articles des archives (%d / %d)" % [obtenus, attendus])
	check(trouve.size() > D.SEMAINES_PAR_PAGE and plus_ancienne <= 2, "La recherche trouve aussi des articles de la 2e page d'archives (semaine la plus ancienne : %d, %d semaines)" % [plus_ancienne, trouve.size()])
	check(D.filtrer(archives, "", "  GAMMA ").size() > 0 and D.filtrer(archives, "", "zzzz").is_empty(), "Recherche sans casse ni espaces autour ; sans résultat, aucune semaine vide")
	for filtre: String in ["Radio Test", "Journal Test"]:
		for s: Dictionary in D.filtrer(archives, filtre, ""):
			check(not s.articles.is_empty(), "Aucune semaine vide avec le filtre « %s » (semaine %s)" % [filtre, str(s.numero)])
			for a: Dictionary in s.articles: check(str(a.journaliste.outlet) == filtre, "Le filtre « %s » ne garde que ce média" % filtre)
	# Espaces insécables : nombre et unité, milliers.
	var typo: String = D._typo("2 340 spectateurs, 60 % et 7 points")
	check(typo == "2 340 spectateurs, 60 % et 7 points", "Espaces insécables dans les milliers et entre le nombre et son unité : " + typo.replace(" ", "_"))
	# Élisions et casse des noms.
	check(D._typo("Lourde défaite de Alder Fen XV et privé de Arthur") == "Lourde défaite d'Alder Fen XV et privé d'Arthur", "Élisions « de » devant une voyelle")
	check(D._nom_joueur("Arthur BLOOMFIELD") == "Arthur Bloomfield" and D._nom_joueur("Tom KINGSLEY-ROWE") == "Tom Kingsley-Rowe", "Noms de joueurs en minuscules sauf l'initiale")

func click(button: Button) -> void:
	var nom := str(button.name)
	button.pressed.emit()
	# Attente d'état, jamais de durée fixe : le moteur a fini de répondre (une fiche de club ouverte lance ses propres commandes dont la
	# réponse reconstruit la page) avant de lire l'écran.
	await wait_idle()
	await settle(4)
	check(windows(app).is_empty(), "Aucune fenêtre système après le clic sur " + nom)

func petite_fenetre(nom: String) -> Control:
	var f := app.find_child(nom, true, false) as Control
	return f if f != null and f.is_inside_tree() and not f.is_queued_for_deletion() else null

func fermer_petite_fenetre() -> bool:
	return load("res://ui/petite_fenetre.gd").fermer_derniere(app.get_tree())

## Contrôles de lisibilité : cibles d'au moins 24 px et textes d'au moins 11 px (720p compris).
func check_tailles(label: String) -> void:
	var trop_petits: Array[String] = []
	for button: Button in visible_buttons():
		var r := button.get_global_rect()
		if r.size.y < 24.0 or r.size.x < 24.0: trop_petits.append("%s %s" % [button.name, str(r.size)])
	check(trop_petits.is_empty(), label + " : cibles cliquables d'au moins 24 px " + str(trop_petits.slice(0, 4)))
	var mini := 99
	for etiquette: Label in page().find_children("*", "Label", true, false):
		if etiquette.is_visible_in_tree(): mini = mini if etiquette.get_theme_font_size("font_size") >= mini else etiquette.get_theme_font_size("font_size")
	check(mini >= 11, label + " : textes d'au moins 11 px (%d)" % mini)

func run() -> void:
	controles_donnees()
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()

	# Plus d'écran Presse : ni entrée dans le menu, ni onglet Portraits ; l'ancienne route ouvre l'onglet de Compétitions.
	check(app.find_child("Nav_Presse", true, false) == null, "Aucune entrée Presse dans le menu de gauche")
	app.management_ui.erase("revue")
	app._navigate("Presse")
	await wait_idle()
	await settle(10)
	check(app.route == "Classements", "L'ancienne route Presse ouvre Compétitions (%s)" % app.route)
	check(page() != null and page().find_child("CompetitionRevue", true, false) != null, "L'onglet « Revue de presse » existe dans Compétitions")
	if page() == null: return finish()
	var monde := page().find_child("CompetitionMonde", true, false) as Control
	var revue := page().find_child("CompetitionRevue", true, false) as Control
	check(monde != null and revue != null and revue.position.x > monde.position.x, "« Revue de presse » vient après « Dans le monde »")
	check(page().find_child("RevuePapier", true, false) != null, "La feuille de journal est affichée")
	check(page().find_child("PressTabs", true, false) == null and page().find_child("PressCanvasTab2", true, false) == null and page().find_children("PressPerson_*", "Button", true, false).is_empty(), "Plus d'onglet Portraits ni de relations avec les journalistes")
	check_buttons("Journal")
	check_tailles("Journal 1080p")
	# Les noms de clubs de la feuille sont des liens (fiche du club) : même contrôle que l'ancien journal, sur la nouvelle page.
	var clubs: Array = []
	for bouton: Button in visible_buttons():
		if str(bouton.get_meta("entity_kind", "")) == "club": clubs.append(bouton)
	check(not clubs.is_empty(), "Les noms de clubs du journal sont des liens")
	if not clubs.is_empty():
		await click(clubs[0])
		check(app.route != "Classements", "Clic sur un club : on change d'écran (" + str(app.route) + ")")
		app._navigate("Presse")
		await wait_idle()
		await settle(10)
	# Rien ne dit à quoi touche un article : ni mot de tonalité, ni pastille d'effet, ni relation.
	var interdits := ["Tendue", "Neutre", "Fraîche", "Relation", "Portraits", "Effet", "Direction +", "Médias +", "Pression +", "Supporters +"]
	for etiquette: Label in page().find_children("*", "Label", true, false):
		for mot: String in interdits: check(not etiquette.text.contains(mot), "Aucun mot d'effet ou de relation « %s » (%s)" % [mot, etiquette.text])
	check(page().find_children("*Confirm*", "Button", true, false).is_empty() and page().find_children("*Valider*", "Button", true, false).is_empty(), "Aucun bouton Confirmer ni Valider")

	# Un article : petite fenêtre ; Échap la ferme et laisse l'écran (pas de menu) ; la fiche du journaliste s'ouvre depuis la fenêtre.
	var une := page().find_child("RevueUne", true, false) as Button
	check(une != null, "La une est cliquable")
	if une != null:
		await click(une)
		check(petite_fenetre("RevueArticle") != null, "Le clic sur la une ouvre la petite fenêtre de l'article")
		var fenetre := petite_fenetre("RevueArticle")
		check(fenetre != null and fenetre.find_child("ArticleJournaliste", true, false) != null, "Le nom du journaliste est cliquable dans l'article")
		var suivant := fenetre.find_child("ArticleSuivant", true, false) as Button if fenetre != null else null
		if suivant != null:
			await click(suivant)
			check(petite_fenetre("RevueArticle") != null, "L'article suivant remplace la fenêtre")
		var nom := petite_fenetre("RevueArticle").find_child("ArticleJournaliste", true, false) as Button if petite_fenetre("RevueArticle") != null else null
		if nom != null:
			await click(nom)
			check(petite_fenetre("RevueJournaliste") != null, "Le nom du journaliste ouvre sa fiche")
			check(fermer_petite_fenetre(), "Échap ferme la fiche du journaliste")
			await settle(4)
			check(petite_fenetre("RevueJournaliste") == null, "La fiche est fermée")
		fermer_petite_fenetre()
		await settle(4)
		check(petite_fenetre("RevueArticle") == null and app.route == "Classements", "Échap ferme l'article sans quitter l'écran")
	# Signatures : chaque nom ouvre la fiche du journaliste.
	var signatures := page().find_children("RevueSignature_*", "Button", true, false)
	check(signatures.size() >= 2, "Les signatures sont cliquables (%d)" % signatures.size())
	if not signatures.is_empty():
		await click(signatures[0])
		check(petite_fenetre("RevueJournaliste") != null, "Une signature ouvre la fiche du journaliste")
		fermer_petite_fenetre()
		await settle(4)
	# Historique : archives par semaine, article cliquable.
	await click(page().find_child("RevueVueHistorique", true, false))
	check(page().find_child("RevueArchives", true, false) != null, "L'Historique affiche les archives du club")
	check_buttons("Historique")
	check_tailles("Historique 1080p")
	var archives := page().find_children("RevueArchive_*", "Button", true, false)
	if not archives.is_empty():
		await click(archives[0])
		check(petite_fenetre("RevueArticle") != null, "Un article des archives ouvre sa petite fenêtre")
		fermer_petite_fenetre()
		await settle(4)
	# Retour au Journal ; 1280 × 720 : même feuille, cibles de 24 px.
	await click(page().find_child("RevueVueJournal", true, false))
	root.size = Vector2i(1280, 720)
	await settle(10)
	# Fenêtre réduite sans reconstruction de la page : les cibles (onglets, pastilles, liens de l'en-tête) restent d'au moins 24 px.
	if page() != null: check_tailles("Journal 720p (fenêtre réduite)")
	app._navigate("Presse")
	await wait_idle()
	await settle(10)
	check(page() != null and page().find_child("RevuePapier", true, false) != null, "1280x720 : la feuille de journal est affichée")
	if page() != null: check_tailles("Journal 720p")
	root.size = Vector2i(1920, 1080)
	await settle(10)
	app._navigate("Presse")
	await wait_idle()
	await settle(10)
	check_tailles("Journal 1080p (retour)")
	app.management_ui.competition.tab = "league"
	finish()
