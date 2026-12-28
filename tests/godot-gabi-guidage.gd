extends SceneTree
## Guidage des premiers pas par Gabi (choix de Léo du 01/12), sur une vraie carrière Monde (moteur réel) :
## - Gabi montre la cible du pas MAINTENANT depuis sa bulle de BD (spot sur la cible, reste assombri) ;
## - la cible reste cliquable à travers le spot (vrai clic) ; un pas fait (écran ouvert ou décision du moteur) fait
##   réagir Gabi (FAIT) puis avancer le guide au pas suivant ;
## - un clic ailleurs ou Échap lève le spot, sans changer d'écran ni ouvrir le menu (Échap suivant : le menu) ;
## - hors du Bureau, la bulle et Gabi tiennent dans la fenêtre et ne couvrent aucun bouton, à 1280, 1920 et 2560 ;
## - au Bureau (choix du 08/12), Gabi en grand : bulle et Gabi entiers, jamais sur la cible ; « Allons-y » mène au pas ;
##   « Plus tard », Échap ou un clic ailleurs le rangent (Gabi en pied revient), un clic sur Gabi en pied le rappelle ;
## - « Gabi » au Bureau ouvre la liste des pas (FAIT / MAINTENANT / ENSUITE), Échap la ferme avant le menu ;
## - Réglages : la pastille « Premiers pas » masque puis remet le guide ; « Masquer » du Bureau le retire.
## - les 5 pas écran par écran, vrais clics : Club ; Bureau → « La reprise » (options des amicaux, puis du stage,
##   défilées jusqu'à elles à 1280) ; Tactique → Composition (« Proposition du staff ») ; Recrutement.
## - Bureau C2 (08/12/2026) : jamais de Gabi en pied ; pendant le guidage celui de gauche, sans déplacer le pied de page ;
##   terminé, masqué (Bureau, Réglages), carrière rechargée, ancien profil d'une carrière avancée : Gabi du bandeau.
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
	if str(app.route) == "Bureau":
		check(g.grand and g.scene.visible, "Gabi en grand au Bureau" + suffixe)
		check(g.cible.size.x > 0.0, "Cible montrée : " + str(g.nom_cible) + suffixe)
		for r: Rect2 in [g.scene.bulle, g.scene.figure]:
			check(r.size.x > 0.0 and fenetre.grow(1).encloses(r), "Scène entière dans la fenêtre %s" % r + suffixe)
			check(not r.intersects(g.cible), "La scène ne couvre pas la cible" + suffixe)
		for nom: String in ["GabiSceneAllons", "GabiScenePlusTard", "GabiSceneParole"]:
			var n: Control = g.find_child(nom, true, false)
			check(n != null and (g.scene.bulle as Rect2).grow(1).encloses(rect(n)), "« %s » tient dans la bulle" % nom + suffixe)
		var f: Rect2 = g.scene.figure
		var bout: Vector2 = g.scene.bout
		check(absf(bout.y - f.position.y - f.size.y * 111.0 / 302.0) < 2.0 and f.has_point(bout) and not (g.scene.bulle as Rect2).has_point(bout), "Pointe à hauteur de la bouche %s" % bout + suffixe)
		return
	check(g.bulle.size.x > 0.0 and fenetre.encloses(g.bulle), "Bulle entière dans la fenêtre" + suffixe)
	check(g.disque.size.x > 0.0 and fenetre.encloses(g.disque), "Gabi entier dans la fenêtre" + suffixe)
	check(g.cible.size.x > 0.0, "Cible montrée : " + str(g.nom_cible) + suffixe)
	check(g.bulle.size.y >= 24.0, "Bulle lisible (%.0f px de haut)" % g.bulle.size.y + suffixe)
	var queue: Vector2 = g.bout_de_queue(1.0)
	check(queue.x > g.disque.end.x and queue.y > g.disque.position.y + g.disque.size.y * .4 and queue.y < g.disque.position.y + g.disque.size.y * .65 and fenetre.has_point(queue), "Queue à hauteur de la bouche, à côté du visage" + suffixe)
	for noeud: Node in app.find_children("*", "BaseButton", true, false):
		var bouton := noeud as Control
		if not bouton.is_visible_in_tree() or bouton.mouse_filter == Control.MOUSE_FILTER_IGNORE: continue
		var r := rect(bouton)
		if r.size.x < 2.0 or r.size.y < 2.0 or not fenetre.intersects(r): continue
		var a := r.intersection(g.bulle)
		var b := r.intersection(g.disque)
		check(a.size.x * a.size.y < 1.0, "La bulle ne couvre pas « %s »" % bouton.name + suffixe)
		check(b.size.x * b.size.y < 1.0, "Gabi ne couvre pas « %s »" % bouton.name + suffixe)

## Amicaux arrêtés : la Préparation montre le premier amical et son adversaire, jamais une page vide.
func preparation_de_l_amical() -> void:
	var amical: Dictionary = preload("res://ui/amicaux.gd").prochain(app.model)
	check(not amical.is_empty(), "Un amical précède la première journée")
	await aller("Préparation")
	app.management_ui.preparation.sub = ""; app._render(); await create_timer(.8).timeout; await settle()
	check(app.root_content.find_child("PreparationCrestThem", true, false) != null, "Préparation : l'affiche de l'amical")
	check(app.root_content.find_child("PreparationTheirXI", true, false) != null, "Préparation : le XV de l'adversaire de l'amical")
	app.management_ui.preparation.sub = "reprise"; app._render(); await create_timer(.8).timeout; await settle()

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
	await plus_tard()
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
	# Flèche courte, collée à la cible : elle ne traverse plus l'écran (audit du 28/12).
	var trace: PackedVector2Array = g.fleche()
	check(trace[0].distance_to(trace[1]) <= 90.0 and trace[1].distance_to(g.cible.get_center()) <= g.cible.size.x / 2.0 + 30.0, "Flèche courte près de la cible")
	# Pendant un entretien, le pas est suspendu : le menu n'y répond pas.
	var entretien := Control.new()
	entretien.name = "ConversationEchange"
	app.add_child(entretien)
	g.actualiser()
	check(not g.visible, "Entretien à l'écran : Gabi ne montre aucun pas")
	app.remove_child(entretien)
	entretien.free()
	g.actualiser()
	check(g.visible and g.spot_visible(), "Entretien fini : le pas revient")
	# Clic ailleurs : le spot se lève, rien d'autre ne bouge.
	await cliquer(g.zone.position + Vector2(4, 4))
	check(g.spot_leve and not g.spot_visible(), "Clic ailleurs : spot levé")
	check(str(app.route) == "Club", "Clic ailleurs : on reste au Club")
	# Pas 2 écran par écran : Bureau (bouton du pas) → « La reprise » (options des amicaux, vrai clic) ; le pas fait
	# (décision du moteur) fait avancer le guide ; le spot revient pour le nouveau pas.
	await deux_gabi(true, " (pas 2)")
	await aller("Bureau")
	check(g.nom_cible == "GabiPremiersPasAction" and g.spot_visible(), "Pas 2 au Bureau : spot sur le bouton du pas (" + str(g.nom_cible) + ")")
	var action: Control = app.root_content.find_child("GabiPremiersPasAction", true, false)
	if action != null: await cliquer(rect(action).get_center())
	await create_timer(.8).timeout; await settle()
	check(reprise_ouverte(), "Clic sur le bouton du pas : « La reprise » s'ouvre (" + str(app.route) + ")")
	await cible_reprise("amicaux")
	# Préparation sans sous-page : Gabi montre le lien « La reprise », qui y mène.
	app.management_ui.preparation.sub = ""; app._render(); await create_timer(.8).timeout; await settle()
	check(str(app.route) == "Préparation" and not reprise_ouverte(), "Préparation sans sous-page")
	check(g.nom_cible == "PreparationReprise" and g.spot_visible(), "Préparation : spot sur « La reprise » (" + str(g.nom_cible) + ")")
	var lien: Control = app.root_content.find_child("PreparationReprise", true, false)
	if lien != null: await cliquer(rect(lien).get_center())
	await create_timer(.8).timeout; await settle()
	check(reprise_ouverte(), "Clic sur « La reprise » : la sous-page s'ouvre")
	await choisir("amicaux")
	check(g.reaction > 0.0, "Amicaux arrêtés : Gabi réagit (FAIT)")
	await attendre_reaction()
	check(cle_courante() == "stage" and g.index == 2, "Le guide avance : pas 3 MAINTENANT, le stage (" + cle_courante() + ")")
	check(reprise_ouverte(), "Pas 3 : on reste sur « La reprise »")
	# La reprise tient en onglets (08/12/2026) : Gabi montre l'onglet « Stage », un vrai clic l'ouvre.
	cible_entiere("RepriseOnglet_stage", " (pas 3)")
	var onglet: Control = app.root_content.find_child("RepriseOnglet_stage", true, false)
	if onglet != null: await cliquer(rect(onglet).get_center())
	await create_timer(.8).timeout; await settle()
	await cible_reprise("stage")
	# L'amical arrêté prend l'affiche du Bureau (#1665), sans bande des résultats : les places de référence sont reprises
	# sur cette affiche, puis comparées guidage affiché et masqué.
	_places.clear()
	await deux_gabi(true, " (pas 3)")
	await aller("Bureau")
	check(g.nom_cible == "GabiPremiersPasAction" and g.spot_visible(), "Au Bureau, spot sur le bouton du pas (" + str(g.nom_cible) + ")")
	# Échap : range Gabi sans ouvrir le menu ; l'Échap suivant ouvre le menu.
	await echap()
	check(g.remis() and not g.visible, "Échap : Gabi rangé")
	check(not menu_ouvert(), "Échap range Gabi avant d'ouvrir le menu")
	await echap()
	check(menu_ouvert(), "Échap suivant : le menu de la carrière")
	app._clear_dialogs(); await settle()
	g.reprendre(); await settle()
	await echap_avant_spot()
	# Liste des pas, ouverte par « Gabi » au Bureau ; le guide se retire tant qu'elle est ouverte.
	await aller("Bureau")
	var ouvrir: Button = app.root_content.find_child("GabiPremiersPasOuvrir", true, false)
	check(ouvrir != null, "Bouton « Gabi » des premiers pas au Bureau")
	# « Gabl » à 1280 : le hinting effaçait le point du i selon la position du texte.
	var police: Font = ouvrir.get_theme_font("font") if ouvrir != null else null
	# Les chiffres tabulaires (#1958) habillent la police d'une FontVariation : le hinting se lit sur la police de base.
	if police is FontVariation: police = (police as FontVariation).base_font
	check(police is FontFile and (police as FontFile).hinting == TextServer.HINTING_NONE, "« Gabi » : police sans hinting (point du i gardé)")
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
		await deux_gabi(false, " (masqué par les Réglages)")
		await aller("Réglages")
		reglage = app.root_content.find_child("PreferencesPremiersPas", true, false)
		check(reglage != null and not reglage.button_pressed, "Réglages : pastille éteinte")
		if reglage != null: reglage.button_pressed = true; await settle()
		check(PremiersPas.etat(app.coach.profile.data).fin == "", "Pastille rallumée : guide remis (profil)")
		await aller("Bureau")
		check(guide() != null and guide().visible and cle_courante() == "stage", "Guide remis au même pas (" + cle_courante() + ")")
		await deux_gabi(true, " (remis par les Réglages)")
	# « Masquer » du Bureau retire le guide : Gabi en pied revient ; les Réglages le remettent.
	await aller("Bureau")
	var masquer: Button = app.root_content.find_child("GabiPremiersPasMasquer", true, false)
	check(masquer != null, "Bouton « Masquer » au Bureau")
	if masquer != null: masquer.pressed.emit(); await settle(); await aller("Bureau")
	check(guide() == null or not guide().visible, "Masqué depuis le Bureau : plus de guide")
	await deux_gabi(false, " (masqué au Bureau)")
	PremiersPas.remettre(app.coach.profile)
	await deux_gabi(true, " (remis après Masquer)")
	# Carrière rechargée en plein guidage : même pas, toujours le seul Gabi de gauche.
	await recharger()
	g = guide()
	check(g != null and g.visible and cle_courante() == "stage", "Carrière rechargée : guide au même pas (" + cle_courante() + ")")
	await deux_gabi(true, " (carrière rechargée, en cours)")
	# Pas 3 : Bureau → « La reprise » → options du stage (vrai clic).
	await aller("Bureau")
	action = app.root_content.find_child("GabiPremiersPasAction", true, false)
	if action != null: await cliquer(rect(action).get_center())
	await create_timer(.8).timeout; await settle()
	check(reprise_ouverte(), "Pas 3 : le bouton du pas ouvre « La reprise »")
	await cible_reprise("stage")
	await choisir("stage")
	await attendre_reaction()
	await preparation_de_l_amical()
	await aller("Préparation")
	app.management_ui.preparation.sub = "reprise"; app._render(); await create_timer(.8).timeout; await settle()
	g = guide()
	check(cle_courante() == "composition", "Le guide avance : pas 4, le XV (" + cle_courante() + ")")
	# Pas 4 : depuis « La reprise », l'entrée Tactique du menu ; sur la Composition, « Proposition du staff ».
	check(g.nom_cible == "Nav_Tactique" and g.spot_visible(), "Pas 4 hors Composition : spot sur Tactique (" + str(g.nom_cible) + ")")
	var tactique: Control = app.root_content.find_child("Nav_Tactique", true, false)
	if tactique != null: await cliquer(rect(tactique).get_center())
	await create_timer(.8).timeout; await settle()
	check(str(app.route) == "Composition", "Clic sur Tactique : Composition ouverte (" + str(app.route) + ")")
	for t: Vector2i in TAILLES:
		await taille(t); await create_timer(.8).timeout; await settle()
		cible_entiere("LineupAutomatic", " (Composition %d×%d)" % [t.x, t.y])
	await taille(Vector2i(1920, 1080)); await create_timer(.8).timeout; await settle()
	var auto: Control = app.root_content.find_child("LineupAutomatic", true, false)
	if auto != null: await cliquer(rect(auto).get_center())
	await wait_model(); await settle()
	await attendre_reaction()
	check(cle_courante() == "recrutement", "Le guide avance : pas 5, le recrutement (" + cle_courante() + ")")
	check(g.nom_cible == "Nav_Recrutement" and g.spot_visible(), "Pas 5 : spot sur Recrutement (" + str(g.nom_cible) + ")")
	var recrutement: Control = app.root_content.find_child("Nav_Recrutement", true, false)
	if recrutement != null: await cliquer(rect(recrutement).get_center())
	await settle()
	check(str(app.route) == "Recrutement", "Clic sur Recrutement : écran ouvert (" + str(app.route) + ")")
	check(PremiersPas.etat(app.coach.profile.data).fin == "termine", "Les 5 pas faits : guide terminé (profil)")
	await deux_gabi(false, " (5 pas faits)")
	# Carrière rechargée après la fin : Gabi en pied seul.
	await recharger()
	await deux_gabi(false, " (carrière rechargée, terminé)")
	# Ancienne sauvegarde, profil sans l'état des premiers pas : carrière avancée (après la 1re journée) = guide terminé.
	app.coach.profile.data.erase(PremiersPas.CLE)
	app.model.meta.season = 2
	await deux_gabi(false, " (ancien profil, carrière avancée)")
	# Décision du directeur (02/12, réversible) : à la veille de la 1re journée le staff a mené la préparation, les
	# amicaux et le stage (non modifiables) comptent FAIT ; au départ « Reprise de ton club » ils restent à faire.
	app.model.meta.season = 1 # valeur forcée ci-dessus, gardée par le modèle partiel
	await depart("veille", 2, ["amicaux", "stage"])
	await aller("Club"); await attendre_reaction()
	await aller("Bureau")
	check(cle_courante() == "composition", "Veille : après le Club, premier pas faisable, le XV (" + cle_courante() + ")")
	await depart("club", 0, [])
	await aller("Club"); await attendre_reaction()
	await aller("Bureau")
	check(cle_courante() == "amicaux", "Reprise : après le Club, les amicaux (" + cle_courante() + ")")
	fin()

## Nouvelle carrière avec ce départ : 5 pas affichés, `faits` déjà faits, guide sur le conseil.
func depart(start: String, faits: int, deja: Array) -> void:
	var suffixe := " (départ « %s »)" % start
	app.coach.profile.data.erase(PremiersPas.CLE)
	app._command("new_career", {"club": 0, "mode": "world-champ", "start": start}); await wait_model()
	# Rendez-vous du club seulement : les décisions de la reprise restent au manager (non confiées à Gabi).
	await load("res://qa_runner.gd").settle_club_meetings(app, self, check)
	await aller("Bureau")
	var liste := PremiersPas.objectifs(app.model, app.coach.profile.data)
	check(liste.size() == 5, "5 pas affichés (%d)" % liste.size() + suffixe)
	for objectif: Dictionary in liste:
		if objectif.cle in ["amicaux", "stage"]: check(bool(objectif.fait) == (objectif.cle in deja), "« %s » fait=%s" % [objectif.cle, objectif.fait] + suffixe)
	check(PremiersPas.faits(liste) == faits, "%d sur 5 attendu (%d)" % [faits, PremiersPas.faits(liste)] + suffixe)
	var libelle: Node = app.root_content.find_child("GabiPremiersPas_libelle", true, false)
	var texte := str(libelle.get("text")) if libelle != null else ""
	check(texte == "PREMIERS PAS · %d SUR 5" % faits, "Bandeau « %d SUR 5 » (%s)" % [faits, texte] + suffixe)
	check(cle_courante() == "conseil", "Guide sur le conseil (" + cle_courante() + ")" + suffixe)

## « Plus tard » (vrai clic) range Gabi, Gabi en pied revient ; un clic sur lui le rappelle ; « Allons-y » mène au Club.
func plus_tard() -> void:
	var g := guide()
	# Clic sur le grand Gabi : rien dessous ne s'ouvre.
	var fenetres := app.get_child_count()
	await cliquer((g.scene.figure as Rect2).get_center())
	check(str(app.route) == "Bureau" and app.get_child_count() == fenetres and g.grand and (g.scene._gabi as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "Le clic sur Gabi ne traverse pas")
	await cliquer(rect(g.find_child("GabiScenePlusTard", true, false)).get_center())
	check(g.remis() and not g.visible, "Plus tard : Gabi rangé")
	check(str(app.route) == "Bureau", "Plus tard : on reste au Bureau")
	# Bureau C2 : plus de Gabi en pied, Gabi reste rangé (le bandeau du haut garde son suivi).
	check(not is_instance_valid(app.coach._bureau_figure), "Plus tard : aucun Gabi en pied au Bureau C2")
	await aller("Effectif")
	check(not guide().visible, "Plus tard : rien sur les autres écrans")
	await aller("Bureau")
	g.reprendre(); await settle()
	check(not g.remis() and g.grand, "Gabi rappelé : il revient en grand")
	await cliquer(rect(g.find_child("GabiSceneAllons", true, false)).get_center())
	await create_timer(.8).timeout; await settle()
	check(str(app.route) == "Club", "Allons-y : le Club s'ouvre (" + str(app.route) + ")")
	# Le pas est fait : on le rouvre pour la suite du parcours (clic sur la cible à travers le voile).
	await attendre_reaction()
	app.coach.profile.data.erase(PremiersPas.CLE)
	await aller("Effectif"); await attendre_reaction()
	await aller("Bureau")

## « La reprise » de la Préparation est ouverte.
## Ordre d'Échap pendant le guidage : la sous-page ouverte se referme, puis le champ focalisé rend le focus ; ensuite
## seulement le spot se lève ; enfin le menu.
func echap_avant_spot() -> void:
	await aller("Classements")
	var g := guide()
	check(g != null and g.spot_visible(), "Classements : spot allumé (" + (str(g.nom_cible) if g != null else "") + ")")
	if g == null: return
	# Les amicaux, en tête du calendrier (#1665), n'ont pas de fiche : la première rencontre qui s'ouvre.
	var rencontres: Array = app.root_content.find_children("CalendarFixture_*", "Button", true, false).filter(func(b: Node): return (b as Button).mouse_filter != Control.MOUSE_FILTER_IGNORE)
	check(not rencontres.is_empty(), "Classements : une rencontre à ouvrir")
	if rencontres.is_empty(): return
	(rencontres[0] as Button).pressed.emit(); await settle()
	check(app.management_ui.get("competition_page", {}).get("kind", "") == "fixture", "Rencontre ouverte en sous-page")
	await create_timer(.4).timeout; await settle()
	await echap()
	check(str(app.route) == "Classements" and not app.management_ui.has("competition_page"), "Échap sur la rencontre (guidage actif) : le classement revient")
	check(not g.spot_leve, "Échap sur la rencontre : le spot reste")
	check(not menu_ouvert(), "Échap sur la rencontre : pas de menu")
	await create_timer(.4).timeout; await settle()
	var champ := app.find_child("ImmersiveSearch", true, false) as LineEdit
	check(champ != null, "Champ de recherche de la barre haute")
	if champ == null: return
	champ.grab_focus(); await settle()
	check(app.get_viewport().gui_get_focus_owner() == champ and g.spot_visible(), "Champ focalisé, spot allumé")
	await echap()
	check(app.get_viewport().gui_get_focus_owner() != champ, "Échap dans le champ (guidage actif) : focus rendu")
	check(not g.spot_leve, "Échap dans le champ : le spot reste")
	check(not menu_ouvert(), "Échap dans le champ : pas de menu")
	await echap()
	check(g.spot_leve and not menu_ouvert(), "Échap suivant : spot levé, sans menu")
	await echap()
	check(menu_ouvert(), "Échap encore : le menu de la carrière")
	app._clear_dialogs(); await settle()

func reprise_ouverte() -> bool:
	return str(app.route) == "Préparation" and app.root_content.find_child("RepriseDialog", true, false) != null

## La cible montrée est ce nœud, entier dans la fenêtre (défilée jusqu'à lui au besoin), spot allumé.
func cible_entiere(nom: String, suffixe: String) -> void:
	var g := guide()
	var noeud: Control = app.root_content.find_child(nom, true, false)
	check(g != null and g.nom_cible == nom and g.spot_visible(), "Cible « %s » (%s)" % [nom, str(g.nom_cible) if g != null else "aucun guide"] + suffixe)
	if g == null or noeud == null: return
	var r := rect(noeud)
	check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(r), "« %s » entier à l'écran %s" % [nom, r] + suffixe)
	check(g.cible.is_equal_approx(r), "Le spot entoure « %s »" % nom + suffixe)

## « La reprise » aux 3 tailles : la cible est la rangée d'options de la décision du pas (amicaux, stage), jamais le menu.
func cible_reprise(cle: String) -> void:
	for t: Vector2i in TAILLES:
		await taille(t); await create_timer(.8).timeout; await settle()
		check(reprise_ouverte(), "« La reprise » ouverte (%d×%d)" % [t.x, t.y])
		cible_entiere("RepriseDecisionOptions_" + cle, " (La reprise, %s, %d×%d)" % [cle, t.x, t.y])
		await mise_en_page(" (La reprise, %s, %d×%d)" % [cle, t.x, t.y])
	await taille(Vector2i(1920, 1080)); await create_timer(.8).timeout; await settle()

## Vrai clic sur la première option ouverte de la décision ; attend la réponse du moteur.
func choisir(cle: String) -> void:
	var rangee: Control = app.root_content.find_child("RepriseDecisionOptions_" + cle, true, false)
	var option: Button = null
	if rangee != null:
		for b: Node in rangee.get_children():
			if b is Button and not (b as Button).disabled: option = b; break
	check(option != null, "Une option ouverte pour « %s »" % cle)
	if option == null: return
	printerr("TRACE ", cle, " rect=", rect(option), " fen=", root.size, " waiting=", app.waiting, " cmd=", app.last_command, " route=", app.route, " sub=", app.management_ui.get("preparation", {}).get("sub"), " texte=", option.text, " guide=", guide().cible if guide() != null else null)
	option.pressed.connect(func(): printerr("TRACE pressed ", cle))
	await cliquer(rect(option).get_center())
	await wait_model(); await settle()
	printerr("TRACE apres waiting=", app.waiting, " cmd=", app.last_command, " ok=", app.bridge.last_response_ok, " survol=", root.gui_get_hovered_control().get_path() if root.gui_get_hovered_control() != null else "")

## Bureau C2 (08/12/2026) : plus de Gabi en pied ; pendant le guidage celui de gauche, sinon Gabi du bandeau. Le bloc
## « Le club », calé en pied de page, ne bouge pas quand le guide et son bandeau vont et viennent.
var _places := {}
func deux_gabi(guidage: bool, suffixe: String) -> void:
	await aller("Bureau"); await create_timer(.4).timeout; await settle()
	var g := guide()
	var figure: Control = app.coach._bureau_figure
	check(not is_instance_valid(figure) or not figure.is_visible_in_tree(), "Aucun Gabi en pied" + suffixe)
	if guidage:
		check(g != null and g.visible and g.grand, "Gabi du guide affiché en grand" + suffixe)
	else:
		check(g == null or not g.visible, "Gabi du guide absent" + suffixe)
		var bandeau: Control = app.root_content.find_child("GabiBandeau", true, false)
		check(bandeau != null and bandeau.is_visible_in_tree(), "Gabi du bandeau affiché" + suffixe)
	for nom: String in ["OfficeClub"]:
		var noeud: Control = app.root_content.find_child(nom, true, false)
		check(noeud != null, "Bloc « %s » au Bureau" % nom + suffixe)
		if noeud == null: continue
		var r := rect(noeud)
		if _places.has(nom): check((_places[nom] as Rect2).is_equal_approx(r), "« %s » ne bouge pas (%s / %s)" % [nom, _places[nom], r] + suffixe)
		else: _places[nom] = r

## Ferme le jeu (moteur arrêté) puis le relance : la carrière reprend sur le même profil.
func recharger() -> void:
	app._command("save"); await wait_model()
	app.bridge.stop()
	var until := Time.get_ticks_msec() + 6000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < until: await process_frame
	app.queue_free(); await process_frame
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	await settle(10)

func fin() -> void:
	print("GABI_GUIDAGE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	quit(1 if failures.size() > 0 else 0)
