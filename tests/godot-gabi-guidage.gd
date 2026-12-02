extends SceneTree
## Guidage des premiers pas par Gabi (choix de Léo du 01/12), sur une vraie carrière Monde (moteur réel) :
## - Gabi montre la cible du pas MAINTENANT depuis sa bulle de BD (spot sur la cible, reste assombri) ;
## - la cible reste cliquable à travers le spot (vrai clic) ; un pas fait (écran ouvert ou décision du moteur) fait
##   réagir Gabi (FAIT) puis avancer le guide au pas suivant ;
## - un clic ailleurs ou Échap lève le spot, sans changer d'écran ni ouvrir le menu (Échap suivant : le menu) ;
## - la bulle et Gabi tiennent dans la fenêtre et ne couvrent aucun bouton, à 1280, 1920 et 2560 ;
## - « Gabi » au Bureau ouvre la liste des pas (FAIT / MAINTENANT / ENSUITE), Échap la ferme avant le menu ;
## - Réglages : la pastille « Premiers pas » masque puis remet le guide ; « Masquer » du Bureau le retire.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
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

func settle(n := 8) -> void:
	for i in n: await process_frame

func taille(t: Vector2i) -> void:
	root.size = t
	DisplayServer.window_set_size(t)
	await settle()

func aller(route: String) -> void:
	app._navigate(route); await settle()
	if app.coach.expanded: app.coach.close(); await settle()
	await create_timer(.4).timeout
	await settle()

func guide() -> Control:
	return app.get_node_or_null("GabiGuidage")

func rect(noeud: Control) -> Rect2:
	var t := noeud.get_global_transform_with_canvas()
	return Rect2(t * Vector2.ZERO, t.basis_xform(noeud.size))

func cliquer(point: Vector2) -> void:
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		clic.position = point
		clic.global_position = point
		root.push_input(clic)
		await process_frame
	await settle()

func echap() -> void:
	for appui: bool in [true, false]:
		var touche := InputEventKey.new()
		touche.keycode = KEY_ESCAPE
		touche.physical_keycode = KEY_ESCAPE
		touche.pressed = appui
		root.push_input(touche)
		await process_frame
	await settle()

func menu_ouvert() -> bool:
	return app.find_child("ImmersivePauseMenu", true, false) != null

## Attend la fin de la réaction « FAIT » (au plus 8 s) : le guide montre alors le pas suivant.
func attendre_reaction() -> void:
	var until := Time.get_ticks_msec() + 8000
	while guide() != null and guide().reaction > 0.0 and Time.get_ticks_msec() < until: await process_frame
	await create_timer(.4).timeout
	await settle()

func cle_courante() -> String:
	return str(guide().courant.get("cle", "")) if guide() != null else ""

## Bulle et Gabi entiers dans la fenêtre, sans couvrir un bouton visible (#1434).
func mise_en_page(suffixe: String) -> void:
	var g := guide()
	check(g != null and g.visible, "Guide visible" + suffixe)
	if g == null: return
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size))
	check(g.bulle.size.x > 0.0 and fenetre.encloses(g.bulle), "Bulle entière dans la fenêtre" + suffixe)
	check(g.disque.size.x > 0.0 and fenetre.encloses(g.disque), "Gabi entier dans la fenêtre" + suffixe)
	check(g.cible.size.x > 0.0, "Cible montrée : " + str(g.nom_cible) + suffixe)
	check(g.bulle.size.y >= 24.0, "Bulle lisible (%.0f px de haut)" % g.bulle.size.y + suffixe)
	for noeud: Node in app.find_children("*", "BaseButton", true, false):
		var bouton := noeud as Control
		if not bouton.is_visible_in_tree() or bouton.mouse_filter == Control.MOUSE_FILTER_IGNORE: continue
		var r := rect(bouton)
		if r.size.x < 2.0 or r.size.y < 2.0 or not fenetre.intersects(r): continue
		var a := r.intersection(g.bulle)
		var b := r.intersection(g.disque)
		check(a.size.x * a.size.y < 1.0, "La bulle ne couvre pas « %s »" % bouton.name + suffixe)
		check(b.size.x * b.size.y < 1.0, "Gabi ne couvre pas « %s »" % bouton.name + suffixe)

func run() -> void:
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	await taille(Vector2i(1920, 1080))
	app.coach.profile.data.erase(PremiersPas.CLE)
	app._command("new_career", {"club": 0, "mode": "world-champ", "start": "premiers-clubs"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(str(app.model.meta.get("mode")) == "world", "Carrière Monde")
	await aller("Bureau")
	var g := guide()
	check(g != null and g.visible, "Le guide de Gabi est posé au Bureau en pré-saison")
	if g == null:
		fin(); return
	check(cle_courante() == "conseil" and g.index == 0, "Pas 1 MAINTENANT : le conseil (" + cle_courante() + ")")
	check(g.nom_cible == "Nav_Club" and g.spot_visible(), "Spot sur l'entrée Club du menu (" + str(g.nom_cible) + ")")
	for t: Vector2i in TAILLES:
		await taille(t); await aller("Bureau")
		await mise_en_page(" (Bureau %d×%d)" % [t.x, t.y])
	await taille(Vector2i(1920, 1080)); await aller("Bureau")
	# Cible cliquable à travers le spot : un vrai clic sur l'entrée Club ouvre le Club et coche le pas.
	g = guide()
	var club: Control = app.root_content.find_child("Nav_Club", true, false)
	check(club != null, "Entrée Club du menu")
	if club != null: await cliquer(rect(club).get_center())
	check(str(app.route) == "Club", "Clic à travers le spot : Club ouvert (" + str(app.route) + ")")
	await settle()
	check(g.reaction > 0.0, "Pas fait : Gabi réagit (FAIT)")
	check(g.nom_cible == "", "Pendant la réaction, plus de flèche ni de spot")
	await attendre_reaction()
	check(cle_courante() == "amicaux" and g.index == 1, "Le guide avance : pas 2 MAINTENANT, les amicaux (" + cle_courante() + ")")
	check(g.nom_cible == "Nav_Bureau" and g.spot_visible(), "Depuis le Club, Gabi montre le Bureau (" + str(g.nom_cible) + ")")
	await mise_en_page(" (Club 1920×1080)")
	# Clic ailleurs : le spot se lève, rien d'autre ne bouge.
	await cliquer(g.zone.position + Vector2(4, 4))
	check(g.spot_leve and not g.spot_visible(), "Clic ailleurs : spot levé")
	check(str(app.route) == "Club", "Clic ailleurs : on reste au Club")
	# Un pas détecté par le moteur (amicaux arrêtés) fait avancer le guide ; le spot revient pour le nouveau pas.
	check(app._command("reprise_decide", {"decision": "amicaux", "option": "staff"}), "Commande des amicaux envoyée")
	await wait_model(); await settle()
	check(g.reaction > 0.0, "Amicaux arrêtés : Gabi réagit (FAIT)")
	await attendre_reaction()
	check(cle_courante() == "stage" and g.index == 2, "Le guide avance : pas 3 MAINTENANT, le stage (" + cle_courante() + ")")
	await aller("Bureau")
	check(g.nom_cible == "GabiPremiersPasAction" and g.spot_visible(), "Au Bureau, spot sur le bouton du pas (" + str(g.nom_cible) + ")")
	# Échap : lève le spot sans ouvrir le menu ; l'Échap suivant ouvre le menu.
	await echap()
	check(g.spot_leve, "Échap : spot levé")
	check(not menu_ouvert(), "Échap lève le spot avant d'ouvrir le menu")
	await echap()
	check(menu_ouvert(), "Échap suivant : le menu de la carrière")
	app._clear_dialogs(); await settle()
	# Liste des pas, ouverte par « Gabi » au Bureau ; le guide se retire tant qu'elle est ouverte.
	await aller("Bureau")
	var ouvrir: Button = app.root_content.find_child("GabiPremiersPasOuvrir", true, false)
	check(ouvrir != null, "Bouton « Gabi » des premiers pas au Bureau")
	if ouvrir != null:
		ouvrir.pressed.emit(); await settle()
		var fenetre: Control = app.find_child("GabiPremiersPasFenetre", true, false)
		check(fenetre != null, "La liste des pas s'ouvre")
		var lignes := fenetre.find_children("GabiPremiersPasLigne_*", "", true, false) if fenetre != null else []
		check(lignes.size() == PremiersPas.objectifs(app.model, app.coach.profile.data).size(), "Une ligne par pas (%d)" % lignes.size())
		var mots := {}
		if fenetre != null:
			for etiquette: Node in fenetre.find_children("GabiPremiersPasEtat_*", "Label", true, false): mots[str((etiquette as Label).text).replace("✓ ", "")] = true
		check(mots.has("FAIT") and mots.has("MAINTENANT") and mots.has("ENSUITE"), "États FAIT / MAINTENANT / ENSUITE : " + str(mots.keys()))
		await create_timer(.4).timeout
		check(not g.visible, "Liste ouverte : le guide se retire")
		await echap()
		check(app.find_child("GabiPremiersPasFenetre", true, false) == null, "Échap ferme la liste")
		check(not menu_ouvert(), "… sans ouvrir le menu")
		await create_timer(.4).timeout
		check(g.visible, "Liste fermée : le guide revient")
	# Réglages : la pastille « Premiers pas » masque puis remet le guide.
	await aller("Réglages")
	var reglage: BaseButton = app.root_content.find_child("PreferencesPremiersPas", true, false)
	check(reglage != null and reglage.button_pressed, "Réglages : pastille « Premiers pas » allumée")
	if reglage != null:
		reglage.button_pressed = false; await settle()
		check(PremiersPas.etat(app.coach.profile.data).fin == "masque", "Pastille éteinte : guide masqué (profil)")
		await aller("Bureau")
		check(guide() == null or not guide().visible, "Guide masqué : Gabi ne montre plus rien")
		check(app.root_content.find_child("GabiPremiersPasCarte", true, false) == null, "Guide masqué : plus de bandeau")
		await aller("Réglages")
		reglage = app.root_content.find_child("PreferencesPremiersPas", true, false)
		check(reglage != null and not reglage.button_pressed, "Réglages : pastille éteinte")
		if reglage != null: reglage.button_pressed = true; await settle()
		check(PremiersPas.etat(app.coach.profile.data).fin == "", "Pastille rallumée : guide remis (profil)")
		await aller("Bureau")
		check(guide() != null and guide().visible and cle_courante() == "stage", "Guide remis au même pas (" + cle_courante() + ")")
	# « Masquer » du Bureau retire le guide.
	await aller("Bureau")
	var masquer: Button = app.root_content.find_child("GabiPremiersPasMasquer", true, false)
	check(masquer != null, "Bouton « Masquer » au Bureau")
	if masquer != null: masquer.pressed.emit(); await settle(); await aller("Bureau")
	check(guide() == null or not guide().visible, "Masqué depuis le Bureau : plus de guide")
	fin()

func fin() -> void:
	print("GABI_GUIDAGE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	quit(1 if failures.size() > 0 else 0)
