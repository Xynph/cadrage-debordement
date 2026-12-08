extends RefCounted
## Présentation des curseurs de l'onglet Consignes (maquette A « Curseurs colorés », choix de Léo du 07/12/2026) :
## classe de chaque cran (prudent, équilibré, risqué : habillage seulement, aucun effet sur le jeu), teintes, icônes
## des lignes et des familles, barres de dosage.

const PRUDENT := Color("33c3c8")
const EQUILIBRE := Color("c9c3b4")
const RISQUE := Color("f39a3b")
const ROUGE := Color("ec5a4f")
const VERT := Color("46c787")
const JAUNE := Color("f2cf4a")
const ENCRE := Color("0b1517")
const TEINTES := {"p": PRUDENT, "n": EQUILIBRE, "r": RISQUE}
const LEGENDE := [["p", "Prudent"], ["n", "Équilibré"], ["r", "Risqué"]]

## axe → cran → classe (identifiants du moteur) ; un cran inconnu est équilibré.
const CLASSES := {
	"planAttaque": {"equilibre": "n", "large": "r", "conquete": "p", "occupation": "p"},
	"piedJeu": {"moins": "r", "normal": "n", "plus": "p"},
	"rythme": {"lent": "p", "normal": "n", "rapide": "r"},
	"relance": {"degager": "p", "selon": "n", "relancer": "r"},
	"finDeMatch": {"montre": "p", "normal": "n", "tout": "r"},
	"systemeDefense": {"equilibre": "n", "pression": "r", "prudente": "p"},
	"rucks": {"prudente": "p", "normale": "n", "agressive": "r"},
	"discipline": {"stricte": "p", "normale": "n", "limite": "r"},
	"penalites": {"auto": "n", "points": "p", "touch": "r", "main": "r"},
	"touche": {"sure": "p", "normale": "n", "risquee": "r"},
	"maul": {"jamais": "p", "selon": "n", "souvent": "r"},
	"melee": {"vite": "p", "normale": "n", "pousser": "r"},
	"coupsEnvoi": {"longs": "p", "normaux": "n", "courts": "r"},
	"cible": {"aucune": "n", "aile": "r", "ouvreur": "r"},
}
const ICONES_AXES := {"planAttaque": "plan", "piedJeu": "pied", "rythme": "rythme", "relance": "relance", "finDeMatch": "horloge",
	"systemeDefense": "bouclier", "rucks": "melee", "discipline": "carton", "penalites": "sifflet", "touche": "touche",
	"maul": "porte", "melee": "melee", "coupsEnvoi": "envoi", "cible": "cible"}
const FAMILLES := {"attaque": ["ballon", JAUNE], "defense": ["bouclier", Color("4c9df2")], "conquete": ["touche", VERT], "adversaire": ["cible", Color("a585f5")]}
const ICONES := {
	"ballon": '<ellipse cx="12" cy="12" rx="9" ry="6" transform="rotate(-35 12 12)"/><path d="M8.5 15.5l7-7M10 12l2 2M12 10l2 2"/>',
	"bouclier": '<path d="M12 3l8 3v6c0 4-3 7-8 9-5-2-8-5-8-9V6z"/>',
	"touche": '<path d="M12 21V9M8 13l4-4 4 4"/><circle cx="12" cy="5" r="2.5"/><path d="M5 21h14"/>',
	"cible": '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4"/><circle cx="12" cy="12" r="1"/>',
	"plan": '<path d="M4 6l5-2 6 2 5-2v14l-5 2-6-2-5 2zM9 4v14M15 6v14"/>',
	"pied": '<path d="M7 3v9c0 2-3 3-3 6 0 2 2 3 4 3h9c2 0 3-1 3-2s-1-2-3-2l-5-1-1-13z"/>',
	"rythme": '<path d="M3 12h4l3-7 4 14 3-7h4"/>',
	"relance": '<path d="M4 17c4-8 10-10 16-10M16 3l4 4-4 4"/>',
	"horloge": '<circle cx="12" cy="13" r="8"/><path d="M12 9v4l3 2M10 2h4"/>',
	"melee": '<circle cx="7" cy="8" r="2.5"/><circle cx="17" cy="8" r="2.5"/><path d="M3 20l4-8 5 3 5-3 4 8"/>',
	"carton": '<rect x="7" y="3" width="10" height="16" rx="1.5" transform="rotate(10 12 11)"/>',
	"sifflet": '<path d="M3 11a5 5 0 109 3l8-3V7H8a5 5 0 00-5 4z"/><circle cx="8" cy="12" r="1.5"/>',
	"porte": '<path d="M4 18h16M6 18l3-7h6l3 7M12 11V5M9 7l3-2 3 2"/>',
	"envoi": '<path d="M5 19l14-14M13 5h6v6"/><ellipse cx="6" cy="18" rx="3" ry="2"/>',
	"drapeau": '<path d="M5 21V4M5 5h12l-3 4 3 4H5"/>',
	"pause": '<path d="M9 5v14M15 5v14"/>',
	"staff": '<circle cx="9" cy="8" r="3"/><path d="M3 20c0-4 3-6 6-6s6 2 6 6M16 5a3 3 0 010 6M18 14c2 1 3 3 3 6"/>',
}

static var _textures := {}

static func classe(axe: String, valeur: String) -> String:
	return str((CLASSES.get(axe, {}) as Dictionary).get(valeur, "n"))

static func icone(id: String, couleur: Color, trait_: float = 1.9) -> Texture2D:
	var cle := "%s:%s:%s" % [id, couleur.to_html(), trait_]
	if _textures.has(cle): return _textures[cle]
	if not ICONES.has(id): return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [couleur.to_html(false), trait_, ICONES[id]]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	var texture := ImageTexture.create_from_image(image)
	_textures[cle] = texture
	return texture

static func image(id: String, cote: float, couleur: Color, trait_: float = 1.9) -> TextureRect:
	var vue := TextureRect.new()
	vue.texture = icone(id, couleur, trait_)
	vue.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vue.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vue.custom_minimum_size = Vector2(cote, cote)
	vue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vue.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return vue

static func aplat(fond: Color, rayon: float, marge_x: float = 0, marge_y: float = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(roundi(rayon))
	style.content_margin_left = marge_x
	style.content_margin_right = marge_x
	style.content_margin_top = marge_y
	style.content_margin_bottom = marge_y
	style.anti_aliasing = true
	return style

## Barre en parts proportionnelles (`parts` : [clé, poids, couleur]) sur un rail arrondi ; les parts nulles sont omises.
## Meta « parts » : clé → poids.
static func barre(parts: Array, hauteur: float, largeur: float = 0.0) -> PanelContainer:
	var rail := PanelContainer.new()
	rail.add_theme_stylebox_override("panel", aplat(Color(1, 1, 1, .08), hauteur / 2.0))
	rail.custom_minimum_size = Vector2(largeur, hauteur)
	rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 0)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_child(rangee)
	var poids := {}
	var utiles := parts.filter(func(x: Array) -> bool: return float(x[1]) > 0.0)
	for n in utiles.size():
		var part: Array = utiles[n]
		poids[part[0]] = part[1]
		var bloc := Panel.new()
		bloc.name = "Part_" + str(part[0])
		bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bloc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bloc.size_flags_stretch_ratio = float(part[1])
		var style := aplat(part[2], 0)
		var r := roundi(hauteur / 2.0)
		if n == 0:
			style.corner_radius_top_left = r
			style.corner_radius_bottom_left = r
		if n == utiles.size() - 1:
			style.corner_radius_top_right = r
			style.corner_radius_bottom_right = r
		bloc.add_theme_stylebox_override("panel", style)
		rangee.add_child(bloc)
	rail.set_meta("parts", poids)
	return rail

## Barre de dosage des classes choisies (`compte` : p, n, r).
static func dosage(compte: Dictionary, hauteur: float, largeur: float = 0.0) -> PanelContainer:
	return barre(LEGENDE.map(func(x: Array) -> Array: return [x[0], int(compte.get(x[0], 0)), TEINTES[x[0]]]), hauteur, largeur)
