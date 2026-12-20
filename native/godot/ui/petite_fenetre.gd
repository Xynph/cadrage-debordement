extends RefCounted
## Petites fenêtres (règle de Léo du 21/11/2026 : permises si elles restent visuelles) et la touche Échap.
## Toute petite fenêtre s'enregistre ici ; Échap ferme d'abord la plus récente encore visible et ne fait rien d'autre.
## Sans petite fenêtre ouverte, Échap garde son rôle (menu de la carrière, menu du match, retour d'une sous-page).
## Exemple, à l'ouverture d'une fenêtre : `PetiteFenetre.enregistrer(calque, fermer_ma_fenetre)`.
## Les gestionnaires d'Échap (main.gd, raccourcis_clavier.gd, contextual/director.gd, contextual/live_view.gd)
## appellent `PetiteFenetre.fermer_derniere(get_tree())` avant leur propre action.

const GROUPE := &"petite_fenetre"
const FERMER := &"petite_fenetre_fermer"

## Inscrit `fenetre` (le calque ou le panneau affiché) ; `fermer` la referme proprement. Sans `fermer`, la fenêtre est
## libérée. L'ordre d'inscription fait foi : la dernière ouverte est la première fermée.
static func enregistrer(fenetre: Node, fermer: Callable = Callable()) -> void:
	if fenetre == null: return
	var premiere_fois := not fenetre.is_in_group(GROUPE)
	fenetre.add_to_group(GROUPE)
	fenetre.set_meta(FERMER, fermer)
	fenetre.set_meta(&"petite_fenetre_ordre", Time.get_ticks_usec())
	# Ouverture en fondu (140 ms, composant commun fenetre_douce.gd) ; une fenêtre réinscrite ne rejoue pas l'entrée.
	if premiere_fois and fenetre is CanvasItem: preload("res://ui/fenetre_douce.gd").entrer(fenetre as CanvasItem)

## Une petite fenêtre est-elle ouverte (visible, pas en cours de libération) ?
static func ouverte(arbre: SceneTree) -> Node:
	if arbre == null: return null
	var derniere: Node = null
	var ordre := -1
	for noeud: Node in arbre.get_nodes_in_group(GROUPE):
		if noeud.is_queued_for_deletion() or not noeud.is_inside_tree(): continue
		if noeud is CanvasItem and not (noeud as CanvasItem).is_visible_in_tree(): continue
		var rang := int(noeud.get_meta(&"petite_fenetre_ordre", 0))
		if rang >= ordre:
			ordre = rang
			derniere = noeud
	return derniere

## Calques qui captent l'interaction sans entrer dans la pile d'Échap (bulle et aide de Gabi, panneau de conversation,
## qui gèrent Échap eux-mêmes) : tant que l'un est visible, 1 à 9 et Espace restent muets (raccourcis_clavier.gd).
const MUET := &"raccourcis_muets"

## Inscrit `calque` : visible, il rend muets les raccourcis du bureau ; caché ou libéré, il ne compte plus.
## `zone` : nœud dont les contrôles gardent Espace (par défaut le calque lui-même), p. ex. Gabi entier pour son aide.
static func rendre_muet(calque: Node, zone: Node = null) -> void:
	if calque == null: return
	calque.add_to_group(MUET)
	if zone != null: calque.set_meta(&"raccourcis_muets_zone", zone)

## Un calque inscrit par `rendre_muet` est-il visible à l'écran ?
static func muet(arbre: SceneTree) -> bool:
	if arbre == null: return false
	for noeud: Node in arbre.get_nodes_in_group(MUET):
		if noeud.is_queued_for_deletion() or not noeud.is_inside_tree(): continue
		if noeud is CanvasItem and not (noeud as CanvasItem).is_visible_in_tree(): continue
		return true
	return false

## `noeud` (le contrôle ciblé au clavier) est-il dans une petite fenêtre ouverte ou un calque muet visible ?
static func dans_calque(arbre: SceneTree, noeud: Node) -> bool:
	if arbre == null or noeud == null: return false
	for groupe: StringName in [GROUPE, MUET]:
		for calque: Node in arbre.get_nodes_in_group(groupe):
			if calque is CanvasItem and not (calque as CanvasItem).is_visible_in_tree(): continue
			var zone: Variant = calque.get_meta(&"raccourcis_muets_zone", calque)
			if not (zone is Node and is_instance_valid(zone)): zone = calque
			if zone == noeud or (zone as Node).is_ancestor_of(noeud): return true
	return false

## Ferme la petite fenêtre ouverte la plus récente ; true si une fenêtre a été fermée (Échap s'arrête là).
static func fermer_derniere(arbre: SceneTree) -> bool:
	var fenetre := ouverte(arbre)
	if fenetre == null: return false
	var fermer: Variant = fenetre.get_meta(FERMER, Callable())
	fenetre.remove_from_group(GROUPE)
	var terminer := func():
		if fermer is Callable and (fermer as Callable).is_valid(): (fermer as Callable).call()
		elif is_instance_valid(fenetre): fenetre.queue_free()
	# Fermeture en fondu (70 ms) ; pendant l'entrée, ou en mouvement réduit, la fenêtre se ferme net.
	if fenetre is CanvasItem: preload("res://ui/fenetre_douce.gd").sortir(fenetre as CanvasItem, terminer)
	else: terminer.call()
	return true
