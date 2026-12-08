extends RefCounted
## Blason d'un club créé (07/12/2026, lot 1 de « Créer mon club ») : dessin unique, fidèle à `crest()` de la maquette
## validée (captures/personnalisation-20261207/assets/perso.js), à partir du dictionnaire `blason` du contrat
## « club créé » : { forme, partition, c1, c2, c3, embleme, inscription, contour, etoiles (0-3), ruban, initiales, annee }.
## Le tout est un seul SVG rendu en image (ThorVG) puis gardé en cache. ThorVG ne dessine ni texte, ni textPath, ni
## filtre : les lettres (ruban, année, initiales, emblème « lettres ») deviennent des tracés pris dans la police du jeu
## (Barlow Condensed ExtraBold, contours des glyphes), posés lettre à lettre le long du ruban ; les ombres portées de
## la maquette sont des copies sombres décalées. Sous 48 px de haut, le blason se simplifie (ni ruban, ni année, ni
## initiales, contour double ramené à épais) pour rester lisible jusqu'à 18 px.
## Seul l'écran d'un club qui porte la clé `blason` (club créé) passe par ici : les clubs existants ne changent pas.

const POLICE := preload("res://ui/immersive08/fonts/BarlowCondensed-ExtraBold.ttf")

## [clé, libellé, tracé] dans le repère 200 × 240 de la maquette.
const FORMES := [
	["classique", "Classique", "M22 18H178V118C178 170 142 202 100 224C58 202 22 170 22 118Z"],
	["pointe", "Pointe", "M24 18H176C176 112 152 176 100 226C48 176 24 112 24 18Z"],
	["arrondi", "Arrondi", "M22 18H178V128A78 96 0 0 1 22 128Z"],
	["moderne", "Moderne", "M34 14H166L186 40V128C186 178 146 206 100 226C54 206 14 178 14 128V40Z"],
	["creneaux", "Créneaux", "M22 18H56V32H82V18H118V32H144V18H178V122C178 172 142 204 100 224C58 204 22 172 22 122Z"],
	["ecusson", "Écusson", "M20 18H180V160L100 228L20 160Z"],
	["rond", "Rond", "M100 26A96 96 0 1 1 99.99 26Z"],
	["ovale", "Ovale", "M100 12C152 12 182 64 182 122C182 180 152 232 100 232C48 232 18 180 18 122C18 64 48 12 100 12Z"],
	["hexagone", "Hexagone", "M100 12L188 60V184L100 232L12 184V60Z"],
	["losange", "Losange", "M100 10L192 122L100 234L8 122Z"],
]
const PARTITIONS := [["plein", "Plein"], ["coupe", "Coupé"], ["parti", "Parti"], ["tranche", "Tranché"], ["ecartele", "Écartelé"],
	["chef", "Chef"], ["fasce", "Fasce"], ["pal", "Pal"], ["bande", "Bande"], ["chevron", "Chevron"], ["sautoir", "Sautoir"],
	["croix", "Croix"], ["raye", "Rayé"], ["cercle", "Cerclé"], ["damier", "Damier"], ["mont", "Mont"]]
const EMBLEMES := [["aucun", "Aucun"], ["ballon", "Ballon"], ["poteaux", "Poteaux"], ["etoile", "Étoile"], ["couronne", "Couronne"],
	["tour", "Tour"], ["sapin", "Sapin"], ["montagne", "Montagne"], ["vague", "Vague"], ["ancre", "Ancre"], ["eclair", "Éclair"],
	["soleil", "Soleil"], ["epees", "Épées"], ["ailes", "Ailes"], ["cornes", "Cornes"], ["lettres", "Lettres"]]
const INSCRIPTIONS := [["aucune", "Aucune"], ["initiales", "Initiales"], ["annee", "Année"], ["ruban", "Ruban"], ["ruban_annee", "Ruban + année"]]
const CONTOURS := [["aucun", "Aucun"], ["fin", "Fin"], ["epais", "Épais"], ["double", "Double"]]
## Les 21 teintes de la maquette (PAL de perso.js).
const PALETTE := [["Blanc", "#f4f1e8"], ["Crème", "#e6d6ae"], ["Or", "#d9a52b"], ["Jaune", "#f4cd1e"], ["Orange", "#ec7420"],
	["Rouge", "#c8202f"], ["Bordeaux", "#741a2b"], ["Rose", "#e0567f"], ["Violet", "#6b3aa3"], ["Marine", "#13264d"], ["Roi", "#1f4fc0"],
	["Ciel", "#5aa9e6"], ["Turquoise", "#16a39c"], ["Vert", "#1d7a3c"], ["Pomme", "#7cc243"], ["Kaki", "#5e6338"], ["Sable", "#c4a06a"],
	["Chocolat", "#5a3522"], ["Gris", "#9aa1a6"], ["Anthracite", "#383e44"], ["Noir", "#111315"]]
const DEFAUT := {"forme": "classique", "partition": "coupe", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "embleme": "ballon",
	"inscription": "ruban", "contour": "fin", "etoiles": 0, "ruban": "", "initiales": "", "annee": ""}
## Sous cette hauteur (px), le blason se simplifie.
const PETIT := 48
## Hauteurs de rendu (px) : la plus proche au-dessus de la hauteur demandée.
const PALIERS := [16, 18, 20, 24, 28, 32, 40, 48, 56, 64, 80, 96, 128, 160, 192, 256, 320, 384, 512]
const CACHE_MAX := 256
## Corps de référence pour lire les contours des glyphes (unités de la police à ce corps, puis mises à l'échelle).
const CORPS_REF := 64

static var _textures: Dictionary = {}
static var _glyphes: Dictionary = {}

# ================================================================ données

static func cles(liste: Array) -> Array:
	return liste.map(func(x: Array) -> String: return str(x[0]))

static func _valeur(liste: Array, v: Variant, defaut: String) -> String:
	var s := str(v)
	return s if cles(liste).has(s) else defaut

static func _couleur(v: Variant, defaut: String) -> String:
	var s := str(v).to_lower()
	return s if s.length() == 7 and s.begins_with("#") and s.substr(1).is_valid_hex_number() else defaut

## Blason complet et sûr : valeurs inconnues remplacées par celles de départ, textes bornés.
static func normaliser(b: Dictionary) -> Dictionary:
	return {
		"forme": _valeur(FORMES, b.get("forme"), DEFAUT.forme),
		"partition": _valeur(PARTITIONS, b.get("partition"), DEFAUT.partition),
		"c1": _couleur(b.get("c1"), DEFAUT.c1), "c2": _couleur(b.get("c2"), DEFAUT.c2), "c3": _couleur(b.get("c3"), DEFAUT.c3),
		"embleme": _valeur(EMBLEMES, b.get("embleme"), DEFAUT.embleme),
		"inscription": _valeur(INSCRIPTIONS, b.get("inscription"), DEFAUT.inscription),
		"contour": _valeur(CONTOURS, b.get("contour"), DEFAUT.contour),
		"etoiles": clampi(_entier(b.get("etoiles", 0)), 0, 3),
		# 32 : la longueur du contrat ; un long ruban rapetisse ses lettres, il n'est pas coupé.
		"ruban": str(b.get("ruban", "")).strip_edges().left(32),
		"initiales": str(b.get("initiales", "")).strip_edges().left(4),
		"annee": str(b.get("annee", "")).strip_edges().left(4),
	}

static func _entier(v: Variant) -> int:
	if v is int or v is float: return int(v)
	return str(v).to_int() if str(v).is_valid_int() else 0

static func forme(cle: String) -> String:
	for f: Array in FORMES:
		if f[0] == cle: return f[2]
	return FORMES[0][2]

# ================================================================ couleurs (mêmes calculs que perso.js)

static func _lum(hexa: String) -> float:
	var c := Color(hexa)
	var f := func(v: float) -> float: return v / 12.92 if v <= .03928 else pow((v + .055) / 1.055, 2.4)
	return .2126 * f.call(c.r) + .7152 * f.call(c.g) + .0722 * f.call(c.b)

static func contraste(a: String, b: String) -> float:
	var x := _lum(a)
	var y := _lum(b)
	return (maxf(x, y) + .05) / (minf(x, y) + .05)

static func lisible(fond: String, voulu: String) -> String:
	if contraste(fond, voulu) >= 2.2: return voulu
	return "#111315" if _lum(fond) > .35 else "#f4f1e8"

static func melange(a: String, b: String, t: float) -> String:
	return "#" + Color(a).lerp(Color(b), t).to_html(false)

# ================================================================ texte en tracés

static func _n(v: float) -> String:
	return str(snappedf(v, .01))

## Contour SVG d'un glyphe (au corps CORPS_REF, origine sur la ligne de base, y vers le bas).
static func _glyphe(ts: TextServer, police: RID, index: int) -> String:
	var cle := "%d:%d" % [police.get_id(), index]
	if _glyphes.has(cle): return _glyphes[cle]
	var info: Dictionary = ts.font_get_glyph_contours(police, CORPS_REF, index)
	var points: PackedVector3Array = info.get("points", PackedVector3Array())
	var fins: PackedInt32Array = info.get("contours", PackedInt32Array())
	var d := ""
	var debut := 0
	for fin in fins:
		d += _contour(points.slice(debut, fin + 1))
		debut = fin + 1
	_glyphes[cle] = d
	return d

## Contour FreeType (points sur la courbe = 1, contrôle quadratique = 0, cubique = 2) en tracé SVG fermé.
static func _contour(pts: PackedVector3Array) -> String:
	var n := pts.size()
	if n < 2: return ""
	var p := func(i: int) -> Vector2: return Vector2(pts[i].x, pts[i].y)
	var tag := func(i: int) -> int: return int(pts[i].z) & 3
	var s := -1
	for i in n:
		if tag.call(i) == 1:
			s = i
			break
	var depart: Vector2
	if s < 0:
		depart = (p.call(n - 1) + p.call(0)) / 2.0
		s = n - 1
	else:
		depart = p.call(s)
	var d := "M%s %s" % [_n(depart.x), _n(depart.y)]
	var attente: Array = []
	var genre := 0
	for k in range(1, n + 1):
		var i := (s + k) % n
		var q: Vector2 = depart if k == n else p.call(i)
		var t: int = 1 if k == n else tag.call(i)
		if t == 1:
			if attente.is_empty(): d += "L%s %s" % [_n(q.x), _n(q.y)]
			elif genre == 0: d += "Q%s %s %s %s" % [_n(attente[0].x), _n(attente[0].y), _n(q.x), _n(q.y)]
			elif attente.size() >= 2: d += "C%s %s %s %s %s %s" % [_n(attente[0].x), _n(attente[0].y), _n(attente[1].x), _n(attente[1].y), _n(q.x), _n(q.y)]
			attente.clear()
		elif t == 0:
			if not attente.is_empty() and genre == 0:
				var m: Vector2 = (attente[0] + q) / 2.0
				d += "Q%s %s %s %s" % [_n(attente[0].x), _n(attente[0].y), _n(m.x), _n(m.y)]
				attente.clear()
			genre = 0
			attente.append(q)
		else:
			genre = 2
			attente.append(q)
	return d + "Z"

## Lettres d'un texte au corps `corps` (unités du repère) : [{d, x, l}] (x : avance depuis le début), et largeur totale.
static func _lettres(texte: String, corps: float, espace: float) -> Dictionary:
	var ts := TextServerManager.get_primary_interface()
	var forme_texte := ts.create_shaped_text()
	ts.shaped_text_add_string(forme_texte, texte, POLICE.get_rids(), CORPS_REF)
	var glyphes: Array = ts.shaped_text_get_glyphs(forme_texte)
	ts.free_rid(forme_texte)
	var k := corps / CORPS_REF
	var x := 0.0
	var sortie: Array = []
	for g: Dictionary in glyphes:
		var avance := float(g.get("advance", 0.0)) * k
		var rid: RID = g.get("font_rid", RID())
		if rid.is_valid() and int(g.get("index", 0)) > 0:
			var trace := _glyphe(ts, rid, int(g.index))
			if not trace.is_empty(): sortie.append({"d": trace, "x": x + float((g.get("offset", Vector2.ZERO) as Vector2).x) * k, "l": avance})
		x += avance + espace
	return {"lettres": sortie, "largeur": maxf(0.0, x - espace), "k": k}

## Texte centré sur `cx`, ligne de base `y`.
static func _texte(texte: String, cx: float, y: float, corps: float, couleur: String, espace := 0.0, ombre := false) -> String:
	if texte.is_empty(): return ""
	var t := _lettres(texte, corps, espace)
	var x0 := cx - float(t.largeur) / 2.0
	var corps_svg := ""
	for l: Dictionary in t.lettres:
		corps_svg += '<path transform="translate(%s %s) scale(%s)" d="%s"/>' % [_n(x0 + float(l.x)), _n(y), str(t.k), l.d]
	var s := ""
	if ombre: s += '<g fill="#000" fill-opacity=".4" transform="translate(0 2.2)">%s</g>' % corps_svg
	return s + '<g fill="%s">%s</g>' % [couleur, corps_svg]

## Texte posé lettre à lettre sur la courbe quadratique (p0, p1, p2), centré à mi-longueur (textPath de la maquette).
static func _texte_courbe(texte: String, p0: Vector2, p1: Vector2, p2: Vector2, corps: float, couleur: String, espace: float) -> String:
	if texte.is_empty(): return ""
	var echantillons: Array = [p0]
	var longueurs: Array = [0.0]
	for i in range(1, 121):
		var u := i / 120.0
		var q := p0.lerp(p1, u).lerp(p1.lerp(p2, u), u)
		longueurs.append(float(longueurs[-1]) + q.distance_to(echantillons[-1]))
		echantillons.append(q)
	var total: float = longueurs[-1]
	var t := _lettres(texte, corps, espace)
	# Trop long pour le ruban : on resserre (jamais au-delà de la courbe moins ses bouts).
	var reduit := 1.0
	if float(t.largeur) > total * .94:
		reduit = total * .94 / float(t.largeur)
		t = _lettres(texte, corps * reduit, espace * reduit)
	var debut := total / 2.0 - float(t.largeur) / 2.0
	var s := '<g fill="%s">' % couleur
	for l: Dictionary in t.lettres:
		var milieu := debut + float(l.x) + float(l.l) / 2.0
		var j := 1
		while j < longueurs.size() - 1 and float(longueurs[j]) < milieu: j += 1
		var a: Vector2 = echantillons[j - 1]
		var b: Vector2 = echantillons[j]
		var part := clampf((milieu - float(longueurs[j - 1])) / maxf(.001, float(longueurs[j]) - float(longueurs[j - 1])), 0.0, 1.0)
		var pos := a.lerp(b, part)
		var angle := rad_to_deg((b - a).angle())
		s += '<path transform="translate(%s %s) rotate(%s) translate(%s 0) scale(%s)" d="%s"/>' % [_n(pos.x), _n(pos.y), _n(angle), _n(-float(l.l) / 2.0), str(t.k), l.d]
	return s + "</g>"

# ================================================================ partitions et emblèmes (perso.js)

static func _partition(cle: String, c: String) -> String:
	match cle:
		"coupe": return '<rect width="200" height="122" fill="%s"/>' % c
		"parti": return '<rect width="100" height="240" fill="%s"/>' % c
		"tranche": return '<path d="M200 0V240H0Z" fill="%s"/>' % c
		"ecartele": return '<rect width="100" height="122" fill="%s"/><rect x="100" y="122" width="100" height="120" fill="%s"/>' % [c, c]
		"chef": return '<rect width="200" height="74" fill="%s"/>' % c
		"fasce": return '<rect y="94" width="200" height="56" fill="%s"/>' % c
		"pal": return '<rect x="72" width="56" height="240" fill="%s"/>' % c
		"bande": return '<path d="M-20 34L34 -20L230 196L176 250Z" fill="%s"/>' % c
		"chevron": return '<path d="M0 206L100 112L200 206V150L100 56L0 150Z" fill="%s"/>' % c
		"sautoir": return '<path d="M-12 24L24 -12L212 216L176 252Z M212 24L176 -12L-12 216L24 252Z" fill="%s"/>' % c
		"croix": return '<rect x="78" width="44" height="240" fill="%s"/><rect y="100" width="200" height="44" fill="%s"/>' % [c, c]
		"raye":
			var s := ""
			for i in [1, 3, 5]: s += '<rect x="%s" width="%s" height="240" fill="%s"/>' % [_n(i * 200.0 / 7.0), _n(200.0 / 7.0), c]
			return s
		"cercle":
			var s := ""
			for i in [1, 3, 5, 7]: s += '<rect y="%d" width="200" height="30" fill="%s"/>' % [i * 30, c]
			return s
		"damier":
			var s := ""
			for y in 6:
				for x in 5:
					if (x + y) % 2: s += '<rect x="%d" y="%d" width="40" height="40" fill="%s"/>' % [x * 40, y * 40 + 2, c]
			return s
		"mont": return '<path d="M0 240V170L100 70L200 170V240Z" fill="%s"/>' % c
	return ""

static func _etoile(cx: float, cy: float, grand: float, petit: float) -> String:
	var p: PackedStringArray = []
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var r := petit if i % 2 else grand
		p.append("%s,%s" % [_n(cx + r * cos(a)), _n(cy + r * sin(a))])
	return " ".join(p)

## Emblème dans son repère 100 × 100 ; `c` : teinte de l'emblème, `d` : teinte des détails, `initiales` pour « lettres ».
static func embleme(cle: String, c: String, d: String, initiales: String) -> String:
	match cle:
		"ballon": return '<g transform="rotate(-40 50 50)"><ellipse cx="50" cy="50" rx="48" ry="25" fill="%s"/><path d="M14 36Q50 22 86 36M14 64Q50 78 86 64" fill="none" stroke="%s" stroke-width="2" stroke-opacity=".55"/><path d="M8 50Q50 38 92 50" fill="none" stroke="%s" stroke-width="3"/><path d="M38 40.5v7M44 39.6v7M50 39.4v7M56 39.6v7M62 40.5v7" stroke="%s" stroke-width="2.6" stroke-linecap="round"/></g>' % [c, d, d, d]
		"poteaux": return '<rect x="18" y="2" width="10" height="96" rx="2" fill="%s"/><rect x="72" y="2" width="10" height="96" rx="2" fill="%s"/><rect x="18" y="58" width="64" height="9" fill="%s"/><ellipse cx="50" cy="34" rx="14" ry="9" transform="rotate(-30 50 34)" fill="%s"/>' % [c, c, c, c]
		"etoile": return '<polygon points="%s" fill="%s"/>' % [_etoile(50, 54, 50, 21), c]
		"couronne": return '<path d="M12 76L5 30L30 50L50 16L70 50L95 30L88 76Z" fill="%s"/><rect x="12" y="80" width="76" height="13" rx="3" fill="%s"/><circle cx="5" cy="27" r="6" fill="%s"/><circle cx="50" cy="12" r="6" fill="%s"/><circle cx="95" cy="27" r="6" fill="%s"/><circle cx="50" cy="62" r="5" fill="%s"/><circle cx="30" cy="66" r="3.5" fill="%s"/><circle cx="70" cy="66" r="3.5" fill="%s"/>' % [c, c, c, c, c, d, d, d]
		"tour": return '<path d="M20 98V22H33V35H44V22H56V35H67V22H80V98Z" fill="%s"/><path d="M40 98V76A10 10 0 0 1 60 76V98Z" fill="%s"/><rect x="45" y="46" width="10" height="16" rx="5" fill="%s"/>' % [c, d, d]
		"sapin": return '<polygon points="50,2 77,38 64,38 86,66 60,66 60,98 40,98 40,66 14,66 36,38 23,38" fill="%s"/>' % c
		"montagne": return '<path d="M0 92L36 26L52 54L66 36L100 92Z" fill="%s"/><path d="M36 26L47 46L40 42L34 49L27 42Z" fill="%s"/>' % [c, d]
		"vague":
			var s := ""
			for y in [26, 50, 74]: s += '<path d="M6 %dq11-14 22 0t22 0 22 0 22 0" fill="none" stroke="%s" stroke-width="9" stroke-linecap="round"/>' % [y, c]
			return s
		"ancre": return '<g fill="none" stroke="%s" stroke-width="8" stroke-linecap="round"><circle cx="50" cy="13" r="8"/><path d="M50 22V92M30 36H70M15 60Q18 90 50 92Q82 90 85 60"/></g><path d="M5 66L15 50L25 66Z M75 66L85 50L95 66Z" fill="%s"/>' % [c, c]
		"eclair": return '<polygon points="62,0 16,56 44,56 32,100 84,38 56,38 72,0" fill="%s"/>' % c
		"soleil":
			var s := '<circle cx="50" cy="50" r="22" fill="%s"/>' % c
			for i in 12:
				var a := i * PI / 6.0
				var p := func(r: float, da: float) -> String: return "%s,%s" % [_n(50 + r * cos(a + da)), _n(50 + r * sin(a + da))]
				s += '<polygon points="%s %s %s" fill="%s"/>' % [p.call(28, -.16), p.call(48, 0), p.call(28, .16), c]
			return s
		"epees":
			var s := ""
			for r in [40, -40]: s += '<g transform="rotate(%d 50 50)" fill="%s"><path d="M50 -2L55 8V68H45V8Z"/><rect x="33" y="67" width="34" height="7" rx="3.5"/><rect x="46.5" y="74" width="7" height="16"/><circle cx="50" cy="94" r="5.5"/></g>' % [r, c]
			return s
		"ailes":
			var w := '<path d="M54 44Q78 18 100 22Q88 32 96 36Q80 42 90 48Q74 52 82 58Q66 62 70 68Q58 66 54 60Z" fill="%s"/>' % c
			return w + '<g transform="translate(100 0) scale(-1 1)">%s</g><ellipse cx="50" cy="56" rx="6" ry="16" fill="%s"/>' % [w, c]
		"cornes": return '<path d="M30 40Q4 34 6 6Q16 26 36 28Z M70 40Q96 34 94 6Q84 26 64 28Z" fill="%s"/><path d="M28 30Q50 22 72 30L68 62Q62 92 50 96Q38 92 32 62Z" fill="%s"/><ellipse cx="40" cy="50" rx="4" ry="5" fill="%s"/><ellipse cx="60" cy="50" rx="4" ry="5" fill="%s"/><ellipse cx="44" cy="84" rx="3" ry="2.4" fill="%s"/><ellipse cx="56" cy="84" rx="3" ry="2.4" fill="%s"/>' % [c, c, d, d, d, d]
		"lettres":
			var lettres := initiales.to_upper() if not initiales.is_empty() else "XV"
			return _texte(lettres, 50, 74, 44.0 if lettres.length() > 2 else 60.0, c, -1.0)
	return ""

# ================================================================ blason

## SVG complet du blason ; `hauteur` : hauteur rendue en px (décide de la simplification).
static func svg(brut: Dictionary, hauteur: float) -> String:
	var b := normaliser(brut)
	var petit := hauteur < PETIT
	var d := forme(b.forme)
	var c1: String = b.c1
	var c3: String = b.c3
	var texte: String = "aucune" if petit else b.inscription
	var bord: String = "epais" if petit and b.contour == "double" else b.contour
	# Ruban sans texte : pas de bande vide.
	var ruban := (texte == "ruban" or texte == "ruban_annee") and not str(b.ruban).is_empty()
	var em_y := 118.0
	var em_s := .92
	if ruban:
		em_y = 106.0
		em_s = .8
	if texte == "initiales":
		em_y = 134.0
		em_s = .72
	if b.forme in ["losange", "rond", "ovale"]: em_s *= .92
	var n := int(b.etoiles)
	var haut := -36.0 if n > 0 else 4.0
	var gauche := -12.0 if ruban else 4.0
	var largeur := 224.0 if ruban else 192.0
	var vb := Vector2(largeur, 242.0 - haut)
	var px := Vector2(hauteur * vb.x / vb.y, hauteur)
	var s := '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s">' % [_n(px.x), _n(px.y), _n(gauche), _n(haut), _n(vb.x), _n(vb.y)]
	s += '<defs><clipPath id="k"><path d="%s"/></clipPath><linearGradient id="kg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".22"/><stop offset=".45" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".22"/></linearGradient></defs>' % d
	s += '<path d="%s" fill="#000" fill-opacity=".35" transform="translate(0 5)"/>' % d
	s += '<g clip-path="url(#k)"><rect x="-20" y="-20" width="240" height="280" fill="%s"/>%s<rect x="-20" y="-20" width="240" height="280" fill="url(#kg)"/>' % [c1, _partition(b.partition, b.c2)]
	match bord:
		"fin": s += '<path d="%s" fill="none" stroke="%s" stroke-width="14"/>' % [d, c3]
		"epais": s += '<path d="%s" fill="none" stroke="%s" stroke-width="26"/>' % [d, c3]
		"double": s += '<path d="%s" fill="none" stroke="%s" stroke-width="32"/><path d="%s" fill="none" stroke="%s" stroke-width="22"/><path d="%s" fill="none" stroke="%s" stroke-width="9"/>' % [d, c3, d, c1, d, c3]
	s += '</g><path d="%s" fill="none" stroke="#000" stroke-opacity=".55" stroke-width="2.5"/>' % d
	if b.embleme != "aucun":
		var dessin := embleme(b.embleme, c3, c1, b.initiales)
		var ombre := embleme(b.embleme, "#000", "#000", b.initiales)
		s += '<g transform="translate(%s %s) scale(%s)"><g opacity=".38" transform="translate(0 2.6)">%s</g>%s</g>' % [_n(100 - 50 * em_s), _n(em_y - 50 * em_s), _n(em_s), ombre, dessin]
	if texte == "initiales":
		s += _texte(b.initiales.to_upper(), 100, 96.0 if b.forme == "losange" else 82.0, 30.0 if b.forme == "losange" else 40.0, c3, 1.0, true)
	if texte == "annee" or (texte == "ruban_annee" and not ruban):
		s += _texte(b.annee, 100, 200.0 if b.forme in ["losange", "hexagone"] else 196.0, 24.0, c3, 3.0, true)
	if ruban:
		var nom: String = b.ruban.to_upper()
		var corps := 24.0 if nom.length() <= 10 else maxf(13.0, 240.0 / maxf(1, nom.length()))
		var queue := melange(c3, "#000000", .35)
		s += '<path d="M10 186L-10 192L0 204L-10 218L14 216Z" fill="%s"/><path d="M190 186L210 192L200 204L210 218L186 216Z" fill="%s"/>' % [queue, queue]
		s += '<path d="M8 182Q100 206 192 182L192 212Q100 238 8 212Z" fill="%s" stroke="#000" stroke-opacity=".45" stroke-width="2"/>' % c3
		s += _texte_courbe(nom, Vector2(14, 205), Vector2(100, 228), Vector2(186, 205), corps, lisible(c3, c1), 1.0)
		if texte == "ruban_annee": s += _texte(b.annee, 100, 172, 19.0, c3, 4.0, true)
	for i in n:
		var x := 100.0 + (i - (n - 1) / 2.0) * 34.0
		s += '<polygon points="%s" fill="%s" stroke="#000" stroke-opacity=".5" stroke-width="1.5"/>' % [_etoile(x, -16, 15, 6.5), c3]
	return s + "</svg>"

static func _palier(hauteur: float) -> int:
	for p: int in PALIERS:
		if p >= hauteur - .5: return p
	return PALIERS[-1]

## Texture du blason, rendue à la hauteur du palier juste au-dessus de `hauteur` (px) ; mise en cache.
static func texture(b: Dictionary, hauteur: float) -> Texture2D:
	var h := _palier(hauteur)
	var cle := JSON.stringify([normaliser(b), h])
	if _textures.has(cle):
		var connue: Texture2D = _textures[cle]
		_textures.erase(cle)
		_textures[cle] = connue
		return connue
	var image := Image.new()
	if image.load_svg_from_string(svg(b, h), 1.0) != OK: return null
	if h >= 128: image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	if _textures.size() >= CACHE_MAX: _textures.erase(_textures.keys()[0])
	_textures[cle] = tex
	return tex

## Contrôle prêt à poser : `cote` × `cote`, blason centré (même usage que G.crest()).
static func controle(b: Dictionary, cote: float) -> TextureRect:
	var r := TextureRect.new()
	r.name = "ClubCrestCree"
	r.texture = texture(b, cote)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(cote, cote)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.tooltip_text = "Blason du club"
	return r

## Emblème seul (vignettes de l'éditeur), en `couleur` sur fond transparent.
static func texture_embleme(cle: String, couleur: String, fond: String, initiales: String, cote: int) -> Texture2D:
	var k := JSON.stringify(["embleme", cle, couleur, fond, initiales, cote])
	if _textures.has(k): return _textures[k]
	var image := Image.new()
	var source := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="-6 -6 112 112">%s</svg>' % [cote, cote, embleme(cle, couleur, fond, initiales)]
	if image.load_svg_from_string(source, 1.0) != OK: return null
	var tex := ImageTexture.create_from_image(image)
	if _textures.size() >= CACHE_MAX: _textures.erase(_textures.keys()[0])
	_textures[k] = tex
	return tex
