extends RefCounted
## Tenues du manager de la maquette « Personnalisation » (07/12/2026) : costume, survêtement, polo, coupe-vent, doudoune,
## et casquette ou bonnet. Dessins en SVG (sans texte : ThorVG ne le rend pas), à la couleur demandée ; l'écusson n'est pas
## dessiné ici, l'écran pose celui du club par-dessus à l'emplacement `ECUSSONS`.

## Boîte du dessin d'une tenue (viewBox) ; la doudoune est plus longue.
const BOITE := Rect2(-6, -24, 312, 356)
const BOITE_DOUDOUNE := Rect2(-6, -24, 312, 396)
const BOITE_CASQUETTE := Rect2(0, 0, 160, 100)
const BOITE_BONNET := Rect2(0, 0, 160, 110)
## Écusson sur le vêtement : [centre x, centre y, côté] dans le repère du dessin.
const ECUSSONS := {"costume": [104, 114, 30], "survetement": [197, 94, 40], "polo": [197, 96, 40], "coupevent": [195, 135, 36],
	"doudoune": [200, 113, 38]}

const MANCHES_COURTES := "M104 22C120 34 180 34 196 22L246 40C262 46 270 56 276 72L298 140L250 158L236 120L236 304C200 314 100 314 64 304L64 120L50 158L2 140L24 72C30 56 38 46 54 40Z"
const MANCHES_LONGUES := "M104 22C120 34 180 34 196 22L246 40C264 48 272 62 274 84L288 286L252 292L236 140L236 306C200 314 100 314 64 306L64 140L48 292L12 286L26 84C28 62 36 48 54 40Z"
const POIGNET := "M12 286L48 292L49.5 278L13.5 272Z"
const DOUDOUNE := "M104 22C120 34 180 34 196 22L246 40C266 48 274 62 276 84L290 300L254 306L240 150L242 360C200 368 100 368 58 360L60 150L46 306L10 300L24 84C26 62 34 48 54 40Z"

static var _textures: Dictionary = {}

static func boite(type: String) -> Rect2:
	match type:
		"doudoune": return BOITE_DOUDOUNE
		"casquette": return BOITE_CASQUETTE
		"bonnet": return BOITE_BONNET
	return BOITE

static func _mix(a: Color, b: Color, t: float) -> String:
	return "#" + a.lerp(b, t).to_html(false)

static func _miroir(contenu: String) -> String:
	return contenu + '<g transform="translate(300 0) scale(-1 1)">' + contenu + "</g>"

static func _chemin(d: String, fond: String, reste := "") -> String:
	return '<path d="%s" fill="%s" %s/>' % [d, fond, reste]

static func _trait(d: String, couleur: String, largeur: float, opacite := 1.0) -> String:
	return '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="%s"/>' % [d, couleur, str(largeur), str(opacite)]

static func _rect(x: float, y: float, l: float, h: float, fond: String, reste := "") -> String:
	return '<rect x="%s" y="%s" width="%s" height="%s" fill="%s" %s/>' % [str(x), str(y), str(l), str(h), fond, reste]

static func _rond(x: float, y: float, r: float, fond: String, reste := "") -> String:
	return '<circle cx="%s" cy="%s" r="%s" fill="%s" %s/>' % [str(x), str(y), str(r), fond, reste]

static func _bord(opacite: float, largeur: float) -> String:
	return 'stroke="#000000" stroke-opacity="%s" stroke-width="%s"' % [str(opacite), str(largeur)]

## SVG d'une tenue ; `echarpe` : nouée par-dessus.
static func svg_tenue(type: String, c1: Color, c2: Color, echarpe: bool, largeur: int) -> String:
	var a := "#" + c1.to_html(false)
	var b := "#" + c2.to_html(false)
	var noir := Color.BLACK
	var doud := type == "doudoune"
	var forme := DOUDOUNE if doud else (MANCHES_COURTES if type == "polo" else MANCHES_LONGUES)
	var v := boite(type)
	var s := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">' % [largeur, roundi(largeur * v.size.y / v.size.x), int(v.position.x), int(v.position.y), int(v.size.x), int(v.size.y)]
	s += '<defs><clipPath id="c"><path d="%s"/></clipPath><linearGradient id="o" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffffff" stop-opacity="0.13"/><stop offset="0.4" stop-color="#ffffff" stop-opacity="0"/><stop offset="1" stop-color="#000000" stop-opacity="0.28"/></linearGradient></defs>' % forme
	if doud: s += _chemin("M96 30C96 -10 204 -10 204 30C190 20 110 20 96 30Z", _mix(c1, noir, .35), _bord(.5, 2))
	else: s += _chemin("M104 22C120 10 180 10 196 22C180 34 120 34 104 22Z", _mix(c1, noir, .55))
	s += '<g clip-path="url(#c)">' + _rect(-10, -30, 330, 420, a)
	match type:
		"survetement":
			s += _miroir(_trait("M40 48L22 280", b, 7) + _trait("M52 50L34 284", b, 7))
			s += _rect(64, 262, 172, 50, _mix(c1, noir, .22)) + _miroir(_chemin(POIGNET, _mix(c1, noir, .25)))
		"coupevent":
			s += _chemin("M0 0H300V104L236 96L150 112L64 96L0 104Z", b) + _trait("M0 104L64 96L150 112L236 96L300 104", a, 5) + _trait("M64 270H236", "#000000", 3, .25)
		"doudoune":
			var y := 70
			while y < 360:
				s += _trait("M0 %dQ75 %d 150 %dT300 %d" % [y, y + 6, y, y], "#000000", 2.5, .28)
				y += 34
			s += _rect(144, 20, 12, 360, b)
		"costume":
			s += _miroir(_chemin(POIGNET, "#f4f1e8", 'transform="translate(0 6)"'))
	s += _trait("M68 70L64 140M232 70L236 140", "#000000", 2, .3) + _rect(-10, -30, 330, 420, "url(#o)") + "</g>"
	s += _chemin(forme, "none", _bord(.6, 2.4))
	match type:
		"costume":
			var revers := _mix(c1, Color.WHITE, .1)
			s += _chemin("M108 24C124 32 176 32 192 24L150 158Z", "#f4f1e8")
			# Couleur trop claire : cravate de la veste assombrie, sinon elle disparaît sur la chemise.
			var cravate := c2 if c2.get_luminance() < .7 else c1.lerp(noir, .35)
			s += _chemin("M143 32H157L154 44H146Z", _mix(cravate, noir, .2)) + _chemin("M146 44H154L160 120L150 136L140 120Z", "#" + cravate.to_html(false))
			s += _miroir(_chemin("M104 22L150 160L136 136L86 70L106 60L92 38Z", revers, _bord(.45, 1.8)))
			s += _trait("M150 160L128 308M150 160L172 308", "#000000", 2, .4)
			s += _rond(150, 178, 4, _mix(c1, noir, .5)) + _rond(150, 210, 4, _mix(c1, noir, .5))
			s += _trait("M92 236H130M170 236H208", "#000000", 2.5, .4) + _trait("M188 120H220", "#000000", 2.5, .4)
			s += _chemin("M192 120L198 108L204 118L210 106L216 120Z", b)
		"survetement":
			s += _chemin("M104 22C120 34 180 34 196 22L200 6C180 16 120 16 100 6Z", b, _bord(.4, 1.8))
			s += _trait("M150 30V306", _mix(c1, noir, .45), 4)
			s += '<path d="M150 30V306" fill="none" stroke="#d8d8d8" stroke-width="1.2" stroke-dasharray="3 3"/>'
			s += _rect(146, 30, 8, 14, "#cfcfcf", 'rx="2"')
		"polo":
			s += _chemin("M104 22C120 34 180 34 196 22L201 30C184 46 116 46 99 30Z", b)
			s += _chemin("M150 42L112 30L124 66Z M150 42L188 30L176 66Z", a, _bord(.45, 1.6))
			s += _miroir(_chemin("M2 140L50 158L53.5 148L5.5 130Z", b))
			s += _rect(143, 42, 14, 44, _mix(c1, noir, .15)) + _rond(150, 56, 2.6, "#eeeeee") + _rond(150, 72, 2.6, "#eeeeee")
		"coupevent":
			s += _chemin("M104 22C120 34 180 34 196 22L200 4C180 14 120 14 100 4Z", a, _bord(.4, 1.8))
			s += _trait("M150 26V130", "#111111", 4) + _rect(146, 124, 8, 16, "#cfcfcf", 'rx="2"')
			s += _rect(104, 170, 92, 34, "#000000", 'rx="6" fill-opacity="0.18"')
		"doudoune":
			for x in [70, 224]: s += _rect(x, 200, 6, 60, "#000000", 'rx="3" fill-opacity="0.3"')
	if echarpe:
		s += _chemin("M100 22C110 48 190 48 200 22L206 34C190 66 110 66 94 34Z", a, _bord(.5, 2))
		s += '<g transform="translate(104 44) rotate(4)">' + _rect(0, 0, 34, 160, a, _bord(.5, 2))
		for i in 9: s += _rect(0, i * 18, 34, 9, b)
		s += _trait("M2 160v10M8 160v10M14 160v10M20 160v10M26 160v10M32 160v10", a, 2.2) + "</g>"
	return s + "</svg>"

static func svg_casquette(c1: Color, c2: Color, largeur: int) -> String:
	var a := "#" + c1.to_html(false)
	var b := "#" + c2.to_html(false)
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 160 100">' % [largeur, roundi(largeur * .625)] \
		+ _chemin("M20 70C20 20 120 10 128 64Z", a, _bord(.55, 2)) + _trait("M74 16C66 36 66 56 70 68", "#000000", 2, .3) \
		+ _chemin("M14 68Q80 56 156 78Q120 92 80 86Q30 84 14 68Z", b, _bord(.55, 2)) + _rond(74, 16, 4, b) + "</svg>"

static func svg_bonnet(c1: Color, c2: Color, largeur: int) -> String:
	var a := "#" + c1.to_html(false)
	var b := "#" + c2.to_html(false)
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 160 110">' % [largeur, roundi(largeur * .6875)] \
		+ _rond(80, 14, 13, b, _bord(.5, 2)) + _chemin("M26 80C22 30 50 22 80 22C110 22 138 30 134 80Z", a, _bord(.55, 2)) \
		+ _rect(22, 72, 116, 30, b, 'rx="5" ' + _bord(.55, 2)) + _trait("M40 78v18M56 78v18M72 78v18M88 78v18M104 78v18M120 78v18", "#000000", 3, .18) + "</svg>"

## Deux pastilles de couleur qui se chevauchent (choix des couleurs).
static func svg_pastilles(c1: Color, c2: Color, hauteur: int) -> String:
	var cerne := 'stroke="#808080" stroke-opacity="0.7" stroke-width="0.8"'
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 20 12">' % [roundi(hauteur * 20.0 / 12.0), hauteur] \
		+ _rond(6, 6, 5.4, "#" + c1.to_html(false), cerne) + _rond(13, 6, 5.4, "#" + c2.to_html(false), cerne) + "</svg>"

## Petite flèche d'un menu (« Autre ▾ »).
static func svg_fleche(couleur: Color, largeur: int) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 10 6">' % [largeur, roundi(largeur * .6)] \
		+ _chemin("M0 0H10L5 6Z", "#" + couleur.to_html(false)) + "</svg>"

static func texture(svg: String) -> Texture2D:
	if _textures.has(svg): return _textures[svg]
	var image := Image.new()
	var tex: Texture2D = null
	if image.load_svg_from_string(svg) == OK: tex = ImageTexture.create_from_image(image)
	_textures[svg] = tex
	return tex
