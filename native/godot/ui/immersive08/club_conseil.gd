extends "res://ui/immersive08/club_socle.gd"
## Écran Club, vue d'ensemble : cadres communs, fiche du club, le conseil et les objectifs de la saison.
const SemaineDate = preload("res://ui/semaine_date.gd")
const LF = preload("res://ui/libelles_finance.gd")
const Defi = preload("res://ui/immersive08/office_defi.gd")

static func _cadre(parent: Control, zone: Rect2, id: String) -> Panel:
	var cadre := D.rect(parent, zone, Charte.PANNEAU, 24)
	cadre.name = id
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	return cadre

## Panneau titré avec son pictogramme coloré.
static func _carte(parent: Control, zone: Rect2, titre: String, id: String, icone: String, teinte: Color) -> Panel:
	var carte := _panneau(parent, zone, titre, id)
	(carte.get_node("CardTitle") as Control).position.x += 40.0 * C.density
	U.icon(carte, icone, Vector2(24, 17), teinte, 28)
	return carte

## Contenu d'une ligne « pictogramme · libellé · valeur · lien ».
static func _remplir_rangee(hote: Control, haut: float, largeur: float, icone: String, teinte: Color, libelle: String, valeur: String, couleur: Color, lien: String) -> void:
	U.icon(hote, icone, Vector2(6, haut + 12), teinte, 26)
	# Le lien garde la place de « Stade → » à toutes les tailles ; le libellé prend ce que la valeur laisse.
	var place_lien := Kit.largeur("Stade →", 18) + 6.0
	var fin := largeur - 8.0 - place_lien - 6.0
	var large := C.font(700).get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(26))).x / C.density + 8.0
	# Libellé trop long pour sa place (12 px réels en 1280 × 720) : la valeur avance jusqu'à la flèche, seule sur sa ligne.
	if Kit.largeur(libelle, 19) > fin - large - 52.0: fin = largeur - 8.0 - Kit.largeur(lien, 18) - 14.0
	Kit.texte(hote, 44, haut + 32, libelle, Charte.IVOIRE, fin - large - 52.0, 19)
	var chiffre := D.text(hote, fin, haut + 34, valeur, 26, couleur, 700, large, HORIZONTAL_ALIGNMENT_RIGHT)
	chiffre.name = "Valeur"
	Kit.texte(hote, largeur - 8, haut + 32, lien, Charte.IVOIRE_2, place_lien, 18, HORIZONTAL_ALIGNMENT_RIGHT)

## Pastille cliquable à la largeur exacte de son texte, centrée sur `milieu` ; en petite fenêtre la cible grandit sans
## que le fond dessiné change. Rend sa largeur (unités).
static func _puce_lien(parent: Control, x: float, milieu: float, texte: String, couleur: Color, id: String, action: Callable, droite: bool = false) -> float:
	var police := Kit.texte_gras()
	var large := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(16))).x / C.density + 24.0
	var haut := C.reach(34.0)
	var puce := Button.new()
	puce.name = id
	puce.text = texte
	puce.set_meta("immersive_style_applied", true)
	puce.focus_mode = Control.FOCUS_ALL
	puce.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	puce.add_theme_font_override("font", police)
	puce.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(16)))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: puce.add_theme_color_override(etat, couleur)
	for etat in ["normal", "hover", "pressed", "focus"]:
		var style := C.box(Color(couleur, .26 if etat == "hover" else .15), Charte.IVOIRE if etat == "focus" else Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
		if etat == "focus": style.set_border_width_all(2)
		Charte.sans_ombre(style)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		style.expand_margin_top = -(haut - 32.0) * C.density / 2.0
		style.expand_margin_bottom = style.expand_margin_top
		puce.add_theme_stylebox_override(etat, style)
	puce.pressed.connect(action)
	parent.add_child(puce)
	D.place(puce, Rect2(x - large if droite else x, milieu - haut / 2.0, large, haut))
	return large

## Ligne entière cliquable.
static func _rangee(parent: Control, zone: Rect2, id: String, nom: String, action: Callable, liste: bool = true) -> Button:
	var rangee := Button.new()
	rangee.name = id
	Kit.styler_ligne(rangee, Color.TRANSPARENT, false, Charte.PANNEAU_3, liste)
	rangee.accessibility_name = nom
	rangee.pressed.connect(action)
	parent.add_child(rangee)
	D.place(rangee, zone)
	return rangee

## Fiche du club : écusson, nom, championnat, rang, puis les chiffres, chacun menant à son écran.
static func _fiche(carte: Panel, app: Control, finance: Dictionary, fans: Dictionary) -> void:
	var largeur := carte.size.x / C.density
	var identite := G.identity(app.model.club)
	var ecusson := G.crest(app.model.club, C.px(88))
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(ecusson)
	D.place(ecusson, Rect2(24, 24, 88, 96))
	var nom := D.text(carte, 130, 62, G.club_name(app.model.club).to_upper(), 36, Charte.IVOIRE, 800, largeur - 146)
	nom.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	nom.name = "ClubHeroName"
	D.fit_title(nom, largeur - 146, 62, 2)
	Kit.texte(carte, 130, 92, P.league_name(app.model), Charte.IVOIRE_2, largeur - 146, 18).name = "ClubDivision"
	var x := 130.0
	var rang := P.rank_ordinal(app.model.club)
	if rang != "—":
		x += _puce_lien(carte, x, 120, rang, Pastilles.BLEU, "ClubRankBadge", func(): app._navigate("Classements")) + 8.0
	var histoire: Variant = identite.get("history")
	if histoire is Dictionary and histoire.has("founded"):
		Pastilles.poser(carte, Pastilles.pastille("Fondé en %d" % int(histoire.founded), Charte.IVOIRE_2, "", "", 17, "ClubFounded"), x, 104)
	var lignes: Array = []
	var stade := str(identite.get("stadium", "")).strip_edges()
	var vers_stade := func(): _tab(app, "territory", "ClubTab_overview")
	var vers_public := func(): _open_strategy(app, 2)
	lignes.append(["ClubStadium", "home", Pastilles.TURQUOISE, stade if not stade.is_empty() else "Le stade", _milliers(fans.capacity) if fans.has("capacity") else "—", Charte.IVOIRE, "Stade →", vers_stade])
	if fans.has("expectedAttendance"): lignes.append(["ClubStadium_expectedAttendance", "people", Pastilles.BLEU, "Affluence moyenne", _milliers(fans.expectedAttendance), Pastilles.BLEU, "→", vers_public])
	if fans.has("subscribers"): lignes.append(["ClubStadium_subscribers", "star", Pastilles.VIOLET, "Abonnés", _milliers(fans.subscribers), Pastilles.VIOLET, "→", vers_public])
	var haut := 146.0
	for ligne: Array in lignes:
		D.line(carte, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
		var rangee := _rangee(carte, Rect2(16, haut + 1, largeur - 32, 50), str(ligne[0]), "%s · %s" % [ligne[3], ligne[4]], ligne[7])
		_remplir_rangee(rangee, 0, largeur - 36, str(ligne[1]), ligne[2], str(ligne[3]), str(ligne[4]), ligne[5], str(ligne[6]))
		haut += 51.0
	_footer(carte, app, finance, {}, haut)

## Trésorerie et salaires : deux liens vers Finances (valeurs du moteur ; texte simple si la navigation est indisponible).
static func _footer(card: Panel, app: Control, finance: Dictionary, _board: Dictionary, depart: float = 0.0) -> void:
	var cash: Variant = finance.get("cash", app.model.get("club", {}).get("cash"))
	var largeur := card.size.x / C.density
	var lignes := [
		["ClubCashLink", "cash", "money", LF.libelle("tresorerie"), U.amount(cash), Charte.D if cash != null and float(cash) < 0.0 else Pastilles.VERT],
		["ClubWagesLink", "wages", "people", LF.intitule_hebdo(LF.masse_id(P.payroll(app.model))), G.euros(P.payroll(app.model).charge_weekly), Pastilles.ORANGE]]
	for i in lignes.size():
		var ligne: Array = lignes[i]
		var haut := depart + i * 51.0
		D.line(card, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
		var lien := _reading_area(app, card, Rect2(16, haut + 1, largeur - 32, 50), {"kind": "finance", "id": ligne[1]}, str(ligne[0]), str(ligne[3]))
		var hote: Control = card if lien == null else lien
		_remplir_rangee(hote, haut if lien == null else 0.0, largeur - 36, str(ligne[2]), ligne[5], str(ligne[3]), str(ligne[4]), ligne[5], "→")
		# Mini-courbe de la trésorerie au survol (choix de Léo, 21/11/2026).
		if lien != null and ligne[1] == "cash": preload("res://ui/mini_courbe_survol.gd").lier(app, lien, "cash", LF.libelle("tresorerie"))

## Le conseil : note en lettre, courbe de la confiance, demande à la direction et domaines du bilan.
static func _conseil(panneau: Panel, app: Control, strategie: Dictionary, finance: Dictionary) -> void:
	var historique: Array = finance.get("boardHistory", [])
	var dernier: Dictionary = historique[0] if not historique.is_empty() else {}
	var largeur := panneau.size.x / C.density
	if dernier.is_empty():
		_puce_lien(panneau, largeur - 24, 31, "1er bilan à venir", Pastilles.BLEU, "ClubLastReview", func(): _open_strategy(app, 1), true)
	elif str(dernier.get("fixtureId", "")).is_empty():
		Kit.texte(panneau, largeur - 24, 40, "dernier bilan · %s" % ConseilLettre.periode_bilan(dernier, false, int(app.model.meta.get("season", 0))), Charte.IVOIRE_2, 400, 18, HORIZONTAL_ALIGNMENT_RIGHT).name = "ClubLastReview"
	else:
		Kit.texte(panneau, largeur - 24, 40, "dernier bilan après %s" % ConseilLettre.periode_bilan(dernier, false, int(app.model.meta.get("season", 0))), Charte.IVOIRE_2, 400, 18, HORIZONTAL_ALIGNMENT_RIGHT).name = "ClubLastReview"
	# Note du conseil en lettre (revue FM27, idée n° 8, option B « carnet de notes » choisie par Léo le 22/11/2026).
	ConseilLettre.conseil(panneau, app, strategie, largeur, _lier_bilan.bind(app))
	if strategie.get("available", false):
		Kit.bouton_ivoire(panneau, Rect2(largeur - 24 - 330, 66, 330, 46), "Présenter une demande", func(): _open_strategy(app, 1), "ClubCouncilRequest")
	_lien(panneau, Rect2(largeur - 24 - 220, 122, 220, 36), "La direction →", func(): _tab(app, "direction"), "ClubCouncilDirection", 18).alignment = HORIZONTAL_ALIGNMENT_RIGHT

## Objectifs de la saison : l'objectif du club, le classement, les promesses publiques, les jalons du conseil et leur
## frise ; chaque ligne ouvre le suivi des objectifs.
static func _objectifs(panneau: Panel, app: Control, finance: Dictionary, board: Dictionary) -> void:
	var largeur := panneau.size.x / C.density
	var suivi := func(): _open_strategy(app, 1)
	_lien(panneau, Rect2(largeur - 24 - 240, 12, 240, 36), "Projet sportif →", suivi, "ClubSportProject", 18).alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var place: int = load("res://ui/objectif_club.gd").rang(app.model)
	var but: String = load("res://ui/objectif_club.gd").mot(place) if place > 0 else str(board.get("rankLabel", app.model.club.get("goal", "Projet sportif")))
	var titre := _texte_lignes(panneau, 24, 60, largeur - 48, but, 28, Charte.TITRE_GRAS_ITALIQUE, Charte.IVOIRE, 2)
	titre.name = "ClubGoal"
	titre.tooltip_text = but
	var metriques: Dictionary = board.get("metrics", {})
	var rang: Variant = metriques.get("rank", app.model.club.get("rank"))
	var jouees := int(app.model.club.get("played", 0))
	var classement := "Pas encore de classement"
	if P.standings_open(app.model.club) and rang != null:
		var place := "%s%s" % [G.n(rang), "er" if int(rang) == 1 else "e"]
		classement = "%s après %s" % [place, P.plural(jouees, "journée", "journées")] if jouees > 0 else place
	var etat := _rangee(panneau, Rect2(16, 138, largeur - 32, 40), "ClubObjectiveRow0", classement, suivi, false)
	var puce := Pastilles.pastille("En cours", Pastilles.BLEU, "", "", 16)
	puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var apres := Pastilles.poser(etat, puce, 6, 6)
	Kit.texte(etat, 20 + apres, 27, classement, Charte.IVOIRE, largeur - 80 - apres, 19)
	# Cap du président sur trois saisons (cap-president.cjs), à droite de la place du jour.
	var cap: Dictionary = app.model.get("clubLife", {}).get("capPresident") if app.model.get("clubLife", {}).get("capPresident") is Dictionary else {}
	if not cap.is_empty(): Kit.texte(etat, largeur - 42, 27, "Cap %d · %s" % [int(cap.get("annee", 0)), str(cap.get("court", ""))], Pastilles.TURQUOISE, 520, 19, HORIZONTAL_ALIGNMENT_RIGHT).name = "ClubCap"
	var lignes: Array = []
	# Défi du conseil (détail, toutes variantes) : première ligne, avant promesses et jalons.
	var defi: Dictionary = Defi.defi(app.model)
	if not defi.is_empty():
		var avance: Dictionary = defi.get("progres", {}) if defi.get("progres") is Dictionary else {}
		var sur := float(avance.get("sur", 0))
		var etat_defi := str(defi.get("etat", "en-cours"))
		lignes.append({"texte": "Défi · %s" % str(defi.get("titre", "")), "detail": "Avant le %s · %s" % [SemaineDate.debut(app.model, int(defi.get("echeance", 0))), str(avance.get("texte", ""))], "part": clampf(float(avance.get("fait", 0)) / sur, 0.0, 1.0) if sur > 0.0 else -1.0, "statut": Defi.mot_etat(etat_defi), "couleur": Pastilles.VERT if etat_defi == "tenu" else (Pastilles.ROUGE if etat_defi == "manque" else Charte.IVOIRE_2)})
	var promesses: Variant = app.model.get("clubLife", {}).get("pressPromises", {})
	var actives: Array = promesses.get("active", []) if promesses is Dictionary else []
	for i in mini(2, actives.size()):
		var promesse: Dictionary = actives[i]
		var avancement: Dictionary = promesse.get("progress", {})
		var suit: Variant = avancement.get("onTrack")
		lignes.append({"texte": str(promesse.get("short", "Promesse publique")), "detail": str(avancement.get("short", "")), "part": -1.0, "statut": "À suivre" if suit == null else ("En bonne voie" if suit else "En retard"), "couleur": Charte.IVOIRE_2 if suit == null else (Pastilles.VERT if suit else Pastilles.ORANGE), "promesse": i + 1, "bulle": "Promesse publique : " + str(promesse.get("label", "")) + "\n" + str(avancement.get("label", ""))})
	var objectifs: Array = board.get("objectives", [])
	for objectif: Dictionary in objectifs:
		if lignes.size() >= 4: break
		var genre := str(objectif.get("type", ""))
		var statut := str(objectif.get("status", "pending"))
		var cible: Variant = objectif.get("target")
		var chiffre := G.n(cible)
		if cible != null:
			match genre:
				"cash": chiffre = G.euros(cible)
				"rank": chiffre = "%s%s" % [G.n(cible), "er" if int(cible) == 1 else "e"]
				"wins": chiffre = P.plural(int(cible), "victoire", "victoires")
				"points": chiffre = G.n(cible) + " pts"
		# Avancement lu dans les mesures du moteur ; une place au classement n'a pas de jauge.
		var part := -1.0
		if genre != "rank" and metriques.get(genre) != null and cible != null and float(cible) > 0.0: part = clampf(float(metriques[genre]) / float(cible), 0.0, 1.0)
		lignes.append({"texte": "Jalon · %s" % str(GOALS.get(genre, "conseil")).to_lower(), "detail": "%s · %s" % [chiffre, SemaineDate.echeance(app.model, int(objectif.deadline)) if objectif.has("deadline") else "—"], "part": part, "statut": GOAL_STATUS.get(statut, statut), "couleur": Pastilles.VERT if statut == "met" else (Pastilles.ROUGE if statut == "missed" else Charte.IVOIRE_2)})
	for i in lignes.size():
		var ligne: Dictionary = lignes[i]
		var haut := 184.0 + i * 64.0
		D.line(panneau, Vector2(24, haut - 2), Vector2(largeur - 24, haut - 2), Charte.FILET)
		var rangee := _rangee(panneau, Rect2(16, haut, largeur - 32, 60), "ClubObjectiveRow%d" % (i + 1), str(ligne.texte), suivi, lignes.size() >= 4)
		# La jauge recule quand l'intitulé est long (le plancher de 12 px l'agrandit en 1280 × 720 : titre du défi coupé).
		var voulu := Kit.texte_gras().get_string_size(str(ligne.texte), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(19))).x / C.density
		var jauge := clampf(voulu + 30.0, 440.0, 600.0)
		var texte := Kit.texte(rangee, 6, 29, str(ligne.texte), Charte.IVOIRE, jauge - 30.0, 19)
		texte.add_theme_font_override("font", Kit.texte_gras())
		if ligne.has("promesse"):
			texte.name = "ClubPromise%d" % int(ligne.promesse)
			texte.tooltip_text = str(ligne.get("bulle", ""))
		# Sous la jauge et le statut : le détail prend leur largeur aussi.
		Kit.texte(rangee, 6, 53, str(ligne.detail), Charte.IVOIRE_2, 724, 17)
		if float(ligne.part) >= 0.0:
			D.rect(rangee, Rect2(jauge, 26, 730.0 - jauge, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
			if float(ligne.part) > 0.0: D.rect(rangee, Rect2(jauge, 26, (730.0 - jauge) * float(ligne.part), 10), Pastilles.BLEU if ligne.couleur == Charte.IVOIRE_2 else ligne.couleur, Charte.RAYON_PILULE)
		var statut_texte := Kit.texte(rangee, largeur - 42, 37, str(ligne.statut), ligne.couleur, 160, 18, HORIZONTAL_ALIGNMENT_RIGHT)
		statut_texte.add_theme_font_override("font", Kit.texte_gras())
	# Sa phrase de l'année, quand la place reste libre sous les lignes.
	if not cap.is_empty() and lignes.size() <= 2:
		var y_mot := 184.0 + lignes.size() * 64.0 + 14.0
		var qui: Variant = cap.get("auteur")
		var mot := "« %s »" % str(cap.get("phrase", ""))
		_texte_lignes(panneau, 24, y_mot, largeur - 48, mot, 21, Charte.TITRE_GRAS_ITALIQUE, Charte.IVOIRE_2, 2).name = "ClubCapPhrase"
		Kit.texte(panneau, 24, y_mot + (84.0 if mot.length() > 80 else 56.0), "%s, président" % qui if qui is String else "Le président", Charte.IVOIRE_3, largeur - 48, 17)
	Kit.bouton_ivoire(panneau, Rect2(24, 444, 320, 44), "Suivre les objectifs", suivi, "ClubBoardGoals")
	var historique: Array = finance.get("boardHistory", [])
	if not historique.is_empty():
		var confiance: Variant = app.model.meta.get("trust")
		_lien(panneau, Rect2(368, 448, 300, 36), "Bilans du conseil →", func(): ConseilLettre.fenetre_lettre(app, confiance, historique, _lier_bilan.bind(app)), "ClubTrustAll", 18)
	_frise(panneau, app, finance, objectifs, historique, largeur)

## Frise de la saison : la semaine en cours (disque), les bilans déjà rendus (traits à la couleur de leur note) et les
## échéances des jalons (cadres), toutes lues dans le moteur.
static func _frise(panneau: Panel, app: Control, finance: Dictionary, objectifs: Array, historique: Array, largeur: float) -> void:
	var semaines := int(finance.get("weeksPerSeason", 0))
	if semaines <= 0 or not finance.has("remainingWeeks"): return
	var gauche := 34.0
	var longueur := largeur - 2.0 * gauche
	var frise := Control.new()
	frise.name = "ClubSeasonLine"
	frise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(frise)
	D.place(frise, Rect2(0, 494, largeur, 80))
	D.rect(frise, Rect2(gauche, 20, longueur, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	var saison := int(app.model.get("meta", {}).get("season", 0))
	for bilan: Variant in historique:
		if not bilan is Dictionary or int(bilan.get("season", -1)) != saison: continue
		D.rect(frise, Rect2(gauche + longueur * clampf(float(int(bilan.get("round", 0)) + 1) / semaines, 0.0, 1.0) - 3, 12, 6, 24), ConseilLettre.couleur(bilan.get("after")), 3)
	var echeances: Array = []
	for objectif: Dictionary in objectifs:
		var semaine := int(objectif.get("deadline", 0))
		if semaine > 0 and semaine <= semaines and not semaine in echeances: echeances.append(semaine)
	echeances.sort()
	var dernier_texte := -1000.0
	for i in echeances.size():
		var x := gauche + longueur * float(echeances[i]) / semaines
		var repere := _rangee(frise, Rect2(x - 16, 4, 32, 40), "ClubSeasonMark%d" % i, "Jalon, semaine %d" % echeances[i], func(): _open_strategy(app, 1), false)
		D.rect(repere, Rect2(9, 4, 14, 32), Charte.PANNEAU, 4, Pastilles.TURQUOISE)
		if x - dernier_texte >= 104.0:
			Kit.texte(frise, clampf(x, 52.0, largeur - 52.0), 66, SemaineDate.echeance(app.model, echeances[i]), Charte.IVOIRE_2, 100, 17, HORIZONTAL_ALIGNMENT_CENTER)
			dernier_texte = x
	var courante := clampi(semaines - int(finance.remainingWeeks), 0, semaines)
	var disque := D.rect(frise, Rect2(gauche + longueur * float(courante) / semaines - 12, 12, 24, 24), Pastilles.BLEU, Charte.RAYON_PILULE)
	disque.name = "ClubSeasonNow"

# --- Bilans du conseil : le match de la journée --------------------------------------------------------------------------

## Ligne d'un bilan du conseil : ovale du résultat de la journée et lien vers la fiche du match (sinon le suivi des objectifs).
static func _lier_bilan(rangee: Button, bilan: Dictionary, app: Control) -> void:
	var rencontre := _rencontre_du_bilan(app, bilan, int(app.model.get("meta", {}).get("season", 1)))
	if rencontre.is_empty():
		Kit.texte(rangee, 248, 25, "—", Charte.IVOIRE_3, 40, 18, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var resume := _resume_rencontre(rencontre, app.model.club.id)
	_ovale_resultat(rangee, Rect2(222, 6, 52, 24), str(resume.lettre))
	var cible: Dictionary = load("res://ui/immersive08/office.gd").score_reading_target(app, rencontre)
	if cible.is_empty(): return
	for connexion: Dictionary in rangee.pressed.get_connections(): rangee.pressed.disconnect(connexion.callable)
	EntityLink.bind(rangee, app, cible, str(resume.texte))

static func _rencontre_du_bilan(app: Control, bilan: Dictionary, saison: int) -> Dictionary:
	var fixture_id := str(bilan.get("fixtureId", ""))
	if fixture_id.is_empty(): return {}
	var saison_bilan := int(bilan.get("season", saison))
	if saison_bilan == saison:
		for rencontre: Variant in app.model.get("calendar", []):
			if not rencontre is Dictionary or not rencontre.get("played", false): continue
			if not rencontre.get("score") is Array or rencontre.score.size() != 2: continue
			if str(rencontre.get("id", "")) == fixture_id: return rencontre
	# Résultat archivé de la même saison (identifiant et saison du bilan), quand le jeu l'a encore.
	for resultat: Variant in app.model.get("history", []):
		if not resultat is Dictionary or str(resultat.get("fixtureId", "")) != fixture_id: continue
		if int(resultat.get("season", -1)) != saison_bilan: continue
		if not resultat.get("score") is Array or resultat.score.size() != 2: continue
		# Même lecture que la fiche du match (competition_socle.gd, _target_fixture) : clubs résolus, score identique.
		var trouvee: Dictionary = load("res://ui/immersive08/competition_canvas.gd")._target_fixture(app, fixture_id)
		if not trouvee.is_empty() and trouvee.get("score") == resultat.score: return trouvee
	return {}

## {lettre : V / N / D, texte : « Victoire 21-18 contre X » (ou « à X » à l'extérieur)} du point de vue du club.
static func _resume_rencontre(rencontre: Dictionary, club_id: Variant) -> Dictionary:
	var cote := 0 if rencontre.get("home", {}).get("id") == club_id else 1
	var adversaire: Dictionary = rencontre.away if cote == 0 else rencontre.home
	var score: Array = rencontre.score
	var lettre := "N"
	var mot := "Nul"
	var vainqueur: Variant = rencontre.get("winner")
	if score[cote] != score[1 - cote] or vainqueur != null:
		var gagne: bool = (vainqueur == club_id) if score[cote] == score[1 - cote] else score[cote] > score[1 - cote]
		lettre = "V" if gagne else "D"
		mot = "Victoire" if gagne else "Défaite"
	var lieu := "à " if P.fixture_location_kind(rencontre, club_id) == "away" else "contre "
	return {"lettre": lettre, "texte": "%s %s-%s %s%s" % [mot, G.n(score[cote]), G.n(score[1 - cote]), lieu, G.club_name(adversaire)]}

## Ovale V / N / D (charte §3) : plein pour une victoire, anneau pour le reste ; la lettre dit toujours le résultat.
static func _ovale_resultat(parent: Control, zone: Rect2, lettre: String) -> void:
	var forme := Kit.Ovale.new()
	forme.numero = lettre
	forme.police = Kit.texte_gras()
	forme.plein = lettre == "V"
	forme.fond = Charte.V
	forme.bordure = Charte.V if lettre == "V" else (Charte.D if lettre == "D" else Charte.IVOIRE_2)
	forme.texte = Charte.NUIT if lettre == "V" else forme.bordure
	forme.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(forme)
	D.place(forme, zone)
