extends RefCounted
## Habillage des menus déroulants « Plus » du match et de l'après-match : panneau anthracite satiné du match, lignes hautes
## avec une icône de couleur par action, choix courant à rond doré. Le menu reste un PopupMenu : mêmes lignes, mêmes
## identifiants, même clavier (flèches, Entrée, Échap).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")

## Tracés propres à ces menus (repère 24 × 24), en plus des icônes du jeu (icon-paths.json).
const TRACES := {"barres": "M5 20V11M12 20V4M19 20v-6M3 20.5h18", "camera": "M3 7h11v10H3zM14 11l6-3v8l-6-3"}
static var _textures: Dictionary = {}

static func _svg(cle: String, corps: String) -> Texture2D:
	if _textures.has(cle): return _textures[cle]
	var image := Image.new()
	if image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24">%s</svg>' % corps) != OK: return null
	_textures[cle] = ImageTexture.create_from_image(image)
	return _textures[cle]

static func _rond(choisi: bool, cote: int) -> Texture2D:
	var trait_rond := "#" + (Charte.OR if choisi else Charte.IVOIRE_3).to_html(false)
	var corps := '<circle cx="12" cy="12" r="8.5" fill="none" stroke="%s" stroke-width="2"/>' % trait_rond
	if choisi: corps += '<circle cx="12" cy="12" r="4.5" fill="%s"/>' % trait_rond
	var cle := "rond:%s:%d" % [choisi, cote]
	if _textures.has(cle): return _textures[cle]
	# Le menu dessine ce rond à la taille de son image : elle est rendue au bon format.
	var image := Image.new()
	if image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24">%s</svg>' % [cote, cote, corps]) != OK: return null
	_textures[cle] = ImageTexture.create_from_image(image)
	return _textures[cle]

static func _n(valeur: float, echelle: float) -> int: return maxi(1, roundi(valeur * echelle))

## Habille `menu`. `echelle` : 1 en 1920 × 1080.
static func habiller(menu: PopupMenu, echelle: float) -> void:
	menu.add_theme_stylebox_override("panel", MenuJoueur.style_ardoise(_n(10, echelle), false))
	var survol := StyleBoxFlat.new()
	survol.bg_color = MenuJoueur.PAL.choisi
	survol.set_corner_radius_all(Charte.RAYON_PETIT)
	survol.anti_aliasing = true
	menu.add_theme_stylebox_override("hover", survol)
	var filet := StyleBoxLine.new()
	filet.color = MenuJoueur.PAL.filet
	filet.thickness = 1
	for cle in ["separator", "labeled_separator_left", "labeled_separator_right"]: menu.add_theme_stylebox_override(cle, filet)
	menu.add_theme_font_override("font", Charte.texte_moyen())
	menu.add_theme_font_override("font_separator", Charte.TITRE_GRAS)
	menu.add_theme_font_size_override("font_size", maxi(13, _n(17, echelle)))
	menu.add_theme_font_size_override("font_separator_size", maxi(12, _n(15, echelle)))
	for cle in ["font_color", "font_hover_color", "font_accelerator_color"]: menu.add_theme_color_override(cle, Charte.IVOIRE)
	menu.add_theme_color_override("font_disabled_color", MenuJoueur.PAL.encre3)
	menu.add_theme_color_override("font_separator_color", Charte.OR)
	menu.add_theme_constant_override("v_separation", _n(16, echelle))
	menu.add_theme_constant_override("h_separation", _n(12, echelle))
	menu.add_theme_constant_override("item_start_padding", _n(12, echelle))
	menu.add_theme_constant_override("item_end_padding", _n(22, echelle))
	var cote := maxi(14, _n(22, echelle))
	for etat in ["", "_disabled"]:
		menu.add_theme_icon_override("radio_checked" + etat, _rond(true, cote))
		menu.add_theme_icon_override("radio_unchecked" + etat, _rond(false, cote))
	menu.transparent_bg = true

## Icône de la ligne `index` : clé du jeu (icon-paths.json) ou tracé de `TRACES`.
static func icone(menu: PopupMenu, index: int, cle: String, echelle: float, couleur: Color) -> void:
	var texture: Texture2D = C.icon_texture(cle, couleur) if not TRACES.has(cle) else _svg("%s:%s" % [cle, couleur.to_html()],
		'<path d="%s" fill="none" stroke="#%s" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>' % [TRACES[cle], couleur.to_html(false)])
	menu.set_item_icon(index, texture)
	menu.set_item_icon_max_width(index, maxi(14, _n(24, echelle)))
