extends RefCounted
## Entraînement › bilan d'une semaine (22/12/2026) : un bandeau sous les sept jours, ce que le programme de la semaine
## change par rapport à la semaine moyenne du staff — fatigue, condition, risque de blessure, progression des avants et
## des trois-quarts, puis organisation et moral quand ils bougent. Tendance en trois crans de flèches
## (fleches_effet.gd), jamais le chiffre ; tiret : comme la semaine du staff. Une valeur propre à chaque ligne
## (progression, et fatigue / condition / risque d'une semaine posée par camp quand ils diffèrent) s'écrit
## « MOT [AV] flèches [3/4] flèches ». Données : model.calendarPlanning.weeks[lundi] ; carrière à vrais choix :
## calendarPlanning.vraisChoix (progression comptée autour de la semaine moyenne du staff, part gardée par une séance
## répétée : signe « ½ » puis « 0 », avec l'icône de la famille). Coordonnées en unités du gabarit.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const FE = preload("res://ui/fleches_effet.gd")

const HAUTEUR := 40.0
const AXES := ["fatigue", "condition", "blessure", "progression", "cohesion", "moral"]
## Axe → [mot, icône, sens favorable (+1 : la hausse est bonne)].
const AXE := {
	"fatigue": ["FATIGUE", "train", -1],
	"condition": ["CONDITION", "heart", 1],
	"blessure": ["BLESSURE", "warning", -1],
	"progression": ["PROGRESSION", "rating", 1],
	"cohesion": ["ORGANISATION", "tactic", 1],
	"moral": ["MORAL", "people", 1],
}
const TOUJOURS := ["fatigue", "condition", "blessure", "progression"]
const LIGNES := ["avants", "arrieres"]
const SIGLE := {"avants": "AV", "arrieres": "3/4"}
## Rouge des tendances défavorables, un peu moins saturé que l'alerte.
const DEFAVORABLE := Color("d98271")

## Carrière à vrais choix : le dictionnaire du moteur, vide sinon.
static func vrais_choix(app: Control) -> Dictionary:
	var v: Variant = app.model.get("calendarPlanning", {}).get("vraisChoix")
	return v if v is Dictionary else {}

## Valeurs d'un axe pour la semaine : une valeur, ou deux (avants, trois-quarts) quand elle est propre à chaque ligne.
static func valeurs(app: Control, lundi: String, cle: String) -> Array:
	var semaines: Variant = app.model.get("calendarPlanning", {}).get("weeks")
	var e: Variant = semaines.get(lundi) if semaines is Dictionary else null
	if cle == "progression":
		if not e is Dictionary: return [0.0, 0.0]
		var moyenne := float(vrais_choix(app).get("moyenneStaff", 0))
		return [float(e.get("avants", 0)) - moyenne, float(e.get("arrieres", 0)) - moyenne]
	if not e is Dictionary: return [0.0]
	var camps: Variant = e.get("camps")
	if camps is Dictionary and cle in ["fatigue", "condition", "blessure"]:
		var a := float(camps.get("avants", {}).get(cle, 0))
		var b := float(camps.get("arrieres", {}).get(cle, 0))
		if FE.fleches(a) != FE.fleches(b): return [a, b]
		return [a]
	return [float(e.get(cle, 0))]

static func teinte(cle: String, v: float) -> Color:
	return Charte.GAIN if (v > 0.0) == (int(AXE[cle][2]) > 0) else DEFAVORABLE

## Pose le bandeau dans `vue` (le calendrier) : `r` = bande sous les jours, `x_debut` = début des pastilles.
static func poser(vue: Control, app: Control, lundi: String, rang: int, r: Rect2, x_debut: float, teintes: Dictionary) -> void:
	var bande := Control.new()
	bande.name = "TrainingWeekEffects_%d" % rang
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vue.add_child(bande)
	D.place(bande, r)
	var gauche := x_debut - r.position.x
	var titre := _mot(bande, 0, r.size.y / 2 + 8, "EFFETS", 22, Charte.IVOIRE_2)
	titre.position.x = C.px((gauche - 12.0) / 2.0) - titre.size.x / 2.0
	var fond := _aplat(bande, Rect2(gauche, 0, r.size.x - gauche, r.size.y), Charte.PANNEAU_2, Charte.RAYON_PETIT)
	fond.name = "TrainingWeekEffectsBand_%d" % rang
	# Icônes d'abord ; si le bandeau déborde (toutes les valeurs propres à chaque ligne), les mots seuls.
	for icones: bool in [true, false]:
		for enfant: Node in fond.get_children():
			fond.remove_child(enfant)
			enfant.free()
		var x := 16.0
		for cle: String in AXES:
			var v := valeurs(app, lundi, cle)
			if cle not in TOUJOURS and v.all(func(n: float): return FE.niveau(n) == 0): continue
			x = _groupe(fond, x, r.size.y, cle, v, "TrainingWeekEffect_%d_%s" % [rang, cle], teintes, icones) + (40.0 if icones else 26.0)
		if x - 26.0 <= r.size.x - gauche: break

## Un effet : icône, mot, puis les flèches (précédées du sigle de la ligne quand la valeur lui est propre). Rend la fin.
static func _groupe(fond: Control, x0: float, h: float, cle: String, v: Array, id: String, teintes: Dictionary, icones: bool) -> float:
	var groupe := Control.new()
	groupe.name = id
	groupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	groupe.set_meta("valeurs", v)
	groupe.set_meta("tendance", v.map(func(n: float): return FE.fleches(n)))
	fond.add_child(groupe)
	var x := 0.0
	if icones:
		var image := C.icon(str(AXE[cle][1]), 28, Charte.IVOIRE)
		groupe.add_child(image)
		D.place(image, Rect2(x, h / 2 - 14, 28, 28))
		x += 36.0
	var mot := _mot(groupe, x, h / 2 + 8, str(AXE[cle][0]), 22, Charte.IVOIRE)
	x += mot.size.x / C.density + 12.0
	for k in v.size():
		if v.size() > 1:
			var sigle := str(SIGLE[LIGNES[k]])
			var l := _mot(groupe, x + 8, h / 2 + 8, sigle, 22, Charte.ENCRE)
			var w := l.size.x / C.density + 16.0
			var puce := _aplat(groupe, Rect2(x, h / 2 - 15, w, 30), teintes[LIGNES[k]], 6)
			puce.name = "%s_%s" % [id, LIGNES[k]]
			groupe.move_child(puce, l.get_index())
			x += w + 8.0
		x = _fleches(groupe, x, h, cle, float(v[k])) + (18.0 if k < v.size() - 1 else 0.0)
	D.place(groupe, Rect2(x0, 0, x, h))
	return x0 + x

## Trois emplacements fixes : flèches allumées selon l'ampleur, les autres en gris ; tiret franc sans écart.
static func _fleches(groupe: Control, x: float, h: float, cle: String, v: float) -> float:
	var n := FE.niveau(v)
	var pas := 22.0
	if n == 0:
		_aplat(groupe, Rect2(x + 6, h / 2 - 2, 3 * pas - 12, 4), Charte.IVOIRE_2, 2)
		return x + 3 * pas
	for i in 3:
		var l := D.text(groupe, x + i * pas + pas / 2, h / 2 + 8, "▲" if v > 0.0 else "▼", 22, teinte(cle, v) if i < n else Color(Charte.IVOIRE, .16), 700, pas, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.tooltip_text = ""
	return x + 3 * pas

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
	for l: String in LIGNES:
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

## Signe d'une séance répétée, calé à droite sur `droite` : icône de la famille (celle des séances) puis « ½ » ou « 0 »,
## et le sigle de la ligne quand une seule est touchée. `icone` : fabrique (famille, taille) → TextureRect. Rend la largeur.
static func signes(parent: Control, droite: float, y: float, reduits: Array, teintes: Dictionary, id: String, kind: String, icone: Callable) -> float:
	var x := droite
	for k in range(reduits.size() - 1, -1, -1):
		var camp := str(reduits[k][0])
		var w := 68.0 if camp.is_empty() else 112.0
		var pastille := _aplat(parent, Rect2(x - w, y, w, 32), Charte.ENCRE, 16)
		pastille.name = id if reduits.size() == 1 else "%s_%s" % [id, camp]
		pastille.set_meta("part", float(reduits[k][1]))
		pastille.set_meta("famille", kind)
		var gauche := 10.0
		if not camp.is_empty():
			var sigle := _mot(pastille, 16, 24, str(SIGLE[camp]), 20, Charte.ENCRE)
			var puce := _aplat(pastille, Rect2(8, 4, 42, 24), teintes[camp], 12)
			pastille.move_child(puce, sigle.get_index())
			sigle.position.x = C.px(29) - sigle.size.x / 2.0
			gauche = 54.0
		var image: TextureRect = icone.call(kind, 22.0)
		image.self_modulate = Charte.IVOIRE
		image.name = "Famille"
		pastille.add_child(image)
		D.place(image, Rect2(gauche, 5, 22, 22))
		var l := D.text(pastille, w - 20.0, 24, "½" if float(reduits[k][1]) > 0.0 else "0", 24, Charte.IVOIRE, 800, 28, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.tooltip_text = ""
		x -= w + 4.0
	return droite - x

## Aplat sans ombre ni bordure (bandeau, puce de ligne, pastille).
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
