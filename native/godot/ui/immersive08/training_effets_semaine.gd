extends RefCounted
## Entraînement › ligne d'effets d'une semaine (22/12/2026) : sous les sept jours, ce que le programme de la semaine change
## par rapport à la semaine moyenne du staff — fatigue, condition, risque de blessure, progression des avants et des
## trois-quarts, puis organisation et moral quand ils bougent. Tendance en niveaux (fleches_effet.gd), jamais le chiffre.
## Semaine posée par camp : fatigue, condition et risque propres à chaque ligne quand ils diffèrent (carré de la couleur
## de la ligne). Données : model.calendarPlanning.weeks[lundi] ; carrière à vrais choix : calendarPlanning.vraisChoix
## (progression comptée autour de la semaine moyenne du staff, part gardée par une séance répétée).
## Coordonnées en unités du gabarit. Présentation provisoire : CD_VARIANTE_EFFETS=2 dessine des jauges à crans.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const FE = preload("res://ui/fleches_effet.gd")

const HAUTEUR := 40.0
const AXES := ["fatigue", "condition", "blessure", "avants", "arrieres", "cohesion", "moral"]
## Axe → [mot, icône, sens favorable (+1 : la hausse est bonne)].
const AXE := {
	"fatigue": ["FATIGUE", "train", -1],
	"condition": ["CONDITION", "heart", 1],
	"blessure": ["BLESSURE", "warning", -1],
	"avants": ["PROGRESSION", "", 1],
	"arrieres": ["PROGRESSION", "", 1],
	"cohesion": ["ORGANISATION", "tactic", 1],
	"moral": ["MORAL", "people", 1],
}
const TOUJOURS := ["fatigue", "condition", "blessure", "avants", "arrieres"]

static func variante() -> int:
	return 2 if OS.get_environment("CD_VARIANTE_EFFETS") == "2" else 1

## Carrière à vrais choix : le dictionnaire du moteur, vide sinon.
static func vrais_choix(app: Control) -> Dictionary:
	var v: Variant = app.model.get("calendarPlanning", {}).get("vraisChoix")
	return v if v is Dictionary else {}

## Valeurs d'un axe pour la semaine : une valeur, ou deux (avants, trois-quarts) quand les camps diffèrent.
static func valeurs(app: Control, lundi: String, cle: String) -> Array:
	var semaines: Variant = app.model.get("calendarPlanning", {}).get("weeks")
	var e: Variant = semaines.get(lundi) if semaines is Dictionary else null
	if not e is Dictionary: return [0.0]
	if cle in ["avants", "arrieres"]:
		var choix := vrais_choix(app)
		return [float(e.get(cle, 0)) - float(choix.get("moyenneStaff", 0))]
	var camps: Variant = e.get("camps")
	if camps is Dictionary and cle in ["fatigue", "condition", "blessure"]:
		var a := float(camps.get("avants", {}).get(cle, 0))
		var b := float(camps.get("arrieres", {}).get(cle, 0))
		if FE.fleches(a) != FE.fleches(b): return [a, b]
		return [a]
	return [float(e.get(cle, 0))]

static func teinte(cle: String, v: float) -> Color:
	if FE.niveau(v) == 0: return Charte.IVOIRE_3
	return Charte.GAIN if (v > 0.0) == (int(AXE[cle][2]) > 0) else Charte.PERTE

## Pose la ligne dans `vue` (le calendrier) : `r` = bande sous les jours, pas d'une colonne de jour à l'autre.
static func poser(vue: Control, app: Control, lundi: String, rang: int, r: Rect2, x_jours: float, pas: float, largeur: float, teintes: Dictionary) -> void:
	var bande := Control.new()
	bande.name = "TrainingWeekEffects_%d" % rang
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vue.add_child(bande)
	D.place(bande, r)
	var titre := _mot(bande, 0, 28, "EFFETS", 22, Charte.IVOIRE_3)
	titre.position.x = C.px((x_jours - r.position.x - 12.0) / 2.0) - titre.size.x / 2.0
	var x := x_jours - r.position.x
	for cle: String in AXES:
		var v := valeurs(app, lundi, cle)
		if cle not in TOUJOURS and v.all(func(n: float): return FE.niveau(n) == 0): continue
		var carre: Variant = teintes[cle] if teintes.has(cle) else null
		_pastille(bande, Rect2(x, 0, largeur, r.size.y), cle, v, "TrainingWeekEffect_%d_%s" % [rang, cle], carre, [teintes.avants, teintes.arrieres])
		x += pas

static func _pastille(bande: Control, r: Rect2, cle: String, v: Array, id: String, carre: Variant, camps: Array) -> void:
	var fond := _aplat(bande, r, Charte.PANNEAU_2, Charte.RAYON_PETIT)
	fond.name = id
	fond.set_meta("valeurs", v)
	fond.set_meta("tendance", v.map(func(n: float): return FE.fleches(n)))
	var x := 12.0
	if carre is Color:
		_aplat(fond, Rect2(x, r.size.y / 2 - 9, 18, 18), carre, 3)
		x += 28
	else:
		var image := C.icon(str(AXE[cle][1]), 24, Charte.IVOIRE_2)
		fond.add_child(image)
		D.place(image, Rect2(x, r.size.y / 2 - 12, 24, 24))
		x += 32
	_mot(fond, x, r.size.y / 2 + 8, str(AXE[cle][0]), 22, Charte.IVOIRE_2)
	if variante() == 2: _jauges(fond, r, cle, v, camps)
	else: _fleches(fond, r, cle, v, camps)

## Variante 1 : flèches de tendance à droite (« = » : comme la semaine du staff).
static func _fleches(fond: Control, r: Rect2, cle: String, v: Array, camps: Array) -> void:
	var droite := r.size.x - 12.0
	for k in range(v.size() - 1, -1, -1):
		var l := D.text(fond, 0, r.size.y / 2 + 8, FE.fleches(v[k]), 22, teinte(cle, v[k]), 700)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.tooltip_text = ""
		l.position.x = C.px(droite) - l.size.x
		droite -= l.size.x / C.density + 6.0
		if v.size() > 1:
			_aplat(fond, Rect2(droite - 12, r.size.y / 2 - 6, 12, 12), camps[k], 2)
			droite -= 24.0

## Variante 2 : jauge à crans autour du repère central (la semaine du staff) ; trois crans de chaque côté.
static func _jauges(fond: Control, r: Rect2, cle: String, v: Array, camps: Array) -> void:
	var cran := 15.0
	var ecart := 3.0
	var large := 6 * cran + 5 * ecart + 8.0
	var gauche := r.size.x - 12.0 - large
	var h := 12.0 if v.size() == 1 else 9.0
	for k in v.size():
		var y := r.size.y / 2 - h / 2 if v.size() == 1 else 7.0 + k * (h + 8.0)
		if v.size() > 1: _aplat(fond, Rect2(gauche - 16, y, h, h), camps[k], 2)
		var n := FE.niveau(v[k])
		for i in 6:
			# Crans 0-2 : baisse (du plus fort au plus léger) ; 3-5 : hausse.
			var allume: bool = (v[k] < 0.0 and i < 3 and 2 - i < n) or (v[k] > 0.0 and i >= 3 and i - 3 < n)
			var xi := gauche + i * (cran + ecart) + (8.0 if i >= 3 else 0.0)
			_aplat(fond, Rect2(xi, y, cran, h), teinte(cle, v[k]) if allume else Color(Charte.IVOIRE, .13), 2)
	_aplat(fond, Rect2(gauche + 3 * (cran + ecart) + 1.0, 5, 3, r.size.y - 10), Charte.IVOIRE_2, 1)

static func _mot(parent: Control, x: float, base: float, texte: String, taille: int, encre: Color) -> Label:
	var l := D.text(parent, x, base, texte, taille, encre, 800)
	l.add_theme_font_override("font", Charte.TITRE_FICHE)
	l.size.x = ceilf(Charte.TITRE_FICHE.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x) + 1.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.tooltip_text = ""
	return l

## Part gardée par une séance posée : [[camp ou "", part]…] pour les lignes où elle est réduite ; vide : entière.
static func reduites(app: Control, seance: Dictionary) -> Array:
	var parts: Variant = vrais_choix(app).get("seances", {}).get(str(seance.get("id", "")))
	if not parts is Dictionary or parts.is_empty(): return []
	var lignes: Array = parts.keys()
	if lignes.all(func(l: String): return is_equal_approx(float(parts[l]), float(parts[lignes[0]]))): return [["", float(parts[lignes[0]])]]
	var out: Array = []
	for l: String in ["avants", "arrieres"]:
		if parts.has(l) and float(parts[l]) < 1.0: out.append([l, float(parts[l])])
	return out

## Part que garderait une séance de cette famille ajoutée à la semaine, sur les lignes visées ; même format.
static func prochaine(app: Control, lundi: String, kind: String, lignes: Array) -> Array:
	var choix := vrais_choix(app)
	var parts: Array = choix.get("parts", [])
	if parts.is_empty(): return []
	var comptes: Dictionary = choix.get("comptes", {}).get(lundi, {})
	var par_ligne := {}
	for l: String in lignes:
		par_ligne[l] = float(parts[mini(int(comptes.get(l, {}).get(kind, 0)), parts.size() - 1)])
	if par_ligne.values().all(func(p: float): return p >= 1.0): return []
	if par_ligne.values().all(func(p: float): return is_equal_approx(p, par_ligne[lignes[0]])): return [["", par_ligne[lignes[0]]]]
	var out: Array = []
	for l: String in lignes:
		if par_ligne[l] < 1.0: out.append([l, par_ligne[l]])
	return out

static func eteinte(reduits: Array) -> bool:
	return reduits.size() == 1 and str(reduits[0][0]).is_empty() and float(reduits[0][1]) <= 0.0

## Signe « ½ » (ou « 0 ») d'une séance répétée, calé à droite sur `droite` ; rend la largeur prise.
static func signes(parent: Control, droite: float, y: float, reduits: Array, teintes: Dictionary, id: String) -> float:
	var x := droite
	for k in range(reduits.size() - 1, -1, -1):
		var camp := str(reduits[k][0])
		var w := 40.0 if camp.is_empty() else 58.0
		var pastille := _aplat(parent, Rect2(x - w, y, w, 32), Charte.ENCRE, 16)
		pastille.name = id if reduits.size() == 1 else "%s_%s" % [id, camp]
		pastille.set_meta("part", float(reduits[k][1]))
		if not camp.is_empty(): _aplat(pastille, Rect2(9, 9, 14, 14), teintes[camp], 2)
		var l := D.text(pastille, w - 20.0, 24, "½" if float(reduits[k][1]) > 0.0 else "0", 24, Charte.IVOIRE, 800, 28, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.tooltip_text = ""
		x -= w + 4.0
	return droite - x

## Aplat sans ombre ni bordure (pastille, carré de ligne, cran de jauge).
static func _aplat(parent: Control, r: Rect2, couleur: Color, rayon: int) -> Panel:
	var p := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(maxi(1, C.px(rayon)))
	style.anti_aliasing = true
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	D.place(p, r)
	return p
