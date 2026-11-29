extends Control
## Les quatre zones sont orientées depuis notre en-but. Le carnet utilise les choix du moteur.
const Copy = preload("res://ui/management_copy.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Legacy = preload("res://ui/immersive08/legacy_style.gd")
const Rules = preload("res://ui/playbook_view.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const GREEN = Charte.VERT_CLAIR
const GOLD = Charte.DORE
const TABS = ["Les quatre zones", "Phases arrêtées", "Lecture du match"]

class Field extends Control:
	var current := -1

	func _draw() -> void:
		var edges := [1.0, .78, .50, .22, 0.0]
		var colors := [Color("124934"), Color("18573d"), Color("154f38"), Color("1b5e43")]
		for i in 4:
			var start: float = edges[i + 1]
			var end: float = edges[i]
			draw_rect(Rect2(0, size.y * start, size.x, size.y * (end - start)), Color("287a4d") if i == current else colors[i])
		var chalk := Color("dce7cb", .80)
		var width := maxf(1.0, C.density * 2.0)
		draw_rect(Rect2(0, 0, size.x, size.y), chalk, false, width)
		for y: float in [.22, .50, .78]:
			draw_line(Vector2(0, size.y * y), Vector2(size.x, size.y * y), chalk, width)
		for y: float in [.11, .4, .60, .89]:
			draw_dashed_line(Vector2(0, size.y * y), Vector2(size.x, size.y * y), Color(chalk, .44), width, C.px(15))
		for x: float in [.085, .915]:
			draw_dashed_line(Vector2(size.x * x, 0), Vector2(size.x * x, size.y), Color(chalk, .46), width, C.px(15))

## Bande du terrain d'une carte de zone : de ton en-but (gauche) à l'en-but adverse (droite), la zone de la carte en clair.
class Bande extends Control:
	var indice := 0
	var actuelle := false

	func _draw() -> void:
		var largeur := size.x / 4.0
		for i in 4:
			var zone := Rect2(i * largeur + 1.0, 0, largeur - 2.0, size.y)
			var choisie := i == indice
			var fond := Charte.PANNEAU_3
			if choisie: fond = Charte.VERT_CLAIR if actuelle else Charte.IVOIRE_2
			draw_rect(zone, fond)
			draw_string(C.BOLD, Vector2(zone.position.x, size.y * .72), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, zone.size.x, maxi(12, int(size.y * .55)), Charte.PANNEAU if choisie else Charte.IVOIRE_3)

var app: Control
var data: Dictionary
var available := false
var zone_page: Control
var phase_page: Control
var advice_page: Control

static func build(application: Control, canvas: Control) -> void:
	var page := new()
	page.name = "ImmersivePlaybook"
	page.app = application
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, 2248, 1230))
	page._build()

func _build() -> void:
	data = app.model.get("clubLife", {}).get("playbook", {})
	available = data.get("available", false) and not app.waiting
	_header()
	if data.get("zones", []).is_empty():
		var empty := D.panel(self, Rect2(0, 229, 2248, 473), "Le carnet de jeu", "tactic")
		D.text(empty, 24, 124, data.get("reason", "Carnet indisponible dans cette carrière."), 31, C.IVORY, 600, 2163)
		D.photo(empty, "tactics-briefing", Rect2(22, 161, 2203, 289))
		return
	var tabs := TabContainer.new()
	tabs.name = "PlaybookTabs"
	tabs.add_theme_font_override("font", C.BOLD)
	tabs.add_theme_font_size_override("font_size", C.font_px(28))
	var panel := C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 0)
	for edge in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]: panel.set_content_margin(edge, 0)
	tabs.add_theme_stylebox_override("panel", panel)
	tabs.add_theme_stylebox_override("tab_selected", C.box(Charte.IVOIRE, Color.TRANSPARENT, Charte.RAYON_PILULE, 16))
	tabs.add_theme_stylebox_override("tab_unselected", C.box(Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PILULE, 16))
	tabs.add_theme_stylebox_override("tab_hovered", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PILULE, 16))
	tabs.add_theme_color_override("font_selected_color", Charte.PANNEAU)
	tabs.add_theme_color_override("font_unselected_color", C.MUTED)
	tabs.add_theme_color_override("font_hovered_color", C.IVORY)
	add_child(tabs)
	D.place(tabs, Rect2(0, 211, 2248, 1012))
	zone_page = _tab(tabs, TABS[0])
	phase_page = _tab(tabs, TABS[1])
	advice_page = _tab(tabs, TABS[2])
	_zones()
	_phases()
	_advice()
	tabs.current_tab = clampi(int(app.management_ui.get("playbook_tab", 0)), 0, TABS.size() - 1)
	tabs.tab_changed.connect(func(index: int): app.management_ui.playbook_tab = index)

func _header() -> void:
	var hero := D.panel(self, Rect2(0, 0, 2248, 195), "", "", "", "PlaybookHero")
	hero.clip_contents = true
	D.photo(hero, "tactics-briefing", Rect2(1068, 1, 1178, 192))
	var shadow := Control.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(shadow)
	D.place(shadow, Rect2(1030, 1, 480, 192))
	C.veil(shadow)
	app.heading = D.text(hero, 24, 112, "PLAN DE JEU", 69, C.IVORY, 800, 1132)
	app.heading.add_theme_font_override("font", Charte.TITRE_FICHE)
	# La règle des consignes locales passe derrière un « i » à côté du surtitre.
	var regle := _notice_text()
	if not regle.is_empty() and available: Pastilles.poser(hero, Pastilles.info(regle, "i", "PlaybookRuleInfo"), 390, 70)
	var general: Dictionary = data.get("general", {})
	_metric(hero, Rect2(28, 156, 490, 30), "Attaque principale", general.get("attackLabel", "—"), ATTAQUE)
	_metric(hero, Rect2(530, 156, 500, 30), "Défense principale", general.get("defenceLabel", "—"), DEFENSE)
	var back := D.button(hero, Rect2(1845, 127, 381, 53), "Consignes principales", func():
		if not app.management_ui.get("preparation") is Dictionary: app.management_ui.preparation = {"tab":1,"outer":[0,0,0],"attack":0,"defense":0,"focus":["","",""]}
		else: app.management_ui.preparation.tab = 1
		app._navigate("Préparation"), false, "arrow", false, Color("09673e"), "PlaybookOpenPreparation")
	back.tooltip_text = "Régler les intentions de jeu avec et sans le ballon"

func _tab(parent: TabContainer, caption: String) -> Control:
	var page := Control.new()
	page.name = caption
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page)
	return page

## Les quatre zones en tableau façon Effectif : une ligne par zone (numéro, nom, repère sur le terrain), puis pour
## l'attaque et la défense une pastille de couleur qui ouvre directement le menu des choix du moteur, et la pastille
## d'état (« Plan principal » ou « Consigne locale », un clic revient au plan principal).
## Couleurs communes avec les Consignes et l'en-tête Tactique : attaque bleue (ballon), défense violette (bouclier).
const ATTAQUE := Pastilles.BLEU
const DEFENSE := Pastilles.VIOLET
const LOCALE := Pastilles.TURQUOISE
const LIGNE_Y := 118
const LIGNE_H := 150
const LIGNE_ECART := 22
## Colonnes du tableau (unités du gabarit, depuis le bord gauche de la ligne). Zone : numéro, puis nom et « En cours »
## dessous ; Attaque et Défense : pastille du choix et, juste dessous dans la même cellule, la pastille d'état.
const COL_NOM := 124
const COL_BANDE := 500
const COL_CHOIX := [740.0, 1210.0]
## Largeur du tableau ; le schéma du terrain prend le reste à droite.
const TABLE_L := 1700

func _zones() -> void:
	var zones: Array = data.get("zones", [])
	var hauteur := LIGNE_Y + zones.size() * (LIGNE_H + LIGNE_ECART) + 10
	var table := D.panel(zone_page, Rect2(15, 16, TABLE_L, hauteur), "Les quatre zones", "flag", "", "PlaybookZonesTable")
	for entete: Array in [["ZONE", COL_NOM], ["TERRAIN", COL_BANDE], ["ATTAQUE", COL_CHOIX[0]], ["DÉFENSE", COL_CHOIX[1]]]:
		D.text(table, 14 + entete[1], 98, entete[0], 20, Charte.IVOIRE_3, 700, 240)
	for i in zones.size():
		_ligne_zone(table, i, zones[i], LIGNE_Y + i * (LIGNE_H + LIGNE_ECART))
	_field(zones, hauteur)
	_notice(zone_page, 872)

func _ligne_zone(table: Control, i: int, zone: Dictionary, y: float) -> void:
	var id := str(zone.id)
	var active: bool = data.get("currentZone") == zone.id
	var locale := str(zone.get("attack", "inherit")) != "inherit" or str(zone.get("defence", "inherit")) != "inherit"
	# Zone actuelle du match : fond vert de sélection ; consigne locale : voile turquoise et liseré.
	var fond: Color = Charte.SELECTION if active else Charte.PANNEAU_2.lerp(LOCALE, .12) if locale else Charte.PANNEAU_2
	var ligne := D.rect(table, Rect2(14, y, TABLE_L - 28, LIGNE_H), fond, Charte.RAYON_PETIT)
	ligne.name = "PlaybookZone_" + id
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := ligne.get_theme_stylebox("panel") as StyleBoxFlat
	ligne.mouse_entered.connect(func(): style.bg_color = fond.lerp(Charte.IVOIRE, .06))
	ligne.mouse_exited.connect(_fin_survol.bind(ligne, style, fond))
	if locale: D.rect(ligne, Rect2(0, 10, 5, LIGNE_H - 20), LOCALE, 2)
	var numero := D.rect(ligne, Rect2(18, (LIGNE_H - 84) / 2.0, 84, 84), Pastilles.VERT if active else Charte.PANNEAU_3, Charte.RAYON_PETIT)
	var chiffre := D.text(numero, 42, 62, "%02d" % (i + 1), 46, Charte.PANNEAU if active else C.IVORY, 800, 84, HORIZONTAL_ALIGNMENT_CENTER)
	chiffre.add_theme_font_override("font", Charte.TITRE_FICHE)
	# Nom au milieu de la ligne ; zone actuelle : le nom remonte et « En cours » prend sa place dessous.
	D.text(ligne, COL_NOM, LIGNE_H / 2.0 - 8 if active else LIGNE_H / 2.0 + 11, str(zone.label), 30, Pastilles.VERT if active else C.IVORY, 700, COL_BANDE - COL_NOM - 20)
	if active: Pastilles.poser(ligne, Pastilles.pastille("En cours", Pastilles.VERT, "flag-solid", "Zone actuelle du match", 20, "PlaybookZoneActuelle_" + id), COL_NOM, LIGNE_H / 2.0 + 6)
	var bande := Bande.new()
	bande.name = "PlaybookZoneBande_" + id
	bande.indice = i
	bande.actuelle = active
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(bande)
	D.place(bande, Rect2(COL_BANDE, (LIGNE_H - 34) / 2.0, 180, 34))
	for j in 2:
		var key: String = ["attack", "defence"][j]
		var options: Array = data.get(["attackOptions", "defenceOptions"][j], [])
		var effective := str(zone.get(["effectiveAttack", "effectiveDefence"][j], ""))
		var chosen := str(zone.get(key, "inherit"))
		var cle_locale := chosen != "inherit"
		# Pastille du choix : couleur de l'attaque ou de la défense ; un clic ouvre le menu des choix (clic direct, sans Confirmer).
		var ancre: Array = [null]
		var ouvrir := (func(): _menu_options(ancre[0], key, options, chosen, id)) if available else Callable()
		var bulle := _description(options, chosen) if cle_locale else "Plan principal"
		var choix := Pastilles.pastille(_option_title(options, effective), ATTAQUE if j == 0 else DEFENSE, "ball" if j == 0 else "shield", bulle, 27, "Playbook_%s_%s" % [id, key], ouvrir)
		ancre[0] = choix
		# État, juste sous le choix : « Plan principal » (suit le choix général) ou « Consigne locale » (un clic revient au plan principal).
		var retour := func(): Rules._choose(app, key, "inherit", id)
		var etat := Pastilles.pastille("Consigne locale" if cle_locale else "Plan principal", LOCALE if cle_locale else Charte.IVOIRE_2, "flag-solid" if cle_locale else "renew", "Revenir au plan principal" if cle_locale else "Cette zone suit le plan principal", 19, "PlaybookEtat_%s_%s" % [id, key], retour if cle_locale and available else Callable())
		var h_choix := choix.get_combined_minimum_size().y / C.density
		var h_etat := etat.get_combined_minimum_size().y / C.density
		var haut := (LIGNE_H - h_choix - 8 - h_etat) / 2.0
		Pastilles.poser(ligne, choix, COL_CHOIX[j], haut)
		Pastilles.poser(ligne, etat, COL_CHOIX[j], haut + h_choix + 8)
		for pastille: Control in [choix, etat]:
			if pastille is Button: _recaler.call_deferred(pastille)

## Menu des choix du moteur sous la pastille : l'option cochée est la consigne actuelle ; un clic l'applique.
func _menu_options(ancre: Control, key: String, options: Array, chosen: String, zone: String) -> void:
	if ancre == null or not ancre.is_inside_tree(): return
	var menu := PopupMenu.new()
	menu.name = "PlaybookMenu_%s_%s" % [zone, key]
	menu.add_theme_stylebox_override("panel", C.box(C.PANEL, C.LINE, 5, 10))
	menu.add_theme_font_override("font", C.BOLD)
	menu.add_theme_font_size_override("font_size", C.font_px(23))
	menu.add_theme_color_override("font_color", C.IVORY)
	menu.add_theme_color_override("font_hover_color", C.IVORY)
	for k in options.size():
		var option: Dictionary = options[k]
		menu.add_radio_check_item(str(option.label), k)
		menu.set_item_checked(k, str(option.id) == chosen)
		if str(option.id) != "inherit": menu.set_item_tooltip(k, str(option.get("description", "")))
	menu.id_pressed.connect(_appliquer.bind(options, key, chosen, zone))
	menu.popup_hide.connect(menu.queue_free)
	ancre.add_child(menu)
	var taille := ancre.get_global_transform_with_canvas().get_scale() * ancre.size
	menu.position = Vector2i(ancre.get_screen_position() + Vector2(0, taille.y + 4))
	menu.min_size = Vector2i(int(maxf(taille.x, C.px(260))), 0)
	menu.popup()

## Pastille cliquable une fois dans l'arbre : le fond reprend la taille réelle du texte (mesurée avant l'entrée dans
## l'arbre, elle débordait à certaines tailles d'écran), même hauteur que les pastilles d'affichage.
func _recaler(bouton: Control) -> void:
	if not is_instance_valid(bouton): return
	var contenu := bouton.find_child("Contenu", false, false) as Control
	if contenu == null: return
	var minimum := contenu.get_combined_minimum_size()
	contenu.size = minimum
	var haut := maxf(minimum.y, 30.0)
	contenu.position = Vector2(0, (haut - minimum.y) / 2.0)
	bouton.custom_minimum_size = Vector2(minimum.x, haut)
	bouton.size = Vector2(minimum.x, haut)

func _appliquer(k: int, options: Array, key: String, chosen: String, zone: String) -> void:
	if k >= 0 and k < options.size() and str(options[k].id) != chosen: Rules._choose(app, key, str(options[k].id), zone)

## Survol de ligne : la ligne se démarque ; elle ne s'éteint qu'une fois la souris vraiment sortie (pas sur une pastille).
func _fin_survol(ligne: Control, style: StyleBoxFlat, fond: Color) -> void:
	if not Rect2(Vector2.ZERO, ligne.size).has_point(ligne.get_local_mouse_position()): style.bg_color = fond

func _field(zones: Array, hauteur: float) -> void:
	var gauche := 15.0 + TABLE_L + 14.0
	var largeur := 2231.0 - gauche
	var panel := D.panel(zone_page, Rect2(gauche, 16, largeur, hauteur), "Les zones du terrain", "tactic", "", "PlaybookPitch")
	var haut := 100.0
	var bas := hauteur - 44.0
	D.text(panel, largeur / 2.0, haut - 8, "EN-BUT ADVERSE", 18, GOLD, 700, largeur - 40, HORIZONTAL_ALIGNMENT_CENTER)
	var field := Field.new()
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in zones.size():
		if zones[i].id == data.get("currentZone"): field.current = i
	panel.add_child(field)
	var h := bas - haut
	D.place(field, Rect2((largeur - 380) / 2.0, haut, 380, h))
	var centers := [.89, .64, .36, .11]
	for i in mini(centers.size(), zones.size()):
		var y: float = h * centers[i]
		D.rect(field, Rect2(20, y - 23, 340, 46), Color("103127"), Charte.RAYON_PETIT, GREEN if field.current == i else Color("45675a"))
		D.text(field, 190, y + 9, "%02d  ·  %s" % [i + 1, zones[i].label], 24, C.IVORY, 700, 324, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(panel, largeur / 2.0, bas + 30, "TON EN-BUT", 18, GREEN, 700, largeur - 40, HORIZONTAL_ALIGNMENT_CENTER)

func _phases() -> void:
	var phases: Array = data.get("setPieces", [])
	# Un seul panneau liste : une section par phase (Mêlées, Touches, Renvois), une ligne par choix ; la ligne choisit.
	var icons := ["people", "flag", "ball"]
	var liste := D.panel(phase_page, Rect2(16, 16, PHASES_L, 826), "Phases arrêtées", "flag", "", "PlaybookPhases")
	var y := 68.0
	for i in phases.size():
		var phase: Dictionary = phases[i]
		var symbole := C.icon(icons[i % icons.size()], 22, GOLD)
		liste.add_child(symbole)
		D.place(symbole, Rect2(24, y + 12, 22, 22))
		var titre := D.text(liste, 56, y + 31, str(phase.label).to_upper(), 22, GOLD, 700, 400)
		titre.name = "PlaybookPhase_" + str(phase.key)
		y += 44
		var choice: String = str(phase.get("selected", ""))
		for option: Dictionary in phase.get("options", []):
			_choix(liste, y, str(phase.key), option, option.id == choice)
			y += CHOIX_H + 6
		y += 6
	# La photo de touche reste en bandeau vertical à droite de la liste.
	var cadre := D.panel(phase_page, Rect2(16 + PHASES_L + 16, 16, 2215 - PHASES_L - 16, 826), "", "", "", "PlaybookPhasesPhoto")
	cadre.clip_contents = true
	D.photo(cadre, "lineout-analysis", Rect2(0, 0, 2215 - PHASES_L - 16, 826), .5)
	_notice(phase_page, 872)

## Effets d'un choix de phase arrêtée : [icône, mot, signe] ; « + » gain (vert), « − » perte (rouge), « = » habituel.
## La phrase du moteur reste en infobulle de la ligne. Renvois : portée en mètres depuis la ligne médiane.
const EFFETS := {
	"scrum": {
		"equilibre": [["renew", "Compromis habituel", "="]],
		"securiser": [["shield", "Conservation", "+"], ["arrow", "Mètres", "−"], ["target", "Essai direct", "−"]],
		"pousser": [["arrow", "Mètres si gagnée", "+"], ["shield", "Conservation", "−"]],
	},
	"lineout": {
		"equilibre": [["renew", "Compromis habituel", "="]],
		"courte": [["shield", "Conservation", "+"], ["arrow", "Terrain", "−"]],
		"fond": [["arrow", "Mètres", "+"], ["people", "Jeu derrière", "+"], ["target", "Lancer sûr", "−"]],
		"maul": [["people", "Puissance des avants", "+"], ["shield", "Conservation", "−"]],
	},
	"kickoff": {
		"normal": [["flag", "Distance", "="], ["ball", "Duel aérien", "="]],
		"court": [["ball", "Récupération", "+"], ["flag", "Territoire", "−"]],
		"long": [["flag", "Territoire", "+"], ["ball", "Récupération", "−"]],
	},
}
const PORTEES := {"court": Vector2(10, 14), "long": Vector2(18, 26)}

## Demi-terrain du renvoi : ligne médiane à gauche, ligne des 10 m, zone de chute du choix en clair.
class Portee extends Control:
	var zone := Vector2.ZERO
	var choisie := false

	func _draw() -> void:
		var metre := size.x / 50.0
		draw_rect(Rect2(Vector2.ZERO, size), Color("18573d"))
		var craie := Color("dce7cb", .8)
		var epais := maxf(1.0, C.density * 2.0)
		draw_line(Vector2(0, 0), Vector2(0, size.y), craie, epais * 1.5)
		draw_dashed_line(Vector2(10 * metre, 0), Vector2(10 * metre, size.y), Color(craie, .55), epais, C.px(6))
		draw_line(Vector2(28 * metre, 0), Vector2(28 * metre, size.y), Color(craie, .4), epais)
		if zone != Vector2.ZERO:
			draw_rect(Rect2(zone.x * metre, 2, (zone.y - zone.x) * metre, size.y - 4), Color(Charte.VERT_CLAIR if choisie else Charte.IVOIRE_2, .85))
		var police := C.BOLD
		var taille := maxi(11, int(size.y * .42))
		var texte := "%d–%d m" % [int(zone.x), int(zone.y)] if zone != Vector2.ZERO else "≥ 10 m"
		draw_string(police, Vector2(0, size.y * .7), texte, HORIZONTAL_ALIGNMENT_RIGHT, size.x - C.px(6), taille, Charte.IVOIRE)

const PHASES_L := 1600
const CHOIX_H := 52
const CHOIX_L := PHASES_L - 40

## Une ligne de choix : nom, pastilles d'effet (+ portée pour les renvois), « Retenu » pour le choix actuel ;
## toute la ligne choisit l'option.
func _choix(tile: Control, y: float, cle: String, option: Dictionary, selected: bool) -> void:
	var id := str(option.id)
	D.rect(tile, Rect2(20, y, CHOIX_L, CHOIX_H), Charte.SELECTION if selected else Charte.PANNEAU_2, Charte.RAYON_PETIT)
	if selected: D.rect(tile, Rect2(20, y + 8, 5, CHOIX_H - 16), GREEN, 2)
	var ligne := Button.new()
	ligne.name = "PlaybookChoix_%s_%s" % [cle, id]
	ligne.flat = true
	ligne.focus_mode = Control.FOCUS_ALL
	ligne.set_meta("immersive_style_applied", true)
	ligne.tooltip_text = "%s · %s" % [option.label, option.get("description", "")]
	ligne.accessibility_name = ligne.tooltip_text
	var vide := StyleBoxEmpty.new()
	var survol := C.box(Color(Charte.IVOIRE, .06), Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	Charte.sans_ombre(survol)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0)
	Charte.sans_ombre(focus)
	focus.set_border_width_all(2)
	for etat in ["normal", "disabled", "pressed"]: ligne.add_theme_stylebox_override(etat, vide)
	ligne.add_theme_stylebox_override("hover", survol)
	ligne.add_theme_stylebox_override("focus", focus)
	ligne.disabled = not available or selected
	ligne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not ligne.disabled else Control.CURSOR_ARROW
	ligne.pressed.connect(func(): Rules._choose(app, cle, id))
	tile.add_child(ligne)
	D.place(ligne, Rect2(20, y, CHOIX_L, CHOIX_H))
	D.text(tile, 44, y + CHOIX_H / 2.0 + 9, option.label, 25, GREEN if selected else C.IVORY, 700, 380)
	if cle == "kickoff":
		var portee := Portee.new()
		portee.name = "PlaybookPortee_" + id
		portee.zone = PORTEES.get(id, Vector2.ZERO)
		portee.choisie = selected
		portee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(portee)
		D.place(portee, Rect2(1160, y + (CHOIX_H - 28) / 2.0, 216, 28))
	var x := 440.0
	for effet: Array in EFFETS.get(cle, {}).get(id, []):
		var signe: String = effet[2]
		var couleur: Color = Pastilles.VERT if signe == "+" else Pastilles.ROUGE if signe == "−" else Charte.IVOIRE_2
		var texte: String = effet[1] if signe == "=" else "%s %s" % [signe, effet[1]]
		var pastille := Pastilles.pastille(texte, couleur, effet[0], "", 18, "PlaybookEffet_%s_%s_%d" % [cle, id, int(x)])
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x += Pastilles.poser(tile, pastille, x, y + (CHOIX_H - pastille.get_combined_minimum_size().y / C.density) / 2.0) + 10.0
	if selected:
		var retenu := Pastilles.pastille("Retenu", GREEN, "check", "", 18, "PlaybookRetenu_" + cle)
		retenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Pastilles.poser_a_droite(tile, retenu, 20 + CHOIX_L - 16, y + (CHOIX_H - retenu.get_combined_minimum_size().y / C.density) / 2.0)

func _advice() -> void:
	var analysis := D.panel(advice_page, Rect2(16, 16, 1444, 826), "Ce que voit l’adjoint", "people", "", "PlaybookAdviceAnalysis")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	analysis.add_child(scroll)
	D.place(scroll, Rect2(19, 65, 1406, 741))
	var content := C.v(12)
	C.fill(content)
	scroll.add_child(content)
	Rules._advice(app, content, data, available)
	Legacy.apply(content, Color("09673e"))
	C.reach_controls(content)
	var scene := D.panel(advice_page, Rect2(1476, 16, 755, 826), "Lecture du rapport de force", "tactic", "", "PlaybookAdviceContext")
	D.photo(scene, "analysis-room", Rect2(14, 67, 727, 330), .50)
	# Rapport de force en lignes : libellé à gauche, pastille de couleur à droite (attaque bleue, défense violette).
	var general: Dictionary = data.get("general", {})
	var en_match: bool = data.get("inMatch", false)
	var lignes := [
		["Attaque principale", Pastilles.pastille(str(general.get("attackLabel", "—")), ATTAQUE, "ball", "", 24, "PlaybookAdviceAttaque")],
		["Défense principale", Pastilles.pastille(str(general.get("defenceLabel", "—")), DEFENSE, "shield", "", 24, "PlaybookAdviceDefense")],
		["Moment", Pastilles.pastille("Match en cours" if en_match else "Avant le match", Pastilles.VERT if en_match else Charte.IVOIRE_2, "clock", "", 22, "PlaybookAdviceMoment")],
	]
	# Décision fermée : une pastille (cadenas + mot), la phrase du moteur en infobulle.
	var raison := str(data.get("reason", ""))
	if not raison.is_empty():
		var mot := "Match à mettre en pause" if en_match or raison.contains("pause") else "Saison terminée"
		lignes.append(["Carnet", Pastilles.pastille(mot, Pastilles.ORANGE, "lock", raison, 20, "PlaybookAdviceVerrou")])
	var y := 418.0
	for ligne: Array in lignes:
		D.rect(scene, Rect2(14, y, 727, 64), Charte.PANNEAU_2, Charte.RAYON_PETIT)
		D.text(scene, 34, y + 40, ligne[0], 23, C.MUTED, 600, 320)
		var pastille: Control = ligne[1]
		Pastilles.poser_a_droite(scene, pastille, 721, y + (64 - pastille.get_combined_minimum_size().y / C.density) / 2.0)
		y += 72
	D.button(scene, Rect2(21, 729, 709, 62), "Ouvrir le match", func(): app._navigate("Match"), false, "arrow", false, Color("09673e"), "PlaybookGoMatch")
	_notice(advice_page, 872)

func _notice_text() -> String:
	return Copy.notice("playbook", data.get("notice", "")) if available else str(data.get("reason", ""))

## La règle d'usage est derrière le « i » du surtitre ; la bande ne s'affiche que pour une alerte (carnet indisponible)
## ou un traitement en cours.
func _notice(parent: Node, y: int) -> void:
	var text := _notice_text()
	if available: return
	if text.is_empty() and app.waiting: text = "Décision en cours de traitement…"
	if text.is_empty(): return
	var tile := D.panel(parent, Rect2(15, y, 2216, 60), "", "", "", "PlaybookNotice")
	D.text(tile, 21, 41, text, 24, C.ALERT, 500, 2173)

func _selector(parent: Node, rectangle: Rect2, key: String, options: Array, selected: String, zone: String = "") -> void:
	var control := OptionButton.new()
	control.name = "Playbook_" + zone + "_" + key
	control.accessibility_name = key if zone.is_empty() else "%s · %s" % [zone, key]
	control.fit_to_longest_item = false
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.disabled = not available
	control.add_theme_font_override("font", C.BOLD)
	control.add_theme_font_size_override("font_size", C.font_px(24))
	control.add_theme_color_override("font_color", C.IVORY)
	control.add_theme_color_override("font_hover_color", C.IVORY)
	control.add_theme_color_override("font_disabled_color", C.MUTED)
	control.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Charte.FILET, Charte.RAYON_PILULE, 13))
	control.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2, Charte.IVOIRE_3, Charte.RAYON_PILULE, 13))
	control.add_theme_stylebox_override("disabled", C.box(Charte.PANNEAU, Charte.FILET, Charte.RAYON_PILULE, 13))
	control.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, GOLD, Charte.RAYON_PILULE, 0))
	var popup := control.get_popup()
	popup.add_theme_stylebox_override("panel", C.box(C.PANEL, C.LINE, 5, 10))
	popup.add_theme_font_override("font", C.DISPLAY)
	popup.add_theme_font_size_override("font_size", C.font_px(23))
	popup.add_theme_color_override("font_color", C.IVORY)
	popup.add_theme_color_override("font_hover_color", C.IVORY)
	for option: Dictionary in options:
		control.add_item(str(option.label))
		control.set_item_metadata(control.item_count - 1, str(option.id))
		if option.id == selected: control.select(control.item_count - 1)
	control.item_selected.connect(func(index: int): Rules._choose(app, key, str(control.get_item_metadata(index)), zone))
	parent.add_child(control)
	D.place(control, rectangle)

func _metric(parent: Node, rectangle: Rect2, label: String, value: Variant, tone: Color) -> void:
	var tile := D.rect(parent, rectangle, Charte.PANNEAU_2, Charte.RAYON_PETIT, Color(C.LINE, .80))
	var middle := rectangle.size.y / 2.0 + 7
	D.text(tile, 12, middle, label, 21, C.MUTED, 500, rectangle.size.x * .46)
	D.text(tile, rectangle.size.x - 12, middle, value, 24, tone, 700, rectangle.size.x * .55, HORIZONTAL_ALIGNMENT_RIGHT)

func _option_title(options: Array, id: String) -> String:
	for entry: Dictionary in options:
		if entry.id == id: return str(entry.label)
	return "—"

func _description(options: Array, id: String) -> String:
	for entry: Dictionary in options:
		if entry.id == id: return str(entry.get("description", ""))
	return ""
