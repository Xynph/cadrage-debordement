extends RefCounted
## Audit de l'alternance des lignes (une ligne sur deux légèrement plus claire, ui/survol_ligne.gd) : repère les listes de
## 4 lignes ou plus de l'écran affiché et dit lesquelles n'ont pas la rayure commune. Sert à la suite
## tests/godot-alternance-partout.gd et aux captures (tools/ecrans-filmes/visite.gd, CD_FILM_AUDIT_LIGNES=1).
##
## Une « liste » est un groupe d'au moins 4 lignes empilées : même parent, même colonne gauche et même largeur, qui portent
## chacune au moins deux textes côte à côte (ou un bouton à texte), ou les lignes d'une grille (GridContainer). Une ligne est
## « rayée » quand elle porte le composant commun (nœud SurvolLigne), quand un panneau de rayure (même crème que
## SurvolLigne.RAYURE) la recouvre, quand elle est dans un tableau dessiné (ui/socle/tableau.gd). Une liste est en règle quand au moins la moitié de ses lignes (arrondie à l'entier inférieur)
## sont rayées.

const SurvolLigne = preload("res://ui/survol_ligne.gd")
const MIN_LIGNES := 4
const HAUTEUR_MIN := 18.0
const HAUTEUR_MAX := 150.0
const LARGEUR_MIN := 200.0
const ECART_MAX := 40.0
## Distance au-dessus où chercher la ligne précédente d'une rayure (des en-têtes de groupe peuvent les séparer).
const PORTEE := 400.0

## Renvoie une entrée par liste de MIN_LIGNES lignes ou plus : {chemin, parent, lignes, rayees, en_regle, rect}.
static func auditer(racine: Node) -> Array:
	var controles: Array = []
	_collecter(racine, controles)
	var rayures: Array = []
	var tableaux: Array = []
	var composants := {}
	for c: Control in controles:
		if c.get_script() == SurvolLigne and c.get("ligne") != null and not c.sans_rayure:
			composants[c.ligne] = c.ligne.get_global_rect()
		if c.is_in_group("survol_tableau"): tableaux.append(c.get_global_rect())
		if (c is Panel or c is PanelContainer) and _est_rayure(c): rayures.append(c.get_global_rect())
	var listes: Array = []
	var par_parent := {}
	for c: Control in controles:
		if not _candidate(c): continue
		var parent := c.get_parent()
		if not par_parent.has(parent): par_parent[parent] = []
		par_parent[parent].append(c)
	for parent in par_parent:
		for suite in _suites(par_parent[parent]):
			listes.append(_bilan(parent, suite, composants, rayures, tableaux))
	for c: Control in controles:
		if c is GridContainer and c.columns >= 2:
			var grille := _lignes_de_grille(c)
			if grille.size() >= MIN_LIGNES: listes.append(_bilan(c, grille, composants, rayures, tableaux))
	return listes

## Rayures hors liste : une ligne peinte en rayure (rang impair) sans aucune autre ligne à rayure dans la même colonne
## juste au-dessus d'elle (tuiles côte à côte, repères d'une frise, étiquettes d'axe). Renvoie les chemins des nœuds fautifs.
static func hors_liste(racine: Node) -> Array:
	var controles: Array = []
	_collecter(racine, controles)
	var sortie: Array = []
	var fonds: Array = controles.filter(func(n: Control) -> bool: return n.get_script() == SurvolLigne and n.ligne != null)
	for c: Control in fonds:
		if c.sans_rayure or c.rang() % 2 != 1: continue
		var ligne: Control = c.ligne
		var r := ligne.get_global_rect()
		var dessus := false
		for autre: Control in fonds:
			if autre == c: continue
			var s: Rect2 = autre.ligne.get_global_rect()
			if absf(s.position.x - r.position.x) <= 4.0 and absf(s.size.x - r.size.x) <= 4.0 and s.position.y < r.position.y - 2.0 and r.position.y - s.end.y <= PORTEE:
				dessus = true
				break
		if not dessus: sortie.append(str(ligne.get_path()))
	return sortie

## Textes lisibles de l'audit : une ligne par liste hors règle.
static func rapport(listes: Array) -> Array:
	var sortie: Array = []
	for liste in listes:
		if liste.en_regle: continue
		sortie.append("%s|%d lignes|%d rayées|%s" % [liste.chemin, liste.lignes, liste.rayees, str(liste.rect)])
	return sortie

static func _collecter(noeud: Node, sortie: Array) -> void:
	if noeud is Node3D or noeud is Window and noeud != noeud.get_tree().root: return
	if noeud is Viewport and noeud != noeud.get_tree().root: return
	if noeud is CanvasItem and not (noeud as CanvasItem).is_visible_in_tree(): return
	if noeud is Control and not noeud is ScrollBar: sortie.append(noeud)
	for enfant in noeud.get_children(): _collecter(enfant, sortie)

static func _est_rayure(c: Control) -> bool:
	var style := c.get_theme_stylebox("panel")
	return style is StyleBoxFlat and (style as StyleBoxFlat).bg_color.is_equal_approx(SurvolLigne.RAYURE)

static func _textes(c: Control) -> Array:
	var cellules: Array = []
	if c is Button and not (c as Button).text.is_empty(): cellules.append(c)
	for t in c.find_children("*", "Control", true, false):
		if not (t as Control).is_visible_in_tree(): continue
		if (t is Label and not (t as Label).text.strip_edges().is_empty()) or (t is RichTextLabel and not (t as RichTextLabel).get_parsed_text().strip_edges().is_empty()) or (t is Button and not (t as Button).text.strip_edges().is_empty()):
			cellules.append(t)
	return cellules

static func _candidate(c: Control) -> bool:
	if c is Label or c is RichTextLabel or c is ScrollContainer or c is LineEdit or c is TextEdit or c is Range or c is TextureRect: return false
	if c.get_parent() == null or not c.get_parent() is Control: return false
	var r := c.get_global_rect()
	if r.size.y < HAUTEUR_MIN or r.size.y > HAUTEUR_MAX or r.size.x < LARGEUR_MIN: return false
	if c.name == &"SurvolLigne": return false
	var cellules := _textes(c)
	if c is Button and not (c as Button).text.is_empty(): return true
	if cellules.size() < 2: return false
	var xs := {}
	for t in cellules: xs[int(roundf((t as Control).get_global_rect().position.x / 12.0))] = true
	return xs.size() >= 2

## Suites de MIN_LIGNES lignes ou plus au même x et à la même largeur, l'une sous l'autre, à moins de ECART_MAX d'écart.
static func _suites(candidats: Array) -> Array:
	var sortie: Array = []
	var groupes := {}
	for c: Control in candidats:
		var r := c.get_global_rect()
		var cle := "%d|%d" % [int(roundf(r.position.x / 4.0)), int(roundf(r.size.x / 4.0))]
		if not groupes.has(cle): groupes[cle] = []
		groupes[cle].append(c)
	for cle in groupes:
		var liste: Array = groupes[cle]
		liste.sort_custom(func(a: Control, b: Control) -> bool: return a.get_global_rect().position.y < b.get_global_rect().position.y)
		var courante: Array = []
		for c: Control in liste:
			if not courante.is_empty():
				var avant := (courante[-1] as Control).get_global_rect()
				var ecart := c.get_global_rect().position.y - avant.end.y
				if ecart > ECART_MAX or ecart < -2.0:
					if courante.size() >= MIN_LIGNES: sortie.append(courante)
					courante = []
			courante.append(c)
		if courante.size() >= MIN_LIGNES: sortie.append(courante)
	return sortie

## Lignes d'une grille : un rectangle par rangée de cellules visibles (nœuds virtuels pour la couverture).
static func _lignes_de_grille(grille: GridContainer) -> Array:
	var cellules: Array = grille.get_children().filter(func(n: Node) -> bool: return n is Control and (n as Control).is_visible_in_tree())
	var rangees: Array = []
	var i := 0
	while i < cellules.size():
		var rangee: Array = cellules.slice(i, i + grille.columns)
		var rect: Rect2 = (rangee[0] as Control).get_global_rect()
		var textes := 0
		for cellule: Control in rangee:
			rect = rect.merge(cellule.get_global_rect())
			if cellule is Label and not (cellule as Label).text.strip_edges().is_empty(): textes += 1
			elif cellule is Button: textes += 1
			else: textes += _textes(cellule).size()
		if textes >= 2 and rect.size.y >= HAUTEUR_MIN and rect.size.y <= HAUTEUR_MAX: rangees.append({"rect": rect, "cellules": rangee})
		i += grille.columns
	return rangees

static func _rect(ligne: Variant) -> Rect2:
	return ligne.rect if ligne is Dictionary else (ligne as Control).get_global_rect()

static func _bilan(parent: Node, lignes: Array, composants: Dictionary, rayures: Array, tableaux: Array) -> Dictionary:
	var rayees := 0
	var englobant := Rect2()
	for i in lignes.size():
		var ligne = lignes[i]
		var rect := _rect(ligne)
		englobant = rect if i == 0 else englobant.merge(rect)
		var centre := rect.get_center()
		# Ligne de grille (onglet Groupes) : le composant est posé sur chaque cellule, plus étroite que la rangée.
		var rayee: bool = ligne is Dictionary and ligne.cellules.any(func(c: Control) -> bool: return composants.has(c))
		# Le composant peut être posé sur la ligne elle-même ou sur son bouton intérieur (ligne enveloppée).
		for zone in composants.values():
			if rayee: break
			if rect.grow(2.0).has_point((zone as Rect2).get_center()) and (zone as Rect2).size.y >= rect.size.y * .4 and (zone as Rect2).size.x >= rect.size.x * .6:
				rayee = true
				break
		if not rayee:
			for zone: Rect2 in rayures:
				if zone.has_point(centre) or zone.grow(2.0).encloses(rect.grow(-2.0)): rayee = true; break
		if not rayee:
			for zone: Rect2 in tableaux:
				if zone.has_point(centre): rayee = true; break
		if rayee: rayees += 1
	var ligne_parent := parent as Node
	var chemin := str(ligne_parent.get_path()) if ligne_parent != null and ligne_parent.is_inside_tree() else "?"
	return {"chemin": chemin, "parent": ligne_parent.name if ligne_parent != null else "", "lignes": lignes.size(), "rayees": rayees, "en_regle": rayees >= lignes.size() / 2, "rect": Rect2i(englobant)}
