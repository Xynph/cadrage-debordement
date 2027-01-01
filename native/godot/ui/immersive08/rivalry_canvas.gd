extends Control
## Le registre des confrontations reste indexé par les identifiants du monde.
const FocusLater := preload("res://ui/focus_later.gd")
const C = preload("res://ui/immersive08/components.gd")
const CarteClub = preload("res://ui/carte_club_survol.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const S = preload("res://ui/data_semantics.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Link = preload("res://ui/entity_link.gd")
const Charte = preload("res://ui/charte.gd")
const WIDTH := 2248
const PRIMARY := Color("106d43")
const PHASES := {"league": "Championnat", "pool":"Poules", "barrage": "Barrage", "elimination": "Match de barrage", "r16":"Huitième de finale", "quarter":"Quart de finale", "semi": "Demi-finale", "final": "Finale", "access": "Barrage d’accession"}
const TABS := ["Confrontations", "Échos des clubs", "Palmarès", "Carnet complet"]
const TAB_WIDTHS := [172.0, 200.0, 130.0, 174.0]
const TOP := 146
## Hauteur des pages Échos, Palmarès et Carnet, sous la bande des onglets.
const HEIGHT := 998
const Vue = preload("res://ui/immersive08/competition_rivalites.gd")
const Pages = preload("res://ui/immersive08/rivalry_pages.gd")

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
		1: Pages.echos(self)
		2: Pages.palmares(self)
		3: Pages.territoires(self)

## Onglet choisi : aplat crème.
static func _tab_look(control: Button, selected: bool) -> void:
	for look in ["normal", "hover", "pressed"]:
		var style := control.get_theme_stylebox(look) as StyleBoxFlat
		style.bg_color = Charte.IVOIRE if selected else (Charte.PANNEAU_2 if look == "hover" else Color(0, 0, 0, 0))
		style.set_border_width_all(0 if selected else 1)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		control.add_theme_color_override(key, Charte.PANNEAU if selected else Charte.IVOIRE)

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
	var carte := D.rect(fond, Rect2(24, 290, 952, 130), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "RivalryEchoReaction"
	var icone := C.icon("people", 22, Charte.DORE)
	carte.add_child(icone)
	D.place(icone, Rect2(24, 18, 22, 22))
	D.text(carte, 54, 36, _club(event.get("clubId")).to_upper(), 22, Charte.DORE, 700, 860)
	var lignes := D.words("« " + str(event.get("reaction", "")) + " »", 70, 2)
	for i in lignes.size(): D.text(carte, 24, 78 + i * 30, lignes[i], 25, Charte.IVOIRE, 500, 900, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in 2:
		var cle: String = ["pressure", "tension"][i]
		var valeur := int(event.get(cle, 0)) if S.count_text(event.get(cle)) != "—" else -1
		var tuile := Pieces.tuile(fond, Rect2(28 + i * 480, 440, 464, 110), "—" if valeur < 0 else "%d" % valeur, ["pression", "tension du duel"][i], Pieces.ORANGE if i == 0 else Pieces.ROUGE, "RivalryEcho" + ["Pression", "Tension"][i], 46, "", ["heart", "tactic"][i], true)
		if valeur >= 0: D.bar(tuile, Rect2(12, 12, 440, 8), float(valeur), Pieces.ORANGE if i == 0 else Pieces.ROUGE)

func _phase(event: Dictionary) -> String:
	return str(event.get("phaseLabel", PHASES.get(event.get("phase"), "Compétition")))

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

func _nom_club(parent: Node, id: Variant, zone: Rect2, id_noeud: String) -> void:
	var lien := Link.name_link(app, parent, zone, "club", id, _club(id), 28, C.IVORY, id_noeud)
	if lien is Button: (lien as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif lien is Label: (lien as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
