extends SceneTree
## Gabi dans le bandeau du haut et chez lui au Bureau (choix de Léo, 13/11/2026 : option « A + C »), sur une
## vraie carrière Monde (moteur réel) :
## - Gabi présent dans le bandeau des écrans principaux (visage, remarque), sans recouvrir aucun texte ni
##   bouton ; au Bureau seulement, où Gabi est déjà en pied dans la colonne, le visage et la remarque quittent le
##   bandeau (recherche élargie, date inchangée) ; un clic ouvre sa bulle (avis + menu), qui descend du bandeau et se ferme d'un clic ailleurs ;
## - zone de Gabi au Bureau sans chevauchement avec les blocs, qui restent lisibles (plus de bouton
##   « Préparer la suite du club » sur « Tout le calendrier ») ;
## - mise en page revenue à 100 % (plus de bande basse réservée ni de médaillon dans le coin) ;
## - Gabi coupé : bandeau vide, Bureau classique ; réactivé : il revient.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const C = preload("res://ui/immersive08/components.gd")
const ROUTES := ["Réception", "Bureau", "Effectif", "Composition", "Préparation", "Recrutement", "Club", "Finances", "Classements", "Formation"]
const OFFICE_CARDS := ["OfficeFixture", "OfficeDecisions", "OfficeGroup", "OfficeStandings", "OfficeJournal", "OfficeRecruitment"]
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

## Attente légère : quelques images pour la mise en page, puis la fin de l'animation d'ouverture de la bulle
## (signal d'état plutôt que délai fixe de 0,3 s + 10 images, appelé ~60 fois).
func settle() -> void:
	for i in 4: await process_frame
	var coach: Control = app.coach if app != null else null
	var until := Time.get_ticks_msec() + 2000
	while coach != null and coach._bulle_tween != null and coach._bulle_tween.is_running() and Time.get_ticks_msec() < until: await process_frame

## Durée de chaque phase (diagnostic CI : GABI_PHASE <nom> <ms>).
var _phase_start := 0
func phase(name: String) -> void:
	var now := Time.get_ticks_msec()
	if _phase_start > 0: print("GABI_PHASE ", name, " ", now - _phase_start)
	_phase_start = now

func capture(id: String) -> void:
	var directory := OS.get_environment("CD_GABI_CAPTURES")
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(id + ".png"))

func inside(node: Node, ancestor: Node) -> bool:
	while node != null:
		if node == ancestor: return true
		node = node.get_parent()
	return false

## Rectangle peint d'un contrôle (texte resserré pour un libellé), coupé par ses ancêtres qui découpent.
func painted(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	if control is Label:
		var label: Label = control
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var font: Font = label.get_theme_font("font")
			var px: int = label.get_theme_font_size("font_size")
			var scale := control.get_global_transform().get_scale().x
			var width := minf(rect.size.x, font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * scale)
			var left := rect.position.x
			if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: left += (rect.size.x - width) / 2.0
			elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: left = rect.end.x - width
			rect = Rect2(left, rect.position.y, width, minf(rect.size.y, font.get_height(px) * scale * 1.2))
	var ancestor: Node = control.get_parent()
	while ancestor is Control:
		if ancestor.clip_contents: rect = rect.intersection(ancestor.get_global_rect())
		ancestor = ancestor.get_parent()
	return rect

## Textes, boutons et icônes visibles de l'écran, hors du sous-arbre `except`.
func content(except: Array) -> Array:
	var result: Array = []
	for node in app.root_content.find_children("*", "Control", true, false):
		var control: Control = node
		if not control.is_visible_in_tree() or control.modulate.a < .05: continue
		if except.any(func(other: Node) -> bool: return inside(control, other)): continue
		var keep := false
		if control is Label: keep = not (control as Label).text.strip_edges().is_empty()
		elif control is BaseButton: keep = true
		elif control is TextureRect: keep = control.size.x * control.get_global_transform().get_scale().x <= 64.0
		if not keep: continue
		var rect := painted(control)
		if rect.has_area(): result.append([control, rect])
	return result

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	phase("")
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	phase("demarrage")
	app._command("new_career", {"club": 0, "mode": "world-champ"}); await wait_model()
	phase("creation_carriere")
	await ContextualFlow.settle_club_meetings(app, self, check)
	phase("reunions_club")
	check(str(app.model.meta.get("mode")) == "world", "Carrière Monde")
	var coach: Control = app.coach
	app._navigate("Bureau"); await settle()
	if coach.expanded: coach.close(); await settle()
	await layout_normal()
	phase("mise_en_page")
	var zones := {}
	for route: String in ROUTES:
		if coach.expanded: coach.close()
		app._navigate(route); await settle()
		if coach.expanded: coach.close()
		coach.fermer_bulle(); await settle()
		await bandeau(route)
		if route != "Bureau": zones[route] = coach._zones_interactives().size()
	# Ouvrir la bulle place celle-ci hors des contrôles interactifs de l'écran : coût quadratique en leur nombre
	# (~44 s sur le runner pour Effectif). Une seule ouverture sur Effectif ; le reste sur l'écran le plus léger.
	var legere := "Réception"
	for route: String in zones: if int(zones[route]) < int(zones[legere]): legere = route
	print("GABI_ZONES ", zones, " legere=", legere)
	phase("bandeaux")
	await bulle(legere)
	phase("bulle")
	await bureau()
	phase("bureau")
	await coupe()
	phase("coupe")
	print("GABI_BANDEAU ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	quit(1 if failures.size() > 0 else 0)

## Plus de bande basse ni de médaillon : la mise en page reprend sa taille d'avant #684.
func layout_normal() -> void:
	var layout: Control = app.root_content.get_node("ImmersiveLayout")
	var reference := Vector2(2560, 1440) * C.density
	var factor := minf(app.root_content.size.x / reference.x, app.root_content.size.y / reference.y)
	var footer_px := C.px(44)
	if footer_px * factor < 38.0 and app.root_content.size.y > 38.0:
		factor = minf(factor, (app.root_content.size.y - 38.0) / (reference.y - footer_px))
	check(absf(layout.scale.y - factor) < 0.0005, "Mise en page à 100 %% : échelle %.4f (attendu %.4f, sans bande basse)" % [layout.scale.y, factor])
	check(layout.scale.y >= 0.99, "Mise en page non réduite en 1080p (%.4f)" % layout.scale.y)
	var footer: Control = app.root_content.find_child("ImmersiveFooter", true, false)
	check(footer != null and footer.custom_minimum_size.y <= maxf(C.px(44), 38.0 / layout.scale.y) + 0.5, "Pied de page sans bande réservée")
	check(app.root_content.find_child("CoachCompactDock", true, false) == null, "Plus de dock de Gabi dans le pied de page")
	check(app.find_child("GabiAvis", true, false) == null, "Plus de bouton « Ton avis, Gabi ? » dans le pied de page")
	var shell: GDScript = load("res://ui/immersive08/shell.gd")
	check(not shell.get_script_constant_map().has("GABI_BAND"), "Plus de réserve de coin (GABI_BAND)")

func bandeau(route: String) -> void:
	var coach: Control = app.coach
	var zone: Control = app.root_content.find_child("GabiBandeau", true, false)
	var topbar: Control = app.root_content.find_child("ImmersiveTopbar", true, false)
	if route == "Bureau":
		await bandeau_bureau(zone, topbar)
		return
	check(app.root_content.find_child("GabiBureau", true, false) == null, "Gabi en pied seulement au Bureau : " + route)
	check(zone != null and zone.is_visible_in_tree(), "Gabi dans le bandeau : " + route)
	if zone == null or topbar == null: return
	var band := zone.get_global_rect()
	check(topbar.get_global_rect().grow(1).encloses(band), "Zone de Gabi dans le bandeau du haut : " + route)
	# Coque commune (charte §7.1) : médaillon seul (54 × 36 px à 1920) à côté de la touche « F1 » ; la remarque du
	# moment ne défile plus dans la barre (son avis reste au clic, l'indice sur le médaillon).
	check(zone.get_meta("compact", false) and band.size.y >= 24.0 and absf(band.size.x / band.size.y - 1.5) < .05, "Médaillon de Gabi compact et ovale 3:2 (%d × %d px) : %s" % [band.size.x, band.size.y, route])
	var face: Control = zone.find_child("GabiMedaillon", true, false)
	check(face != null and face.is_visible_in_tree() and band.grow(1).encloses(face.get_global_rect()), "Visage de Gabi dans le bandeau : " + route)
	check(face != null and bool(face.get("ovale")), "Médaillon ovale tracé, sans disque ni pastille : " + route)
	var image: TextureRect = zone.find_child("GabiVisageImage", true, false)
	check(image != null and image.texture != null, "Visage de Gabi rendu (texture du portrait) : " + route)
	for id: String in ["GabiFil", "GabiBandeauTitre", "GabiPastille"]:
		var node := zone.find_child(id, true, false) as Control
		check(node == null or not node.is_visible_in_tree(), "Coque commune : %s retiré de la barre : %s" % [id, route])
	var help := topbar.find_child("GabiF1", true, false) as Button
	check(help != null and help.is_visible_in_tree() and help.get_global_rect().position.x >= band.end.x - 1.0, "Touche « F1 » à droite du médaillon : " + route)
	check(coach._adjoint_actif(), "Gabi actif dans le bandeau : " + route)
	var covered: Array = []
	for item: Array in content([zone, coach]):
		if (item[1] as Rect2).intersects(band): covered.append(str((item[0] as Node).name) + ":" + str((item[0] as Control).get("text") if (item[0] as Control).get("text") != null else ""))
	check(covered.is_empty(), "Gabi ne recouvre aucun texte ni bouton du bandeau ou de l'écran : %s %s" % [route, covered])
	var search: Control = topbar.find_child("ImmersiveSearch", true, false)
	var date: Control = topbar.find_child("ImmersiveCalendarDate", true, false)
	check(search != null and search.is_visible_in_tree() and not search.get_global_rect().intersects(band), "Recherche lisible, à côté de Gabi : " + route)
	check(date != null and date.is_visible_in_tree() and not date.get_global_rect().intersects(band) and date.get_global_rect().end.x < band.position.x, "Date lisible, à gauche de Gabi : " + route)
	check(app.header_date != null and not str(app.header_date.text).is_empty(), "Date affichée : " + route)
	await capture("bandeau-" + route.to_lower())

## Fil de la remarque (retours du 19 novembre 2026, 1280×720) : au départ d'un passage, le début du texte
## est entier après une marge intérieure, sans fondu à gauche ; quand le texte défile, fondu à droite, puis
## fondu à gauche dès qu'il a bougé (plus de lettre coupée net au bord).
func fil_entier(coach: Control, zone: Control, route: String) -> void:
	var fil: Control = zone.find_child("GabiFil", true, false)
	var texte: Label = zone.find_child("GabiRemarque", true, false)
	var droite: Control = zone.find_child("GabiFilFondu", true, false)
	var gauche: Control = zone.find_child("GabiFilFonduGauche", true, false)
	check(fil != null and texte != null and droite != null and gauche != null, "Fil de Gabi : texte et fondus des deux bords : " + route)
	if fil == null or texte == null or droite == null or gauche == null: return
	coach._fil_regle(true)
	await process_frame
	check(coach._fil_marge >= 4.0 and texte.position.x >= coach._fil_marge - 0.5 and texte.get_global_rect().position.x > fil.get_global_rect().position.x, "Fil de Gabi : marge intérieure gauche, début du texte entier au départ (%.1f px) : %s" % [texte.position.x, route])
	check(not gauche.visible, "Fil de Gabi : pas de fondu à gauche au départ : " + route)
	var defile: bool = coach._fil_largeur > 0.0
	check(not defile or droite.visible, "Fil de Gabi : fondu à droite quand le texte défile : " + route)
	if defile and not coach._survol and not coach._bulle.visible:
		coach._fil_pause = 0.0
		coach._defiler(0.5)
		check(gauche.visible and texte.position.x < coach._fil_marge, "Fil de Gabi : en défilant, fondu à gauche (%.1f px) : %s" % [texte.position.x, route])
		coach._fil_regle(true)

## Bureau : Gabi en pied est affiché, donc plus de visage ni de remarque dans le bandeau (une seule Gabi à l'écran).
func bandeau_bureau(zone: Control, topbar: Control) -> void:
	var coach: Control = app.coach
	check(app.root_content.find_child("GabiBureau", true, false) != null, "Bureau : Gabi en pied affiché")
	check(zone != null and zone.get_meta("masque", false), "Bureau : bandeau de Gabi marqué comme masqué")
	for id: String in ["GabiMedaillon", "GabiVisageImage", "GabiRemarque", "GabiBandeauTitre", "GabiPastille", "GabiFil"]:
		var node: Node = zone.find_child(id, true, false) if zone != null else null
		check(node == null or not (node as Control).is_visible_in_tree(), "Bureau : %s masqué dans le bandeau" % id)
	check(zone == null or zone.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Bureau : zone masquée sans clic (ne gêne pas la recherche)")
	check(coach._adjoint_actif(), "Bureau : Gabi reste actif (bulle, conseil) via Gabi en pied")
	var search: Control = topbar.find_child("ImmersiveSearch", true, false)
	var date: Control = topbar.find_child("ImmersiveCalendarDate", true, false)
	# Club à plafond ou quota : les jauges sont dans la barre et la recherche est repliée en loupe.
	var jauges: bool = topbar.find_child("ImmersiveGauges", true, false) != null
	check(search != null and search.is_visible_in_tree() and (bool(search.get_meta("repliee", false)) if jauges else search.size.x >= 293.0 * C.density), "Bureau : recherche entière, ou loupe avec les jauges (%d px)" % search.size.x)
	check(date != null and date.is_visible_in_tree() and date.get_global_rect().position.x > search.get_global_rect().end.x, "Bureau : date lisible, à droite de la recherche")
	check(topbar.get_global_rect().grow(1).encloses(search.get_global_rect()) and topbar.get_global_rect().grow(1).encloses(date.get_global_rect()), "Bureau : recherche et date dans le bandeau")
	check(app.header_date != null and not str(app.header_date.text).is_empty(), "Bureau : date affichée")
	await capture("bandeau-bureau")

## Clic sur Gabi : bulle d'avis (« Ton avis, Gabi ? » + menu), sous le bandeau ; fermée d'un clic ailleurs.
func bulle(legere: String) -> void:
	var coach: Control = app.coach
	app._navigate("Effectif"); await settle()
	if coach.expanded: coach.close()
	coach.fermer_bulle()
	coach._attente.clear()
	var zone: Control = app.root_content.find_child("GabiBandeau", true, false)
	if zone == null: return
	await click_at(zone.get_global_rect().get_center())
	var bubble: Control = coach._bulle
	check(bubble.visible, "Clic sur Gabi : sa bulle s'ouvre")
	check(str(coach._bulle_titre.text) == "TON AVIS, GABI ?", "La bulle donne son avis : " + str(coach._bulle_titre.text))
	check(not str(coach._bulle_texte.text).is_empty(), "Avis non vide")
	for id in ["GabiMenuAide", "GabiMenuVisite"]:
		check(bubble.find_child(id, true, false) != null, "Menu de la bulle : " + id)
	var topbar: Control = app.root_content.find_child("ImmersiveTopbar", true, false)
	check(bubble.get_global_rect().position.y >= topbar.get_global_rect().end.y - 1, "La bulle descend du bandeau (sous lui)")
	check(Rect2(Vector2.ZERO, app.size).grow(1).encloses(bubble.get_global_rect()), "Bulle entière dans l'application")
	await capture("bulle-effectif")
	# Coût de l'ouverture sur Effectif (296 contrôles : ~44 s avant) et placement hors de tout contrôle interactif.
	var t0 := Time.get_ticks_usec()
	coach._layout_bulle()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("GABI_BULLE_MS effectif=", ms, " zones=", coach._zones_interactives().size())
	check(ms < 250.0, "Ouverture de la bulle sur Effectif rapide : %.1f ms (< 250 ms)" % ms)
	# Effectif est trop dense pour toujours offrir une place libre : la bulle y prend le moindre recouvrement (consigné).
	var recouvre := 0
	for z: Rect2 in coach._zones_interactives():
		if bubble.get_global_rect().intersects(z): recouvre += 1
	print("GABI_BULLE_RECOUVRE effectif=", recouvre)
	# Un clic ailleurs ferme la bulle (sans être avalé).
	await click_at(Vector2(app.size.x * .45, app.size.y * .8))
	check(not bubble.visible, "Un clic ailleurs ferme la bulle")
	# La suite sur l'écran le plus léger (même Gabi, même bulle).
	app._navigate(legere); await settle()
	coach.fermer_bulle(); coach._attente.clear()
	zone = app.root_content.find_child("GabiBandeau", true, false)
	if zone == null: return
	# Elle ne reste pas ouverte : fermeture d'elle-même après le temps de lecture.
	await click_at(zone.get_global_rect().get_center())
	check(bubble.visible, "Bulle rouverte")
	var recouvre_legere := 0
	for z: Rect2 in coach._zones_interactives():
		if bubble.get_global_rect().intersects(z): recouvre_legere += 1
	check(recouvre_legere == 0, "La bulle ne recouvre aucun contrôle interactif sur %s (%d)" % [legere, recouvre_legere])
	coach._bulle_reste = 0.05
	for i in 12: await process_frame
	check(not bubble.visible, "La bulle se ferme d'elle-même")
	# Le menu ouvre l'aide de l'écran en grand (mode grand conservé), et un second clic sur Gabi ferme la bulle.
	await click_at(zone.get_global_rect().get_center())
	await click_at(zone.get_global_rect().get_center())
	check(not bubble.visible, "Second clic sur Gabi : bulle refermée")
	# Limite de fréquence : une seule bulle spontanée par jour de jeu.
	coach._jour_spontane = ""
	check(coach._spontane_permis(), "Première bulle spontanée du jour permise")
	check(not coach._spontane_permis(), "Seconde bulle spontanée du même jour refusée (elle attend sous l'indice)")
	coach._attente = {"genre": "contexte", "titre": "GABI", "texte": "Un mot pour toi, coach.", "route": str(app.route), "categorie": "consigne", "ton": "neutre"}
	coach._maj_indice()
	await settle()
	var face: Control = zone.find_child("GabiMedaillon", true, false)
	check(face != null and face.indice, "Indice discret quand Gabi a quelque chose à dire")
	check(str(coach._remarque) == "Un mot pour toi, coach.", "Le fil du bandeau donne le message en attente")
	await click_at(zone.get_global_rect().get_center())
	check(bubble.visible and str(coach._bulle_texte.text) == "Un mot pour toi, coach.", "Clic : le message en attente s'ouvre")
	check(not face.indice, "Indice éteint une fois le message lu")
	coach.fermer_bulle()

func transparent(button: Button) -> bool:
	var style := button.get_theme_stylebox("normal") as StyleBoxFlat
	return style != null and style.bg_color.a < .05 and (style.border_color.a < .05 or style.get_border_width_min() == 0)

func click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point; motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down
		event.position = point; event.global_position = point
		root.push_input(event, true)
		await process_frame
	await settle()

## Bureau : la zone de Gabi est une vraie zone de l'écran, sans chevauchement, et les blocs restent lisibles.
func bureau() -> void:
	var coach: Control = app.coach
	# Un seul Gabi (choix de Léo, accord de Léo via le directeur, 02/12) : pendant les premiers pas, Gabi en pied est
	# masqué au profit du guide du menu. Ces contrôles visent Gabi en pied : guide masqué d'abord, mêmes contrôles.
	load("res://guide/gabi_premiers_pas.gd").masquer(coach.profile)
	app._navigate("Bureau"); await settle()
	if coach.expanded: coach.close()
	coach.fermer_bulle(); await settle()
	var zone: Control = app.root_content.find_child("GabiBureau", true, false)
	check(zone != null and zone.is_visible_in_tree(), "Zone de Gabi au Bureau")
	if zone == null: return
	var rect := zone.get_global_rect()
	var body: Rect2 = app.body_scroll.get_global_rect()
	check(rect.position.x >= body.position.x - 1 and rect.end.x <= body.end.x + 1, "Zone de Gabi dans la largeur de l'écran")
	# Refonte du 30/11 : Gabi est dans le bloc Saison (plus une colonne haute) ; la zone garde la hauteur de son buste.
	check(rect.size.y >= 150.0 * app.size.y / 1080.0, "Zone de Gabi à la hauteur de son buste (saison, bilan, buste)")
	for id: String in OFFICE_CARDS:
		var card: Control = app.root_content.find_child(id, true, false)
		# La frise « Prochains matchs » est dans la colonne de Gabi (choix de Léo) : elle n'est pas à côté mais dedans.
		if card == null or zone.is_ancestor_of(card): continue
		check(not card.get_global_rect().intersects(rect), "Zone de Gabi sans chevauchement : " + id)
	# Le carnet de la semaine n'est plus au Bureau (30/11) : le bilan de la saison (objectif du conseil) et le lien « Mon carnet » le remplacent.
	var carnet: Control = zone.find_child("OfficeBoardObjective", true, false)
	var figure: Control = zone.find_child("GabiBureauFigure", true, false)
	check(carnet != null and zone.find_child("OpenCoachNotebook", true, false) != null and figure != null, "Bilan de la saison, lien du carnet et buste de Gabi")
	if carnet != null and figure != null:
		check(not carnet.get_global_rect().intersects(figure.get_global_rect()), "Buste de Gabi sans chevauchement du bilan de la saison")
		check(rect.grow(1).encloses(carnet.get_global_rect()) and rect.grow(1).encloses(figure.get_global_rect()), "Bilan et figure dans la zone")
		check((figure as TextureRect).texture != null, "Buste de Gabi rendu")
		check(figure.get_global_rect().size.y >= app.size.y * .14 and figure.get_global_rect().size.y <= app.size.y * .22, "Buste de Gabi de 160 à 200 px (%d px de haut)" % figure.get_global_rect().size.y)
	# Plus de carnet de la semaine (30/11) : pas de doublon de l'État du groupe, la parole de Gabi (bulle fixe) porte le conseil.
	for key in ["groupe", "alerte"]: check(zone.find_child("GabiLigne_" + key, true, false) == null, "Pas de doublon de l'État du groupe : " + key)
	# Règle de Léo (02/12/2026, accord via le directeur) : plus de bulle fixe ; la parole et « Suivre le conseil » sont
	# dans la bulle ouverte d'un clic sur Gabi (contrôles plus bas, mêmes valeurs).
	var legende: Label = app.root_content.find_child("OfficeFixtureCaption", true, false)
	# Avant la programmation des amicaux (début de carrière) il n'y a pas de prochain match : la carte dit alors où en est la semaine.
	var carte_match: Control = app.root_content.find_child("OfficeFixture", true, false)
	var dit_le_match: bool = legende != null and not legende.text.strip_edges().is_empty()
	if not dit_le_match and carte_match != null:
		dit_le_match = carte_match.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.is_visible_in_tree() and not l.text.strip_edges().is_empty())
	check(dit_le_match, "Synthèse de la semaine : match (carte du prochain match)")
	if is_instance_valid(coach._pied):
		check(coach._pied.visible, "Gabi animé pendant l'affichage du Bureau")
	# Blocs du Bureau : aucun bouton n'en recouvre un autre ni un texte (correction de « Préparer la suite »).
	var planning: Control = app.root_content.find_child("OfficeManagerPlanning", true, false)
	var calendar: Control = app.root_content.find_child("OfficeCalendarAction", true, false)
	# Large : « Préparer la suite du club » n'est plus au Bureau (dans Préparation) ; le lien du calendrier reste seul.
	check(calendar != null and (planning == null or not planning.get_global_rect().intersects(calendar.get_global_rect())), "« Tout le calendrier » est présent et sans chevauchement")
	for id: String in OFFICE_CARDS:
		var card: Control = app.root_content.find_child(id, true, false)
		if card == null: continue
		var buttons := card.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.text.strip_edges().is_empty())
		var labels := card.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree() and not l.text.strip_edges().is_empty())
		for button: Button in buttons:
			for other: Button in buttons:
				if other != button and other.get_instance_id() > button.get_instance_id(): check(not button.get_global_rect().intersects(other.get_global_rect()), "Boutons distincts dans %s : %s / %s" % [id, button.text, other.text])
			for label: Label in labels:
				if inside(label, button): continue
				# Un texte peut frôler un bouton (quelques pixels de la boîte de ligne) : on refuse qu'il passe dessous.
				# Un bouton transparent (titre cliquable d'une priorité) ne masque pas le texte qui le touche.
				if transparent(button): continue
				var text_rect := painted(label)
				var shared := text_rect.intersection(button.get_global_rect()).get_area()
				check(shared <= text_rect.get_area() * 0.3, "Texte lisible dans %s : « %s » sous « %s »" % [id, label.text, button.text])
		var outside := card.get_global_rect().grow(2)
		for label: Label in labels:
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF: check(outside.encloses(painted(label)) or painted(label).size.x < 1, "Texte dans son bloc %s : %s" % [id, label.text])
	# Bulle ouverte depuis Gabi en pied (visage du bandeau masqué) : à gauche de la colonne, sans la recouvrir.
	await click_at(figure.get_global_rect().get_center() if figure != null else rect.get_center())
	check(coach._bulle.visible, "Bureau : clic sur Gabi en pied, sa bulle s'ouvre")
	# Le conseil de la semaine se lit dans cette bulle (ex-bulle fixe) : parole dans la zone, « Suivre le conseil ».
	var parole: Label = coach._bulle_texte
	check(coach._bulle.visible and not parole.text.strip_edges().is_empty(), "Synthèse de la semaine : conseil")
	if coach._bulle.visible: check(rect.grow(1).encloses(parole.get_global_rect()), "Parole de Gabi dans la zone : conseil")
	var follow: Button = coach._bulle_suivre
	check(coach._bulle.visible and is_instance_valid(follow) and follow.text == "Suivre le conseil", "Conseil avec action au Bureau")
	var colonne := zone.get_global_rect()
	# DA du Bureau : la bulle s'ouvre dans la colonne de Gabi, à gauche de son buste, sans cacher son visage.
	check(figure != null and not coach._bulle.get_global_rect().intersects(figure.get_global_rect().grow(-6.0)), "Bureau : la bulle ne recouvre pas le buste de Gabi")
	check(Rect2(Vector2.ZERO, app.size).grow(1).encloses(coach._bulle.get_global_rect()), "Bureau : bulle entière dans l'application")
	await capture("bureau-bulle")
	# Une réplique spontanée commence par l'information utile du moteur, avec son bouton d'action.
	app.model["gabi"] = {"replique": {"cle": "test:1", "genre": "match", "texte": "Prochain match demain contre Les Ormes.", "action": {"type": "ecran", "route": "Préparation", "libelle": "Ouvrir la préparation"}}, "ambiance": false}
	var utile: Dictionary = coach._replique_utile({"genre": "contexte", "titre": "GABI · BUREAU", "texte": "La cafetière peut attendre."}, "La cafetière peut attendre.")
	check(str(utile.get("texte", "")).begins_with("Prochain match") and not str(utile.get("texte", "")).contains("cafetière"), "Réplique spontanée : l'info utile d'abord, sans ambiance quand elle n'est pas de tour")
	check(utile.get("action") is Dictionary and str(utile.action.get("libelle", "")) == "Ouvrir la préparation", "Réplique spontanée : bouton d'action présent")
	coach._montrer(utile); await settle()
	check(coach._bulle.visible and coach._bulle.find_child("GabiSuivreConseil", true, false) != null, "La bulle utile porte son bouton d'action")
	# Générique : aucune zone interactive visible (boutons) n'est recouverte par la bulle ouverte au Bureau.
	var recouverts := 0
	for node: Node in app.root_content.find_children("*", "BaseButton", true, false):
		var bouton := node as BaseButton
		if bouton.is_visible_in_tree() and bouton.mouse_filter != Control.MOUSE_FILTER_IGNORE and not coach._bulle.is_ancestor_of(bouton) and not inside(bouton, zone) and not inside(bouton, coach._bandeau) and bouton.get_global_rect().size.x > 4.0:
			if bouton.get_global_rect().intersects(coach._bulle.get_global_rect()): recouverts += 1
	check(recouverts == 0, "Bureau : la bulle ne recouvre aucun bouton (%d recouverts)" % recouverts)
	await capture("bureau-bulle-utile")
	coach.fermer_bulle(); await settle()
	check(coach._replique_utile({"genre": "contexte", "texte": "x"}, "").is_empty() == false, "Info déjà dite : la réplique reste libre avant consommation")
	coach._consommer(utile)
	check(coach._replique_utile({"genre": "contexte", "texte": "x"}, "x").is_empty(), "Info déjà dite : Gabi se tait au lieu de se répéter")
	await capture("bureau")

## Réglage pour couper Gabi : bandeau vide, Bureau classique ; F1 (aide) le réactive.
func coupe() -> void:
	var coach: Control = app.coach
	app._navigate("Bureau"); await settle()
	coach.disable(); await settle()
	var zone: Control = app.root_content.find_child("GabiBandeau", true, false)
	check(zone == null or not zone.is_visible_in_tree(), "Gabi coupé : plus de Gabi dans le bandeau")
	check(app.root_content.find_child("GabiBureau", true, false) == null, "Gabi coupé : Bureau classique")
	var fixture: Control = app.root_content.find_child("OfficeFixture", true, false)
	check(fixture != null and absf(fixture.size.x - 2248 * C.density) <= 1.5, "Gabi coupé : la carte du prochain match garde sa pleine largeur, les blocs ne bougent pas")
	coach.open_help(); await settle()
	coach.close(); await settle()
	zone = app.root_content.find_child("GabiBandeau", true, false)
	check(zone != null and zone.is_visible_in_tree(), "Gabi réactivé : de retour dans le bandeau")
	check(app.root_content.find_child("GabiBureau", true, false) != null, "Gabi réactivé : de retour au Bureau")
