extends RefCounted
## Compétitions › Rivalités, « Tableau des duels » (maquette A, choix de Léo du 08/12/2026) : en-tête de l'écran et
## onglet Confrontations (liste des duels, dossier, rencontres, dernier écho). La page (rivalry_canvas.gd) garde les
## autres onglets (échos, palmarès, carnet) et la petite fenêtre d'un écho. Lecture seule : tout vient de
## `clubLife.clubWorld` (native/engine/club-world.cjs) ; une donnée que le jeu n'a pas n'est pas affichée.
const FocusLater := preload("res://ui/focus_later.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const S = preload("res://ui/data_semantics.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Link = preload("res://ui/entity_link.gd")
const Charte = preload("res://ui/charte.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const SeasonPreparation = preload("res://ui/immersive08/season_preparation.gd")
const Rayures = preload("res://ui/survol_ligne.gd")
const Veille = preload("res://ui/immersive08/reception_veille.gd")

const WIDTH := 2248
const LEFT := 1470
const SIDE := 760
const SIDE_X := 1488
const TOP := 146
const BODY := 1078
const PER_PAGE := 12
const ROW := 72
const WIN := Color("5fbf6d")
const DRAW := Color("cbd3ce")
const LOSS := Color("e2553f")
const PHASES := {"league": "Championnat", "pool": "Poules", "barrage": "Barrage", "elimination": "Match de barrage", "r16": "Huitième de finale", "quarter": "Quart de finale", "semi": "Demi-finale", "final": "Finale", "access": "Barrage d’accession", "third-place": "Petite finale", "promotion": "Barrage", "relegation": "Maintien"}
const SORTS := [["tension", "Tension ▼"], ["games", "Matchs ▼"], ["next", "Prochain ▲"]]
## Niveau du duel tiré de la tension mesurée (0 à 100) : 60 est le seuil du derby du moteur.
const LEVELS := [[80, "Brûlant", Color("ff6a4c")], [60, "Chaud", Color("ff9a3c")], [40, "Tiède", Color("e8c84c")], [0, "Froid", Color("7cc4f5")]]

# --- En-tête ----------------------------------------------------------------------------------------------------

static func header(page: Control) -> void:
	var app: Control = page.app
	var title := D.text(page, 0, 50, "COMPÉTITIONS", 50, C.IVORY, 800, 440)
	title.add_theme_font_override("font", Charte.TITRE_FICHE)
	title.name = "RivalryTitle"
	var season := D.text(page, 450, 46, "Rivalités · Saison " + G.season_label(app.model.meta.get("season")), 26, C.MUTED, 600, 420)
	season.name = "RivalrySubhead"
	var preparation := SeasonPreparation.data(app.model.meta)
	if not preparation.is_empty():
		var section := "ChampPreparation" if SeasonPreparation.is_champ(app.model.meta) else "JapanPreparation" if SeasonPreparation.is_japan(app.model.meta) else "PacificPreparation"
		var advance := D.button(page, Rect2(884, 6, 416, 52), app.primary_text().trim_suffix("  →"), app.primary_action, false, app.continue_icon(), true, app.accent, section + "Advance")
		advance.disabled = app.waiting
		advance.tooltip_text = World.preparation_note(preparation)
	_figures(page)
	_tabs(page)
	D.line(page, Vector2(0, 134), Vector2(WIDTH, 134), Charte.FILET)

## Les trois chiffres de l'écran, chacun ouvre ce qu'il compte.
static func _figures(page: Control) -> void:
	var data: Dictionary = page.data
	var pairs: Array = data.get("pairs", [])
	var ours := pairs.filter(func(pair: Dictionary): return involves(page, pair))
	var specs := [["tactic", "Duels suivis", pairs.size(), C.IVORY], ["shield", "Duels du club", ours.size(), Charte.DORE], ["trophy", "Saisons archivées", data.get("archives", []).size(), C.IVORY]]
	var x := 1324.0
	for i in specs.size():
		var width := 334.0 if i == 2 else 283.0
		var tile := D.rect(page, Rect2(x, 0, width, 62), Charte.PANNEAU, 14)
		tile.name = "RivalryHeroTile%d" % i
		var icon := C.icon(specs[i][0], 24, C.MUTED)
		tile.add_child(icon)
		D.place(icon, Rect2(16, 19, 24, 24))
		D.text(tile, 50, 40, str(specs[i][1]).to_upper(), 22, C.MUTED, 700, width - 118)
		var value := str(specs[i][2]) if not data.is_empty() else "—"
		D.text(tile, width - 16, 44, value, 38, specs[i][3], 800, 62, HORIZONTAL_ALIGNMENT_RIGHT)
		var target := i
		Pieces.rendre_cliquable(tile, Vector2(width, 62), func(): page._ouvrir_depuis_tuile(target), "RivalryHeroTileLien%d" % i, "%s %s" % [specs[i][1], value], "", 14)
		x += width + 12

static func _tabs(page: Control) -> void:
	var app: Control = page.app
	var specs := [[250, "Classements", "league", "Section_Classements"], [270, "Phases finales", "playoffs", "CompetitionPlayoffs"],
		[240, "Calendrier", "calendar", "Section_Calendrier"], [250, "Statistiques", "stats", "CompetitionStats"], [230, "Rivalités", "", "Section_Rivalités"]]
	if app.model.meta.get("mode") == "world":
		specs.append_array([[280, "Dans le monde", "monde", "CompetitionMonde"], [290, "Revue de presse", "revue", "CompetitionRevue"]])
	var x := 0.0
	for spec: Array in specs:
		var tab_id: String = spec[2]
		_pill(page, Rect2(x, 78, spec[0], 52), str(spec[1]).to_upper(), tab_id.is_empty(), func():
			if tab_id.is_empty(): return
			app.management_ui.erase("competition_page")
			if tab_id == "calendar":
				app._navigate("Calendrier")
				return
			if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
			app.management_ui.competition.tab = tab_id
			app._navigate("Classements"), spec[3], 23)
		x += float(spec[0]) + 4
	var caption: String = preload("res://ui/accord_manager.gd").a(app.model, "Parcours du manager", "Parcours de la manager")
	_pill(page, Rect2(WIDTH - 340, 80, 340, 48), caption + "  →", false, func(): app._navigate("Carrière"), "Section_Carrière", 23)

## Pilule : aplat crème quand elle est choisie, sans fond sinon.
static func _pill(parent: Node, area: Rect2, caption: String, selected: bool, callback: Callable, id: String, size: int = 22, outline: bool = false) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.focus_mode = Control.FOCUS_ALL
	button.clip_text = true
	button.set_meta("immersive_style_applied", true)
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.IVOIRE if selected else (Charte.PANNEAU_2 if look == "hover" else Color(0, 0, 0, 0))
		style.set_corner_radius_all(Charte.RAYON_PILULE)
		style.anti_aliasing = true
		style.border_color = Charte.OR if look == "focus" else Charte.FILET
		if look == "focus": style.set_border_width_all(2)
		elif outline and not selected: style.set_border_width_all(1)
		button.add_theme_stylebox_override(look, style)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		button.add_theme_color_override(key, Charte.PANNEAU if selected else Charte.IVOIRE)
	button.add_theme_font_override("font", C.font(700))
	button.add_theme_font_size_override("font_size", C.font_px(size))
	button.pressed.connect(callback)
	parent.add_child(button)
	D.place(button, area)
	return button

# --- Données ----------------------------------------------------------------------------------------------------

static func involves(page: Control, pair: Dictionary) -> bool:
	return same(pair.get("a"), page.own.get("id")) or same(pair.get("b"), page.own.get("id"))

static func same(a: Variant, b: Variant) -> bool:
	return a != null and b != null and G.n(a) == G.n(b)

## Duel présenté : notre club toujours à gauche.
static func oriented(page: Control, pair: Dictionary) -> Dictionary:
	var flipped := same(pair.get("b"), page.own.get("id"))
	return {"left": pair.get("b") if flipped else pair.get("a"), "right": pair.get("a") if flipped else pair.get("b"), "flipped": flipped,
		"wins": pair.get("winsB") if flipped else pair.get("winsA"), "losses": pair.get("winsA") if flipped else pair.get("winsB"), "draws": pair.get("draws")}

## Tension affichée : celle du registre, ou la chaleur de la rivalité ancienne quand le moteur la fait passer devant.
static func tension(pair: Dictionary) -> int:
	var value: Variant = pair.get("heat", pair.get("tension"))
	return int(value) if S.count_text(value) != "—" else -1

static func level(value: int) -> Array:
	for entry: Array in LEVELS:
		if value >= entry[0]: return entry
	return []

static func short_date(value: Variant) -> String:
	var text := str(value) if value != null else ""
	return "%s/%s" % [text.substr(8, 2), text.substr(5, 2)] if text.length() >= 10 else "—"

static func next_date(pair: Dictionary) -> String:
	var fixture: Variant = pair.get("next")
	return str(fixture.get("date", "")) if fixture is Dictionary else ""

## Avant tout match joué : nos premières affiches tiennent lieu de duels (aucun bilan, aucune tension).
static func upcoming(page: Control) -> Array:
	var result: Array = []
	var seen := {}
	var fixtures: Array = page.app.model.get("calendar", []).duplicate()
	fixtures.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.get("date", "")) < str(b.get("date", "")))
	for fixture: Dictionary in fixtures:
		if fixture.get("played", false): continue
		var home: Dictionary = fixture.get("home", {}) if fixture.get("home") is Dictionary else {}
		var away: Dictionary = fixture.get("away", {}) if fixture.get("away") is Dictionary else {}
		var is_home := same(home.get("id"), page.own.get("id"))
		if not is_home and not same(away.get("id"), page.own.get("id")): continue
		var opponent: Variant = away.get("id") if is_home else home.get("id")
		if opponent == null or seen.has(G.n(opponent)): continue
		seen[G.n(opponent)] = true
		result.append({"a": page.own.get("id"), "b": opponent, "games": 0, "first": true,
			"next": {"fixtureId": fixture.get("id"), "date": fixture.get("date"), "homeId": home.get("id"), "neutral": fixture.get("neutral", false), "competitionId": fixture.get("competitionId")}})
	return result

static func listed(page: Control) -> Array:
	var pairs: Array = page.data.get("pairs", [])
	if pairs.is_empty(): return upcoming(page)
	var ours := pairs.filter(func(pair: Dictionary): return involves(page, pair))
	if page.state.get("only_club", false): pairs = ours
	var rows := []
	for i in pairs.size(): rows.append([pairs[i], i])
	var key: String = str(page.state.get("sort", "tension"))
	var first: bool = not page.state.get("all_clubs", false)
	rows.sort_custom(func(x: Array, y: Array):
		var a: Dictionary = x[0]
		var b: Dictionary = y[0]
		if first and involves(page, a) != involves(page, b): return involves(page, a)
		if key == "next":
			var da := next_date(a)
			var db := next_date(b)
			if da != db: return not da.is_empty() and (db.is_empty() or da < db)
		elif key == "games":
			if int(a.get("games", 0)) != int(b.get("games", 0)): return int(a.get("games", 0)) > int(b.get("games", 0))
		if tension(a) != tension(b): return tension(a) > tension(b)
		return int(x[1]) < int(y[1]))
	var result := rows.map(func(row: Array): return row[0])
	# Pas encore de duel à nous alors que d'autres ont joué : nos premières affiches gardent la tête.
	if ours.is_empty() and (first or page.state.get("only_club", false)): result = upcoming(page) + result
	return result

# --- Liste ------------------------------------------------------------------------------------------------------

static func confrontations(page: Control) -> void:
	var panel := D.panel(page.workspace, Rect2(0, 0, LEFT, BODY), "", "", "", "RivalryPairs")
	var pairs := listed(page)
	var first_season: bool = page.data.get("pairs", []).is_empty()
	if not first_season: _filters(page, panel)
	var pages := maxi(1, ceili(float(pairs.size()) / PER_PAGE))
	page.state.page = clampi(int(page.state.get("page", 0)), 0, pages - 1)
	var visible := pairs.slice(int(page.state.page) * PER_PAGE, (int(page.state.page) + 1) * PER_PAGE)
	var selected := str(page.state.get("selected_pair", ""))
	if not visible.is_empty() and not visible.any(func(pair: Dictionary): return page._pair_key(pair) == selected): selected = page._pair_key(visible[0])
	var compact: bool = page.app.size.x < 1600
	if not visible.is_empty(): _columns(panel, compact)
	var chosen: Dictionary = {}
	for i in visible.size():
		var pair: Dictionary = visible[i]
		var current: bool = page._pair_key(pair) == selected
		if current: chosen = pair
		_row(page, panel, pair, i, current, compact)
	if visible.is_empty(): Pieces.pastille(panel, 24, 96, "Aucun duel", "tactic", "RivalryNoDuel", "", C.IVORY, Charte.PANNEAU_3, Callable(), 23)
	else:
		var total := pairs.filter(func(pair: Dictionary): return not pair.get("first", false)).size()
		var count: String = "Aucun duel joué" if total == 0 else P.plural(total, "duel", "duels")
		D.line(panel, Vector2(0, 984), Vector2(LEFT, 984), Charte.FILET)
		Pieces.pastille(panel, 24, 1004, count, "tactic", "RivalryDuelCount", "", C.IVORY, Charte.PANNEAU_3, Callable(), 23)
	_pager(page, panel, pages)
	dossier(page, chosen)

static func _filters(page: Control, panel: Panel) -> void:
	var only: bool = page.state.get("only_club", false)
	var all: bool = page.state.get("all_clubs", false) and not only
	var specs := [[Rect2(880, 14, 190, 48), "Tous les clubs", all], [Rect2(1078, 14, 234, 48), "Nos duels" if only else "Notre club en tête", not all]]
	for i in specs.size():
		var id := "RivalryFilter%d" % i
		var choice := i
		_pill(panel, specs[i][0], specs[i][1], specs[i][2], func():
			page.state.all_clubs = choice == 0
			page.state.only_club = false
			page.state.page = 0
			page._display()
			_focus(page, "RivalryFilter%d" % choice), id, 22, true)
	var index := 0
	for i in SORTS.size():
		if SORTS[i][0] == str(page.state.get("sort", "tension")): index = i
	_pill(panel, Rect2(1320, 14, 136, 48), SORTS[index][1], false, func():
		page.state.sort = SORTS[(index + 1) % SORTS.size()][0]
		page.state.page = 0
		page._display()
		_focus(page, "RivalrySort"), "RivalrySort", 22, true)

static func _focus(page: Control, id: String) -> void:
	var control := page.workspace.find_child(id, true, false) as Button
	if control != null: FocusLater.grab(control)

## Abscisses des colonnes ; à 1280 la colonne « Duel » disparaît et la place revient aux noms et à la barre.
static func _layout(compact: bool) -> Dictionary:
	if compact: return {"name": 316, "vs": 382, "b": 420, "games": 788, "bar": 878, "bar_w": 214, "tension": 1118, "tension_w": 160, "next": 1362}
	return {"name": 298, "vs": 362, "b": 398, "games": 750, "bar": 840, "bar_w": 186, "level": 1048, "tension": 1200, "tension_w": 104, "next": 1368}

static func _columns(panel: Panel, compact: bool) -> void:
	var at := _layout(compact)
	var heads := [[24, "CLUB"], [at.b, "CLUB"], [at.games, "MATCHS"], [at.bar, "V · N · V"], [at.tension, "TENSION"], [at.next, "PROCHAIN"]]
	if not compact: heads.append([at.level, "DUEL"])
	for head: Array in heads: D.text(panel, head[0], 96, head[1], 22, C.MUTED, 600, 112)

static func _row(page: Control, panel: Panel, pair: Dictionary, index: int, selected: bool, compact: bool) -> void:
	var at := _layout(compact)
	var key: String = page._pair_key(pair)
	var id := "RivalryPair_" + key.replace(":", "_")
	var duel := oriented(page, pair)
	var row := D.button(panel, Rect2(0, 108 + ROW * index, LEFT, ROW), "", func():
		page.state.selected_pair = key
		page._display()
		_focus(page, id), false, "", false, Charte.PANNEAU_3, id)
	row.set_meta("pair_key", key)
	row.accessibility_name = page._club(duel.left) + " contre " + page._club(duel.right)
	Rayures.appliquer(row, selected, Color.TRANSPARENT, page.app.accent).rang_fixe = index
	var heat := level(tension(pair))
	if selected:
		var mark: Color = heat[2] if not heat.is_empty() else Charte.OR
		D.rect(row, Rect2(0, 0, 5, ROW), mark)
	D.line(row, Vector2.ZERO, Vector2(LEFT, 0), Color(Charte.IVOIRE, .05))
	var ours := involves(page, pair)
	page._crest(row, duel.left, Rect2(22, 18, 36, 36))
	_name(page, row, duel.left, Rect2(64, 16, at.name, 40), Charte.DORE if ours else C.IVORY, "RivalryRowClubA%d" % index, 25)
	D.text(row, at.vs + 14, 44, "VS", 22, C.MUTED, 700, 34, HORIZONTAL_ALIGNMENT_CENTER)
	page._crest(row, duel.right, Rect2(at.b, 18, 36, 36))
	_name(page, row, duel.right, Rect2(at.b + 42, 16, at.name, 40), C.IVORY, "RivalryRowClubB%d" % index, 25)
	var games := int(pair.get("games", 0))
	D.text(row, at.games + 36, 46, str(games), 27, C.IVORY if games > 0 else C.MUTED, 800, 64, HORIZONTAL_ALIGNMENT_CENTER)
	if games > 0:
		_split(row, Rect2(at.bar, 18, at.bar_w, 13), duel)
		D.text(row, at.bar, 58, S.count_text(duel.wins), 22, WIN, 700, 44)
		D.text(row, at.bar + at.bar_w / 2.0, 58, S.count_text(duel.draws), 22, DRAW, 700, 44, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(row, at.bar + at.bar_w, 58, S.count_text(duel.losses), 22, LOSS, 700, 44, HORIZONTAL_ALIGNMENT_RIGHT)
	else: D.text(row, at.bar + at.bar_w / 2.0, 46, "—", 25, C.MUTED, 700, 44, HORIZONTAL_ALIGNMENT_CENTER)
	if heat.is_empty():
		D.text(row, at.tension, 46, "—", 25, C.MUTED, 700, 44)
	else:
		if not compact: _level_pill(row, Rect2(at.level, 19, 132, 34), heat, "RivalryLevel")
		D.bar(row, Rect2(at.tension, 31, at.tension_w, 11), float(tension(pair)), heat[2])
		D.text(row, at.tension + at.tension_w + 10, 46, str(tension(pair)), 26, heat[2], 800, 48)
	var date := next_date(pair)
	var link: Button = null
	if date.is_empty(): D.text(row, at.next, 46, "—", 25, C.MUTED, 700, 60)
	else:
		link = _pill(row, Rect2(at.next - 8, 15, 98, 42), short_date(date), false, func(): open_next(page, pair), "RivalryRowNext%d" % index, 24, true)
		link.tooltip_text = "Prochain duel · " + short_date(date)
	# Veille du derby (courrier reçu, match demain) : écho discret, proposition A/B/C (CD_VEILLE_VARIANTE).
	Veille.echo(row, pair, at, link, LEFT, ROW)

## La fiche d'une rencontre n'existe que pour nos affiches ; ailleurs la date choisit le duel.
static func open_next(page: Control, pair: Dictionary) -> void:
	var fixture: Dictionary = pair.get("next", {})
	var competition: Script = load("res://ui/immersive08/competition_canvas.gd")
	if involves(page, pair) and competition.open_target(page.app, "fixture", fixture.get("fixtureId")): return
	page.state.selected_pair = page._pair_key(pair)
	page._display()

static func _split(parent: Node, area: Rect2, duel: Dictionary) -> void:
	var values := [int(duel.wins), int(duel.draws), int(duel.losses)]
	var total: int = values[0] + values[1] + values[2]
	D.rect(parent, area, Charte.PANNEAU_3, Charte.RAYON_PILULE)
	if total <= 0: return
	var x := area.position.x
	for i in 3:
		if values[i] <= 0: continue
		var width: float = area.size.x * float(values[i]) / total
		D.rect(parent, Rect2(x, area.position.y, maxf(4, width - 3), area.size.y), [WIN, DRAW, LOSS][i], 4)
		x += width

static func _level_pill(parent: Node, area: Rect2, heat: Array, id: String) -> void:
	var pill := D.rect(parent, area, Color(heat[2], .15), 10)
	pill.name = id
	D.text(pill, area.size.x / 2.0, area.size.y / 2.0 + 8, str(heat[1]).to_upper(), 22, heat[2], 700, area.size.x - 8, HORIZONTAL_ALIGNMENT_CENTER)

static func _name(page: Control, parent: Node, id: Variant, area: Rect2, color: Color, node_name: String, size: int) -> Control:
	var link := Link.name_link(page.app, parent, area, "club", id, page._club(id), size, color, node_name)
	if link is Button: (link as Button).clip_text = true
	return link

static func _pager(page: Control, panel: Panel, pages: int) -> void:
	if pages <= 1: return
	for i in 2:
		var direction := -1 if i == 0 else 1
		var id := "RivalryPrevious" if i == 0 else "RivalryNext"
		var button := _pill(panel, Rect2(1214 + i * 170, 1000, 72, 44), "←" if i == 0 else "→", false, func():
			page.state.page = int(page.state.page) + direction
			page._display()
			var target := page.workspace.find_child(id, true, false) as Button
			if target != null and target.disabled: target = page.workspace.find_child("RivalryNext" if direction < 0 else "RivalryPrevious", true, false) as Button
			if target != null: FocusLater.grab(target), id, 26, true)
		button.disabled = int(page.state.page) + direction not in range(pages)
		button.modulate.a = .4 if button.disabled else 1.0
	D.text(panel, 1335, 1031, "%d / %d" % [int(page.state.page) + 1, pages], 24, C.IVORY, 700, 92, HORIZONTAL_ALIGNMENT_CENTER)

# --- Dossier du duel --------------------------------------------------------------------------------------------

static func dossier(page: Control, pair: Dictionary) -> void:
	var panel := D.panel(page.workspace, Rect2(SIDE_X, 0, SIDE, 402), "Le dossier du duel", "shield", "", "RivalryDuel")
	if pair.is_empty(): return
	var duel := oriented(page, pair)
	var heat := level(tension(pair))
	if not heat.is_empty(): _level_pill(panel, Rect2(SIDE - 150, 13, 130, 34), heat, "RivalryDuelLevel")
	page._crest(panel, duel.left, Rect2(142, 68, 96, 96))
	page._crest(panel, duel.right, Rect2(522, 68, 96, 96))
	D.text(panel, SIDE / 2.0, 134, "VS", 48, C.MUTED, 800, 100, HORIZONTAL_ALIGNMENT_CENTER)
	page._nom_club(panel, duel.left, Rect2(16, 170, 348, 44), "RivalryDuelClubA")
	page._nom_club(panel, duel.right, Rect2(396, 170, 348, 44), "RivalryDuelClubB")
	var played := int(pair.get("games", 0)) > 0
	var tiles := [[duel.wins, "Victoires", WIN], [duel.draws, "Nuls", DRAW], [duel.losses, "Victoires", LOSS]]
	for i in 3:
		var tile := D.rect(panel, Rect2(18 + i * 244, 224, 236, 86), Color(tiles[i][2], .12), 14)
		tile.name = "RivalryDuelScore%d" % i
		D.text(tile, 118, 48, S.count_text(tiles[i][0]) if played else "—", 44, tiles[i][2], 800, 210, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(tile, 118, 76, str(tiles[i][1]).to_upper(), 22, tiles[i][2], 700, 210, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(panel, 20, 345, "TENSION", 22, C.MUTED, 700, 110)
	if heat.is_empty(): D.text(panel, 140, 345, "—", 24, C.MUTED, 700, 40)
	else:
		D.bar(panel, Rect2(140, 331, 540, 12), float(tension(pair)), heat[2])
		D.text(panel, SIDE - 20, 346, str(tension(pair)), 28, heat[2], 800, 56, HORIZONTAL_ALIGNMENT_RIGHT)
	# Pression des bancs : seule mesure de pression du jeu, par club (absente tant qu'aucun écho ne l'a posée).
	var pressures := {}
	for coach: Dictionary in page.data.get("coaches", []):
		if S.count_text(coach.get("pressure")) != "—": pressures[G.n(coach.get("clubId"))] = int(coach.pressure)
	D.text(panel, 20, 381, "PRESSION", 22, C.MUTED, 700, 110)
	var x := 140.0
	for id: Variant in [duel.left, duel.right]:
		var team: Dictionary = page.identities.get(id, {})
		var value: Variant = pressures.get(G.n(id))
		var caption := "%s · %s" % [str(team.get("abbr", page._club(id))), str(value) if value != null else "—"]
		x += Pieces.pastille(panel, x, 356, caption, "heart", "RivalryPressure" + ("A" if x < 141 else "B"), "Pression sur le banc", Pieces.ORANGE if value != null else C.IVORY, Charte.PANNEAU_3, Callable(), 22) + 10
	_meetings(page, pair, duel)
	_last_echo(page, pair)

static func _events(page: Control, pair: Dictionary) -> Array:
	var key: String = page._pair_key(pair)
	return page.data.get("events", []).filter(func(event: Dictionary):
		var a: Variant = event.get("a")
		var b: Variant = event.get("b")
		return page._pair_key({"a": a, "b": b}) == key or page._pair_key({"a": b, "b": a}) == key)

## « Championnat · J14 », lu dans l'identifiant de la rencontre.
static func fixture_label(page: Control, id: Variant) -> String:
	var parts := str(id).split(":")
	if parts.size() < 3: return "Rencontre"
	var competition := parts[0]
	var phase := parts[2]
	var cup := competition in ["champions", "challenge"]
	var label: String = PHASES.get(phase, "Rencontre")
	if cup: label = World.name_for(page.app.model, competition) + (" · " + label if phase != "pool" else "")
	if phase in ["league", "pool"] and parts.size() >= 5: label += " · J%d" % (int(parts[parts.size() - 2]) + 1)
	return label

static func _meetings(page: Control, pair: Dictionary, duel: Dictionary) -> void:
	var panel := D.panel(page.workspace, Rect2(SIDE_X, 416, SIDE, 496), "Leurs rencontres", "calendar", "", "RivalryMeetings")
	var games := int(pair.get("games", 0))
	D.text(panel, SIDE - 20, 38, P.plural(games, "match", "matchs"), 22, C.MUTED, 600, 160, HORIZONTAL_ALIGNMENT_RIGHT)
	var meetings: Array = pair.get("meetings", [])
	var echoes := {}
	for event: Dictionary in _events(page, pair): echoes[str(event.get("id", ""))] = event
	if meetings.is_empty():
		Pieces.pastille(panel, 20, 74, "Aucune rencontre jouée" if games == 0 else "Scores non conservés", "calendar", "RivalryNoMeeting", "", C.IVORY, Charte.PANNEAU_3, Callable(), 22)
	var ours := involves(page, pair)
	# Les rencontres sont rangées du point de vue du plus petit identifiant (clé du duel).
	var low_left := float(duel.left) < float(duel.right)
	for i in mini(5, meetings.size()):
		var meeting: Array = meetings[i]
		var y := 60.0 + 56 * i
		if i > 0: D.line(panel, Vector2(20, y), Vector2(SIDE - 20, y), Color(Charte.IVOIRE, .08))
		D.text(panel, 20, y + 36, G.season_label(meeting[0]), 22, C.MUTED, 600, 128)
		D.text(panel, 156, y + 36, fixture_label(page, meeting[2]), 23, C.IVORY, 600, 300)
		var mine: int = int(meeting[3] if low_left else meeting[4])
		var theirs: int = int(meeting[4] if low_left else meeting[3])
		var outcome := "N" if meeting[5] == null else "V" if same(meeting[5], duel.left) else "D"
		var tint: Color = Charte.PANNEAU_3 if not ours else {"V": WIN, "N": DRAW, "D": LOSS}[outcome]
		var score := D.rect(panel, Rect2(466, y + 10, 150, 36), tint, Charte.RAYON_PILULE)
		score.name = "RivalryMeetingScore%d" % i
		D.text(score, 75, 27, ("%s · " % outcome if ours else "") + "%d–%d" % [mine, theirs], 24, Charte.PANNEAU if ours else C.IVORY, 800, 144, HORIZONTAL_ALIGNMENT_CENTER)
		var echo: Dictionary = echoes.get("%s:%s" % [G.n(meeting[0]), str(meeting[2])], {})
		if not echo.is_empty():
			_pill(panel, Rect2(SIDE - 128, y + 8, 112, 40), "Écho →", false, func(): page._echo_detail(echo), "RivalryMeetingEcho%d" % i, 22)
	_next_strip(page, panel, pair, duel)

static func _next_strip(page: Control, panel: Panel, pair: Dictionary, duel: Dictionary) -> void:
	var fixture: Variant = pair.get("next")
	if not fixture is Dictionary: return
	var strip := D.rect(panel, Rect2(16, 362, SIDE - 32, 124), Color("163428"), 14)
	strip.name = "RivalryNextFixture"
	D.text(strip, 18, 34, "PROCHAINE AFFICHE", 22, Charte.DORE, 700, 240)
	var ours := involves(page, pair)
	var where := ""
	if fixture.get("neutral", false): where = "Terrain neutre"
	elif ours: where = "Dom." if same(fixture.get("homeId"), page.own.get("id")) else "Ext."
	else: where = "chez " + page._club(fixture.get("homeId"))
	D.text(strip, 268, 36, "%s · %s" % [short_date(fixture.get("date")), where], 27, C.IVORY, 800, SIDE - 32 - 286)
	if not ours: return
	var next: Variant = page.app.model.get("next")
	var is_next: bool = next is Dictionary and str(next.get("date", "")) == str(fixture.get("date", "")) \
		and (same(next.get("home", {}).get("id"), duel.right) or same(next.get("away", {}).get("id"), duel.right))
	var action: Button
	if is_next:
		action = _pill(strip, Rect2(18, 62, 220, 46), "Préparer  →", false, func(): page.app._navigate("Préparation"), "RivalryPrepare", 24, true)
	else:
		action = _pill(strip, Rect2(18, 62, 220, 46), "Voir l’affiche  →", false, func(): open_next(page, pair), "RivalryOpenFixture", 24, true)
	_gold(action)
	if Link.available(page.app, "club", duel.right):
		var opponent := _pill(strip, Rect2(250, 62, 240, 46), "Dossier adverse", false, func(): pass, "RivalryOpponent", 24, true)
		Link.bind(opponent, page.app, Link.target("club", duel.right), "Dossier adverse")

static func _gold(button: Button) -> void:
	for look in ["normal", "hover", "pressed"]:
		var style := button.get_theme_stylebox(look) as StyleBoxFlat
		style.bg_color = Charte.OR_VIF if look != "normal" else Charte.OR
		style.border_color = Charte.OR
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, Charte.PANNEAU)

static func _last_echo(page: Control, pair: Dictionary) -> void:
	var panel := D.panel(page.workspace, Rect2(SIDE_X, 928, SIDE, 150), "Dernier écho", "mail", "", "RivalryLastEcho")
	var events := _events(page, pair)
	if events.is_empty():
		Pieces.pastille(panel, 20, 86, "Aucun écho conservé", "mail", "RivalryNoEcho", "", C.IVORY, Charte.PANNEAU_3, Callable(), 22)
		return
	var event: Dictionary = events[0]
	D.text(panel, SIDE - 20, 38, G.season_label(event.get("season")) + " · " + fixture_label(page, event.get("fixtureId", "")).replace("Championnat · ", ""), 22, C.MUTED, 600, 330, HORIZONTAL_ALIGNMENT_RIGHT)
	page._crest(panel, event.get("a"), Rect2(16, 78, 52, 52))
	D.text(panel, 142, 118, "%s – %s" % [S.count_text(event.get("home")), S.count_text(event.get("away"))], 42, C.IVORY, 800, 140, HORIZONTAL_ALIGNMENT_CENTER)
	page._crest(panel, event.get("b"), Rect2(216, 78, 52, 52))
	var x := 282.0
	for spec: Array in [["pressure", "Pression", Pieces.ORANGE], ["tension", "Tension", Pieces.ROUGE]]:
		if S.count_text(event.get(spec[0])) == "—": continue
		x += Pieces.pastille(panel, x, 87, "%s %d" % [spec[1], int(event[spec[0]])], "", "RivalryLast" + spec[1], "", spec[2], Charte.PANNEAU_3, Callable(), 22) + 8
	_pill(panel, Rect2(SIDE - 128, 82, 112, 44), "Lire →", false, func(): page._echo_detail(event), "RivalryReadEcho", 23, true)
