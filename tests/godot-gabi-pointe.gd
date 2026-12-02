extends SceneTree
## Bulles de Gabi au Bureau, vraies bulles de BD (volonté de Léo, PR #1434 et #1449), sur une vraie carrière Monde,
## aux trois tailles (2560 × 1440, 1920 × 1080, 1280 × 720) :
## - bulle ouverte d'un clic sur Gabi : elle ne recouvre pas son buste, sa pointe part vers lui (bout de la pointe
##   plus près de sa tête que sa base, direction à moins de 35° de la tête), la bulle fixe s'efface pendant qu'elle parle
##   et revient ensuite, et elle ne couvre aucun bouton (sauf TOLERE, place impossible sans changer la page) ;
## - bulle fixe du conseil : une pointe vers Gabi, posée hors de tout bouton ;
## - grand mode (aide) : un Échap ferme seulement le guide, le suivant ouvre le menu de la carrière ;
## - 1280 × 720 : textes de la carte « Premiers pas » à 13 px réels au moins ; panneau des options ajusté à son contenu.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]
## Seules commandes que la bulle ouverte peut encore couvrir (impossible autrement sans changer la page) : tuiles Saison
## en 2560, cadres du Groupe en 1280.
const TOLERE := {2560: "OfficeSeason", 1280: "OfficeForm"}
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func settle(n: int = 6) -> void:
	for i in n: await process_frame
	var coach: Control = app.coach
	var until := Time.get_ticks_msec() + 2000
	while coach != null and coach._bulle_tween != null and coach._bulle_tween.is_running() and Time.get_ticks_msec() < until: await process_frame
	for i in 3: await process_frame

func echap() -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE; ev.physical_keycode = KEY_ESCAPE; ev.pressed = pressed
		root.push_input(ev)
		await process_frame
	await settle()

func menu() -> Window:
	for w in app.find_children("ImmersivePauseMenu", "Window", true, false):
		if (w as Window).visible: return w
	return null

func dans(n: Node, ancetre: Node) -> bool:
	return is_instance_valid(ancetre) and (n == ancetre or ancetre.is_ancestor_of(n))

## Commandes de l'écran (hors Gabi) : boutons, champs, curseurs, et contrôles cliquables (gui_input, STOP).
func commandes() -> Array:
	var sortie: Array = []
	var figure: Control = app.coach._bureau_figure
	for n in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or dans(c, app.coach) or dans(c, figure): continue
		var cliquable := ((c is BaseButton or c is LineEdit or c is Range) and c.mouse_filter != Control.MOUSE_FILTER_IGNORE) or (c.mouse_filter == Control.MOUSE_FILTER_STOP and c.gui_input.get_connections().size() > 0)
		if not cliquable: continue
		var r := c.get_global_rect()
		if r.size.x > 4.0 and r.size.y > 4.0: sortie.append([str(c.name), r])
	return sortie

func couvertes(cadre: Rect2) -> Array:
	var sortie: Array = []
	for z: Array in commandes():
		var inter: Rect2 = (z[1] as Rect2).intersection(cadre)
		if inter.size.x > 1.0 and inter.size.y > 1.0: sortie.append("%s [%d,%d %dx%d]" % [z[0], z[1].position.x, z[1].position.y, z[1].size.x, z[1].size.y])
	return sortie

## Pointe [base_a, bout, base_b] en coordonnées globales ; vide si le contrôle n'en déclare pas.
func pointe(c: Control) -> PackedVector2Array:
	var locale: PackedVector2Array = c.call("pointe") if c.has_method("pointe") else c.get_meta("pointe", PackedVector2Array())
	var sortie := PackedVector2Array()
	for p in locale: sortie.append(c.get_global_transform() * p)
	return sortie

## La pointe vise la tête de Gabi : bout plus proche de la tête que la base, direction à moins de 35°, bout hors de la bulle.
func vise(nom: String, cadre: Rect2, p: PackedVector2Array, figure: Rect2) -> void:
	check(p.size() == 3, nom + " : une pointe")
	if p.size() != 3: return
	var tete := figure.position + Vector2(figure.size.x * 0.5, figure.size.y * 0.3)
	var base := (p[0] + p[2]) / 2.0
	var angle := rad_to_deg(absf((p[1] - base).angle_to(tete - base)))
	print("GABI_POINTE %s base=%s bout=%s tete=%s angle=%.0f" % [nom, base, p[1], tete, angle])
	check(p[1].distance_to(tete) < base.distance_to(tete), nom + " : le bout de la pointe va vers Gabi")
	check(angle <= 35.0, nom + " : la pointe vise la tête de Gabi (%.0f°)" % angle)
	check(not cadre.grow(-1.0).has_point(p[1]), nom + " : le bout de la pointe sort de la bulle")
	var boite := Rect2(p[0], Vector2.ZERO).expand(p[1]).expand(p[2])
	var sous := couvertes(boite)
	check(sous.is_empty(), nom + " : la pointe ne couvre aucun bouton " + str(sous))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	app._command("new_career", {"club": 0, "mode": "world-champ"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(str(app.model.meta.get("mode")) == "world", "Carrière Monde")
	var coach: Control = app.coach
	for t: Vector2i in TAILLES:
		var nom := "%dx%d" % [t.x, t.y]
		root.size = t
		await settle(10)
		coach.fermer_bulle()
		if coach.expanded: coach.close()
		app._navigate("Bureau"); await settle(10)
		if coach.expanded: coach.close(); await settle()
		var figure_c: Control = coach._bureau_figure
		check(is_instance_valid(figure_c) and figure_c.is_visible_in_tree(), nom + " : Gabi en pied au Bureau")
		if not is_instance_valid(figure_c): continue
		var figure := figure_c.get_global_rect()
		# Bulle fixe du conseil : pointe vers Gabi.
		var fixe: Control = app.root_content.find_child("GabiBureauBulle", true, false)
		if fixe != null and fixe.is_visible_in_tree(): vise(nom + " bulle fixe", fixe.get_global_rect(), pointe(fixe), figure)
		else: print("GABI_POINTE %s pas de bulle fixe" % nom)
		# Carte « Premiers pas » à 1280 : 13 px réels au moins.
		var carte: Control = app.root_content.find_child("GabiPremiersPasCarte", true, false)
		if t.x == 1280 and carte != null and carte.is_visible_in_tree():
			for n in carte.find_children("*", "Control", true, false):
				if not (n is Label or n is Button) or not (n as Control).is_visible_in_tree() or str(n.get("text")).strip_edges().is_empty(): continue
				var reel: float = (n as Control).get_theme_font_size("font_size") * (root.get_final_transform() * (n as Control).get_global_transform_with_canvas()).get_scale().y
				check(reel >= 13.0 - 0.01, "%s Premiers pas : « %s » à %.1f px réels (13 au moins)" % [nom, str(n.get("text")).left(30), reel])
		# Bulle ouverte d'un clic sur Gabi.
		coach._clic_bandeau(); await settle(10)
		var bulle: Control = coach._bulle
		check(bulle.visible, nom + " : la bulle s'ouvre au clic sur Gabi")
		if fixe != null: check(not fixe.is_visible_in_tree(), nom + " : une bulle à la fois (la bulle fixe s'efface)")
		var cadre := bulle.get_global_rect()
		print("GABI_POINTE %s bulle=%s buste=%s" % [nom, cadre, figure])
		check(cadre.intersection(figure).get_area() < 1.0, nom + " : la bulle ne recouvre pas Gabi " + str(cadre.intersection(figure)))
		vise(nom + " bulle ouverte", cadre, pointe(bulle), figure)
		# Sans changer la mise en page du Bureau, aucune place libre n'existe à côté de Gabi en 2560 (bulle plus haute que
		# la place sous les tuiles Saison) ni en 1280 (bulle plus large que la place à gauche du buste) : seules ces
		# commandes-là peuvent rester couvertes, mesurées et dites (GABI_COUVRE) ; en 1920 rien.
		var sous := couvertes(cadre)
		var reste := sous.filter(func(s: String) -> bool: return not (TOLERE.has(t.x) and s.begins_with(TOLERE[t.x])))
		print("GABI_COUVRE %s %s" % [nom, sous])
		check(reste.is_empty(), nom + " : la bulle ouverte ne couvre aucun autre bouton " + str(reste))
		await echap()
		check(not bulle.visible and menu() == null, nom + " : Échap ferme la bulle, pas de menu")
		if fixe != null: check(is_instance_valid(fixe) and fixe.is_visible_in_tree(), nom + " : la bulle fixe du conseil revient à la fermeture")
		# Grand mode : un Échap ferme le guide seulement, le suivant ouvre le menu.
		coach.open_help(); await settle()
		check(coach.expanded, nom + " : aide ouverte")
		await echap()
		check(not coach.expanded, nom + " : Échap ferme le guide")
		check(menu() == null, nom + " : ce même Échap n'ouvre pas le menu")
		if menu() == null:
			await echap()
			check(menu() != null, nom + " : l'Échap suivant ouvre le menu")
		var m := menu()
		if m != null: m.hide(); m.queue_free(); await settle()
		# Options : panneau ajusté à son contenu.
		coach.open_help(); await settle()
		var options: Button = coach.find_child("GuideOptions", true, false)
		if options != null: options.emit_signal("pressed"); await settle()
		var panneau: Control = coach._settings_panel
		check(panneau.is_visible_in_tree(), nom + " : options ouvertes")
		var contenu := panneau.get_combined_minimum_size().y
		check(panneau.size.y <= contenu + 2.0, "%s : panneau des options ajusté (%.0f px pour %.0f de contenu)" % [nom, panneau.size.y, contenu])
		coach._settings_open = false
		coach.close(); await settle()
	print("GABI POINTE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
