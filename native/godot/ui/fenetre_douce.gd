extends RefCounted
## Ouverture et fermeture douces des fenêtres (choix de Léo du 20/12/2026, variante A) : fondu seul, 140 ms à l'entrée,
## 70 ms à la sortie, voile compris. Un seul composant : `petite_fenetre.gd` (`enregistrer`, `fermer_derniere`),
## `dilemme_fenetre.gd` et `coach_notes_view.gd` l'appellent ; aucun écran n'anime sa fenêtre lui-même.
## - Le panneau devient opaque dès 50 % du temps (jamais de texte fantôme sur le tableau derrière), le voile suit le fondu complet.
## - Interruptible : un clic ou une touche pendant le fondu le coupe net (état final) ; Échap pendant l'entrée ferme net (la garde le laisse au gestionnaire d'Échap).
## - 0 ms avec le réglage « mouvement réduit » (`reduced_motion`) ; aucun effet au survol, aucun flou, aucun glissement.
## - Sans affichage (`--headless`, tests) rien ne s'anime, sauf `forcer` (test de durée).

const ENTREE := 0.14
const SORTIE := 0.07
const ETAT := &"fenetre_douce_etat"
const TWEEN := &"fenetre_douce_tween"
const FIN := &"fenetre_douce_fin"
const APPLICATEUR := &"fenetre_douce_applicateur"
const GARDE := "FenetreDouceGarde"

## Tests de durée : anime même sans affichage.
static var forcer := false

## Réglage « mouvement réduit » (préférences de la partie, trouvées en remontant l'arbre jusqu'à la coque).
static func mouvement_reduit(noeud: Node) -> bool:
	var n: Node = noeud
	while n != null:
		var preferences: Variant = n.get("user_preferences")
		if preferences != null and preferences.get("data") is Dictionary:
			return bool(preferences.data.get("reduced_motion", false))
		n = n.get_parent()
	return false

static func actif(noeud: Node) -> bool:
	if noeud == null or not noeud.is_inside_tree(): return false
	if DisplayServer.get_name() == "headless" and not forcer: return false
	return not mouvement_reduit(noeud)

## Voile et panneau de la fenêtre (cadre commun `fenetre_visuelle.gd`) ; sinon la fenêtre entière.
static func _parties(cible: CanvasItem) -> Array:
	var voile := cible.find_child("*Voile", true, false) as CanvasItem
	var panneau := cible.find_child("*Panneau", true, false) as CanvasItem
	if voile != null and panneau != null: return [voile, panneau]
	return [null, cible]

## `visible` : 0 (rien) à 1 (pleinement affichée). Une fenêtre système (`Window`, qui n'a pas de transparence propre)
## fournit son `applicateur` (Callable prenant ce nombre) : voile, contenu et fond du cadre.
static func appliquer(cible: Node, visible: float) -> void:
	var propre: Variant = cible.get_meta(APPLICATEUR, Callable())
	if propre is Callable and (propre as Callable).is_valid():
		(propre as Callable).call(visible)
		return
	if not cible is CanvasItem: return
	var parties := _parties(cible as CanvasItem)
	if parties[0] != null:
		# Les parties peuvent être ajoutées après l'enregistrement : le calque lui-même ne reste jamais voilé.
		(cible as CanvasItem).modulate.a = 1.0
		(parties[0] as CanvasItem).modulate.a = visible
	(parties[1] as CanvasItem).modulate.a = minf(1.0, 2.0 * visible)

static func etat(cible: Node) -> StringName:
	return StringName(cible.get_meta(ETAT, &"")) if is_instance_valid(cible) else &""

## Fondu d'entrée de `cible` (la fenêtre qui vient de s'ouvrir). Sans effet si `actif` est faux.
static func entrer(cible: Node, applicateur: Callable = Callable(), duree := ENTREE) -> void:
	if applicateur.is_valid(): cible.set_meta(APPLICATEUR, applicateur)
	if not actif(cible): return
	couper(cible)
	appliquer(cible, 0.0)
	var tween := cible.create_tween()
	tween.tween_method(func(t: float): if is_instance_valid(cible): appliquer(cible, t), 0.0, 1.0, duree)
	tween.finished.connect(func():
		if is_instance_valid(cible):
			cible.set_meta(ETAT, &"")
			_retirer_garde(cible))
	cible.set_meta(TWEEN, tween)
	cible.set_meta(ETAT, &"entree")
	_poser_garde(cible)

## Fondu de sortie, puis `fin` (qui libère la fenêtre). Pendant l'entrée, ou sans animation : `fin` tout de suite.
static func sortir(cible: Node, fin: Callable) -> void:
	if cible == null or not is_instance_valid(cible): return
	var pendant_entree := etat(cible) == &"entree"
	if pendant_entree: couper(cible)
	if pendant_entree or not actif(cible) or etat(cible) == &"sortie":
		if etat(cible) == &"sortie": couper(cible)
		else: fin.call()
		return
	var tween := cible.create_tween()
	tween.tween_method(func(t: float): if is_instance_valid(cible): appliquer(cible, 1.0 - t), 0.0, 1.0, SORTIE)
	tween.finished.connect(func(): couper(cible))
	cible.set_meta(TWEEN, tween)
	cible.set_meta(FIN, fin)
	cible.set_meta(ETAT, &"sortie")
	_poser_garde(cible)

## Coupe net le fondu en cours : l'entrée passe à l'état final (opaque) ; la sortie va jusqu'au bout (`fin`, fenêtre libérée).
static func couper(cible: Node) -> void:
	if not is_instance_valid(cible): return
	var tween: Variant = cible.get_meta(TWEEN) if cible.has_meta(TWEEN) else null
	if tween is Tween and (tween as Tween).is_valid(): (tween as Tween).kill()
	if cible.has_meta(TWEEN): cible.remove_meta(TWEEN)
	var etat_courant := etat(cible)
	cible.set_meta(ETAT, &"")
	_retirer_garde(cible)
	if etat_courant == &"entree": appliquer(cible, 1.0)
	elif etat_courant == &"sortie":
		var fin: Variant = cible.get_meta(FIN, Callable())
		if cible.has_meta(FIN): cible.remove_meta(FIN)
		if fin is Callable and (fin as Callable).is_valid(): (fin as Callable).call()

static func _poser_garde(cible: Node) -> void:
	_retirer_garde(cible)
	var garde := Garde.new()
	garde.name = GARDE
	garde.cible = cible
	cible.add_child(garde)

static func _retirer_garde(cible: Node) -> void:
	var garde := cible.get_node_or_null(GARDE)
	if garde != null:
		cible.remove_child(garde)
		garde.queue_free()

## Un clic ou une touche pendant le fondu le coupe net.
class Garde extends Node:
	var cible: Node
	func _input(evenement: InputEvent) -> void:
		var appui := (evenement is InputEventMouseButton and (evenement as InputEventMouseButton).pressed) \
			or (evenement is InputEventKey and (evenement as InputEventKey).pressed and not (evenement as InputEventKey).echo)
		# Échap pendant l'ENTRÉE : la garde passe avant le gestionnaire d'Échap ; l'entrée reste en cours pour que
		# `sortir` ferme net (règle de Léo : Échap coupe net), sans lancer une sortie de 70 ms.
		var echap := evenement is InputEventKey and (evenement as InputEventKey).keycode == KEY_ESCAPE
		if appui and echap and is_instance_valid(cible) and cible.has_meta(ETAT) and StringName(cible.get_meta(ETAT)) == &"entree": return
		if appui and is_instance_valid(cible):
			var script: GDScript = load("res://ui/fenetre_douce.gd")
			script.couper(cible)
