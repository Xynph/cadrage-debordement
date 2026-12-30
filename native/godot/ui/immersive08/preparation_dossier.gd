extends "res://ui/immersive08/preparation_socle.gd"
## Préparation, panneaux du dossier adverse : rapport de force et plan du staff, à faire, forme et face-à-face. Hérite du socle (preparation_socle.gd) ;
## l'écran se lit par preparation_canvas.gd.

## Le danger principal (secteur le plus à leur avantage, signal) : infobulle de la ligne rouge du rapport de force.
func _danger_phrase() -> String:
	for signal_row: Dictionary in reports.get("signals", []):
		if signal_row.get("kind") == "warning": return "%s — %s" % [str(signal_row.get("title", "")), str(signal_row.get("evidence", ""))]
	var pire := {}
	var ecart := 0
	for domaine: Dictionary in reports.get("domains", []):
		if not (_nombre(domaine.get("own")) and _nombre(domaine.get("opponent"))): continue
		# Écart en crans de lettre montrés (jamais en points du moteur).
		var ref_d := Notation.reference_effectif(app.model)
		var difference := Notation.indice(domaine.opponent, ref_d) - Notation.indice(domaine.own, ref_d)
		if difference > ecart:
			ecart = difference
			pire = domaine
	if not pire.is_empty():
		var ref := Notation.reference_effectif(app.model)
		return "Leur avantage le plus net : %s, %s contre %s pour toi." % [str(pire.get("label", "secteur")).to_lower(), Notation.texte_lettre(Notation.indice(pire.opponent, ref)), Notation.texte_lettre(Notation.indice(pire.own, ref))]
	if not reports.get("domains", []).is_empty(): return "Aucun secteur ne penche en leur faveur : tu égales ou tu domines partout."
	var menaces: Array = reports.get("threats", [])
	if not menaces.is_empty(): return "À surveiller : %s (%s)." % [str(menaces[0].get("name", "")), str(menaces[0].get("role", ""))]
	return "Pas de danger précis relevé dans les observations disponibles."

const SECTEURS := {"scrum":"comp", "lineout":"comp", "power":"train", "backs":"plan", "kick":"plan", "discipline":"train"}
const DESTINATIONS := {"comp":"Composition", "plan":"Plan de jeu", "train":"Entraînement"}

func _agir(code: String) -> void:
	match code:
		"comp": app._navigate("Composition")
		"plan": app._navigate("Plan de jeu")
		"train": _choose(2)

const ICONES_SECTEUR := {"scrum":"people", "lineout":"person", "power":"train", "backs":"arrow", "kick":"ball", "discipline":"flag"}

## Indice du secteur le plus à leur avantage (écart en crans de lettre montrés) ; -1 s'ils ne dominent nulle part.
func _pire_secteur(domaines: Array) -> int:
	var ref := Notation.reference_effectif(app.model)
	var pire := -1
	var ecart := 0
	for i in domaines.size():
		var domaine: Dictionary = domaines[i]
		if not (_nombre(domaine.get("own")) and _nombre(domaine.get("opponent"))): continue
		var difference := Notation.indice(domaine.opponent, ref) - Notation.indice(domaine.own, ref)
		if difference > ecart:
			ecart = difference
			pire = i
	return pire

## Rapport de force en miroir : notre lettre et notre barre à gauche, les leurs à droite ; chaque ligne mène à l'écran
## d'action, la plus défavorable est rouge ; en pied, le plan du staff et « Adopter ».
func _rapport(section: Control, rectangle: Rect2) -> void:
	var domaines: Array = reports.get("domains", [])
	var panneau := _carte(section, rectangle, "PreparationComparison")
	var large := rectangle.size.x
	var milieu := large / 2.0
	for i in 2:
		var club: Dictionary = app.model.club if i == 0 else _opponent()
		var mot := "NOUS" if i == 0 else "EUX"
		var l := R.largeur(mot, 32, 800) + 16.0
		var x := 68.0 if i == 0 else large - 68.0 - l
		var plaque := Control.new()
		plaque.name = "PreparationTagUs" if i == 0 else "PreparationTagThem"
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(plaque)
		D.place(plaque, Rect2(16 if i == 0 else large - 68.0, 10, 52, 46))
		if club.get("id") != null and Link.available(app, "club", str(int(club.get("id")))):
			_zone(panneau, C.reach_rect(Rect2(plaque.position / C.density, Vector2(52, 46))), _ouvrir_club.bind(club), "PreparationTagZone" + ("Us" if i == 0 else "Them"), "Ouvrir la fiche · " + G.club_name(club)).add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .08), Color.TRANSPARENT, 10, 0))
		_crest(panneau, club, Rect2(20 if i == 0 else large - 60.0, 12, 40, 42))
		var lien := Link.name_link(app, panneau, C.reach_rect(Rect2(x, 12, l, 42)), "club", str(int(club.get("id", -1))) if club.get("id") != null else "", mot, 32, NOUS if i == 0 else EUX, "PreparationOwnLink" if i == 0 else "PreparationOpponentLink")
		lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
		lien.tooltip_text = G.club_name(club)
	var titre := D.text(panneau, milieu, 44, "RAPPORT DE FORCE", 31, Charte.IVOIRE, 800, 520, HORIZONTAL_ALIGNMENT_CENTER)
	titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
	titre.name = "CardTitle"
	var pas := 52.0
	var haut := 62.0
	if domaines.is_empty(): _pill(panneau, milieu - 200, 220, "Comparaison par secteur non disponible", R.BLEU, "info", "PreparationComparisonEmpty", 22)
	var ref := Notation.reference_effectif(app.model)
	var pire := _pire_secteur(domaines)
	var demi_libelle := 200.0
	var longueur := milieu - demi_libelle - 80.0
	for i in mini(6, domaines.size()):
		var domaine: Dictionary = domaines[i]
		var y := haut + pas * i
		var centre := y + pas / 2.0
		var code: String = SECTEURS.get(str(domaine.get("key", "")), "")
		var libelle := str(domaine.get("label", "Secteur"))
		D.line(panneau, Vector2(16, y), Vector2(large - 16, y), Color(Charte.FILET, .9))
		if i == pire:
			var danger := D.rect(panneau, Rect2(8, y + 3, large - 16, pas - 6), Color(ALERTE, .12), 14, ALERTE.darkened(.35))
			danger.name = "PreparationDanger"
		if not code.is_empty():
			var destination: String = DESTINATIONS[code]
			var infobulle := "%s : agir dans « %s »" % [libelle, destination]
			if i == pire: infobulle = _danger_phrase() + "\n" + infobulle
			_survol_ligne(_zone(panneau, Rect2(8, y + 1, large - 16, pas - 2), _agir.bind(code), "PreparationSector_" + str(domaine.get("key", i)), infobulle))
		var propre: Variant = domaine.get("own")
		var adverse: Variant = domaine.get("opponent")
		# Notation façon FM : lettres du staff (échelle du Niveau, relative à notre effectif), barres au cran de la lettre.
		var i_nous := Notation.indice(propre, ref) if _nombre(propre) else -1
		var i_eux := Notation.indice(adverse, ref) if _nombre(adverse) else -1
		var part := func(k: int) -> float: return float(k + 1) / float(Notation.LETTRES.size())
		if i_nous >= 0:
			Notation.pastille_noeud(panneau, 20, centre, i_nous, 42, "PreparationOwnLevel" + str(i))
			var l_nous: float = longueur * part.call(i_nous)
			D.rect(panneau, Rect2(milieu - demi_libelle - l_nous, centre - 9, l_nous, 18), NOUS, 999).name = "PreparationBarreNous" + str(i)
		if i_eux >= 0:
			var l_eux: float = longueur * part.call(i_eux)
			D.rect(panneau, Rect2(milieu + demi_libelle, centre - 9, l_eux, 18), EUX, 999).name = "PreparationBarreAdverse" + str(i)
			Notation.pastille_noeud(panneau, large - 62, centre, i_eux, 42, "PreparationOpponentLevel" + str(i))
		var large_texte := R.largeur(libelle, 23) + 4.0
		var debut := milieu - (large_texte + 34.0) / 2.0
		var icone := _icone(panneau, debut, centre, 23, ICONES_SECTEUR.get(str(domaine.get("key", "")), "info"), Charte.IVOIRE_2)
		icone.name = "PreparationSectorIcon_" + str(domaine.get("key", i))
		D.text(panneau, debut + 34, centre + 8, libelle, 23, Charte.IVOIRE, 700, large_texte)
		if i == pire: _icone(panneau, debut + 34 + large_texte + 10, centre, 22, "warning", ALERTE)
	_plan_du_staff(panneau, Vector2(large, haut + pas * 6.0))

## Pied du rapport : adjoint, les deux intentions conseillées (clic : conseils), signaux, « Conseils détaillés », « Adopter ».
func _plan_du_staff(panneau: Control, coin: Vector2) -> void:
	var large := coin.x
	var centre := coin.y + 33.0
	D.line(panneau, Vector2(16, coin.y), Vector2(large - 16, coin.y), Color(Charte.FILET, .9))
	var conseil: Dictionary = reports.get("advice", {})
	var x := 20.0
	var adjoint := _adjoint()
	if not adjoint.is_empty():
		_visage(panneau, Rect2(x, centre - 26, 52, 52), adjoint)
		if Link.available(app, "staff", str(adjoint.get("id", ""))):
			var zone := _zone(panneau, Rect2(x, centre - 26, 52, 52), func(): app.navigation_controller.open_entity({"kind":"staff", "id":str(adjoint.get("id", ""))}), "PreparationPlanStaff", "%s · %s" % [str(adjoint.get("name", "")), str(adjoint.get("roleLabel", "Adjoint"))])
			zone.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .12), Charte.IVOIRE, 999, 0))
		x += 66.0
	if not conseil.is_empty():
		D.text(panneau, x, centre + 7, "PLAN DU STAFF", 19, Charte.IVOIRE_2, 800, R.largeur("PLAN DU STAFF", 19) + 6.0)
		x += R.largeur("PLAN DU STAFF", 19) + 22.0
		var tactiques: Dictionary = app.model.get("tactics", {})
		for cote: Array in [["attacks", "attack", ATTAQUE, "ball", "PreparationPlanLink"], ["defenses", "defence", DEFENSE, "shield", "PreparationPlanDefence"]]:
			var nom := _tactic_label(tactiques.get(cote[0], []), conseil.get(cote[1])).to_upper()
			var pastille := R.pastille(panneau, x, centre + 6, nom, cote[2], cote[3], str(cote[4]) + "Texte", 22)
			_cliquable(pastille, func(): _ouvrir_sous("conseils"), cote[4], "Conseils du staff")
			x += pastille.size.x / C.density + 14.0
	var signaux: Array = reports.get("signals", [])
	if not signaux.is_empty() and not C.dense():
		var texte := "%d SIGNA%s" % [signaux.size(), "UX" if signaux.size() > 1 else "L"]
		var pastille := R.pastille(panneau, x, centre + 6, texte, AVOIR, "warning", "PreparationSignalsTexte", 20)
		_cliquable(pastille, func(): _ouvrir_sous("conseils"), "PreparationSignalsLink", "Signaux relevés : détails dans les conseils")
	var adopte := _plan_adopte(conseil)
	var large_or := maxf(230.0, R.largeur("Plan adopté", 26, 800) + 90.0)
	var adopter := _bouton_or(panneau, Rect2(large - 16 - large_or, centre - 27, large_or, 54), "Plan adopté" if adopte else "Adopter", func(): app._command("set_tactics", {"attack":conseil.attack, "defense":conseil.defence}), "PreparationAdoptPlan", adopte, 26)
	adopter.tooltip_text = "Adopter le plan du staff"
	adopter.disabled = adopte or conseil.is_empty() or not app._live().is_empty() or app.model.meta.get("phase") == "ended"
	_lien_entete(panneau, large - 30 - large_or, centre, "Conseils" if C.dense() else "Conseils détaillés", "", func(): _ouvrir_sous("conseils"), "OpenOppositionDossier", 22, true)

const ICONES_REPERE := {"selection":"folder", "day":"home", "international":"globe", "injuries":"cross", "sheet":"folder", "calendar":"clock", "tactics":"check", "live":"ball", "ended":"trophy"}

func _couleur_repere(check: Dictionary) -> Color:
	return ALERTE if check.level == "urgent" else AVOIR if check.level == "important" else PRET

## À faire avant le match : un rond cliquable par repère, avec son nom et son état ; « Tous » ouvre la petite fenêtre.
func _a_faire(section: Control, rectangle: Rect2) -> void:
	var verifs: Array = Briefing.project(app.model).checks
	var en_ordre := verifs.filter(func(check: Dictionary): return check.level == "info").size()
	var panneau := _carte(section, rectangle, "PreparationRecommendation")
	var large := rectangle.size.x
	_intitule(panneau, 24, 46, "À faire")
	var prise := _lien_entete(panneau, large - 10, 34, "Tous", "", func(): _ouvrir_sous("reperes"), "PreparationBriefingAll", 21, true)
	var compte := "%d/%d" % [en_ordre, verifs.size()]
	var score := D.text(panneau, large - 22 - prise, 45, compte, 34, Charte.IVOIRE, 800, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	score.add_theme_font_override("font", Charte.TITRE_EXTRA)
	score.name = "PreparationBriefingCount"
	var colonne := (large - 12.0) / 5.0
	var limite := mini(verifs.size(), 5)
	var x := 6.0 + (5 - limite) * colonne / 2.0
	for index in limite:
		var check: Dictionary = verifs[index]
		var teinte := _couleur_repere(check)
		var zone := _zone(panneau, Rect2(x + 1, 62, colonne - 2, rectangle.size.y - 66), Briefing.open_action.bind(app, check.action, _choose.bind(1)), "PreparationBriefing_" + str(check.id), check.detail + "\n" + check.caption)
		zone.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, 14, 0))
		zone.accessibility_name = check.title + " · " + check.detail
		var centre := x + colonne / 2.0
		var rond := D.rect(panneau, Rect2(centre - 37, 66, 74, 74), Color(teinte, .13), 999, teinte)
		(rond.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3.5)))
		_icone(rond, 20, 37, 34, str(ICONES_REPERE.get(str(check.id), "info")), teinte)
		var nom := D.text(panneau, centre, 168, str(REPERES.get(str(check.id), "REPÈRE")), 18, Charte.IVOIRE, 700, colonne, HORIZONTAL_ALIGNMENT_CENTER)
		nom.name = "PreparationBriefingName_" + str(check.id)
		# « Jour J » est déjà le nom du repère : la pastille dit son état, comme dans la petite fenêtre.
		var court := "À VOIR" if str(check.id) == "day" else _repere_court(check).to_upper()
		if _largeur_pill(court, "", 16) > colonne - 4: court = "OK" if check.level == "info" else str({"selection":"INCOMPLÈTE", "ended":"CLOSE"}.get(str(check.id), "À VOIR"))
		_pill(panneau, centre - _largeur_pill(court, "", 16) / 2.0, 200, court, teinte, "", "PreparationBriefingTitle_" + str(check.id), 16)
		x += colonne

## Les consignes en place sont déjà celles du plan conseillé par le staff.
func _plan_adopte(conseil: Dictionary) -> bool:
	var tactiques: Dictionary = app.model.get("tactics", {})
	return not conseil.is_empty() and tactiques.get("attack") == conseil.get("attack") and tactiques.get("defense") == conseil.get("defence")

## Deux mots pour un repère : « Jour J », « 2 blessés », « Feuille OK », « 15 h 00 », « Consignes OK »…
func _repere_court(check: Dictionary) -> String:
	match str(check.id):
		"day": return "Jour J"
		"injuries": return str(check.title).get_slice(" ", 0) + " blessé" + ("s" if str(check.title).get_slice(" ", 0) != "1" else "")
		"sheet": return "Feuille OK"
		"selection": return "Feuille incomplète"
		"tactics": return "Consignes OK"
		"international":
			var nombre := RegEx.create_from_string("^(\\d+)").search(str(check.detail))
			return ("%s absent%s" % [nombre.get_string(1), "" if nombre.get_string(1) == "1" else "s"]) if nombre != null else "Absences"
		"calendar":
			var heure := RegEx.create_from_string("(\\d{1,2}):(\\d{2})").search(str(check.detail))
			return ("%s h %s" % [heure.get_string(1), heure.get_string(2)]) if heure != null else "À vérifier"
		"live": return "Résultat" if str(check.title).begins_with("Résultat") else "En cours"
		"ended": return "Saison close"
	return str(check.title)

const REPERES := {"selection":"FEUILLE", "day":"JOUR J", "international":"ABSENCES", "injuries":"INFIRMERIE", "sheet":"FEUILLE", "calendar":"RENDEZ-VOUS", "tactics":"CONSIGNES", "live":"MATCH", "ended":"SAISON"}

## Résultat V / N / D de l'adversaire pour une rencontre listée (point de vue du club adverse).
func _issue(resultat: Dictionary) -> String:
	var score: Array = resultat.get("score", [])
	if score.size() != 2: return ""
	var cote := int(resultat.get("side", 0))
	var nous := int(score[cote])
	var eux := int(score[1 - cote])
	return "V" if nous > eux else "D" if nous < eux else "N"

## Étape d'une rencontre listée (« J1 » ou le nom du tour).
func _etape(resultat: Dictionary) -> String:
	return "J" + G.n(int(resultat.get("round", 0)) + 1) if resultat.get("phase") == "league" else str(resultat.get("phase", ""))

## Forme adverse : pastilles V/N/D (clic : leur fiche), leur dernier score, puis les confrontations directes.
func _forme(section: Control, rectangle: Rect2) -> void:
	var recent: Array = reports.get("recent", [])
	var panneau := _carte(section, rectangle, "PreparationRecent")
	var large := rectangle.size.x
	var adversaire := _opponent()
	var nom := G.club_name(adversaire)
	var ouvrable := adversaire.get("id") != null and Link.available(app, "club", str(int(adversaire.get("id"))))
	var titre := Link.name_link(app, panneau, C.reach_rect(Rect2(18, 36, 100, 42)), "club", str(int(adversaire.get("id", -1))) if adversaire.get("id") != null else "", "FORME", 22, Charte.IVOIRE_2, "PreparationFormClub")
	titre.tooltip_text = "Fiche de " + nom
	var posees := 0
	# Même sens que partout dans le jeu : le plus récent à droite (la liste commence par lui).
	var jouees: int = recent.slice(0, 5).filter(func(r: Dictionary): return not _issue(r).is_empty()).size()
	for i in mini(5, recent.size()):
		var issue := _issue(recent[i])
		if issue.is_empty(): continue
		var x := 124.0 + (jouees - 1 - posees) * 56.0
		var teinte := ALERTE if issue == "D" else Charte.IVOIRE_2 if issue == "N" else PRET
		var autre := _club(recent[i].get("opponentId"))
		var score: Array = recent[i].get("score", [])
		var cote := int(recent[i].get("side", 0))
		var detail := "%s · %s · %s" % [_etape(recent[i]), G.club_name(autre), "%s-%s" % [G.n(score[cote]), G.n(score[1 - cote])] if score.size() == 2 else ""]
		if ouvrable:
			var cible := _zone(panneau, C.reach_rect(Rect2(x - 3, 34, 52, 46)), _ouvrir_club.bind(adversaire), "PreparationOpponentFormZone%d" % posees, detail)
			cible.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .14), Charte.IVOIRE, 999, 0))
		var pastille := D.rect(panneau, Rect2(x, 34, 46, 46), Color(teinte, .18), 999)
		pastille.name = "PreparationOpponentForm%d" % posees
		D.text(pastille, 23, 31, issue, 22, teinte, 800, 46, HORIZONTAL_ALIGNMENT_CENTER)
		posees += 1
	var score_dernier: Array = recent[0].get("score", []) if not recent.is_empty() else []
	if score_dernier.size() == 2:
		var cote := int(recent[0].get("side", 0))
		var autre := _club(recent[0].get("opponentId"))
		if autre.get("id") != null and Link.available(app, "club", str(int(autre.get("id")))):
			_survol_ligne(_zone(panneau, Rect2(412, 14, large - 422, 52), _ouvrir_club.bind(autre), "PreparationFormRow0", "%s · ouvrir la fiche de %s" % [_etape(recent[0]), G.club_name(autre)]))
		var chiffres := D.text(panneau, large - 24, 58, "%s – %s" % [G.n(score_dernier[cote]), G.n(score_dernier[1 - cote])], 46, Charte.IVOIRE, 800, 260, HORIZONTAL_ALIGNMENT_RIGHT)
		chiffres.add_theme_font_override("font", Charte.TITRE_EXTRA)
		var libelle := "%s · %s" % [_etape(recent[0]), G.club_name(autre)]
		var l := minf(290.0, R.largeur(libelle, 18) + 12.0)
		var lien := Link.name_link(app, panneau, C.reach_rect(Rect2(large - 20 - l, 68, l, 32)), "club", str(int(autre.get("id", -1))) if autre.get("id") != null else "", libelle, 18, Charte.IVOIRE_2, "PreparationFormOpponent0")
		if lien is Button: (lien as Button).alignment = HORIZONTAL_ALIGNMENT_RIGHT
		else: (lien as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	elif recent.is_empty(): _pill(panneau, 124, 57, "Aucun match officiel joué", R.BLEU, "", "PreparationFormEmpty", 18)
	D.line(panneau, Vector2(24, 114), Vector2(large - 24, 114), Color(Charte.FILET, .9))
	_face_a_face(panneau, 154.0, large)

## Confrontations directes (cinq dernières rencontres entre les deux clubs) : écussons, pastilles V/N/D, bilan.
func _face_a_face(panneau: Panel, centre: float, large: float) -> void:
	var lignes: Array = reports.get("headToHead", [])
	var issues: Array[String] = []
	for i in mini(5, lignes.size()):
		var issue := _issue(lignes[i])
		if not issue.is_empty(): issues.append(issue)
	var adversaire := _opponent()
	var ouvrable := adversaire.get("id") != null and Link.available(app, "club", str(int(adversaire.get("id"))))
	D.text(panneau, 24, centre + 7, "FACE À EUX", 19, Charte.IVOIRE_2, 800, R.largeur("FACE À EUX", 19) + 6.0)
	var x := 24.0 + R.largeur("FACE À EUX", 19) + 18.0
	_crest(panneau, app.model.club, Rect2(x, centre - 20, 38, 40))
	D.text(panneau, x + 58, centre + 7, "—", 20, Charte.IVOIRE_2, 600, 28, HORIZONTAL_ALIGNMENT_CENTER)
	_crest(panneau, adversaire, Rect2(x + 78, centre - 20, 38, 40))
	if issues.is_empty():
		var aucune := D.rect(panneau, Rect2(large - 80, centre - 24, 56, 48), Color.TRANSPARENT, 10)
		aucune.name = "PreparationHeadToHeadNone"
		aucune.tooltip_text = "0 confrontation"
		var zero := D.text(aucune, 44, 36, "0", 36, Charte.IVOIRE, 800, 44, HORIZONTAL_ALIGNMENT_RIGHT)
		zero.add_theme_font_override("font", Charte.TITRE_EXTRA)
		if ouvrable: _cliquable(aucune, _ouvrir_club.bind(adversaire), "PreparationHeadToHeadNoneOuvrir", "0 confrontation · fiche de " + G.club_name(adversaire))
		return
	var dernier: Array = lignes[0].get("score", [])
	var cote := int(lignes[0].get("side", 0))
	var lieu := "à domicile" if bool(lignes[0].get("home", cote == 0)) else "à l’extérieur"
	var bilan := "%d V · %d N · %d D — dernier : %d-%d %s" % [issues.count("V"), issues.count("N"), issues.count("D"), int(dernier[cote]), int(dernier[1 - cote]), lieu]
	if ouvrable: _survol_ligne(_zone(panneau, C.reach_rect(Rect2(10, centre - 24, large - 20, 48)), _ouvrir_club.bind(adversaire), "PreparationHeadToHeadRow", "%s\nFiche de %s" % [bilan, G.club_name(adversaire)]))
	x += 142.0
	for i in issues.size(): _pastille(panneau, Rect2(x + i * 44, centre - 15, 38, 30), issues[i], "PreparationHeadToHead%d" % i)
	if dernier.size() == 2:
		var score := D.text(panneau, large - 24, centre + 11, "%d – %d" % [int(dernier[cote]), int(dernier[1 - cote])], 30, Charte.IVOIRE, 800, 140, HORIZONTAL_ALIGNMENT_RIGHT)
		score.add_theme_font_override("font", Charte.TITRE_EXTRA)
		score.tooltip_text = bilan
