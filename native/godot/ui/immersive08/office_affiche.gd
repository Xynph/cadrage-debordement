extends "res://ui/immersive08/office_socle.gd"
## Écran Bureau : compte à rebours et carte du prochain match pleine largeur (aux couleurs de l'adversaire, bande des derniers résultats ; semaine sans match, direct).

## « SAMEDI, DANS 4 JOURS » depuis la date du jour du moteur et celle du match ; vide si l'une manque.
static func compte_a_rebours(app: Control, fixture: Dictionary) -> String:
	var today := str(app.model.get("meta", {}).get("calendarToday", ""))
	var date: Variant = fixture.get("date")
	if today.is_empty() or not date is String or date.is_empty(): return ""
	var depart := Time.get_unix_time_from_datetime_string(today)
	var arrivee := Time.get_unix_time_from_datetime_string(date)
	if depart <= 0 or arrivee <= 0: return ""
	var jours := int(roundf((arrivee - depart) / 86400.0))
	var nom: String = JOURS[int(Time.get_datetime_dict_from_unix_time(arrivee).weekday)]
	if jours < 0: return ""
	if jours == 0: return "AUJOURD’HUI"
	if jours == 1: return "DEMAIN"
	return "%s, DANS %d JOURS" % [nom, jours]

# ---------------------------------------------------------------------------------------------------------
# Affiche du prochain match (refonte du 30/11/2026, maquette « bureau-opt1 » validée par Léo)
# ---------------------------------------------------------------------------------------------------------

const IdentiteClub = preload("res://ui/contextual/rooms/room_identity.gd")
const ReboursMatch = preload("res://ui/rebours_match.gd")
const CouleursLigues = preload("res://ui/immersive08/dans_le_monde_actus.gd")
const CompetitionTag = preload("res://ui/competition_tag.gd")
const Amicaux = preload("res://ui/amicaux.gd")
## Deux couleurs de club plus proches que ce seuil (distance RVB, comme match_avant_affiche.gd) : la carte prend la
## couleur secondaire de l'adversaire si elle est franche, sinon garde sa primaire ravivée (jamais un gris).
const CLUBS_PROCHES := 0.22
const MOIS_COURTS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const MOIS_MINUSCULES := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const JOURS_COURTS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
## Bloc d'un club (écusson, nom, rang) à gauche et à droite de la carte ; colonne centrale entre les deux.
const BLOC_CLUB := 590.0

static func _fixture(card: Panel, app: Control, w: int = PAGE_WIDTH) -> void:
	card.clip_contents = true
	# Photo et fond suivent les coins arrondis du panneau.
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	Charte.ombre_derriere(card)
	var match_info := Office.live_match(app.model)
	var next: Dictionary = app.model.next if app.model.get("next") is Dictionary else {}
	var amical := Amicaux.prochain(app.model)
	if not amical.is_empty(): next = amical
	if not match_info.is_empty() or next.is_empty():
		# Direct, semaine exempte, préparation, intersaison : bandeau photo voilé, puis le contenu dessous.
		# Bandeau photo raccourci en petite fenêtre : le contenu dessous (bouton compris) tient dans la carte.
		# Carte basse (petite fenêtre, guide posé au-dessus) : le bandeau photo s'efface puis le contenu monte d'autant
		# (jusqu'à CARTE_SOMBRE_MONTEE), le bouton reste entier dans la carte.
		var bande := maxf(0.0, minf(float(BAND), fixture_h - CARTE_SOMBRE_H))
		var monte := clampf(CARTE_SOMBRE_H - fixture_h, 0.0, CARTE_SOMBRE_MONTEE)
		if bande > 0.0:
			var photo := D.photo(card, P.fixture_ground(app.model.meta, "office-hero"), Rect2(0, 0, w, bande), .53)
			photo.name = "OfficeFixturePhoto"
			D.rect(card, Rect2(0, 0, w, bande), Color(Charte.FOND, .74)).name = "OfficeFixtureVeil"
		D.rect(card, Rect2(0, 0, 5, fixture_h), Charte.club_trait(_accent(app)))
		var body := Control.new()
		body.name = "OfficeFixtureBody"
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(body)
		D.place(body, Rect2(0, bande - monte, w, fixture_h - bande + monte))
		if not match_info.is_empty(): _live_content(body, app, match_info)
		else: _sans_prochain(card, body, app)
		# Le calendrier reste à un clic (la frise « Prochains matchs » n'est plus au Bureau).
		_lien(card, w - 24, fixture_h - 64, "Calendrier →", func(): app._navigate("Calendrier"), "OfficeCalendarAction", 20, true)
		return
	_prochain(card, app, next, w)

static func _accent(app: Control) -> Color:
	return app.get("accent") if app.get("accent") is Color else Charte.CLUB

## Couleurs de la carte, toujours celles de l'adversaire (jamais un gris par défaut) : sa couleur primaire, ou sa
## secondaire si la primaire est presque la nôtre ou se perd sur le fond de page ; teinte ravivée (saturation et clarté)
## pour se détacher nettement de l'ardoise ; encre crème ou nuit selon le contraste. Jamais d'aplat doré (Continuer).
static func _teintes(model: Dictionary, adversaire: Dictionary) -> Dictionary:
	var identite := G.identity(adversaire)
	var eux := IdentiteClub.primary(identite)
	var nous := IdentiteClub.primary(G.identity(model.get("club", {})))
	var candidates: Array[Color] = [eux, IdentiteClub.secondary(identite, eux)]
	var fond := eux
	var choisie := false
	for c in candidates:
		if _franche(c) and _distance(c, nous) >= CLUBS_PROCHES:
			fond = c
			choisie = true
			break
	if not choisie:
		for c in candidates:
			if _franche(c):
				fond = c
				break
	fond = _vive(fond)
	var encre := Charte.IVOIRE if Charte.contraste(Charte.IVOIRE, fond) >= 3.0 or Charte.contraste(Charte.IVOIRE, fond) >= Charte.contraste(Charte.NUIT, fond) else Charte.NUIT
	return {"fond": fond, "encre": encre}

## Couleur de club utilisable en aplat de carte : colorée (pas un gris ni un quasi-noir), pas dorée (réservé à Continuer).
static func _franche(c: Color) -> bool:
	return c.s >= .2 and c.v >= .25 and not Charte._proche_de_l_or(c)

## Ravive une couleur de club : saturation et clarté relevées jusqu'à un contraste net avec le fond de page (≥ 3).
static func _vive(c: Color) -> Color:
	var sortie := c
	if sortie.s >= .08: sortie.s = maxf(sortie.s, .42)
	# Teinte voisine de l'or (jamais l'aplat doré réservé à Continuer) : un orange ou un brun glisse vers la rouille, un
	# jaune s'adoucit (saturation .3) ; la couleur reste franche et chaude.
	if Charte._proche_de_l_or(sortie):
		if sortie.h < Charte.OR.h: sortie.h = wrapf(Charte.OR.h - .075, 0.0, 1.0)
		else: sortie.s = .3
	var garde := 0
	while Charte.contraste(sortie, Charte.FOND) < 3.0 and sortie.v < .9 and garde < 30:
		sortie.v = minf(.9, sortie.v + .03)
		garde += 1
	# Bleu profond ou violet encore trop sombre au maximum de clarté : la teinte s'éclaircit vers le blanc.
	while Charte.contraste(sortie, Charte.FOND) < 3.0 and garde < 60:
		sortie = sortie.lerp(Color.WHITE, .06)
		garde += 1
	return sortie

static func _distance(a: Color, b: Color) -> float:
	return sqrt(pow(a.r - b.r, 2.0) + pow(a.g - b.g, 2.0) + pow(a.b - b.b, 2.0))

## Rencontre à venir : fond aux couleurs de l'adversaire, deux grands écussons et noms, compétition, journée, date en
## très grand, heure / lieu / stade, rang, points et forme des deux clubs, J-x, préparation ; bande des derniers résultats.
static func _prochain(card: Panel, app: Control, next: Dictionary, w: int) -> void:
	var model: Dictionary = app.model
	var home: Dictionary = next.get("home", {})
	var away: Dictionary = next.get("away", {})
	var own: Variant = model.get("club", {}).get("id")
	# Sélection : « nous » = la nation dirigée (les identifiants des deux équipes sont des index de rencontre).
	var selection := Amicaux.selection(next)
	if selection: own = (away if Amicaux.cote_nous(model, next) == 1 else home).get("id")
	var adversaire: Dictionary = away if home.get("id") == own else home
	forme_vide = bande_vide(app) or selection
	# Amical : pas encore jouable, donc ni feuille, ni préparation, ni dossier adverse (ils visent le match officiel).
	# Sélection : rien du club non plus (feuille, préparation, dossier, classement, forme).
	var amical := str(next.get("competitionId", "")) == "amical" or selection
	var tag := str(next.get("international", {}).get("competitionId", "")) if selection else "amical"
	var teintes := _teintes(model, adversaire)
	var encre: Color = teintes.encre
	var style := (card.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.bg_color = teintes.fond
	card.add_theme_stylebox_override("panel", style)
	# Photo de stade voilée : une texture sur la couleur du club, jamais un aplat qui la masque.
	# Hauteur de la carte réglée par la page (tient sur un écran) : positions verticales à l'échelle k, cibles d'au moins 24 px.
	# Les boutons du bas (J-x, feuille, Préparer, Dossier adverse) gardent toujours leur hauteur entière dans la carte, au-dessus
	# de la bande des résultats : quand la place manque, c'est le haut (journée, date, écussons) qui se resserre (échelle k).
	var k_page := fixture_h / float(FIXTURE_H)
	var ph := maxf(46 * k_page, atteinte(40))
	var ah := maxf(54 * k_page, atteinte(46))
	var marge_bas := maxf(12.0, 14 * k_page)
	var haut_utile := carte_h() - _forme_h()
	var k := k_page * clampf((haut_utile - marge_bas - ah - ph) / (266.0 * k_page), .55, 1.0)
	var photo := D.photo(card, P.fixture_ground(model.meta, "office-hero"), Rect2(0, 0, w, carte_h()), .5)
	photo.name = "OfficeFixturePhoto"
	photo.modulate = Color(1, 1, 1, .14 if encre == Charte.IVOIRE else .1)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var voile := D.rect(card, Rect2(0, 0, w, carte_h() - _forme_h()), Color(Charte.NUIT, .08 if encre == Charte.IVOIRE else .0))
	voile.name = "OfficeFixtureVeil"
	var match_label := str(next.get("label", P.league_name(model)))
	var location := "NEUTRE" if next.get("neutral", false) else "À DOMICILE" if home.get("id") == own else "À L’EXTÉRIEUR"
	var centre := w / 2.0
	var largeur_centre := w - 2.0 * (BLOC_CLUB + 24.0)
	# Badge de compétition : couleur fixe de la ligue ; clic = calendrier.
	var competition := CompetitionTag.texte(tag, model) if amical else Office.fixture_competition(model, next)
	var couleur_ligue: Color = CouleursLigues.couleur(str(next.get("competitionId", next.get("leagueId", model.get("meta", {}).get("leagueId", "")))))
	var encre_ligue := Charte.NUIT if Charte.contraste(Charte.NUIT, couleur_ligue) >= Charte.contraste(Charte.IVOIRE, couleur_ligue) else Charte.IVOIRE
	var badge_w := minf(largeur_centre, _largeur(competition, 22, C.font(700)) + 84)
	var etape := Office.fixture_stage(model, next, match_label)
	var journee := "JOURNÉE " + etape.substr(1) if etape.length() > 1 and etape.begins_with("J") and etape.substr(1).is_valid_int() else etape.to_upper()
	var texte_journee := ("%s · PROCHAIN MATCH" % journee) if not journee.is_empty() else "PROCHAIN MATCH"
	var date_iso := str(next.get("date", ""))
	var grande := _date_affiche(date_iso)
	if grande.is_empty(): grande = "SEMAINE %d" % [int(next.get("week", 0)) + 1]
	# Trois lignes du haut (pastille, « JOURNÉE … », date) placées sur les vraies proportions d'Anton, plancher de 12 px
	# compris : jamais de contact. Si l'empilement ne laisse plus une date d'au moins DATE_MIN, la pastille et la journée
	# passent côte à côte sur une seule ligne.
	var haut := 24 * k
	var base_date := 222 * k
	var t_journee := 32
	var base_journee := maxf(haut + 42 + 48 * k, haut + 42 + ECART_LIGNES + _corps(t_journee) * ACCENTS_ANTON)
	var x_badge := centre - badge_w / 2.0
	var cote_a_cote := _taille_date_max(grande, _taille_anton(grande, roundi(104 * k), 56, largeur_centre), base_date, base_journee + ECART_LIGNES) < DATE_MIN
	if cote_a_cote:
		t_journee = _taille_anton(texte_journee, 32, 20, largeur_centre - badge_w - 16)
		x_badge = centre - (badge_w + 16 + _largeur_anton(texte_journee, t_journee)) / 2.0
		base_journee = haut + 21 + _corps(t_journee) * CAPITALES_ANTON / 2.0
	var bas_lignes := maxf(haut + 42, base_journee) if cote_a_cote else base_journee
	# Badge de compétition : couleur fixe de la ligue ; clic = calendrier.
	if amical:
		CompetitionTag.build(card, Rect2(x_badge, haut, badge_w, 42), tag, model, {"taille": 22, "poids": 700, "logo": 30, "pastille": true, "nom": "OfficeFixtureCompetition"})
	else:
		var badge := D.rect(card, Rect2(x_badge, haut, badge_w, 42), couleur_ligue, 21)
		badge.name = "OfficeFixtureCompetition"
		var trophee := C.icon("trophy", 24, encre_ligue)
		badge.add_child(trophee)
		D.place(trophee, Rect2(22, 9, 24, 24))
		D.text(badge, 54, 29, competition, 22, encre_ligue, 700, badge_w - 70)
	_zone_simple(card, Rect2(x_badge, haut + 21 - atteinte(42) / 2.0, badge_w, atteinte(42)), func(): app._navigate("Calendrier"), "OfficeCalendarAction", "Calendrier · " + competition)
	# Journée et date en très grand (Anton) : clic sur la date = la date au calendrier.
	var caption: Label
	if cote_a_cote: caption = _anton(card, x_badge + badge_w + 16, base_journee, texte_journee, t_journee, Color(encre, .86))
	else: caption = _anton(card, centre, base_journee, texte_journee, t_journee, Color(encre, .86), largeur_centre, HORIZONTAL_ALIGNMENT_CENTER)
	caption.name = "OfficeFixtureCaption"
	Office.describe_fixture(caption, match_label + " · " + location)
	var fin_ligne := x_badge + badge_w + 16 + _largeur_anton(texte_journee, t_journee) if cote_a_cote else centre + badge_w / 2.0
	if not amical and P.is_derby(model): D.derby_chip(card, Rect2(fin_ligne + 12, haut + 6, 98, 30))
	var taille_date := _taille_date_max(grande, _taille_anton(grande, roundi(104 * k), 56, largeur_centre), base_date, bas_lignes + ECART_LIGNES)
	var date := _anton(card, centre, base_date, grande, taille_date, encre, largeur_centre, HORIZONTAL_ALIGNMENT_CENTER)
	date.name = "OfficeFixtureDate"
	date.tooltip_text = P.fixture_date(next, true) + " · " + competition
	if not amical: _label_reading(app, card, date, Office.date_reading_target(app, next), "OfficeNextDate", date.tooltip_text)
	# Heure, domicile / extérieur / neutre, stade : pilules sombres (lisibles sur toutes les couleurs de club).
	var pilules: Array = []
	var heure := str(next.get("kickoffLocal", ""))
	if not heure.is_empty(): pilules.append(["clock", heure + (" (heure locale)" if next.get("timezone") == "Europe/London" else ""), "OfficeFixtureKickoff"])
	pilules.append([C.fixture_location_icon(P.fixture_location_kind(next, own)), location, "OfficeFixtureLocation"])
	var terrain := P.fixture_venue(next, false)
	if not terrain.is_empty(): pilules.append(["globe", terrain, "OfficeFixtureVenue"])
	_rangee_pilules(card, pilules, centre, 246 * k, ph, largeur_centre)
	# J-x, feuille de match, préparation, dossier adverse.
	var aujourd := str(model.get("meta", {}).get("calendarToday", ""))
	var jours := ReboursMatch.jours(aujourd, date_iso) if not aujourd.is_empty() else -1
	var valide: bool = model.get("selection", {}).get("valid", false)
	var actions: Array = []
	if jours >= 0: actions.append(["jx", 92.0])
	# Feuille de match : icône et mot (« Feuille »), jamais un signe seul.
	if not amical:
		actions.append(["feuille", 28.0 + 8.0 + _largeur("Feuille", 20, C.font(700)) + 40.0])
		actions.append(["preparer", 300.0])
		actions.append(["dossier", 290.0])
	var total := 0.0
	for a: Array in actions: total += float(a[1])
	total += 14.0 * (actions.size() - 1)
	var x := centre - total / 2.0
	var y := minf(246 * k + ph + 20 * k, haut_utile - marge_bas - ah)
	for a: Array in actions:
		var large := float(a[1])
		match str(a[0]):
			"jx":
				D.rect(card, Rect2(x, y, large, ah), Color(Charte.NUIT, .55), 8)
				var jx := _anton(card, x + large / 2.0, y + ah / 2.0 + 12, ReboursMatch.texte(jours), 30, Charte.IVOIRE, large, HORIZONTAL_ALIGNMENT_CENTER)
				jx.name = "OfficeFixtureCountdown"
				jx.tooltip_text = compte_a_rebours(app, next).capitalize()
				jx.mouse_filter = Control.MOUSE_FILTER_PASS
			"feuille":
				# Feuille de match : coche verte si complète, sinon alerte ; clic = composition (les 23).
				D.rect(card, Rect2(x, y, large, ah), Color(Charte.NUIT, .55), 27)
				var signe := C.icon("check" if valide else "warning", 28, Charte.V if valide else Charte.INTENSIF)
				card.add_child(signe)
				D.place(signe, Rect2(x + 20, y + ah / 2.0 - 14, 28, 28))
				D.text(card, x + 56, y + ah / 2.0 + 7, "Feuille", 20, Charte.V if valide else Charte.INTENSIF, 700, large - 60).name = "OfficeSelectionLabel"
				_zone_simple(card, Rect2(x, y, large, ah), func(): app._navigate("Composition"), "OfficeSelectionAction", "Feuille de match complète" if valide else "Feuille de match à préparer")
			"preparer":
				D.rect(card, Rect2(x, y, large, ah), Color(Charte.NUIT, .55), 27)
				_contour_clair(_principal(card, Rect2(x, y, large, ah), _libelle_preparer(app), func(): app._navigate("Préparation"), "OfficePreparationAction", _accent(app), ""))
			"dossier":
				D.rect(card, Rect2(x, y, large, ah), Color(Charte.NUIT, .55), 27)
				_contour_clair(_principal(card, Rect2(x, y, large, ah), "Dossier adverse", func(): _dossier_adverse(app, adversaire), "OfficeOpponentFileAction", _accent(app), ""))
		x += large + 14.0
	# Les deux clubs : grand écusson (initiales gardées), nom en Anton sans troncature, rang · points · forme.
	for cote in 2:
		var club: Dictionary = home if cote == 0 else away
		var cle := "Home" if cote == 0 else "Away"
		var cx := 24.0 + BLOC_CLUB / 2.0 if cote == 0 else w - 24.0 - BLOC_CLUB / 2.0
		var cible := Office.club_reading_target(app, club)
		_crest(card, club, Rect2(cx - 85 * k, 22 * k, 170 * k, 170 * k))
		Office.reading_overlay(app, card, Rect2(cx - 85 * k, 22 * k, 170 * k, 170 * k), cible, "OfficeNext%sClubCrest" % cle, G.club_name(club))
		var nom_texte := G.club_name(club).to_upper()
		var nom := _anton(card, cx, 262 * k, nom_texte, _taille_anton(nom_texte, roundi(60 * k), 26, BLOC_CLUB), encre, BLOC_CLUB, HORIZONTAL_ALIGNMENT_CENTER)
		_label_reading(app, card, nom, cible, "OfficeNext%sClubName" % cle, nom_texte)
		if not amical: _rang_forme(card, app, club, cx, 282 * k)
	_bande_forme(card, app, next, home, away, w)

## « Préparer le match », ou le nom de la barre le jour de match (« PRÉPARATION », #1416) ; hôte sans barre : le libellé fixe.
static func _libelle_preparer(app: Control) -> String:
	return app.match_day_caption("Préparer le match").trim_suffix("  →") if app.has_method("match_day_caption") else "Préparer le match"

## Pilule sombre « 3e · 16 pts · ●●●●● » sous le nom d'un club (rang, points, cinq derniers résultats) ; clic = classement.
static func _rang_forme(card: Control, app: Control, club: Dictionary, cx: float, y: float) -> void:
	var ligne := _ligne_club(app.model, club.get("id"))
	var source: Dictionary = club if club.has("rank") and club.has("points") else ligne
	var forme: Array = ligne.get("form", []) if ligne.get("form") is Array else []
	forme = forme.slice(maxi(0, forme.size() - 5))
	var rang := ""
	var points := ""
	if source.has("rank") and source.has("points"):
		rang = _ordinal(source.rank) if P.standings_open(source) else "—"
		points = "%s pts" % G.n(source.points)
	if rang.is_empty() and forme.is_empty(): return
	var l_rang := _largeur_anton(rang, 34) if not rang.is_empty() else 0.0
	var l_points := _largeur(points, 20, C.font(700)) if not points.is_empty() else 0.0
	var largeur := 48.0 + (l_rang + 10.0 + l_points if not rang.is_empty() else 0.0) + (18.0 + forme.size() * 34.0 - 4.0 if not forme.is_empty() else 0.0)
	var x := cx - largeur / 2.0
	var rh := atteinte(48.0 * fixture_h / float(FIXTURE_H))
	D.rect(card, Rect2(x, y, largeur, rh), Color(Charte.NUIT, .55), 8)
	var cx2 := x + 24.0
	if not rang.is_empty():
		_anton(card, cx2, y + rh / 2.0 + 14, rang, 34, Charte.IVOIRE, l_rang + 4)
		cx2 += l_rang + 10.0
		D.text(card, cx2, y + rh / 2.0 + 10, points, 20, Charte.IVOIRE_2, 700, l_points + 4)
		cx2 += l_points + 18.0
	for i in forme.size(): _pastille_pleine(card, cx2 + i * 34.0, y + rh / 2.0 - 13, str(forme[i]))
	_zone_simple(card, Rect2(x, y, largeur, rh), func(): Office.open_current_standings(app), "OfficeFixtureRank_" + G.n(club.get("id", "")).validate_node_name(), "Classement · " + G.club_name(club))

# ---- Bande du bas : nos 5 derniers, dernier duel, leurs 5 derniers -------------------------------------------------

static func _bande_forme(card: Panel, app: Control, next: Dictionary, home: Dictionary, away: Dictionary, w: int) -> void:
	var model: Dictionary = app.model
	var own: Variant = model.get("club", {}).get("id")
	if forme_vide: return
	var fh := _forme_h()
	var y0 := carte_h() - fh
	var bande := D.rect(card, Rect2(0, y0, w, fh), Color(Charte.NUIT, .5))
	bande.name = "OfficeFaceAFace"
	var avant: Dictionary = model.get("clubLife", {}).get("avantMatch") if model.get("clubLife", {}).get("avantMatch") is Dictionary else {}
	var formes: Array = avant.get("formeMatchs", []) if avant.get("formeMatchs") is Array else []
	for cote in 2:
		var club: Dictionary = home if cote == 0 else away
		var nous: bool = club.get("id") == own
		var gauche := cote == 0
		var resultats := _nos_resultats(model) if nous else _leurs_resultats(model, formes, club, next)
		# Aucun résultat de ce côté : ni étiquette ni vignette.
		if resultats.is_empty(): continue
		# Vignettes à la largeur de leur contenu (corps minimal compris) ; sans place (petite fenêtre), les plus anciennes
		# s'effacent (trois au moins de chaque côté).
		var vw := _largeur_vignette(resultats)
		# Cinq vignettes tiennent entre l'étiquette et le dernier duel, même avec des scores à cinq signes (« 34-21 »).
		var pas := vw + 6.0
		resultats = resultats.slice(maxi(0, resultats.size() - maxi(3, int((w / 2.0 - 140.0 - 130.0 + 6.0) / pas))))
		# L'étiquette dit le nombre de résultats réellement montrés (« NOS 4 DERNIERS » après quatre matchs).
		var n := resultats.size()
		var mots := (["NOTRE", "DERNIER"] if nous else ["LEUR", "DERNIER"]) if n == 1 else ["NOS %d" % n if nous else "LEURS %d" % n, "DERNIERS"]
		for i in 2:
			var etiquette := _anton(card, 32.0 if gauche else w - 32.0, y0 + fh / 2.0 - 2.0 + i * maxf(24.0, corps_min() + 2.0), mots[i], 18, Charte.IVOIRE_2, 110, HORIZONTAL_ALIGNMENT_LEFT if gauche else HORIZONTAL_ALIGNMENT_RIGHT)
			etiquette.name = "OfficeFormeTitre%d_%d" % [cote, i]
		var depart := 140.0 if gauche else w - 140.0 - resultats.size() * pas + 6.0
		for i in resultats.size(): _vignette_resultat(card, app, resultats[i], depart + i * pas, y0 + (fh - 52.0) / 2.0, vw)
	_dernier_duel(card, app, avant, w / 2.0, y0)

## Nos cinq derniers matchs joués (calendrier du club), du plus ancien au plus récent.
static func _nos_resultats(model: Dictionary) -> Array:
	var own: Variant = model.get("club", {}).get("id")
	var joues: Array = model.get("calendar", []).filter(func(f: Dictionary): return f.get("played", false) and f.get("score") is Array and f.score.size() == 2)
	var sortie: Array = []
	for f: Dictionary in joues.slice(maxi(0, joues.size() - 5)):
		var cote := 0 if f.get("home", {}).get("id") == own else 1
		var adversaire: Dictionary = f.get("away", {}) if cote == 0 else f.get("home", {})
		var pour := int(f.score[cote])
		var contre := int(f.score[1 - cote])
		var issue := "V" if pour > contre else "D" if pour < contre else "N"
		if pour == contre and f.get("winner") != null: issue = "V" if f.winner == own else "D"
		sortie.append({"fixture": f, "adversaire": adversaire, "issue": issue, "score": "%d-%d" % [pour, contre], "id": str(f.get("id", f.get("date", "")))})
	return sortie

## Leurs cinq derniers (moteur avant-match : adversaire et score) ; à défaut, la forme V/N/D du classement seule.
static func _leurs_resultats(model: Dictionary, formes: Array, club: Dictionary, next: Dictionary) -> Array:
	var cote := 0 if next.get("home", {}).get("id") == club.get("id") else 1
	var sortie: Array = []
	var liste: Array = formes[cote] if formes.size() == 2 and formes[cote] is Array else []
	for m: Dictionary in liste:
		var adversaire := _club_par_id(model, m.get("adversaire"))
		var score := "%d-%d" % [int(m.pour), int(m.contre)] if m.has("pour") and m.has("contre") else ""
		sortie.append({"fixture": {"id": str(m.get("fixtureId", "")), "date": m.get("date")}, "adversaire": adversaire, "issue": str(m.get("issue", "")), "score": score, "id": str(m.get("fixtureId", m.get("date", "")))})
	if not sortie.is_empty(): return sortie
	var ligne := _ligne_club(model, club.get("id"))
	var forme: Array = ligne.get("form", []) if ligne.get("form") is Array else []
	for lettre in forme.slice(maxi(0, forme.size() - 5)): sortie.append({"fixture": {}, "adversaire": {}, "issue": str(lettre), "score": "", "id": ""})
	return sortie

## Vignette d'un résultat : petit écusson adverse (sans lettres), pastille V/N/D, score ; écusson -> club, score -> match.
static func _vignette_resultat(card: Panel, app: Control, r: Dictionary, x: float, y: float, vw: float = 140.0) -> void:
	var cle := str(r.id).validate_node_name()
	var adversaire: Dictionary = r.adversaire
	var fond := D.rect(card, Rect2(x, y, vw, 52), Color(Charte.IVOIRE, .07), 8)
	fond.tooltip_text = (G.club_name(adversaire) + " · " if not adversaire.is_empty() else "") + str(r.score)
	var cx := x + 10.0
	if not adversaire.is_empty():
		_ecusson_nu(card, adversaire, Rect2(cx, y + 9, 34, 34))
		if not cle.is_empty():
			var lien := Office.reading_overlay(app, card, Rect2(cx - 8, y, maxf(50.0, C.reach(42.0)), 52), Office.club_reading_target(app, adversaire), "OfficeRecentClubCrest_" + cle, G.club_name(adversaire))
			if lien != null: lien.set_meta("opponent_id", adversaire.get("id"))
		cx += 42.0
	_pastille_pleine(card, cx, y + 13, str(r.issue))
	cx += 36.0
	if not str(r.score).is_empty():
		var score := _anton(card, cx, y + 37, str(r.score), 24, Charte.IVOIRE, x + vw - 4 - cx)
		score.name = "OfficeRecentScore"
		var fixture: Dictionary = r.fixture
		var cible := Office.score_reading_target(app, fixture) if fixture.has("home") else _cible_match(app, str(fixture.get("id", "")))
		Office.reading_overlay(app, card, Rect2(cx - 4, y, x + vw - cx + 4, 52), cible, "OfficeRecentFixture_" + cle, "Rencontre · " + str(r.score))

## Hauteur de la bande des derniers résultats (unités), à l'échelle de la carte, jamais sous une cible de 24 px.
static func _forme_h() -> float:
	if forme_vide: return 0.0
	return _forme_h_pleine()

static func _forme_h_pleine() -> float:
	return maxf(FORME_H * fixture_h / float(FIXTURE_H), atteinte(52.0) + 16.0)

## Échelle verticale minimale du haut de la carte (journée, date, écussons) quand elle cède de la hauteur au classement ;
## sous .7, la date en très grand baisse d'autant pour rester sous la ligne « JOURNÉE … · PROCHAIN MATCH ».
const K_CARTE_MIN := .62
## Hauteur des capitales d'Anton (titre de fiche) rapportée au corps (1776 / 2048, rondes comprises), et des capitales
## accentuées (É, Û : 2254 / 2048).
const CAPITALES_ANTON := .87
const ACCENTS_ANTON := 1.11
## Écart minimal (unités) entre deux lignes du haut de la carte, et plus petite date avant de mettre pastille et journée
## côte à côte.
const ECART_LIGNES := 6.0
const DATE_MIN := 56

## Corps réel (unités) d'un texte de taille `taille`, plancher de 12 px compris.
static func _corps(taille: int) -> float:
	return maxi(C.plancher, C.px(taille)) / C.density

## Plus grande taille (≤ `taille`) de la date posée sur `base` dont le haut (accent compris) reste sous `limite`.
static func _taille_date_max(texte: String, taille: int, base: float, limite: float) -> int:
	var facteur := ACCENTS_ANTON if RegEx.create_from_string("[ÉÈÊËÛÙÔÎÏÀÂ]").search(texte) != null else CAPITALES_ANTON
	var t := taille
	while t > 20 and base - _corps(t) * facteur < limite: t -= 1
	return t

## Carte « sombre » (sans prochain match programmé, semaine exempte, préparation, direct) : hauteur qui loge le titre,
## la date, le lieu et le bouton (244 + 54 + 8), et plus grande montée du contenu quand la carte est plus basse.
const CARTE_SOMBRE_H := 306.0
const CARTE_SOMBRE_MONTEE := 20.0
## Vrai quand la carte du match est la variante sombre (même condition que `_fixture`) ; posé par la composition.
static var sombre := false

static func est_sombre(app: Control) -> bool:
	var next: Dictionary = app.model.next if app.model.get("next") is Dictionary else {}
	return not Office.live_match(app.model).is_empty() or next.is_empty()

## Hauteur minimale (unités) de la carte qui garde l'échelle K_CARTE_MIN (même calcul que `_prochain`), pour céder de
## la hauteur au classement sans rien serrer de plus.
static func fixture_h_min() -> float:
	if sombre: return CARTE_SOMBRE_H - CARTE_SOMBRE_MONTEE
	var k_page := fixture_h / float(FIXTURE_H)
	var ph := maxf(46 * k_page, atteinte(40))
	var ah := maxf(54 * k_page, atteinte(46))
	var marge_bas := maxf(12.0, 14 * k_page)
	return ceilf(266.0 * K_CARTE_MIN + marge_bas + ah + ph + _forme_h_pleine())

## Hauteur réelle de la carte : sans bande du bas, elle rend sa hauteur à la page.
static func carte_h() -> float:
	return fixture_h - (_forme_h_pleine() if forme_vide else 0.0)

## `fixture_h` qui donne une carte sans bande de cette hauteur (l'inverse de `carte_h`).
static func fixture_h_pour(carte: float) -> float:
	var bande_min := atteinte(52.0) + 16.0
	var h := carte / (1.0 - FORME_H / float(FIXTURE_H))
	return h if FORME_H * h / float(FIXTURE_H) >= bande_min else carte + bande_min

## Vrai si la bande du bas n'aurait rien à montrer : ni résultat de l'un ou l'autre club, ni dernier duel (direct, semaine
## exempte : pas de bande non plus, la carte garde alors sa hauteur normale).
static func bande_vide(app: Control) -> bool:
	var model: Dictionary = app.model
	var next: Dictionary = model.next if model.get("next") is Dictionary else {}
	if not Office.live_match(model).is_empty(): return false
	if not Amicaux.prochain(model).is_empty(): return true
	if next.is_empty(): return false
	var own: Variant = model.get("club", {}).get("id")
	var avant: Dictionary = model.get("clubLife", {}).get("avantMatch") if model.get("clubLife", {}).get("avantMatch") is Dictionary else {}
	var formes: Array = avant.get("formeMatchs", []) if avant.get("formeMatchs") is Array else []
	for club: Dictionary in [next.get("home", {}), next.get("away", {})]:
		var nous: bool = club.get("id") == own
		if not (_nos_resultats(model) if nous else _leurs_resultats(model, formes, club, next)).is_empty(): return false
	return _duel_donnees(avant).is_empty()

## Largeur d'une vignette de résultat : écusson, pastille, score le plus large au corps réel.
static func _largeur_vignette(resultats: Array) -> float:
	var score := 0.0
	for r: Dictionary in resultats: score = maxf(score, _largeur_anton(str(r.score), 24))
	return maxf(132.0, 8.0 + 42.0 + 36.0 + score + 8.0)

static func _cible_match(app: Control, id: String) -> Dictionary:
	if id.is_empty(): return {}
	var cible := {"kind": "fixture", "id": id}
	return cible if Office.reading_available(app, cible) else {}

## Dernier face-à-face (avant-match du moteur) : issue, score de notre point de vue, date ; rien s'il n'y en a pas.
static func _duel_donnees(avant: Dictionary) -> Dictionary:
	var conf: Dictionary = avant.get("confrontations", {}) if avant.get("confrontations") is Dictionary else {}
	var derniers: Array = conf.get("derniers", []) if conf.get("derniers") is Array else []
	if derniers.is_empty(): return {}
	var d: Dictionary = derniers[0]
	var issue := str(d.get("issue", ""))
	var pour := -1
	var contre := -1
	if d.has("pour") and d.has("contre"):
		pour = int(d.pour)
		contre = int(d.contre)
	elif d.get("score") is Array and d.score.size() == 2:
		var a := int(d.score[0])
		var b := int(d.score[1])
		if d.get("neutre", false): pour = maxi(a, b) if issue == "V" else mini(a, b)
		elif d.get("domicile", false): pour = a
		else: pour = b
		contre = a + b - pour
	if pour < 0: return {}
	return {"d": d, "issue": issue, "pour": pour, "contre": contre}

static func _dernier_duel(card: Panel, app: Control, avant: Dictionary, cx: float, y0: float) -> void:
	var donnees := _duel_donnees(avant)
	if donnees.is_empty(): return
	var d: Dictionary = donnees.d
	var issue: String = donnees.issue
	var pour: int = donnees.pour
	var contre: int = donnees.contre
	var titre := _anton(card, cx, y0 + 36, "DERNIER DUEL", 18, Charte.IVOIRE_2, 300, HORIZONTAL_ALIGNMENT_CENTER)
	titre.name = "OfficeLastDuelTitle"
	var score := "%d-%d" % [pour, contre]
	var quand := _mois_annee(str(d.get("date", "")))
	var l_score := _largeur_anton(score, 30)
	var l_quand := _largeur(quand, 18) if not quand.is_empty() else 0.0
	var largeur := 36.0 + l_score + (12.0 + l_quand if not quand.is_empty() else 0.0)
	var x := cx - largeur / 2.0
	_pastille_pleine(card, x, y0 + 52, issue)
	var s := _anton(card, x + 36, y0 + 77, score, 30, Charte.IVOIRE, l_score + 4)
	s.name = "OfficeLastDuelScore"
	Office.reading_overlay(app, card, Rect2(x - 4, y0 + 44, 36 + l_score + 8, 48), _cible_match(app, str(d.get("fixtureId", ""))), "OfficeLastDuelFixture", "Dernier duel · " + score)
	if not quand.is_empty():
		var date := D.text(card, x + 36 + l_score + 12, y0 + 75, quand, 18, Charte.IVOIRE_2, 500, l_quand + 4, HORIZONTAL_ALIGNMENT_LEFT, true)
		date.name = "OfficeLastDuelDate"
		_label_reading(app, card, date, Office.date_reading_target(app, {"date": str(d.get("date", ""))}), "OfficeLastDuelDateLink", quand)

# ---- Petites aides de la carte -------------------------------------------------------------------------------------

## Texte en Anton posé sur sa ligne de base (comme D.text), sans points de suspension : la taille est choisie avant.
static func _anton(parent: Node, x: float, baseline: float, texte: String, taille: int, couleur: Color, largeur: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = texte
	var pixels := maxi(C.plancher, C.px(taille))
	var police: Font = Charte.TITRE_FICHE
	label.add_theme_font_override("font", police)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", couleur)
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mesure := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x / C.density
	# Marge de quelques pixels : la taille minimale du Label dépasse parfois la mesure de la police (arrondis).
	var large := maxf(largeur, mesure + 6.0 / C.density) if largeur > 0 else mesure + 6.0 / C.density
	var gauche := x - large if align == HORIZONTAL_ALIGNMENT_RIGHT else x - large / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else x
	parent.add_child(label)
	label.position = Vector2(C.px(gauche), C.px(baseline) - police.get_ascent(pixels))
	label.size = Vector2(C.px(large), police.get_height(pixels))
	# Le Label ne descend pas sous sa largeur minimale : s'il la dépasse, il déborde du côté opposé à l'ancrage
	# (étiquette alignée à droite coupée par le bord de la carte) ; on recale alors le bord d'ancrage.
	var minimum := label.get_combined_minimum_size().x
	if minimum > label.size.x:
		label.position.x -= (minimum - label.size.x) * (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else .5 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
		label.size.x = minimum
	label.tooltip_text = texte
	return label

static func _largeur_anton(texte: String, taille: int) -> float:
	return Charte.TITRE_FICHE.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Plus grande taille (≤ `taille`, ≥ `mini`) à laquelle `texte` tient dans `largeur` unités.
static func _taille_anton(texte: String, taille: int, mini: int, largeur: float) -> int:
	var t := taille
	while t > mini and _largeur_anton(texte, t) > largeur: t -= 1
	return t

## « SAM. 24 OCT. » depuis « AAAA-MM-JJ ».
static func _date_affiche(iso: String) -> String:
	var parts := iso.substr(0, 10).split("-")
	if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return ""
	var unix := Time.get_unix_time_from_datetime_string(iso.substr(0, 10) + "T12:00:00")
	var jour: int = Time.get_datetime_dict_from_unix_time(unix).weekday
	return "%s %d %s" % [JOURS_COURTS[jour], int(parts[2]), MOIS_COURTS[clampi(int(parts[1]) - 1, 0, 11)]]

## « avr. 2026 ».
static func _mois_annee(iso: String) -> String:
	var parts := iso.substr(0, 10).split("-")
	if parts.size() != 3 or not parts[1].is_valid_int(): return ""
	return "%s %s" % [MOIS_MINUSCULES[clampi(int(parts[1]) - 1, 0, 11)], parts[0]]

static func _ordinal(rang: Variant) -> String:
	var r := G.n(rang)
	return r + ("er" if r == "1" else "e")

## Club d'un identifiant, cherché dans les classements publiés (ligues suivies et coupes), puis dans notre calendrier.
static func _club_par_id(model: Dictionary, id: Variant) -> Dictionary:
	if id == null: return {}
	var cle := G.n(id)
	for league: Dictionary in model.get("leagues", []):
		for row: Dictionary in league.get("rows", []):
			if G.n(row.get("id", "")) == cle: return row
	for f: Dictionary in model.get("calendar", []):
		for side: String in ["home", "away"]:
			if f.get(side) is Dictionary and G.n(f[side].get("id", "")) == cle: return f[side]
	return {}

## Écusson sans initiales (couleurs seules), pour les écussons de moins de ~140 px.
static func _ecusson_nu(parent: Node, club: Dictionary, rectangle: Rect2) -> void:
	var image := G.crest(club, C.px(rectangle.size.x), 9999.0)
	parent.add_child(image)
	D.place(image, rectangle)

## Pilules sombres centrées sur `cx` (icône + texte crème) ; le texte de chaque pilule porte l'id donné.
static func _rangee_pilules(card: Control, pilules: Array, cx: float, y: float, h: float, largeur_max: float) -> void:
	var largeurs: Array[float] = []
	var total := 0.0
	for p: Array in pilules:
		var l := 58.0 + _largeur(str(p[1]), 24) + 24.0
		largeurs.append(l)
		total += l
	total += 12.0 * (pilules.size() - 1)
	var echelle := minf(1.0, largeur_max / total) if total > 0 else 1.0
	var x := cx - total * echelle / 2.0
	for i in pilules.size():
		var p: Array = pilules[i]
		var l := largeurs[i] * echelle
		D.rect(card, Rect2(x, y, l, h), Color(Charte.NUIT, .55), int(h / 2.0))
		var icone := C.icon(str(p[0]), 24, Charte.IVOIRE_2)
		card.add_child(icone)
		D.place(icone, Rect2(x + 20, y + (h - 24) / 2.0, 24, 24))
		D.text(card, x + 54, y + h / 2.0 + 9, str(p[1]), 24, Charte.IVOIRE, 500, l - 70, HORIZONTAL_ALIGNMENT_LEFT, true).name = str(p[2])
		x += l + 12.0

## Bouton transparent sur une zone de la carte : clic direct, léger voile au survol.
static func _zone_simple(parent: Control, rectangle: Rect2, action: Callable, id: String, aide: String) -> Button:
	# Cible d'au moins 24 px réels en petite fenêtre (agrandie autour de son centre).
	var bouton := Link.styled_button(parent, C.reach_rect(rectangle), "", 20, Charte.IVOIRE, id)
	for etat in ["hover", "pressed"]:
		var style := bouton.get_theme_stylebox(etat) as StyleBoxFlat
		if style != null: style.bg_color = Color(Charte.IVOIRE, .08)
	bouton.pressed.connect(action)
	bouton.tooltip_text = aide
	bouton.accessibility_name = aide
	return bouton

## Pastille V / N / D pleine (lettre sombre sur la couleur du résultat) : lisible sur toutes les couleurs de club.
static func _pastille_pleine(parent: Control, x: float, y: float, lettre: String, taille: float = 26.0) -> void:
	var couleur: Color = Charte.PERTE if lettre == "D" else Charte.N if lettre == "N" else Charte.V
	var rond := D.rect(parent, Rect2(x, y, taille, taille), couleur, int(taille / 2.0))
	rond.name = "OfficeFormePastille"
	rond.tooltip_text = {"V": "Victoire", "N": "Nul", "D": "Défaite"}.get(lettre, lettre)
	D.text(rond, taille / 2.0, taille / 2.0 + 6, lettre, 16, Charte.NUIT, 800, taille, HORIZONTAL_ALIGNMENT_CENTER)

## Pilule à contour crème (et non `LINE`) : lisible sur le fond aux couleurs du club ; jamais un aplat.
static func _contour_clair(bouton: Button) -> void:
	for mode in ["normal", "hover", "disabled"]:
		var style := bouton.get_theme_stylebox(mode) as StyleBoxFlat
		if style == null: continue
		style = style.duplicate() as StyleBoxFlat
		style.border_color = Color(Charte.IVOIRE, .8 if mode != "disabled" else .35)
		style.set_border_width_all(maxi(1, C.px(2)))
		if mode == "hover": style.bg_color = Color(Charte.IVOIRE, .12)
		bouton.add_theme_stylebox_override(mode, style)
	# Marges verticales nulles (tous les états) : la hauteur minimale du bouton reste celle du texte, il garde la hauteur
	# réservée dans la carte au lieu de grandir vers la bande des résultats.
	for mode in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var style := bouton.get_theme_stylebox(mode) as StyleBoxFlat
		if style == null: continue
		style = style.duplicate() as StyleBoxFlat
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		bouton.add_theme_stylebox_override(mode, style)
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER

## « Dossier adverse » : le rapport d'analyse de la Préparation ; sans Préparation, la fiche du club adverse.
static func _dossier_adverse(app: Control, adversaire: Dictionary) -> void:
	if app.get("management_ui") is Dictionary and app.has_method("_navigate"):
		load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(app, "adversaire")
		return
	var cible := Office.club_reading_target(app, adversaire)
	if not cible.is_empty(): app.navigation_controller.open_entity(cible)

## États sans « prochain match » (semaine exempte, préparation, intersaison) : texte sous le bandeau.
static func _sans_prochain(card: Panel, body: Control, app: Control) -> void:
	var japan := SeasonPreparation.is_japan(app.model.meta)
	var preparation := SeasonPreparation.data(app.model.meta)
	var upcoming := P.next_nationale_fixture(app.model)
	var scheduled := P.next_scheduled_fixture(app.model)
	if not upcoming.is_empty():
		D.chip(body, Rect2(24, 22, 281, 29), "SEMAINE EXEMPTE", Charte.IVOIRE)
		var opponent := D.text(body, 27, 121, Office.scheduled_opponent(app, upcoming), 51, Charte.IVOIRE, 800, 645)
		opponent.name = "UpcomingOpponent"
		var timing := D.text(body, 27, 183, "Prochain match · " + Office.scheduled_when(app, upcoming), 27, Charte.IVOIRE, 600, 645)
		timing.name = "UpcomingWhen"
		_scheduled_reading(app, body, upcoming, opponent, timing)
		var venue := Office.scheduled_venue(app, upcoming)
		if not venue.is_empty(): D.text(body, 27, 223, "Lieu · " + venue, 21, Charte.IVOIRE_2, 400, 645, HORIZONTAL_ALIGNMENT_LEFT, true)
	elif preparation.is_empty() and not scheduled.is_empty():
		D.text(body, 27, 45, "PROCHAINE RENCONTRE", 22, Charte.IVOIRE, 700, 640)
		var opponent := D.text(body, 27, 115, Office.scheduled_opponent(app, scheduled), 48, Charte.IVOIRE, 800, 645)
		var timing := D.text(body, 27, 169, Office.scheduled_when(app, scheduled), 27, Charte.IVOIRE, 600, 645)
		_scheduled_reading(app, body, scheduled, opponent, timing)
		D.text(body, 27, 210, P.fixture_venue(scheduled), 22, Charte.IVOIRE_2, 400, 645, HORIZONTAL_ALIGNMENT_LEFT, true)
	elif preparation.is_empty():
		D.text(body, 27, 100, "La saison se termine." if app.model.meta.get("canAdvanceSeason", false) else "Le travail continue.", 42, Charte.IVOIRE, 700, 740)
		D.text(body, 27, 156, "Retrouve les résultats et prépare la suite du projet.", 21, Charte.IVOIRE_2, 400, 740, HORIZONTAL_ALIGNMENT_LEFT, true)
	elif SeasonPreparation.is_champ(app.model.meta):
		var fixture := P.next_scheduled_fixture(app.model)
		D.chip(body, Rect2(24, 22, 210, 29), "PRÉPARATION", Charte.IVOIRE)
		if fixture.is_empty():
			D.text(body, 27, 121, "Préparation · " + World.name_for(app.model, "champ"), 58, Charte.IVOIRE, 800, 920)
			D.text(body, 27, 183, World.preparation_note(preparation), 30, Charte.IVOIRE, 600, 720)
		else:
			var opponent := D.text(body, 27, 121, Office.scheduled_opponent(app, fixture), 51, Charte.IVOIRE, 800, 645)
			opponent.name = "UpcomingOpponent"
			var timing := D.text(body, 27, 183, Office.scheduled_when(app, fixture), 27, Charte.IVOIRE, 600, 645)
			timing.name = "UpcomingWhen"
			_scheduled_reading(app, body, fixture, opponent, timing)
			var venue := Office.scheduled_venue(app, fixture)
			if not venue.is_empty(): D.text(body, 27, 223, "Lieu · " + venue, 21, Charte.IVOIRE_2, 400, 645, HORIZONTAL_ALIGNMENT_LEFT, true)
	else:
		D.chip(body, Rect2(24, 22, 322 if japan else 281, 29), World.name_for(app.model, str(app.model.meta.get("leagueId", "srp"))).to_upper(), Charte.IVOIRE)
		D.text(body, 27, 121, "Préparation · " + World.name_for(app.model, str(app.model.meta.get("leagueId", "srp"))), 58, Charte.IVOIRE, 800, 920)
		D.text(body, 27, 183, World.preparation_note(preparation), 30, Charte.IVOIRE, 600, 720)
		D.text(body, 27, 223, "Avance de quatre semaines au plus, jusqu’à la prochaine rencontre.", 21, Charte.IVOIRE_2, 400, 735, HORIZONTAL_ALIGNMENT_LEFT, true)
	_bouton_carte_sombre(body, Rect2(27, 244, 420, 54), app)

## Bouton « Continuer » de la carte sombre : marges verticales réduites pour que la pilule garde la hauteur de son
## rectangle (sinon elle grandit sous le bas de la carte, contour tronqué, aux petites tailles comme en grand).
static func _bouton_carte_sombre(body: Control, rectangle: Rect2, app: Control) -> void:
	var bouton := _principal(body, rectangle, app.primary_text().trim_suffix("  →"), app.primary_action, "OfficePreparationAction", app.accent, app.continue_icon())
	for mode: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := bouton.get_theme_stylebox(mode) as StyleBoxFlat
		if style == null: continue
		style.content_margin_top = C.px(5)
		style.content_margin_bottom = C.px(5)

static func _live_content(body: Control, app: Control, match_info: Dictionary) -> void:
	D.text(body, 27, 28, match_info.heading, 22, Charte.IVOIRE, 700, 400).name = "OfficeLiveHeading"
	if not match_info.location.is_empty():
		D.chip(body, Rect2(300, 8, 176, 29), match_info.location, Charte.IVOIRE_2)
	var teams: Array = match_info.teams
	for i in teams.size():
		var team: Dictionary = teams[i]
		var y := 40 + 64 * i
		_crest(body, team, Rect2(27, y, 54, 54))
		D.text(body, 99, y + 38, G.club_name(team), 36, Charte.IVOIRE, 800, 548)
	D.text(body, 27, 200, match_info.score, 40, Charte.IVOIRE, 800, 158).name = "OfficeLiveScore"
	D.text(body, 188, 198, match_info.state, 24, Charte.IVOIRE, 650, 490).name = "OfficeLiveState"
	if not match_info.detail.is_empty():
		D.text(body, 27, 232, match_info.detail, 21, Charte.IVOIRE_2, 400, 638, HORIZONTAL_ALIGNMENT_LEFT, true).name = "OfficeLiveFixtureDetail"
	_bouton_carte_sombre(body, Rect2(27, 244, 358, 54), app)
	var review := _lien(body, 410, 255, "Revoir le match →", func(): app._navigate("Match"), "OfficeMatchReviewAction", 21)
	review.visible = match_info.finished
