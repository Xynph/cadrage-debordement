extends Control
## Plan de jeu (maquette A du 07/12/2026) : en-tête (plan principal, prochain adversaire, trois onglets) ; l'onglet des
## quatre zones est le terrain (playbook_zones.gd) ; Phases arrêtées et Lecture du match restent ici.
const Copy = preload("res://ui/management_copy.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Legacy = preload("res://ui/immersive08/legacy_style.gd")
const Rules = preload("res://ui/playbook_view.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Styles = preload("res://ui/immersive08/playbook_styles.gd")
const Zones = preload("res://ui/immersive08/playbook_zones.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const GREEN = Charte.VERT_CLAIR
const GOLD = Charte.DORE
const TABS = ["Les quatre zones", "Phases arrêtées", "Lecture du match"]
## Haut des onglets sous l'en-tête et hauteur d'un onglet au gabarit (unités), hors place en plus.
const HAUT_ONGLETS := 150
const HAUT_PAGE := 1080

var app: Control
var data: Dictionary
var available := false
var zone_page: Control
var phase_page: Control
var advice_page: Control
var haut_page := float(HAUT_PAGE)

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
	haut_page = HAUT_PAGE + _place_en_plus()
	size.y = C.px(HAUT_ONGLETS + haut_page)
	var conteneur := get_parent() as Control
	conteneur.custom_minimum_size.y = maxf(conteneur.custom_minimum_size.y, size.y)
	_header()
	if data.get("zones", []).is_empty():
		var empty := D.panel(self, Rect2(0, 229, 2248, 473), "Le carnet de jeu", "tactic")
		D.text(empty, 24, 124, data.get("reason", "Carnet indisponible dans cette carrière."), 31, C.IVORY, 600, 2163)
		D.photo(empty, "tactics-briefing", Rect2(22, 161, 2203, 289))
		return
	var tabs := TabContainer.new()
	tabs.name = "PlaybookTabs"
	# Les onglets sont les pilules de l'en-tête : la barre du conteneur reste cachée.
	tabs.tabs_visible = false
	tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(tabs)
	D.place(tabs, Rect2(0, HAUT_ONGLETS, 2248, haut_page))
	zone_page = _tab(tabs, TABS[0])
	phase_page = _tab(tabs, TABS[1])
	advice_page = _tab(tabs, TABS[2])
	Zones.construire(app, zone_page, data, available, haut_page)
	_notice(zone_page, 400)
	_phases()
	_advice()
	tabs.current_tab = clampi(int(app.management_ui.get("playbook_tab", 0)), 0, TABS.size() - 1)
	_onglets(tabs)
	tabs.tab_changed.connect(func(index: int): app.management_ui.playbook_tab = index)

## Hauteur libre sous le gabarit (écrans où la barre haute et le pied laissent de la place) : le terrain la prend.
func _place_en_plus() -> float:
	var marge: Control = app.get("workspace_inset")
	if marge == null or not is_instance_valid(marge): return 0.0
	var scene := marge.get_parent() as Control
	var travail := scene.get_parent() as Control
	var coque := travail.get_parent() as Control
	var gabarit := coque.get_parent() as Control
	var dessus := 0.0
	for enfant: Control in travail.get_children():
		if enfant != scene and enfant.visible: dessus += enfant.get_combined_minimum_size().y
	var rail := 0.0
	for enfant: Control in coque.get_children():
		if enfant != travail and enfant.visible: rail += enfant.get_combined_minimum_size().x
	var facteur := minf(1.0, (gabarit.size.x - rail) / float(C.px(2312)))
	if facteur <= 0.0 or gabarit.scale.y <= 0.0: return 0.0
	var pied := maxf(C.px(44), 38.0 / gabarit.scale.y)
	var libre := (gabarit.size.y - dessus) / facteur - marge.get_theme_constant("margin_top") - marge.get_theme_constant("margin_bottom") - pied - C.px(16)
	# 4 unités de marge : les arrondis au pixel ne font jamais apparaître de barre de défilement.
	return clampf(floorf(libre / C.density - HAUT_ONGLETS - HAUT_PAGE) - 4.0, 0.0, 160.0)

func _header() -> void:
	app.heading = D.text(self, 0, 64, "PLAN DE JEU", 69, C.IVORY, 800)
	app.heading.add_theme_font_override("font", Charte.TITRE_FICHE)
	app.heading.size.x = Charte.TITRE_FICHE.get_string_size("PLAN DE JEU", HORIZONTAL_ALIGNMENT_LEFT, -1, app.heading.get_theme_font_size("font_size")).x + 2
	# La règle des consignes locales passe derrière un « i » à côté du titre.
	var regle := _notice_text()
	if not regle.is_empty() and available: Pastilles.poser(self, Pastilles.info(regle, "i", "PlaybookRuleInfo"), (app.heading.position.x + app.heading.size.x) / C.density + 18, 26)
	var rang := C.h(12)
	rang.name = "PlaybookHero"
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rang)
	D.place(rang, Rect2(0, 84, 1450, 52))
	_mot(rang, "PLAN PRINCIPAL", 19, C.MUTED, 700)
	var general: Dictionary = data.get("general", {})
	for cle: String in ["attack", "defence"]:
		var valeur := str(general.get(cle, ""))
		if valeur.is_empty(): continue
		var options: Array = data.get("attackOptions" if cle == "attack" else "defenceOptions", []).filter(func(o: Dictionary): return o.id != "inherit")
		var ancre: Array = [null]
		var ouvrir := (func(): Zones.menu(app, ancre[0], "PlaybookMenuMain_" + cle, options, valeur, func(v: String): Zones.choisir_principal(app, data, cle, v))) if available else Callable()
		var pastille := Styles.pilule(str(general.get(cle + "Label", "—")), Styles.couleur(cle, valeur), Styles.picto(cle, valeur), 21, 42, false, ouvrir, "PlaybookHeader_" + cle, 14)
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.tooltip_text = ("Attaque principale · " if cle == "attack" else "Défense principale · ") + str(general.get(cle + "Label", "—"))
		ancre[0] = pastille
		rang.add_child(pastille)
	_prochain(rang)
	var lien := D.button(self, C.reach_rect(Rect2(1768, 8, 480, 48)), "Consignes principales", func():
		if not app.management_ui.get("preparation") is Dictionary: app.management_ui.preparation = {"tab":1,"outer":[0,0,0],"attack":0,"defense":0,"focus":["","",""]}
		else: app.management_ui.preparation.tab = 1
		app._navigate("Préparation"), false, "arrow", false, Color("09673e"), "PlaybookOpenPreparation")
	lien.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for etat in ["normal", "disabled"]: lien.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	lien.tooltip_text = "Régler les intentions de jeu avec et sans le ballon"

func _mot(parent: Control, texte: String, corps: int, encre: Color, poids: int) -> Label:
	var mot := C.label(texte, corps, encre, true, poids)
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(mot)
	return mot

## Prochain adversaire et date (seulement s'ils existent) ; le nom ouvre la fiche du club.
func _prochain(rang: Control) -> void:
	var adversaire := Zones.adversaire_de(app)
	if adversaire.is_empty(): return
	_mot(rang, "  ·  Prochain :", 23, C.MUTED, 600)
	var Bureau: GDScript = load("res://ui/immersive08/office.gd")
	var nom := C.label(G.club_name(adversaire), 24, C.IVORY, true, 700)
	nom.name = "PlaybookNextOpponent"
	# Taille posée sur le nom avant l'enveloppe : le lien du Bureau reprend la hauteur minimale de son contenu (cible
	# d'au moins 24 px) ; largeur mesurée avec la police (hors de l'arbre, elle laissait un blanc après le nom).
	var largeur := ceilf(C.font(700).get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x) + 2.0
	nom.custom_minimum_size = Vector2(largeur, C.px(C.reach(42)))
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var lien: Control = Bureau.reading_control(app, nom, Bureau.club_reading_target(app, adversaire), "PlaybookNextOpponentLink", G.club_name(adversaire))
	lien.custom_minimum_size = nom.custom_minimum_size
	lien.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(lien)
	var quand: String = P.fixture_date(app.model.next)
	if not quand.is_empty(): _mot(rang, "·  " + quand, 23, C.MUTED, 600)
	var blason := G.crest(adversaire, C.px(34))
	blason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(blason)

func _onglets(tabs: TabContainer) -> void:
	var rang := C.h(10)
	rang.alignment = BoxContainer.ALIGNMENT_END
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rang)
	D.place(rang, Rect2(1448, 80, 800, 56))
	var boutons: Array[Button] = []
	for i in TABS.size():
		var bouton := Button.new()
		bouton.name = "PlaybookTabButton_%d" % i
		bouton.text = TABS[i]
		bouton.set_meta("immersive_style_applied", true)
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.custom_minimum_size.y = C.px(C.reach(52))
		bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bouton.add_theme_font_override("font", C.BOLD)
		bouton.add_theme_font_size_override("font_size", C.font_px(25))
		bouton.pressed.connect(func(): tabs.current_tab = i)
		rang.add_child(bouton)
		boutons.append(bouton)
	var peindre := func(actif: int):
		for i in boutons.size():
			var choisi := i == actif
			for etat in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				var fond := Charte.IVOIRE if choisi else Charte.PANNEAU_2 if etat in ["hover", "pressed", "hover_pressed"] else Color.TRANSPARENT
				if etat == "focus": fond = Color.TRANSPARENT
				var style := C.box(fond, Charte.IVOIRE if etat == "focus" else Color.TRANSPARENT if choisi else Charte.FILET, Charte.RAYON_PILULE, 0)
				Charte.sans_ombre(style)
				style.content_margin_left = C.px(24)
				style.content_margin_right = C.px(24)
				boutons[i].add_theme_stylebox_override(etat, style)
			for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				boutons[i].add_theme_color_override(etat, Charte.PANNEAU if choisi else C.IVORY)
	peindre.call(tabs.current_tab)
	tabs.tab_changed.connect(peindre)

func _tab(parent: TabContainer, caption: String) -> Control:
	var page := Control.new()
	page.name = caption
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page)
	return page

func _phases() -> void:
	var phases: Array = data.get("setPieces", [])
	# Un seul panneau liste : une section par phase (Mêlées, Touches, Renvois), une ligne par choix ; la ligne choisit.
	var icons := ["people", "flag", "ball"]
	var liste := D.panel(phase_page, Rect2(0, 0, PHASES_L, haut_page), "Phases arrêtées", "flag", "", "PlaybookPhases")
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
	var cadre := D.panel(phase_page, Rect2(PHASES_L + 16, 0, 2248 - PHASES_L - 16, haut_page), "", "", "", "PlaybookPhasesPhoto")
	cadre.clip_contents = true
	D.photo(cadre, "lineout-analysis", Rect2(0, 0, 2248 - PHASES_L - 16, haut_page), .5)
	_notice(phase_page, 1010)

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
const CHOIX_H := 66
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
	var analysis := D.panel(advice_page, Rect2(0, 0, 1476, haut_page), "Ce que voit l’adjoint", "people", "", "PlaybookAdviceAnalysis")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	analysis.add_child(scroll)
	D.place(scroll, Rect2(19, 65, 1438, haut_page - 85))
	var content := C.v(12)
	C.fill(content)
	scroll.add_child(content)
	Rules._advice(app, content, data, available)
	Legacy.apply(content, Color("09673e"))
	C.reach_controls(content)
	var scene := D.panel(advice_page, Rect2(1493, 0, 755, haut_page), "Lecture du rapport de force", "tactic", "", "PlaybookAdviceContext")
	D.photo(scene, "analysis-room", Rect2(14, 67, 727, 330), .50)
	# Rapport de force en lignes : libellé à gauche, pastille à la couleur du style à droite.
	var general: Dictionary = data.get("general", {})
	var en_match: bool = data.get("inMatch", false)
	var lignes := [
		["Attaque principale", Pastilles.pastille(str(general.get("attackLabel", "—")), Styles.couleur("attack", str(general.get("attack", ""))), "ball", "", 24, "PlaybookAdviceAttaque")],
		["Défense principale", Pastilles.pastille(str(general.get("defenceLabel", "—")), Styles.couleur("defence", str(general.get("defence", ""))), "shield", "", 24, "PlaybookAdviceDefense")],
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
	D.button(scene, Rect2(21, haut_page - 90, 709, 62), "Ouvrir le match", func(): app._navigate("Match"), false, "arrow", false, Color("09673e"), "PlaybookGoMatch")
	_notice(advice_page, 1010)

func _notice_text() -> String:
	return Copy.notice("playbook", data.get("notice", "")) if available else str(data.get("reason", ""))

## La règle d'usage est derrière le « i » du surtitre ; la bande ne s'affiche que pour une alerte (carnet indisponible)
## ou un traitement en cours.
func _notice(parent: Node, y: int) -> void:
	var text := _notice_text()
	if available: return
	if text.is_empty() and app.waiting: text = "Décision en cours de traitement…"
	if text.is_empty(): return
	var tile := D.panel(parent, Rect2(0, y, 2248, 60), "", "", "", "PlaybookNotice")
	D.text(tile, 21, 41, text, 24, C.ALERT, 500, 2205)
