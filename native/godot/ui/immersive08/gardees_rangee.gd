extends RefCounted
## Rangée de recherches gardées (Recrutement, Effectif, Statistiques) : une pastille nommée par recherche, un clic la
## rappelle, la croix la retire ; quatre par rangée au plus, mots abrégés au besoin. Même rangée partout (recherches_gardees.gd).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Gardees = preload("res://ui/immersive08/recherches_gardees.gd")
const Pastille = preload("res://ui/immersive08/pastille_action.gd")
const PAR_RANGEE := 4
const PAS := 48.0

## Hauteur (unités) que la rangée ajoute sous les filtres : rien sans recherche gardée.
static func hauteur(nombre: int) -> float:
	return 0.0 if nombre <= 0 else 48.0 + PAS * float((nombre - 1) / PAR_RANGEE)

## Construit la rangée `nom` dans `parent`, de `x` à `x_fin`, à partir de `y` (haut d'une pastille). `active` : indice de la
## recherche affichée (-1 : aucune). `rappeler(c, i)` et `retirer(i)` agissent par les commandes de l'écran, jamais sur le jeu.
static func poser(parent: Control, famille: String, nom: String, x: float, x_fin: float, y: float, active: int, rappeler: Callable, retirer: Callable, compact: bool = false) -> Control:
	var recherches := Gardees.liste(parent.get("app"), famille)
	var rangee := Control.new()
	rangee.name = nom
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rangee)
	var icone := C.icon("save", 20, Charte.IVOIRE_3)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(icone)
	D.place(icone, Rect2(x, y + 7, 20, 20))
	x += 30.0
	var croix := Pastille.largeur("", true)
	var maximum := (x_fin - x) / mini(recherches.size(), PAR_RANGEE) - croix - 16.0
	# Les mots s'abrègent jusqu'à tenir : un second passage resserre si une pastille déborde encore.
	for passage in 3:
		var depasse := _remplir(rangee, famille, recherches, x, y, maximum, active, rappeler, retirer, compact)
		if depasse <= x_fin: break
		maximum -= (depasse - x_fin) + 4.0
		for enfant: Node in rangee.get_children():
			if enfant != icone:
				rangee.remove_child(enfant)
				enfant.queue_free()
	return rangee

## Pose les pastilles ; rend le bord droit le plus loin atteint (unités).
static func _remplir(rangee: Control, famille: String, recherches: Array, debut: float, y: float, maximum: float, active: int, rappeler: Callable, retirer: Callable, compact: bool) -> float:
	var x := debut
	var fin := debut
	for i in recherches.size():
		if i > 0 and i % PAR_RANGEE == 0:
			x = debut
			y += PAS
		var c: Dictionary = recherches[i]
		var entier := Gardees.libelle(c, famille)
		var texte := entier
		# Statistiques : sans la place, le nom seul de la vue (« Défense »), plus lisible qu'un mot coupé.
		if famille == Gardees.STATS and Pastille.largeur(texte, true) > maximum: texte = Gardees.libelle(c, famille, true)
		while texte.length() > 4 and Pastille.largeur(texte, true) > maximum: texte = texte.left(texte.length() - 2).strip_edges() + "…"
		var b := Pastille.creer(rangee, x, y, texte, "search", "SavedSearch_%d" % i, Charte.IVOIRE, func(): rappeler.call(c, i), i == active, false, compact)
		b.accessibility_name = entier + (" · actif" if i == active else "")
		x += b.size.x / C.density + 2.0
		var supprimer := Pastille.creer(rangee, x, y, "", "close", "SavedSearchDelete_%d" % i, Charte.IVOIRE_2, func(): retirer.call(i), false, false, compact)
		supprimer.accessibility_name = "Supprimer la recherche · " + entier
		x += supprimer.size.x / C.density
		fin = maxf(fin, x)
		x += 14.0
	return fin
