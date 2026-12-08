extends Control
## Planche anatomique de l'onglet Blessures (choix 28 C de Léo, 07/12/2026) : corps d'un joueur de rugby de face et de
## dos, dessiné ici en vectoriel (contour lissé, dégradé, lignes des muscles), sans image. Repère : boîte de 224 × 482
## unités, axe du corps en x = 0 (de -112 à 112), sommet du crâne en y = 0. Les zones des blessures du moteur
## (club-mail.json « blessures.types ») y ont un point par vue ; un type inconnu n'a pas de point et n'est jamais placé.

const LARGEUR := 224.0
const HAUTEUR := 482.0

## Demi-contour, côté droit de l'image (x >= 0), du sommet du crâne à l'entrejambe ; le côté gauche est son miroir.
const DEMI_CONTOUR := [
	# Tête et oreille.
	Vector2(0, 2), Vector2(11, 3), Vector2(19, 8), Vector2(23.5, 18), Vector2(25, 29), Vector2(24.6, 34),
	Vector2(26.4, 34.5), Vector2(27.6, 39), Vector2(26.6, 45), Vector2(24, 47.5), Vector2(22.2, 51), Vector2(18.5, 56.5),
	Vector2(13.5, 61),
	# Cou épais, trapèzes.
	Vector2(16, 66), Vector2(19, 71), Vector2(24, 75.5), Vector2(35, 79), Vector2(47, 82.5),
	# Deltoïde.
	Vector2(56, 85.5), Vector2(62.5, 90.5), Vector2(66.5, 98), Vector2(68, 108),
	# Bras : biceps, coude, avant-bras.
	Vector2(68.2, 120), Vector2(69, 134), Vector2(70.2, 148), Vector2(71, 162), Vector2(72, 174),
	Vector2(74.6, 188), Vector2(76.6, 202), Vector2(77.6, 217), Vector2(78, 230),
	# Main (paume vers la cuisse).
	Vector2(80.4, 240), Vector2(83, 252), Vector2(83.8, 264), Vector2(82.6, 274), Vector2(79.6, 281.5), Vector2(75.2, 284),
	Vector2(71.2, 281), Vector2(69.2, 272), Vector2(68.6, 262), Vector2(66.4, 254), Vector2(66.8, 245), Vector2(67.6, 236),
	# Face interne de l'avant-bras et du bras, aisselle.
	Vector2(66.4, 219), Vector2(63.6, 203), Vector2(61.4, 189), Vector2(60.2, 175), Vector2(59.4, 163),
	Vector2(58.2, 149), Vector2(56.8, 136), Vector2(55.2, 126), Vector2(52.4, 119),
	# Flanc : grand dorsal, taille, hanche.
	Vector2(51, 126), Vector2(50.4, 137), Vector2(49, 150), Vector2(45.6, 166), Vector2(42.8, 182), Vector2(42.2, 195),
	Vector2(44.4, 208), Vector2(48, 220), Vector2(51.2, 234),
	# Cuisse, genou.
	Vector2(53.2, 249), Vector2(55, 265), Vector2(54.2, 283), Vector2(51.6, 301), Vector2(48, 319), Vector2(43.4, 334),
	Vector2(42, 345), Vector2(41.6, 356),
	# Mollet, cheville, pied.
	Vector2(43.6, 369), Vector2(46, 381), Vector2(44.6, 395), Vector2(39.4, 411), Vector2(35, 427), Vector2(31.4, 441),
	Vector2(30.4, 451), Vector2(32.4, 459), Vector2(34.6, 467), Vector2(33.6, 474), Vector2(28.4, 477.5), Vector2(20, 478.5),
	Vector2(13.2, 477.4), Vector2(10.2, 472.6),
	# Face interne : cheville, mollet, genou, cuisse, entrejambe.
	Vector2(11, 462), Vector2(12, 452), Vector2(12.2, 441), Vector2(13, 427), Vector2(14.4, 412), Vector2(14.4, 398),
	Vector2(14.2, 386), Vector2(13.8, 373), Vector2(13.4, 361), Vector2(12.8, 349), Vector2(13.2, 338), Vector2(10, 320),
	Vector2(7, 300), Vector2(4.4, 281), Vector2(2.6, 267), Vector2(1.6, 260), Vector2(0, 258),
]

## Lignes des muscles (côté droit de l'image, recopiées en miroir ; une ligne sur l'axe n'est tracée qu'une fois).
## [points, force] : force 1 = ligne principale, 0.6 = détail.
const LIGNES_FACE := [
	[[Vector2(6, 63), Vector2(8.5, 70), Vector2(10, 76)], 0.8],                                   # sterno-cléido-mastoïdien
	[[Vector2(4, 79), Vector2(16, 79.5), Vector2(30, 81.5), Vector2(44, 85), Vector2(54, 88)], 0.9],  # clavicule
	[[Vector2(0, 84), Vector2(0, 122)], 0.6],                                                      # sternum
	[[Vector2(2, 92), Vector2(3, 108), Vector2(9, 119), Vector2(22, 124), Vector2(36, 122), Vector2(46, 114), Vector2(52, 102)], 1.0],  # pectoral
	[[Vector2(52.5, 90), Vector2(56, 104), Vector2(59.5, 117), Vector2(63, 127)], 0.8, true],              # deltoïde / biceps
	[[Vector2(61, 136), Vector2(65.5, 150), Vector2(66.5, 161)], 0.55, true],                             # biceps
	[[Vector2(62, 168), Vector2(67.5, 171)], 0.6, true],                                                 # pli du coude
	[[Vector2(70, 183), Vector2(72.5, 198), Vector2(74, 214)], 0.55, true],                              # avant-bras
	[[Vector2(0, 127), Vector2(0, 208)], 0.7],                                                     # ligne blanche
	[[Vector2(19, 128), Vector2(21.5, 146), Vector2(22, 166), Vector2(21, 186), Vector2(17, 203), Vector2(9, 216)], 0.85],  # grand droit
	[[Vector2(1.5, 143), Vector2(10, 141.5), Vector2(20.5, 143)], 0.6],
	[[Vector2(1.5, 161), Vector2(11, 159.5), Vector2(21.5, 161.5)], 0.6],
	[[Vector2(1.5, 180), Vector2(11, 178.5), Vector2(21, 180.5)], 0.55],
	[[Vector2(-1.2, 196), Vector2(0, 199), Vector2(1.2, 196)], 0.6],                                # nombril
	[[Vector2(36, 134), Vector2(41, 146), Vector2(42, 160)], 0.5],                                 # dentelé
	[[Vector2(43, 196), Vector2(36, 214), Vector2(24, 233), Vector2(10, 249), Vector2(3, 256)], 0.9],  # pli de l'aine
	[[Vector2(46, 238), Vector2(36, 262), Vector2(26, 288), Vector2(17, 316), Vector2(15, 336)], 0.6],  # couturier
	[[Vector2(48, 262), Vector2(44, 290), Vector2(38, 316), Vector2(33, 333)], 0.65],               # vaste externe
	[[Vector2(30, 268), Vector2(29, 296), Vector2(28.5, 322)], 0.45],                              # droit fémoral
	[[Vector2(13, 306), Vector2(18, 322), Vector2(22.5, 335), Vector2(19, 340)], 0.65],            # vaste interne
	[[Vector2(27, 336.5), Vector2(32.5, 339), Vector2(34.5, 346), Vector2(32, 353), Vector2(27, 355.5), Vector2(22, 353), Vector2(20, 346), Vector2(22, 339), Vector2(27, 336.5)], 0.75],  # rotule
	[[Vector2(26, 362), Vector2(25, 385), Vector2(23.5, 410), Vector2(21.5, 437)], 0.55],          # tibia
	[[Vector2(36, 366), Vector2(38.5, 384), Vector2(35, 404)], 0.45],                              # jambier
	[[Vector2(15.5, 372), Vector2(18, 388), Vector2(18.5, 402)], 0.5],                             # mollet (face)
	[[Vector2(20, 451), Vector2(26, 453)], 0.5],                                                   # malléole
	[[Vector2(75.5, 266), Vector2(75, 281)], 0.45, true], [[Vector2(79.5, 264), Vector2(80, 277)], 0.4, true], # doigts
]
const LIGNES_DOS := [
	[[Vector2(0, 70), Vector2(0, 226)], 0.75],                                                     # colonne
	[[Vector2(10.5, 62), Vector2(14, 70)], 0.6],                                                   # nuque
	[[Vector2(-14, 55), Vector2(-7, 57.5), Vector2(0, 58), Vector2(7, 57.5), Vector2(14, 55)], 0.5],  # cheveux
	[[Vector2(50, 88), Vector2(36, 96), Vector2(22, 107), Vector2(10, 124), Vector2(0, 142)], 0.9],  # trapèze
	[[Vector2(15, 95), Vector2(30, 92.5), Vector2(41, 97), Vector2(43, 108), Vector2(33, 126), Vector2(22, 131), Vector2(16, 118), Vector2(15, 95)], 0.6],  # omoplate
	[[Vector2(52, 89), Vector2(57, 104), Vector2(61, 118), Vector2(64, 128)], 0.85, true],               # deltoïde postérieur
	[[Vector2(62.5, 134), Vector2(64, 150), Vector2(63, 164)], 0.55, true],                              # triceps
	[[Vector2(65, 170), Vector2(67, 175), Vector2(66, 180)], 0.6, true],                                 # coude
	[[Vector2(71, 186), Vector2(73, 202), Vector2(74.5, 216)], 0.5, true],                               # avant-bras
	[[Vector2(50, 128), Vector2(40, 150), Vector2(26, 176), Vector2(12, 196), Vector2(4, 204)], 0.85],  # grand dorsal
	[[Vector2(8, 210), Vector2(9.5, 214)], 0.5],                                                   # fossettes
	[[Vector2(45, 212), Vector2(30, 216), Vector2(14, 222), Vector2(2, 228)], 0.6],                # crête iliaque
	[[Vector2(0, 228), Vector2(0, 258)], 0.85],                                                    # sillon fessier
	[[Vector2(47, 226), Vector2(51.5, 244), Vector2(47, 260), Vector2(34, 267), Vector2(18, 266), Vector2(3, 260)], 0.95],  # fessier
	[[Vector2(28, 272), Vector2(29, 298), Vector2(30.5, 324), Vector2(31, 340)], 0.6],             # ischios
	[[Vector2(14, 276), Vector2(17, 304), Vector2(21, 328), Vector2(24, 342)], 0.55],
	[[Vector2(17, 349), Vector2(27, 351.5), Vector2(38, 349)], 0.7],                               # creux poplité
	[[Vector2(41, 361), Vector2(42, 382), Vector2(36, 402), Vector2(30, 414)], 0.7],               # jumeaux
	[[Vector2(16, 362), Vector2(18, 383), Vector2(24, 402), Vector2(28, 414)], 0.7],
	[[Vector2(28.5, 362), Vector2(28.5, 398)], 0.45],
	[[Vector2(27.5, 416), Vector2(24.5, 438), Vector2(22, 456)], 0.65],                            # tendon d'Achille
]

## Point de chaque zone [vue F, vue B] sur le côté droit de l'image (x >= 0). De face, la droite du joueur est à
## gauche de l'image (x négatif) ; de dos, à droite.
const POINTS := {
	"commotion": {"F": Vector2(0, 26), "B": Vector2(0, 26)},
	"cou": {"F": Vector2(0, 69), "B": Vector2(0, 68)},
	"epaule": {"F": Vector2(57, 95), "B": Vector2(57, 97)},
	"cotes": {"F": Vector2(35, 141)},
	"contusion": {"F": Vector2(33, 280)},
	"ischios": {"B": Vector2(25, 300)},
	"genou": {"F": Vector2(27, 346)},
	"croises": {"F": Vector2(27, 346), "B": Vector2(27, 350)},
	"mollet": {"B": Vector2(30, 386)},
	"cheville": {"F": Vector2(21, 452), "B": Vector2(21, 448)},
}

## Vues où la zone se voit ("F", "B", "FB") ; "" pour un type sans zone connue.
static func vues(type: String) -> String:
	var p: Dictionary = POINTS.get(type, {})
	return ("F" if p.has("F") else "") + ("B" if p.has("B") else "")

## Point de la zone dans le repère du corps, ou null si la vue ne la montre pas. `droite` : côté droit du joueur.
static func point(type: String, vue: String, droite: bool, cote: bool) -> Variant:
	var p: Dictionary = POINTS.get(type, {})
	if not p.has(vue): return null
	var v: Vector2 = p[vue]
	if not cote or v.x == 0.0: return v
	var a_gauche_de_l_image := droite if vue == "F" else not droite
	return Vector2(-v.x if a_gauche_de_l_image else v.x, v.y)

## Courbe de Catmull-Rom passant par les points (`pas` segments entre deux points).
static func lisse(pts: Array, ferme: bool, pas := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	if n < 3:
		for p: Vector2 in pts: out.append(p)
		return out
	var fin := n if ferme else n - 1
	for i in fin:
		var p0: Vector2 = pts[(i - 1 + n) % n] if ferme or i > 0 else pts[0]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n] if ferme or i + 2 < n else pts[n - 1]
		for s in pas:
			var t := float(s) / float(pas)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3))
	if not ferme: out.append(pts[n - 1])
	return out

## Bras légèrement écartés du corps : décalage vers l'extérieur sous l'épaule.
static func bras(pts: Array) -> Array:
	var out: Array = []
	for p: Vector2 in pts: out.append(Vector2(p.x + maxf(0.0, p.y - 100.0) * .10, p.y))
	return out

static func miroir(pts: Array) -> Array:
	var out: Array = []
	for p: Vector2 in pts: out.append(Vector2(-p.x, p.y))
	return out

## Contour complet (sens horaire), lissé.
static func contour() -> PackedVector2Array:
	var pts: Array = DEMI_CONTOUR.duplicate()
	var debut := DEMI_CONTOUR.find(Vector2(68, 108))
	var fin := DEMI_CONTOUR.find(Vector2(52.4, 119))
	var decale := bras(pts.slice(debut, fin + 1))
	for i in decale.size(): pts[debut + i] = decale[i]
	var gauche := miroir(pts.slice(1, pts.size() - 1))
	gauche.reverse()
	pts.append_array(gauche)
	return lisse(pts, true, 5)

# ---------------------------------------------------------------- dessin

## Corps dessiné, ajusté au cadre (centré, proportions gardées). `vue` : "F" face, "B" dos.
const Charte = preload("res://ui/charte.gd")
var vue := "F"
var _contour := PackedVector2Array()
var _triangles := PackedInt32Array()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contour = contour()
	_triangles = Geometry2D.triangulate_polygon(_contour)
	resized.connect(queue_redraw)

## Échelle et origine du repère du corps dans le cadre.
func echelle() -> float:
	return minf(size.x / LARGEUR, size.y / HAUTEUR)

func vers_cadre(p: Vector2) -> Vector2:
	var k := echelle()
	var o := Vector2((size.x - LARGEUR * k) / 2.0, (size.y - HAUTEUR * k) / 2.0)
	return o + Vector2(p.x + LARGEUR / 2.0, p.y) * k

func _draw() -> void:
	var k := echelle()
	if k <= 0.0: return
	var pts := PackedVector2Array()
	var couleurs := PackedColorArray()
	# Dégradé vertical : la poitrine prend la lumière, les jambes s'enfoncent dans la planche.
	var haut := Charte.PANNEAU_3.lerp(Charte.IVOIRE, .10)
	var bas := Charte.PANNEAU_3.lerp(Charte.PANNEAU, .35)
	for p: Vector2 in _contour:
		pts.append(vers_cadre(p))
		couleurs.append(haut.lerp(bas, clampf((p.y - 60.0) / 420.0, 0.0, 1.0)))
	if not _triangles.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _triangles, pts, couleurs)
	var lignes: Array = LIGNES_FACE if vue == "F" else LIGNES_DOS
	var epais := maxf(1.0, k * .62)
	for l: Array in lignes:
		var brut: Array = l[0] if l.size() < 3 else bras(l[0])
		var force := float(l[1])
		var couleur := Color(Charte.IVOIRE, .09 + .17 * force)
		var sur_axe := brut.all(func(p: Vector2) -> bool: return absf(p.x) < .01)
		for cote in ([1] if sur_axe else [1, -1]):
			var courbe := lisse(brut if cote == 1 else miroir(brut), false, 6)
			var ecran := PackedVector2Array()
			for p: Vector2 in courbe: ecran.append(vers_cadre(p))
			draw_polyline(ecran, couleur, epais * (.8 + .4 * force), true)
	var bord := pts.duplicate()
	bord.append(pts[0])
	draw_polyline(bord, Color(Charte.IVOIRE, .46), maxf(1.2, k * .85), true)
