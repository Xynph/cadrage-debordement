extends Control
## Le registre des confrontations reste indexé par les identifiants du monde.
const FocusLater := preload("res://ui/focus_later.gd")
const C = preload("res://ui/immersive08/components.gd")
const CarteClub = preload("res://ui/carte_club_survol.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const S = preload("res://ui/data_semantics.gd")
const Legacy = preload("res://ui/immersive08/legacy_style.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const SeasonPreparation = preload("res://ui/immersive08/season_preparation.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Link = preload("res://ui/entity_link.gd")
const Charte = preload("res://ui/charte.gd")
const WIDTH := 2248
const LEFT := 1410
const RIGHT := 822
const PRIMARY := Color("106d43")
const PHASES := {"league": "Championnat", "pool":"Poules", "barrage": "Barrage", "elimination": "Match de barrage", "r16":"Huitième de finale", "quarter":"Quart de finale", "semi": "Demi-finale", "final": "Finale", "access": "Barrage d’accession"}
const TABS := ["Confrontations", "Échos des clubs", "Palmarès", "Carnet complet"]
const TAB_ICONS := ["tactic", "mail", "trophy", "save"]

var app: Control
var data: Dictionary
var state: Dictionary
var identities := {}
var active := 0
var workspace: Control
var tabs: Array[Button] = []
var panel_title: Label
var own: Dictionary

static func build(owner_app: Control, canvas: Control) -> void:
	var page: Control = load("res://ui/immersive08/rivalry_canvas.gd").new()
	page.app = owner_app
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, WIDTH, 1240))
	page._build()

func _build() -> void:
	name = "CarnetMonde"
	data = app.model.get("clubLife", {}).get("clubWorld", {})
	if not app.management_ui.get("rivalry") is Dictionary: app.management_ui.rivalry = {}
	state = app.management_ui.rivalry
	active = clampi(int(state.get("tab", 0)), 0, TABS.size() - 1)
	own = app.model.get("club", {})
	for league: Dictionary in app.model.get("leagues", []):
		for club: Dictionary in league.get("rows", []): identities[club.get("id")] = club
	for club: Dictionary in app.model.get("meta", {}).get("catalogue", []):
		if not identities.has(club.get("id")): identities[club.get("id")] = club
	identities[own.get("id")] = own
	_hero()
	_navigation()
	workspace = Control.new()
	workspace.name = "RivalryWorkspace"
	add_child(workspace)
	D.place(workspace, Rect2(0, 396, WIDTH, 828))
	_display()

func _hero() -> void:
	var hero := D.panel(self, Rect2(0, 0, WIDTH, 312), "", "", "", "RivalryHero")
	hero.clip_contents = true
	var japan := SeasonPreparation.is_japan(app.model.meta)
	var champ := SeasonPreparation.is_champ(app.model.meta)
	var ground := P.fixture_ground(app.model.meta,G.photo_stade(app.model.club))
	D.photo(hero, ground, Rect2(938, 0, 1310, 312),.48 if ground != "stadium" else 0.0)
	C.veil(hero)
	D.text(hero, 26, 112, "LES TERRITOIRES DU RUGBY", 68, C.IVORY, 800, 1125).add_theme_font_override("font", Charte.TITRE_FICHE)
	D.text(hero, 28, 170, G.club_name(own) + "  ·  Saison " + G.season_label(app.model.meta.get("season")), 30, C.IVORY, 600, 1046)
	var pairs: Array = data.get("pairs", [])
	var club_pairs := pairs.filter(func(pair: Dictionary): return own.get("id") in [pair.get("a"), pair.get("b")])
	for i in 3:
		var x := 28 + i * 337
		var tile := D.rect(hero, Rect2(x, 223, 321, 73), Color("112621"), 7, Color("44634f"))
		_icon(tile, ["tactic", "shield", "trophy"][i], Rect2(16, 19, 35, 35), C.GOLD)
		D.text(tile, 64, 29, ["Duels suivis", "Duels du club", "Saisons archivées"][i], 24, C.MUTED, 600, 169)
		var number: int = [pairs.size(), club_pairs.size(), data.get("archives", []).size()][i]
		D.text(tile, 290, 53, str(number) if not data.is_empty() else "—", 44, C.IVORY, 800, 76, HORIZONTAL_ALIGNMENT_RIGHT)
		var cible := i
		Pieces.rendre_cliquable(tile, Vector2(321, 73), func(): _ouvrir_depuis_tuile(cible), "RivalryHeroTileLien" + str(i), "%s %d" % [["Duels suivis", "Duels du club", "Saisons archivées"][i], number], "", 7)
	var preparation := SeasonPreparation.data(app.model.meta)
	if not preparation.is_empty():
		var title := "Préparation · " + World.name_for(app.model, str(app.model.meta.get("leagueId", "srp")))
		var section := "ChampPreparation" if champ else "JapanPreparation" if japan else "PacificPreparation"
		var card := D.panel(hero,Rect2(1484,28,735,256),title,"calendar","",section)
		D.text(card,24,110,World.preparation_note(preparation),33,C.IVORY,700,685)
		var advance := D.button(card,Rect2(24,182,687,53),app.primary_text().trim_suffix("  →"),app.primary_action,false,app.continue_icon(),false,app.accent,section+"Advance")
		advance.disabled = app.waiting

## Tuile du bandeau : mène à l'onglet qui détaille le chiffre (duels du club : filtre « Notre club »).
func _ouvrir_depuis_tuile(index: int) -> void:
	active = 2 if index == 2 else 0
	state.tab = active
	if index < 2:
		state.only_club = index == 1
		state.page = 0
	_display()

func _navigation() -> void:
	for i in TABS.size():
		var control := D.button(self, Rect2(i * 289, 328, 275, 53), TABS[i], func():
			active = i
			state.tab = i
			_display(), i == active, TAB_ICONS[i], false, PRIMARY, "RivalryTab" + str(i))
		tabs.append(control)
	for entry: Array in [[1486, "Classements", "trophy"], [1691, "Calendrier", "calendar"], [1896, "Parcours du manager", "flag"]]:
		var destination: String = "Carrière" if entry[1] == "Parcours du manager" else entry[1]
		var libelle: String = preload("res://ui/accord_manager.gd").a(app.model, entry[1], "Parcours de la manager") if destination == "Carrière" else str(entry[1])
		D.button(self, Rect2(entry[0], 333, 352 if destination == "Carrière" else 192, 43), libelle, func(): app._navigate(destination), false, entry[2], true, PRIMARY, "Section_" + destination)

func _display() -> void:
	_clear(workspace)
	for i in tabs.size():
		D.tab_state(tabs[i],Vector2(275,53),i==active,TAB_ICONS[i])
	match active:
		0: _pairs()
		1: _echoes()
		2: _archives()
		3: _world()

func _pairs() -> void:
	var panel := D.panel(workspace, Rect2(0, 0, LEFT, 828), "Les confrontations suivies", "tactic", "", "RivalryPairs")
	var only_club: bool = state.get("only_club", false)
	for i in 2:
		D.button(panel, Rect2(17 + i * 237, 67, 223, 40), "Notre club" if i == 1 else "Tous les clubs", func():
			state.only_club = i == 1
			state.page = 0
			_display()
			var focus := workspace.find_child("RivalryFilter" + str(i), true, false) as Button
			if focus != null: FocusLater.grab(focus), false, "shield" if i == 1 else "people", true, PRIMARY, "RivalryFilter" + str(i))
		D.tab_state(panel.get_node("RivalryFilter" + str(i)) as Button, Vector2(223, 40), (i == 1) == only_club, "shield" if i == 1 else "people")
	var pairs: Array = data.get("pairs", [])
	if only_club: pairs = pairs.filter(func(pair: Dictionary): return own.get("id") in [pair.get("a"), pair.get("b")])
	var selected := str(state.get("selected_pair", ""))
	var pages := maxi(1, ceili(float(pairs.size()) / 10.0))
	state.page = clampi(int(state.get("page", 0)), 0, pages - 1)
	var visible := pairs.slice(int(state.page) * 10, (int(state.page) + 1) * 10)
	if not visible.is_empty() and not visible.any(func(pair: Dictionary): return _pair_key(pair) == selected): selected = _pair_key(visible[0])
	if not visible.is_empty():
		var header := D.rect(panel, Rect2(1, 120, LEFT - 2, 38), Color("1c2829"), 4)
		D.text(header, 23, 27, "FACE-À-FACE", 23, C.IVORY, 700, 320)
		D.text(header, 767, 27, "MATCHS", 23, C.MUTED, 600, 101, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(header, 956, 27, "V / N / V", 23, C.MUTED, 600, 180, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(header, 1219, 27, "TENSION DU DUEL", 23, C.MUTED, 600, 270, HORIZONTAL_ALIGNMENT_CENTER)
	var pair_selected: Dictionary = {}
	for i in visible.size():
		var pair: Dictionary = visible[i]
		if _pair_key(pair) == selected: pair_selected = pair
		_pair_row(panel, pair, i, _pair_key(pair) == selected)
	if visible.is_empty(): _first_fixtures(panel)
	if not pairs.is_empty(): Pieces.pastille(panel, 23, 778, P.plural(pairs.size(), "duel", "duels"), "tactic", "RivalryDuelCount")
	_pager(panel, "page", pages, 957, 778)
	_duel(pair_selected)

## Avant la première journée : les affiches à venir du club tiennent lieu de mémoire des duels.
func _upcoming() -> Array:
	var result: Array = []
	for fixture: Dictionary in app.model.get("calendar", []):
		if fixture.get("played", false): continue
		var home: Dictionary = fixture.get("home", {}) if fixture.get("home") is Dictionary else {}
		var away: Dictionary = fixture.get("away", {}) if fixture.get("away") is Dictionary else {}
		if own.get("id") not in [home.get("id"), away.get("id")]: continue
		result.append(fixture)
		if result.size() >= 8: break
	return result

func _first_fixtures(panel: Panel) -> void:
	D.text(panel, 26, 150, "Tes premières affiches", 28, C.IVORY, 600, LEFT - 49)
	var upcoming := _upcoming()
	for i in upcoming.size():
		var fixture: Dictionary = upcoming[i]
		var home: Dictionary = fixture.get("home", {})
		var is_home: bool = home.get("id") == own.get("id")
		var opponent: Dictionary = fixture.get("away", {}) if is_home else home
		var row := D.rect(panel, Rect2(2, 180 + 70 * i, LEFT - 4, 62), Color.TRANSPARENT, 3)
		row.name = "RivalryFirstFixture" + str(i)
		# Rayure une ligne sur deux commune (ui/survol_ligne.gd), derrière les textes de la ligne.
		var rayure = load("res://ui/survol_ligne.gd").rayure(row, i)
		if rayure != null:
			row.move_child(rayure, 0)
			rayure.position = Vector2.ZERO
			rayure.size = row.size
		_crest(row, opponent.get("id"), Rect2(18, 9, 43, 43))
		D.text(row, 78, 40, G.club_name(opponent) if not opponent.is_empty() else "Adversaire à confirmer", 29, C.IVORY, 700, 700)
		D.text(row, 800, 40, P.fixture_date(fixture), 25, C.MUTED, 600, 360)
		D.text(row, 1190, 40, "À domicile" if is_home else "À l’extérieur", 25, C.MINT if is_home else C.MUTED, 600, 200, HORIZONTAL_ALIGNMENT_RIGHT)

func _pair_row(parent: Panel, pair: Dictionary, index: int, selected: bool) -> void:
	var a: Variant = pair.get("a")
	var b: Variant = pair.get("b")
	var key := _pair_key(pair)
	var id := "RivalryPair_" + key.replace(":", "_")
	var row := D.button(parent, Rect2(2, 158 + 60 * index, LEFT - 4, 60), "", func():
		state.selected_pair = key
		_display()
		var focus := workspace.find_child(id, true, false) as Button
		if focus != null: FocusLater.grab(focus), false, "", false, PRIMARY, id)
	row.set_meta("pair_key", key)
	row.accessibility_name = _club(a) + " contre " + _club(b)
	# Rayure une ligne sur deux, survol et appui communs (ui/survol_ligne.gd) ; jamais de vert de sélection.
	load("res://ui/survol_ligne.gd").appliquer(row, selected, Color.TRANSPARENT, app.accent).rang_fixe = index
	_crest(row, a, Rect2(18, 9, 43, 43))
	D.text(row, 73, 37, _club(a), 27, C.IVORY, 700, 260)
	D.text(row, 359, 37, "VS", 22, C.GOLD, 700, 41, HORIZONTAL_ALIGNMENT_CENTER)
	_crest(row, b, Rect2(392, 9, 43, 43))
	D.text(row, 445, 37, _club(b), 27, C.IVORY, 700, 272)
	D.text(row, 767, 37, S.count_text(pair.get("games")), 27, C.IVORY, 700, 80, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(row, 956, 37, "%s / %s / %s" % [S.count_text(pair.get("winsA")), S.count_text(pair.get("draws")), S.count_text(pair.get("winsB"))], 26, C.IVORY, 600, 185, HORIZONTAL_ALIGNMENT_CENTER)
	var tension := S.count_text(pair.get("tension"))
	if tension != "—": D.bar(row, Rect2(1098, 26, 184, 9), float(tension), C.AMBER)
	D.text(row, 1375, 37, tension, 29, C.AMBER, 700, 84, HORIZONTAL_ALIGNMENT_RIGHT)

func _duel(pair: Dictionary) -> void:
	var panel := D.panel(workspace, Rect2(LEFT + 16, 0, RIGHT, 828), "Le dossier du duel", "shield", "", "RivalryDuel")
	var image := D.photo(panel, "club-forest", Rect2(15, 68, RIGHT - 30, 161))
	image.tooltip_text = "Le territoire du club"
	if pair.is_empty():
		var first: Array = _upcoming()
		D.text(panel, 23, 292, "Ta première affiche" if not first.is_empty() else "Les duels de la saison", 35, C.IVORY, 800, RIGHT - 46)
		if not first.is_empty():
			var fixture: Dictionary = first[0]
			var home: Dictionary = fixture.get("home", {})
			var opponent: Dictionary = fixture.get("away", {}) if home.get("id") == own.get("id") else home
			D.text(panel, 23, 445, G.club_name(opponent), 44, C.GOLD, 800, RIGHT - 46)
			D.text(panel, 23, 495, P.fixture_date(fixture), 30, C.IVORY, 600, RIGHT - 46)
		_notice(panel, Rect2(23, 674, RIGHT - 46, 132), str(data.get("notice", "")))
		return
	var a: Variant = pair.get("a")
	var b: Variant = pair.get("b")
	_crest(panel, a, Rect2(117, 249, 91, 91))
	_crest(panel, b, Rect2(614, 249, 91, 91))
	D.text(panel, 411, 312, "VS", 54, C.GOLD, 800, 151, HORIZONTAL_ALIGNMENT_CENTER)
	_nom_club(panel, a, Rect2(13, 337, 299, 40), "RivalryDuelClubA")
	_nom_club(panel, b, Rect2(509, 337, 299, 40), "RivalryDuelClubB")
	D.line(panel, Vector2(22, 390), Vector2(RIGHT - 22, 390))
	var entries := [["Victoires", "winsA", C.MINT], ["Nuls", "draws", C.MUTED], ["Victoires", "winsB", C.MINT]]
	for i in entries.size():
		var x := 18 + i * 268
		var tile := D.rect(panel, Rect2(x, 410, 251, 110), Color("152522"), 7, C.LINE)
		D.text(tile, 125, 41, entries[i][0], 26, C.MUTED, 600, 223, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(tile, 125, 87, S.count_text(pair.get(entries[i][1])), 47, entries[i][2], 800, 225, HORIZONTAL_ALIGNMENT_CENTER)
	var matchs := int(pair.get("games", 0))
	Pieces.pastille(panel, 23, 536, "%s · %s" % [P.plural(matchs, "match", "matchs"), G.season_label(pair.get("lastSeason"))], "calendar", "RivalryPairLast", "Dernière rencontre en saison %s" % G.season_label(pair.get("lastSeason")), Pieces.BLEU, Charte.PANNEAU_3, func(): _ouvrir_depuis_tuile(2))
	if pair.get("lastWinner") != null:
		D.text(panel, 23, 604, "Dernier vainqueur · " + _club(pair.lastWinner), 28, C.MINT, 700, RIGHT - 45)
	D.text(panel, 23, 648, "Intensité du duel · " + S.count_text(pair.get("tension")) + " / 100", 27, C.GOLD, 700, RIGHT - 45)
	_notice(panel, Rect2(23, 682, RIGHT - 46, 120), str(data.get("notice", "")))

func _echoes() -> void:
	var panel := D.panel(workspace, Rect2(0, 0, LEFT, 828), "Les échos des clubs", "mail", "", "RivalryEchoes")
	var events: Array = data.get("events", [])
	var pages := maxi(1, ceili(float(events.size()) / 4.0))
	state.echo_page = clampi(int(state.get("echo_page", 0)), 0, pages - 1)
	var visible := events.slice(int(state.echo_page) * 4, (int(state.echo_page) + 1) * 4)
	if visible.is_empty(): D.text(panel, 25, 112, "Aucun résultat", 31, C.MUTED, 500, LEFT - 47)
	for i in visible.size():
		var event: Dictionary = visible[i]
		var card := D.button(panel, Rect2(16, 65 + i * 171, LEFT - 32, 157), "", func(): _echo_detail(event), false, "", false, PRIMARY, "RivalryEcho_" + str(i))
		card.accessibility_name = "Lire l’écho du match " + _club(event.get("a")) + " – " + _club(event.get("b"))
		card.add_theme_stylebox_override("normal", C.box(Color("152221"), C.LINE, 7, 0))
		var week: Variant = event.get("week", event.get("round"))
		var timing := "Saison " + G.season_label(event.get("season"))
		if S.count_text(week) != "—": timing += " · Semaine " + G.n(int(week) + 1)
		if app.model.meta.get("mode") == "world" and event.has("leagueId"): timing += " · " + _division(event.leagueId)
		var phase_label := str(event.get("phaseLabel", PHASES.get(event.get("phase"), "Compétition")))
		D.text(card, 19, 28, timing + "  ·  " + phase_label, 24, C.GOLD, 600, LEFT - 70)
		D.text(card, 19, 66, "%s   %s – %s   %s" % [_club(event.get("a")), S.count_text(event.get("home")), S.count_text(event.get("away")), _club(event.get("b"))], 35, C.IVORY, 700, LEFT - 73)
		var reaction := "Réaction de " + _club(event.get("clubId")) + " · « " + str(event.get("reaction", "")) + " »"
		var excerpt := C.wrap(reaction, 21, C.MUTED)
		excerpt.max_lines_visible = 2
		excerpt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(excerpt)
		D.place(excerpt, Rect2(19, 80, LEFT - 97, 54))
		D.text(card, LEFT - 66, 142, "Lire l’écho  ›", 22, C.GOLD, 700, 126, HORIZONTAL_ALIGNMENT_RIGHT)
	_pager(panel, "echo_page", pages, 957, 778)
	var context := D.panel(workspace, Rect2(LEFT + 16, 0, RIGHT, 828), "La mémoire du terrain", "ball", "", "RivalryEchoContext")
	D.photo(context, G.photo_stade(app.model.club), Rect2(17, 68, RIGHT - 34, 251))
	Pieces.tuile(context, Rect2(24, 345, 230, 92), str(events.size()), "résultats suivis", C.IVORY, "RivalryResultCount", 46)
	_notice(context, Rect2(24, 397, RIGHT - 49, 148), str(data.get("notice", "")))
	if not visible.is_empty() and visible[0].get("winner") != null and visible[0].get("home") == visible[0].get("away"):
		D.text(context, 24, 584, "Vainqueur après départage", 28, C.GOLD, 600, RIGHT - 48)
		D.text(context, 24, 619, _club(visible[0].winner), 31, C.IVORY, 700, RIGHT - 48)

## Écho d'un match : petite fenêtre visuelle (écussons, score, réaction du banc, pression et tension en tuiles).
func _echo_detail(event: Dictionary) -> void:
	var fond := Fenetre.ouvrir(self, "RivalryEchoDetail", "ÉCHO DU MATCH", "mail", 1000, 600)
	_crest(fond, event.get("a"), Rect2(110, 86, 120, 130))
	_crest(fond, event.get("b"), Rect2(770, 86, 120, 130))
	var score := D.text(fond, 500, 176, "%s – %s" % [S.count_text(event.get("home")), S.count_text(event.get("away"))], 70, C.IVORY, 800, 360, HORIZONTAL_ALIGNMENT_CENTER)
	score.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	score.name = "RivalryEchoScore"
	_nom_club(fond, event.get("a"), Rect2(5, 226, 330, 40), "RivalryEchoClubA")
	_nom_club(fond, event.get("b"), Rect2(665, 226, 330, 40), "RivalryEchoClubB")
	if event.get("winner") != null and event.get("home") == event.get("away"):
		var texte := "Départage · " + _club(event.winner)
		var largeur := Pieces.largeur_pastille(texte, "trophy")
		Pieces.pastille(fond, 500 - largeur / 2.0, 200, texte, "trophy", "RivalryEchoDepartage", "", Pieces.ORANGE, Charte.PANNEAU_3)
	var carte := D.rect(fond, Rect2(28, 290, 944, 130), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "RivalryEchoReaction"
	var icone := C.icon("people", 22, Charte.DORE)
	carte.add_child(icone)
	D.place(icone, Rect2(22, 18, 22, 22))
	D.text(carte, 54, 36, _club(event.get("clubId")).to_upper(), 22, Charte.DORE, 700, 860)
	var lignes := D.words("« " + str(event.get("reaction", "")) + " »", 70, 2)
	for i in lignes.size(): D.text(carte, 24, 78 + i * 30, lignes[i], 25, Charte.IVOIRE, 500, 900, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in 2:
		var cle: String = ["pressure", "tension"][i]
		var valeur := int(event.get(cle, 0)) if S.count_text(event.get(cle)) != "—" else -1
		var tuile := Pieces.tuile(fond, Rect2(28 + i * 480, 440, 464, 110), "—" if valeur < 0 else "%d" % valeur, ["pression", "tension du duel"][i], Pieces.ORANGE if i == 0 else Pieces.ROUGE, "RivalryEcho" + ["Pression", "Tension"][i], 46, "", ["heart", "tactic"][i], true)
		if valeur >= 0: D.bar(tuile, Rect2(12, 12, 440, 8), float(valeur), Pieces.ORANGE if i == 0 else Pieces.ROUGE)

func _archives() -> void:
	var panel := D.panel(workspace, Rect2(0, 0, LEFT, 828), "Le palmarès", "trophy", "", "RivalryArchives")
	var scroll := ScrollContainer.new()
	scroll.name = "RivalryArchiveScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	D.place(scroll, Rect2(19, 72, LEFT - 38, 734))
	var list := C.v(12)
	C.fill(list)
	scroll.add_child(list)
	var archives: Array = data.get("archives", [])
	var years: Array = data.get("years", [])
	if archives.is_empty() and years.is_empty(): list.add_child(C.wrap("Aucun palmarès", 29, C.MUTED, true))
	for archive: Dictionary in archives:
		var card := C.card("Saison " + G.season_label(archive.get("season")))
		list.add_child(card)
		var body := C.content(card)
		var titles := World.titles(archive)
		if not titles.is_empty():
			for champion: Dictionary in titles:
				if champion.get("clubId") != null:
					body.add_child(C.wrap(_division(champion.get("leagueId")) + " · " + _club(champion.get("clubId")), 29, C.IVORY, true, 700))
		elif archive.get("champion") != null:
			body.add_child(C.wrap(_club(archive.champion), 29, C.IVORY, true, 700))
	for year: Dictionary in years:
		list.add_child(C.wrap("Saison %s · %s · %s" % [G.season_label(year.get("season")), P.plural(int(year.get("matches", 0)), "match", "matchs"), P.plural(int(year.get("rivalries", 0)), "rivalité intense", "rivalités intenses")], 26, C.MUTED, true))
	var context := D.panel(workspace, Rect2(LEFT + 16, 0, RIGHT, 828), "Les saisons de la carrière", "calendar", "", "RivalryArchiveContext")
	D.photo(context, "trophy", Rect2(17, 69, RIGHT - 34, 302))
	Pieces.tuile(context, Rect2(24, 400, 230, 92), str(years.size()), "saisons suivies", C.IVORY, "RivalrySeasonCount", 46)
	_notice(context, Rect2(24, 453, RIGHT - 49, 132), str(data.get("notice", "")))
	D.button(context, Rect2(22, 744, RIGHT - 44, 60), "Ouvrir les archives des championnats", func(): app.ClubViews.season_archives(app), false, "arrow", false, PRIMARY, "RivalryOpenSeasonArchives")

func _world() -> void:
	var panel := D.panel(workspace, Rect2(0, 0, WIDTH, 828), "Carnet des territoires", "flag", "", "RivalryWorldNotebook")
	var content: Control = app.WorldViews.build(app)
	panel.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 19 * C.density
	content.offset_top = 68 * C.density
	content.offset_right = -19 * C.density
	content.offset_bottom = -18 * C.density
	Legacy.apply(content, PRIMARY)

func _pager(parent: Node, key: String, pages: int, x: float, y: float) -> void:
	if pages <= 1: return
	for i in 2:
		var direction := -1 if i == 0 else 1
		var id := "RivalryPrevious" if i == 0 else "RivalryNext"
		var button := D.button(parent, Rect2(x + i * 253, y, 170, 37), "← Précédent" if i == 0 else "Suivant →", func():
			state[key] = int(state[key]) + direction
			_display()
			var target := workspace.find_child(id, true, false) as Button
			if target != null and target.disabled: target = workspace.find_child("RivalryNext" if i == 0 else "RivalryPrevious", true, false) as Button
			if target != null: FocusLater.grab(target), false, "", true, PRIMARY, id)
		button.disabled = int(state[key]) + direction not in range(pages)
	D.text(parent, x + 211, y + 26, "%d / %d" % [int(state[key]) + 1, pages], 22, C.MUTED, 600, 71, HORIZONTAL_ALIGNMENT_CENTER)

func _club(id: Variant) -> String:
	var team: Dictionary = identities.get(id, {})
	return G.club_name(team) if not team.is_empty() else "Club " + G.n(id) if id != null else "Club non identifié"

func _division(id: Variant) -> String:
	return World.name_for(app.model,str(id)) if id != null else "Championnat"

func _crest(parent: Node, id: Variant, area: Rect2) -> void:
	var team: Dictionary = identities.get(id, {})
	if team.is_empty(): return
	var crest := G.crest(team, C.px(area.size.x))
	parent.add_child(crest)
	D.place(crest, area)
	CarteClub.lier(crest, team if team.has("id") else team.merged({"id": id}))

static func _pair_key(pair: Dictionary) -> String:
	return "%s:%s" % [G.n(pair.get("a")), G.n(pair.get("b"))]

## L'explication du registre passe derrière un petit « i » en haut à droite du panneau (plus de bloc de texte).
static func _notice(parent: Node, _area: Rect2, value: String) -> void:
	if value.is_empty(): return
	Pieces.info(parent, RIGHT - 54, 18, value, "Registre")

func _nom_club(parent: Node, id: Variant, zone: Rect2, id_noeud: String) -> void:
	var lien := Link.name_link(app, parent, zone, "club", id, _club(id), 28, C.IVORY, id_noeud)
	if lien is Button: (lien as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif lien is Label: (lien as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func _icon(parent: Node, key: String, area: Rect2, tint: Color) -> void:
	var icon := C.icon(key, int(area.size.x), tint)
	parent.add_child(icon)
	D.place(icon, area)

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
