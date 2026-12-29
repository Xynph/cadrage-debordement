extends RefCounted
## Recherche de nœuds d'une classe sous une racine, sans parcourir la page nœud par nœud depuis GDScript (un écran chargé
## compte 1 000 à 2 600 nœuds : 10 à 40 ms par parcours, et certains sont refaits à chaque image). Même résultat, dans le
## même ordre, qu'un parcours récursif de `get_children()` : les nœuds internes du moteur (menu d'un OptionButton, barres
## d'un défilement…) n'en font pas partie.

## Faux si le chemin de `racine` à `noeud` passe par un enfant interne ou par un nœud que refuse `arret`.
static func _public(racine: Node, noeud: Node, arret: Callable) -> bool:
	var courant := noeud
	while courant != racine:
		var parent := courant.get_parent()
		if parent == null: return false
		if not courant in parent.get_children(): return false
		if courant != noeud and arret.is_valid() and arret.call(courant): return false
		courant = parent
	return true

## Fenêtres (Window) affichées sous `racine`, infobulles comprises.
static func fenetres_visibles(racine: Node) -> Array[Node]:
	var trouvees: Array[Node] = []
	for fenetre: Node in racine.find_children("*", "Window", true, false):
		if (fenetre as Window).visible and _public(racine, fenetre, Callable()): trouvees.append(fenetre)
	return trouvees

## Défilements (ScrollContainer) sous `racine`, hors de ceux que contient une fenêtre.
static func defilements(racine: Node) -> Array[Node]:
	var trouves: Array[Node] = []
	for defile: Node in racine.find_children("*", "ScrollContainer", true, false):
		if _public(racine, defile, func(n: Node) -> bool: return n is Window): trouves.append(defile)
	return trouves

## `noeud` est-il sous `racine` (ou la racine), sans fenêtre entre les deux ?
static func hors_fenetre(racine: Node, noeud: Node) -> bool:
	if noeud == racine: return true
	return racine.is_ancestor_of(noeud) and not noeud is Window and _public(racine, noeud, func(n: Node) -> bool: return n is Window)
