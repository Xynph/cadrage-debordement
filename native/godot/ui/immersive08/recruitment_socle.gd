extends Control
## Écran Recrutement, socle (découpe de recruitment_canvas.gd, sans changement) : constantes, état partagé, petites aides en statiques, actions de navigation.
## Chaîne d'héritage : socle ← en-tête, besoins et onglets ← filtres ← coût de l'offre ← lignes ← tableau ← recruitment_canvas.gd (fichier public).
const FocusLater := preload("res://ui/focus_later.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/management_state.gd")
const Decisions = preload("res://ui/decision_views.gd")
const Dialogs = preload("res://ui/immersive08/dialogs.gd")
const Link = preload("res://ui/entity_link.gd")
const Sort = preload("res://ui/recruitment_sort.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const SalesView = preload("res://ui/player_sales_view.gd")
const Observation = preload("res://ui/player_observation.gd")
const Identity = preload("res://ui/player_identity.gd")
const EnPlace = preload("res://ui/confirmation_en_place.gd")
const Attributs = preload("res://ui/player_attributes.gd")
const Listes = preload("res://ui/immersive08/listes_joueurs.gd")
const Bandeau = preload("res://ui/bandeau_filtres.gd")
const Releve = preload("res://ui/immersive08/recruitment_releve.gd")
const Joker = preload("res://ui/immersive08/joker_medical_page.gd")
const ROW_HEIGHT := 32
# Construction progressive de la liste : les premières lignes tout de suite, le reste sur les images suivantes.
const FIRST_ROWS := 26
const ROWS_PER_FRAME := 18
const VISIBLE_MARGIN := 6
const WIDTH := 2248
const HAUTEUR := 1250
const TABLE_TOP := 332.0
const HEADER_H := 32.0
const ROWS_H := 640.0
## Marge sous la dernière ligne : elle reste entière et loin des coins arrondis du panneau en fin de défilement.
const BAS_TABLEAU := 22.0
const COST_TOP := 1020.0
## Bandeau des filtres (demande de Léo du 21/11/2026) : sous les onglets, filtres puis pastilles de poste, détouré.
const Y_BANDEAU := 294.0
const Y_FILTRES := Y_BANDEAU + 10.0
const TABS := ["Besoins du club", "Recherche", "Joueurs suivis", "Rapports"]
const WEEKS_PER_YEAR := 52

var app: Control
var state: Dictionary
var data: Dictionary
var tab := 0
var report_by_player := {}
var _generation := 0
var table_rows: Control
var count: Control
var table_scroll: ScrollContainer
var direction: Button
var position_filter: OptionButton
var sort_headers: Dictionary = {}
var tiles: Control
var cost: Control
var columns: Array = []
var _selected: Dictionary = {}
var _signature_entetes := ""
var _liens_filtre: Array = []
var _ids_affiches: Array = []
## Le tableau descend sous la rangée des pastilles de poste (choix de Léo du 21/11/2026).
var _dy := 0.0
func _club(player: Dictionary) -> String:
	for key in ["clubName", "club"]:
		var valeur: Variant = player.get(key)
		if valeur is String and not valeur.strip_edges().is_empty(): return valeur
		if valeur is Dictionary and str(valeur.get("name", "")) != "": return str(valeur.name)
	return ""

var _results_count := 0

func _observed(player: Dictionary) -> bool:
	return str(player.get("knowledge", {}).get("stage", "")) in ["observed", "deep"] or report_by_player.has(str(player.get("id", "")))

func _sort_column() -> String:
	return str(state.get("report_sort", "Date du rapport")) if tab == 3 else str(state.get("sort", "Poste"))

func _sort_descending() -> bool:
	return bool(state.get("report_descending", true)) if tab == 3 else bool(state.get("descending", false))

func _col(id: String) -> Dictionary:
	for col: Dictionary in columns:
		if col.id == id: return col
	return {}

## Source « Relève » du tableau (recruitment_releve.gd).
func _releve() -> bool:
	return tab != 3 and Releve.active(state)

func _approcher(player: Dictionary) -> void:
	if _releve():
		Releve.approcher(app, player)
		return
	load("res://ui/immersive08/transfert_kit.gd").approcher(app, str(player.get("id", "")))

# --- Divers -----------------------------------------------------------------------------------------------------

## Recherche ciblée du recruteur (petite fenêtre) : poste pré-choisi d'après un besoin.
func _recherche(role: String = "") -> void:
	load("res://ui/immersive08/recherche_ciblee.gd").ouvrir(app, self, role)

func _fins_de_contrat() -> void:
	var lecture: Dictionary = app.management_ui.roster
	lecture.immersive_tab = 2
	lecture.sort = "Échéance"
	lecture.descending = false
	app.roster_sort = "Échéance"
	app._navigate("Effectif")

func _reading_area(parent: Node, area: Rect2, target: Dictionary, id: String, caption: String) -> Button:
	if not app.navigation_controller.entity_available(target): return null
	var link := Button.new()
	link.name = id
	link.flat = true
	link.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color.TRANSPARENT, 8, 0))
	link.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .06), Color(Charte.IVOIRE, .5), 8, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, 8, 0)
	focus.set_border_width_all(2)
	link.add_theme_stylebox_override("focus", focus)
	Link.bind(link, app, target, caption)
	parent.add_child(link)
	D.place(link, area)
	return link

func _report_page(report: Dictionary) -> void:
	app.navigation_controller.open_entity({"kind":"report", "id":str(report.get("id", ""))})

func _compare() -> void:
	# Le comparateur est l'écran « Comparateur » (agent de l'Effectif).
	load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app, str(_selected.get("id", "")))

func _market_player(player_id: String) -> Dictionary:
	for person: Dictionary in app.model.get("market", []):
		if str(person.id) == player_id: return person
	return {}

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

static func _report_label(report: Dictionary) -> String:
	return Sort.report_label(report)

## Montant court pour une tuile : 43 680 € → « 43,7 k€ », 5 000 € → « 5 k€ », 1 200 000 € → « 1,2 M€ ».
static func _compact(valeur: int) -> String:
	var absolu := absf(float(valeur))
	if absolu >= 1000000.0: return ("%.1f" % (absolu / 1000000.0)).replace(".", ",").trim_suffix(",0") + " M€"
	if absolu >= 1000.0: return ("%.1f" % (absolu / 1000.0)).replace(".", ",").trim_suffix(",0") + " k€"
	return "%d €" % int(absolu)

static func _money(value: Variant) -> String:
	return G.euros(value) if value is int or value is float else "—"

static func _portrait(parent: Node, area: Rect2, player: Dictionary, player_id: String, full: bool = false) -> void:
	if str(player.get("id", "")).is_empty():
		D.photo(parent, "recruit-profile" if full else "player-%02d" % posmod(player_id.hash(), 16), area)
		return
	# Lignes de la liste : cases vides remplies par tranches (portrait_loader).
	var photo: Control = G.portrait(0, C.px(minf(area.size.x, area.size.y)), player) if full else G.portrait_lazy(0, C.px(minf(area.size.x, area.size.y)), player)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(photo)
	D.place(photo, area)

## Hauteur (unités) d'une ligne du tableau : 32, portée à 24 px affichés au moins sous la densité 0,75 (C.reach).
static func _h_ligne() -> float:
	return C.reach(float(ROW_HEIGHT))

## Hauteur (unités) d'une pastille d'action : 34, portée à 24 px affichés au moins sous la densité 0,75 (C.reach).
static func _h_pastille() -> float:
	return C.reach(34.0)

## Hauteur (unités) de la bande des en-têtes de tri : 32, portée à 24 px affichés au moins sous la densité 0,75.
static func _h_entete() -> float:
	return C.reach(HEADER_H)

## Zone cliquable déjà placée (pixels) portée à 24 px affichés au moins sous la densité 0,75 (C.reach), autour de son
## centre : liens des pastilles d'état (`Pieces.pastille`, « …Lien »), étoile de suivi. Rien ne change dès 1080p.
static func _cible(zone: Control) -> void:
	if zone == null or not C.dense(): return
	var h := float(C.px(C.reach(zone.size.y / C.density)))
	if h > zone.size.y:
		zone.position.y -= (h - zone.size.y) / 2.0
		zone.size.y = h
	var w := float(C.px(C.reach(zone.size.x / C.density)))
	if w > zone.size.x:
		zone.position.x -= (w - zone.size.x) / 2.0
		zone.size.x = w

## Agrandit le lien (« <id>Lien ») d'une pastille d'état posée par `Pieces.pastille` sous `parent`.
static func _cible_pastille(parent: Node, id: String) -> void:
	if parent == null: return
	_cible(parent.find_child(id + "Lien", true, false) as Control)

## Glyphe d'un (i) réduit sous la densité 0,75 : la zone cliquable (le contrôle) garde ses 24 px affichés, seul le cercle
## dessiné rétrécit (marge transparente autour, centré). `ratio` = part de la zone occupée par le dessin.
static func _glyphe_reduit(info: Control, ratio: float = .68) -> void:
	var image_rect := info as TextureRect
	if image_rect == null or image_rect.texture == null or not C.dense(): return
	var clef := "glyphe-reduit:%d:%d" % [image_rect.texture.get_instance_id(), int(ratio * 100.0)]
	if not C._textures.has(clef):
		var source := image_rect.texture.get_image()
		if source == null: return
		var cote := source.get_width()
		var petit := roundi(cote * ratio)
		source.resize(petit, petit, Image.INTERPOLATE_LANCZOS)
		var toile := Image.create(cote, cote, false, Image.FORMAT_RGBA8)
		toile.blit_rect(source, Rect2i(0, 0, petit, petit), Vector2i((cote - petit) / 2, (cote - petit) / 2))
		C._textures[clef] = ImageTexture.create_from_image(toile)
	image_rect.texture = C._textures[clef]

## Largeur (unités) d'une pastille d'action portant ce mot (avec ou sans icône).
static func _largeur_pastille(texte: String, icone: bool) -> float:
	var mot := C.font(600).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(18)).x / C.density if not texte.is_empty() else 0.0
	return mot + (26.0 if icone else 0.0) + (28.0 if not texte.is_empty() else 16.0)

## Pastille d'action (charte du 21/11 : icône + mot court + compteur, pas de lien à flèche) : pilule sans ombre, icône et
## mot à la couleur de la donnée, fond légèrement teinté ; actif = aplat crème avec coche. Le bouton porte `id` (noms lus
## par les tests) et son texte (lu par l'accessibilité). `y` = haut d'une pastille de 34 : sous la densité 0,75, elle
## grandit autour de son centre jusqu'à 24 px affichés. `droite` : `x` est son bord droit.
func _pastille(parent: Node, x: float, y: float, texte: String, icone: String, id: String, couleur: Color = Charte.IVOIRE_2, action: Callable = Callable(), actif: bool = false, droite: bool = false) -> Button:
	var h := _h_pastille()
	var avec_icone := actif or not icone.is_empty()
	var largeur := _largeur_pastille(texte, avec_icone)
	var encre: Color = Charte.PANNEAU if actif else couleur
	var neutre: bool = couleur == Charte.IVOIRE or couleur == Charte.IVOIRE_2
	var fond: Color = Charte.IVOIRE if actif else (Charte.PANNEAU_3 if neutre else Charte.PANNEAU_3.lerp(couleur, .16))
	var b := Button.new()
	b.name = id
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_override("font", C.font(700 if actif else 600))
	b.add_theme_font_size_override("font_size", C.font_px(18))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, encre)
	b.add_theme_color_override("font_disabled_color", Color(encre, .45))
	if avec_icone:
		b.icon = C.icon_texture("check" if actif else icone, encre)
		b.add_theme_constant_override("icon_max_width", C.px(18))
		b.add_theme_constant_override("h_separation", C.px(8))
		b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, .45))
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(999)
		s.anti_aliasing = true
		s.content_margin_left = C.px(12 if avec_icone else 14)
		s.content_margin_right = C.px(14)
		s.bg_color = fond
		if etat in ["hover", "pressed"]: s.bg_color = fond.lerp(Charte.IVOIRE, .12) if not actif else Charte.IVOIRE.darkened(.06)
		elif etat == "disabled": s.bg_color = Color(fond, .5)
		# Pastille neutre au repos : contour fin, comme les pastilles de poste (sinon elle se lit comme du texte).
		if neutre and not actif and etat != "focus":
			s.border_color = Charte.IVOIRE_3 if etat in ["hover", "pressed"] else Charte.FILET.lightened(.12)
			s.set_border_width_all(maxi(1, C.px(1)))
		elif etat == "focus":
			s.bg_color = Color.TRANSPARENT
			s.border_color = Charte.IVOIRE
			s.set_border_width_all(maxi(1, C.px(2)))
			s.set_expand_margin_all(2)
		b.add_theme_stylebox_override(etat, s)
	b.accessibility_name = texte + (" · actif" if actif else "")
	if action.is_valid(): b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, Rect2(x - largeur if droite else x, y + 17.0 - h / 2.0, largeur, h))
	return b

## Reconstruit la liste, les tuiles et le coût : défini dans recruitment_tableau.gd ; ce vide laisse les couches du dessous l'appeler.
func _refresh() -> void: pass
