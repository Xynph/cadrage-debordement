extends RefCounted
## Compétitions › Rivalités : pages Échos des clubs, Palmarès et Carnet complet (refonte acceptée par Léo, 01/01/2027).
## Tant que la carrière n'a pas d'histoire : nos prochains duels en grand, les trophées à gagner, le choc de chaque championnat.
## Ensuite : les échos avec écussons et score, les bancs sous pression, les champions de chaque saison, le duel le plus chaud de
## chaque championnat. Lecture seule : registre des rivalités, calendrier, championnats ; ce que le jeu n'a pas n'est pas affiché.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const S = preload("res://ui/data_semantics.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const Tag = preload("res://ui/competition_tag.gd")
const Vue = preload("res://ui/immersive08/competition_rivalites.gd")
const Monde = preload("res://ui/immersive08/dans_le_monde.gd")
const Actus = preload("res://ui/immersive08/dans_le_monde_actus.gd")
const Palmares = preload("res://ui/immersive08/palmares_text.gd")
const Reprise = preload("res://ui/reprise_view.gd")

const WIDTH := 2248.0
const LEFT := 1410.0
const RIGHT := 822.0
const HEIGHT := 998.0
const COUPES := ["champions", "challenge"]

# --- Briques ----------------------------------------------------------------------------------------------------

static func _carte(parent: Node, zone: Rect2, id: String, fond: Color = Charte.PANNEAU_2) -> Panel:
	var carte := D.rect(parent, zone, fond, Charte.RAYON_CARTE)
	carte.name = id
	return carte

static func _ecusson(page: Control, parent: Node, id: Variant, zone: Rect2) -> void:
	var club: Dictionary = page.identities.get(id, {})
	if not club.is_empty(): Monde._crest(parent, club, zone)

## Nom de club : une ou deux lignes, jamais coupé tant que 24 unités suffisent.
static func _nom(parent: Node, x: float, ligne: float, texte: String, taille: int, largeur: float, hauteur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, couleur: Color = C.IVORY) -> Label:
	return D.fit_title(D.text(parent, x, ligne, texte, taille, couleur, 800, largeur, align), largeur, hauteur, 2, 24)

## Nom centré en hauteur dans sa zone, sur une ou deux lignes.
static func _nom_centre(parent: Node, zone: Rect2, texte: String, taille: int, couleur: Color = C.IVORY) -> Label:
	var nom := _nom(parent, zone.position.x, zone.end.y, texte, taille, zone.size.x, zone.size.y, HORIZONTAL_ALIGNMENT_LEFT, couleur)
	nom.position.y = C.px(zone.get_center().y) - nom.size.y / 2.0
	return nom

static func _trophee(parent: Node, competition: String, zone: Rect2) -> void:
	var image := TextureRect.new()
	image.texture = load("res://ui/entry_screens.gd")._trophy_texture(competition)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

static func _ligue_du_club(page: Control, id: Variant) -> String:
	return Actus._ligue_du_club(Actus.ligues(page.app.model), id)

static func _jour(date: String) -> String:
	var texte := Reprise.day_text(date).replace(" 1 ", " 1er ")
	return texte.left(1).to_upper() + texte.substr(1)

static func _quantieme(date: String) -> String:
	var texte := Reprise.day_text(date, false)
	return "1er" + texte.substr(1) if texte.begins_with("1 ") else texte

static func _vers_ligue(page: Control, id: String) -> void:
	var competition: Script = load("res://ui/immersive08/competition_canvas.gd")
	competition.open_target(page.app, "competition", id)

static func _rencontre(page: Control, pair: Dictionary) -> Dictionary:
	var id := str(pair.get("next", {}).get("fixtureId", ""))
	for f: Dictionary in page.app.model.get("calendar", []):
		if str(f.get("id", "")) == id: return f
	return {}

## Nos prochaines affiches, une par adversaire, de la plus proche à la plus lointaine.
static func _nos_duels(page: Control) -> Array:
	return Vue.upcoming(page).filter(func(p: Dictionary): return not Vue.next_date(p).is_empty())

# --- Échos des clubs --------------------------------------------------------------------------------------------

static func echos(page: Control) -> void:
	var tous: Array = page.data.get("events", [])
	var duels := _nos_duels(page)
	if tous.is_empty():
		_echos_attente(page, duels)
		return
	var panel := D.panel(page.workspace, Rect2(0, 0, LEFT, HEIGHT), "Les échos des clubs", "mail", "", "RivalryEchoes")
	var pages := maxi(1, ceili(float(tous.size()) / 5.0))
	page.state.echo_page = clampi(int(page.state.get("echo_page", 0)), 0, pages - 1)
	var visibles := tous.slice(int(page.state.echo_page) * 5, (int(page.state.echo_page) + 1) * 5)
	for i in visibles.size(): _echo(page, panel, Rect2(16, 68 + i * 173, LEFT - 32, 161), visibles[i], i)
	page._pager(panel, "echo_page", pages, 957, HEIGHT - 50)
	# Peu d'échos encore : la suite de la page annonce nos prochains duels.
	var y := 68.0 + visibles.size() * 173.0
	if pages == 1 and visibles.size() < 4 and not duels.is_empty():
		D.text(panel, 24, y + 36, "NOS PROCHAINS DUELS", 26, Charte.DORE, 800, 600)
		var place := HEIGHT - 16.0 - y - 54.0
		var rangs := clampi(floori((place + 16.0) / 196.0), 1, 2)
		var haut := minf(290.0, (place - (rangs - 1) * 16.0) / rangs)
		for k in rangs: _rangee_duels(page, panel, duels.slice(k * 3), Rect2(16, y + 54 + k * (haut + 16), LEFT - 32, haut), 1 + k * 3)
	_bancs(page)

static func _echo(page: Control, panel: Control, zone: Rect2, event: Dictionary, i: int) -> void:
	var carte := Button.new()
	carte.name = "RivalryEcho_" + str(i)
	carte.focus_mode = Control.FOCUS_ALL
	carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	carte.set_meta("immersive_style_applied", true)
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var style := C.box(Charte.PANNEAU_3 if etat in ["hover", "pressed"] else Charte.PANNEAU_2, Charte.IVOIRE if etat == "focus" else Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
		if etat == "focus":
			style.draw_center = false
			Charte.sans_ombre(style)
		carte.add_theme_stylebox_override(etat, style)
	carte.accessibility_name = "Lire l’écho du match " + page._club(event.get("a")) + " – " + page._club(event.get("b"))
	carte.pressed.connect(func(): page._echo_detail(event))
	panel.add_child(carte)
	D.place(carte, zone)
	var ligue := str(event.get("leagueId", ""))
	var teinte := Tag.couleur(ligue, page.app.model)
	D.rect(carte, Rect2(0, 12, 6, zone.size.y - 24), teinte, 3)
	# À gauche : les deux écussons et le score.
	for k in 2:
		var id: Variant = event.get("a") if k == 0 else event.get("b")
		var cx := 130.0 if k == 0 else 424.0
		_ecusson(page, carte, id, Rect2(cx - 40, 16, 80, 84))
		var gagne: bool = event.get("winner") == null or Vue.same(event.winner, id)
		D.text(carte, cx, 138, page._club(id), 25, C.IVORY if gagne else C.MUTED, 800 if gagne else 600, 244, HORIZONTAL_ALIGNMENT_CENTER)
	var score := D.text(carte, 277, 78, "%s – %s" % [S.count_text(event.get("home")), S.count_text(event.get("away"))], 52, C.IVORY, 800, 206, HORIZONTAL_ALIGNMENT_CENTER)
	score.add_theme_font_override("font", Charte.TITRE_EXTRA)
	# À droite : la rencontre, la réaction du banc, la tension.
	var x := 572.0
	var w := zone.size.x - x - 20
	var semaine: Variant = event.get("week", event.get("round"))
	var phase: String = page._phase(event)
	var moment := G.season_label(event.get("season"))
	if S.count_text(semaine) != "—": moment += " · Semaine " + G.n(int(semaine) + 1)
	D.text(carte, x, 36, page._division(ligue) + (" · " + phase if not phase.is_empty() and phase != "Championnat" else ""), 24, teinte, 700, w - 310)
	D.text(carte, x + w, 36, moment, 24, C.MUTED, 600, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	var citation := C.wrap("« " + str(event.get("reaction", "")) + " »", 24, C.IVORY)
	citation.max_lines_visible = 2
	citation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	citation.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	citation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(citation)
	D.place(citation, Rect2(x, 46, w, 68))
	_ecusson(page, carte, event.get("clubId"), Rect2(x, 117, 32, 34))
	D.text(carte, x + 42, 143, page._club(event.get("clubId")), 24, C.MUTED, 700, w - 260)
	var tension := int(event.get("tension", -1)) if S.count_text(event.get("tension")) != "—" else -1
	var chaleur := Vue.level(tension)
	if not chaleur.is_empty(): Vue._level_pill(carte, Rect2(x + w - 190, 118, 190, 34), [chaleur[0], "%s · %d" % [chaleur[1], tension], chaleur[2]], "RivalryEchoLevel")

## Bancs sous pression : clubs cités par les échos, du plus menacé au plus tranquille.
static func _bancs(page: Control) -> void:
	var panel := D.panel(page.workspace, Rect2(LEFT + 16, 0, RIGHT, HEIGHT), "Les bancs sous pression", "heart", "", "RivalryEchoContext")
	var bancs: Array = page.data.get("coaches", []).filter(func(c: Dictionary): return S.count_text(c.get("pressure")) != "—" and page.identities.has(c.get("clubId")))
	bancs.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.pressure) > int(b.pressure) or (int(a.pressure) == int(b.pressure) and int(a.clubId) < int(b.clubId)))
	for i in mini(9, bancs.size()):
		var banc: Dictionary = bancs[i]
		var id: Variant = banc.clubId
		var ligne := _carte(panel, Rect2(16, 68 + i * 102, RIGHT - 32, 92), "RivalryBench%d" % i, Charte.SELECTION if Vue.same(id, page.own.get("id")) else Charte.PANNEAU_2)
		_ecusson(page, ligne, id, Rect2(16, 14, 60, 64))
		D.text(ligne, 94, 40, page._club(id), 27, C.IVORY, 800, 400)
		var pression := int(banc.pressure)
		var teinte: Color = Pieces.ROUGE if pression >= 70 else Pieces.ORANGE if pression >= 50 else Charte.CONDITION
		D.bar(ligne, Rect2(94, 60, 560, 12), float(pression), teinte)
		D.text(ligne, RIGHT - 50, 66, str(pression), 46, teinte, 800, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		var revers := int(banc.get("consecutiveLosses", 0))
		if revers > 1: D.text(ligne, 654, 40, "%d défaites de suite" % revers, 24, C.MUTED, 600, 210, HORIZONTAL_ALIGNMENT_RIGHT)
		Pieces.rendre_cliquable(ligne, Vector2(RIGHT - 32, 92), func(): page.app.navigation_controller.open_entity({"kind": "club", "id": str(int(id))}), "RivalryBenchLien%d" % i, "%s, pression %d" % [page._club(id), pression], "", Charte.RAYON_CARTE)

static func _echos_attente(page: Control, duels: Array) -> void:
	var panel := D.panel(page.workspace, Rect2(0, 0, LEFT, HEIGHT), "Notre prochain duel", "tactic", "", "RivalryEchoes")
	if duels.is_empty(): Pieces.pastille(panel, 24, 80, "Aucun duel au calendrier", "calendar", "RivalryNoDuel", "", C.IVORY, Charte.PANNEAU_3, Callable(), 24)
	else:
		_affiche(page, panel, Rect2(16, 68, LEFT - 32, 454), duels[0])
		if duels.size() > 1:
			D.text(panel, 24, 564, "ET ENSUITE", 26, Charte.DORE, 800, 600)
			_rangee_duels(page, panel, duels.slice(1), Rect2(16, 582, LEFT - 32, 192))
			_rangee_duels(page, panel, duels.slice(4), Rect2(16, 790, LEFT - 32, 192), 4)
	_premiers_echos(page)

## Grande affiche : stade, deux écussons, jours restants ; le seul bouton doré de la page ouvre la rencontre.
static func _affiche(page: Control, parent: Control, zone: Rect2, pair: Dictionary) -> void:
	var w := zone.size.x
	var h := zone.size.y
	var f := _rencontre(page, pair)
	var suite: Dictionary = pair.next
	var chez_nous: bool = Vue.same(suite.get("homeId"), page.own.get("id"))
	var carte := _carte(parent, zone, "RivalryAffiche", Charte.PANNEAU_3)
	Monde._image(carte, "actu-stade-%d" % (1 + posmod(Actus.jour(page.app.model), Actus.VARIANTES)), Rect2(0, 0, w, h), Charte.RAYON_CARTE)
	D.rect(carte, Rect2(0, 0, w, h), Color(Charte.NUIT, .5), Charte.RAYON_CARTE)
	for k in 2:
		var id: Variant = pair.a if (k == 0) == chez_nous else pair.b
		var cx := 236.0 if k == 0 else w - 236.0
		_ecusson(page, carte, id, Rect2(cx - 104, 52, 208, 222))
		var nom := D.text(carte, cx, 364, page._club(id).to_upper(), 42, C.IVORY, 800, 420, HORIZONTAL_ALIGNMENT_CENTER)
		nom.add_theme_font_override("font", Charte.TITRE_EXTRA)
		D.fit_title(nom, 420, 96, 2, 26)
	var milieu := w / 2.0
	var ligue := str(suite.get("competitionId", ""))
	D.text(carte, milieu, 62, page._division(ligue if not ligue.is_empty() else null), 26, Tag.couleur(ligue, page.app.model), 800, 460, HORIZONTAL_ALIGNMENT_CENTER)
	var compte := D.text(carte, milieu, 206, Monde._j_moins(page, str(suite.date)), 118, C.IVORY, 800, 440, HORIZONTAL_ALIGNMENT_CENTER)
	compte.add_theme_font_override("font", Charte.TITRE_FICHE)
	compte.name = "RivalryAfficheJours"
	D.text(carte, milieu, 268, _jour(str(suite.date)), 34, C.IVORY, 800, 460, HORIZONTAL_ALIGNMENT_CENTER)
	var stade := str(f.get("venue", "")) if f.get("venue") is String else ""
	if not stade.is_empty(): D.text(carte, milieu, 306, stade, 25, C.MUTED, 700, 460, HORIZONTAL_ALIGNMENT_CENTER)
	var voir := Vue._pill(carte, Rect2(milieu - 150, 352, 300, 62), "Voir l’affiche  →", false, func(): Vue.open_next(page, pair), "RivalryAfficheOuvrir", 27)
	Vue._gold(voir)

static func _rangee_duels(page: Control, parent: Control, duels: Array, zone: Rect2, rang: int = 1) -> void:
	var w := (zone.size.x - 32.0) / 3.0
	for i in mini(3, duels.size()): _tuile_duel(page, parent, Rect2(zone.position.x + i * (w + 16), zone.position.y, w, zone.size.y), duels[i], rang + i)

static func _tuile_duel(page: Control, parent: Control, zone: Rect2, pair: Dictionary, rang: int) -> void:
	var w := zone.size.x
	var h := zone.size.y
	var carte := _carte(parent, zone, "RivalryNextDuel%d" % rang)
	var suite: Dictionary = pair.next
	var chez_nous: bool = Vue.same(suite.get("homeId"), page.own.get("id"))
	_ecusson(page, carte, pair.b, Rect2(20, h / 2.0 - 58, 110, 116))
	var nom: String = page._club(pair.b)
	_nom(carte, 150, h / 2.0 - 14, nom, 30, w - 166, h / 2.0 - 26)
	D.text(carte, 150, h / 2.0 + 24, "Terrain neutre" if suite.get("neutral", false) else "À domicile" if chez_nous else "À l’extérieur", 24, Charte.CONDITION if chez_nous else C.MUTED, 700, w - 166)
	D.text(carte, 150, h / 2.0 + 66, Monde._jj_mm(str(suite.date)), 30, C.IVORY, 800, 110)
	D.text(carte, w - 18, h / 2.0 + 66, Monde._j_moins(page, str(suite.date)), 30, Charte.DORE, 800, 130, HORIZONTAL_ALIGNMENT_RIGHT)
	Pieces.rendre_cliquable(carte, zone.size, func(): Vue.open_next(page, pair), "RivalryNextDuelLien%d" % rang, "%s, %s" % [nom, _jour(str(suite.date))], "", Charte.RAYON_CARTE)

## Premier match de chaque championnat : c'est de là que viendront les premiers échos.
static func _premiers_echos(page: Control) -> void:
	var panel := D.panel(page.workspace, Rect2(LEFT + 16, 0, RIGHT, HEIGHT), "Les premiers échos viendront de", "mail", "", "RivalryEchoContext")
	var vues := {}
	var lignes: Array = []
	for f: Dictionary in Actus.a_venir(page.app.model, Actus.ligues(page.app.model)):
		if vues.has(f.ligue): continue
		vues[f.ligue] = true
		lignes.append(f)
	var pas := (HEIGHT - 84.0) / maxf(7.0, lignes.size())
	for i in lignes.size():
		var f: Dictionary = lignes[i]
		var h := pas - 10.0
		var c := h / 2.0
		var w := RIGHT - 32.0
		var ligne := _carte(panel, Rect2(16, 68 + i * pas, w, h), "RivalryFirstEcho%d" % i)
		D.rect(ligne, Rect2(0, 10, 6, h - 20), Tag.couleur(f.ligue, page.app.model), 3)
		_trophee(ligne, f.ligue, Rect2(18, c - 34, 68, 68))
		_nom_centre(ligne, Rect2(100, 6, 300, h - 12), page._division(f.ligue), 26)
		Monde._crest(ligne, f.home, Rect2(w - 362, c - 28, 54, 56))
		D.text(ligne, w - 290, c + 9, "–", 26, C.MUTED, 700, 24, HORIZONTAL_ALIGNMENT_CENTER)
		Monde._crest(ligne, f.away, Rect2(w - 272, c - 28, 54, 56))
		D.text(ligne, w - 110, c + 10, Monde._jj_mm(f.date), 28, C.IVORY, 800, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		D.text(ligne, w - 16, c + 10, Monde._j_moins(page, f.date), 26, Charte.DORE, 800, 92, HORIZONTAL_ALIGNMENT_RIGHT)
		var ligue: String = f.ligue
		Pieces.rendre_cliquable(ligne, Vector2(w, h), func(): _vers_ligue(page, ligue), "RivalryFirstEchoLien%d" % i, "%s, %s" % [page._division(ligue), _jour(f.date)], "", Charte.RAYON_CARTE)

# --- Palmarès ---------------------------------------------------------------------------------------------------

static func palmares(page: Control) -> void:
	var archives: Array = page.data.get("archives", []).duplicate()
	var annees: Array = page.data.get("years", [])
	if archives.is_empty() and annees.is_empty(): _trophees(page)
	else: _champions(page, archives, annees)
	_vitrine(page, annees)

## Aucune saison close : chaque trophée à gagner, le nôtre en grand.
static func _trophees(page: Control) -> void:
	var panel := D.panel(page.workspace, Rect2(0, 0, LEFT, HEIGHT), "Les trophées à gagner", "trophy", "", "RivalryArchives")
	var modele: Dictionary = page.app.model
	var ligues: Array = modele.get("leagues", []).filter(func(l: Variant): return l is Dictionary and not str(l.get("id", "")).is_empty())
	var nous := _ligue_du_club(page, page.own.get("id"))
	var ordre: Array = ligues.filter(func(l: Dictionary): return str(l.id) == nous) + ligues.filter(func(l: Dictionary): return str(l.id) != nous)
	var cases := ordre.size() + (1 if not nous.is_empty() else 0)
	var rangs := maxi(3, ceili(cases / 4.0))
	var w := (LEFT - 32.0 - 48.0) / 4.0
	var h := (HEIGHT - 84.0 - (rangs - 1) * 16.0) / rangs
	var k := 0
	for ligue: Dictionary in ordre:
		var id := str(ligue.id)
		var notre := id == nous
		var large := w * 2 + 16 if notre else w
		var carte := _carte(panel, Rect2(16 + (k % 4) * (w + 16), 68 + (k / 4) * (h + 16), large, h), "RivalryTrophy_" + id.validate_node_name(), Charte.SELECTION if notre else Charte.PANNEAU_2)
		k += 2 if notre else 1
		var teinte := Tag.couleur(id, modele)
		var finale := _date_finale(ligue)
		if notre:
			_trophee(carte, id, Rect2(16, 16, 276, h - 32))
			D.text(carte, 312, 62, "NOTRE CHAMPIONNAT", 24, Charte.DORE, 800, large - 330)
			_nom(carte, 312, 146, page._division(id), 40, large - 330, 84)
			if not finale.is_empty(): D.text(carte, 312, 192, "Finale le " + _quantieme(finale), 27, C.IVORY, 700, large - 330)
			D.text(carte, 312, 234, P.plural((ligue.get("rows", []) as Array).size(), "club", "clubs") + " en course", 25, C.MUTED, 600, large - 330)
		else:
			_trophee(carte, id, Rect2(w / 2.0 - 86, 12, 172, h - 118))
			_nom(carte, w / 2.0, h - 46, page._division(id), 27, w - 24, 62, HORIZONTAL_ALIGNMENT_CENTER, teinte)
			if not finale.is_empty(): D.text(carte, w / 2.0, h - 15, "Finale · " + Monde._jj_mm(finale), 24, C.MUTED, 600, w - 24, HORIZONTAL_ALIGNMENT_CENTER)
		Pieces.rendre_cliquable(carte, Vector2(large, h), func(): _vers_ligue(page, id), "RivalryTrophyLien_" + id.validate_node_name(), page._division(id), "", Charte.RAYON_CARTE)

static func _date_finale(ligue: Dictionary) -> String:
	var tableau: Variant = ligue.get("bracket")
	if not tableau is Dictionary: return ""
	for tour: Variant in tableau.get("stages", []):
		if not tour is Dictionary or str(tour.get("phase", "")) != "final": continue
		for m: Variant in tour.get("matches", []):
			if m is Dictionary and m.get("date") is String and str(m.date).length() >= 10: return str(m.date)
	return ""

## Une ligne de trophées par saison close, de la plus récente à la plus ancienne.
static func _champions(page: Control, archives: Array, annees: Array) -> void:
	var panel := D.panel(page.workspace, Rect2(0, 0, LEFT, HEIGHT), "Le palmarès", "trophy", "", "RivalryArchives")
	archives.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("season", 0)) > int(b.get("season", 0)))
	var defile := ScrollContainer.new()
	defile.name = "RivalryArchiveScroll"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	panel.add_child(defile)
	D.place(defile, Rect2(16, 68, LEFT - 24, HEIGHT - 84))
	var liste := Control.new()
	liste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	defile.add_child(liste)
	var w := (LEFT - 32.0 - 16.0 - 20.0) / 2.0
	var h := 104.0
	var y := 0.0
	for archive: Dictionary in archives:
		var titre := D.text(liste, 8, y + 42, "SAISON " + G.season_label(archive.get("season")), 34, C.IVORY, 800, 620)
		titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
		for an: Dictionary in annees:
			if int(an.get("season", -1)) != int(archive.get("season", 0)): continue
			D.text(liste, w * 2 + 8, y + 40, "%s · %s" % [P.plural(int(an.get("matches", 0)), "match", "matchs"), P.plural(int(an.get("rivalries", 0)), "rivalité intense", "rivalités intenses")], 24, C.MUTED, 600, 620, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 62
		var titres: Array = World.titles(archive).filter(func(t: Dictionary): return t.get("clubId") != null)
		if titres.is_empty() and archive.get("champion") != null: titres = [{"leagueId": "", "clubId": archive.champion}]
		for i in titres.size():
			var ligue := str(titres[i].get("leagueId", "")) if titres[i].get("leagueId") != null else ""
			var id: Variant = titres[i].clubId
			var notre: bool = Vue.same(id, page.own.get("id"))
			var carte := _carte(liste, Rect2((i % 2) * (w + 16), y + (i / 2) * (h + 12), w, h), "RivalryChampion_%s_%d" % [G.n(archive.get("season")), i], Charte.SELECTION if notre else Charte.PANNEAU_2)
			D.rect(carte, Rect2(0, 12, 6, h - 24), Tag.couleur(ligue, page.app.model), 3)
			_trophee(carte, ligue, Rect2(16, 8, 88, 88))
			_ecusson(page, carte, _cle(page, id), Rect2(116, 18, 66, 68))
			var club: String = page._club(_cle(page, id))
			_nom_centre(carte, Rect2(200, 10, w - 216, h - 20), page._division(ligue if not ligue.is_empty() else null) + " · " + club, 28, Charte.DORE if notre else C.IVORY)
			Pieces.rendre_cliquable(carte, Vector2(w, h), func(): page.app.navigation_controller.open_entity({"kind": "club", "id": str(int(id))}), "RivalryChampionLien_%s_%d" % [G.n(archive.get("season")), i], "Champion, %s" % club, "", Charte.RAYON_CARTE)
		y += ceili(titres.size() / 2.0) * (h + 12) + 18
	liste.custom_minimum_size = Vector2(C.px(w * 2 + 16), C.px(y))

## Les identifiants relus d'une sauvegarde sont parfois des nombres à virgule.
static func _cle(page: Control, id: Variant) -> Variant:
	if page.identities.has(id): return id
	for connu: Variant in page.identities:
		if Vue.same(connu, id): return connu
	return id

## À droite : notre vitrine (titres d'avant et de la carrière), le duel le plus chaud de la dernière saison, les archives.
static func _vitrine(page: Control, annees: Array) -> void:
	var panel := D.panel(page.workspace, Rect2(LEFT + 16, 0, RIGHT, HEIGHT), "Notre vitrine", "shield", "", "RivalryArchiveContext")
	var w := RIGHT - 32.0
	var histoire: Dictionary = page.app.model.get("club", {}).get("palmares", {}) if page.app.model.get("club", {}).get("palmares") is Dictionary else {}
	var titres := int(histoire.get("totalTitles", 0))
	var tete := _carte(panel, Rect2(16, 68, w, 250), "RivalryShowcase", Charte.PANNEAU_3)
	D.photo(tete, "trophy", Rect2(0, 0, w, 250))
	D.rect(tete, Rect2(0, 0, w, 250), Color(Charte.NUIT, .5), Charte.RAYON_CARTE)
	_ecusson(page, tete, page.own.get("id"), Rect2(32, 36, 168, 178))
	var nombre := D.text(tete, 236, 134, str(titres), 110, Charte.DORE if titres > 0 else C.IVORY, 800, 200)
	nombre.add_theme_font_override("font", Charte.TITRE_FICHE)
	nombre.name = "RivalryShowcaseTitles"
	D.text(tete, 238, 190, "titre au palmarès" if titres == 1 else "titres au palmarès" if titres > 1 else "titre : le premier est à prendre", 30, C.IVORY, 800, w - 260)
	if int(histoire.get("founded", 0)) > 0: D.text(tete, 238, 226, "Club fondé en %d" % int(histoire.founded), 25, C.MUTED, 600, w - 260)
	var y := 334.0
	var bas := HEIGHT - 92.0
	# Saison close : le duel le plus chaud, puis nos dernières lignes de palmarès.
	if not annees.is_empty() and annees[0].get("mostIntense") != null:
		var ids := str(annees[0].mostIntense).split(":")
		var tension := -1
		for p: Dictionary in page.data.get("pairs", []):
			if page._pair_key(p) == str(annees[0].mostIntense): tension = Vue.tension(p)
		var duel := _carte(panel, Rect2(16, y, w, 226), "RivalryHottest")
		D.text(duel, 24, 40, "LE DUEL LE PLUS CHAUD · " + G.season_label(annees[0].get("season")), 25, Charte.DORE, 800, w - 48)
		for k in mini(2, ids.size()):
			var cx := 160.0 if k == 0 else w - 160.0
			var id: Variant = _cle(page, int(ids[k]))
			_ecusson(page, duel, id, Rect2(cx - 50, 60, 100, 106))
			D.text(duel, cx, 204, page._club(id), 26, C.IVORY, 800, 290, HORIZONTAL_ALIGNMENT_CENTER)
		var chaleur := Vue.level(tension)
		if not chaleur.is_empty():
			D.text(duel, w / 2.0, 140, str(tension), 72, chaleur[2], 800, 160, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_EXTRA)
			D.text(duel, w / 2.0, 178, "TENSION", 24, C.MUTED, 700, 160, HORIZONTAL_ALIGNMENT_CENTER)
		y += 242
	var faits: Array = histoire.get("recent", [])
	for i in faits.size():
		if y + 92 > bas - 12: break
		var fait: Dictionary = faits[i]
		var titre: bool = fait.get("kind") == "titre"
		var ligne := _carte(panel, Rect2(16, y, w, 92), "RivalryShowcaseLine%d" % i)
		if titre: _trophee(ligne, str(fait.get("competition", "")), Rect2(14, 8, 76, 76))
		elif S.count_text(fait.get("rank")) != "—": D.text(ligne, 52, 62, str(int(fait.rank)) + ("re" if int(fait.rank) == 1 else "e"), 42, C.IVORY, 800, 80, HORIZONTAL_ALIGNMENT_CENTER)
		else: _trophee(ligne, str(fait.get("competition", "")), Rect2(14, 8, 76, 76))
		D.text(ligne, 108, 42, str(fait.get("text", "")), 29, Charte.DORE if titre else C.IVORY, 800, w - 290)
		D.text(ligne, 108, 74, Palmares.competition(page.app.model, str(fait.get("competition", ""))), 24, C.MUTED, 600, w - 290)
		D.text(ligne, w - 20, 58, str(fait.get("season", "")), 28, C.IVORY, 700, 150, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 104
	_pretendants(page, panel, y, bas)
	var ouvrir := Vue._pill(panel, Rect2(16, HEIGHT - 80, w, 62), "Ouvrir les archives des championnats  →", false, func(): page.app.ClubViews.season_archives(page.app), "RivalryOpenSeasonArchives", 27)
	Vue._gold(ouvrir)

## Les autres clubs du championnat, dans la place qui reste : ils visent le même trophée.
static func _pretendants(page: Control, panel: Control, y: float, bas: float) -> void:
	var nous := _ligue_du_club(page, page.own.get("id"))
	var clubs: Array = []
	for l: Dictionary in Actus.ligues(page.app.model):
		if l.id == nous: clubs = (l.rows as Array).filter(func(c: Dictionary): return not Vue.same(c.get("id"), page.own.get("id")))
	if clubs.is_empty() or bas - y < 250.0: return
	D.text(panel, 24, y + 34, "ILS VISENT LE MÊME TROPHÉE", 26, Charte.DORE, 800, RIGHT - 48)
	var colonnes := ceili(clubs.size() / 2.0)
	var pas := (RIGHT - 32.0) / colonnes
	var h := minf(130.0, (bas - y - 62.0) / 2.0)
	for i in clubs.size():
		var club: Dictionary = clubs[i]
		var case := Control.new()
		case.name = "RivalryContender%d" % i
		panel.add_child(case)
		D.place(case, Rect2(16 + (i % colonnes) * pas, y + 52 + (i / colonnes) * h, pas, h))
		var cote := minf(pas - 22.0, h - 44.0)
		Monde._crest(case, club, Rect2((pas - cote) / 2.0, 4, cote, cote))
		D.text(case, pas / 2.0, h - 14, G.club_abbr(club), 24, C.MUTED, 700, pas - 4, HORIZONTAL_ALIGNMENT_CENTER)
		Pieces.rendre_cliquable(case, Vector2(pas, h - 4), func(): page.app.navigation_controller.open_entity({"kind": "club", "id": str(int(club.id))}), "RivalryContenderLien%d" % i, G.club_name(club), G.club_name(club), Charte.RAYON_CARTE)

# --- Carnet complet ---------------------------------------------------------------------------------------------

## Une carte par championnat : son duel le plus chaud, ou sa prochaine affiche tant que personne n'y a joué.
static func territoires(page: Control) -> void:
	var panel := D.panel(page.workspace, Rect2(0, 0, WIDTH, HEIGHT), "Carnet des territoires", "flag", "", "RivalryWorldNotebook")
	D.text(panel, WIDTH - 24, 39, "Le choc de chaque championnat", 25, C.MUTED, 600, 600, HORIZONTAL_ALIGNMENT_RIGHT)
	var ligues := Actus.ligues(page.app.model).filter(func(l: Dictionary): return not l.id in COUPES)
	var avenir := {}
	for f: Dictionary in Actus.a_venir(page.app.model, Actus.ligues(page.app.model)):
		if not avenir.has(f.ligue): avenir[f.ligue] = f
	var ligue_de := {}
	for l: Dictionary in ligues:
		for club: Dictionary in l.rows: ligue_de[G.n(club.get("id"))] = l.id
	var chauds := {}
	for p: Dictionary in page.data.get("pairs", []):
		var id: String = ligue_de.get(G.n(p.get("a")), "")
		if id.is_empty() or id != ligue_de.get(G.n(p.get("b")), ""): continue
		if not chauds.has(id) or Vue.tension(p) > Vue.tension(chauds[id]): chauds[id] = p
	var rangs := maxi(3, ceili(ligues.size() / 3.0))
	var w := (WIDTH - 64.0) / 3.0
	var h := (HEIGHT - 84.0 - (rangs - 1) * 16.0) / rangs
	for i in ligues.size():
		var id: String = ligues[i].id
		var carte := _carte(panel, Rect2(16 + (i % 3) * (w + 16), 68 + (i / 3) * (h + 16), w, h), "RivalryTerritory_" + id.validate_node_name())
		_territoire(page, carte, Vector2(w, h), id, chauds.get(id, {}), avenir.get(id, {}))

static func _territoire(page: Control, carte: Control, taille: Vector2, ligue: String, duel: Dictionary, affiche: Dictionary) -> void:
	var w := taille.x
	var h := taille.y
	var teinte := Tag.couleur(ligue, page.app.model)
	D.rect(carte, Rect2(0, 0, w, 54), teinte, Charte.RAYON_CARTE)
	D.rect(carte, Rect2(0, 38, w, 16), teinte)
	D.text(carte, 22, 38, page._division(ligue).to_upper(), 28, Charte.PANNEAU, 800, w - 110)
	var libelle: String = page._division(ligue)
	var action := func(): _vers_ligue(page, ligue)
	if duel.is_empty() and affiche.is_empty():
		_trophee(carte, ligue, Rect2(w / 2.0 - 90, 70, 180, h - 86))
		Pieces.rendre_cliquable(carte, taille, action, "RivalryTerritoryLien_" + ligue.validate_node_name(), libelle, "", Charte.RAYON_CARTE)
		return
	var a: Variant = duel.get("a") if not duel.is_empty() else affiche.home.get("id")
	var b: Variant = duel.get("b") if not duel.is_empty() else affiche.away.get("id")
	for k in 2:
		var cx := 142.0 if k == 0 else w - 142.0
		var id: Variant = _cle(page, a if k == 0 else b)
		_ecusson(page, carte, id, Rect2(cx - 58, 70, 116, 122))
		D.text(carte, cx, h - 58, page._club(id), 26, Charte.DORE if Vue.same(id, page.own.get("id")) else C.IVORY, 800, 262, HORIZONTAL_ALIGNMENT_CENTER)
	var milieu := w / 2.0
	libelle += ", %s contre %s" % [page._club(_cle(page, a)), page._club(_cle(page, b))]
	if duel.is_empty():
		var compte := D.text(carte, milieu, 152, Monde._j_moins(page, affiche.date), 74, C.IVORY, 800, 230, HORIZONTAL_ALIGNMENT_CENTER)
		compte.add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(carte, milieu, 192, "Premier duel" if page.data.get("pairs", []).is_empty() else "Prochain duel", 24, C.MUTED, 700, 230, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(carte, milieu, h - 20, _jour(affiche.date), 25, teinte, 700, w - 40, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var tension := Vue.tension(duel)
		var chaleur := Vue.level(tension)
		if not chaleur.is_empty():
			D.text(carte, milieu, 142, str(tension), 78, chaleur[2], 800, 220, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_FICHE)
			Vue._level_pill(carte, Rect2(milieu - 76, 160, 152, 36), chaleur, "RivalryTerritoryLevel")
		var bilan := {"wins": duel.get("winsA", 0), "draws": duel.get("draws", 0), "losses": duel.get("winsB", 0)}
		D.text(carte, 24, h - 18, S.count_text(bilan.wins), 27, Vue.WIN, 800, 60)
		Vue._split(carte, Rect2(84, h - 34, w - 168, 13), bilan)
		D.text(carte, w - 24, h - 18, S.count_text(bilan.losses), 27, Vue.LOSS, 800, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		D.text(carte, milieu, 222, P.plural(int(duel.get("games", 0)), "match", "matchs"), 24, C.MUTED, 700, 170, HORIZONTAL_ALIGNMENT_CENTER)
		action = func(): _ouvrir_duel(page, duel)
	Pieces.rendre_cliquable(carte, taille, action, "RivalryTerritoryLien_" + ligue.validate_node_name(), libelle, "", Charte.RAYON_CARTE)

## Ouvre Confrontations sur ce duel, à sa page de la liste.
static func _ouvrir_duel(page: Control, duel: Dictionary) -> void:
	var cle: String = page._pair_key(duel)
	page.active = 0
	page.state.merge({"tab": 0, "all_clubs": true, "only_club": false, "page": 0, "selected_pair": cle}, true)
	var ordre := Vue.listed(page)
	for i in ordre.size():
		if page._pair_key(ordre[i]) == cle: page.state.page = i / Vue.PER_PAGE
	page._display()
