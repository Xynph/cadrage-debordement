extends RefCounted
## Couleurs, pictogrammes, flèches et pastilles des styles du Plan de jeu : une couleur franche par style
## (maquette A du 07/12/2026), toujours avec le mot. Clés et libellés restent ceux du moteur.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")

const VERT_EAU := Color("7fd1b9")
## [couleur, pictogramme]
const ATTAQUES := {"equilibre": [VERT_EAU, "ball"], "conquete": [Color("ff8a3d"), "people"],
	"large": [Color("4ea8ff"), "large"], "occupation": [Color("b98cff"), "pied"]}
const DEFENSES := {"equilibre": [VERT_EAU, "shield"], "pression": [Color("ff5c6c"), "montee"],
	"prudente": [Color("3fd0e0"), "large"]}
## Pictogrammes absents d'icon-paths.json (même famille au trait, 24 × 24).
const TRACES := {
	"large": "M3 12h8M5 8h7M5 16h7M14 6l6 6-6 6",
	"pied": "M7 3v9c0 2-3 3-3 6 0 2 2 3 4 3h9c2 0 3-1 3-2s-1-2-3-2l-4-1-1-3V3z",
	"montee": "M4 20L20 4M20 4h-7M20 4v7",
}
static var _textures: Dictionary = {}

static func couleur(cle: String, id: String) -> Color:
	var table: Dictionary = ATTAQUES if cle == "attack" else DEFENSES
	return table.get(id, [Charte.IVOIRE_2])[0]

static func picto(cle: String, id: String) -> String:
	var table: Dictionary = ATTAQUES if cle == "attack" else DEFENSES
	return table.get(id, [Charte.IVOIRE_2, "ball" if cle == "attack" else "shield"])[1]

static func texture(id: String, teinte: Color) -> Texture2D:
	if not TRACES.has(id): return C.icon_texture(id, teinte)
	var cle := id + teinte.to_html()
	if not _textures.has(cle):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [TRACES[id], teinte.to_html(false)]
		var image := Image.new()
		image.load_svg_from_string(svg)
		_textures[cle] = ImageTexture.create_from_image(image)
	return _textures[cle]

static func _boite(fond: Color, bord: Color, epaisseur: int, marge: float) -> StyleBoxFlat:
	var style := C.box(fond, bord, Charte.RAYON_PILULE, 0)
	Charte.sans_ombre(style)
	style.set_border_width_all(epaisseur)
	style.content_margin_left = C.px(marge)
	style.content_margin_right = C.px(marge)
	return style

## Pilule cliquable : voile et contour de la couleur ; `pleine` (choix retenu) = aplat de la couleur, texte sombre.
static func pilule(texte: String, teinte: Color, icone: String, corps: int, hauteur: float, pleine: bool, action: Callable, id: String, marge: float = 22.0) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.text = texte.to_upper()
	bouton.set_meta("immersive_style_applied", true)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.custom_minimum_size.y = C.px(C.reach(hauteur))
	bouton.add_theme_font_override("font", C.BOLD)
	bouton.add_theme_font_size_override("font_size", C.font_px(corps))
	var encre := Charte.PANNEAU if pleine else teinte
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		bouton.add_theme_color_override(etat, encre)
	if not icone.is_empty():
		bouton.icon = texture(icone, encre)
		bouton.add_theme_constant_override("icon_max_width", C.px(corps + 3))
		bouton.add_theme_constant_override("h_separation", C.px(10))
	var fond := teinte if pleine else Color(teinte, .18)
	var bord := teinte if pleine else Color(teinte, .55)
	var normal := _boite(fond, bord, 2 if C.density > .75 else 1, marge)
	bouton.add_theme_stylebox_override("normal", normal)
	bouton.add_theme_stylebox_override("disabled", normal)
	var survol := _boite(teinte.lightened(.15) if pleine else Color(teinte, .32), teinte, 2, marge)
	for etat in ["hover", "pressed", "hover_pressed"]: bouton.add_theme_stylebox_override(etat, survol)
	bouton.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.IVOIRE, 2, marge))
	bouton.disabled = not action.is_valid()
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if action.is_valid() else Control.CURSOR_ARROW
	if action.is_valid(): bouton.pressed.connect(action)
	return bouton
