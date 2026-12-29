extends RefCounted
## Grammaire visuelle des compositions approuvées ; aucune donnée de carrière.

const BanqueImages = preload("res://ui/banque_images.gd")
const Base = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
## Alias historiques des écrans, rabattus sur les jetons de la charte (ui/charte.gd, une seule direction artistique) :
## noir chaud et ivoire partout. L'or n'est plus un accent : GOLD (accent, titres, focus) devient l'ivoire ;
## le vrai or (Continuer, héritage) est OR / OR_VIF. Les couleurs à sens suivent v / d / n.
const BG = Charte.FOND
const PANEL = Charte.PANNEAU
const RAISED = Charte.PANNEAU_2
const SELECTED = Charte.PANNEAU_3
const LINE = Charte.FILET
const IVORY = Charte.IVOIRE
const MUTED = Charte.IVOIRE_2
const FAINT = Charte.IVOIRE_3
const MINT = Charte.V
const GOLD = Charte.IVOIRE
const OR = Charte.OR
const OR_VIF = Charte.OR_VIF
const AMBER = Charte.N
const ALERT = Charte.D
const BLUE = Charte.IVOIRE_2
const DISPLAY = preload("res://fonts/tabulaire/BarlowCondensed-SemiBold.tres")
const MEDIUM = preload("res://fonts/tabulaire/BarlowCondensed-Medium.tres")
const BOLD = preload("res://fonts/tabulaire/BarlowCondensed-Bold.tres")
const EXTRA_BOLD = preload("res://fonts/tabulaire/BarlowCondensed-ExtraBold.tres")
const BODY = preload("res://fonts/DMSans.ttf")
static var density := 1.0
## Plancher des corps de texte, en pixels de la coque (12 partout ; le Bureau le relève pendant sa construction pour
## garder 12 px réels une fois la zone de contenu mise à l'échelle).
static var plancher := 12
static var _textures: Dictionary = {}

class ArtTexture extends TextureRect:
	var source: Texture2D
	var vertical_focus := 0.0
	func _ready() -> void:
		resized.connect(_fit)
		_fit()
	func _fit() -> void:
		if source == null or size.x < 1 or size.y < 1 or stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_COVERED: return
		var source_size := source.get_size()
		var ratio := size.x / size.y
		var crop := source_size
		if source_size.x / source_size.y < ratio: crop.y = source_size.x / ratio
		else: crop.x = source_size.y * ratio
		var atlas := AtlasTexture.new()
		atlas.atlas = source
		atlas.region = Rect2(Vector2((source_size.x-crop.x)/2.0, (source_size.y-crop.y)*vertical_focus), crop)
		texture = atlas

static func configure(height: float, width: float = 2560.0) -> void:
	density = clampf(minf(height / 1440.0, width / 2560.0), .5, 1.0)

static func px(value: float) -> int:
	return roundi(value * density)

## Taille de police avec le plancher commun de 12 px (même règle que label et D.text).
static func font_px(value: float) -> int:
	return maxi(plancher, px(value))

## Cible minimale d'une commande, en pixels de fenêtre : 25 px, soit ≈ 24 px affichés une fois le gabarit
## ajusté au pied de page (shell._fit_layout, facteur ≥ 0,977 dès 1280 × 720).
const TARGET_MIN := 25.0

## Hauteur (unités du gabarit 2560 × 1440) d'une commande dense. Les gabarits dessinés pour 1920 et plus restent
## intacts ; sous la densité 0,75 (fenêtres plus petites que 1920 × 1080), la hauteur monte jusqu'à TARGET_MIN.
static func reach(height: float) -> float:
	if density >= .75: return height
	return maxf(height, ceilf(TARGET_MIN / density))

## Rectangle de commande agrandi verticalement autour de son centre (voir reach).
static func reach_rect(rectangle: Rect2) -> Rect2:
	var height := reach(rectangle.size.y)
	return Rect2(rectangle.position.x, rectangle.position.y - (height - rectangle.size.y) / 2.0, rectangle.size.x, height)

## Petites fenêtres (densité < 0,75) : les gabarits riches réorganisent leurs commandes les plus serrées.
static func dense() -> bool:
	return density < .75

## Zone cliquable déjà placée (pixels) portée à la cible minimale (reach) autour de son centre, en petite fenêtre
## seulement (densité < 0,75) : le dessin voisin ne bouge pas, seule la zone de clic grandit. Sans effet à 1920/2560.
## Opt-in (accord de Léo via le directeur, 30/11) : appelée seulement par les écrans du chantier transferts / recrutement
## (cibles_suivies), jamais par les briques partagées. Le dessin et le texte restent à leur place : les styles du bouton
## reçoivent des marges de contenu égales à l'agrandissement et une marge d'extension négative (fond, soulignement).
static func cible(zone: Control) -> void:
	if zone == null or not dense(): return
	var dy := 0.0
	var dx := 0.0
	var h := float(px(reach(zone.size.y / density)))
	if h > zone.size.y:
		dy = (h - zone.size.y) / 2.0
		zone.position.y -= dy
		zone.size.y = h
	var w := float(px(reach(zone.size.x / density)))
	if w > zone.size.x:
		dx = (w - zone.size.x) / 2.0
		zone.position.x -= dx
		zone.size.x = w
	if (dx > 0.0 or dy > 0.0) and zone is Button: _garder_dessin(zone as Button, dx, dy)

static func _garder_dessin(bouton: Button, dx: float, dy: float) -> void:
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled", "normal_mirrored", "hover_mirrored", "pressed_mirrored", "hover_pressed_mirrored", "disabled_mirrored"]:
		if not bouton.has_theme_stylebox(etat): continue
		var style := bouton.get_theme_stylebox(etat).duplicate() as StyleBox
		style.content_margin_left = style.get_margin(SIDE_LEFT) + dx
		style.content_margin_right = style.get_margin(SIDE_RIGHT) + dx
		style.content_margin_top = style.get_margin(SIDE_TOP) + dy
		style.content_margin_bottom = style.get_margin(SIDE_BOTTOM) + dy
		if style is StyleBoxFlat or style is StyleBoxTexture:
			style.set("expand_margin_left", float(style.get("expand_margin_left")) - dx)
			style.set("expand_margin_right", float(style.get("expand_margin_right")) - dx)
			style.set("expand_margin_top", float(style.get("expand_margin_top")) - dy)
			style.set("expand_margin_bottom", float(style.get("expand_margin_bottom")) - dy)
		bouton.add_theme_stylebox_override(etat, style)

## Écrans du chantier transferts / recrutement (petite fenêtre) : toute commande posée à la main (hors conteneur) sous
## `racine`, maintenant ou ajoutée plus tard (rafraîchissement, tri), reçoit la cible minimale (cible) après son placement.
static func cibles_suivies(racine: Control) -> void:
	if racine == null or not dense() or racine.has_meta("cibles_suivies"): return
	racine.set_meta("cibles_suivies", true)
	if not racine.is_inside_tree():
		racine.tree_entered.connect(func(): racine.remove_meta("cibles_suivies"); cibles_suivies(racine), CONNECT_ONE_SHOT)
		return
	var arbre := racine.get_tree()
	_cibles_sous.call_deferred(racine.get_instance_id())
	var accroche := func(ajout: Node):
		if ajout is BaseButton and is_instance_valid(racine) and racine.is_ancestor_of(ajout): _cible_id.call_deferred(ajout.get_instance_id())
	arbre.node_added.connect(accroche)
	racine.tree_exiting.connect(func():
		racine.remove_meta("cibles_suivies")
		if arbre.node_added.is_connected(accroche): arbre.node_added.disconnect(accroche), CONNECT_ONE_SHOT)

static func _cibles_sous(id: int) -> void:
	var racine := instance_from_id(id) as Control
	if racine == null: return
	for n: Node in racine.find_children("*", "BaseButton", true, false): _cible_id(n.get_instance_id())

static func _cible_id(id: int) -> void:
	var bouton := instance_from_id(id) as BaseButton
	if bouton == null or not bouton.is_inside_tree() or bouton.mouse_filter == Control.MOUSE_FILTER_IGNORE: return
	if bouton.get_parent() is Container or bouton.has_meta("cible_posee"): return
	if bouton.size.x <= 0.0 or bouton.size.y <= 0.0: return
	bouton.set_meta("cible_posee", true)
	cible(bouton)

## Toutes les commandes d'une vue métier (thème Legacy) gardent la cible minimale en petite fenêtre.
static func reach_controls(root: Node) -> void:
	if not dense(): return
	for node: Node in root.find_children("*", "BaseButton", true, false):
		var control := node as Control
		control.custom_minimum_size = control.custom_minimum_size.max(Vector2(TARGET_MIN, TARGET_MIN))

## Panneau de la charte : arrondi (18 par défaut), sans bordure. Un `border` explicite garde un contour fin
## (champ, bouton secondaire). Rayons : 18 panneau, 12 carte, 6 case/pastille/ligne choisie, RAYON_PILULE bouton/champ.
static func box(color: Color = PANEL, border: Color = Color.TRANSPARENT, radius: int = Charte.RAYON_PANNEAU, padding: int = 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0 else 0)
	# Coins concentriques : seuls les coins se resserrent ; l'ombre reste celle du rayon de la charte (carte = ombrée).
	var coins := Charte.concentrique(radius)
	style.set_corner_radius_all(coins if coins >= Charte.RAYON_PILULE else maxi(3, px(coins)))
	style.anti_aliasing = true
	style.content_margin_left = px(padding)
	style.content_margin_right = px(padding)
	style.content_margin_top = px(padding)
	style.content_margin_bottom = px(padding)
	# Carte aux coins concentriques : classée « carte » malgré son petit rayon (elle garde l'ombre des tuiles, voir `godot-coque-commune`).
	if coins != radius: style.set_meta(Charte.CARTE_CONCENTRIQUE, true)
	return Charte.ombrer(style, radius)

static func font(weight: int = 600) -> Font:
	if weight >= 800: return EXTRA_BOLD
	if weight >= 700: return BOLD
	if weight >= 600: return DISPLAY
	return MEDIUM

## Texte fait seulement de chiffres et de signes de nombre (« 30 », « 2029 », « 100 % », « 1:23 », « 16 700 € ») : DM Sans n'a pas de
## chiffres de largeur fixe, Barlow Condensed oui. Les cellules de tableau le prennent en Barlow (`chiffres_fixes`) pour que la
## colonne ne bouge plus quand une valeur change.
static var _nombre := RegEx.create_from_string("^[0-9\\s\\x{00A0}\\x{202F}\\x{2009}.,:%€£$+\\-–−/×]*[0-9][0-9\\s\\x{00A0}\\x{202F}\\x{2009}.,:%€£$+\\-–−/×]*$")
static func est_nombre(texte: String) -> bool:
	return _nombre.search(texte) != null

static func label(text: Variant, font_size: int = 22, color: Color = IVORY, display: bool = true, weight: int = 600) -> Label:
	var control := Label.new()
	control.text = Base.n(text) if text is float or text is int else Base.Accord.texte(str(text))
	control.add_theme_font_override("font", font(weight) if display else BODY)
	control.add_theme_font_size_override("font_size", maxi(plancher, px(font_size)))
	control.add_theme_color_override("font_color", color)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.set_meta("immersive_style_applied",true)
	return control

static func wrap(text: Variant, font_size: int = 20, color: Color = MUTED, display: bool = false, weight: int = 600) -> Label:
	var control := label(text, font_size, color, display, weight)
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return control

static func h(gap: int = 16) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", px(gap))
	return row

static func v(gap: int = 12) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", px(gap))
	return column

static func fill(control: Control, vertical: bool = false, ratio: float = 1.0) -> Control:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical: control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	control.size_flags_stretch_ratio = ratio
	return control

## Style de bouton « LIEN » commun à tous les écrans (charte §7, décision de Léo du 19/11/2026) : texte ivoire (+ flèche ou
## symbole si le bouton en porte une), sans cadre ni fond, rayon 0 ; souligné au survol et au focus. À appliquer à toute
## action secondaire (Favori, Archiver, « Ouvrir … → », Annuler, pièces liées). L'action principale de l'écran, elle,
## prend `style_bouton_ivoire_plein` (un seul par écran). Avec `souligne_au_repos`, le lien actif se reconnaît d'emblée
## (nom de joueur, de club) ; un nom sans destination reste du texte gris non souligné (jamais de faux lien).
## `groupe` : un seul recalcul du thème pour tous les réglages ; faux quand l'appelant regroupe déjà les siens.
static func style_bouton_lien(bouton: BaseButton, taille: int = 19, souligne_au_repos: bool = false, groupe: bool = true) -> void:
	if groupe: bouton.begin_bulk_theme_override()
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0)
		style.set_corner_radius_all(0)
		style.content_margin_left = px(6)
		style.content_margin_right = px(6)
		style.content_margin_top = px(4)
		style.content_margin_bottom = px(4)
		var souligne: bool = look in ["hover", "pressed", "focus"] or (souligne_au_repos and look == "normal")
		style.border_color = Charte.IVOIRE if look != "disabled" else Color(0, 0, 0, 0)
		style.border_width_bottom = maxi(1, px(2 if look in ["hover", "pressed", "focus"] else 1)) if souligne else 0
		bouton.add_theme_stylebox_override(look, style)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bouton.add_theme_color_override(key, Charte.IVOIRE)
	bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	bouton.add_theme_font_override("font", BOLD)
	bouton.add_theme_font_size_override("font_size", maxi(plancher, px(taille)))
	if groupe: bouton.end_bulk_theme_override()
	bouton.custom_minimum_size.y = 0
	if bouton is Button:
		(bouton as Button).alignment = HORIZONTAL_ALIGNMENT_LEFT
		(bouton as Button).icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## Bouton d'action PRINCIPALE de l'écran : pilule dorée, texte sombre (charte finale). Un seul aplat doré par écran :
## sur une page où Continuer est visible, préférer un bouton secondaire (contour) pour ne pas lui voler la vedette.
static func style_bouton_ivoire_plein(bouton: BaseButton, taille: int = 21) -> void:
	bouton.begin_bulk_theme_override()
	for look in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.OR if look != "hover" else Charte.OR_VIF
		style.set_corner_radius_all(Charte.RAYON_PILULE)
		style.anti_aliasing = true
		style.content_margin_left = px(16)
		style.content_margin_right = px(16)
		style.content_margin_top = px(6)
		style.content_margin_bottom = px(6)
		bouton.add_theme_stylebox_override(look, style)
	var off := StyleBoxFlat.new()
	off.bg_color = PANEL
	off.border_color = LINE
	off.set_border_width_all(1)
	off.set_corner_radius_all(Charte.RAYON_PILULE)
	off.content_margin_left = px(16)
	off.content_margin_right = px(16)
	bouton.add_theme_stylebox_override("disabled", off)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bouton.add_theme_color_override(key, Charte.PANNEAU)
	bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	bouton.add_theme_font_override("font", BOLD)
	bouton.add_theme_font_size_override("font_size", maxi(plancher, px(taille)))
	bouton.end_bulk_theme_override()
	if bouton is Button:
		(bouton as Button).icon = null

## Action d'une page qui garde Continuer visible (coque) : pilule à contour `FILET`, texte crème, sans aplat doré
## (Continuer porte l'unique aplat doré de l'écran). Même geste que `style_bouton_ivoire_plein`, autre rendu.
static func style_bouton_contour(bouton: BaseButton, taille: int = 21) -> void:
	bouton.begin_bulk_theme_override()
	var looks := {"normal": [Color.TRANSPARENT, LINE], "hover": [RAISED, FAINT], "pressed": [Charte.SELECTION, IVORY], "disabled": [Color.TRANSPARENT, LINE]}
	for look: String in looks:
		var style := box(looks[look][0], looks[look][1], Charte.RAYON_PILULE, 18)
		style.content_margin_top = px(6)
		style.content_margin_bottom = px(6)
		bouton.add_theme_stylebox_override(look, style)
	var focus := box(Color.TRANSPARENT, Charte.OR, Charte.RAYON_PILULE, 18)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bouton.add_theme_color_override(key, Charte.IVOIRE)
	bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	bouton.add_theme_font_override("font", BOLD)
	bouton.add_theme_font_size_override("font_size", maxi(plancher, px(taille)))
	bouton.end_bulk_theme_override()
	if bouton is Button:
		(bouton as Button).icon = null

static func margin(padding: int = 18) -> MarginContainer:
	var control := MarginContainer.new()
	for edge in ["left", "top", "right", "bottom"]: control.add_theme_constant_override("margin_" + edge, px(padding))
	return control

static func rule() -> HSeparator:
	var control := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color(LINE, .65)
	style.thickness = 1
	control.add_theme_stylebox_override("separator", style)
	return control

static func card(title: String = "", minimum: Vector2 = Vector2.ZERO) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.set_meta("immersive_style_applied",true)
	frame.custom_minimum_size = minimum * density
	frame.add_theme_stylebox_override("panel", box())
	var content := v(8)
	frame.add_child(content)
	frame.set_meta("content", content)
	if not title.is_empty():
		var heading := label(title.to_upper(), 26, IVORY, true, 700)
		heading.name = "CardTitle"
		content.add_child(heading)
		content.add_child(rule())
	return frame

static func content(frame: Control) -> VBoxContainer:
	return frame.get_meta("content")

static func readable_primary_fill(color: Color) -> Color:
	var limit := (IVORY.srgb_to_linear().get_luminance() + .05) / 4.6 - .05
	while color.srgb_to_linear().get_luminance() > limit:
		color = color.darkened(.05)
	return color

static func button(text: String, callback: Callable, primary: bool = false, accent: Color = Color("176e49")) -> Button:
	var control := Button.new()
	control.set_meta("immersive_style_applied",true)
	control.text = text
	control.custom_minimum_size.y = px(46)
	control.add_theme_font_override("font", BOLD)
	control.add_theme_font_size_override("font_size", maxi(14, px(25)))
	# Charte finale : pilules. Principal = aplat doré texte sombre ; secondaire = contour trait, texte crème.
	var pill := Charte.RAYON_PILULE
	if primary:
		control.add_theme_stylebox_override("normal", box(Charte.OR, Color.TRANSPARENT, pill, 18))
		control.add_theme_stylebox_override("hover", box(Charte.OR_VIF, Color.TRANSPARENT, pill, 18))
		control.add_theme_stylebox_override("pressed", box(Charte.OR.darkened(.15), Color.TRANSPARENT, pill, 18))
	else:
		control.add_theme_stylebox_override("normal", box(Color.TRANSPARENT, LINE, pill, 18))
		control.add_theme_stylebox_override("hover", box(RAISED, FAINT, pill, 18))
		control.add_theme_stylebox_override("pressed", box(Charte.SELECTION, IVORY, pill, 18))
	control.add_theme_stylebox_override("disabled", box(Color.TRANSPARENT, LINE, pill, 18))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBoxFlat = control.get_theme_stylebox(state)
		style.content_margin_top = px(6)
		style.content_margin_bottom = px(6)
	var focus := box(Color.TRANSPARENT, OR, pill, 18)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	control.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: control.add_theme_color_override(state, Charte.PANNEAU if primary else IVORY)
	control.add_theme_color_override("font_disabled_color", FAINT)
	control.pressed.connect(callback)
	return control

static func icon_texture(id: String, color: Color = IVORY) -> Texture2D:
	var key := "icon:" + id + ":" + color.to_html()
	if _textures.has(key): return _textures[key]
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ui/immersive08/icon-paths.json"))
	if not paths.has(id): return null
	var ink := "#" + color.to_html(false)
	var paint := 'fill="%s" fill-rule="evenodd"' % ink if id.ends_with("-solid") else 'fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"' % ink
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24"><path d="%s" %s/></svg>' % [paths[id], paint]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	var value := ImageTexture.create_from_image(image)
	_textures[key] = value
	return value

static func icon(id: String, width: int = 25, color: Color = GOLD) -> TextureRect:
	var image := TextureRect.new()
	image.texture = icon_texture(id, color)
	image.custom_minimum_size = Vector2(px(width), px(width))
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

static func fixture_location_icon(kind: String, solid: bool = false) -> String:
	var id: String = {"home": "home", "away": "bus", "neutral": "flag"}.get(kind, "")
	if id.is_empty(): return "calendar"
	return id + "-solid" if solid else id

static func chip(text: String, color: Color = MINT) -> PanelContainer:
	var frame := PanelContainer.new()
	# Pastille de la charte : voile de la couleur (14-16 %), texte de la couleur, coins à 6 px (distincte d'un bouton).
	var style := box(Color(color, .15), Color.TRANSPARENT, Charte.RAYON_PETIT, 8)
	style.content_margin_left = px(12)
	style.content_margin_right = px(12)
	style.content_margin_top = px(2)
	style.content_margin_bottom = px(2)
	frame.add_theme_stylebox_override("panel", style)
	var caption := label(text, 19, color, true, 700)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frame.add_child(caption)
	return frame

## Pastille dorée « DERBY » (Bureau, Préparation, Composition) : fond ambre sombre, liseré et texte or.
static func derby_chip() -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = "DerbyTag"
	frame.add_theme_stylebox_override("panel", box(Charte.VOILE_DORE, Color.TRANSPARENT, Charte.RAYON_PETIT, 8))
	var caption := label("DERBY", 19, OR, true, 700)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frame.add_child(caption)
	frame.tooltip_text = "Derby : une rivalité ancienne, plus de tension sur le terrain et dans les tribunes."
	return frame

static func gauge(value: float, color: Color = MINT, height: int = 7) -> ProgressBar:
	var control := ProgressBar.new()
	control.value = clampf(value, 0, 100)
	control.show_percentage = false
	control.custom_minimum_size.y = maxi(4, px(height))
	control.add_theme_stylebox_override("background", box(SELECTED, Color.TRANSPARENT, Charte.RAYON_PILULE, 0))
	control.add_theme_stylebox_override("fill", box(color, Color.TRANSPARENT, Charte.RAYON_PILULE, 0))
	return control

static func texture(id: String) -> Texture2D:
	if _textures.has(id): return _textures[id]
	if not id.is_valid_filename() or id.contains("."): return null
	var path := "res://art/immersive08/" + id + ".png"
	var value: Texture2D = null
	if FileAccess.file_exists(path) or ResourceLoader.exists(path): value = load(path)
	elif BanqueImages.existe(id): value = BanqueImages.texture(id)
	else: return null
	if value != null: _textures[id] = value
	return value

static func photo(id: String, minimum: Vector2 = Vector2.ZERO, cover: bool = true, vertical_focus: float = 0.0) -> TextureRect:
	var control := ArtTexture.new()
	control.source = texture(id)
	control.vertical_focus = clampf(vertical_focus, 0.0, 1.0)
	control.texture = control.source
	control.name = "Art_" + id.replace("-", "_")
	control.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	control.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	control.custom_minimum_size = minimum * density
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.tooltip_text = "Vue du club"
	control.set_meta("immersive_art", id)
	return control

static func veil(parent: Control, horizontal: bool = true) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(BG, 1.0))
	gradient.set_color(1, Color(BG, 0.0))
	gradient.add_point(.48, Color(BG, .97))
	gradient.add_point(.73, Color(BG, .4))
	var image := GradientTexture2D.new()
	image.gradient = gradient
	image.fill_from = Vector2.ZERO
	image.fill_to = Vector2.RIGHT if horizontal else Vector2.DOWN
	var overlay := TextureRect.new()
	overlay.texture = image
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(overlay)
	return overlay
