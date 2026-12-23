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
	Vector2(26.4, 34.5), Vector2(27.6, 39), Vector2(26.6, 45), Vector2(24.4, 47.5), Vector2(23, 51.5), Vector2(20.4, 57),
	Vector2(18.4, 61),
	# Cou de rugbyman, trapèzes hauts et pentus.
	Vector2(21.6, 64.5), Vector2(26, 68.5), Vector2(33, 72.5), Vector2(41, 76.5), Vector2(53, 80.5),
	# Deltoïde massif.
	Vector2(63, 84), Vector2(70.5, 90), Vector2(75, 99), Vector2(76.4, 110),
	# Bras : biceps, coude, avant-bras.
	Vector2(77.6, 122), Vector2(79.4, 136), Vector2(80.4, 150), Vector2(79.6, 163), Vector2(79.6, 175),
	Vector2(82.6, 189), Vector2(84, 203), Vector2(83.4, 217), Vector2(81, 229),
	# Main (paume vers la cuisse).
	Vector2(83, 240), Vector2(85.4, 252), Vector2(86, 264), Vector2(84.6, 274), Vector2(81.4, 281.5), Vector2(77, 284),
	Vector2(73, 281), Vector2(71, 272), Vector2(70.6, 262), Vector2(68.6, 254), Vector2(69, 245), Vector2(70, 236),
	# Face interne de l'avant-bras et du bras, aisselle.
	Vector2(69, 219), Vector2(66.6, 203), Vector2(63.6, 189), Vector2(62, 175), Vector2(60.8, 163),
	Vector2(59.8, 149), Vector2(59.2, 136), Vector2(59, 127), Vector2(56.6, 120),
	# Flanc : grand dorsal large, taille droite et pleine, hanches plus étroites que les épaules.
	Vector2(55.6, 128), Vector2(55, 140), Vector2(54, 153), Vector2(52.8, 166), Vector2(51.8, 180), Vector2(51.4, 194),
	Vector2(51.4, 208), Vector2(51.8, 222), Vector2(52.4, 236),
	# Cuisse massive, genou.
	Vector2(54, 250), Vector2(55.4, 266), Vector2(55, 284), Vector2(53, 302), Vector2(49.6, 319), Vector2(46, 334),
	Vector2(43.6, 345), Vector2(43.2, 356),
	# Mollet épais, cheville, pied.
	Vector2(47, 368), Vector2(49.6, 381), Vector2(48.6, 396), Vector2(42.6, 412), Vector2(37, 428), Vector2(32.6, 441),
	Vector2(31.4, 451), Vector2(33.4, 459), Vector2(35.6, 467), Vector2(34.6, 474), Vector2(29.4, 477.5), Vector2(21, 478.5),
	Vector2(14, 477.4), Vector2(11, 472.6),
	# Face interne : cheville, mollet, genou, cuisse, entrejambe.
	Vector2(11.8, 462), Vector2(12.6, 452), Vector2(12.6, 441), Vector2(12.8, 427), Vector2(13.4, 412), Vector2(13.4, 398),
	Vector2(12.8, 386), Vector2(12.4, 373), Vector2(12.2, 361), Vector2(11.8, 349), Vector2(11.2, 338), Vector2(8.2, 320),
	Vector2(4.2, 300), Vector2(2.2, 281), Vector2(1.2, 267), Vector2(0.8, 261), Vector2(0, 259),
]

## Lignes des muscles (côté droit de l'image, recopiées en miroir ; une ligne sur l'axe n'est tracée qu'une fois).
## [points, force(, bras)] : force 1 = ligne principale, 0.6 = détail ; `bras` : suit l'écart des bras.
const LIGNES_FACE := [
	[[Vector2(7, 62), Vector2(10, 70), Vector2(12, 77)], 0.8],                                     # sterno-cléido-mastoïdien
	[[Vector2(4, 79), Vector2(18, 79.5), Vector2(34, 81.5), Vector2(50, 85), Vector2(61, 89)], 0.9],  # clavicule
	[[Vector2(0, 84), Vector2(0, 126)], 0.6],                                                      # sternum
	[[Vector2(2, 92), Vector2(3, 110), Vector2(10, 123), Vector2(26, 129), Vector2(42, 127), Vector2(53, 118), Vector2(59, 104)], 1.0],  # pectoral
	[[Vector2(59.5, 90), Vector2(63, 104), Vector2(66.5, 118), Vector2(69.5, 128)], 0.8, true],     # deltoïde / biceps
	[[Vector2(66, 136), Vector2(71, 150), Vector2(72, 161)], 0.55, true],                          # biceps
	[[Vector2(66, 168), Vector2(72, 171)], 0.6, true],                                             # pli du coude
	[[Vector2(74, 183), Vector2(76.5, 198), Vector2(78, 214)], 0.55, true],                        # avant-bras
	[[Vector2(0, 131), Vector2(0, 210)], 0.7],                                                     # ligne blanche
	[[Vector2(21, 132), Vector2(24, 150), Vector2(24.5, 170), Vector2(23.5, 190), Vector2(19, 206), Vector2(10, 218)], 0.85],  # grand droit
	[[Vector2(1.5, 147), Vector2(11, 145.5), Vector2(23, 147)], 0.6],
	[[Vector2(1.5, 165), Vector2(12, 163.5), Vector2(24, 165.5)], 0.6],
	[[Vector2(1.5, 183), Vector2(12, 181.5), Vector2(23.5, 183.5)], 0.55],
	[[Vector2(-1.2, 198), Vector2(0, 201), Vector2(1.2, 198)], 0.6],                                # nombril
	[[Vector2(42, 136), Vector2(47, 148), Vector2(48.5, 162)], 0.5],                               # dentelé
	[[Vector2(49, 196), Vector2(41, 215), Vector2(27, 234), Vector2(11, 250), Vector2(3, 257)], 0.9],  # pli de l'aine
	[[Vector2(49, 240), Vector2(38, 264), Vector2(27, 290), Vector2(17, 318), Vector2(15, 337)], 0.6],  # couturier
	[[Vector2(50, 264), Vector2(46, 292), Vector2(40, 318), Vector2(35, 334)], 0.65],              # vaste externe
	[[Vector2(31, 270), Vector2(30, 298), Vector2(29.5, 323)], 0.45],                              # droit fémoral
	[[Vector2(11.5, 306), Vector2(17, 323), Vector2(22, 336), Vector2(18.5, 341)], 0.65],          # vaste interne
	[[Vector2(28, 336.5), Vector2(33.5, 339), Vector2(35.5, 346), Vector2(33, 353), Vector2(28, 355.5), Vector2(23, 353), Vector2(21, 346), Vector2(23, 339), Vector2(28, 336.5)], 0.75],  # rotule
	[[Vector2(27, 362), Vector2(26, 385), Vector2(24.5, 410), Vector2(22, 437)], 0.55],            # tibia
	[[Vector2(38, 366), Vector2(41, 384), Vector2(37, 404)], 0.45],                                # jambier
	[[Vector2(14, 372), Vector2(17, 388), Vector2(17.5, 402)], 0.5],                               # mollet (face)
	[[Vector2(20, 451), Vector2(26, 453)], 0.5],                                                   # malléole
	[[Vector2(77.5, 266), Vector2(77, 281)], 0.45, true], [[Vector2(81.5, 264), Vector2(82, 277)], 0.4, true],  # doigts
]
const LIGNES_DOS := [
	[[Vector2(0, 70), Vector2(0, 228)], 0.75],                                                     # colonne
	[[Vector2(12, 62), Vector2(16, 70)], 0.6],                                                     # nuque
	[[Vector2(-15, 56), Vector2(-7.5, 58.5), Vector2(0, 59), Vector2(7.5, 58.5), Vector2(15, 56)], 0.5],  # cheveux
	[[Vector2(57, 87), Vector2(42, 96), Vector2(26, 108), Vector2(12, 126), Vector2(0, 146)], 0.9],  # trapèze
	[[Vector2(17, 96), Vector2(34, 93), Vector2(46, 98), Vector2(48, 110), Vector2(37, 129), Vector2(25, 134), Vector2(18, 120), Vector2(17, 96)], 0.6],  # omoplate
	[[Vector2(59, 89), Vector2(64, 104), Vector2(68, 118), Vector2(70.5, 128)], 0.85, true],        # deltoïde postérieur
	[[Vector2(67, 134), Vector2(69, 150), Vector2(68, 164)], 0.55, true],                          # triceps
	[[Vector2(69, 170), Vector2(71, 175), Vector2(70, 180)], 0.6, true],                           # coude
	[[Vector2(75, 186), Vector2(77, 202), Vector2(78.5, 216)], 0.5, true],                         # avant-bras
	[[Vector2(55, 130), Vector2(45, 153), Vector2(30, 180), Vector2(14, 199), Vector2(4, 207)], 0.85],  # grand dorsal
	[[Vector2(8, 212), Vector2(9.5, 216)], 0.5],                                                   # fossettes
	[[Vector2(50, 213), Vector2(33, 218), Vector2(16, 224), Vector2(2, 230)], 0.6],                # crête iliaque
	[[Vector2(0, 230), Vector2(0, 259)], 0.85],                                                    # sillon fessier
	[[Vector2(50, 228), Vector2(52, 245), Vector2(48, 261), Vector2(34, 268), Vector2(18, 267), Vector2(3, 261)], 0.95],  # fessier
	[[Vector2(29, 273), Vector2(30, 299), Vector2(31.5, 325), Vector2(32, 341)], 0.6],             # ischios
	[[Vector2(13, 277), Vector2(16, 305), Vector2(20, 329), Vector2(23, 343)], 0.55],
	[[Vector2(16, 349), Vector2(28, 351.5), Vector2(40, 349)], 0.7],                               # creux poplité
	[[Vector2(44, 361), Vector2(45, 382), Vector2(38.5, 403), Vector2(31, 415)], 0.7],             # jumeaux
	[[Vector2(15, 362), Vector2(17, 384), Vector2(24, 403), Vector2(28.5, 415)], 0.7],
	[[Vector2(29.5, 362), Vector2(29.5, 399)], 0.45],
	[[Vector2(28.5, 417), Vector2(25, 439), Vector2(22.5, 456)], 0.65],                            # tendon d'Achille
]

## Point de chaque zone [vue F, vue B] sur le côté droit de l'image (x >= 0). De face, la droite du joueur est à
## gauche de l'image (x négatif) ; de dos, à droite.
const POINTS := {
	"commotion": {"F": Vector2(0, 26), "B": Vector2(0, 26)},
	"cou": {"F": Vector2(0, 69), "B": Vector2(0, 68)},
	"epaule": {"F": Vector2(64, 96), "B": Vector2(64, 98)},
	"cotes": {"F": Vector2(40, 143)},
	"contusion": {"F": Vector2(33, 280)},
	"ischios": {"B": Vector2(27, 300)},
	"genou": {"F": Vector2(28, 346)},
	"croises": {"F": Vector2(28, 346), "B": Vector2(28, 350)},
	"mollet": {"B": Vector2(30, 386)},
	"cheville": {"F": Vector2(21, 452), "B": Vector2(21, 448)},
	# Types de la marque « nomsBlessures » (22/12/2026) ; ceux placés comme un type d'avant sont dans MEME_POINT.
	"machoire": {"F": Vector2(0, 50)},
	"clavicule": {"F": Vector2(32, 81)},
	"pectoral": {"F": Vector2(30, 108)},
	"dos": {"B": Vector2(0, 190)},
	"avant_bras": {"F": Vector2(74, 200), "B": Vector2(74, 200)},
	"main": {"F": Vector2(78, 262), "B": Vector2(78, 262)},
	"pubalgie": {"F": Vector2(0, 244)},
	"adducteurs": {"F": Vector2(13, 286)},
	"perone": {"F": Vector2(30, 398)},
	"achille": {"B": Vector2(25, 438)},
	"pied": {"F": Vector2(23, 468)},
}
const MEME_POINT := {"cervicales": "cou", "acromio": "epaule", "epaule_luxation": "epaule", "cotes_fracture": "cotes", "quadriceps": "contusion",
	"ischios_grave": "ischios", "ischios_rupture": "ischios", "genou_grave": "genou", "menisque": "genou", "rotulien": "genou",
	"mollet_grave": "mollet", "cheville_grave": "cheville", "cheville_fracture": "cheville", "tibia": "perone"}

## Vues où la zone se voit ("F", "B", "FB") ; "" pour un type sans zone connue.
static func vues(type: String) -> String:
	var p: Dictionary = POINTS.get(str(MEME_POINT.get(type, type)), {})
	return ("F" if p.has("F") else "") + ("B" if p.has("B") else "")

## Point de la zone dans le repère du corps, ou null si la vue ne la montre pas. `droite` : côté droit du joueur.
static func point(type: String, vue: String, droite: bool, cote: bool) -> Variant:
	var p: Dictionary = POINTS.get(str(MEME_POINT.get(type, type)), {})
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
	var debut := DEMI_CONTOUR.find(Vector2(76.4, 110))
	var fin := DEMI_CONTOUR.find(Vector2(56.6, 120))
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
