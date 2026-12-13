extends Control
## Carte du monde en points, déplaçable (glisser), zoomable (molette, double clic, boutons + / −), recentrage et
## mini-carte. Traduction de captures/melanges-20261207/carte-points.js (maquettes validées par Léo le 07/12/2026) :
## mêmes tracés des terres et des pays du rugby, même projection de Miller, aucune donnée externe ni téléchargement.
## Servira à Formation › Centres (centre_centres.gd), Formation › Filières et Carrière › Mobilité.
##
## API (coordonnées publiques en unités du gabarit, comme D.place ; la carte peint elle-même à la densité C.density)
##   var carte := CartePoints.creer(parent, Rect2(x, y, l, h), {options})   # pose la carte ; elle démarre seule
##   options :
##     pas, rayon        espacement et rayon des points (unités ; planchers 7 px et 2 px)
##     teintes           { code pays : Color (alpha compris) } ; codes : en wa sc ie fr it pt ge jp za nz au
##     teintes_fn        Callable() -> même dictionnaire, relu à chaque peinture (prioritaire sur teintes)
##     vue               Callable(carte) -> {x, y, k} : caméra du démarrage et du bouton recentrer (défaut : monde entier)
##     boutons           false pour retirer + / − / recentrer (défaut : présents, en haut à droite)
##     mini              Vector2 taille de la mini-carte (unités) en bas à gauche, ou absente
##     deplacable        false : carte figée (encart d'un pays lointain : une seconde carte, petite, sans commandes)
##   signaux :
##     clic(id)          clic (sans glisser) sur l'ancre ou l'étiquette d'un repère
##     peinte            après chaque peinture (caméra changée) : recalculer ce qui dépend de la vue
##   repères (pastilles de pays, marqueurs à blason, cartes ancrées) :
##     carte.repere(id, lon, lat, ancre, etiquette = null, {couleur, rayon, pref, bord, au_bord})
##       ancre : Control centré sur le point (pastille, blason…) ; etiquette : Control posé autour, sans chevauchement
##       (ni avec les autres étiquettes, ni avec les commandes et les gardes), relié à l'ancre par un trait pointillé
##       `couleur` dès qu'il s'en écarte ; `rayon` : rayon de l'ancre (unités) ; `pref` : [[angle°, distance], …]
##       essayés d'abord ; `bord` : hors de la vue, l'étiquette reste au bord (ancre cachée) ; `au_bord` :
##       Callable(dedans: bool) appelé à chaque peinture (restyler l'étiquette). Les repères sont peints dans l'ordre
##       d'ajout (le premier a la priorité de placement) ; carte.ordre(ids) change cet ordre.
##     carte.vider()     retire tous les repères ; carte.garde(control) : zone posée sur la carte que les étiquettes évitent
##   caméra :
##     carte.pos(lon, lat) -> Vector2 (unités, dans la carte) ; carte.cadre(points lon/lat, marges {l, r, t, b}) -> caméra
##     carte.camera_sur(lon, lat, k = actuel) ; carte.placer_camera(cam) ; carte.voler_vers(cam, duree = .48)
##     carte.zoomer(facteur, point) ; carte.recentrer() ; carte.dedans(lon, lat, marge) ; carte.rafraichir()
##     carte.cam = {x, y, k} (x = longitude, y = latitude projetée « my », k = unités par degré)
##   statique : CartePoints.my(lat) (projection) et CartePoints.lire(lon, lat) (0 mer, 1 terre, 2+ pays du rugby)
signal clic(id: String)
signal peinte

const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")

# --- Tracés (lon,lat), repris tels quels de carte-points.js -----------------------------------------------------------
const TERRES := [
	"-9.5,38.7 -8.9,37 -7.4,37.2 -6.3,36.5 -5.4,36.1 -4.4,36.7 -2.2,36.7 -.7,37.6 .2,38.8 -.3,39.5 .9,41 2.2,41.4 3.2,42.3 3.1,43 4,43.5 4.8,43.4 5.9,43.1 6.9,43.5 7.5,43.8 8.9,44.4 10,44 10.5,42.9 11.7,42.3 12.6,41.4 14,40.8 15,40.2 15.6,40 16.1,39 15.7,38 16.1,37.9 17.1,39 16.6,39.7 17.2,40.5 18.4,39.8 18.5,40.2 17,41 16,41.9 14.7,42.2 13.9,42.9 13.5,43.6 12.3,44.5 12.3,45.4 13.7,45.7 14.5,45.1 15.2,44.2 17,43 18.5,42.4 19.5,41.8 19.4,40.4 20.7,39 21.1,38.3 21.7,36.8 22.5,36.4 23.2,36.4 23.1,37.5 24,37.7 23,38.9 22.6,40.5 23.7,40.2 24.4,40.9 26,40.8 26.7,40.4 28.6,41.3 28,41.9 27.9,43.2 28.7,44.2 29.7,45.2 30.8,46.5 32.5,46.4 33.5,45.9 32.5,45.3 33.5,44.5 35,45 36.6,45.4 35,45.9 35.5,46.5 37,46.9 39,47.2 38,46 37.4,45.3 39,44.1 41,43.2 41.6,41.6 39.7,41 36,41.7 33,42 31,41.3 29.2,41.2 27,40.4 26.2,40 26.8,38.4 27.4,37 29,36.6 30.7,36.2 32,36.1 34,36.4 36,36.6 35.8,35.5 34.9,33 34.2,31.3 34.9,29.5 36,27.5 39,22 42.5,16.5 43.3,12.7 45,12.8 52,16 55.5,17.5 59.8,22.5 56.5,24 56.3,26.2 54,24.2 51.6,25.9 50,26.5 48.5,29.9 50,30 51,28 54,26.6 57,27.1 61.5,25.2 66.5,25.4 68,23.6 70,22.4 72.7,21 72.8,19 74,15 75.5,11.8 77.5,8.1 79.9,10.3 80.3,13.3 82.3,16.5 86.5,20 89,22 91.5,22.5 94,19 94.3,16 97.6,16.5 98.6,12 98.3,8 100.3,6 101.3,2.8 103.5,1.3 104.2,2.5 103,5.5 100.9,7 99.9,9.5 99.9,12.5 100.9,13.5 102.9,11.6 104.8,8.7 106.8,10.4 109.2,11.7 109,15 106.5,18 105.9,19.9 108,21.5 110.4,21.4 113.5,22.4 116.8,23.4 120,26 121.9,29.9 121,32 119.2,35 122.5,37 121,37.7 118,38 117.7,39 121.5,39 121.2,40.8 124.3,39.9 125,38 126.5,36.5 126.3,34.5 129.3,35.2 129.4,37 127.5,39.8 130,42.2 133,42.7 135.5,43.5 140.2,48.5 141,53 137,54 143,59 150,59.5 155,59 156,51 160,53 163,58 170,60 179,62.5 190,66 184,69 170,70 160,69.5 150,71 140,73 130,71 113,74 105,77 90,75.5 80,73 73,72 68,69 60,69 53,68.5 44,68 41,66.5 40,64.5 37,64 33,66.5 41,67.5 33,69.5 28,71 20,70 15,68 12,65 5,62 5,59 7,58 11,59 12.8,56 14.3,55.5 16.5,56.5 18.7,60 17,61.5 21.5,63.5 25,65.7 22,63 21.5,60.7 25,60.2 30,60 24,59.4 23.5,57 21,56.8 21,55 18.5,54.8 14,54 11,54 10,54.8 10.6,57.6 8.2,56.8 8.6,55 8.8,54 7,53.6 4.7,53 3.6,51.5 2.5,51.1 1.6,50.9 1.4,50.1 .1,49.5 -1.1,49.4 -1.9,49.7 -1.6,48.7 -2.5,48.5 -4.7,48.6 -4.3,47.8 -2.5,47.3 -2.1,46.8 -1.1,46.2 -1.2,44.7 -1.8,43.4 -3.8,43.5 -8,43.7 -9.3,43 -8.9,41.9 -8.7,40.6",
	"-5.9,35.8 -2,35.1 3,36.8 10,37.2 11,36.8 10,34 15,32.4 19,30.3 20.1,32.1 25,31.6 32,31.2 32.5,30 34,27 37,22 39.5,15.5 43.2,11.5 44,10.4 51.3,11.8 49,8 44,1 40,-3 39,-7 40.5,-10.5 40.6,-15 35,-20 35.5,-24 32.9,-26 32,-29 28,-33 25.6,-34 20,-34.8 18.4,-34.2 17.8,-31 15,-27 14,-22 11.7,-17 13.5,-12 12,-5 9,-1 9.5,3 8,4.5 4,6.4 -2,5 -8,4.4 -13,8.5 -17.5,14.7 -16,18 -17,21 -14.5,26 -10,29.5 -9.8,32 -6.8,34",
	"49.3,-12 50.5,-15.5 47,-25 44,-24 43.5,-21 44.5,-16 47,-14.5",
	"-168,66 -164,60 -158,58 -152,59 -145,60.5 -135,58 -130,55 -124,49 -124.5,42 -122,37 -117,32.5 -110,23 -109.5,23.5 -114.7,31.7 -112,29 -109,25.5 -105.5,20 -97,16 -92,14.5 -87,13 -85.5,10 -81,7.5 -77.5,8 -82,9.5 -83.5,11 -83,15 -88,16 -87.5,21.5 -90.5,21 -91,18.5 -95,18.7 -97.5,22 -97,28 -94,29.5 -89,30 -84,30 -82.8,28 -81,25 -80,27 -81.5,31 -76,35 -74,39.5 -70,41.5 -70,43.5 -66,45 -60,46 -65,48 -57,52 -56,54 -62,57 -64.5,60 -70,59 -78,62.5 -77,56 -82,52 -82,55 -92,57 -95,59 -88,64 -86,66.5 -81,68 -85,70 -95,68 -110,68 -125,70 -141,70 -156,71 -166,68",
	"-77.5,8 -72,12 -64,10.5 -60,8.5 -52,5 -50,0 -44,-2.5 -35,-5.5 -39,-13 -41,-22 -48,-25.5 -48.8,-28.5 -53.5,-34 -57,-35 -57,-38 -62,-39 -65,-43 -65.5,-47 -69,-51 -68.5,-55 -72,-54 -75.5,-50 -73,-44 -73.5,-37 -71.5,-30 -70.3,-18.4 -76,-14 -81,-6 -80,-2 -79,1.5 -78,4",
	"-73,78 -60,82 -30,83 -20,80 -20,70 -32,68 -43,60 -50,63 -54,67 -55,70 -60,76",
	"-80,73 -68,70 -62,66 -70,63 -78,65 -75,68 -88,71", "-90,76 -62,82 -80,83 -95,80", "-118,71 -105,73 -100,69 -115,69",
	"-85,22 -80,23.2 -74,20.2 -78,20.7", "-74.5,18.5 -71,19.8 -68.4,18.5 -71.5,17.8",
	"-24,65.5 -22,66.4 -16,66.5 -13.5,65 -18,63.4 -22,63.8", "11,79 20,80.5 27,80 17,76.7", "52,71 60,75 68,77 57,73 55,70.5",
	"142,46 143.5,46.5 142.7,49 144.5,49 142.8,54.3 141.9,53 142.2,50", "121,25.3 122,25 120.9,22 120.1,23",
	"120.2,18.5 122.2,18.4 122,16 124,13 120.8,13.8 120,16.2", "122,7 126.5,9 125.5,5.7", "122,11 125,11.5 123,9", "80,9.8 81.9,7 80.5,6 79.8,8",
	"95.3,5.6 99,3.5 103.5,0 106,-3 105.8,-5.8 102,-4 98,2", "105.2,-6 108,-6.4 112.5,-6.9 114.5,-8.2 110,-8.1 106,-7.4",
	"109,1.5 113,3 116.8,7 119,5 117.5,1 116,-3.8 110,-2.9 109,0", "119.5,.8 125,1.6 121,-.5 123,-1 122.5,-5 121,-2.6 120.5,-5.5 119.4,-5.4 119.8,0",
	"131,-1 134,-1 138,-1.6 145,-4 147.8,-7 150.8,-10.5 146,-8 143,-9 141,-9 138,-8 138,-5.5 132,-3",
	"164,-20 167,-22.3 165,-21.8", "177,-17.5 179,-17.2 178.6,-18.3 177.4,-18.2",
	"9.4,43 9.5,42 9.2,41.4 8.6,42 8.6,42.4", "8.4,41 9.8,40.9 9.6,39.1 8.5,38.9", "12.4,37.9 15.6,38.3 15.1,36.7 12.9,37.6",
]
const EAUX := ["47,45 50,47 53,46.5 51,45 52,42 54,41 53.8,37.5 51,36.7 49,37.6 49.8,40.5 47.5,43"]
## Pays du rugby, teintés à la demande (ordre = valeurs 2.. du masque).
const PAYS := {
	"en": ["-5.7,50.1 -4.2,50.3 -3.4,50.4 -2,50.6 -1,50.8 .3,50.8 1.4,51.15 1.4,51.4 .6,51.5 1,51.8 1.75,52.5 1.3,52.95 .4,53 .1,53 .3,53.4 .1,53.6 -.2,54.15 -1.2,54.6 -1.6,55.6 -2,55.8 -3,55 -3.6,54.9 -3.6,54.5 -2.9,54.1 -3.1,53.4 -3,53.2 -2.7,52.9 -3.1,52.3 -2.7,51.6 -3,51.5 -4.2,51.2 -4.6,50.95"],
	"wa": ["-3,53.2 -3.8,53.3 -4.6,53.4 -4.3,53 -4.8,52.8 -4.1,52.5 -4.8,52.1 -5.3,51.9 -4.9,51.6 -4,51.6 -3.2,51.4 -2.7,51.6 -3.1,52.3 -2.7,52.9"],
	"sc": ["-2,55.8 -2.6,56 -3.4,56 -2.6,56.3 -2.4,56.8 -1.8,57.5 -2,57.7 -4,57.6 -3.1,58.6 -5,58.6 -5.8,57.8 -5.6,57.1 -6.2,56.7 -5.5,56.2 -5.8,55.3 -5.2,55.9 -4.7,55.5 -5.1,54.7 -3.6,54.9 -3,55", "-7.5,57 -6.2,57.6 -6.3,58.4 -7.2,57.9"],
	"ie": ["-6,52.2 -6.1,53.3 -6,54 -5.5,54.4 -6.2,55.2 -7.4,55.3 -8.5,55 -8.2,54.5 -10,54.2 -9.8,53.4 -9,53.1 -10,52.2 -10.2,51.8 -9.5,51.5 -8,51.8 -7,52.1"],
	"fr": ["2.5,51.1 1.6,50.9 1.4,50.1 .1,49.5 -1.1,49.4 -1.9,49.7 -1.6,48.7 -2.5,48.5 -4.7,48.6 -4.3,47.8 -2.5,47.3 -2.1,46.8 -1.1,46.2 -1.2,44.7 -1.8,43.4 -.7,42.9 .7,42.7 2,42.4 3.2,42.4 3.1,43 4,43.5 4.8,43.4 5.9,43.1 6.9,43.5 7.5,43.8 6.9,44.4 7.1,45.2 6.8,45.9 6,46.2 7,47.4 7.6,47.6 8.2,49 6.4,49.5 4.9,49.8 4.1,50.3 3.1,50.8", "9.4,43 9.5,42 9.2,41.4 8.6,42 8.6,42.4"],
	"it": ["7.5,43.8 8.9,44.4 10,44 10.5,42.9 11.7,42.3 12.6,41.4 14,40.8 15,40.2 15.6,40 16.1,39 15.7,38 16.1,37.9 17.1,39 16.6,39.7 17.2,40.5 18.4,39.8 18.5,40.2 17,41 16,41.9 14.7,42.2 13.9,42.9 13.5,43.6 12.3,44.5 12.3,45.4 13.7,45.7 13.7,46.5 12,47 10,46.8 8.4,46.4 6.9,45.9 7.1,45.2 6.9,44.4", "8.4,41 9.8,40.9 9.6,39.1 8.5,38.9", "12.4,37.9 15.6,38.3 15.1,36.7 12.9,37.6"],
	"pt": ["-8.9,41.9 -8.7,40.6 -9.5,38.7 -8.9,37 -7.4,37.2 -7.1,39 -7,41 -6.2,41.6 -8.2,42.1"],
	"ge": ["40,43.4 42.8,43.2 44.8,42.7 46.4,41.9 46.7,41.2 45,41.3 43,41.1 41.5,41.5 41.7,42.2 41.2,42.8"],
	"jp": ["130.9,34 132,34.9 133,35.5 135.2,35.5 136,36.2 136.7,37.4 137.3,37.4 137.1,36.8 138.5,37.4 139.4,38.2 140,39.2 139.8,40.4 140.3,41.2 141.4,41.4 142,39.6 141.5,38.4 141,38.2 141,37 140.8,35.7 139.9,34.9 139.8,35.6 139,35.1 138.8,34.6 138.2,34.6 137,34.6 136.9,34.9 136.5,34.2 135.8,33.5 135.2,34 135.4,34.7 134,34.7 132.5,34.3 131,33.9",
		"132,33.4 133,34.1 134.6,34.3 134.7,33.8 134.2,33.3 133,32.8 132.5,32.9", "129.7,33.3 130.4,33.6 131.2,33.7 132,33 131.4,31.4 130.7,31 130.2,31.3 130.2,32 129.7,32.7",
		"140,41.8 141,41.8 141.2,42.6 143.2,42 145.8,43.4 145,44.2 141.9,45.5 141.6,44.3 141.4,43.2 140.4,43.3 139.8,42.3"],
	"za": ["16.5,-28.6 17.8,-31 18.4,-34.2 20,-34.8 25.6,-34 28,-33 32,-29 32.9,-26.9 31,-22.3 29,-22.2 25.5,-25.7 20,-24.8 20,-28.4"],
	"nz": ["172.7,-34.4 174.8,-36.5 176,-37.6 178.5,-37.7 177,-39.5 175.5,-41.6 174.6,-41.3 175.2,-40 173.8,-39.5 174.6,-38.5 174.2,-37", "172.7,-40.5 174.2,-41.5 173,-43 172.7,-43.8 171,-44.5 170,-46 168,-46.6 166.5,-45.8 168,-44 171,-42"],
	"au": ["113.2,-22 114,-26 115,-34 118,-35 123.5,-34 129,-31.7 134,-32.5 135.5,-35 137.8,-33 138,-35.5 140,-37.5 144,-38.5 146.5,-39 150,-37.5 151.3,-33.8 153.5,-28 153,-25 149,-21 146,-19 145.4,-15 143.5,-14 142.5,-10.7 141.6,-13 141,-17 139.5,-17.5 135.5,-15 136.8,-12 132,-11.3 130,-13 129,-15 126,-14 122.2,-17 121,-19.5 116,-20.5", "144.7,-40.7 148.3,-40.9 147.8,-43.2 146,-43.6"],
}
const IDS := ["en", "wa", "sc", "ie", "fr", "it", "pt", "ge", "jp", "za", "nz", "au"]

## Masque raster (1/10 de degré) : 0 mer, 1 terre, 2+ pays. Calculé une fois par partie (≈ 0,1 s).
const R := 10
const LON0 := -170.0
const LON1 := 192.0
const LAT0 := 80.0
const LAT1 := -57.0
const MW := 3620
const MH := 1370
const KMAX := 120.0
const SOL := Color(182.0 / 255.0, 214.0 / 255.0, 182.0 / 255.0, .27)
const FOND := Color("0d1a1c")
static var _masque := PackedByteArray()

static func _poly(s: String) -> PackedVector2Array:
	var p := PackedVector2Array()
	for paire: String in s.split(" ", false):
		var xy := paire.split(",")
		p.append(Vector2(float(xy[0]), float(xy[1])))
	return p

## Remplissage par balayage : chaque arête ne visite que les lignes qu'elle traverse.
static func _remplir(img: Image, poly: PackedVector2Array, val: int) -> void:
	var lignes := {}
	var n := poly.size()
	for a in n:
		var p1 := poly[a]
		var p2 := poly[(a + n - 1) % n]
		if p1.y == p2.y: continue
		var j0 := maxi(0, floori((LAT0 - maxf(p1.y, p2.y)) * R - .5))
		var j1 := mini(MH - 1, ceili((LAT0 - minf(p1.y, p2.y)) * R))
		for j in range(j0, j1 + 1):
			var lat := LAT0 - (j + .5) / R
			if (p1.y > lat) == (p2.y > lat): continue
			if not lignes.has(j): lignes[j] = []
			(lignes[j] as Array).append(p1.x + (lat - p1.y) / (p2.y - p1.y) * (p2.x - p1.x))
	var teinte := Color(val / 255.0, 0, 0)
	for j: int in lignes:
		var xs: Array = lignes[j]
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var i0 := maxi(0, roundi((float(xs[k]) - LON0) * R))
			var i1 := mini(MW, roundi((float(xs[k + 1]) - LON0) * R))
			if i1 > i0: img.fill_rect(Rect2i(i0, j, i1 - i0, 1), teinte)

static func _preparer() -> void:
	if not _masque.is_empty(): return
	var img := Image.create_empty(MW, MH, false, Image.FORMAT_R8)
	img.fill(Color(0, 0, 0))
	for s: String in TERRES: _remplir(img, _poly(s), 1)
	for s: String in EAUX: _remplir(img, _poly(s), 0)
	for n in IDS.size():
		for s: String in PAYS[IDS[n]]: _remplir(img, _poly(s), n + 2)
	_masque = img.get_data()

## Valeur du masque : 0 mer, 1 terre, 2.. pays du rugby (IDS[v - 2]).
static func lire(lon: float, lat: float) -> int:
	_preparer()
	var i := floori((lon - LON0) * R)
	var j := floori((LAT0 - lat) * R)
	if i < 0 or j < 0 or i >= MW or j >= MH: return 0
	return _masque[j * MW + i]

## Projection de Miller en « degrés écran ».
static func my(lat: float) -> float:
	return 1.25 * log(tan(PI / 4.0 + .4 * deg_to_rad(lat))) / (PI / 180.0)

static func invy(y: float) -> float:
	return rad_to_deg(2.5 * atan(exp(.8 * deg_to_rad(y))) - 5.0 * PI / 8.0)

static func _ya() -> float: return my(LAT1)
static func _yb() -> float: return my(LAT0)

# --- Instance ---------------------------------------------------------------------------------------------------------
var o: Dictionary = {}
var cam := {"x": 0.0, "y": 0.0, "k": 5.0}
var calque: Control
var _reperes: Array = []           # [{id, lon, lat, ancre, etiquette, couleur, rayon, pref, bord, au_bord}]
var _gardes: Array[Control] = []
var _memo := {}
var _traits: Array = []           # [[a, b, couleur]] en unités
var _tween: Tween
var _dep: Dictionary = {}
var _mini: Control
var _boutons: Control
var _pret := false

## Pose une carte dans `parent` sur `zone` (unités) ; elle démarre quand elle a sa taille.
static func creer(parent: Control, zone: Rect2, options: Dictionary = {}) -> Control:
	var carte = load("res://ui/carte_points.gd").new()
	carte.name = str(options.get("nom", "CartePoints"))
	carte.o = options
	parent.add_child(carte)
	carte.position = zone.position * C.density
	carte.size = zone.size * C.density
	carte._monter()
	return carte

func _d() -> float: return maxf(C.density, .01)
func largeur() -> float: return size.x / _d()
func hauteur() -> float: return size.y / _d()

func _monter() -> void:
	_preparer()
	clip_contents = true
	focus_mode = Control.FOCUS_ALL if o.get("deplacable", true) else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if o.get("deplacable", true) else Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_DRAG if o.get("deplacable", true) else Control.CURSOR_POINTING_HAND
	calque = Control.new()
	calque.name = "Calque"
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(calque)
	calque.set_anchors_preset(Control.PRESET_FULL_RECT)
	if o.get("deplacable", true) and o.get("boutons", true): _poser_boutons()
	if o.get("mini") is Vector2: _poser_mini(o.mini)
	cam = _borner(_vue())
	_pret = true
	rafraichir()

func _vue() -> Dictionary:
	var v: Variant = o.get("vue")
	if v is Callable and (v as Callable).is_valid(): return (v as Callable).call(self)
	return {"x": (LON0 + LON1) / 2.0, "y": (_ya() + _yb()) / 2.0, "k": _kmin()}

func _kmin() -> float: return maxf(largeur() / (LON1 - LON0), hauteur() / (_yb() - _ya()))

func _borner(c: Dictionary) -> Dictionary:
	var k := clampf(float(c.get("k", cam.k)), _kmin(), KMAX)
	var w := largeur() / 2.0 / k
	var h := hauteur() / 2.0 / k
	return {"k": k, "x": clampf(float(c.get("x", cam.x)), LON0 + w, LON1 - w), "y": clampf(float(c.get("y", cam.y)), _ya() + h, _yb() - h)}

func pos(lon: float, lat: float) -> Vector2:
	return Vector2(largeur() / 2.0 + (lon - cam.x) * cam.k, hauteur() / 2.0 - (my(lat) - cam.y) * cam.k)

func dedans(lon: float, lat: float, marge: float = 0.0) -> bool:
	var p := pos(lon, lat)
	return p.x >= marge and p.y >= marge and p.x <= largeur() - marge and p.y <= hauteur() - marge

func camera_sur(lon: float, lat: float, k: float = -1.0) -> Dictionary:
	return {"x": lon, "y": my(lat), "k": cam.k if k <= 0.0 else k}

## Caméra qui cadre des points (Vector2 lon, lat) avec des marges en unités {l, r, t, b}.
func cadre(points: Array, m: Dictionary = {}) -> Dictionary:
	var l := float(m.get("l", 40))
	var r := float(m.get("r", 40))
	var t := float(m.get("t", 40))
	var b := float(m.get("b", 40))
	if points.is_empty(): return _vue()
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	var y1 := -INF
	for p: Vector2 in points:
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
		y0 = minf(y0, my(p.y))
		y1 = maxf(y1, my(p.y))
	var k := minf((largeur() - l - r) / maxf(1.0, x1 - x0), (hauteur() - t - b) / maxf(1.0, y1 - y0))
	k = clampf(k, _kmin(), KMAX)
	return {"k": k, "x": (x0 + x1) / 2.0 - (l - r) / 2.0 / k, "y": (y0 + y1) / 2.0 + (t - b) / 2.0 / k}

func placer_camera(c: Dictionary) -> void:
	var tout := cam.duplicate()
	tout.merge(c, true)
	cam = _borner(tout)
	rafraichir()

## Vol animé (doux, 0,48 s) ; `duree` ≤ 0 : saut immédiat.
func voler_vers(c: Dictionary, duree: float = .48) -> void:
	if _tween != null and _tween.is_valid(): _tween.kill()
	var tout := cam.duplicate()
	tout.merge(c, true)
	var a := cam.duplicate()
	var b := _borner(tout)
	if duree <= 0.0 or not is_inside_tree():
		cam = b
		rafraichir()
		return
	_tween = create_tween()
	_tween.tween_method(func(u: float):
		cam = {"x": lerpf(a.x, b.x, u), "y": lerpf(a.y, b.y, u), "k": a.k * pow(b.k / a.k, u)}
		rafraichir(), 0.0, 1.0, duree).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func recentrer() -> void: voler_vers(_vue())

func zoomer(f: float, point: Vector2 = Vector2(-1, -1)) -> void:
	if _tween != null and _tween.is_valid(): _tween.kill()
	if point.x < 0: point = Vector2(largeur(), hauteur()) / 2.0
	var k := clampf(cam.k * f, _kmin(), KMAX)
	var ux: float = cam.x + (point.x - largeur() / 2.0) / cam.k
	var uy: float = cam.y - (point.y - hauteur() / 2.0) / cam.k
	placer_camera({"k": k, "x": ux - (point.x - largeur() / 2.0) / k, "y": uy + (point.y - hauteur() / 2.0) / k})

func rafraichir() -> void:
	if not _pret: return
	_placer_reperes()
	queue_redraw()
	if _mini != null: _mini.queue_redraw()
	peinte.emit()

# --- Repères ------------------------------------------------------------------------------------------------------------
func repere(id: String, lon: float, lat: float, ancre: Control, etiquette: Control = null, options: Dictionary = {}) -> void:
	for n: Control in [ancre, etiquette]:
		if n == null: continue
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for f: Node in n.find_children("*", "Control", true, false): (f as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if n.get_parent() != calque:
			if n.get_parent() != null: n.get_parent().remove_child(n)
			calque.add_child(n)
	var r := {"id": id, "lon": lon, "lat": lat, "ancre": ancre, "etiquette": etiquette}
	r.merge(options)
	_reperes.append(r)
	rafraichir()

func ordre(ids: Array) -> void:
	var rang := {}
	for i in ids.size(): rang[str(ids[i])] = i
	_reperes.sort_custom(func(a: Dictionary, b: Dictionary): return int(rang.get(a.id, 999)) < int(rang.get(b.id, 999)))
	rafraichir()

func vider() -> void:
	for r: Dictionary in _reperes:
		for n: Variant in [r.ancre, r.etiquette]:
			if n is Control and is_instance_valid(n): (n as Control).queue_free()
	_reperes.clear()
	_memo.clear()
	rafraichir()

func garde(control: Control) -> void:
	_gardes.append(control)

func _rect_unites(n: Control) -> Rect2:
	return Rect2(n.position / _d(), n.size / _d())

func _obstacles() -> Array:
	var occ: Array = []
	for n: Control in ([_boutons, _mini] + _gardes):
		if n != null and is_instance_valid(n) and n.visible: occ.append({"r": _rect_unites(n), "de": ""})
	return occ

## Place les étiquettes sans chevauchement (port de CartePoints.placer) et mémorise le côté retenu.
func _placer_reperes() -> void:
	_traits.clear()
	var W := largeur()
	var H := hauteur()
	var occ := _obstacles()
	var items: Array = []
	for r: Dictionary in _reperes:
		var p := pos(r.lon, r.lat)
		var dedans_ := p.x > 8 and p.x < W - 8 and p.y > 8 and p.y < H - 8
		var ra := float(r.get("rayon", (r.ancre as Control).size.x / _d() / 2.0 if r.ancre != null else 0.0)) if dedans_ else 0.0
		var it := {"r": r, "x": clampf(p.x, 10, W - 10), "y": clampf(p.y, 10, H - 10), "ra": ra, "dedans": dedans_}
		items.append(it)
		occ.append({"r": Rect2(it.x - ra, it.y - ra, ra * 2, ra * 2), "de": r.id})
	const ANGLES := [0, 180, 90, 270, 35, 145, 325, 215, 65, 115, 295, 245, 15, 165, 345, 195]
	for it: Dictionary in items:
		var r: Dictionary = it.r
		var ancre: Control = r.ancre
		var visible_ := bool(it.dedans) or bool(r.get("bord", false))
		if ancre != null:
			ancre.visible = it.dedans
			ancre.position = (Vector2(it.x, it.y) * _d() - ancre.size / 2.0)
		if r.get("au_bord") is Callable: (r.au_bord as Callable).call(bool(it.dedans))
		var et: Control = r.etiquette
		if et == null: continue
		if not visible_:
			et.visible = false
			continue
		var w := et.size.x / _d()
		var h := et.size.y / _d()
		var cand: Array = []
		if _memo.has(r.id): cand.append(_memo[r.id])
		for c: Variant in r.get("pref", []): cand.append(c)
		for dist: float in [4.0, 14.0, 28.0, 46.0, 68.0, 94.0, 124.0, 160.0, 200.0]:
			for a: int in ANGLES: cand.append([a, dist])
		var trouve := false
		for c: Array in cand:
			var co := cos(deg_to_rad(float(c[0])))
			var si := -sin(deg_to_rad(float(c[0])))
			var px: float = it.x + co * (it.ra + float(c[1]))
			var py: float = it.y + si * (it.ra + float(c[1]))
			var boite := Rect2(px - w / 2.0 + co * w / 2.0, py - h / 2.0 + si * h / 2.0, w, h)
			if boite.position.x < 6 or boite.position.y < 6 or boite.end.x > W - 6 or boite.end.y > H - 6: continue
			var touche := false
			for ob: Dictionary in occ:
				if ob.de != r.id and boite.grow_individual(4, 3, 4, 3).intersects(ob.r):
					touche = true
					break
			if touche: continue
			if it.ra > 0.0:
				var dx := maxf(maxf(boite.position.x - it.x, 0.0), it.x - boite.end.x)
				var dy := maxf(maxf(boite.position.y - it.y, 0.0), it.y - boite.end.y)
				if Vector2(dx, dy).length() < it.ra + 2: continue
			occ.append({"r": boite, "de": r.id})
			_memo[r.id] = c
			et.visible = true
			et.position = boite.position * _d()
			if it.dedans and float(c[1]) > 8.0:
				var cx := clampf(it.x, boite.position.x + 14, boite.end.x - 14)
				var cy := boite.position.y + h / 2.0
				var ang := atan2(cy - it.y, cx - it.x)
				_traits.append([Vector2(it.x, it.y) + Vector2(cos(ang), sin(ang)) * it.ra, Vector2(cx, cy), r.get("couleur", Charte.IVOIRE_2)])
			trouve = true
			break
		if not trouve: et.visible = false

func _repere_sous(p: Vector2) -> String:
	for i in range(_reperes.size() - 1, -1, -1):
		var r: Dictionary = _reperes[i]
		for n: Variant in [r.etiquette, r.ancre]:
			if n is Control and (n as Control).visible and _rect_unites(n).grow(2).has_point(p): return str(r.id)
	return ""

# --- Peinture -----------------------------------------------------------------------------------------------------------
func _teintes() -> Dictionary:
	var f: Variant = o.get("teintes_fn")
	if f is Callable and (f as Callable).is_valid(): return (f as Callable).call()
	return o.get("teintes", {})

func _draw() -> void:
	if not _pret: return
	var d := _d()
	draw_set_transform(Vector2.ZERO, 0, Vector2(d, d))
	var pas := maxf(float(o.get("pas", 13.0)), 7.0 / d)
	var ray := maxf(float(o.get("rayon", 3.6)), 2.0 / d)
	var teintes := _teintes()
	var styles := {}
	var W := largeur()
	var H := hauteur()
	var k: float = cam.k
	var ox: float = cam.x * k - W / 2.0
	var oy: float = -cam.y * k - H / 2.0
	var ya := _ya()
	var yb := _yb()
	for gy in range(floori(oy / pas), ceili((oy + H) / pas) + 1):
		var wy := (gy + .5) * pas
		var yu := -wy / k
		if yu < ya or yu > yb: continue
		var lat := invy(yu)
		var dd := pas * .3 / k
		var lat_h := invy(yu + dd)
		var lat_b := invy(yu - dd)
		var sy := wy - oy
		for gx in range(floori(ox / pas), ceili((ox + W) / pas) + 1):
			var wx := (gx + .5) * pas
			var lon := wx / k
			var v := lire(lon, lat)
			if v == 0:
				var n := 0
				for q: int in [lire(lon - dd, lat_h), lire(lon + dd, lat_h), lire(lon - dd, lat_b), lire(lon + dd, lat_b)]:
					if q != 0:
						n += 1
						if v == 0: v = q
				if n < 2: v = 0
			if v == 0: continue
			var code: String = IDS[v - 2] if v > 1 else ""
			var couleur: Color = teintes.get(code, SOL) if not code.is_empty() else SOL
			draw_circle(Vector2(wx - ox, sy), ray, couleur, true, -1.0, true)
	for t: Array in _traits:
		draw_dashed_line(t[0], t[1], t[2], 1.8, 5.0, true, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# --- Glisser, molette, clavier ------------------------------------------------------------------------------------------
func _gui_input(ev: InputEvent) -> void:
	if not o.get("deplacable", true):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			clic.emit(_repere_sous(ev.position / _d()))
			accept_event()
		return
	if ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		var p := b.position / _d()
		if b.button_index == MOUSE_BUTTON_WHEEL_UP and b.pressed:
			zoomer(1.18, p)
			accept_event()
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN and b.pressed:
			zoomer(1.0 / 1.18, p)
			accept_event()
		elif b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				grab_focus()
				if b.double_click and _repere_sous(p).is_empty():
					zoomer(1.7, p)
					_dep = {}
				else:
					if _tween != null and _tween.is_valid(): _tween.kill()
					_dep = {"p": b.position, "cx": cam.x, "cy": cam.y, "cible": _repere_sous(p), "bouge": false}
			elif not _dep.is_empty():
				var cible := str(_dep.cible)
				var bouge := bool(_dep.bouge)
				_dep = {}
				mouse_default_cursor_shape = Control.CURSOR_DRAG
				if not bouge and not cible.is_empty(): clic.emit(cible)
			accept_event()
	elif ev is InputEventMouseMotion:
		var m := ev as InputEventMouseMotion
		if not _dep.is_empty():
			var dl: Vector2 = (m.position - _dep.p) / _d()
			if not _dep.bouge and dl.length() < 4.0: return
			_dep.bouge = true
			placer_camera({"x": _dep.cx - dl.x / cam.k, "y": _dep.cy + dl.y / cam.k})
			accept_event()
		else:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _repere_sous(m.position / _d()).is_empty() else Control.CURSOR_DRAG
	elif ev is InputEventKey and ev.pressed:
		var pas: float = 60.0 / float(cam.k)
		match (ev as InputEventKey).keycode:
			KEY_LEFT:
				placer_camera({"x": cam.x - pas})
				accept_event()
			KEY_RIGHT:
				placer_camera({"x": cam.x + pas})
				accept_event()
			KEY_UP:
				placer_camera({"y": cam.y + pas})
				accept_event()
			KEY_DOWN:
				placer_camera({"y": cam.y - pas})
				accept_event()
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
				zoomer(1.5)
				accept_event()
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoomer(1.0 / 1.5)
				accept_event()

# --- Commandes posées sur la carte --------------------------------------------------------------------------------------
func _style(fond: Color, bord: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(maxi(1, C.px(1.5)))
	s.set_corner_radius_all(maxi(3, C.px(12)))
	s.anti_aliasing = true
	return s

func _poser_boutons() -> void:
	_boutons = Control.new()
	_boutons.name = "CarteCommandes"
	_boutons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boutons)
	var cote := C.reach(46.0)
	var marge := 14.0
	_boutons.position = Vector2(largeur() - marge - cote, marge) * _d()
	_boutons.size = Vector2(cote, cote * 3 + 16) * _d()
	var defs := [["Plus", "+", func(): zoomer(1.5)], ["Moins", "–", func(): zoomer(1.0 / 1.5)], ["Recentrer", "", func(): recentrer()]]
	for i in defs.size():
		var b := Button.new()
		b.name = "Carte" + str(defs[i][0])
		b.text = str(defs[i][1])
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = {"Plus": "Zoom avant", "Moins": "Zoom arrière", "Recentrer": "Recentrer la carte"}[defs[i][0]]
		b.add_theme_font_override("font", C.font(800))
		b.add_theme_font_size_override("font_size", maxi(14, C.px(30)))
		b.add_theme_color_override("font_color", Charte.IVOIRE)
		b.add_theme_color_override("font_hover_color", Charte.IVOIRE)
		b.add_theme_stylebox_override("normal", _style(Color(Charte.NOIR_PANNEAU, .94), Color(Charte.IVOIRE, .22)))
		b.add_theme_stylebox_override("hover", _style(Color(Charte.NOIR_PANNEAU, .94), Charte.DORE))
		b.add_theme_stylebox_override("pressed", _style(Charte.PANNEAU_3, Charte.DORE))
		b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Charte.IVOIRE))
		_boutons.add_child(b)
		b.position = Vector2(0, i * (cote + 8)) * _d()
		b.size = Vector2(cote, cote) * _d()
		if str(defs[i][0]) == "Recentrer":
			var ic := C.icon("target", 24, Charte.IVOIRE)
			b.add_child(ic)
			ic.position = (b.size - ic.custom_minimum_size) / 2.0
			ic.size = ic.custom_minimum_size
		b.pressed.connect(defs[i][2])

func _poser_mini(t: Vector2) -> void:
	_mini = MiniCarte.new()
	_mini.name = "CarteMini"
	_mini.set("carte", self)
	add_child(_mini)
	var marge := 14.0
	_mini.position = Vector2(marge, hauteur() - marge - t.y) * _d()
	_mini.size = t * _d()

## Mini-carte : le monde entier en points, la vue courante en cadre doré ; cliquer ou glisser y déplace la vue.
class MiniCarte extends Control:
	var carte
	var _points := PackedVector2Array()
	var _taille := Vector2.ZERO
	var _tire := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_contents = true

	func _calculer() -> void:
		if _taille == size: return
		_taille = size
		_points.clear()
		var ya: float = carte._ya()
		var yb: float = carte._yb()
		var p := maxf(3.4, 2.4 * C.density * 1.4)
		var y := 1.0
		while y < size.y:
			var x := 1.0
			while x < size.x:
				var lon: float = LON0 + x / size.x * (LON1 - LON0)
				var lat: float = carte.invy(yb - y / size.y * (yb - ya))
				if carte.lire(lon, lat) != 0: _points.append(Vector2(x, y))
				x += p
			y += p

	func _draw() -> void:
		_calculer()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.027, 0.055, 0.059, .94)
		s.border_color = Color(Charte.IVOIRE, .2)
		s.set_border_width_all(1)
		s.set_corner_radius_all(maxi(3, C.px(12)))
		draw_style_box(s, Rect2(Vector2.ZERO, size))
		var ray := maxf(1.0, C.density * 1.9)
		for q: Vector2 in _points: draw_circle(q, ray, Color(SOL, .55), true, -1.0, true)
		var ya: float = carte._ya()
		var yb: float = carte._yb()
		var fx: float = size.x / (LON1 - LON0)
		var fy: float = size.y / (yb - ya)
		var c: Dictionary = carte.cam
		var w: float = carte.largeur() / c.k * fx
		var h: float = carte.hauteur() / c.k * fy
		var r := Rect2((c.x - LON0) * fx - w / 2.0, (yb - c.y) * fy - h / 2.0, maxf(4, w), maxf(4, h))
		draw_rect(r, Color(Charte.DORE, .14), true)
		draw_rect(r, Charte.DORE, false, 1.5)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_tire = ev.pressed
			if _tire: _aller(ev.position)
			accept_event()
		elif ev is InputEventMouseMotion and _tire:
			_aller(ev.position)
			accept_event()

	func _aller(p: Vector2) -> void:
		var ya: float = carte._ya()
		var yb: float = carte._yb()
		carte.placer_camera({"x": LON0 + p.x / size.x * (LON1 - LON0), "y": yb - p.y / size.y * (yb - ya)})
