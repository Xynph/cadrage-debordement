extends RefCounted
## Prochain match encore loin (avant-saison, trêve) : l'affiche des deux clubs avec son compte à rebours, les amicaux de la
## reprise et la suite du calendrier. Sert à la Préparation (« Dossier adverse » avant la semaine du match) et à la
## Composition (« Face à … » sans projection du staff). Lecture seule de ce que le joueur voit déjà au Calendrier, au Bureau
## et dans « La reprise » : aucune information du dossier adverse.
## Exemple : `Prochain.affiche(app, page, Rect2(0, 0, 1514, 520), rencontre, "PreparationUnknownOpponent")`.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const Rebours = preload("res://ui/rebours_match.gd")
const Actus = preload("res://ui/immersive08/dans_le_monde_actus.gd")
const Reprise = preload("res://ui/reprise_view.gd")
const RepriseEcran = preload("res://ui/reprise_ecran.gd")
const Socle = preload("res://ui/immersive08/preparation_socle.gd")

const DOMICILE := Color("5fd68f")
const EXTERIEUR := Color("ffb547")

# ---- Lecture du modèle -----------------------------------------------------------------------------------------------

## Le match annoncé : l'amical qui vient, sinon la prochaine rencontre du calendrier.
static func rencontre(app: Control) -> Dictionary:
	return Rebours.rencontre(app.model)

static func _nous(app: Control) -> Variant:
	return app.model.get("club", {}).get("id")

static func _adverse(app: Control, f: Dictionary) -> Dictionary:
	var home: Dictionary = f.get("home", {})
	return f.get("away", {}) if home.get("id") == _nous(app) else home

## Rencontres officielles encore à jouer après `f`, dans l'ordre des dates.
static func suite(app: Control, f: Dictionary, nombre: int) -> Array:
	var aujourdhui := str(app.model.get("meta", {}).get("calendarToday", ""))
	var liste: Array = app.model.get("calendar", []).filter(func(x: Variant):
		return x is Dictionary and not x.get("played", false) and x.get("date") is String and str(x.date) >= aujourdhui and str(x.get("id", "")) != str(f.get("id", "")))
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.date) < str(b.date))
	return liste.slice(0, nombre)

## Derniers matchs officiels joués, le plus récent d'abord.
static func joues(app: Control, nombre: int) -> Array:
	var liste: Array = app.model.get("calendar", []).filter(func(x: Variant): return x is Dictionary and x.get("played", false) and x.get("score") is Array and x.get("date") is String)
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.date) > str(b.date))
	return liste.slice(0, nombre)

## Amicaux de la reprise (proposés, arrêtés ou joués), jusqu'au premier match officiel ; [] ensuite.
static func amicaux(app: Control) -> Array:
	if not joues(app, 1).is_empty(): return []
	if Reprise.relevant(app.model):
		var bloc: Variant = app.model.get("clubLife", {}).get("reprise", {}).get("amicaux")
		if bloc is Dictionary and bloc.get("matches") is Array and not (bloc.matches as Array).is_empty(): return bloc.matches
	# La reprise est refermée : les amicaux du calendrier, avec leur score (le nôtre d'abord, comme ci-dessus).
	return Amicaux.liste(app.model).map(func(a: Dictionary):
		var dom := Amicaux.cote_nous(app.model, a) == 0
		var score: Variant = a.get("score")
		if score is Array and not dom: score = [score[1], score[0]]
		return {"date": a.get("date"), "adv": _adverse(app, a).get("id"), "dom": dom, "score": score, "selected": {}})

## Programme des amicaux encore à arrêter par le manager.
static func a_arreter(app: Control) -> bool:
	for d: Variant in app.model.get("clubLife", {}).get("reprise", {}).get("decisions", []):
		if d is Dictionary and str(d.get("key", "")) == "amicaux": return bool(d.get("pending", false)) and bool(d.get("editable", false))
	return false

static func _club(app: Control, id: Variant, nom: String) -> Dictionary:
	var trouve: Variant = Actus.index_clubs(app.model).get(Actus._cle_id(id))
	if trouve is Dictionary: return trouve
	for c: Variant in app.model.get("meta", {}).get("catalogue", []):
		if c is Dictionary and Actus._cle_id(c.get("id")) == Actus._cle_id(id): return c
	return {"id": id, "name": nom}

static func _teinte(club: Dictionary) -> Color:
	return Color.from_string(str(G.identity(club).get("color", club.get("color", ""))), Charte.CLUB)

static func _jour(iso: String, complet: bool = false) -> String:
	if iso.length() < 10: return ""
	return Reprise.day_text(iso.substr(0, 10), complet).replace(" 1 ", " 1er ")

# ---- Briques ---------------------------------------------------------------------------------------------------------

static func _crest(parent: Node, club: Dictionary, zone: Rect2) -> void:
	var cr := G.crest(club, C.px(zone.size.x))
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cr)
	D.place(cr, zone)

static func _large(texte: String, police: Font, taille: int) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / maxf(.01, C.density) + 4.0

## Texte d'une seule ligne, corps réduit jusqu'à tenir dans `place`.
static func _mot(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, place: float, alignement: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, police: Font = Charte.TITRE_EXTRA, mini_corps: int = 17) -> Label:
	while taille > mini_corps and _large(texte, police, taille) > place: taille -= 1
	var l := D.text(parent, x, base, texte, taille, couleur, 800, place, alignement)
	l.add_theme_font_override("font", police)
	# Ligne de base de la police qui dessine (Anton monte plus haut que Barlow).
	var corps := l.get_theme_font_size("font_size")
	l.position.y = C.px(base) - police.get_ascent(corps)
	l.size.y = police.get_height(corps)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func _ouvrir_club(app: Control, club: Dictionary) -> void:
	app.navigation_controller.open_entity({"kind": "club", "id": str(int(club.get("id")))})

static func _club_ouvrable(app: Control, club: Dictionary) -> bool:
	return club.get("id") != null and Link.available(app, "club", str(int(club.get("id"))))

## Fond aux couleurs des deux clubs (à gauche celui qui reçoit).
static func _fond(carte: Control, taille: Vector2, gauche: Color, droite: Color, force: float = .5) -> void:
	var fond := Socle.Degrade.new()
	var base: Color = Charte.PANNEAU
	fond.arrets = [[0.0, base.lerp(gauche, force)], [.38, base.lerp(gauche, .06)], [.62, base.lerp(droite, .06)], [1.0, base.lerp(droite, force)]]
	fond.rayon = float(Charte.RAYON_PANNEAU) * C.density
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(fond)
	D.place(fond, Rect2(Vector2.ZERO, taille))

static func lieu(app: Control, f: Dictionary) -> Array:
	match P.fixture_location_kind(f, _nous(app)):
		"home": return ["À domicile", "home", DOMICILE]
		"neutral": return ["Terrain neutre", "flag", Charte.IVOIRE]
	return ["À l’extérieur", "bus", EXTERIEUR]

static func _large_pastille(texte: String, icone: String, taille: int) -> float:
	return 26.0 + R.largeur(texte, taille) + (float(taille) + 9.0 if not icone.is_empty() else 0.0)

# ---- L'affiche -------------------------------------------------------------------------------------------------------

## Grande affiche : écussons et noms des deux clubs (clic : leur fiche), compétition, jours restants, date, heure et stade.
static func affiche(app: Control, parent: Control, zone: Rect2, f: Dictionary, id: String, id_adverse: String = "") -> Panel:
	var carte := D.rect(parent, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = id
	var w := zone.size.x
	var h := zone.size.y
	var home: Dictionary = f.get("home", {})
	var away: Dictionary = f.get("away", {})
	_fond(carte, zone.size, _teinte(home), _teinte(away))
	var bloc := w * .33
	var cote := minf(h * .46, bloc * .5)
	var haut := h * .14
	for k in 2:
		var club: Dictionary = home if k == 0 else away
		var eux: bool = club.get("id") != _nous(app)
		var cx := bloc / 2.0 + 12.0 if k == 0 else w - bloc / 2.0 - 12.0
		var ecusson := Rect2(cx - cote / 2.0, haut, cote, cote * 1.07)
		if _club_ouvrable(app, club): _zone(carte, ecusson.grow(8), func(): _ouvrir_club(app, club), id + ("Eux" if eux else "Nous"), "Ouvrir la fiche · " + G.club_name(club))
		_crest(carte, club, ecusson)
		var nom := G.club_name(club).to_upper()
		var corps := 46
		while corps > 24 and _large(nom, Charte.TITRE_EXTRA, corps) + 30.0 > bloc - 16.0: corps -= 1
		var base := haut + cote * 1.07 + 20.0
		var lien := Link.name_link(app, carte, C.reach_rect(Rect2(cx - (bloc - 16) / 2.0, base, bloc - 16, 60)), "club", str(int(club.get("id", -1))) if club.get("id") != null else "", nom, corps, Charte.IVOIRE, id_adverse if eux and not id_adverse.is_empty() else id + ("NomEux" if eux else "NomNous"))
		lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
		if lien is Button: (lien as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
		else: (lien as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Rang et points une fois le classement ouvert.
		if not Amicaux.hors_championnat(f) and P.standings_open(club) and P.rank_ordinal(club) != "—":
			var rang := "%s · %d pts" % [P.rank_ordinal(club), int(club.get("points", 0))]
			R.pastille(carte, cx - _large_pastille(rang, "", 19) / 2.0, base + 84, rang, Charte.IVOIRE, "", id + ("RangEux" if eux else "RangNous"), 19)
	var milieu := w / 2.0
	var centre := w - 2.0 * bloc - 24.0
	# Compétition et journée.
	var ligue := str(f.get("competitionId", f.get("leagueId", "")))
	var couleur: Color = Actus.couleur(ligue) if not Amicaux.est(f) else EXTERIEUR
	var titre := str(f.get("label", ""))
	_mot(carte, milieu, h * .145, titre.to_upper(), 24, couleur, centre + 40, HORIZONTAL_ALIGNMENT_CENTER, Charte.TITRE_EXTRA, 15).name = id + "Competition"
	# Compte à rebours.
	var date := str(f.get("date", ""))
	var jours := Rebours.jours(str(app.model.get("meta", {}).get("calendarToday", "")), date)
	var grand := roundi(h * .34)
	if jours > 0:
		var nombre := _mot(carte, milieu, h * .485, str(jours), grand, Charte.IVOIRE, centre, HORIZONTAL_ALIGNMENT_CENTER, Charte.TITRE_FICHE)
		nombre.name = id + "Jours"
		_mot(carte, milieu, h * .585, "JOUR" if jours == 1 else "JOURS", 30, Charte.IVOIRE_2, centre, HORIZONTAL_ALIGNMENT_CENTER)
	elif jours == 0:
		_mot(carte, milieu, h * .5, "AUJOURD’HUI", roundi(h * .2), Charte.IVOIRE, centre, HORIZONTAL_ALIGNMENT_CENTER, Charte.TITRE_FICHE).name = id + "Jours"
	var quand := _jour(date, true)
	quand = quand.left(1).to_upper() + quand.substr(1)
	var heure := str(f.get("kickoffLocal", ""))
	if not heure.is_empty(): quand += " · " + heure
	_mot(carte, milieu, h * .71, quand, 30, Charte.IVOIRE, centre + 30, HORIZONTAL_ALIGNMENT_CENTER).name = id + "Date"
	var ou := lieu(app, f)
	var large := _large_pastille(ou[0], ou[1], 20)
	R.pastille(carte, milieu - large / 2.0, h * .795, ou[0], ou[2], ou[1], id + "Lieu", 20)
	var stade := P.fixture_venue(f, false)
	if not stade.is_empty(): _mot(carte, milieu, h * .875, stade, 21, Charte.IVOIRE_2, centre, HORIZONTAL_ALIGNMENT_CENTER, C.font(700)).name = id + "Stade"
	return carte

static func _zone(parent: Control, zone: Rect2, action: Callable, id: String, aide: String) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat in ["normal", "pressed", "disabled"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	bouton.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .08), Color.TRANSPARENT, 14, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, 14, 0)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.tooltip_text = aide
	bouton.accessibility_name = aide
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton

# ---- Les amicaux et la suite -----------------------------------------------------------------------------------------

## Rangée de cartes des amicaux dans `zone` ; clic : « La reprise ». Date, écusson, nom, terrain, puis le niveau estimé par le
## staff, ou le score une fois joué.
static func cartes_amicaux(app: Control, parent: Control, zone: Rect2, ouvrir: Callable, par_ligne: int = 4) -> void:
	var liste := amicaux(app)
	if liste.is_empty(): return
	var ecart := 14.0
	var colonnes := mini(liste.size(), par_ligne)
	var rangs := ceili(liste.size() / float(colonnes))
	var large := (zone.size.x - ecart * (colonnes - 1)) / colonnes
	var haut := (zone.size.y - ecart * (rangs - 1)) / rangs
	var aujourdhui := str(app.model.get("meta", {}).get("calendarToday", ""))
	for i in liste.size():
		var m: Dictionary = liste[i]
		var choix: Dictionary = m.get("selected", {})
		var club := _club(app, choix.get("adv", m.get("adv")), str(choix.get("name", "")))
		var dom := bool(choix.get("dom", m.get("dom", false)))
		var carte := D.rect(parent, Rect2(zone.position.x + (i % colonnes) * (large + ecart), zone.position.y + (i / colonnes) * (haut + ecart), large, haut), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "ProchainAmical%d" % i
		_fond(carte, Vector2(large, haut), _teinte(club), Charte.PANNEAU, .42)
		var score: Variant = m.get("score")
		var bas: Array = []
		if score is Array:
			var ecart_score := int(score[0]) - int(score[1])
			bas = ["%s %d - %d" % ["Victoire" if ecart_score > 0 else "Défaite" if ecart_score < 0 else "Nul", int(score[0]), int(score[1])], DOMICILE if ecart_score > 0 else R.ROUGE if ecart_score < 0 else Charte.IVOIRE]
		else:
			var niveau: Array = RepriseEcran.NIVEAUX[clampi(int(choix.get("level", 0)), -2, 2) + 2]
			if choix.has("level"): bas = ["%s  %s" % [niveau[0], niveau[1]], niveau[2]]
		var jour := _jour(str(m.get("date", "")), true)
		if not score is Array: jour += " · " + Rebours.texte(Rebours.jours(aujourdhui, str(m.get("date", ""))))
		carte_match(carte, Vector2(large, haut), club, jour, dom, bas)
		_zone(carte, Rect2(Vector2.ZERO, Vector2(large, haut)), ouvrir, "ProchainAmicalLien%d" % i, "La reprise · amical contre " + G.club_name(club))

## Rangée de cartes des prochaines rencontres officielles ; clic : le calendrier.
static func cartes_suite(app: Control, parent: Control, zone: Rect2, liste: Array) -> void:
	var ecart := 14.0
	var large := (zone.size.x - ecart * (liste.size() - 1)) / maxf(1.0, liste.size())
	for i in liste.size():
		var f: Dictionary = liste[i]
		var club := _adverse(app, f)
		var carte := D.rect(parent, Rect2(zone.position.x + i * (large + ecart), zone.position.y, large, zone.size.y), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "ProchainCarte%d" % i
		_fond(carte, Vector2(large, zone.size.y), _teinte(club), Charte.PANNEAU, .42)
		var etape := str(f.get("label", "")).get_slice(" · ", str(f.get("label", "")).get_slice_count(" · ") - 1)
		carte_match(carte, Vector2(large, zone.size.y), club, _jour(str(f.date), true), P.fixture_location_kind(f, _nous(app)) != "away", [etape, Actus.couleur(str(f.get("competitionId", "")))])
		_zone(carte, Rect2(Vector2.ZERO, Vector2(large, zone.size.y)), func(): app._navigate("Calendrier"), "ProchainCarteLien%d" % i, "%s · %s" % [str(f.get("label", "")), G.club_name(club)])

## Contenu d'une carte de match : écusson à gauche ; date, nom, terrain et une pastille à droite.
static func carte_match(carte: Control, taille: Vector2, club: Dictionary, jour: String, dom: bool, bas: Array) -> void:
	var terrain := "Domicile" if dom else "Extérieur"
	var lieu_couleur := DOMICILE if dom else EXTERIEUR
	jour = jour.left(1).to_upper() + jour.substr(1)
	# Carte haute (fenêtre 16:10) : écusson en haut, tout centré.
	if taille.y > 430.0:
		var grand := minf(taille.y * .4, taille.x * .5)
		var m := taille.x / 2.0
		var b := (taille.y - grand * 1.07 - 190.0) / 2.0
		_crest(carte, club, Rect2(m - grand / 2.0, b, grand, grand * 1.07))
		b += grand * 1.07
		_mot(carte, m, b + 48, jour, 24, Charte.IVOIRE_2, taille.x - 28, HORIZONTAL_ALIGNMENT_CENTER, C.font(700))
		_mot(carte, m, b + 92, G.club_name(club).to_upper(), 36, Charte.IVOIRE, taille.x - 28, HORIZONTAL_ALIGNMENT_CENTER)
		R.pastille(carte, m - _large_pastille(terrain, "bus", 19) / 2.0, b + 134, terrain, lieu_couleur, "home" if dom else "bus", "", 19)
		if not bas.is_empty(): R.pastille(carte, m - _large_pastille(bas[0], "", 19) / 2.0, b + 176, bas[0], bas[1], "", "", 19)
		return
	# Carte étroite (panneau de la Composition) : écusson réduit, date courte, le nom garde la place.
	var etroite := taille.x < 420.0
	var bord := 14.0 if etroite else 22.0
	var cote := minf(taille.y * .62, taille.x * (.2 if etroite else .3))
	var nom := G.club_name(club)
	if etroite:
		jour = jour.get_slice(" ", 1) + " " + jour.substr(jour.find(" ", jour.find(" ") + 1) + 1)
		if C.dense(): nom = nom.trim_suffix(" XV").trim_suffix(" Rugby")
	_crest(carte, club, Rect2(bord, (taille.y - cote * 1.07) / 2.0, cote, cote * 1.07))
	var x := bord + cote + bord
	var place := taille.x - x - (6.0 if etroite else 14.0)
	var c := taille.y / 2.0
	# Carte basse : les deux pastilles côte à côte, le bloc reste centré.
	var basse := taille.y < 190.0 and not bas.is_empty() and _large_pastille(terrain, "bus", 18) + 12.0 + _large_pastille(bas[0], "", 18) <= place
	if basse: c += 18.0
	_mot(carte, x, c - 50, jour, 22, Charte.IVOIRE_2, place, HORIZONTAL_ALIGNMENT_LEFT, C.font(700))
	_mot(carte, x, c - 10, nom.to_upper(), 32, Charte.IVOIRE, place)
	R.pastille(carte, x, c + 32, terrain, lieu_couleur, "home" if dom else "bus", "", 18)
	if not bas.is_empty(): R.pastille(carte, x + (_large_pastille(terrain, "bus", 18) + 12.0 if basse else 0.0), c + (32 if basse else 72), bas[0], bas[1], "", "", 18)

## Lignes « la suite du calendrier » : journée, écusson, nom, terrain, date. Clic : le calendrier.
static func lignes_suite(app: Control, parent: Control, zone: Rect2, liste: Array) -> void:
	var pas := zone.size.y / maxf(1.0, liste.size())
	for i in liste.size():
		var f: Dictionary = liste[i]
		var club := _adverse(app, f)
		var ligne := D.rect(parent, Rect2(zone.position.x, zone.position.y + i * pas + 2, zone.size.x, pas - 4), Charte.PANNEAU_2, 12)
		ligne.name = "ProchainSuite%d" % i
		var h := pas - 4.0
		var cote := minf(h - 14.0, 84.0)
		D.rect(ligne, Rect2(0, 0, 6, h), Actus.couleur(str(f.get("competitionId", ""))), 3)
		_crest(ligne, club, Rect2(20, (h - cote * 1.07) / 2.0, cote, cote * 1.07))
		var ou := lieu(app, f)
		var date := str(f.get("date", ""))
		var jour := "%s/%s" % [date.substr(8, 2), date.substr(5, 2)]
		var encre: Color = Charte.IVOIRE
		# Match joué : son score (le nôtre d'abord) à la place de la date, V / N / D dit par le mot.
		var score: Variant = f.get("score")
		if score is Array:
			var k := Amicaux.cote_nous(app.model, f)
			var ecart := int(score[k]) - int(score[1 - k])
			jour = "%s %d-%d" % ["V" if ecart > 0 else "D" if ecart < 0 else "N", int(score[k]), int(score[1 - k])]
			encre = DOMICILE if ecart > 0 else R.ROUGE if ecart < 0 else Charte.IVOIRE
		var droite := zone.size.x - 16.0
		_mot(ligne, droite, h / 2.0 + 9, jour, 26, encre, 120 if score is Array else 90, HORIZONTAL_ALIGNMENT_RIGHT)
		droite -= 122.0 if score is Array else 92.0
		var image := C.icon(str(ou[1]), 26, ou[2])
		ligne.add_child(image)
		D.place(image, Rect2(droite - 26, h / 2.0 - 13, 26, 26))
		var x := 20.0 + cote + 16.0
		_mot(ligne, x, h / 2.0 + 9, G.club_name(club), 26, Charte.IVOIRE, droite - 40.0 - x)
		_zone(ligne, Rect2(0, 0, zone.size.x, h), func(): app._navigate("Calendrier"), "ProchainSuiteLien%d" % i, "%s · %s · %s" % [str(f.get("label", "")), G.club_name(club), ou[0]])
