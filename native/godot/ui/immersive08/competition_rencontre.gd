extends Control
## Page d'une rencontre (Compétitions > un match), maquette « Fiche d'avant-match » choisie par Léo (07/12/2026) :
## deux blasons face à face, puis Face-à-face et Joueurs à suivre (match à jouer) ou Statistiques mesurées (match joué),
## et la colonne de droite des Compétitions (ta place, extrait du classement, calendrier du club).
## L'affiche et les boutons viennent du modèle ; le reste arrive par la lecture moteur `match_sheet` (avant-match.cjs
## `rencontre`), demandée sans occuper le jeu (aucune décision, aucune écriture). `page` : competition_canvas.gd.
const Socle = preload("res://ui/immersive08/competition_socle.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const S = preload("res://ui/data_semantics.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const TenueClub = preload("res://ui/tenue_club.gd")
const Notation = preload("res://ui/notation_staff.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const FicheClub = preload("res://ui/immersive08/club_sheet_canvas.gd")

const LARGEUR := 1500.0
const BAS := 1230.0
const HAUT_AFFICHE := 204.0
const HAUTEUR_AFFICHE := 262.0
const HAUT_ACTIONS := 482.0
const HAUT_LISTES := 550.0
const LARGEUR_DUELS := 736.0
const LARGEUR_NOM_DUEL := 186.0
## Statistiques d'une rencontre jouée : [libellé, couleur, unité]. Les clés sont celles d'avant-match.cjs `mesures`.
const MESURES := {
	"essais": ["Essais", Color("3fd47f"), ""], "transformations": ["Transformations", Color("ff8a3d"), ""],
	"butsPenalite": ["Pénalités réussies", Color("ff8a3d"), ""], "drops": ["Drops", Color("ff8a3d"), ""],
	"possession": ["Possession", Color("4aa8ff"), " %"], "territory": ["Occupation", Color("4aa8ff"), " %"],
	"melees": ["Mêlées gagnées", Color("b48cff"), ""], "touches": ["Touches gagnées", Color("2fd0c0"), ""],
	"penalites": ["Pénalités concédées", Color("d9634f"), ""], "jaunes": ["Cartons jaunes", Color("ffd447"), ""]}
const CATEGORIES := {"buteur": ["", " au but", Color("ff8a3d"), "target"], "franchissements": ["", " franch./m", Color("2fd0c0"), "arrow"],
	"grattages": ["", " grat./m", Color("b48cff"), "shield"], "plaquages": ["", " plaq./m", Color("ffd447"), "shield"], "essais": ["", "", Color("3fd47f"), "ball"]}

var page: Control
var app: Control
var fixture: Dictionary
var data: Dictionary = {}
var identifiant := ""
var clubs: Array = [{}, {}]
var corps: Control

static func construire(owner_page: Control, rencontre: Dictionary) -> void:
	var vue: Control = load("res://ui/immersive08/competition_rencontre.gd").new()
	vue.page = owner_page
	vue.app = owner_page.app
	vue.fixture = rencontre
	vue.name = "CompetitionRencontre"
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owner_page.add_child(vue)
	D.place(vue, Rect2(0, 0, LARGEUR, BAS))
	vue._batir()

# ---- Lecture moteur ----------------------------------------------------------------------------------------------

static func _en_memoire(owner_app: Control) -> Dictionary:
	var moment: String = FicheClub.stamp(owner_app)
	var cache: Variant = owner_app.get_meta("match_sheet_cache", {})
	if not (cache is Dictionary and cache.get("stamp") == moment): cache = {"stamp": moment, "sheets": {}}
	var frais: Variant = owner_app.model.get("matchSheet")
	if frais is Dictionary and frais.has("fixtureId"): cache.sheets[str(frais.fixtureId)] = frais
	owner_app.set_meta("match_sheet_cache", cache)
	return cache.sheets

static func lire(owner_app: Control, id: String) -> Dictionary:
	return _en_memoire(owner_app).get(id, {})

func _demander() -> void:
	var pont: Object = app.get("bridge")
	if pont == null or not pont.has_method("send_discret") or bool(app.get("connection_error")): return
	if not pont.discret_recu.is_connected(_recevoir): pont.discret_recu.connect(_recevoir)
	var cle := "%s|%s" % [identifiant, FicheClub.stamp(app)]
	if str(app.get_meta("match_sheet_requested", "")) == cle and pont.discrets_en_route() > 0: return
	if pont.send_discret("match_sheet", {"fixture": identifiant}): app.set_meta("match_sheet_requested", cle)

func _recevoir(_erreur: String) -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	var lu := lire(app, identifiant)
	if lu.is_empty() or not data.is_empty(): return
	data = lu
	_remplir()

# ---- Construction ------------------------------------------------------------------------------------------------

func _batir() -> void:
	identifiant = str(fixture.get("id", ""))
	clubs = [fixture.get("home", {}), fixture.get("away", {})]
	_entete()
	data = lire(app, identifiant)
	_fil()
	_affiche()
	_actions()
	_remplir()
	_colonne()
	page.content_bottom = BAS
	if data.is_empty(): _demander()

## En-tête commun, au nom de la compétition DU MATCH (et sa journée), quel que soit le classement consulté avant.
func _entete() -> void:
	var competition: String = page._competition_id(fixture)
	var consulte: Dictionary = page.league
	var du_match: Dictionary = {}
	for division: Dictionary in page.leagues:
		if str(division.get("id", "")) == competition: du_match = division
	if du_match.is_empty() and not competition.is_empty(): du_match = {"id": competition, "name": page._competition_name(fixture), "phase": fixture.get("phase", "league")}
	if not du_match.is_empty(): page.league = du_match
	page._header()
	page.league = consulte
	var suite := page.get_node_or_null("CompetitionSubheadRest") as Label
	if suite == null: return
	var tour: Variant = fixture.get("competitionRound")
	var moment: String = "Journée %d" % (int(tour) + 1) if str(fixture.get("phase", "league")) == "league" and (tour is int or tour is float) else page._dated_phase(fixture)
	suite.text = "·  saison %s  ·  %s" % [G.season_label(app.model.meta.get("season", "—")), moment]
	suite.tooltip_text = "%s %s" % [page._league_short(du_match), suite.text]

func _joue() -> bool: return fixture.get("played", false)

## Le sigle « XV » ne passe jamais seul à la ligne (espace insécable).
static func _insecable(nom: String) -> String:
	return nom.replace(" XV", "\u00a0XV")

func _texte(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color, poids: int, largeur: float, align := HORIZONTAL_ALIGNMENT_LEFT, nom := "") -> Label:
	var label := D.text(parent, x, base, valeur, taille, couleur, poids, largeur, align)
	if not nom.is_empty(): label.name = nom
	return label

func _largeur(valeur: String, taille: int, poids: int) -> float:
	return C.font(poids).get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Pastille (fond voilé, texte et icône de la même couleur) ; rend sa largeur.
func _pastille(parent: Node, x: float, y: float, valeur: String, couleur: Color, hauteur := 36.0, icone := "", fond := Color.TRANSPARENT, nom := "") -> float:
	var marge := 28.0 if icone.is_empty() else 54.0
	var largeur := _largeur(valeur, 20, 700) + marge
	var boite := D.rect(parent, Rect2(x, y, largeur, hauteur), fond if fond.a > 0 else Color(couleur, .16), Charte.RAYON_PILULE)
	if not nom.is_empty(): boite.name = nom
	if not icone.is_empty(): page._icon(boite, icone, Rect2(14, (hauteur - 20) / 2.0, 20, 20), couleur)
	_texte(boite, marge - 14, hauteur / 2.0 + 7, valeur, 20, couleur, 700, largeur - marge + 14)
	return largeur

func _bouton(x: float, largeur: float, libelle: String, nom: String, action: Callable, plein := false) -> Button:
	var button := Button.new()
	button.name = nom
	button.text = libelle
	button.focus_mode = Control.FOCUS_ALL
	button.set_meta("immersive_style_applied", true)
	C.style_bouton_contour(button, 22)
	if plein:
		for etat in ["normal", "hover", "pressed"]:
			var style := Charte.style_pilule(Charte.OR if etat == "normal" else Charte.OR_VIF)
			button.add_theme_stylebox_override(etat, style)
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: button.add_theme_color_override(etat, Charte.PANNEAU)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.clip_text = true
	button.pressed.connect(action)
	add_child(button)
	D.place(button, Rect2(x, HAUT_ACTIONS, largeur, 52))
	return button

## Zone cliquable transparente (survol : voile et filet), comme les lignes des Compétitions.
func _zone(parent: Node, area: Rect2, cible: Dictionary, nom: String, libelle: String) -> Button:
	return page._entity_area(parent, area, cible, nom, libelle)

func _libelle_competition() -> String:
	var nom: String = page._competition_name(fixture)
	if not page.international: return nom
	if page._competition_id(fixture) == "access-nationale": return nom
	return nom + " · " + page._dated_phase(fixture)

func _fil() -> void:
	var retour := Button.new()
	retour.name = "CompetitionPageBack"
	retour.text = "← Classement"
	retour.tooltip_text = "Retour · Échap"
	retour.set_meta("immersive_style_applied", true)
	C.style_bouton_contour(retour, 20)
	retour.pressed.connect(page._fermer_page)
	add_child(retour)
	D.place(retour, Rect2(0, 146, 200, 44))
	var texte := _libelle_competition()
	var competition: String = page._competition_id(fixture)
	if page.target_available(app, "competition", competition):
		var lien := Link.styled_button(self, Rect2(220, 146, minf(_largeur(texte, 24, 700) + 24, LARGEUR - 220), 44), texte, 24, C.IVORY, "FixtureCompetition")
		Link.bind(lien, app, {"kind": "competition", "id": competition}, texte)
	else: _texte(self, 224, 176, texte, 24, C.IVORY, 700, LARGEUR - 230, HORIZONTAL_ALIGNMENT_LEFT, "FixtureCompetitionLabel")

## Ligne de classement du club : celle de la compétition de la rencontre, sinon celle de son championnat.
func _ligne(club: Dictionary) -> Dictionary:
	var competition: String = page._competition_id(fixture)
	var repli: Dictionary = {}
	for division: Dictionary in page.leagues:
		for ligne: Dictionary in division.get("rows", []):
			if ligne.get("id") != club.get("id"): continue
			if str(division.get("id", "")) == competition: return ligne
			repli = ligne
	return repli

func _affiche() -> void:
	var panneau := D.rect(self, Rect2(0, HAUT_AFFICHE, LARGEUR, HAUTEUR_AFFICHE), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "CompetitionFixtureDetails"
	panneau.set_meta("entity_kind", "fixture")
	panneau.set_meta("entity_id", identifiant)
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	for cote in 2: _voile(panneau, clubs[cote], cote)
	for cote in 2: _camp(panneau, clubs[cote], cote)
	_centre(panneau)

func _voile(panneau: Control, club: Dictionary, cote: int) -> void:
	var couleurs: Array = TenueClub.couleurs(club)
	if couleurs.is_empty(): return
	var degrade := Gradient.new()
	degrade.set_color(0, Color(couleurs[0], .34))
	degrade.set_color(1, Color(couleurs[0], 0))
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.width = 128
	texture.height = 4
	if cote == 1:
		texture.fill_from = Vector2(1, 0)
		texture.fill_to = Vector2(0, 0)
	var voile := TextureRect.new()
	voile.texture = texture
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(voile)
	D.place(voile, Rect2(0 if cote == 0 else LARGEUR - 500, 0, 500, HAUTEUR_AFFICHE))

func _camp(panneau: Control, club: Dictionary, cote: int) -> void:
	var gauche := cote == 0
	var nom_cote := "home" if gauche else "away"
	page._crest(panneau, club, Rect2(30 if gauche else LARGEUR - 162, 64, 132, 132))
	var x := 188.0 if gauche else LARGEUR - 188 - 340
	var align := HORIZONTAL_ALIGNMENT_LEFT if gauche else HORIZONTAL_ALIGNMENT_RIGHT
	var nom := G.club_name(club)
	var titre := _texte(panneau, x if gauche else x + 340, 118, _insecable(nom.to_upper()), 46, C.IVORY, 800, 340, align, "FixtureClubName_" + nom_cote)
	titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
	D.fit_title(titre, 340, 108, 2, 20)
	# Le blason et le nom ouvrent la fiche du club.
	var lien := Button.new()
	lien.name = "FixtureClub_" + nom_cote
	lien.flat = true
	lien.set_meta("immersive_style_applied", true)
	var survol := StyleBoxFlat.new()
	survol.bg_color = Color(Charte.IVOIRE, .06)
	survol.set_corner_radius_all(Charte.RAYON_CARTE)
	lien.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	lien.add_theme_stylebox_override("hover", survol)
	lien.add_theme_stylebox_override("pressed", survol)
	var anneau := survol.duplicate()
	anneau.border_color = Charte.IVOIRE
	anneau.set_border_width_all(maxi(2, C.px(2)))
	lien.add_theme_stylebox_override("focus", anneau)
	lien.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panneau.add_child(lien)
	D.place(lien, Rect2(18 if gauche else LARGEUR - 18 - 512, 18, 512, 108 + 14))
	if page.target_available(app, "club", club.get("id", "")): Link.bind(lien, app, {"kind": "club", "id": str(club.get("id", ""))}, "Ouvrir le club · " + nom)
	else:
		lien.focus_mode = Control.FOCUS_NONE
		lien.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lien.tooltip_text = nom
	# Rang et points, puis Dom. / Ext. / Neutre.
	var nous: bool = club.get("id") == page.own.get("id")
	var ligne := _ligne(club)
	var puces: Array = []
	if not ligne.is_empty() and P.standings_open(ligne):
		puces.append(["%s · %s pts" % [page._ordinal(int(ligne.get("rank", 0))), S.number_text(ligne.get("points"))], Charte.DORE if nous else C.IVORY, "", "FixtureRank_" + nom_cote])
	var neutre: bool = page._location_kind(fixture) == "neutral" or bool(fixture.get("neutral", false))
	puces.append(["Neutre" if neutre else "Dom." if gauche else "Ext.", Charte.VERT_CLAIR if gauche and not neutre else C.MUTED, "home" if gauche and not neutre else "", "FixtureSide_" + nom_cote])
	var total := 0.0
	for p: Array in puces: total += _largeur(p[0], 20, 700) + (28.0 if p[2] == "" else 54.0) + 10.0
	var cx := 188.0 if gauche else LARGEUR - 188 - total + 10
	for p: Array in puces:
		var largeur := _pastille(panneau, cx, 144, p[0], p[1], 36, p[2], Color.TRANSPARENT, p[3])
		if str(p[3]).begins_with("FixtureRank_"):
			_zone(panneau, Rect2(cx, 140, largeur, 44), {"kind": "competition", "id": page._competition_id(fixture)}, "FixtureRankLink_" + nom_cote, "Ouvrir le classement")
		cx += largeur + 10

## Cinq derniers résultats de chaque club (cases vides tant qu'ils ne sont pas joués), chacun ouvre son match.
func _formes(panneau: Control) -> void:
	for cote in 2:
		var resultats: Array = []
		if data.get("forme") is Array and data.forme.size() == 2: resultats = data.forme[cote]
		else:
			var ligne := _ligne(clubs[cote])
			for lettre: Variant in (ligne.get("form", []) if ligne.get("form") is Array else []): resultats.append({"issue": str(lettre), "fixtureId": ""})
		resultats = resultats.slice(maxi(0, resultats.size() - 5))
		var bande := Control.new()
		bande.name = "FixtureForm_" + ("home" if cote == 0 else "away")
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(bande)
		D.place(bande, Rect2(188 if cote == 0 else LARGEUR - 188 - 5 * 38 + 6, 196, 5 * 38, 34))
		for i in 5:
			if i >= resultats.size():
				var vide := D.rect(bande, Rect2(i * 38, 0, 32, 32), Color.TRANSPARENT, 16, Color(Charte.IVOIRE, .22))
				vide.name = "FormEmpty_%d" % i
				continue
			var m: Dictionary = resultats[i]
			page._result_badge(bande, Rect2(i * 38, 0, 32, 32), str(m.get("issue", "")))
			var id := str(m.get("fixtureId", ""))
			if not id.is_empty() and id != "<null>": _zone(bande, Rect2(i * 38, 0, 32, 32), {"kind": "fixture", "id": id}, "FormFixture_%d_%d" % [cote, i], "Ouvrir la rencontre")

func _centre(panneau: Control) -> void:
	var cx := LARGEUR / 2.0
	var code: String = page._round_code(fixture)
	var phase: String = page._phase(fixture)
	var surtitre := "%s · %s" % [phase, code] if str(fixture.get("phase", "league")) in ["league", "pool"] else phase
	var largeur := _largeur(surtitre, 20, 700) + 54
	_pastille(panneau, cx - largeur / 2.0, 18, surtitre, Charte.DORE, 36, "trophy", Color.TRANSPARENT, "FixtureRound")
	var heure := str(fixture.get("kickoffLocal", "")) if fixture.get("kickoffLocal") is String else ""
	var gros := str(page._score(fixture)) if _joue() else heure if not heure.is_empty() else "—"
	var central := _texte(panneau, cx, 134, gros, 92, C.IVORY, 800, 360, HORIZONTAL_ALIGNMENT_CENTER, "CompetitionFixtureScore")
	central.add_theme_font_override("font", Charte.TITRE_EXTRA)
	var date := P.fixture_date({"date": fixture.get("date")})
	if not _joue() and not heure.is_empty() and fixture.get("timezone") == "Europe/London": date += " · heure locale"
	if _joue() and not heure.is_empty(): date += " · " + heure
	var raw: Variant = fixture.get("date")
	if not date.is_empty():
		if page.target_available(app, "date", raw):
			var w := _largeur(date + "  →", 26, 700) + 20
			var lien := Link.styled_button(panneau, Rect2(cx - w / 2.0, 146, w, 42), date + "  →", 26, Charte.DORE, "FixtureCalendarDate")
			lien.alignment = HORIZONTAL_ALIGNMENT_CENTER
			Link.bind(lien, app, {"kind": "date", "id": raw}, P.fixture_date(fixture, true))
		else: _texte(panneau, cx, 176, date, 26, C.IVORY, 700, 380, HORIZONTAL_ALIGNMENT_CENTER)
	_conditions(panneau)
	_formes(panneau)

## Lieu, météo et arbitre : seulement ce qui est connu.
func _conditions(panneau: Control) -> void:
	var ancien := panneau.get_node_or_null("FixtureConditions")
	if ancien != null: ancien.free()
	var zone := Control.new()
	zone.name = "FixtureConditions"
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(zone)
	D.place(zone, Rect2(556, 200, LARGEUR - 1112, 58))
	var elements: Array = []
	var stade: String = page._venue_name(fixture)
	if stade.is_empty() and data.get("stade") is String: stade = str(data.stade)
	if stade.is_empty() and fixture.get("home", {}).get("stadium") is String and not bool(fixture.get("neutral", false)): stade = str(fixture.home.stadium)
	if not stade.is_empty(): elements.append(["home", Charte.VERT_CLAIR, stade, "FixtureVenue"])
	if data.get("meteo") is String: elements.append(["cloud", Color("9cc7ff"), str(data.meteo), "FixtureWeather"])
	if data.get("arbitre") is String: elements.append(["flag", Color("ffd447"), str(data.arbitre), "FixtureReferee"])
	if elements.is_empty(): return
	# Une ligne si tout tient, sinon le stade puis la météo et l'arbitre.
	var rangs: Array = [elements]
	var total := 0.0
	for e: Array in elements: total += _largeur(e[2], 19, 600) + 44
	if total > LARGEUR - 1112 and elements.size() > 1: rangs = [elements.slice(0, 1), elements.slice(1)]
	for r in rangs.size():
		var large := -18.0
		for e: Array in rangs[r]: large += _largeur(e[2], 19, 600) + 44
		var x := maxf(0.0, (LARGEUR - 1112 - large) / 2.0)
		var y := r * 28.0
		for e: Array in rangs[r]:
			var w := minf(_largeur(e[2], 19, 600) + 4, LARGEUR - 1112 - x - 26)
			page._icon(zone, e[0], Rect2(x, y + 3, 20, 20), e[1])
			_texte(zone, x + 26, y + 20, e[2], 19, C.MUTED, 600, w, HORIZONTAL_ALIGNMENT_LEFT, e[3])
			x += w + 40

func _actions() -> void:
	var etat := "Match à jouer"
	var teinte := Charte.DORE
	if _joue():
		var code: String = page._fixture_outcome(fixture)
		etat = str(S.RESULTS.get(code, {}).get("label", "Terminé"))
		teinte = Socle.RESULT_TINTS.get(code, C.IVORY)
		var vainqueur: Variant = page._fixture_winner(fixture)
		if code == "—" and vainqueur != null and page.identities.has(vainqueur): etat = "Vainqueur · " + G.club_name(page.identities[vainqueur])
	_pastille(self, 0, HAUT_ACTIONS + 6, etat, teinte, 40, "check" if _joue() else "clock", Color.TRANSPARENT, "CompetitionFixtureResult" if _joue() else "CompetitionFixtureStatus")
	var x := LARGEUR
	var own_id: Variant = page.own.get("id")
	var nous: int = page._side(fixture, own_id)
	var prochain: bool = page._is_next(fixture)
	if prochain:
		var live: bool = not app._live().is_empty()
		x -= 300
		var preparer := _bouton(x, 300, app.match_day_caption(("Rejoindre le match" if live else "Préparer le match").to_upper() + "  →"), "CompetitionFixturePrepare", func(): app._navigate("Match" if live else "Préparation"), true)
		preparer.tooltip_text = "Préparation"
		x -= 12
	if nous >= 0:
		var adversaire: Dictionary = clubs[1 - nous]
		if page.target_available(app, "club", adversaire.get("id", "")):
			x -= 238
			var dossier := _bouton(x, 238, "Dossier adverse", "FixtureOpponentFile", func(): _dossier(adversaire, prochain))
			dossier.tooltip_text = "Dossier adverse · " + G.club_name(adversaire)
			x -= 12
	var competition: String = page._competition_id(fixture)
	x -= 190
	_bouton(x, 190, "Classement", "FixtureStandings", func():
		if not page.open_target(app, "competition", competition): page._switch("league"))
	x -= 12 + 180
	var raw: Variant = fixture.get("date")
	_bouton(x, 180, "Calendrier", "FixtureCalendar", func():
		if not page.open_target(app, "date", raw): page._switch("calendar"))

## Prochain match : le rapport sur l'adversaire de la Préparation ; sinon la fiche de son club.
func _dossier(adversaire: Dictionary, prochain: bool) -> void:
	if prochain and app._live().is_empty():
		load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(app, "adversaire")
		return
	page.open_target(app, "club", str(adversaire.get("id", "")))

# ---- Listes ------------------------------------------------------------------------------------------------------

func _remplir() -> void:
	if data.get("forme") != null:
		var affiche := get_node_or_null("CompetitionFixtureDetails") as Control
		if affiche != null:
			for nom in ["FixtureForm_home", "FixtureForm_away"]:
				var ancien := affiche.get_node_or_null(nom)
				if ancien != null: ancien.free()
			_formes(affiche)
			_conditions(affiche)
	if corps != null and is_instance_valid(corps): corps.free()
	corps = Control.new()
	corps.name = "FixtureLists"
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.set_meta("charge", not data.is_empty())
	add_child(corps)
	D.place(corps, Rect2(0, HAUT_LISTES, LARGEUR, BAS - HAUT_LISTES))
	_face_a_face()
	if _joue(): _statistiques()
	else: _joueurs()

func _panneau(area: Rect2, titre: String, icone: String, nom: String) -> Panel:
	var panneau: Panel = D.rect(corps, area, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = nom
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	page._icon(panneau, icone, Rect2(22, 20, 26, 26), Charte.DORE)
	var label := _texte(panneau, 58, 44, titre.to_upper(), 30, C.IVORY, 800, 0, HORIZONTAL_ALIGNMENT_LEFT, "CardTitle")
	label.add_theme_font_override("font", Charte.TITRE_GRAS)
	return panneau

func _vide(panneau: Control, texte: String, nom: String) -> void:
	_texte(panneau, panneau.size.x / C.density / 2.0, 220, texte, 26, C.MUTED, 600, 500, HORIZONTAL_ALIGNMENT_CENTER, nom)

func _nom_court(club: Dictionary) -> String:
	var court := str(G.identity(club).get("shortName", ""))
	var nom := G.club_name(club)
	if _largeur(nom, 20, 700) <= LARGEUR_NOM_DUEL: return nom
	return court if not court.is_empty() else nom.trim_suffix(" XV")

## Nom d'un club dans un duel : sur deux lignes plutôt que coupé.
func _nom_duel(ligne: Control, x: float, pas: float, club: Dictionary, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var nom := _nom_court(club)
	var label := _texte(ligne, x, pas / 2.0 + 7, _insecable(nom), 20, C.IVORY, 700, LARGEUR_NOM_DUEL, align)
	if _largeur(nom, 20, 700) <= LARGEUR_NOM_DUEL: return
	D.fit_title(label, LARGEUR_NOM_DUEL, pas - 8, 2, 13)
	label.position.y = (C.px(pas) - label.size.y) / 2.0

func _ligne_survol(parent: Control, area: Rect2, cible: Dictionary, nom: String, libelle: String) -> void:
	D.line(parent, Vector2(area.position.x + 8, area.position.y), Vector2(area.end.x - 8, area.position.y), Charte.FILET)
	if not cible.is_empty(): _zone(parent, area, cible, nom, libelle)

func _face_a_face() -> void:
	var hauteur := BAS - HAUT_LISTES
	var panneau := _panneau(Rect2(0, 0, LARGEUR_DUELS, hauteur), "Face-à-face", "people", "FixtureHeadToHead")
	if data.is_empty(): return
	var bilan: Dictionary = data.get("faceAFace", {}) if data.get("faceAFace") is Dictionary else {}
	if int(bilan.get("joues", 0)) == 0:
		_vide(panneau, "Première confrontation", "FixtureNoDuel")
		return
	var x := 58 + _largeur("FACE-À-FACE", 30, 800) + 20
	for puce: Array in [["victoires", "V", Socle.WIN], ["nuls", "N", Socle.DRAW], ["defaites", "D", Socle.LOSS]]:
		x += _pastille(panneau, x, 16, "%d %s" % [int(bilan.get(puce[0], 0)), puce[1]], puce[2], 34, "", Color.TRANSPARENT, "FixtureBalance_" + puce[1]) + 8
	# Bilan vu par un autre club que le nôtre (rencontre entre deux autres clubs) : son blason le dit.
	var pov: Variant = data.get("pov")
	if pov != null and int(pov) != int(page.own.get("id", -1)): page._crest(panneau, page.identities.get(int(pov), page.identities.get(float(pov), clubs[0])), Rect2(x, 18, 30, 30))
	var derniers: Array = bilan.get("derniers", []) if bilan.get("derniers") is Array else []
	derniers = derniers.slice(0, 5 if C.dense() else 9)
	_texte(panneau, LARGEUR_DUELS - 22, 42, "%d dernier%s" % [derniers.size(), "s" if derniers.size() > 1 else ""] if derniers.size() > 1 else "Dernier duel", 18, C.MUTED, 600, 130, HORIZONTAL_ALIGNMENT_RIGHT)
	var pas := 96.0 if C.dense() else 64.0
	for i in derniers.size():
		var d: Dictionary = derniers[i]
		var y := 70.0 + i * pas
		var ligne := Control.new()
		ligne.name = "FixtureDuel_%d" % i
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(ligne)
		D.place(ligne, Rect2(0, y, LARGEUR_DUELS, pas))
		var id := str(d.get("fixtureId", ""))
		_ligne_survol(ligne, Rect2(8, 0, LARGEUR_DUELS - 16, pas), {"kind": "fixture", "id": id}, "FixtureDuelLink_%d" % i, "Ouvrir la rencontre")
		var milieu := pas / 2.0 + 7
		var saison := SeasonLabel.label(d.get("saison"))
		if saison.length() == 9: saison = saison.substr(2, 2) + "-" + saison.substr(7, 2)
		_texte(ligne, 22, milieu, saison, 19, C.MUTED, 600, 62)
		var journee: Variant = d.get("journee")
		var date := str(d.get("date", "")) if d.get("date") != null else ""
		_texte(ligne, 90, milieu, "J%d" % int(journee) if journee != null else (date.substr(8, 2) + "/" + date.substr(5, 2) if date.length() >= 10 else "—"), 19, C.MUTED, 600, 48)
		# Le club qui recevait à gauche ; le score suit le même ordre.
		var recevait: bool = d.get("domicile", false) or d.get("neutre", false)
		var autre: Variant = data.pair[1] if int(data.pair[0]) == int(pov) else data.pair[0]
		var gauche := _club(pov if recevait else autre)
		var droite := _club(autre if recevait else pov)
		var score: Array = d.get("score", [0, 0])
		_nom_duel(ligne, 330, pas, gauche, HORIZONTAL_ALIGNMENT_RIGHT)
		page._crest(ligne, gauche, Rect2(336, pas / 2.0 - 15, 30, 30))
		var boite := D.rect(ligne, Rect2(374, pas / 2.0 - 17, 80, 34), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		_texte(boite, 40, 24, "%d–%d" % [int(score[0]), int(score[1])], 22, C.IVORY, 800, 78, HORIZONTAL_ALIGNMENT_CENTER, "DuelScore")
		page._crest(ligne, droite, Rect2(462, pas / 2.0 - 15, 30, 30))
		_nom_duel(ligne, 498, pas, droite)
		page._result_badge(ligne, Rect2(LARGEUR_DUELS - 50, pas / 2.0 - 14, 28, 28), str(d.get("issue", "")))
		for cote in 2:
			var club: Dictionary = [gauche, droite][cote]
			_zone(ligne, Rect2(334 if cote == 0 else 460, pas / 2.0 - 17, 34, 34), {"kind": "club", "id": str(club.get("id", ""))}, "FixtureDuelClub_%d_%d" % [i, cote], "Ouvrir le club · " + G.club_name(club))

func _club(id: Variant) -> Dictionary:
	if id == null: return {}
	for club: Dictionary in clubs:
		if int(club.get("id", -1)) == int(id): return club
	return page._target_club(app, str(int(id)))

func _joueurs() -> void:
	var gauche := LARGEUR_DUELS + 20
	var largeur := LARGEUR - gauche
	var panneau := _panneau(Rect2(gauche, 0, largeur, BAS - HAUT_LISTES), "Joueurs à suivre", "star", "FixtureKeyPlayers")
	if data.is_empty(): return
	var camps: Array = data.get("joueurs", []) if data.get("joueurs") is Array else []
	if camps.size() != 2 or camps.all(func(camp: Dictionary): return camp.get("joueurs", []).is_empty()):
		_vide(panneau, "—", "FixtureNoPlayer")
		return
	var chiffres: bool = camps.any(func(camp: Dictionary): return camp.get("source") == "statistiques")
	_texte(panneau, largeur - 22, 42, "Saison" if chiffres else "XV probable", 18, C.MUTED, 600, 150, HORIZONTAL_ALIGNMENT_RIGHT)
	var own_id := int(page.own.get("id", -1))
	var y := 62.0
	for cote in 2:
		var club: Dictionary = clubs[cote]
		# 1280 : cinq lignes, trois pour l'adversaire.
		var places := 2 if C.dense() and (int(club.get("id", -1)) == own_id or (page._side(fixture, own_id) < 0 and cote == 1)) else 3
		page._crest(panneau, club, Rect2(22, y + 2, 28, 28))
		_texte(panneau, 58, y + 24, G.club_name(club).to_upper(), 19, C.MUTED, 800, largeur - 80)
		_zone(panneau, Rect2(18, y, largeur - 36, 32), {"kind": "club", "id": str(club.get("id", ""))}, "FixturePlayersClub_%d" % cote, "Ouvrir le club · " + G.club_name(club))
		y += 36
		var liste: Array = camps[cote].get("joueurs", [])
		var forme: Array = data.get("forme", [[], []])[cote]
		var pas := 100.0 if C.dense() else 90.0
		for i in mini(liste.size(), places):
			_joueur(panneau, liste[i], int(club.get("id", -1)) == own_id, y, pas, largeur, "%d_%d" % [cote, i], str(forme.back().get("issue", "")) if not forme.is_empty() else "")
			y += pas
		y += 6

func _joueur(panneau: Control, lu: Dictionary, notre: bool, y: float, pas: float, largeur: float, cle: String, issue: String) -> void:
	var p: Dictionary = lu.get("joueur") if lu.get("joueur") is Dictionary else {"id": lu.get("id"), "name": lu.get("name", "")}
	if notre:
		for mien: Dictionary in app.model.get("squad", []):
			if str(mien.get("id", "")) == str(p.get("id", "")): p = mien
	var ligne := Control.new()
	ligne.name = "FixturePlayer_" + cle
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.set_meta("player_id", str(p.get("id", "")))
	panneau.add_child(ligne)
	D.place(ligne, Rect2(0, y, largeur, pas))
	D.line(ligne, Vector2(16, 0), Vector2(largeur - 16, 0), Charte.FILET)
	var lien := Button.new()
	lien.name = "FixturePlayerLink_" + cle
	lien.flat = true
	lien.set_meta("immersive_style_applied", true)
	lien.set_meta("entity_kind", "player")
	lien.set_meta("entity_id", str(p.get("id", "")))
	load("res://ui/survol_ligne.gd").appliquer(lien, false, Color.TRANSPARENT, app.accent)
	lien.tooltip_text = str(p.get("name", ""))
	lien.accessibility_name = "Ouvrir · " + str(p.get("name", ""))
	lien.pressed.connect(_ouvrir_joueur.bind(p))
	ligne.add_child(lien)
	D.place(lien, Rect2(8, 2, largeur - 16, pas - 4))
	var visage := G.portrait(0, C.px(66), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(visage)
	D.place(visage, Rect2(20, (pas - 66) / 2.0, 66, 66))
	_texte(ligne, 98, pas / 2.0 - 4, str(p.get("name", "")), 24, C.IVORY, 700, 300, HORIZONTAL_ALIGNMENT_LEFT, "FixturePlayerName")
	var poste := str(lu.get("poste", ""))
	_texte(ligne, 98, pas / 2.0 + 24, poste.left(1).to_upper() + poste.substr(1), 18, C.MUTED, 600, 300)
	# Une seule note : la lettre du staff, comme à l'Effectif.
	var note: Dictionary = Notation.lettre_niveau(app.model, p, notre)
	if int(note.get("bas", -1)) >= 0: Notation.pastille(ligne, 406, pas / 2.0, int(note.bas), 44, "FixturePlayerLevel")
	var categorie: Array = CATEGORIES.get(str(lu.get("categorie", "")), [])
	var chiffre := ""
	if not categorie.is_empty() and lu.get("chiffre") != null:
		chiffre = str(lu.chiffre).trim_suffix(" / m") + str(categorie[1])
		_pastille(ligne, 466, pas / 2.0 - 18, chiffre, categorie[2], 36, categorie[3], Color.TRANSPARENT, "FixturePlayerStat")
	elif lu.get("numero") != null: _pastille(ligne, 466, pas / 2.0 - 18, "n° %d" % int(lu.numero), C.MUTED, 36)
	if not issue.is_empty(): page._result_badge(ligne, Rect2(largeur - 50, pas / 2.0 - 14, 28, 28), issue)

## Même règle que la fiche d'un club : fiche complète s'il est à vous ou sur le marché, sinon son dossier.
func _ouvrir_joueur(p: Dictionary) -> void:
	var id := str(p.get("id", ""))
	for kind: String in ["player", "market"]:
		var cible := {"kind": kind, "id": id}
		if app.navigation_controller.entity_available(cible):
			app.navigation_controller.open_entity(cible)
			return
	if preload("res://ui/dossier_adverse.gd").ouvrir(app, id, str(p.get("name", ""))): return
	# Pas de dossier (marché fermé) : la fiche de son club.
	for camp in clubs.size():
		if data.joueurs[camp].get("joueurs", []).any(func(j: Dictionary): return str(j.get("id", "")) == id):
			page.open_target(app, "club", str(clubs[camp].get("id", "")))

func _statistiques() -> void:
	var gauche := LARGEUR_DUELS + 20
	var largeur := LARGEUR - gauche
	var panneau := _panneau(Rect2(gauche, 0, largeur, BAS - HAUT_LISTES), "Statistiques", "rating", "FixtureStatistics")
	if data.is_empty(): return
	var lignes: Array = data.get("stats", []) if data.get("stats") is Array else []
	if lignes.is_empty():
		_vide(panneau, "—", "FixtureNoStatistics")
		return
	for cote in 2:
		page._crest(panneau, clubs[cote], Rect2(largeur - 100 + cote * 42, 18, 32, 32))
		_zone(panneau, Rect2(largeur - 100 + cote * 42, 18, 32, 32), {"kind": "club", "id": str(clubs[cote].get("id", ""))}, "FixtureStatsClub_%d" % cote, "Ouvrir le club · " + G.club_name(clubs[cote]))
	var pas := minf(66.0, (BAS - HAUT_LISTES - 84) / lignes.size())
	var demi := (largeur - 2 * 130 - 12) / 2.0
	for i in lignes.size():
		var l: Array = lignes[i]
		var info: Array = MESURES.get(str(l[0]), [str(l[0]), C.IVORY, ""])
		var y := 70.0 + i * pas
		var ligne := Control.new()
		ligne.name = "FixtureStat_" + str(l[0])
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(ligne)
		D.place(ligne, Rect2(0, y, largeur, pas))
		D.line(ligne, Vector2(16, 0), Vector2(largeur - 16, 0), Charte.FILET)
		_texte(ligne, largeur / 2.0, pas / 2.0 - 3, str(info[0]), 20, C.MUTED, 700, demi * 2, HORIZONTAL_ALIGNMENT_CENTER)
		var maximum := maxf(1.0, maxf(float(l[1]), float(l[2])))
		for cote in 2:
			var valeur := "%d%s" % [int(l[1 + cote]), info[2]]
			if l[3 + cote] != null: valeur += "/%d" % int(l[3 + cote])
			_texte(ligne, 24 if cote == 0 else largeur - 24, pas / 2.0 + 10, valeur, 30, C.IVORY, 800, 104, HORIZONTAL_ALIGNMENT_LEFT if cote == 0 else HORIZONTAL_ALIGNMENT_RIGHT, "FixtureStatValue_%d" % cote)
			# Barres en miroir : la plus grande valeur remplit sa moitié.
			var x := 136.0 if cote == 0 else largeur / 2.0 + 6
			D.rect(ligne, Rect2(x, pas / 2.0 + 8, demi, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
			var longueur := demi * float(l[1 + cote]) / maximum
			if longueur > 0: D.rect(ligne, Rect2(x + (demi - longueur if cote == 0 else 0.0), pas / 2.0 + 8, maxf(8.0, longueur), 8), info[1] if cote == 0 else Color(info[1], .55), Charte.RAYON_PILULE)

# ---- Colonne de droite (commune aux Compétitions) ----------------------------------------------------------------

func _colonne() -> void:
	var y: float = page._ta_place(float(Socle.TOP)) + Socle.GAP
	if not C.dense() and page._own_league_rows().any(func(club: Dictionary): return P.standings_open(club)):
		_extrait(y)
		page._calendrier_club(BAS - 340)
	else: _calendrier_long(y)
	page.right_bottom = BAS

## Sans extrait du classement (1280, ou aucun classement ouvert) : le calendrier du club remonte et remplit la colonne.
func _calendrier_long(y: float) -> void:
	page._calendrier_club(y)
	var carte := page.get_node_or_null("CompetitionCalendarPreview") as Control
	var a_venir: Array = page.fixtures.filter(func(f: Dictionary): return not f.get("played", false))
	if carte == null or a_venir.size() <= 6: return
	var places := mini(a_venir.size(), int((BAS - y - 88 - 50) / 34.0))
	for i in range(6, places): page._calendar_row(carte, a_venir[i], 88 + i * 34, Socle.RIGHT, true)
	carte.size.y = C.px(BAS - y)
	var lien := carte.get_node_or_null("OpenFullCalendar") as Control
	if lien != null: lien.position.y = C.px(BAS - y - 44)
	for enfant: Node in carte.get_children():
		if enfant is Label and (enfant as Label).text == "6 prochains": (enfant as Label).text = "%d prochains" % places

## Extrait du classement : les trois premiers, puis les voisins de notre club ; les deux clubs de la rencontre ressortent.
func _extrait(y: float) -> void:
	var lignes: Array = page._own_league_rows().filter(func(club: Dictionary): return P.standings_open(club))
	var hauteur := BAS - 340 - Socle.GAP - y
	var carte: Panel = page._carte(page, Rect2(LARGEUR + Socle.GAP, y, Socle.RIGHT, hauteur), "CLASSEMENT", "FixtureStandingsExtract")
	page._lien(carte, Rect2(Socle.RIGHT - 200, 14, 180, 36), "Tout →", func(): page._switch("league"), "FixtureStandingsAll", 20, false, HORIZONTAL_ALIGNMENT_RIGHT)
	lignes.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("rank", 0)) < int(b.get("rank", 0)))
	var rang := 0
	for i in lignes.size():
		if lignes[i].get("id") == page.own.get("id"): rang = i
	var choix: Array = [0, 1, 2]
	var debut := clampi(rang - 1, 3, maxi(3, lignes.size() - 3))
	for i in range(debut, debut + 3): choix.append(i)
	choix = choix.filter(func(i: int): return i < lignes.size())
	var pas := minf(44.0, (hauteur - 66 - 26) / maxi(1, choix.size()))
	var ligne_y := 62.0
	var precedent := -1
	for i: int in choix:
		if precedent >= 0 and i > precedent + 1:
			_texte(carte, Socle.RIGHT / 2.0, ligne_y + 15, "···", 18, C.MUTED, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
			ligne_y += 20
		precedent = i
		var club: Dictionary = lignes[i]
		var mis: bool = club.get("id") == page.own.get("id") or clubs.any(func(c: Dictionary): return c.get("id") == club.get("id"))
		var fond := D.rect(carte, Rect2(8, ligne_y, Socle.RIGHT - 16, pas - 2), Charte.PANNEAU_3 if mis else Color.TRANSPARENT, Charte.RAYON_PETIT)
		if club.get("id") == page.own.get("id"): D.rect(fond, Rect2(0, 4, 4, pas - 10), Charte.DORE)
		_texte(fond, 16, pas / 2.0 + 6, str(int(club.get("rank", 0))), 22, Charte.DORE if i < 2 else C.IVORY, 800, 40)
		page._crest(fond, club, Rect2(60, pas / 2.0 - 15, 28, 28))
		_texte(fond, 98, pas / 2.0 + 6, G.club_name(club), 21, C.IVORY, 700, 430)
		var diff := int(float(club.get("pf", 0)) - float(club.get("pa", 0)))
		_texte(fond, Socle.RIGHT - 100, pas / 2.0 + 6, "+%d" % diff if diff > 0 else str(diff), 20, C.MUTED, 600, 80, HORIZONTAL_ALIGNMENT_RIGHT)
		_texte(fond, Socle.RIGHT - 30, pas / 2.0 + 6, S.number_text(club.get("points")), 22, C.IVORY, 800, 70, HORIZONTAL_ALIGNMENT_RIGHT)
		_zone(fond, Rect2(0, 0, Socle.RIGHT - 16, pas - 2), {"kind": "club", "id": str(club.get("id", ""))}, "FixtureExtractClub_%d" % i, "Ouvrir le club · " + G.club_name(club))
		ligne_y += pas
