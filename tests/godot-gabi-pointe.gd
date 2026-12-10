extends SceneTree
## Bulles de Gabi au Bureau, vraies bulles de BD (volonté de Léo, PR #1434 et #1449), sur une vraie carrière Monde,
## aux trois tailles (2560 × 1440, 1920 × 1080, 1280 × 720) :
## - bulle ouverte d'un clic sur Gabi : elle ne recouvre pas son buste, sa pointe part vers lui (bout de la pointe
##   plus près de sa tête que sa base, direction à moins de 35° de la tête), la bulle fixe s'efface pendant qu'elle parle
##   et revient ensuite ; ouverte AVEC ACTION (message du conseil de la carrière neuve), elle ne couvre aucun élément
##   cliquable, tuiles Saison et portraits des cadres compris, sans aucune tolérance ;
## - message long (deux paragraphes, « Pose ton carnet… », actions comprises) : zéro élément cliquable couvert ; quand la
##   bulle ne tient pas autrement, portraits et infirmerie du GROUPE s'effacent pendant qu'elle parle (choix de Léo,
##   02/12/2026 ; jamais avec le message habituel à 2560 et 1920) et reviennent à chaque fermeture (×, Échap, clic
##   ailleurs, aide, visite), au changement d'écran et retour, au rechargement du Bureau ;
## - règle de Léo (02/12/2026) : « la bulle de Gabi ne doit pas être tout le temps présente ; c'est juste quand on clique
##   sur Gabi » : plus de bulle fixe du conseil au Bureau (seul Gabi), aucune bulle ouverte d'elle-même en arrivant sur le
##   Bureau ni sur les autres écrans de gestion (hors guidage des premiers pas), ni par un moment clé, une fin de saison ou
##   une alerte : le mot attend et s'ouvre au clic avec le même contenu ; au Bureau, le clic sur Gabi ouvre son conseil de
##   la semaine (parole, noms « sortant → entrant », « Suivre le conseil » avec la même action) ;
## - 1280 × 720, message long : les tuiles Saison s'effacent aussi pendant qu'il parle (choix de Léo, 02/12/2026), plus
##   aucun élément cliquable couvert, et elles reviennent à chaque fermeture ;
## - grand mode (aide) : un Échap ferme seulement le guide, le suivant ouvre le menu de la carrière ;
## - 1280 × 720 : textes de la carte « Premiers pas » et des boutons de la bulle ouverte à 13 px réels au moins ; panneau
##   des options ajusté à son contenu.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
const Charte = preload("res://ui/charte.gd")
const Semaine = preload("res://guide/gabi_semaine.gd")
const Content = preload("res://guide/guide_content.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]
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
	# Bureau C2 : Gabi est le médaillon du bandeau (GabiBandeau), plus la figure en pied.
	var figure: Control = app.coach._bureau_figure if is_instance_valid(app.coach._bureau_figure) else app.find_child("GabiBandeau", true, false) as Control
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

## Textes (Label, Button) visibles de `racine` : 13 px réels au moins.
func polices(nom: String, racine: Control) -> void:
	if racine == null or not racine.is_visible_in_tree(): return
	for n in racine.find_children("*", "Control", true, false):
		if not (n is Label or n is Button) or not (n as Control).is_visible_in_tree() or str(n.get("text")).strip_edges().is_empty(): continue
		var reel: float = (n as Control).get_theme_font_size("font_size") * (root.get_final_transform() * (n as Control).get_global_transform_with_canvas()).get_scale().y
		check(reel >= 13.0 - 0.01, "%s : « %s » à %.1f px réels (13 au moins)" % [nom, str(n.get("text")).left(30), reel])

## Portraits et infirmerie du GROUPE au Bureau (méta « gabi_efface ») et tuiles Saison (méta « gabi_efface_saison ») :
## [nombre, nombre effacés].
## Bureau C2 (08/12/2026) : plus de marques ; ce que la bulle efface est la liste tenue par Gabi (coach._effaces), et
## tout contrôle caché de la page du Bureau compte aussi (rien ne doit rester caché après la fermeture).
func effacables() -> Array:
	var total := 0
	var caches := 0
	for n in app.find_children("*", "Control", true, false):
		if (n as Control).get_meta("gabi_efface", false) or (n as Control).get_meta("gabi_efface_saison", false):
			total += 1
			if not (n as Control).visible: caches += 1
	var effaces: Array = app.coach.get("_effaces") if app.coach.get("_effaces") is Array else []
	for c: Variant in effaces:
		if is_instance_valid(c) and not (c as Control).get_meta("gabi_efface", false) and not (c as Control).get_meta("gabi_efface_saison", false):
			total += 1
			if not (c as Control).visible: caches += 1
	# Boutons de la page cachés hors de cette liste : un effacement perdu (jamais rendu) compte aussi.
	var page := app.find_child("CareerWorkspace", true, false)
	if page != null and str(app.route) == "Bureau":
		for b in page.find_children("Office*", "BaseButton", true, false):
			if not (b as Control).visible and not effaces.has(b): caches += 1
	return [total, caches]

## Message long de Gabi, comme le jeu le compose quand l'ambiance est de tour (coach_canvas._replique_utile) : le conseil,
## puis sa réplique du Bureau en second paragraphe (« Pose ton carnet… »), avec les actions du conseil.
const AMBIANCE := "Pose ton carnet. On prépare la semaine avant qu'elle nous tombe dessus. J'ai longtemps fait l'inverse ; ça explique quelques cheveux blancs."

func ouvrir_long(message: Dictionary) -> void:
	var long := message.duplicate(true)
	long["texte"] = str(message.texte) + "\n" + AMBIANCE
	long["route"] = str(app.route)
	app.coach._montrer(long)
	await settle(10)

## Un point de l'écran hors de toute commande, de la bulle, de Gabi et du bandeau (pour un « clic ailleurs »).
func point_libre() -> Vector2:
	var coach: Control = app.coach
	var interdits: Array = commandes().map(func(z: Array) -> Rect2: return (z[1] as Rect2).grow(6.0))
	interdits.append(coach._bulle.get_global_rect().grow(8.0))
	if is_instance_valid(coach._bureau_figure): interdits.append(coach._bureau_figure.get_global_rect().grow(8.0))
	if is_instance_valid(coach._bandeau): interdits.append(coach._bandeau.get_global_rect().grow(8.0))
	var y := app.size.y * 0.2
	while y < app.size.y - 10.0:
		var x := app.size.x * 0.15
		while x < app.size.x - 10.0:
			var p := Vector2(x, y)
			if not interdits.any(func(r: Rect2) -> bool: return r.has_point(p)): return p
			x += 23.0
		y += 19.0
	return Vector2(-1, -1)

func clic(p: Vector2) -> void:
	var sous: Array[String] = []
	for n in app.find_children("*", "Control", true, false):
		var c := n as Control
		if c.is_visible_in_tree() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and c.get_global_rect().has_point(p): sous.append(str(c.name))
	print("GABI_CLIC %s sur %s" % [p, sous.slice(-4)])
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = pressed
		ev.position = root.get_final_transform() * p; ev.global_position = ev.position
		root.push_input(ev)
		await process_frame
	await settle()

## Fond d'un contrôle (StyleBoxFlat « panel », bouton « normal »/« disabled », ColorRect), transparent sinon.
func fond_de(c: Control) -> Color:
	if c is ColorRect: return (c as ColorRect).color
	var style: StyleBox = null
	# Un bouton plat ne peint pas son fond.
	if c is Button and (c as Button).flat: return Color(0, 0, 0, 0)
	if c is Button: style = c.get_theme_stylebox("disabled" if (c as Button).disabled else "normal")
	elif c is Panel or c is PanelContainer: style = c.get_theme_stylebox("panel")
	return (style as StyleBoxFlat).bg_color if style is StyleBoxFlat else Color(0, 0, 0, 0)

## Couleur A des bulles (choix de Léo, 02/12/2026) : bulle crème, et chaque texte visible (Label, Button) à 4,5:1 au
## moins sur ce qui est derrière lui (fonds composés de la bulle jusqu'au texte : case des noms, pilule…).
func contrastes(nom: String, racine: Control) -> void:
	if racine == null or not racine.is_visible_in_tree(): return
	var papier := fond_de(racine)
	check(papier.is_equal_approx(Charte.PAPIER), "%s : bulle crème (%s)" % [nom, papier.to_html(false)])
	for n in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or str(c.get("text")).strip_edges().is_empty(): continue
		var chaine: Array[Control] = []
		var a: Node = c
		while a != null and a != racine:
			if a is Control: chaine.push_front(a)
			a = a.get_parent()
		var fond := papier
		for maillon: Control in chaine: fond = fond.blend(fond_de(maillon))
		var encre: Color = c.get_theme_color("font_disabled_color" if c is Button and (c as Button).disabled else "font_color")
		var ratio: float = Charte.contraste(fond.blend(encre), fond)
		print("GABI_CONTRASTE %s « %s » %s sur %s = %.2f" % [nom, str(c.get("text")).left(24), encre.to_html(false), fond.to_html(false), ratio])
		check(ratio >= 4.5, "%s : « %s » à %.2f:1 sur son fond (4,5 au moins)" % [nom, str(c.get("text")).left(24), ratio])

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

## Bureau, vrai clic sur Gabi en pied : la bulle dit son conseil de la semaine (parole de l'ancienne bulle fixe), avec les
## noms « sortant → entrant » d'un conseil de composition (3 au plus) et « Suivre le conseil » portant la même action ;
## elle se ferme par Échap (sans menu), d'un clic ailleurs et par ×. Un mot daté en attente (moment clé…) passe d'abord.
func conseil_au_clic(nom: String, figure: Rect2) -> void:
	var coach: Control = app.coach
	var bulle: Control = coach._bulle
	var attendu: Dictionary = Semaine.synthese(app.model).get("conseil", {})
	var parole: String = coach._parole_conseil(attendu)
	check(not parole.is_empty(), nom + " : Gabi a un conseil de la semaine au Bureau")
	var avant: Dictionary = coach._attente.duplicate(true)
	await clic(figure.get_center())
	check(bulle.visible, nom + " : vrai clic sur Gabi en pied, sa bulle s'ouvre")
	if bulle.visible and str(coach._bulle_texte.text) != parole and not str(avant.get("event", "")).is_empty():
		# Un mot daté attendait : il s'ouvre au premier clic, le conseil au suivant.
		check(str(coach._bulle_texte.text) == str(avant.get("texte", "")), nom + " : le mot en attente s'ouvre au clic")
		await echap()
		await clic(figure.get_center())
	print("GABI_CONSEIL %s titre=%s texte=%s" % [nom, coach._bulle_titre.text, coach._bulle_texte.text])
	check(bulle.visible and str(coach._bulle_texte.text) == parole, "%s : la bulle dit le conseil de la semaine (« %s »)" % [nom, str(coach._bulle_texte.text).left(40)])
	var action: Dictionary = attendu.get("action", {}) if attendu.get("action") is Dictionary else {}
	if not action.is_empty():
		check(coach._bulle_suivre != null and coach._bulle_suivre.is_visible_in_tree() and coach._bulle_suivre.text == str(action.get("libelle", "Suivre le conseil")), nom + " : « Suivre le conseil » dans la bulle")
		check(coach._contenu.get("action", {}) == action, nom + " : « Suivre le conseil » porte l'action du conseil")
	var total: int = (action.get("changements", []) as Array).size() if str(action.get("type", "")) == "composition" else 0
	var lignes := 0
	for i in 6:
		var ligne: Control = bulle.find_child("GabiBureauRemplacement%d" % i, true, false)
		if ligne != null and ligne.is_visible_in_tree(): lignes += 1
	check(lignes == mini(total, 3), "%s : %d ligne(s) « sortant → entrant » pour %d remplacement(s)" % [nom, lignes, total])
	polices(nom + " bulle du conseil", bulle)
	contrastes(nom + " bulle du conseil", bulle)
	vise(nom + " bulle du conseil", bulle.get_global_rect(), pointe(bulle), figure)
	check(bulle.get_global_rect().intersection(figure).get_area() < 1.0, nom + " : la bulle du conseil ne recouvre pas Gabi")
	var sous := couvertes(bulle.get_global_rect())
	check(sous.is_empty(), nom + " : la bulle du conseil ne couvre aucun élément cliquable " + str(sous))
	await echap()
	check(not bulle.visible and menu() == null, nom + " : Échap ferme la bulle du conseil, pas de menu")
	await clic(figure.get_center())
	check(bulle.visible, nom + " : le clic sur Gabi la rouvre")
	var p := point_libre()
	check(p.x >= 0.0, nom + " : un point libre pour cliquer ailleurs")
	if p.x >= 0.0: await clic(p)
	check(not bulle.visible, nom + " : un clic ailleurs la ferme")
	await clic(figure.get_center())
	var croix := bulle.find_child("GabiBulleFermer", true, false) as Button
	if croix != null: croix.emit_signal("pressed"); await settle()
	check(not bulle.visible and int(effacables()[1]) == 0, nom + " : × la ferme, rien ne reste effacé")

## Bulle ouverte et chacun de ses boutons entièrement dans la fenêtre ; elle ne couvre pas Gabi.
func entiere(nom: String) -> void:
	var coach: Control = app.coach
	var bulle: Control = coach._bulle
	var fenetre := app.get_global_rect().grow(0.5)
	var cadre := bulle.get_global_rect()
	print("GABI_ENTIERE %s bulle=%s fenetre=%s" % [nom, cadre, app.size])
	check(bulle.visible and fenetre.encloses(cadre), "%s : bulle entière dans la fenêtre (%s)" % [nom, cadre])
	for n in bulle.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree(): check(fenetre.encloses(b.get_global_rect()) and cadre.grow(1.0).encloses(b.get_global_rect()), "%s : « %s » entièrement dans la fenêtre (%s)" % [nom, b.text, b.get_global_rect()])

## Gabi en médaillon (barre du haut ou bas de carte) : bulle entière, pointe vers lui, ni lui ni un bouton couverts.
func mesure_medaillon(nom: String, page_libre: bool = true) -> void:
	var coach: Control = app.coach
	var gabi: Rect2 = coach._bandeau.get_global_rect()
	var cadre: Rect2 = coach._bulle.get_global_rect()
	entiere(nom)
	check(cadre.intersection(gabi).get_area() < 1.0, "%s : la bulle ne recouvre pas Gabi (%s sur %s)" % [nom, cadre, gabi])
	var p := pointe(coach._bulle)
	check(p.size() == 3, nom + " : une pointe")
	if p.size() == 3:
		var base := (p[0] + p[2]) / 2.0
		check(p[1].distance_to(gabi.get_center()) < base.distance_to(gabi.get_center()), "%s : la pointe va vers Gabi (base %s bout %s Gabi %s)" % [nom, base, p[1], gabi.get_center()])
	var sous := couvertes(cadre)
	# Pages denses (listes pleines) : une bulle ouverte au clic passe forcément sur des lignes ; relevé au journal seulement.
	if page_libre: check(sous.is_empty(), "%s : la bulle ne couvre aucun bouton %s" % [nom, sous])
	else: print("GABI_ROUTE_COUVRE %s %d" % [nom, sous.size()])

## Parcours des routes : partout où Gabi est en médaillon, la bulle longue (actions comprises) reste entière.
func routes_entieres(message: Dictionary) -> void:
	var coach: Control = app.coach
	for t: Vector2i in TAILLES:
		root.size = t
		await settle(10)
		for route: String in ["Réception", "Effectif", "Vestiaire", "Composition", "Préparation", "Plan de jeu", "Recrutement", "Club", "Staff", "Stratégie", "Finances", "Classements", "Calendrier", "Formation", "Recherche", "Réglages", "Bureau"]:
			coach.fermer_bulle()
			if coach.expanded: coach.close()
			app._navigate(route); await settle(12)
			if coach.expanded: coach.close(); await settle()
			var nom := "%dx%d %s" % [t.x, t.y, str(app.route)]
			if not (is_instance_valid(coach._bandeau) and coach._bandeau.is_visible_in_tree()) and not coach._bandeau_masque:
				print("GABI_ROUTE %s : pas de Gabi" % nom); continue
			await ouvrir_long(message)
			if not coach._bulle.is_visible_in_tree(): print("GABI_ROUTE %s : pas de bulle" % nom); continue
			if coach._bandeau_masque: entiere(nom)
			else: mesure_medaillon(nom, false)
	coach.fermer_bulle()

## Écrans de gestion : aucune bulle ne s'ouvre d'elle-même (le guidage des premiers pas, genre « accueil », excepté) ;
## un moment clé, une alerte de trésorerie, une fin de saison attendent le clic et s'ouvrent alors avec le même contenu.
func jamais_seule() -> void:
	var coach: Control = app.coach
	var bulle: Control = coach._bulle
	root.size = Vector2i(1920, 1080)
	await settle(10)
	for route: String in ["Réception", "Effectif", "Composition", "Préparation", "Recrutement", "Club", "Finances", "Classements", "Formation", "Bureau"]:
		coach.fermer_bulle()
		app._navigate(route); await settle(12)
		var seule := bulle.visible and str(coach._contenu.get("genre", "")) != "accueil"
		check(not seule and not coach.expanded, "%s : aucune bulle ouverte d'elle-même (%s)" % [route, str(coach._contenu.get("titre", ""))])
	var parts: PackedStringArray = coach._career_context(app.model).split(":")
	check(parts.size() == 3, "Contexte de carrière lisible")
	if parts.size() != 3: return
	app._navigate("Effectif"); await settle(10)
	coach.fermer_bulle(); coach._attente.clear()
	# Limite du jour remise à zéro : seule la règle « au clic » retient la bulle.
	coach._jour_spontane = ""
	var finale := "Demain, c'est une finale."
	coach._dans_le_bandeau("bureau", {"id": "moment-finale", "text": finale}, "finale:%s:%s:%s:" % [parts[0], parts[1], parts[2]], "GABI")
	await settle()
	check(not bulle.visible, "Moment clé : pas de bulle d'elle-même")
	check(str(coach._attente.get("texte", "")) == finale, "Moment clé : le mot attend le clic")
	coach._clic_bandeau(); await settle()
	check(bulle.visible and str(coach._bulle_texte.text) == finale, "Moment clé : il s'ouvre au clic, même contenu")
	coach.fermer_bulle()
	coach._jour_spontane = ""
	var rouge := Content.fragment("decision-tresorerie")
	coach._deliver_context("finances", rouge, "", "cash:%s:%s:0:" % [parts[0], parts[1]])
	await settle()
	check(not bulle.visible and not coach.expanded, "Trésorerie dans le rouge : pas de bulle d'elle-même")
	coach._clic_bandeau(); await settle()
	check(bulle.visible and str(coach._bulle_texte.text) == str(rouge.get("text", "")), "Trésorerie : le mot s'ouvre au clic, même contenu")
	coach.fermer_bulle()
	app._navigate("Bureau"); await settle(10)
	if coach.expanded: coach.close(); await settle()
	coach.fermer_bulle(); coach._attente.clear()
	coach._jour_spontane = ""
	var saison := Content.fragment("decision-saison")
	coach._deliver_context("bureau", saison, "", "season:%s:%s:0:" % [parts[0], parts[1]])
	await settle()
	check(not coach.expanded and not bulle.visible, "Fin de saison au Bureau : ni grand mode ni bulle d'elle-même")
	# Bureau C2 : Gabi est le médaillon du bandeau (plus de figure en pied).
	var figure: Control = coach._bureau_figure if is_instance_valid(coach._bureau_figure) else app.find_child("GabiBandeau", true, false) as Control
	if is_instance_valid(figure): await clic(figure.get_global_rect().get_center())
	check(bulle.visible and str(coach._bulle_texte.text) == str(saison.get("text", "")), "Fin de saison : le mot s'ouvre au clic sur Gabi, même contenu")
	coach.fermer_bulle()

## Attend l'ÉTAT calme avant d'injecter une alerte : aucune réponse du moteur en vol et contexte réel de l'écran déjà
## réexaminé par Gabi (coach_canvas._process). Sinon ce réexamen tardif (modèle réel, sans fatigue) tombe pendant le
## settle et efface à bon droit l'alerte injectée : vu en CI lente le 02/12 (« elle attend le clic » rouge).
func gabi_au_calme() -> void:
	var coach: Control = app.coach
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until and (app.waiting or str(coach._contexte_examine) != coach._career_context(app.model) + "|" + str(app.route)):
		await process_frame
	await settle()
	check(not app.waiting and str(coach._contexte_examine) == coach._career_context(app.model) + "|" + str(app.route), "Gabi au calme : contexte réel examiné, aucune réponse en vol (%s)" % str(app.route))

## Avant-match (route Match, aucun direct) : les alertes fatigue et protocole des Bleus n'ouvrent plus la bulle seules
## (choix de Léo, 02/12) ; elles attendent le vrai clic sur Gabi et s'ouvrent avec leur contenu et « Suivre le conseil ».
## Le direct garde l'ancienne règle. Les alertes viennent d'une copie du modèle réel, avec les données du moteur ajoutées.
func avant_match_au_clic() -> void:
	var coach: Control = app.coach
	var bulle: Control = coach._bulle
	root.size = Vector2i(1920, 1080)
	await settle(10)
	coach.fermer_bulle(); coach._attente.clear()
	# L'avant-match n'existe qu'à l'approche d'une rencontre : on avance jusqu'au jour de match.
	check(await ContextualFlow.prepare_match_day(app, self, check), "Jour de match atteint")
	app.timer.stop()
	if coach.expanded: coach.close()
	coach.fermer_bulle(); coach._attente.clear()
	app._navigate("Match"); await settle(40)
	await gabi_au_calme()
	check(is_instance_valid(coach._bandeau) and coach._bandeau.is_visible_in_tree() and coach._adjoint_actif(), "Avant-match : Gabi présent")
	check(not bulle.visible or str(coach._contenu.get("genre", "")) == "accueil", "Avant-match : aucune bulle ouverte d'elle-même en arrivant (%s)" % str(coach._contenu.get("titre", "")))
	check(str(app.route) == "Match" and app._live().is_empty(), "Avant-match ouvert, aucun direct")
	var modele: Dictionary = app.model.duplicate(true)
	var sur_feuille: Array = modele.selection.slots.map(func(s: Dictionary) -> String: return str(s.get("playerId", "")))
	var sortant := str(sur_feuille[0])
	var entrant := ""
	for p: Dictionary in modele.get("squad", []):
		if str(p.get("id", "")) not in sur_feuille: entrant = str(p.id); break
	var change := {"slot": int(modele.selection.slots[0].slot), "playerId": entrant, "sortant": sortant, "condition": 58, "entrantCondition": 100, "rating": 75}
	modele.selection.fatigue = {"threshold": 70, "count": 1, "starters": [{"playerId": sortant, "condition": 58}], "changes": [change]}
	if not modele.get("clubLife") is Dictionary: modele.clubLife = {}
	modele.clubLife.doublons = {"applies": true, "reposer": [{"playerId": sortant}], "changes": [change]}
	for cas: Array in [["fatigue", "_alerte_fatigue", "GABI · FATIGUE"], ["bleus", "_alerte_bleus", "GABI · PROTOCOLE DES BLEUS"]]:
		var nom := "Avant-match, alerte " + str(cas[0])
		await gabi_au_calme()
		coach.fermer_bulle(); coach._attente.clear()
		# L'alerte réelle du jour a pu être dite en arrivant : la clé du jour est retirée pour la rejouer.
		coach.profile.data.events = coach.profile.data.events.filter(func(k: Variant) -> bool: return not str(k).begins_with(str(cas[0]) + ":"))
		coach._jour_spontane = ""
		coach.call(str(cas[1]), modele)
		# Regardé tout de suite : une bulle ouverte d'office ne doit pas passer inaperçue si l'écran la retire ensuite.
		var d_office: bool = bulle.visible
		await settle()
		check(not d_office and not bulle.visible and not coach.expanded, nom + " : pas de bulle d'elle-même (%s)" % str(coach._contenu.get("titre", "")))
		var attendu := str(coach._attente.get("texte", ""))
		check(str(coach._attente.get("event", "")).begins_with(str(cas[0]) + ":"), nom + " : elle attend le clic")
		if bulle.visible: continue
		var medaillon: Control = coach._bandeau
		check(is_instance_valid(medaillon) and medaillon.is_visible_in_tree(), nom + " : Gabi cliquable à l'avant-match")
		if not is_instance_valid(medaillon): continue
		await clic(medaillon.get_global_rect().get_center())
		check(bulle.visible and str(coach._bulle_titre.text) == str(cas[2]) and not attendu.is_empty() and str(coach._bulle_texte.text) == attendu, "%s : le clic sur Gabi l'ouvre, même contenu (%s)" % [nom, str(coach._bulle_titre.text)])
		check(coach._bulle_suivre != null and coach._bulle_suivre.is_visible_in_tree() and coach._bulle_suivre.text == "Suivre le conseil", nom + " : « Suivre le conseil » au clic")
	# Aux trois tailles, vrai clic sur Gabi : bulle et « Suivre le conseil » entièrement dans la fenêtre.
	for t: Vector2i in TAILLES:
		var nom := "%dx%d avant-match" % [t.x, t.y]
		coach.fermer_bulle(); coach._attente.clear()
		root.size = t
		await settle(40)
		coach.profile.data.events = coach.profile.data.events.filter(func(k: Variant) -> bool: return not str(k).begins_with("fatigue:"))
		coach._jour_spontane = ""
		coach.call("_alerte_fatigue", modele)
		await settle()
		await clic((coach._bandeau as Control).get_global_rect().get_center())
		check(coach._bulle.visible and coach._bulle_suivre != null and coach._bulle_suivre.is_visible_in_tree(), nom + " : bulle et son action ouvertes au clic")
		if coach._bulle.visible: mesure_medaillon(nom)
	root.size = Vector2i(1920, 1080)
	coach.fermer_bulle()
	check(not coach._ouverture_auto_permise(), "Avant-match : ouverture d'office refusée")
	app.model["live"] = {"paused": true}
	check(coach._ouverture_auto_permise(), "Match en direct : règle inchangée")
	app.model.erase("live")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	app._command("new_career", {"club": 0, "mode": "world-champ"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(str(app.model.meta.get("mode")) == "world", "Carrière Monde")
	var coach: Control = app.coach
	# Message du conseil de la carrière neuve, avec ses actions : la bulle la plus haute, rejouée à chaque taille.
	var message := {}
	for t: Vector2i in TAILLES:
		var nom := "%dx%d" % [t.x, t.y]
		root.size = t
		await settle(10)
		coach.fermer_bulle()
		if coach.expanded: coach.close()
		app._navigate("Bureau"); await settle(10)
		if coach.expanded: coach.close(); await settle()
		if message.is_empty():
			message = coach._attente.duplicate(true)
			# Message habituel : le conseil seul (sans la réplique d'ambiance, qui fait le message long plus bas).
			if message.has("texte"): message.texte = str(message.texte).get_slice("\n", 0)
			print("GABI_POINTE message=%s" % message)
			check(message.get("action") is Dictionary and not (message.action as Dictionary).is_empty(), "Carrière neuve : un conseil de Gabi avec action")
		# Carte « Premiers pas » à 1280 : 13 px réels au moins ; puis masquée (sa hauteur décide si Gabi tient en pied
		# à 720 px : masquée, il y est toujours, comme sur les captures du vérificateur).
		# Un seul Gabi (choix de Léo, accord de Léo via le directeur, 02/12) : pendant les premiers pas, Gabi en pied
		# est masqué. Le guide est donc remis puis masqué à chaque taille (mêmes contrôles, mêmes seuils).
		PremiersPas.remettre(coach.profile)
		app._navigate("Bureau"); await settle(10)
		var carte: Control = app.root_content.find_child("GabiPremiersPasCarte", true, false)
		print("GABI_POINTE %s premiers pas=%s" % [nom, carte != null and carte.is_visible_in_tree()])
		if carte != null and carte.is_visible_in_tree():
			if t.x == 1280: polices(nom + " Premiers pas", carte)
			var masquer: Button = app.root_content.find_child("GabiPremiersPasMasquer", true, false)
			if t.x == 1280: check(masquer != null, nom + " : Premiers pas masquable")
			if masquer != null:
				masquer.emit_signal("pressed"); await settle(10)
				app._navigate("Bureau"); await settle(10)
		var zone_g: Control = app.root_content.find_child("GabiBureau", true, false)
		var carte_apres: Control = app.root_content.find_child("GabiPremiersPasCarte", true, false)
		print("GABI_POINTE %s zone=%s premiers pas apres=%s" % [nom, zone_g.get_global_rect() if zone_g else null, carte_apres != null and carte_apres.is_visible_in_tree()])
		# Bureau C2 (choix de Léo du 08/12/2026) : plus de Gabi en pied ; Gabi parle depuis son médaillon du bandeau, que
		# la bulle vise désormais (mêmes contrôles : pointe, rien de couvert, Gabi non recouvert).
		check(not is_instance_valid(coach._bureau_figure) or not coach._bureau_figure.is_visible_in_tree(), nom + " : plus de Gabi en pied au Bureau")
		var figure_c: Control = app.root_content.find_child("GabiBandeau", true, false)
		check(is_instance_valid(figure_c) and figure_c.is_visible_in_tree(), nom + " : Gabi dans le bandeau du Bureau")
		if not is_instance_valid(figure_c): continue
		var figure := figure_c.get_global_rect()
		# Règle de Léo (02/12/2026) : plus de bulle fixe du conseil, et aucune bulle ouverte d'elle-même en arrivant au Bureau.
		check(app.find_child("GabiBureauBulle", true, false) == null, nom + " : plus de bulle fixe du conseil au Bureau (seul Gabi)")
		check(not coach._bulle.visible, nom + " : aucune bulle ouverte d'elle-même au Bureau (%s)" % str(coach._contenu.get("titre", "")))
		# Les commandes du Bureau sont bien mesurées (plus de tuiles Saison ni de portraits des cadres au Bureau C2).
		var noms := commandes().map(func(z: Array) -> String: return str(z[0]))
		check(noms.any(func(s: String) -> bool: return s.begins_with("OfficeXv")) and noms.any(func(s: String) -> bool: return s.begins_with("OfficeStandingRow_")), nom + " : commandes du Bureau à l'écran")
		# Vrai clic sur Gabi en pied : sa bulle s'ouvre avec le conseil de la semaine (celui de l'ancienne bulle fixe).
		await conseil_au_clic(nom, figure)
		# Bulle ouverte d'un clic sur Gabi, avec le conseil en attente (actions comprises).
		if not message.is_empty():
			coach._attente = message.duplicate(true)
			coach._attente["route"] = str(app.route)
		coach._clic_bandeau(); await settle(10)
		var bulle: Control = coach._bulle
		check(bulle.visible, nom + " : la bulle s'ouvre au clic sur Gabi")
		check(coach._bulle_actions.visible and coach._bulle_actions.get_child_count() >= 2, nom + " : la bulle ouverte porte les actions du conseil")
		polices(nom + " bulle ouverte", bulle)
		contrastes(nom + " bulle ouverte", bulle)
		var cadre := bulle.get_global_rect()
		print("GABI_POINTE %s bulle=%s buste=%s" % [nom, cadre, figure])
		check(cadre.intersection(figure).get_area() < 1.0, nom + " : la bulle ne recouvre pas Gabi " + str(cadre.intersection(figure)))
		vise(nom + " bulle ouverte", cadre, pointe(bulle), figure)
		# « Saison · semaine » entier quand le glissement ne coûte rien (à 1280 la bulle garde sa place sous Gabi).
		if t.x > 1280: check(not cadre.intersects(coach._texte_saison()), nom + " : la bulle ne coupe pas « Saison · semaine »")
		check(cadre.position.y - figure.end.y <= 30.0 * app.size.y / 720.0, "%s : la pointe reste sur le médaillon (%d px)" % [nom, cadre.position.y - figure.end.y])
		# Zéro élément cliquable couvert, aux trois tailles, sans tolérance.
		var sous := couvertes(cadre)
		print("GABI_COUVRE %s %s" % [nom, sous])
		check(sous.is_empty(), nom + " : la bulle ouverte ne couvre aucun élément cliquable " + str(sous))
		# Choix de Léo (02/12/2026) : portraits et infirmerie du GROUPE s'effacent seulement quand la bulle ne tient pas
		# autrement ; à 2560 et 1920, le message habituel tient sans rien effacer.
		var etat: Array = effacables()
		print("GABI_EFFACE %s habituel %s" % [nom, etat])
		# Règle de Léo (02/12/2026, rétablie le 09/12) : hors parcours guidé, Gabi ne recouvre ni n'efface rien au Bureau, à toutes
		# les tailles. La bulle du Bureau C2 est large et plate, dans la bande libre sous la barre du haut (une seule rangée de
		# pilules, croix à droite).
		if t.x > 1280:
			check(int(etat[1]) == 0 and (coach.get("_effaces") as Array).is_empty(), nom + " : message habituel, rien d'effacé (la bulle tient) " + str(etat))
			check(bulle.get_global_rect().size.y <= 150.0 * app.size.y / 1080.0, "%s : la bulle du Bureau est plate (%d px de haut)" % [nom, bulle.get_global_rect().size.y])
		else:
			# 1280 × 720 : la bande libre sous la barre (49 px) est plus basse que la plus petite bulle lisible (63 px) ; seules les
			# commandes que la bulle couvre vraiment s'effacent, et elles reviennent à la fermeture.
			var hors_bulle: Array[String] = []
			for c: Variant in app.coach.get("_effaces"):
				if is_instance_valid(c) and not (c as Control).get_global_rect().intersects(cadre.grow(2.0)): hors_bulle.append(str((c as Control).name))
			check(hors_bulle.is_empty(), nom + " : seules les commandes couvertes par la bulle s'effacent " + str(hors_bulle))
		print("GABI_PLATE %s %s" % [nom, bulle.get_global_rect()])
		await echap()
		check(not bulle.visible and menu() == null, nom + " : Échap ferme la bulle, pas de menu")
		check(app.find_child("GabiBureauBulle", true, false) == null, nom + " : bulle fermée, aucune bulle fixe ne revient (seul Gabi)")
		check(int(effacables()[1]) == 0, nom + " : portraits et infirmerie revenus après Échap")
		# Message long (deux paragraphes, actions du conseil) : zéro élément cliquable couvert ; ce qui s'est effacé revient
		# à chaque fermeture (×, Échap, clic ailleurs, aide, visite), au changement d'écran et retour, au rechargement.
		if not message.is_empty():
			for fermeture: String in ["croix", "echap", "clic", "aide", "visite", "ecran", "recharge"]:
				await ouvrir_long(message)
				check(bulle.visible, "%s message long (%s) : bulle ouverte" % [nom, fermeture])
				var cadre_long := bulle.get_global_rect()
				var sous_long := couvertes(cadre_long)
				print("GABI_LONG %s %s bulle=%s effaces=%s couvre=%s" % [nom, fermeture, cadre_long, effacables(), sous_long])
				check(sous_long.is_empty(), "%s message long (%s) : la bulle ne couvre aucun élément cliquable %s" % [nom, fermeture, sous_long])
				if fermeture == "croix": contrastes(nom + " message long", bulle)
				check(cadre_long.intersection(figure).get_area() < 1.0, "%s message long : la bulle ne recouvre pas Gabi" % nom)
				match fermeture:
					"croix":
						(bulle.find_child("GabiBulleFermer", true, false) as Button).emit_signal("pressed"); await settle()
					"echap": await echap()
					"clic":
						var p := point_libre()
						check(p.x >= 0.0, nom + " : un point libre pour cliquer ailleurs")
						await clic(p)
					"aide": coach.open_help(); await settle()
					"visite": coach.open_tour(); await settle()
					"ecran":
						app._navigate("Effectif"); await settle(10)
						var jusqua := Time.get_ticks_msec() + 2000
						while bulle.is_visible_in_tree() and Time.get_ticks_msec() < jusqua: await process_frame
						print("GABI_ECRAN %s route=%s bulle=%s/%s" % [nom, app.route, bulle.visible, bulle.is_visible_in_tree()])
					"recharge":
						# Bureau reconstruit, bulle toujours ouverte : elle se replace et ne couvre toujours rien.
						app._navigate("Bureau"); await settle(10)
						var sous_recharge := couvertes(bulle.get_global_rect()) if bulle.visible else []
						check(sous_recharge.is_empty(), "%s message long après rechargement : rien de couvert %s" % [nom, sous_recharge])
						await echap()
				# (Sur l'Effectif, Gabi peut dire un autre mot : seule la bulle du Bureau doit avoir disparu.)
				check(not bulle.is_visible_in_tree() or str(coach._contenu.get("route", "")) != "Bureau", "%s message long : la bulle du Bureau n'est plus à l'écran (%s)" % [nom, fermeture])
				check(int(effacables()[1]) == 0, "%s : portraits et infirmerie revenus après fermeture (%s) %s" % [nom, fermeture, effacables()])
				if coach.expanded: coach.close(); await settle()
				var m0 := menu()
				if m0 != null: m0.hide(); m0.queue_free(); await settle()
				if str(app.route) != "Bureau": app._navigate("Bureau"); await settle(10)
				if coach.expanded: coach.close(); await settle()
				check(int(effacables()[1]) == 0, "%s : au retour au Bureau (%s), rien ne reste effacé %s" % [nom, fermeture, effacables()])
		# Le premier clic ferme, le suivant agit : un clic sur la partie d'une commande effacée qui dépasse de la bulle ferme la
		# bulle (tout revient) sans actionner cette commande.
		if not message.is_empty() and str(app.route) == "Bureau":
			await ouvrir_long(message)
			var cadre_c: Rect2 = bulle.get_global_rect().grow(6.0)
			var cible_c := Vector2(-1, -1)
			for c: Variant in coach.get("_effaces"):
				if not is_instance_valid(c): continue
				var rc: Rect2 = (c as Control).get_global_rect()
				if rc.end.x > cadre_c.end.x + 8.0: cible_c = Vector2(rc.end.x - 4.0, rc.get_center().y)
				elif rc.end.y > cadre_c.end.y + 8.0: cible_c = Vector2(rc.get_center().x, rc.end.y - 4.0)
				if cible_c.x >= 0.0: break
			print("GABI_CLIC_FERME %s cible=%s effaces=%d" % [nom, cible_c, (coach.get("_effaces") as Array).size()])
			if cible_c.x >= 0.0:
				await clic(cible_c)
				check(not bulle.visible, nom + " : un clic sur une commande effacée ferme la bulle")
				check(str(app.route) == "Bureau", nom + " : ce premier clic n'actionne pas la commande dessous (" + str(app.route) + ")")
				check(int(effacables()[1]) == 0, nom + " : tout est revenu après ce clic " + str(effacables()))
				if str(app.route) != "Bureau": app._navigate("Bureau"); await settle(10)
			else:
				coach.fermer_bulle(); await settle()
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
	await jamais_seule()
	await routes_entieres(message)
	await avant_match_au_clic()
	print("GABI POINTE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
