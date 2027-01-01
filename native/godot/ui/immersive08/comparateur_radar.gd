extends RefCounted
## Comparateur en radar (idée FM27 n° 9, option A choisie par Léo le 23/11/2026) : deux joueurs, un
## radar à 8 axes rugby en deux couleurs (turquoise ● pour le premier, orange ■ pour le second : la forme du repère
## double toujours la couleur). Chaque axe est la moyenne d'attributs existants du moteur (attributesV2, 36 clés,
## chacune dans un seul axe), rien de nouveau n'est calculé par le moteur.
## Toile au centre de l'écran, entre les colonnes de comparateur_colonnes.gd (maquette A du 07/12/2026) ; clic sur un
## axe = petite fenêtre visuelle des attributs de l'axe en barres miroir. Valeur inconnue : « — » ; « ? » pour un joueur jamais
## observé dont les qualités sont cachées (Léo, 01/01/2027).
const C = preload("res://ui/immersive08/components.gd")
const Echelle = preload("res://ui/echelle_attributs.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Attributs = preload("res://ui/player_attributes.gd")
const Base = preload("res://ui/immersive08/recruitment_comparison.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Notation = preload("res://ui/notation_staff.gd")

## Axes dans l'ordre des aiguilles d'une montre depuis le haut : le haut du radar parle des avants (conquête, défense,
## physique), le bas des trois-quarts (vitesse, attaque, jeu au pied, technique).
const AXES := [
	["Défense", ["tackling", "jackal", "ruckClearout", "positioning", "discipline"]],
	["Physique", ["strength", "endurance", "explosiveness", "workRate"]],
	["Vitesse", ["acceleration", "topSpeed", "agility", "evasion"]],
	["Attaque", ["ballCarry", "offload", "passing", "vision"]],
	["Jeu au pied", ["kickDistance", "kickAccuracy", "goalAccuracy", "kickChase"]],
	["Technique", ["ballHandling", "receiving", "aerialAbility", "jumping"]],
	["Mental", ["decisions", "anticipation", "composure", "leadership", "teamwork"]],
	["Conquête", ["scrumTechnique", "hooking", "lineoutThrow", "lineoutJump", "lineoutLift", "maul"]],
]
const COULEURS := [Charte.REPOS, Charte.INTENSIF]
const MARQUES := ["●", "■"]
## Échelle du radar : 30 au centre, 100 au bord (les notes du moteur vivent entre 30 et 95).
const BAS := 30.0

static func libelle(cle: String) -> String:
	for groupe: Array in Attributs.GROUPS:
		for paire: Array in groupe[1]:
			if str(paire[0]) == cle: return str(paire[1])
	return cle

## Valeur d'un attribut, null si inconnu (joueur non observé).
static func attribut(joueur: Dictionary, cle: String) -> Variant:
	if joueur.is_empty(): return null
	var v: Variant = Base.value(joueur, "attribute:" + cle)
	return float(v) if Base.numeric(v) else null

## Moyenne arrondie des attributs de l'axe, null si l'un d'eux est inconnu.
static func axe(joueur: Dictionary, indice: int) -> Variant:
	var cles: Array = AXES[indice][1]
	var somme := 0.0
	for cle: String in cles:
		var v: Variant = attribut(joueur, cle)
		if v == null: return null
		somme += float(v)
	return roundf(somme / cles.size())

## Qualités en fourchette (option de carrière, player-knowledge.cjs) : {min, max} d'un attribut, {} sinon.
static func plage_attribut(joueur: Dictionary, cle: String) -> Dictionary:
	var plages: Variant = joueur.get("attributesV2Range")
	var p: Variant = plages.get(cle) if plages is Dictionary else null
	return p if p is Dictionary and Base.numeric(p.get("min")) and Base.numeric(p.get("max")) else {}

## Fourchette d'un axe : moyennes des bornes de ses attributs (arrondies), {} si l'un d'eux n'est pas en fourchette.
static func plage_axe(joueur: Dictionary, indice: int) -> Dictionary:
	var cles: Array = AXES[indice][1]
	var bas := 0.0
	var haut := 0.0
	for cle: String in cles:
		var p := plage_attribut(joueur, cle)
		if p.is_empty(): return {}
		bas += float(p.min)
		haut += float(p.max)
	return {"min": roundi(bas / cles.size()), "max": roundi(haut / cles.size())}

## Texte d'une valeur : « 45-49 » si le staff n'est pas encore sûr (même format que la fiche), le chiffre sinon.
static func texte_valeur(v: Variant, plage: Dictionary, inconnu: String = "—") -> String:
	if not plage.is_empty(): return Echelle.texte_plage(float(plage.min), float(plage.max))
	return _texte(v) if v != null else inconnu

## Texte d'une valeur inconnue de chacun des deux joueurs comparés.
static func _inconnus(joueurs: Array) -> Array:
	return range(2).map(func(k: int): return Attributs.inconnue(joueurs[k]) if joueurs.size() > k else "—")

static func axes(joueur: Dictionary) -> Array:
	var sortie: Array = []
	for i in AXES.size(): sortie.append(axe(joueur, i))
	return sortie

## Note du moteur au poste principal du joueur (positionRatings, sur 100) ; null si inconnue (joueur non observé).
static func note_poste(joueur: Dictionary) -> Variant:
	var postes: Variant = joueur.get("primaryPositions")
	var notes: Variant = joueur.get("positionRatings")
	if not postes is Array or (postes as Array).is_empty() or not notes is Dictionary: return null
	var v: Variant = (notes as Dictionary).get(str(int((postes as Array)[0])))
	return float(v) if Base.numeric(v) else null

## Note au poste principal en lettre du staff ({bas, haut}, une seule lettre depuis le 04/12/2026 ; jamais de chiffre).
static func lettre_poste(app: Control, joueur: Dictionary) -> Dictionary:
	if joueur.is_empty(): return {"bas": -1, "haut": -1}
	var postes: Variant = joueur.get("primaryPositions")
	var numero := int((postes as Array)[0]) if postes is Array and not (postes as Array).is_empty() and Base.numeric((postes as Array)[0]) else 0
	return Notation.lettre_poste(app.model, joueur, numero, bool(joueur.get("__own", false)))

static func _texte(v: Variant) -> String:
	return Echelle.texte(v) if v != null else "—"

## 0 ou 1 si un joueur a strictement plus, -1 sinon.
static func _meilleur(a: Variant, b: Variant) -> int:
	if a == null or b == null or float(a) == float(b): return -1
	return 0 if float(a) > float(b) else 1

static func _direction(i: int) -> Vector2:
	var angle := -PI / 2.0 + i * TAU / AXES.size()
	return Vector2(cos(angle), sin(angle))

## Radar dessiné (lecture seule, ne capte pas la souris) ; `choisi` éclaire un axe.
static func radar(parent: Control, centre: Vector2, rayon: float, series: Array, choisi: int, nom: String) -> Control:
	var zone := Control.new()
	zone.name = nom
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(zone)
	D.place(zone, Rect2(centre.x - rayon, centre.y - rayon, rayon * 2.0, rayon * 2.0))
	zone.draw.connect(func():
		var c := zone.size / 2.0
		var r := minf(zone.size.x, zone.size.y) / 2.0
		var epaisseur := maxf(1.0, C.density)
		var fond := PackedVector2Array()
		for i in AXES.size(): fond.append(c + _direction(i) * r)
		zone.draw_colored_polygon(fond, Color(Charte.NOIR_PANNEAU, .55))
		for k in range(1, 5):
			var anneau := PackedVector2Array()
			for i in AXES.size() + 1: anneau.append(c + _direction(i % AXES.size()) * r * k / 4.0)
			zone.draw_polyline(anneau, Color(Charte.IVOIRE, .24 if k == 4 else .09), epaisseur, true)
		for i in AXES.size():
			var vif := i == choisi
			zone.draw_line(c, c + _direction(i) * r, Color(Charte.IVOIRE, .55 if vif else .12), epaisseur * (3.0 if vif else 1.0), true)
		for s: Dictionary in series:
			var valeurs: Array = s.valeurs
			if valeurs.any(func(v): return v == null): continue
			var points := PackedVector2Array()
			for i in AXES.size():
				var part := clampf((float(valeurs[i]) - BAS) / (100.0 - BAS), .03, 1.0)
				points.append(c + _direction(i) * r * part)
			zone.draw_colored_polygon(points, Color(s.couleur, .20))
			var ferme := points.duplicate()
			ferme.append(points[0])
			zone.draw_polyline(ferme, s.couleur, epaisseur * 3.0, true)
			var cote := 7.0 * C.density
			for p: Vector2 in points:
				if int(s.rang) == 0: zone.draw_circle(p, cote, s.couleur)
				else: zone.draw_rect(Rect2(p - Vector2(cote, cote), Vector2(cote, cote) * 2.0), s.couleur)
	)
	zone.queue_redraw()
	return zone

static func _series(joueurs: Array) -> Array:
	var series: Array = []
	for i in mini(2, joueurs.size()):
		if (joueurs[i] as Dictionary).is_empty(): continue
		series.append({"rang": i, "couleur": COULEURS[i], "valeurs": axes(joueurs[i])})
	return series

## Toile au centre de l'écran (maquette A du 07/12/2026) : centre et rayon en unités du gabarit ; libellés des axes de
## côté larges de `largeur_axe` pour tenir entre les deux colonnes.
static func construire(_app: Control, page: Control, joueurs: Array, centre: Vector2, rayon: float, largeur_axe: float = 210.0) -> void:
	radar(page, centre, rayon, _series(joueurs), -1, "RadarDessin")
	for i in AXES.size():
		var d := _direction(i)
		var ancre := centre + d * (rayon + 58.0)
		var a: Variant = axe(joueurs[0], i) if joueurs.size() > 0 else null
		var b: Variant = axe(joueurs[1], i) if joueurs.size() > 1 else null
		var bouton := Button.new()
		bouton.name = "RadarAxe" + str(i)
		bouton.flat = true
		bouton.focus_mode = Control.FOCUS_ALL
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.accessibility_name = str(AXES[i][0])
		Kit.styler_ligne(bouton, Color.TRANSPARENT, false, Charte.PANNEAU_3, false)
		page.add_child(bouton)
		var largeur := 210.0 if absf(d.x) <= .3 else largeur_axe
		var x := ancre.x - largeur / 2.0
		if d.x > .3: x = ancre.x - 20.0
		elif d.x < -.3: x = ancre.x - largeur + 20.0
		D.place(bouton, Rect2(x, ancre.y - 40, largeur, 78))
		bouton.pressed.connect(func(): fenetre_axe(page, joueurs, i, bouton))
		var aligne := HORIZONTAL_ALIGNMENT_CENTER
		var tx := largeur / 2.0
		if d.x > .3:
			aligne = HORIZONTAL_ALIGNMENT_LEFT
			tx = 12.0
		elif d.x < -.3:
			aligne = HORIZONTAL_ALIGNMENT_RIGHT
			tx = largeur - 12.0
		var titre := D.text(bouton, tx, 32, str(AXES[i][0]).to_upper(), 24, Charte.IVOIRE, 800, largeur - 24, aligne)
		titre.add_theme_font_override("font", C.EXTRA_BOLD)
		titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gagnant := _meilleur(a, b)
		var pa := plage_axe(joueurs[0], i) if joueurs.size() > 0 else {}
		var pb := plage_axe(joueurs[1], i) if joueurs.size() > 1 else {}
		var vides := _inconnus(joueurs)
		var morceaux := [[texte_valeur(a, pa, vides[0]) + (" ▲" if gagnant == 0 else ""), COULEURS[0]], [texte_valeur(b, pb, vides[1]) + (" ▲" if gagnant == 1 else ""), COULEURS[1]]]
		var largeurs := [Kit.largeur(morceaux[0][0], 26) + 8.0, Kit.largeur(morceaux[1][0], 26)]
		var total: float = largeurs[0] + 18.0 + largeurs[1]
		var depart := tx - total / 2.0 if aligne == HORIZONTAL_ALIGNMENT_CENTER else (tx if aligne == HORIZONTAL_ALIGNMENT_LEFT else tx - total)
		for k in 2:
			if joueurs.size() <= k or (joueurs[k] as Dictionary).is_empty(): continue
			var chiffre := D.text(bouton, depart, 66, morceaux[k][0], 26, morceaux[k][1], 800)
			chiffre.name = "RadarAxe%dValeur%d" % [i, k]
			if not (pa if k == 0 else pb).is_empty(): chiffre.set_meta("fourchette", true)
			chiffre.add_theme_font_override("font", C.EXTRA_BOLD)
			chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
			depart += largeurs[k] + 18.0

## Petite fenêtre visuelle d'un axe : un attribut par ligne, barres miroir aux couleurs des deux joueurs.
static func fenetre_axe(page: Control, joueurs: Array, i: int, retour: Control) -> void:
	var cles: Array = AXES[i][1]
	var hauteur := 190.0 + cles.size() * 64.0 + 70.0
	var fond := Fenetre.ouvrir(page, "RadarAxeFenetre", str(AXES[i][0]).to_upper(), "", 1040, hauteur, func(): if is_instance_valid(retour): retour.grab_focus())
	var y := 96.0
	for k in mini(2, joueurs.size()):
		var joueur: Dictionary = joueurs[k]
		if joueur.is_empty(): continue
		var nom := D.text(fond, 40.0 if k == 0 else 1000.0, y + 28, (MARQUES[k] + "  " + Kit.casse(str(joueur.get("name", "")), true)) if k == 0 else (Kit.casse(str(joueur.get("name", "")), true) + "  " + MARQUES[k]), 24, COULEURS[k], 800, 420, HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		nom.add_theme_font_override("font", C.EXTRA_BOLD)
	y += 56.0
	var lignes: Array = []
	var j0: Dictionary = joueurs[0] if joueurs.size() > 0 else {}
	var j1: Dictionary = joueurs[1] if joueurs.size() > 1 else {}
	for cle: String in cles: lignes.append([libelle(cle), attribut(j0, cle), attribut(j1, cle), "RadarFenetreLigne_" + cle, plage_attribut(j0, cle), plage_attribut(j1, cle)])
	lignes.append(["Moyenne", axe(j0, i) if not j0.is_empty() else null, axe(j1, i) if not j1.is_empty() else null, "RadarFenetreMoyenne", plage_axe(j0, i) if not j0.is_empty() else {}, plage_axe(j1, i) if not j1.is_empty() else {}])
	# Plancher de 12 px (1280 × 720) : le libellé le plus long tient entre les deux barres, qui s'écartent d'autant.
	var entre := 110.0
	var corps := maxi(C.plancher, C.px(20))
	for ligne: Array in lignes: entre = maxf(entre, ceilf(C.BODY.get_string_size(str(ligne[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x / C.density / 2.0) + 10.0)
	for n in lignes.size():
		var ligne: Array = lignes[n]
		if n == lignes.size() - 1:
			D.line(fond, Vector2(40, y + 2), Vector2(1000, y + 2), Charte.FILET, 2)
			y += 10.0
		_ligne_miroir(fond, Rect2(40, y, 960, 56), str(ligne[0]), ligne[1], ligne[2], str(ligne[3]), n == lignes.size() - 1, ligne[4], ligne[5], entre, _inconnus(joueurs))
		y += 64.0

## Ligne miroir : libellé au centre, barre du premier joueur vers la gauche, du second vers la droite.
static func _ligne_miroir(parent: Control, zone: Rect2, titre: String, a: Variant, b: Variant, nom: String, gras: bool, pa: Dictionary = {}, pb: Dictionary = {}, entre: float = 110.0, vides: Array = ["—", "—"]) -> void:
	var milieu := zone.position.x + zone.size.x / 2.0
	var demi := 360.0 - entre
	var hb := 14.0
	var yb := zone.position.y + zone.size.y / 2.0 - hb / 2.0
	var gagnant := _meilleur(a, b)
	D.rect(parent, Rect2(milieu - entre - demi, yb, demi, hb), Charte.PANNEAU_3, 4)
	D.rect(parent, Rect2(milieu + entre, yb, demi, hb), Charte.PANNEAU_3, 4)
	if a != null:
		var la := demi * clampf(float(a) / 100.0, 0.0, 1.0)
		D.rect(parent, Rect2(milieu - entre - la, yb, la, hb), Color(COULEURS[0], 1.0 if gagnant != 1 else .55), 4)
	if b != null:
		var lb := demi * clampf(float(b) / 100.0, 0.0, 1.0)
		D.rect(parent, Rect2(milieu + entre, yb, lb, hb), Color(COULEURS[1], 1.0 if gagnant != 0 else .55), 4)
	var etiquette := D.text(parent, milieu, zone.position.y + 36, titre, 20 if not gras else 22, Charte.IVOIRE if gras else Charte.IVOIRE_2, 700 if gras else 500, 2.0 * entre - 10.0, HORIZONTAL_ALIGNMENT_CENTER, not gras)
	etiquette.name = nom
	var va := D.text(parent, milieu - entre - demi - 14, zone.position.y + 38, ("▲ " if gagnant == 0 else "") + texte_valeur(a, pa, vides[0]), 26, Echelle.couleur(a) if a != null else Charte.IVOIRE_3, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	va.add_theme_font_override("font", C.EXTRA_BOLD)
	va.name = nom + "_0"
	var vb := D.text(parent, milieu + entre + demi + 14, zone.position.y + 38, texte_valeur(b, pb, vides[1]) + (" ▲" if gagnant == 1 else ""), 26, Echelle.couleur(b) if b != null else Charte.IVOIRE_3, 800, 120)
	vb.add_theme_font_override("font", C.EXTRA_BOLD)
	vb.name = nom + "_1"
