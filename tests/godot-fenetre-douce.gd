extends SceneTree
## Fenêtres douces (fenetre_douce.gd, variante A de Léo, 20/12/2026) : fondu seul de 140 ms à l'entrée, 70 ms à la sortie, voile
## compris ; panneau opaque dès 50 % ; Échap ou un clic coupe net ; 0 ms en mouvement réduit. Ligne FENETRE_DOUCE {checks, failures}.
const Douce = preload("res://ui/fenetre_douce.gd")
const Petite = preload("res://ui/petite_fenetre.gd")
class Prefs extends RefCounted:
	var data := {"reduced_motion": false}
## Gestionnaire d'Échap de la coque (main.gd) : ferme la dernière petite fenêtre.
class Echap extends Node:
	func _unhandled_key_input(evenement: InputEvent) -> void:
		if evenement.is_action_pressed("ui_cancel") and preload("res://ui/petite_fenetre.gd").fermer_derniere(get_tree()):
			get_viewport().set_input_as_handled()
class Hote extends Control:
	var user_preferences := Prefs.new()
var checks := 0
var failures: Array[String] = []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func _initialize() -> void: call_deferred("run")
func ms() -> int: return Time.get_ticks_msec()
func attendre(duree: float) -> void: await create_timer(duree).timeout
## Fenêtre au cadre commun : calque, voile et panneau nommés comme dans fenetre_visuelle.gd.
func fenetre(hote: Node) -> Control:
	var calque := Control.new()
	calque.name = "EssaiFenetre"
	hote.add_child(calque)
	var voile := ColorRect.new(); voile.name = "EssaiVoile"; calque.add_child(voile)
	var panneau := Panel.new(); panneau.name = "EssaiPanneau"; calque.add_child(panneau)
	Petite.enregistrer(calque)
	return calque
func parti(n: Variant) -> bool: return not is_instance_valid(n) or (n as Node).is_queued_for_deletion()
func alpha(calque: Node, nom: String) -> float: return (calque.find_child(nom, true, false) as CanvasItem).modulate.a
func run() -> void:
	check(is_equal_approx(Douce.ENTREE, 0.14) and is_equal_approx(Douce.SORTIE, 0.07), "Durées : 140 ms à l'entrée, 70 ms à la sortie")
	Douce.forcer = true
	var hote := Hote.new()
	root.add_child(hote)
	# Entrée : part de 0, panneau opaque avant la fin du voile, tout fini vers 140 ms.
	var t0 := ms()
	var f := fenetre(hote)
	check(alpha(f, "EssaiVoile") < 0.05 and alpha(f, "EssaiPanneau") < 0.05, "Entrée : fenêtre et voile partent de 0")
	check(Douce.etat(f) == &"entree", "Entrée : état « entrée »")
	var panneau_opaque_a := -1
	var voile_plein_a := -1
	while Douce.etat(f) == &"entree" and ms() - t0 < 1000:
		await process_frame
		if panneau_opaque_a < 0 and alpha(f, "EssaiPanneau") >= 0.999: panneau_opaque_a = ms() - t0
	voile_plein_a = ms() - t0
	check(voile_plein_a >= 110 and voile_plein_a <= 260, "Entrée : fondu de 140 ms (mesuré %d ms)" % voile_plein_a)
	check(panneau_opaque_a >= 0 and panneau_opaque_a < voile_plein_a - 20, "Entrée : panneau opaque avant la fin du voile (%d ms contre %d ms)" % [panneau_opaque_a, voile_plein_a])
	check(is_equal_approx(alpha(f, "EssaiVoile"), 1.0) and is_equal_approx(alpha(f, "EssaiPanneau"), 1.0), "Entrée : tout est opaque à la fin")
	# Sortie : 70 ms, puis la fenêtre est libérée.
	t0 = ms()
	check(Petite.fermer_derniere(self), "Échap ferme la fenêtre")
	check(not parti(f) and Douce.etat(f) == &"sortie", "Sortie : la fenêtre est encore là pendant le fondu")
	while not parti(f) and ms() - t0 < 1000: await process_frame
	var duree_sortie := ms() - t0
	check(duree_sortie >= 40 and duree_sortie <= 180, "Sortie : fondu de 70 ms (mesuré %d ms)" % duree_sortie)
	# Interruption de l'entrée : Échap tout de suite ferme net, sans sortie.
	var g := fenetre(hote)
	check(Petite.fermer_derniere(self), "Échap pendant l'entrée")
	check(parti(g), "Interruption : Échap pendant l'entrée ferme net (aucune traînée)")
	# Même cas avec la vraie touche : la garde de fondu passe avant le gestionnaire d'Échap, et ne doit pas lancer une sortie.
	var echap := Echap.new()
	root.add_child(echap)
	var g2 := fenetre(hote)
	var touche := InputEventKey.new()
	touche.keycode = KEY_ESCAPE
	touche.physical_keycode = KEY_ESCAPE
	touche.pressed = true
	root.push_input(touche)
	check(parti(g2) and Douce.etat(g2) != &"sortie", "Touche Échap pendant l'entrée : fermeture nette, pas de sortie de 70 ms")
	echap.queue_free()
	# Interruption de la sortie : un clic la coupe net.
	var h := fenetre(hote)
	await attendre(0.25)
	Petite.fermer_derniere(self)
	check(Douce.etat(h) == &"sortie", "Sortie en cours")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	Input.parse_input_event(clic)
	await process_frame
	await process_frame
	check(parti(h), "Interruption : un clic pendant la sortie la coupe net")
	# Interruption de l'entrée par un clic : état final tout de suite.
	var i := fenetre(hote)
	await process_frame
	Input.parse_input_event(clic)
	await process_frame
	await process_frame
	check(Douce.etat(i) == &"" and is_equal_approx(alpha(i, "EssaiPanneau"), 1.0) and is_equal_approx(alpha(i, "EssaiVoile"), 1.0), "Interruption : un clic pendant l'entrée la termine net")
	Petite.fermer_derniere(self)
	await attendre(0.2)
	# Mouvement réduit : 0 ms, voile compris.
	hote.user_preferences.data["reduced_motion"] = true
	var r := fenetre(hote)
	check(is_equal_approx(alpha(r, "EssaiVoile"), 1.0) and is_equal_approx(alpha(r, "EssaiPanneau"), 1.0) and Douce.etat(r) == &"", "Mouvement réduit : entrée à 0 ms, voile compris")
	Petite.fermer_derniere(self)
	check(parti(r), "Mouvement réduit : sortie à 0 ms")
	# Enregistrée avant que voile et panneau existent (cadre commun) : le calque ne reste pas voilé.
	Douce.forcer = true
	var t := Control.new(); t.name = "EssaiTardif"
	hote.add_child(t)
	Petite.enregistrer(t)
	var tv := ColorRect.new(); tv.name = "EssaiVoile"; t.add_child(tv)
	var tp := Panel.new(); tp.name = "EssaiPanneau"; t.add_child(tp)
	await create_timer(0.4).timeout
	check(is_equal_approx(t.modulate.a, 1.0) and is_equal_approx(tv.modulate.a, 1.0) and is_equal_approx(tp.modulate.a, 1.0), "Parties ajoutées après l'enregistrement : tout finit opaque (calque compris)")
	Petite.fermer_derniere(self)
	await create_timer(0.3).timeout
	# Sans affichage (CI) : rien ne s'anime.
	hote.user_preferences.data["reduced_motion"] = false
	Douce.forcer = false
	if DisplayServer.get_name() == "headless":
		var s := fenetre(hote)
		check(is_equal_approx(alpha(s, "EssaiPanneau"), 1.0), "Sans affichage : aucune animation")
	print("FENETRE_DOUCE ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
