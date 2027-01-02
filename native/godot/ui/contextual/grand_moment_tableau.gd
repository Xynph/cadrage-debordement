extends Control
## Le panneau à volets de la montée : trois rangées de cases, une lettre par case. L'ancienne division s'affiche, puis les volets
## tournent de gauche à droite jusqu'à la nouvelle. Tout dépend du seul `avance` (secondes depuis le premier volet).
const Charte = preload("res://ui/charte.gd")
const RANGS := 3
const PAS := .055          # durée d'un volet
const DECALE := .045       # retard d'une case sur la précédente
const LETTRES := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
var colonnes := 12
var _avant: Array = []
var _apres: Array = []
var avance := -1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Nom en trois rangées au plus, coupé aux mots, centré.
static func decouper(nom: String, largeur: int) -> Array:
	var lignes: Array = []
	if nom.length() <= largeur: return [nom.to_upper()]
	var mots := nom.to_upper().split(" ", false)
	# « Division d’accession française » : un mot par rangée tant qu'il y a la place, sinon les mots courts se serrent.
	var serre := mots.size() > RANGS
	for mot: String in mots:
		if serre and not lignes.is_empty() and str(lignes[-1]).length() + 1 + mot.length() <= largeur: lignes[-1] += " " + mot
		else: lignes.append(mot)
	while lignes.size() > RANGS:
		lignes[RANGS - 1] += " " + str(lignes[RANGS])
		lignes.remove_at(RANGS)
	return lignes

static func _grille(nom: String, saison: String, largeur: int) -> Array:
	var lignes := decouper(nom, largeur)
	# Une rangée libre en bas : la saison.
	if lignes.size() < RANGS and not saison.is_empty():
		while lignes.size() < RANGS - 1: lignes.append("")
		lignes.append(saison)
	var haut := (RANGS - lignes.size()) / 2
	var cases: Array = []
	for r in RANGS:
		var texte := str(lignes[r - haut]).left(largeur) if r >= haut and r - haut < lignes.size() else ""
		var gauche := (largeur - texte.length()) / 2
		for c in largeur: cases.append(texte[c - gauche] if c >= gauche and c - gauche < texte.length() else " ")
	return cases

func regler(avant: String, apres: String, saison_avant := "", saison_apres := "") -> void:
	colonnes = 12
	for nom: String in [avant, apres]:
		for l: Variant in decouper(nom, 12): colonnes = clampi(maxi(colonnes, str(l).length()), 12, 16)
	_avant = _grille(avant, saison_avant, colonnes)
	_apres = _grille(apres, saison_apres, colonnes)

func duree() -> float: return DECALE * (colonnes - 1 + RANGS * 3) + PAS * 9.0

func montrer(t: float) -> void:
	if is_equal_approx(t, avance): return
	avance = t
	queue_redraw()

func lettre(i: int, t: float) -> Array:
	var tours := 4 + (i * 7) % 5
	var x := (t - DECALE * (i % colonnes + 3 * (i / colonnes))) / PAS
	if x <= 0.0: return [_avant[i], 1.0]
	if x >= tours: return [_apres[i], 1.0]
	var n := int(x)
	var phase := x - n
	var montre: String = (_avant[i] if n == 0 else LETTRES[(i * 11 + n * 5) % 26]) if phase < .5 else (_apres[i] if n == tours - 1 else LETTRES[(i * 11 + (n + 1) * 5) % 26])
	return [montre, absf(cos(PI * phase))]

func _draw() -> void:
	if _avant.is_empty(): return
	var pas := Vector2(size.x / colonnes, size.y / RANGS)
	var boite := pas * Vector2(.93, .93)
	var police: Font = Charte.TITRE_EXTRA
	var corps := int(boite.y * .82)
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color("151b1b")
	fond.set_corner_radius_all(maxi(2, int(boite.x * .09)))
	for i in _avant.size():
		var coin := Vector2(i % colonnes, i / colonnes) * pas + (pas - boite) / 2.0
		draw_style_box(fond, Rect2(coin, boite))
		draw_rect(Rect2(coin + Vector2(0, boite.y * .5), Vector2(boite.x, boite.y * .48)), Color(1, 1, 1, .035))
		var l := lettre(i, avance)
		var milieu := coin + boite / 2.0
		if str(l[0]) != " ":
			var large := police.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
			var k := minf(1.0, boite.x * .86 / maxf(large, 1.0))
			draw_set_transform(milieu, 0.0, Vector2(k, maxf(.04, float(l[1]))))
			var clair := .55 + .45 * float(l[1])
			draw_string(police, Vector2(-large / 2.0, (police.get_ascent(corps) - police.get_descent(corps)) / 2.0), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Color(.97 * clair, .94 * clair, .85 * clair))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# La charnière coupe chaque lettre en deux volets.
		draw_rect(Rect2(milieu.x - boite.x / 2.0, milieu.y - size.y * .003, boite.x, maxf(1.0, size.y * .006)), Color(0, 0, 0, .78))
