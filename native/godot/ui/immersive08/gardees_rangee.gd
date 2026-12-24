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

## Pastilles par rangée : quatre ; trois à l'Effectif, où les mots des filtres (« 1-3 Piliers · Talon · Sous surveillance »)
## sont longs et ne doivent jamais être coupés.
static func par_rangee(famille: String) -> int:
	return 3 if famille == Gardees.EFFECTIF else PAR_RANGEE

## Hauteur (unités) que la rangée ajoute sous les filtres : rien sans recherche gardée.
static func hauteur(nombre: int, famille: String = "") -> float:
	return 0.0 if nombre <= 0 else 48.0 + PAS * float((nombre - 1) / par_rangee(famille))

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
	var par := par_rangee(famille)
	var par_ligne := mini(recherches.size(), par)
	var maximum := (x_fin - x) / par_ligne - croix - 16.0
	# Les mots s'abrègent jusqu'à tenir : si une pastille déborde encore, la place manquante est partagée entre celles de la
	# rangée et on recommence ; le dernier passage reste posé (jamais de rangée vidée).
	for passage in 8:
		var depasse := _remplir(rangee, famille, recherches, x, y, maximum, active, rappeler, retirer, compact, par)
		if depasse <= x_fin or passage == 7: break
		maximum -= (depasse - x_fin) / float(par_ligne) + 2.0
		for enfant: Node in rangee.get_children():
			if enfant != icone:
				rangee.remove_child(enfant)
				enfant.queue_free()
	return rangee

## Pose les pastilles ; rend le bord droit le plus loin atteint (unités).
static func _remplir(rangee: Control, famille: String, recherches: Array, debut: float, y: float, maximum: float, active: int, rappeler: Callable, retirer: Callable, compact: bool, par: int) -> float:
	var x := debut
	var fin := debut
	var mesure: Callable = Pastille.largeur_compacte if compact else Pastille.largeur
	for i in recherches.size():
		if i > 0 and i % par == 0:
			x = debut
			y += PAS
		var c: Dictionary = recherches[i]
		var entier := Gardees.libelle(c, famille)
		var texte := entier
		# Statistiques : sans la place, le nom seul de la vue (« Défense »), plus lisible qu'un mot coupé.
		if famille == Gardees.STATS and float(mesure.call(texte, true)) > maximum: texte = Gardees.libelle(c, famille, true)
		while texte.length() > 4 and float(mesure.call(texte, true)) > maximum: texte = texte.left(texte.length() - 2).strip_edges() + "…"
		var b := Pastille.creer(rangee, x, y, texte, "search", "SavedSearch_%d" % i, Charte.IVOIRE, func(): rappeler.call(c, i), i == active, false, compact)
		b.accessibility_name = entier + (" · actif" if i == active else "")
		# Compact : largeur calculée (la taille lue peut encore être celle d'avant la reprise en main du thème).
		x += (float(mesure.call(texte, true)) if compact else b.size.x / C.density) + 2.0
		var supprimer := Pastille.creer(rangee, x, y, "", "close", "SavedSearchDelete_%d" % i, Charte.IVOIRE_2, func(): retirer.call(i), false, false, compact)
		supprimer.accessibility_name = "Supprimer la recherche · " + entier
		x += Pastille.largeur("", true) if compact else supprimer.size.x / C.density
		fin = maxf(fin, x)
		x += 14.0
		_voisins(rangee, i, recherches.size())
	return fin

## Clavier et manette : l'ordre suit la rangée, pastille → sa croix → pastille suivante (et à rebours).
static func _voisins(rangee: Control, i: int, total: int) -> void:
	var b := rangee.get_node("SavedSearch_%d" % i) as Button
	var croix := rangee.get_node("SavedSearchDelete_%d" % i) as Button
	b.focus_neighbor_right = NodePath("../SavedSearchDelete_%d" % i)
	b.focus_next = b.focus_neighbor_right
	croix.focus_neighbor_left = NodePath("../SavedSearch_%d" % i)
	croix.focus_previous = croix.focus_neighbor_left
	if i > 0:
		b.focus_neighbor_left = NodePath("../SavedSearchDelete_%d" % (i - 1))
		b.focus_previous = b.focus_neighbor_left
		var precedente := rangee.get_node("SavedSearchDelete_%d" % (i - 1)) as Button
		precedente.focus_neighbor_right = NodePath("../SavedSearch_%d" % i)
		precedente.focus_next = precedente.focus_neighbor_right
