extends RefCounted
## Maillot d'un club créé (07/12/2026, lot 6 de « Créer mon club ») : maillot de face et de dos, short et chaussettes,
## fidèles à `maillot`, `short_` et `bas_` de la maquette validée (captures/personnalisation-20261207/assets/perso.js), à
## partir d'un jeu du contrat « club créé » : { motif, c1, c2, c3, col, manches, short, chaussettes, blason }.
## SVG rendu en image (ThorVG) puis gardé en cache. Comme ui/blason.gd : ni texte, ni filtre ; le nom et le numéro du dos
## sont des tracés pris dans la police du jeu, et le blason du club est rendu à part puis posé sur le maillot.
## Le module porte aussi le choix de la tenue en match (le club qui reçoit garde ses couleurs, le visiteur change quand
## elles se confondent) et la pastille à motif du terrain 2D. Seul un club qui porte la clé `maillots` passe par ici.

const Blason = preload("res://ui/blason.gd")

## [clé, libellé] (mêmes clés que la maquette et que le moteur, native/engine/club-cree.cjs).
const MOTIFS := [["uni", "Uni"], ["cerceaux", "Cerceaux"], ["larges", "2 bandes"], ["poitrine", "Bande"], ["rayures", "Rayures"],
	["fines", "Fines"], ["demi", "Demi"], ["quartiers", "Quartiers"], ["echarpe", "Écharpe"], ["chevron", "Chevron"],
	["empiecement", "Épaules"], ["cotes", "Côtés"], ["degrade", "Dégradé"], ["damier", "Damier"]]
const COLS := [["polo", "Polo"], ["rond", "Rond"], ["v", "En V"]]
const MANCHES := [["corps", "Comme le corps"], ["c2", "Motif"], ["c3", "Col"]]
const SHORTS := [["c1", "Corps"], ["c2", "Motif"], ["c3", "Col"], ["blanc", "Blanc"], ["noir", "Noir"]]
const CHAUSSETTES := [["unies", "Unies"], ["cerclees", "Cerclées"], ["revers", "Revers"], ["bicolores", "Bicolores"]]
const POSITIONS := [["coeur", "Cœur"], ["centre", "Centre"]]
const JEUX := [["domicile", "Domicile"], ["exterieur", "Extérieur"], ["alternatif", "Alternatif"]]
const BLANC := "#f4f1e8"
const NOIR := "#111315"
const DEFAUT := {"motif": "cerceaux", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "col": "polo", "manches": "corps",
	"short": "c3", "chaussettes": "cerclees", "blason": "coeur"}
const NOM_DOS_MAX := 16
const NUMERO_MAX := 23

## Repères de la maquette : [x, y, largeur, hauteur] des viewBox.
const VUE_MAILLOT := Rect2(-4, -4, 308, 324)
const VUE_SHORT := Rect2(-3, -3, 206, 124)
const VUE_BAS := Rect2(0, 0, 190, 150)
const CORPS := "M104 22C120 34 180 34 196 22L246 40C262 46 270 56 276 72L298 140L250 158L236 120L236 304C200 314 100 314 64 304L64 120L50 158L2 140L24 72C30 56 38 46 54 40Z"
const MANCHE_G := "M54 40C38 46 30 56 24 72L2 140L50 158L64 120L68 66Z"
const POIGNET_G := "M2 140L50 158L53.5 148L5.5 130Z"
const CHAUSSETTE := "M8 2H52V104C52 114 60 120 74 122C88 124 88 144 74 146H8Z"
## Part du maillot couverte par le motif (deuxième couleur) : au-delà de DOMINANTE, elle compte comme couleur du maillot.
const COUVERTURE := {"uni": 0.0, "cerceaux": .5, "larges": .32, "poitrine": .2, "rayures": .5, "fines": .2, "demi": .5,
	"quartiers": .5, "echarpe": .2, "chevron": .18, "empiecement": .26, "cotes": .34, "degrade": .42, "damier": .5}
const DOMINANTE := .4
## Écart en dessous duquel deux couleurs se confondent sur le terrain (même seuil que le terrain 2D d'avant).
const CONFUSION := .28
const CACHE_MAX := 192

static var _textures: Dictionary = {}

# ================================================================ données

## Un club porte des maillots dessinés (club créé).
static func porte(club: Variant) -> bool:
	return not jeux_de(club).is_empty()

## Les maillots d'un club (fiche, ou sa `presentation`) ; vide pour tout club existant.
static func jeux_de(club: Variant) -> Dictionary:
	if not club is Dictionary: return {}
	var c: Dictionary = club
	if c.get("presentation") is Dictionary: c = c.presentation
	var m: Variant = c.get("maillots")
	return m if m is Dictionary and m.get("domicile") is Dictionary else {}

static func normaliser(k: Variant) -> Dictionary:
	var d: Dictionary = k if k is Dictionary else {}
	return {
		"motif": Blason._valeur(MOTIFS, d.get("motif"), DEFAUT.motif),
		"c1": Blason._couleur(d.get("c1"), DEFAUT.c1), "c2": Blason._couleur(d.get("c2"), DEFAUT.c2), "c3": Blason._couleur(d.get("c3"), DEFAUT.c3),
		"col": Blason._valeur(COLS, d.get("col"), DEFAUT.col),
		"manches": Blason._valeur(MANCHES, d.get("manches"), DEFAUT.manches),
		"short": Blason._valeur(SHORTS, d.get("short"), DEFAUT.short),
		"chaussettes": Blason._valeur(CHAUSSETTES, d.get("chaussettes"), DEFAUT.chaussettes),
		"blason": Blason._valeur(POSITIONS, d.get("blason"), DEFAUT.blason),
	}

## Les trois jeux, le nom et le numéro au dos, dans la forme exacte du contrat « club créé ».
static func normaliser_jeux(m: Variant) -> Dictionary:
	var d: Dictionary = m if m is Dictionary else {}
	var sortie := {}
	for j: String in Blason.cles(JEUX): sortie[j] = normaliser(d.get(j))
	sortie["nomDos"] = nom_dos(str(d.get("nomDos", ""))).strip_edges()
	sortie["numero"] = clampi(Blason._entier(d.get("numero", 10)), 1, NUMERO_MAX)
	return sortie

## Nom au dos tel que le moteur l'accepte : lettres, chiffres, espace simple, apostrophe, trait d'union et point ;
## commence par une lettre ou un chiffre. L'espace en cours de frappe est gardé à la fin.
static func nom_dos(texte: String) -> String:
	var regle := RegEx.create_from_string("[^\\p{L}\\p{N}'’. -]")
	var s := regle.sub(texte, "", true)
	while s.contains("  "): s = s.replace("  ", " ")
	var debut := RegEx.create_from_string("^[^\\p{L}\\p{N}]+")
	return debut.sub(s, "").left(NOM_DOS_MAX)

## Teinte du short d'un jeu.
static func couleur_short(k: Dictionary) -> String:
	match str(k.short):
		"blanc": return BLANC
		"noir": return NOIR
	return str(k.get(k.short, k.c1))

static func libelle(liste: Array, cle: String) -> String:
	for x: Array in liste:
		if x[0] == cle: return str(x[1])
	return cle

# ================================================================ dessin

static func _n(v: float) -> String:
	return Blason._n(v)

static func _ouvrir(vue: Rect2, largeur: float) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s %s %s %s">' % [maxi(1, roundi(largeur)),
		maxi(1, roundi(largeur * vue.size.y / vue.size.x)), _n(vue.position.x), _n(vue.position.y), _n(vue.size.x), _n(vue.size.y)]

static func _motif(cle: String, c: String) -> String:
	var s := ""
	match cle:
		"cerceaux":
			for i in 7: s += '<rect y="%d" width="300" height="22" fill="%s"/>' % [46 + i * 44, c]
		"larges": s = '<rect y="104" width="300" height="46" fill="%s"/><rect y="196" width="300" height="46" fill="%s"/>' % [c, c]
		"poitrine": s = '<rect y="100" width="300" height="56" fill="%s"/>' % c
		"rayures":
			for i in 8: s += '<rect x="%d" width="20" height="330" fill="%s"/>' % [-6 + i * 40, c]
		"fines":
			for i in 15: s += '<rect x="%d" width="4" height="330" fill="%s"/>' % [4 + i * 21, c]
		"demi": s = '<rect x="150" width="150" height="330" fill="%s"/>' % c
		"quartiers": s = '<rect width="150" height="150" fill="%s"/><rect x="150" y="150" width="150" height="180" fill="%s"/>' % [c, c]
		"echarpe": s = '<path d="M60 18L118 18L276 330L218 330Z" fill="%s"/>' % c
		"chevron": s = '<path d="M40 70L150 150L260 70V118L150 198L40 118Z" fill="%s"/>' % c
		"empiecement": s = '<path d="M0 0H300V92L150 118L0 92Z" fill="%s"/>' % c
		"cotes": s = '<rect x="40" width="54" height="330" fill="%s"/><rect x="206" width="54" height="330" fill="%s"/>' % [c, c]
		"degrade": s = '<rect x="0" y="0" width="300" height="330" fill="url(#md)"/>'
		"damier":
			for y in 11:
				for x in 10:
					if (x + y) % 2: s += '<rect x="%d" y="%d" width="30" height="30" fill="%s"/>' % [x * 30, y * 30 + 10, c]
	return s

static func _miroir(trace: String) -> String:
	return '<g transform="translate(300 0) scale(-1 1)">%s</g>' % trace

## SVG du maillot de face (`dos` faux) ou de dos (nom et numéro en tracés ; numéro 0 : aucun), sans le blason.
static func svg(brut: Dictionary, largeur: float, dos := false, numero := 10, nom := "") -> String:
	var k := normaliser(brut)
	var c1: String = k.c1
	var c3: String = k.c3
	var s := _ouvrir(VUE_MAILLOT, largeur)
	s += '<defs><clipPath id="m"><path d="%s"/></clipPath>' % CORPS
	s += '<linearGradient id="mo" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity=".14"/><stop offset=".35" stop-color="#fff" stop-opacity="0"/><stop offset=".7" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".26"/></linearGradient>'
	s += '<linearGradient id="mv" x1="0" y1="0" x2="0" y2="1"><stop offset=".8" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".2"/></linearGradient>'
	s += '<linearGradient id="md" x1="0" y1="0" x2="0" y2="1"><stop offset=".25" stop-color="%s" stop-opacity="0"/><stop offset="1" stop-color="%s" stop-opacity="1"/></linearGradient></defs>' % [k.c2, k.c2]
	s += '<path d="M104 22C120 10 180 10 196 22C180 34 120 34 104 22Z" fill="%s"/>' % Blason.melange(c1, "#000000", .5)
	s += '<g clip-path="url(#m)"><rect x="-10" y="-10" width="320" height="340" fill="%s"/>%s' % [c1, _motif(k.motif, k.c2)]
	if k.manches != "corps":
		var manche := '<path d="%s" fill="%s"/>' % [MANCHE_G, k[k.manches]]
		s += manche + _miroir(manche)
	var poignet := '<path d="%s" fill="%s"/>' % [POIGNET_G, c3]
	s += poignet + _miroir(poignet)
	s += '<rect x="-10" y="-10" width="320" height="340" fill="url(#mo)"/><rect x="-10" y="-10" width="320" height="340" fill="url(#mv)"/>'
	s += '<path d="M68 66L64 120M232 66L236 120" stroke="#000" stroke-opacity=".28" stroke-width="2" fill="none"/>'
	s += '<path d="M120 300Q150 270 140 200M196 300Q178 250 200 190" stroke="#000" stroke-opacity=".07" stroke-width="6" fill="none"/></g>'
	s += '<path d="%s" fill="none" stroke="#000" stroke-opacity=".6" stroke-width="2.4"/>' % CORPS
	if dos:
		s += '<path d="M104 22C120 34 180 34 196 22L203 30C182 40 118 40 97 30Z" fill="%s"/>' % c3
		var encre := Blason.lisible(c1, c3)
		s += _lettrage(nom.to_upper(), 150, 88, 26.0, encre, 2.0, 156.0, "#000000", 1.0, .35)
		s += _lettrage(str(numero) if numero > 0 else "", 150, 226, 128.0, encre, 0.0, 170.0, Blason.melange(encre, "#000000", .6), 3.0, 1.0)
		return s + "</svg>"
	match str(k.col):
		"polo":
			s += '<path d="M104 22C120 34 180 34 196 22L201 30C184 46 116 46 99 30Z" fill="%s"/>' % c3
			s += '<path d="M150 42L112 30L124 68Z M150 42L188 30L176 68Z" fill="%s" stroke="#000" stroke-opacity=".35" stroke-width="1.5"/>' % c3
			s += '<rect x="143" y="42" width="14" height="40" fill="%s"/><circle cx="150" cy="54" r="2.6" fill="%s"/><circle cx="150" cy="70" r="2.6" fill="%s"/>' % [Blason.melange(c1, "#000000", .15), c3, c3]
		"rond": s += '<path d="M104 22C120 34 180 34 196 22L203 30C182 50 118 50 97 30Z" fill="%s"/>' % c3
		"v":
			s += '<path d="M106 24L150 66L194 24C176 34 124 34 106 24Z" fill="%s"/>' % Blason.melange(c1, "#000000", .5)
			s += '<path d="M104 22L150 66L196 22L204 28L150 82L96 28Z" fill="%s"/>' % c3
	return s + "</svg>"

## Texte du dos en tracés, centré sur `cx`, ligne de base `y`, liseré dessous ; resserré s'il dépasse `largeur_max`.
static func _lettrage(texte: String, cx: float, y: float, corps: float, couleur: String, espace: float, largeur_max: float,
		lisere: String, epaisseur: float, opacite: float) -> String:
	if texte.is_empty(): return ""
	var t := Blason._lettres(texte, corps, espace)
	if float(t.largeur) > largeur_max:
		var reduit := largeur_max / float(t.largeur)
		t = Blason._lettres(texte, corps * reduit, espace * reduit)
	var x0 := cx - float(t.largeur) / 2.0
	var traces := ""
	for l: Dictionary in t.lettres:
		traces += '<path transform="translate(%s %s) scale(%s)" d="%s"/>' % [_n(x0 + float(l.x)), _n(y), str(t.k), l.d]
	# Le trait suit l'échelle des tracés : son épaisseur est donnée dans les unités des glyphes.
	var epais := epaisseur / maxf(.001, float(t.k))
	return '<g fill="none" stroke="%s" stroke-opacity="%s" stroke-width="%s" stroke-linejoin="round">%s</g><g fill="%s">%s</g>' % [lisere, _n(opacite), _n(epais), traces, couleur, traces]

static func svg_short(brut: Dictionary, largeur: float) -> String:
	var k := normaliser(brut)
	var c := couleur_short(k)
	var t: String = k.c1 if c == k.c3 else k.c3
	var s := _ouvrir(VUE_SHORT, largeur)
	s += '<path d="M18 8H182L198 104L110 114L100 66L90 114L2 104Z" fill="%s" stroke="#000" stroke-opacity=".55" stroke-width="2.2"/>' % c
	s += '<rect x="18" y="8" width="164" height="12" fill="%s"/>' % Blason.melange(c, "#000000", .2)
	s += '<path d="M6 80L8 92L92 101L93 90Z" fill="%s" fill-opacity=".9"/><path d="M194 80L192 92L108 101L107 90Z" fill="%s" fill-opacity=".9"/>' % [t, t]
	return s + "</svg>"

static func svg_chaussettes(brut: Dictionary, largeur: float) -> String:
	var k := normaliser(brut)
	var bande := ""
	match str(k.chaussettes):
		"cerclees": bande = '<rect x="8" y="22" width="44" height="12" fill="%s"/><rect x="8" y="44" width="44" height="12" fill="%s"/>' % [k.c2, k.c2]
		"revers": bande = '<rect x="8" y="2" width="44" height="22" fill="%s"/>' % k.c3
		"bicolores": bande = '<rect x="8" y="2" width="44" height="54" fill="%s"/>' % k.c2
	var une := '<path d="%s" fill="%s"/>%s<rect x="8" y="2" width="44" height="6" fill="%s"/><path d="%s" fill="none" stroke="#000" stroke-opacity=".55" stroke-width="2"/>' % [CHAUSSETTE, k.c1, bande, k.c3, CHAUSSETTE]
	return _ouvrir(VUE_BAS, largeur) + une + '<g transform="translate(96 0)">%s</g></svg>' % une

## Pose le blason du club sur l'image d'un maillot de face (cœur ou centre, mêmes repères que la maquette).
static func _poser_blason(image: Image, blason: Dictionary, position: String) -> void:
	var centre := position == "centre"
	var cx := 150.0 if centre else 196.0
	var cy := 96.0 if centre else 92.0
	var cote := 50.0 if centre else 42.0
	# Le blason de la maquette occupe un repère large de 224, centré en (100, 103) ; sans étoile il est moins haut.
	var unite := cote / 224.0
	var echelle := image.get_width() / VUE_MAILLOT.size.x
	var haut := -36.0 if int(Blason.normaliser(blason).etoiles) > 0 else 4.0
	var source := Blason.svg(blason, maxf(8.0, (242.0 - haut) * unite * echelle))
	var debut := source.find('viewBox="') + 9
	var vue := source.substr(debut, source.find('"', debut) - debut).split_floats(" ")
	var ecu := Image.new()
	if vue.size() < 4 or ecu.load_svg_from_string(source, 1.0) != OK: return
	ecu.convert(image.get_format())
	var coin := Vector2(cx + (vue[0] - 100.0) * unite, cy + (vue[1] - 103.0) * unite) - VUE_MAILLOT.position
	image.blend_rect(ecu, Rect2i(Vector2i.ZERO, ecu.get_size()), Vector2i((coin * echelle).round()))

static func _texture(cle: String, fabrique: Callable) -> Texture2D:
	if _textures.has(cle):
		var connue: Texture2D = _textures[cle]
		_textures.erase(cle)
		_textures[cle] = connue
		return connue
	var image: Image = fabrique.call()
	if image == null: return null
	if image.get_width() >= 96: image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	if _textures.size() >= CACHE_MAX: _textures.erase(_textures.keys()[0])
	_textures[cle] = tex
	return tex

static func _image(source: String) -> Image:
	var image := Image.new()
	if image.load_svg_from_string(source, 1.0) != OK: return null
	return image

## Maillot de face (blason posé s'il est donné) ou de dos (nom et numéro), large de `largeur` px.
static func texture(k: Dictionary, largeur: int, blason: Variant = null, dos := false, numero := 10, nom := "") -> Texture2D:
	var jeu := normaliser(k)
	var ecu: Variant = Blason.normaliser(blason) if blason is Dictionary and not dos else null
	var cle := JSON.stringify(["maillot", jeu, largeur, ecu, dos, numero if dos else 0, nom if dos else ""])
	return _texture(cle, func() -> Image:
		var image := _image(svg(jeu, largeur, dos, numero, nom))
		if image != null and ecu is Dictionary: _poser_blason(image, ecu, jeu.blason)
		return image)

static func texture_short(k: Dictionary, largeur: int) -> Texture2D:
	var jeu := normaliser(k)
	return _texture(JSON.stringify(["short", jeu, largeur]), func() -> Image: return _image(svg_short(jeu, largeur)))

static func texture_chaussettes(k: Dictionary, largeur: int) -> Texture2D:
	var jeu := normaliser(k)
	return _texture(JSON.stringify(["chaussettes", jeu, largeur]), func() -> Image: return _image(svg_chaussettes(jeu, largeur)))

## Contrôle prêt à poser : l'image gardée à ses proportions dans `taille`.
static func controle(tex: Texture2D, taille := Vector2.ZERO) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.custom_minimum_size = taille
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# ================================================================ tenue en match

## Couleurs qui font la teinte d'un jeu vu de loin : le corps, et le motif quand il couvre une grande part du maillot.
static func dominantes(k: Dictionary) -> Array[Color]:
	var sortie: Array[Color] = [Color(str(k.c1))]
	if float(COUVERTURE.get(str(k.motif), 0.0)) >= DOMINANTE: sortie.append(Color(str(k.c2)))
	return sortie

static func ecart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() + absf(a.get_luminance() - b.get_luminance())

## Plus petit écart entre les teintes de deux tenues (sous CONFUSION : elles se confondent).
static func distance(a: Array[Color], b: Array[Color]) -> float:
	var mini_ := INF
	for x in a:
		for y in b: mini_ = minf(mini_, ecart(x, y))
	return mini_

static func confondus(a: Array[Color], b: Array[Color]) -> bool:
	return distance(a, b) < CONFUSION

## Critère des clubs existants entre eux (match_kit.gd `resolve`) : deux teintes se confondent à moins de 0,38 en RVB,
## ou de teinte voisine avec saturation et clarté proches, ou de teinte assez voisine, proches et de même luminance.
static func proches(a: Color, b: Color) -> bool:
	var rvb := Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
	var ecart_teinte := absf(a.h - b.h)
	ecart_teinte = minf(ecart_teinte, 1.0 - ecart_teinte)
	var meme_teinte := ecart_teinte < 0.09 and absf(a.s - b.s) < 0.35 and absf(a.v - b.v) < 0.35
	var meme_valeur := ecart_teinte < 0.22 and rvb < 0.55 and contraste(a, b) < 1.18
	return rvb < 0.38 or meme_teinte or meme_valeur

static func contraste(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)

## Deux tenues se confondent en match (club créé en jeu) : le plus strict de l'écart du terrain 2D (CONFUSION) et du
## critère des clubs existants (`proches`), sur chaque teinte dominante.
static func se_confondent(a: Array[Color], b: Array[Color]) -> bool:
	if distance(a, b) < CONFUSION: return true
	for x in a:
		for y in b:
			if proches(x, y): return true
	return false

## Tenue du club créé en visiteur : son domicile s'il se distingue, sinon l'extérieur, sinon l'alternatif ; si les trois
## se confondent, la plus éloignée des deux tenues de rechange.
static func tenue_visiteur(jeux: Dictionary, hote: Array[Color]) -> String:
	var ecarts := {}
	for cle: String in Blason.cles(JEUX):
		var teintes := dominantes(normaliser(jeux.get(cle)))
		if not se_confondent(teintes, hote): return cle
		ecarts[cle] = distance(teintes, hote)
	return "exterieur" if ecarts.exterieur >= ecarts.alternatif else "alternatif"

## Tenues d'un match où joue au moins un club créé : `valeur` = les deux fiches (0 reçoit, 1 se déplace), `clubs` = la
## couleur de chacun. Rend [{jeu: {} pour un club existant, sinon le maillot porté ; cle : "domicile"… ; change : le
## visiteur sans maillot dessiné passe en tenue claire ou sombre}] pour les deux camps.
static func tenues_du_match(valeur: Array, clubs: Array[Color]) -> Array:
	var sortie := [{"jeu": {}, "cle": "", "change": false}, {"jeu": {}, "cle": "", "change": false}]
	var hote: Array[Color] = [clubs[0]]
	var jeux := jeux_de(valeur[0]) if valeur.size() > 0 else {}
	if not jeux.is_empty():
		sortie[0] = {"jeu": normaliser(jeux.domicile), "cle": "domicile", "change": false}
		hote = dominantes(sortie[0].jeu)
	jeux = jeux_de(valeur[1]) if valeur.size() > 1 else {}
	if not jeux.is_empty():
		var cle := tenue_visiteur(jeux, hote)
		sortie[1] = {"jeu": normaliser(jeux.get(cle)), "cle": cle, "change": false}
	else:
		sortie[1].change = se_confondent([clubs[1]], hote)
	return sortie

# ================================================================ pastille à motif (terrain 2D)

## Motif réduit à l'essentiel dans un disque (repère 100 × 100) : peu de bandes, larges, lisibles à 18 px.
static func svg_pastille(brut: Dictionary, cote: int) -> String:
	var k := normaliser(brut)
	var c: String = k.c2
	var m := ""
	match str(k.motif):
		"cerceaux":
			for y in [8, 42, 76]: m += '<rect y="%d" width="100" height="17" fill="%s"/>' % [y, c]
		"larges": m = '<rect y="22" width="100" height="17" fill="%s"/><rect y="63" width="100" height="17" fill="%s"/>' % [c, c]
		"poitrine": m = '<rect y="18" width="100" height="26" fill="%s"/>' % c
		"rayures":
			for x in [8, 42, 76]: m += '<rect x="%d" width="17" height="100" fill="%s"/>' % [x, c]
		"fines":
			for x in [14, 32, 50, 68, 86]: m += '<rect x="%d" width="5" height="100" fill="%s"/>' % [x - 2, c]
		"demi": m = '<rect x="50" width="50" height="100" fill="%s"/>' % c
		"quartiers": m = '<rect width="50" height="50" fill="%s"/><rect x="50" y="50" width="50" height="50" fill="%s"/>' % [c, c]
		"echarpe": m = '<path d="M4 -4L34 -4L96 104L66 104Z" fill="%s"/>' % c
		"chevron": m = '<path d="M-4 8L50 50L104 8V36L50 80L-4 36Z" fill="%s"/>' % c
		"empiecement": m = '<path d="M0 0H100V30L50 42L0 30Z" fill="%s"/>' % c
		"cotes": m = '<rect width="22" height="100" fill="%s"/><rect x="78" width="22" height="100" fill="%s"/>' % [c, c]
		"degrade": m = '<rect width="100" height="100" fill="url(#pd)"/>'
		"damier":
			for y in 4:
				for x in 4:
					if (x + y) % 2: m += '<rect x="%d" y="%d" width="25" height="25" fill="%s"/>' % [x * 25, y * 25, c]
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 100 100"><defs><clipPath id="p"><circle cx="50" cy="50" r="50"/></clipPath><linearGradient id="pd" x1="0" y1="0" x2="0" y2="1"><stop offset=".2" stop-color="%s" stop-opacity="0"/><stop offset=".9" stop-color="%s" stop-opacity="1"/></linearGradient></defs><g clip-path="url(#p)"><rect width="100" height="100" fill="%s"/>%s</g></svg>' % [cote, cote, c, c, k.c1, m]

static func texture_pastille(k: Dictionary, cote := 64) -> Texture2D:
	var jeu := normaliser(k)
	return _texture(JSON.stringify(["pastille", jeu, cote]), func() -> Image: return _image(svg_pastille(jeu, cote)))
