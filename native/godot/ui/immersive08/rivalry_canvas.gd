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
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Link = preload("res://ui/entity_link.gd")
const Charte = preload("res://ui/charte.gd")
const WIDTH := 2248
const LEFT := 1410
const RIGHT := 822
const PRIMARY := Color("106d43")
const PHASES := {"league": "Championnat", "pool":"Poules", "barrage": "Barrage", "elimination": "Match de barrage", "r16":"Huitième de finale", "quarter":"Quart de finale", "semi": "Demi-finale", "final": "Finale", "access": "Barrage d’accession"}
const TABS := ["Confrontations", "Échos des clubs", "Palmarès", "Carnet complet"]
const TAB_WIDTHS := [172.0, 200.0, 130.0, 174.0]
const TOP := 146
## Hauteur des pages Échos, Palmarès et Carnet, sous la bande des onglets.
const HEIGHT := 998
const Vue = preload("res://ui/immersive08/competition_rivalites.gd")

var app: Control
var data: Dictionary
var state: Dictionary
var identities := {}
var active := 0
var workspace: Control
var tabs: Array[Button] = []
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
	Vue.header(self)
	workspace = Control.new()
	workspace.name = "RivalryWorkspace"
	workspace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_navigation()
	add_child(workspace)
	# Les onglets passent devant le cadre de la liste.
	move_child(workspace, get_node("RivalryTabStrip").get_index() + 1)
	_display()

## Tuile du bandeau : mène à l'onglet qui détaille le chiffre (duels du club : filtre « Notre club »).
func _ouvrir_depuis_tuile(index: int) -> void:
	active = 2 if index == 2 else 0
	state.tab = active
	if index < 2:
		state.only_club = index == 1
		state.all_clubs = false
		state.page = 0
	_display()

func _navigation() -> void:
	var strip := D.rect(self, Rect2(0, TOP, WIDTH, 68), Charte.PANNEAU, 18)
	strip.name = "RivalryTabStrip"
	var x := 16.0
	for i in TABS.size():
		var control := Vue._pill(self, Rect2(x, TOP + 12, TAB_WIDTHS[i], 48), TABS[i], i == active, func():
			active = i
			state.tab = i
			_display(), "RivalryTab" + str(i), 22, true)
		tabs.append(control)
		x += TAB_WIDTHS[i] + 8

func _display() -> void:
	_clear(workspace)
	for i in tabs.size():
		_tab_look(tabs[i], i == active)
	# La liste des duels porte ses onglets dans son cadre ; les autres pages commencent sous la bande.
	(get_node("RivalryTabStrip") as Control).visible = active != 0
	D.place(workspace, Rect2(0, TOP if active == 0 else TOP + 80, WIDTH, Vue.BODY if active == 0 else HEIGHT))
	match active:
		0: Vue.confrontations(self)
		1: _echoes()
		2: _archives()
		3: _world()

## Onglet choisi : aplat crème.
static func _tab_look(control: Button, selected: bool) -> void:
	for look in ["normal", "hover", "pressed"]:
		var style := control.get_theme_stylebox(look) as StyleBoxFlat
		style.bg_color = Charte.IVOIRE if selected else (Charte.PANNEAU_2 if look == "hover" else Color(0, 0, 0, 0))
		style.set_border_width_all(0 if selected else 1)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		control.add_theme_color_override(key, Charte.PANNEAU if selected else Charte.IVOIRE)

func _echoes() -> void:
	var panel := D.panel(workspace, Rect2(0, 0, LEFT, HEIGHT), "Les échos des clubs", "mail", "", "RivalryEchoes")
	var events: Array = data.get("events", [])
	var pages := maxi(1, ceili(float(events.size()) / 5.0))
	state.echo_page = clampi(int(state.get("echo_page", 0)), 0, pages - 1)
	var visible := events.slice(int(state.echo_page) * 5, (int(state.echo_page) + 1) * 5)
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
	_pager(panel, "echo_page", pages, 957, HEIGHT - 50)
	var context := D.panel(workspace, Rect2(LEFT + 16, 0, RIGHT, HEIGHT), "La mémoire du terrain", "ball", "", "RivalryEchoContext")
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
	var panel := D.panel(workspace, Rect2(0, 0, LEFT, HEIGHT), "Le palmarès", "trophy", "", "RivalryArchives")
	var scroll := ScrollContainer.new()
	scroll.name = "RivalryArchiveScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	D.place(scroll, Rect2(19, 72, LEFT - 38, HEIGHT - 94))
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
	var context := D.panel(workspace, Rect2(LEFT + 16, 0, RIGHT, HEIGHT), "Les saisons de la carrière", "calendar", "", "RivalryArchiveContext")
	D.photo(context, "trophy", Rect2(17, 69, RIGHT - 34, 302))
	Pieces.tuile(context, Rect2(24, 400, 230, 92), str(years.size()), "saisons suivies", C.IVORY, "RivalrySeasonCount", 46)
	_notice(context, Rect2(24, 453, RIGHT - 49, 132), str(data.get("notice", "")))
	D.button(context, Rect2(22, HEIGHT - 84, RIGHT - 44, 60), "Ouvrir les archives des championnats", func(): app.ClubViews.season_archives(app), false, "arrow", false, PRIMARY, "RivalryOpenSeasonArchives")

func _world() -> void:
	var panel := D.panel(workspace, Rect2(0, 0, WIDTH, HEIGHT), "Carnet des territoires", "flag", "", "RivalryWorldNotebook")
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

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
