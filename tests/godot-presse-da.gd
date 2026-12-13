extends SceneTree
# Revue de presse (onglet de Compétitions après « Dans le monde », décision de Léo du 30/11/2026, accord de Léo via le directeur ;
# elle remplace l'écran Presse), carrière Monde réelle : aucun aplat doré hors Continuer (qui porte le seul), aucun bouton sans
# effet, tout est cliquable (article = petite fenêtre, journaliste = sa fiche), Échap ferme la petite fenêtre avant le menu,
# plus d'entrée Presse ni d'onglet Portraits, aucune pastille d'effet ni mot de tonalité rattaché à un article.
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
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
		"decisions": {"report": rapport_syn(RESULTATS_SYN[10], 42)},
		"leagues": [{"id": "t1", "name": "Ligue d'essai", "rows": lignes}], "history": historique, "clubNext": {}, "catalogue": [],
		"monde": {"presse": {"t1": [{"id": "p1", "name": "Ana Test", "outlet": "Radio Test", "style": "analyse"}, {"id": "p2", "name": "Bob Test", "outlet": "Journal Test", "style": "technique"}]}}}

## Rapport du dernier match du club tel que le moteur le donne (`decisions.report`) : essais détaillés, statistiques et analyse avec la
## minute de mi-temps réelle du match (le temps additionnel de la 1re période la repousse souvent après la 40e).
func rapport_syn(r: Array, mi_temps: int) -> Dictionary:
	var essais: Array = []
	for e: Array in r[9]: essais.append({"minute": e[0], "side": e[1], "origin": e[2], "zone": 0, "id": null, "name": null})
	return {"pair": [r[3], r[4]], "score": [r[5], r[6]], "side": 0 if r[3] == 1 else 1, "teams": [{"id": r[3], "name": NOMS_SYN[r[3]]}, {"id": r[4], "name": NOMS_SYN[r[4]]}],
		"stats": [stats_syn(r[10][0]), stats_syn(r[10][1])], "essais": essais, "affluence": 2340, "weather": "Sec", "analyse": {"miTemps": mi_temps}}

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
	re.compile("[0-9]+|aucun")
	var avec_periode := 0
	for s: Dictionary in archives:
		for a: Dictionary in s.articles:
			var texte := texte_article(a)
			for mot: String in interdits: check(not texte.to_lower().contains(mot.to_lower()), "Aucune affirmation sans donnée « %s » (%s)" % [mot, str(a.titre)])
			var res: Dictionary = a.resultat
			var dernier_du_club := str(res.get("fixtureId", "")) == "t1:11"
			var paragraphes_periode := 0
			for p: Variant in a.corps:
				if not str(p).contains("période"): continue
				paragraphes_periode += 1
				avec_periode += 1
				var k := 0 if str(res.pair[0]) == str(a.clubs[0]) else 1
				var attendu: Array[int] = [0, 0, 0, 0]
				# Coupe à la mi-temps du moteur (42e minute dans le rapport du match), jamais à la 40e supposée.
				for e: Array in res.essais: attendu[(0 if int(e[0]) <= 42 else 2) + (0 if int(e[1]) == k else 1)] += 1
				var lus: Array[int] = []
				for m in re.search_all(str(p).replace(char(160), " ")): lus.append(int(m.get_string()))
				check(lus == attendu, "Essais par période conformes à la mi-temps du moteur (42e) : %s (lus %s, attendus %s)" % [str(a.titre), str(lus), str(attendu)])
			# Sans mi-temps connue (l'historique ne la garde pas), aucun paragraphe par période.
			check(dernier_du_club or paragraphes_periode == 0, "Pas de paragraphe par période sans mi-temps connue (%s)" % str(a.titre))
	check(avec_periode >= 1, "Un paragraphe d'essais par période est écrit pour le match dont la mi-temps est connue (%d)" % avec_periode)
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
	# Rubrique (Historique en journal, choix 46) : ne garde que cette rubrique, sur toutes les semaines ; « » = toutes.
	check(D.filtrer(archives, "", "", "").size() == archives.size(), "Sans rubrique : toutes les semaines")
	for rubrique: String in ["Match", "Terrain"]:
		var attendu_r := 0
		for s: Dictionary in archives:
			for a: Dictionary in s.articles:
				if str(a.rubrique) == rubrique: attendu_r += 1
		var obtenu_r := 0
		for s: Dictionary in D.filtrer(archives, "", "", rubrique):
			for a: Dictionary in s.articles:
				obtenu_r += 1
				check(str(a.rubrique) == rubrique, "La rubrique « %s » ne garde qu'elle (%s)" % [rubrique, str(a.titre)])
		check(obtenu_r == attendu_r, "La rubrique « %s » garde tous ses articles (%d / %d)" % [rubrique, obtenu_r, attendu_r])
	# Espaces insécables : nombre et unité, milliers.
	var typo: String = D._typo("2 340 spectateurs, 60 % et 7 points")
	check(typo == "2 340 spectateurs, 60 % et 7 points", "Espaces insécables dans les milliers et entre le nombre et son unité : " + typo.replace(" ", "_"))
	# Élisions et casse des noms.
	check(D._typo("Lourde défaite de Alder Fen XV et privé de Arthur") == "Lourde défaite d'Alder Fen XV et privé d'Arthur", "Élisions « de » devant une voyelle")
	check(D._nom_joueur("Arthur BLOOMFIELD") == "Arthur Bloomfield" and D._nom_joueur("Tom KINGSLEY-ROWE") == "Tom Kingsley-Rowe", "Noms de joueurs en minuscules sauf l'initiale")

## Le soir d'un match (la journée n'est pas clôturée) : le classement et l'historique ne contiennent pas encore le match du club, le moteur
## donne le rapport du match (`decisions.report`) et le calendrier du club le marque joué ; la prochaine affiche du moteur saute ce match.
## `confirme` : résultat validé (calendrier : joué, affiche suivante = Beta le 13 novembre) ; sinon match terminé mais pas validé (calendrier :
## pas encore joué, la « prochaine affiche » du moteur est le match qu'on vient de jouer).
const LIGNES_SOIR := [[1, 15, 5, 95, 68, 3, 1], [3, 12, 5, 81, 74, 2, 2], [4, 12, 5, 82, 76, 2, 3], [2, 9, 5, 69, 109, 2, 4]]

func entree_calendrier(id: String, date: String, semaine: int, dom: int, ext: int, score: Variant, joue: bool) -> Dictionary:
	return {"id": id, "date": date, "week": semaine, "home": {"id": dom, "name": NOMS_SYN[dom]}, "away": {"id": ext, "name": NOMS_SYN[ext]}, "score": score, "played": joue,
		"leagueId": "t1", "competitionId": "t1", "phase": "league", "competitionRound": semaine, "neutral": false}

func modele_soir(confirme: bool, avec_calendrier: bool = true) -> Dictionary:
	var m := modele_synthetique()
	var historique: Array = []
	for r: Dictionary in m.history:
		if int(r.week) <= 4: historique.append(r)
	m["history"] = historique
	var lignes: Array = []
	for l: Array in LIGNES_SOIR: lignes.append({"id": l[0], "name": NOMS_SYN[l[0]], "points": l[1], "played": l[2], "pf": l[3], "pa": l[4], "won": l[5], "rank": l[6], "form": []})
	m["leagues"] = [{"id": "t1", "name": "Ligue d'essai", "rows": lignes}]
	m["meta"]["calendarToday"] = "2026-11-06"
	m["meta"]["week"] = 5
	var calendrier: Array = []
	for r: Array in RESULTATS_SYN:
		if r[3] != 1 and r[4] != 1: continue
		var joue: bool = int(r[2]) <= 4 or (confirme and str(r[0]) == "t1:11")
		calendrier.append(entree_calendrier(str(r[0]), str(r[1]), int(r[2]), int(r[3]), int(r[4]), [r[5], r[6]] if joue else null, joue))
	calendrier.append(entree_calendrier("t1:13", "2026-11-13", 6, 1, 2, null, false))
	calendrier.append(entree_calendrier("t1:15", "2026-11-20", 7, 3, 1, null, false))
	var beta := {"id": 2, "name": "Beta XV"}
	var delta := {"id": 4, "name": "Delta XV"}
	m["clubNext"] = {"1": {"opponent": beta, "home": true, "neutral": false, "date": "2026-11-13", "week": 6}} if confirme else {"1": {"opponent": delta, "home": false, "neutral": false, "date": "2026-11-06", "week": 5}}
	if avec_calendrier: m["calendar"] = calendrier
	return m

func controles_soir_de_match() -> void:
	var D := load("res://ui/immersive08/revue_de_presse_donnees.gd")
	for confirme: bool in [true, false]:
		var etat := "résultat validé" if confirme else "match terminé, résultat non validé"
		var m := modele_soir(confirme)
		var ctx: Dictionary = D._contexte(m)
		check(bool(D._recalcul_fiable(ctx)), "Soir de match (%s) : le recalcul retrouve le classement affiché sans le match du soir" % etat)
		# Le match du soir est ajouté à l'historique vu par la revue, marqué provisoire.
		var provisoires := 0
		for r: Dictionary in ctx.model.history:
			if bool(r.get("provisoire", false)): provisoires += 1
		check(provisoires == 1 and ctx.provisoires.has("1") and ctx.provisoires.has("4"), "Soir de match (%s) : le match du soir est repris du rapport (%d)" % [etat, provisoires])
		# La prochaine rencontre : la première du calendrier après l'article, pas encore jouée ; jamais le match du soir ni celui d'avant.
		check(str(D._suite(ctx, 1).get("date", "")) == "2026-11-13", "Soir de match (%s) : la prochaine rencontre du club est le 13 novembre (%s)" % [etat, str(D._suite(ctx, 1))])
		check(str(D._suite(ctx, 1, "2026-11-06").get("date", "")) == "2026-11-13" and bool(D._suite(ctx, 1, "2026-11-06").get("domicile", false)), "Soir de match (%s) : après le 6 novembre, réception de Beta le 13" % etat)
		check(D._suite(ctx, 1, "2026-10-30").is_empty(), "Soir de match (%s) : après le 30 octobre la rencontre suivante (6 novembre) est déjà jouée, aucun rendez-vous annoncé" % etat)
		var extras: Array = D._extras(ctx)
		var affiche_stade := ""
		for x: Dictionary in extras:
			if str(x.theme) == "stade": affiche_stade = str(x.date)
		check(affiche_stade == "2026-11-13", "Soir de match (%s) : l'affiche annoncée est celle du 13 novembre, pas le match qu'on vient de jouer (%s)" % [etat, affiche_stade])
		# L'article d'affiche est publié aujourd'hui (6 novembre) : signé du jour du jeu, le match du 13 reste dans le texte.
		for x: Dictionary in extras:
			if str(x.theme) != "stade": continue
			D._habiller(x, ctx)
			var ta := texte_article(x)
			check(str(x.date) == "2026-11-06" and str(x.date_courte) == D.date_courte("2026-11-06") and ta.contains("vendredi 13 novembre 2026"), "Soir de match (%s) : l'article d'affiche est signé du jour du jeu (%s), le match du 13 est dans le texte : %s" % [etat, str(x.date), ta.substr(0, 300)])
		# La une parle du match du soir (pas de celui du 30 octobre), avec ses points exacts et sans place.
		var numero: Dictionary = D.numero(m)
		var une: Dictionary = numero.une
		var tu := texte_article(une)
		check(str(une.get("resultat", {}).get("fixtureId", "")) == "t1:11", "Soir de match (%s) : la une est le match du soir (%s)" % [etat, str(une.get("titre", ""))])
		check(tu.contains("28") and tu.contains("20 points") and tu.contains("6 matchs"), "Soir de match (%s) : la une cite le score du soir et 20 points en 6 matchs : %s" % [etat, tu.substr(0, 400)])
		check(not tu.contains(" place") and not tu.contains("position"), "Soir de match (%s) : aucune place écrite tant que la journée n'est pas close : %s" % [etat, tu.substr(0, 300)])
		check(tu.contains("Prochain rendez-vous : réception de Beta XV, vendredi 13 novembre 2026"), "Soir de match (%s) : prochain rendez-vous = réception de Beta XV le 13 novembre : %s" % [etat, tu.substr(0, 600)])
		# Essais par période : la mi-temps du moteur (42e) place les essais des 41e et 42e minutes en 1re période.
		var periode := ""
		for p: Variant in une.corps:
			if str(p).contains("période"): periode = str(p).replace(char(160), " ")
		check(periode.contains("Première période : Alpha XV 3 essais, Delta XV 4 essais. Seconde période : Alpha XV 2 essais, Delta XV aucun essai.") or periode.contains("première période, Alpha XV 3 essais et Delta XV 4 essais ; en seconde, Alpha XV 2 essais et Delta XV aucun essai."), "Soir de match (%s) : essais par période coupés à la 42e minute : %s" % [etat, periode])
		# Dans les archives : seul le dernier article du club annonce un prochain rendez-vous ; le match du 30 octobre n'en annonce aucun.
		var annonces := 0
		for s: Dictionary in D.archives(m):
			for a: Dictionary in s.articles:
				var contient := texte_article(a).contains("Prochain rendez-vous")
				if contient: annonces += 1
				check(not contient or str(a.get("resultat", {}).get("fixtureId", "")) == "t1:11", "Soir de match (%s) : seul l'article du dernier match annonce un rendez-vous (%s, %s)" % [etat, str(a.titre), str(a.get("resultat", {}).get("fixtureId", ""))])
		check(annonces >= 1, "Soir de match (%s) : le dernier match annonce son rendez-vous dans les archives" % etat)
	# Sans calendrier (doute) : aucun rendez-vous pour le club, ni sur la une ni dans les archives.
	var m2 := modele_soir(true, false)
	var ctx2: Dictionary = D._contexte(m2)
	check(D._suite(ctx2, 1, "2026-10-30").is_empty() and D._suite(ctx2, 1, "2026-11-06").is_empty(), "Sans calendrier du club, aucun « prochain rendez-vous » vérifiable")
	for s: Dictionary in D.archives(m2):
		for a: Dictionary in s.articles: check(not texte_article(a).contains("Prochain rendez-vous"), "Sans calendrier : aucun rendez-vous annoncé (%s)" % str(a.titre))
	# Sans mi-temps connue (rapport sans analyse) : aucune coupe supposée, pas de paragraphe par période.
	var m3 := modele_soir(true)
	m3["decisions"]["report"].erase("analyse")
	for s: Dictionary in D.archives(m3):
		for a: Dictionary in s.articles:
			for p: Variant in a.corps: check(not str(p).contains("période"), "Mi-temps inconnue : aucun paragraphe par période (%s)" % str(a.titre))

## Première journée partielle : Alpha a battu Beta (30-10, 5 points) le 2 octobre, Gamma - Delta n'est pas encore joué. Classement du moteur :
## Alpha 1er, puis Gamma et Delta (0 point, 0 match : égalité parfaite, rangs 2 et 3), Beta 4e (0 point, différence de -20).
func modele_partiel() -> Dictionary:
	var m := modele_synthetique()
	var premier: Dictionary = m.history[0]
	m["history"] = [premier]
	m["decisions"] = {}
	var lignes: Array = [
		{"id": 1, "name": "Alpha XV", "points": 5, "played": 1, "pf": 30, "pa": 10, "won": 1, "rank": 1, "form": []},
		{"id": 3, "name": "Gamma XV", "points": 0, "played": 0, "pf": 0, "pa": 0, "won": 0, "rank": 2, "form": []},
		{"id": 4, "name": "Delta XV", "points": 0, "played": 0, "pf": 0, "pa": 0, "won": 0, "rank": 3, "form": []},
		{"id": 2, "name": "Beta XV", "points": 0, "played": 1, "pf": 10, "pa": 30, "won": 0, "rank": 4, "form": []}]
	m["leagues"] = [{"id": "t1", "name": "Ligue d'essai", "rows": lignes}]
	m["meta"]["calendarToday"] = "2026-10-02"
	return m

func controles_journee_partielle() -> void:
	var D := load("res://ui/immersive08/revue_de_presse_donnees.gd")
	var m := modele_partiel()
	var ctx: Dictionary = D._contexte(m)
	check(bool(D._recalcul_fiable(ctx)), "Journée partielle : le recalcul (tous les clubs de la ligue, même ceux qui n'ont pas joué) retrouve le classement affiché")
	var tableau: Dictionary = D._classement_au(ctx, "2026-10-02")
	check(tableau.size() == 4 and int(tableau.get("3", {}).get("played", -1)) == 0, "Journée partielle : les quatre clubs sont dans le classement à la date, Gamma à 0 match (%s)" % str(tableau))
	# Aucune place pour un club dont le rang dépend de ceux qui n'ont pas joué (Gamma peut rejoindre Alpha à 5 points, devancer Beta).
	check(int(tableau.get("1", {}).get("rang", -1)) == 0 and int(tableau.get("2", {}).get("rang", -1)) == 0, "Journée partielle : aucune place pour Alpha ni pour Beta (%s)" % str(tableau))
	check(int(tableau.get("1", {}).get("points", -1)) == 5 and int(tableau.get("1", {}).get("played", -1)) == 1, "Journée partielle : les points d'Alpha restent exacts (5 points, 1 match)")
	var archives: Array = D.archives(m)
	var t := texte_article(article_de(archives, "t1:1"))
	check(t.contains("5 points en 1 match") and not t.contains(" place") and not t.contains("position") and not t.contains("1re") and not t.contains("2e") and not t.contains("3e") and not t.contains("4e"), "Journée partielle : l'article cite les points sans place : " + t.substr(0, 400))
	# Journée complète (les deux matchs joués le même jour) : la place est écrite, comme avant.
	var complet: Dictionary = D._classement_au(D._contexte(modele_synthetique()), "2026-10-02")
	check(int(complet.get("1", {}).get("rang", 0)) == 1, "Journée complète : Alpha 1er (%s)" % str(complet))

## Faits écrits (6e contrôle indépendant du 30/11/2026) : aucun point deviné quand le barème de bonus n'est pas connu, « prochain rendez-vous »
## strictement après le jour du numéro, titre « mêlée » seulement si la conquête est réellement dominée, vraie série de défaites,
## pénalités « concédées ».
func stats_conquete(scrums: int, gagnees: int, penalites_melee: int) -> Dictionary:
	var s := stats_syn(50)
	s["scrums"] = scrums
	s["scrumsWon"] = gagnees
	s["penaltyFamilies"] = {"melee": penalites_melee}
	return s

func textes_du_modele(D: Variant, m: Dictionary) -> Array:
	var out: Array = []
	for a: Dictionary in D.numero(m).ordre: out.append(texte_article(a))
	for s: Dictionary in D.archives(m):
		for a: Dictionary in s.articles: out.append(texte_article(a))
	return out

func controles_faits_ecrits() -> void:
	var D := load("res://ui/immersive08/revue_de_presse_donnees.gd")
	var re_pts := RegEx.new()
	re_pts.compile("[0-9]+ points? (en|après) [0-9]+ matchs?")
	# 1. Première journée, classement affiché encore vide : le barème de bonus est inconnu. Alpha perd 31-33 avec 5 essais contre 5 : 1 point
	# (défensif) ou 2 (offensif en plus) selon le barème : aucun nombre de points n'est écrit, ni pour le match du soir ni dans les archives.
	var premier := modele_synthetique()
	var r0: Array = ["t1:1", "2026-10-02", 0, 1, 2, 31, 33, 5, 5, [[3, 0, "j", 1], [13, 0, "j", 1], [25, 0, "j", 1], [34, 0, "j", 1], [67, 0, "j", 1], [10, 1, "j", 2], [20, 1, "j", 2], [30, 1, "j", 2], [50, 1, "j", 2], [70, 1, "j", 2]], [50, 50]]
	premier["history"] = []
	premier["decisions"] = {"report": rapport_syn(r0, 42)}
	premier["calendar"] = [entree_calendrier("t1:1", "2026-10-02", 0, 1, 2, [31, 33], true)]
	premier["meta"]["calendarToday"] = "2026-10-02"
	var lignes0: Array = []
	for l: Array in LIGNES_SYN: lignes0.append({"id": l[0], "name": NOMS_SYN[l[0]], "points": 0, "played": 0, "pf": 0, "pa": 0, "won": 0, "rank": l[6], "form": []})
	premier["leagues"] = [{"id": "t1", "name": "Ligue d'essai", "rows": lignes0}]
	var textes0 := textes_du_modele(D, premier)
	check(not textes0.is_empty() and str(D.numero(premier).une.get("resultat", {}).get("fixtureId", "")) == "t1:1", "1re journée : la une est le match du soir")
	for t: Variant in textes0:
		check(re_pts.search(str(t)) == null, "1re journée sans classement de référence : aucun nombre de points écrit : " + str(t).substr(0, 300))
	# Classement de référence qui tranche le barème : les points restent écrits.
	var tranche := modele_soir(true)
	check(bool(D._recalcul_fiable(D._contexte(tranche))), "Classement de référence fiable : le barème est connu")
	check(textes_du_modele(D, tranche).any(func(t): return re_pts.search(str(t)) != null), "Barème connu : les points sont écrits")

	# 2. « Prochain rendez-vous » : strictement après le jour du numéro (7 novembre) ; un club dont le match du 6 n'est pas encore publié n'en annonce pas.
	var suivant := modele_synthetique()
	var gamma := {"id": 3, "name": "Gamma XV"}
	var beta := {"id": 2, "name": "Beta XV"}
	suivant["clubNext"] = {"2": {"opponent": gamma, "home": false, "neutral": false, "date": "2026-11-14", "week": 6}, "3": {"opponent": beta, "home": true, "neutral": false, "date": "2026-11-07", "week": 6}, "4": {"opponent": beta, "home": true, "neutral": false, "date": "2026-11-06", "week": 5}}
	var ctx_s: Dictionary = D._contexte(suivant)
	check(str(D._suite(ctx_s, 2, "2026-11-06").get("date", "")) == "2026-11-14", "Rendez-vous : le 14 novembre (après le numéro du 7) est annoncé pour Beta")
	check(D._suite(ctx_s, 3, "2026-11-06").is_empty() and D._suite(ctx_s, 3).is_empty(), "Rendez-vous : une affiche du jour même (7 novembre) n'est pas « prochaine » pour un autre club")
	check(D._suite(ctx_s, 4, "2026-11-06").is_empty() and D._suite(ctx_s, 4).is_empty(), "Rendez-vous : une affiche déjà passée (6 novembre, résultat pas encore publié) n'est jamais annoncée")
	for t: Variant in textes_du_modele(D, suivant):
		var texte := str(t)
		check(not texte.contains("Prochain rendez-vous") or (not texte.contains("6 novembre 2026") and not texte.contains("7 novembre 2026")), "Aucun rendez-vous daté avant le numéro : " + texte.substr(0, 300))

	# 3. Titre « mêlée » : seulement si le vainqueur domine la conquête (taux de mêlées gagnées supérieur à celui de l'adversaire).
	for dominee: bool in [false, true]:
		var melee := modele_synthetique()
		var h: Dictionary = melee.history[3]  # t1:4 : Beta bat Delta 15-11 (Alpha n'y joue pas : le seul angle de la rencontre est la mêlée)
		h["stats"] = [stats_conquete(7, 7, 0), stats_conquete(7, 3, 3)] if dominee else [stats_conquete(6, 3, 0), stats_conquete(7, 5, 3)]
		var a_melee := article_de(D.archives(melee), "t1:4")
		check(not a_melee.is_empty(), "Mêlée (%s) : la rencontre a son article" % ("dominée" if dominee else "non dominée"))
		if dominee:
			check(str(a_melee.get("theme", "")) == "melee", "Mêlée dominée (7/7 contre 3/7) : l'angle mêlée est gardé (%s)" % str(a_melee.get("theme", "")))
		else:
			var tm := texte_article(a_melee)
			check(str(a_melee.get("theme", "")) != "melee" and not str(a_melee.get("titre", "")).to_lower().contains("mêlée") and not str(a_melee.get("titre", "")).contains("devant"), "Mêlée perdue (3/6 contre 5/7) : aucun titre de mêlée (%s, %s)" % [str(a_melee.get("theme", "")), str(a_melee.get("titre", ""))])
			check(tm.contains("mêlée"), "Mêlée perdue : les chiffres de conquête restent dans le corps : " + tm.substr(0, 500))

	# 4. Série de défaites : la vraie série (le moteur ne garde que cinq lettres de forme), un nul la casse.
	var ctx_serie: Dictionary = D._contexte(modele_synthetique())
	var lot: Array = []
	for k in 8: lot.append({"pair": [4, 1], "score": [10, 30 + k], "date": "2026-10-%02d" % (10 + k), "fixtureId": "s:%d" % k, "week": k})
	ctx_serie["resultats"] = lot
	var art_serie := {"theme": "entrainement", "ligue": "t1", "clubs": [4], "resultat": {}, "pastilles": [["5 défaites", "warning"]], "cle": "serie:t1:4:5"}
	var redige: Array = D.rediger(art_serie, ctx_serie)
	var ts := (str(redige[0]) + " " + str(redige[1])).replace(char(160), " ")
	check(ts.contains("8 défaites") or ts.contains("8 revers"), "Série de 8 défaites écrite 8, pas 5 : " + ts)
	check(not ts.contains("5 défaites") and not ts.contains("5 revers"), "Série plafonnée à 5 : plus jamais : " + ts)
	var lot2: Array = lot.duplicate()
	lot2.insert(0, {"pair": [4, 1], "score": [30, 10], "date": "2026-10-01", "fixtureId": "s:v", "week": 0})
	ctx_serie["resultats"] = lot2
	var redige2: Array = D.rediger(art_serie, ctx_serie)
	check((str(redige2[0]) + " " + str(redige2[1])).replace(char(160), " ").contains("8 "), "Une victoire avant la série ne la rallonge pas : " + str(redige2[0]))
	var lot3: Array = []
	for k in 3: lot3.append({"pair": [4, 1], "score": [10, 30], "date": "2026-10-%02d" % (10 + k), "fixtureId": "n:%d" % k, "week": k})
	lot3.append({"pair": [4, 1], "score": [20, 20], "date": "2026-10-20", "fixtureId": "n:nul", "week": 5})
	for k in 2: lot3.append({"pair": [1, 4], "score": [30, 10], "date": "2026-10-%02d" % (22 + k), "fixtureId": "m:%d" % k, "week": 6 + k})
	ctx_serie["resultats"] = lot3
	var art_serie3 := {"theme": "entrainement", "ligue": "t1", "clubs": [4], "resultat": {}, "pastilles": [["5 défaites", "warning"]], "cle": "serie:t1:4:5"}
	var redige3: Array = D.rediger(art_serie3, ctx_serie)
	var t3 := (str(redige3[0]) + " " + str(redige3[1])).replace(char(160), " ")
	check(t3.contains("2 défaites") or t3.contains("2 revers"), "Deux défaites après un nul : série de 2, pas de 5 (%s)" % t3)

	# 5. Discipline : « contre » le club, jamais « N pénalités pour <club> ».
	var re_ambigu := RegEx.new()
	re_ambigu.compile("Discipline : [0-9]+ pénalités? pour")
	for t: Variant in textes_du_modele(D, modele_synthetique()):
		check(re_ambigu.search(str(t)) == null, "Pénalités : jamais « pour <club> » : " + str(t).substr(0, 300))
		check(not str(t).contains("Discipline :"), "Pénalités : plus de phrase « Discipline : N pour <club> »")
		check(not str(t).contains("sifflé") or str(t).contains("contre"), "Pénalités : « sifflées contre » le club")

## Sujets suivis d'un journaliste : tous ceux de la banque de presse ont un libellé accentué dans la table de la fiche.
func controles_specialites() -> void:
	var R := load("res://ui/immersive08/revue_de_presse.gd")
	var chemin := ProjectSettings.globalize_path("res://").path_join("../../dist/press-question-bank.js").simplify_path()
	check(FileAccess.file_exists(chemin), "Banque de presse lisible pour le contrôle des sujets suivis (%s)" % chemin)
	var source := FileAccess.get_file_as_string(chemin)
	var re_liste := RegEx.new()
	re_liste.compile('"specialties":\\[([^\\]]*)\\]')
	var re_mot := RegEx.new()
	re_mot.compile('"([a-z_]+)"')
	var sujets := {}
	for m in re_liste.search_all(source):
		for mot in re_mot.search_all(m.get_string(1)): sujets[mot.get_string(1)] = true
	check(sujets.size() >= 20, "Les sujets suivis de la banque de presse sont lus (%d)" % sujets.size())
	for sujet: String in sujets.keys():
		var libelle := str(R.SPECIALITES.get(sujet, ""))
		check(libelle != "" and libelle.substr(0, 1) == libelle.substr(0, 1).to_upper(), "Sujet suivi « %s » : libellé en toutes lettres dans la table (%s)" % [sujet, libelle])
	check(R.SPECIALITES.get("defaite") == "Défaite" and R.SPECIALITES.get("phase_finale") == "Phase finale" and R.SPECIALITES.get("classement") == "Classement" and R.SPECIALITES.get("victoire") == "Victoire" and R.SPECIALITES.get("conquete") == "Conquête", "Sujets accentués et en minuscules de phrase : Défaite, Phase finale, Conquête")

## Accords du singulier et du pluriel (0 et 1) : « 1 point sépare », « 1 victoire et 4 défaites », « 1 essai ».
func controles_accords() -> void:
	var D := load("res://ui/immersive08/revue_de_presse_donnees.gd")
	var gabarits: Array = []
	for famille: Variant in [D.TITRES_SIT, D.CHAPO_SIT]:
		for cle: Variant in (famille as Dictionary).keys(): gabarits.append_array((famille as Dictionary)[cle])
	for t: Variant in D.TITRES_ANGLE["essai"]: gabarits.append(t)
	for t: Variant in gabarits:
		var un := str(t).replace("{pe}", "1 point").replace("{essn}", "1 essai")
		check(not un.contains("séparent") and not un.contains("ont manqué") and not un.contains("1 points") and not un.contains("1 essais") and not str(t).contains("{ess} essais"), "Accord à 1 point et 1 essai : " + un)
	# Écart d'un point : le verbe s'accorde (ou n'existe pas).
	var v := {"A": "Alpha XV", "B": "Beta XV", "sf": 21, "sa": 20, "pe": D._points(1), "lieu": "à domicile", "deA": "d'Alpha XV", "essn": D._essais_chiffre(1)}
	for sit: String in ["serre_v", "serre_d"]:
		for t: Variant in D.CHAPO_SIT[sit]:
			var phrase := str(D._remplir(str(t), v))
			check(not phrase.contains("séparent") and not phrase.contains("ont manqué"), "Un point d'écart : verbe accordé (%s)" % phrase)
	# Bilan des derniers matchs d'un adversaire (« affiche 1 victoire et 4 défaites ») : plus de « en compte ».
	var m := modele_synthetique()
	for ligne: Dictionary in m.leagues[0].rows:
		if int(ligne.id) == 2: ligne["form"] = ["V", "D", "D", "D", "D"]
		if int(ligne.id) == 1: ligne["form"] = ["V", "V", "V", "V", "V"]
	var c2: Dictionary = D._contexte(m)
	var stade: Array = D.rediger({"theme": "stade", "ligue": "t1", "clubs": [1, 2], "date": "2026-11-13", "resultat": {}}, c2)
	var t_stade := " ".join(PackedStringArray(stade[2])).replace(char(160), " ")
	check(t_stade.contains("Beta XV affiche 1 victoire et 4 défaites sur ses derniers matchs") and not t_stade.contains(" en compte "), "Bilan d'un adversaire : « affiche 1 victoire et 4 défaites » : " + t_stade)
	check(D._forme_de(["D", "D", "D"]) == "3 défaites" and D._forme_de(["N"]) == "1 nul" and D._forme_de(["V", "N", "D"]) == "1 victoire, 1 nul et 1 défaite", "Bilans : accord à 0 et à 1 (« 3 défaites », « 1 nul »)")
	check(D._points(0) == "0 point" and D._points(1) == "1 point" and D._points(2) == "2 points" and D._essais_chiffre(0) == "aucun essai" and D._essais_chiffre(1) == "1 essai" and D._penalites(1) == "1 pénalité" and D._cartons(1) == "un carton jaune", "Points, essais, pénalités et cartons : accord à 0 et à 1")

## Historique AVEC archives (six semaines du modèle synthétique) posé dans la vraie page Compétitions, à la taille courante :
## aucun texte coupé (lignes masquées) ni sorti de la feuille, et la page tient dans l'espace de travail (aucun défilement).
func controle_historique_avec_archives(taille: String) -> void:
	var Revue := load("res://ui/immersive08/revue_de_presse.gd")
	var D := load("res://ui/immersive08/revue_de_presse_donnees.gd")
	var p := page()
	check(p != null, taille + " : page Compétitions présente")
	if p == null: return
	for ancien: Node in p.find_children("RevueArchives", "", true, false):
		ancien.get_parent().remove_child(ancien)
		ancien.free()
	var numero: Dictionary = D.numero(app.model)
	var archives: Array = D.archives(modele_synthetique())
	for semaine in archives.size():
		var etat := {"vue": "historique", "page": semaine, "filtre": "", "recherche": "", "type": ""}
		var ctx := {"page": p, "app": app, "numero": numero, "archives": archives, "etat": etat, "gens": numero.signatures}
		var bas: float = Revue._historique(p, ctx)
		var feuille := p.find_child("RevueArchives", true, false) as Control
		check(feuille != null and not feuille.find_children("RevueArchive_*", "Button", true, false).is_empty(), "%s, semaine %d : articles affichés" % [taille, semaine])
		if feuille == null: continue
		var coupes: Array[String] = []
		for l: Label in feuille.find_children("*", "Label", true, false):
			if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
			if l.max_lines_visible > 0 and l.get_line_count() > l.max_lines_visible: coupes.append(l.text.left(40))
			elif l.position.y + l.size.y > feuille.size.y + 2.0: coupes.append("hors feuille : " + l.text.left(40))
		check(coupes.is_empty(), "%s, semaine %d : aucun texte coupé %s" % [taille, semaine, str(coupes)])
		var defile: Node = p.get_parent()
		while defile != null and not defile is ScrollContainer: defile = defile.get_parent()
		var haut_page := maxf(1240.0, bas + 10.0) * C.density
		check(defile == null or haut_page <= (defile as ScrollContainer).size.y + 1.0, "%s, semaine %d : la page tient sans défiler (%.0f px pour %.0f)" % [taille, semaine, haut_page, (defile as ScrollContainer).size.y if defile != null else 0.0])
		feuille.get_parent().remove_child(feuille)
		feuille.free()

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
	controles_soir_de_match()
	controles_journee_partielle()
	controles_specialites()
	controles_accords()
	controles_faits_ecrits()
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
	# Historique en journal (choix 46) : bande des semaines, numéro en kiosque, colonne « En kiosque » en 1080p ; son bouton rend le Journal.
	# Carrière neuve sans rencontre archivée : la bande n'a que le numéro en kiosque.
	check(page().find_child("RevueSemaineKiosque", true, false) != null and (archives.is_empty() or not page().find_children("RevueSemaine_*", "Button", true, false).is_empty()), "Historique : bande des semaines et numéro en kiosque")
	check(page().find_child("RevueRecherche", true, false) != null and page().find_child("RevueArchives", true, false).is_ancestor_of(page().find_child("RevueRecherche", true, false)), "Historique : la recherche est dans l'en-tête de la feuille")
	var bouton_journal := page().find_child("RevueKiosqueJournal", true, false) as Button
	check(bouton_journal != null, "Historique 1080p : colonne « En kiosque » et bouton du Journal")
	if bouton_journal != null:
		await click(bouton_journal)
		check(page().find_child("RevuePapier", true, false) != null, "Le bouton du kiosque ouvre le Journal")
		await click(page().find_child("RevueVueHistorique", true, false))
	# Historique avec archives aux trois tailles : textes entiers, aucun défilement (vérificateur du 08/12, PR 1673).
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		root.size = taille
		await settle(6)
		app._navigate("Presse")
		await wait_idle()
		await settle(10)
		controle_historique_avec_archives("%dx%d" % [taille.x, taille.y])
	root.size = Vector2i(1920, 1080)
	app._navigate("Presse")
	await wait_idle()
	await settle(10)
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
