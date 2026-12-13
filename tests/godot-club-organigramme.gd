extends SceneTree
## Club › Organigramme (maquette C « les cercles rangés », choix de Léo du 08/12/2026), Godot réel + worker réel, carrière
## Monde, vrais clics de souris et vraie navigation :
## - cinq cercles autour de « Toi », tout le staff, aucun visage ni mot qui en recouvre un autre, rien de coupé, à
##   1280, 1920 et 2560 ;
## - un clic sur un visage : sa fiche à droite (petite fenêtre à 1280), Discuter, Prolonger, Fiche complète, Libérer ;
## - Échap et Précédent reviennent à l'organigramme depuis la fiche et le contrat, sans ouvrir le menu de la carrière ;
## - poste libéré : siège « Recruter » et candidats du service ; postes en plus et responsabilités réglés d'un clic ;
## - staff nombreux et services vides.
## Imprime une ligne CLUB_ORGANIGRAMME {checks, failures}. Captures : CD_ORGANIGRAMME_CAPTURES=<dossier>.
const Flow = preload("helpers/contextual_flow.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const StaffServices = preload("res://ui/immersive08/staff_services.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_ORGANIGRAMME_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	await process_frame
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	return app.bridge.last_response_ok

func node(nom: String) -> Control:
	if not is_instance_valid(app.root_content): return null
	return app.root_content.find_child(nom, true, false) as Control

func fenetre() -> Node:
	var f := app.find_child("OrgaFenetre", true, false)
	return f if f != null and is_instance_valid(f) and not f.is_queued_for_deletion() else null

func shot(nom: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join(nom + ".png")) == OK, "Capture " + nom)

func taille(l: int, h: int) -> void:
	root.size = Vector2i(l, h)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(12)

func ouvrir_organigramme() -> void:
	app.management_ui.erase("orga")
	app.management_ui[app.Immersive.ClubCanvas.KEY] = "organigramme"
	app._navigate("Club")
	await settle(12)

## Vrai clic de souris au centre du contrôle.
func clic(cible: Control, qui: String) -> void:
	check(cible != null and cible.is_visible_in_tree(), "Cible visible : " + qui)
	if cible == null: return
	var point := cible.get_global_transform_with_canvas() * (cible.size * .5)
	check(root.get_visible_rect().has_point(point), "Cible dans la fenêtre : " + qui)
	var bouge := InputEventMouseMotion.new()
	bouge.position = point
	bouge.global_position = point
	root.push_input(bouge, true)
	await process_frame
	for bas: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if bas else 0
		ev.position = point
		ev.global_position = point
		ev.pressed = bas
		root.push_input(ev, true)
		await process_frame
	await wait_engine()

func echap() -> void:
	for bas: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = bas
		root.push_input(ev)
		await process_frame
	await settle(10)

func menu_carriere() -> bool:
	return app.find_children("*PauseMenu", "", true, false).any(func(w: Node): return w is Window and (w as Window).visible)

func sur_organigramme() -> bool:
	return app.route == "Club" and node("OrgaCarte") != null

func noeuds() -> Array:
	var carte := node("OrgaCarte")
	return carte.get("noeuds") if carte != null else []

func noeud_de(id: String) -> Control:
	for n: Control in noeuds():
		if str(n.get("membre")) == id: return n
	return null

func nom_fiche(p: Dictionary) -> bool:
	var l := node("OrgaFicheNom") as Label
	var ok := l != null and l.text == preload("res://ui/immersive08/tactics_kit.gd").casse(str(p.name)).to_upper()
	if not ok: printerr("Fiche affichée : ", l.text if l != null else "aucune", " ; attendue : ", p.name)
	return ok

func du_role(cle: String) -> Dictionary:
	var gens: Array = StaffServices.repartition(app).get(cle, [])
	return gens[0] if not gens.is_empty() else {}

## Aucun texte coupé : chaque ligne tient dans son étiquette (ou passe à la ligne), au moins à 12 px.
func textes_entiers(racine: Node, qui: String) -> void:
	var coupes: PackedStringArray = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var px := l.get_theme_font_size("font_size")
		if px < 12: coupes.append("%s (%d px)" % [l.text, px])
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > l.size.x + 1.5: coupes.append(l.text)
	check(coupes.is_empty(), "%s : textes entiers (%s)" % [qui, ", ".join(coupes)])

## Visages, mots, titres des cercles et boutons de la carte : rien ne se recouvre, rien ne sort de la carte.
func carte_propre(qui: String) -> void:
	var fond := node("OrgaFond")
	var boites: Array = []
	for n: Control in noeuds(): boites.append([str(n.name), n.get_global_rect()])
	for t: Node in fond.find_children("OrgaCercle_*", "Button", true, false): boites.append([str(t.name), (t as Control).get_global_rect()])
	for nom: String in ["OrgaVueListe", "OrgaVueCercles", "OrgaTravail", "OrgaMentorat"]:
		var b := fond.find_child(nom, true, false) as Control
		if b != null: boites.append([nom, b.get_global_rect()])
	var soucis: PackedStringArray = []
	for i in boites.size():
		var a: Rect2 = boites[i][1]
		if not fond.get_global_rect().grow(2).encloses(a): soucis.append("%s sort de la carte" % boites[i][0])
		for j in range(i + 1, boites.size()):
			if a.grow(-1.5).intersects((boites[j][1] as Rect2).grow(-1.5)): soucis.append("%s sur %s" % [boites[i][0], boites[j][0]])
	check(soucis.is_empty(), "%s : carte sans recouvrement (%s)" % [qui, ", ".join(soucis)])

## Les panneaux de droite (ou de la petite fenêtre) contiennent tout leur contenu, et la page tient à l'écran.
func panneaux_propres(racine: Node, noms: Array, qui: String) -> void:
	for nom: String in noms:
		var p := racine.find_child(nom, true, false) as Control
		check(p != null, "%s : panneau %s" % [qui, nom])
		if p == null: continue
		var contenu := p.get_node("Contenu") as Control
		var minimum := contenu.get_combined_minimum_size()
		check(contenu.position.y + maxf(contenu.size.y, minimum.y) <= p.size.y + 1.5 and contenu.position.x + maxf(contenu.size.x, minimum.x) <= p.size.x + 1.5,
			"%s : %s contient tout (%s dans %s)" % [qui, nom, minimum, p.size])
		check(root.get_visible_rect().grow(1).encloses(p.get_global_rect()), "%s : %s à l'écran (%s)" % [qui, nom, p.get_global_rect()])
		textes_entiers(p, "%s %s" % [qui, nom])

func page_propre(qui: String) -> void:
	carte_propre(qui)
	textes_entiers(node("OrgaCarte"), qui + " carte")
	var entete := node("OrgaEntete")
	textes_entiers(entete, qui + " en-tête")
	var onglet := node("ClubTab_history")
	for e: Control in entete.get_children():
		check(not e.get_global_rect().grow(-1).intersects(onglet.get_global_rect()), "%s : en-tête hors des onglets (%s)" % [qui, e.name])
		check(root.get_visible_rect().grow(1).encloses(e.get_global_rect()), "%s : en-tête à l'écran (%s)" % [qui, e.name])
	for s: Node in app.root_content.find_children("*", "ScrollContainer", true, false):
		var defile := s as ScrollContainer
		if defile.is_visible_in_tree() and defile.get_v_scroll_bar().visible and defile.get_v_scroll_bar().max_value > defile.size.y + 2 and defile.is_ancestor_of(node("OrgaCarte")):
			check(false, qui + " : la page défile")

func run() -> void:
	await taille(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	await ouvrir_organigramme()
	await au_repos()
	await selection()
	await fiche_et_retours()
	await discuter()
	await reglages()
	await liberer_et_recruter()
	await vues()
	await petit_ecran()
	await grand_ecran()
	await charges()
	print("CLUB_ORGANIGRAMME ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func au_repos() -> void:
	check(node("ClubTab_organigramme") != null and node("ClubTab_organigramme").button_pressed, "Onglet Organigramme choisi")
	for sid: String in ["direction", "coaching", "fitness", "medical", "club"]: check(node("OrgaCercle_" + sid) is Button, "Cercle : " + sid)
	var staff := StaffServices.membres(app).size()
	var visages := noeuds().filter(func(n: Control) -> bool: return not str(n.get("membre")).is_empty()).size()
	var voir := noeuds().filter(func(n: Control) -> bool: return str(n.name).begins_with("OrgaPlus_")).size()
	check(voir == 0 and visages == staff + 2, "Tout le staff, le président et le directeur sportif (%d visages, %d au Staff)" % [visages, staff])
	check(noeuds().filter(func(n: Control) -> bool: return str(n.accessibility_name).begins_with("Directeur sportif ·")).size() == 1, "Un seul directeur sportif")
	check(node("OrgaManager") != null and node("OrgaPresident") != null and node("OrgaMedecin") != null, "Toi, le président, le médecin")
	check(fenetre() == null, "Au repos : aucune petite fenêtre")
	check((node("OrgaCandidats") as Button).text == "Candidats · %d" % app.model.clubLife.staffCareer.candidates.size(), "Candidats en tête")
	page_propre("1920")
	panneaux_propres(app.root_content, ["OrgaFiche", "OrgaPanneauService", "OrgaServices"], "1920")
	var avant := node("OrgaCarte")
	var fin := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < fin: await process_frame
	check(is_instance_valid(avant) and node("OrgaCarte") == avant, "Carte stable après l'ouverture")
	shot("organigramme-1920")

func selection() -> void:
	var adjoint := du_role("assistant")
	check(not adjoint.is_empty(), "Adjoint présent")
	await clic(noeud_de(str(adjoint.id)), "visage de l'adjoint")
	check(nom_fiche(adjoint), "Fiche de l'adjoint à droite")
	var niveau := str(int(adjoint.level))
	var bavards: PackedStringArray = []
	for l: Node in node("OrgaColonne").find_children("*", "Label", true, false):
		var t := (l as Label).text
		if "%" in t or niveau in t.split(" "): bavards.append(t)
	check(bavards.is_empty(), "Aucun chiffre du moteur (%s)" % ", ".join(bavards))
	check(node("OrgaFicheLettre") != null, "Niveau en lettre")
	var medecin := du_role("doctor")
	await clic(noeud_de(str(medecin.id)), "visage du médecin")
	check(nom_fiche(medecin), "Fiche du médecin")
	panneaux_propres(app.root_content, ["OrgaFiche", "OrgaPanneauService"], "médecin")
	# Tous les cercles et tous les visages : la fiche et le service suivent, rien ne déborde.
	for n: Control in noeuds():
		var id := str(n.get("membre"))
		if id.is_empty(): continue
		(n as Button).pressed.emit()
		await settle(2)
		panneaux_propres(app.root_content, ["OrgaFiche", "OrgaPanneauService", "OrgaServices"], "fiche " + n.accessibility_name)
	await clic(node("OrgaPresident"), "président")
	check(node("OrgaDirectionOuvrir") != null and node("OrgaFicheComplete") == null, "Président : direction, pas de fiche du staff")
	await clic(node("OrgaCercle_fitness"), "cercle Préparation")
	check((node("OrgaFicheRole") as Label).text.contains("Préparation"), "Clic sur le cercle : son responsable")
	var service := node("OrgaService_medical")
	service.mouse_entered.emit()
	await settle(2)
	var vifs := noeuds().filter(func(n: Control) -> bool: return n.modulate.a > .99)
	check(not vifs.is_empty() and vifs.all(func(n: Control) -> bool: return str(n.get("service")) == "medical"), "Survol d'un service : ses visages ressortent")
	service.mouse_exited.emit()
	await settle(2)
	check(noeuds().all(func(n: Control) -> bool: return n.modulate.a > .99), "Fin du survol")

func fiche_et_retours() -> void:
	var adjoint := du_role("assistant")
	var id := str(adjoint.id)
	await clic(noeud_de(id), "visage de l'adjoint")
	await clic(node("OrgaFicheComplete"), "Fiche complète")
	check(app.route == "Staff" and str(app.management_ui.get("staff", {}).get("navigation_id", "")) == id, "Fiche complète du membre (%s)" % app.route)
	check(not app.management_ui.has("club_page") and node("StaffProfileName") != null or node("StaffFiche") != null, "La fiche s'affiche vraiment")
	await echap()
	check(sur_organigramme() and not menu_carriere(), "Échap sur la fiche : organigramme, sans menu (%s)" % app.route)
	check(nom_fiche(adjoint), "Le visage choisi est gardé")
	await clic(node("OrgaFicheComplete"), "Fiche complète (bis)")
	await clic(app.navigation_controller._back, "Précédent")
	check(sur_organigramme(), "Précédent : organigramme (%s)" % app.route)
	await clic(node("OrgaProlonger"), "Prolonger")
	check(app.route == "Staff" and app.management_ui.get("club_page", {}).get("kind") == "contrat" and (node("StaffContractConfirm") != null or node("StaffNego") != null), "Prolonger : le contrat du membre")
	await echap()
	check(sur_organigramme() and not menu_carriere(), "Échap sur le contrat : organigramme, sans menu (%s)" % app.route)
	# Depuis une sous-page du Staff, la fiche remplace la sous-page.
	load("res://ui/immersive08/club_pages.gd").ouvrir(app, "engagements")
	await settle(8)
	app.navigation_controller.open_entity({"kind": "staff", "id": id})
	await settle(8)
	check(not app.management_ui.has("club_page"), "La fiche ne s'ouvre pas sous une sous-page")
	await ouvrir_organigramme()

func discuter() -> void:
	var adjoint := du_role("assistant")
	await clic(noeud_de(str(adjoint.id)), "visage de l'adjoint")
	check(node("OrgaDiscuter") != null, "Discuter proposé pour l'adjoint")
	if node("OrgaDiscuter") == null: return
	await clic(node("OrgaDiscuter"), "Discuter")
	check(not app.model.clubLife.conversationsStaff.get("courante", {}).is_empty(), "L'entretien est ouvert par le moteur")
	check(app.find_child("ConversationEcran", false, false) != null, "Panneau de conversation à l'écran")
	# Scène obligatoire : on répond jusqu'au bout, Échap la ferme une fois finie, sans menu de la carrière.
	for essai in 10:
		var ecran := app.find_child("ConversationEcran", false, false)
		if ecran == null or ecran.find_child("ConversationFermer", true, false) != null: break
		var pilules := ecran.find_child("ConversationPilules", true, false)
		var choix: Array = pilules.find_children("*", "BaseButton", true, false) if pilules != null else []
		if not choix.is_empty(): (choix[0] as BaseButton).pressed.emit()
		await wait_engine()
		await settle(20)
	await echap()
	check(app.find_child("ConversationEcran", false, false) == null, "Entretien fini, Échap le ferme")
	check(sur_organigramme() and not menu_carriere(), "Retour à l'organigramme sans menu de la carrière")
	var intendant := du_role("equipment")
	await clic(noeud_de(str(intendant.id)), "visage de l'intendant")
	check(node("OrgaDiscuter") == null, "Pas de Discuter pour qui ne reçoit pas")

func reglages() -> void:
	await clic(node("OrgaCercle_coaching"), "cercle Entraîneurs")
	var avant := noeuds().filter(func(n: Control) -> bool: return str(n.name).begins_with("OrgaVide_coaching")).size()
	await clic(node("OrgaCiblePlus"), "poste en plus")
	check(int(StaffServices.projection(app).services[0].cible) == 1, "Un clic ajoute un poste en plus")
	check(sur_organigramme() and (node("OrgaCibleCompte") as Label).text.ends_with("/1"), "Le compte suit")
	var sieges := noeuds().filter(func(n: Control) -> bool: return str(n.name).begins_with("OrgaVide_coaching") or str(n.name) == "OrgaPlus_coaching").size()
	check(sieges > avant, "Siège vide pour le poste visé")
	check(node("OrgaRecruter") != null and node("OrgaPosteLibreNom") != null, "Poste libre et Recruter")
	panneaux_propres(app.root_content, ["OrgaPanneauService"], "poste libre")
	await clic(node("OrgaCibleMoins"), "retirer le poste")
	check(int(StaffServices.projection(app).services[0].cible) == 0, "Un clic le retire")
	var segment := node("StaffDelegation_lineup_on")
	if segment == null: segment = node("StaffDelegation_lineup_staff")
	check(segment != null, "Composition confiée : choix du service Entraîneurs")
	if segment != null:
		var nom := str(segment.name)
		await clic(segment, "confier la composition")
		check(sur_organigramme() and (node(nom) as Button).button_pressed, "La responsabilité est réglée d'un clic")
	await clic(node("OrgaCercle_fitness"), "cercle Préparation")
	await clic(node("StaffDelegation_training_on"), "confier la charge")
	check(app.model.decisions.delegation.training == true, "Charge confiée au préparateur")

func liberer_et_recruter() -> void:
	var medecin := du_role("doctor")
	var id := str(medecin.id)
	var effectif := StaffServices.membres(app).size()
	await clic(noeud_de(id), "visage du médecin à libérer")
	check(node("OrgaLiberer") != null, "Libérer proposé")
	if node("OrgaLiberer") == null: return
	await clic(node("OrgaLiberer"), "Libérer")
	var confirmation := node("ClubConfirmation")
	check(confirmation != null and sur_organigramme(), "Libérer : confirmation en place, rien de fait")
	check(StaffServices.membres(app).any(func(p: Dictionary): return str(p.id) == id), "Toujours au club avant confirmation")
	var ok: Button = null
	if confirmation != null:
		for b: Node in confirmation.find_children("*", "Button", true, false):
			if (b as Button).text.to_lower().begins_with("confirmer"): ok = b
	check(ok != null, "Bouton de confirmation")
	if ok == null: return
	await clic(ok, "confirmer")
	check(not StaffServices.membres(app).any(func(p: Dictionary): return str(p.id) == id), "Membre libéré")
	await settle(8)
	# Un poste obligatoire n'est jamais laissé vide : le club le pourvoit aussitôt (règle du moteur).
	check(StaffServices.membres(app).size() == effectif and str(du_role("doctor").get("id", "")) != id, "Le poste de médecin est repris")
	# Le siège vide vient d'un poste en plus visé : un clic, puis « Recruter » sur le siège.
	await clic(node("OrgaCercle_coaching"), "cercle Entraîneurs")
	await clic(node("OrgaCiblePlus"), "viser un poste en plus")
	var vides := noeuds().filter(func(n: Control) -> bool: return str(n.name).begins_with("OrgaVide_"))
	check(not vides.is_empty(), "Siège « Recruter » pour le poste visé")
	page_propre("poste libre")
	shot("organigramme-poste-libre-1920")
	if vides.is_empty(): return
	var sid := str(vides[0].get("service"))
	await clic(vides[0], "siège vide")
	check(app.route == "Staff" and int(app.management_ui.staff.tab) == 1 and str(app.management_ui.staff.service) == sid, "Siège vide : les candidats du service (%s)" % app.route)
	check(node("StaffFiltreService") != null, "Filtre du service affiché")
	await settle(20)
	var permis: Array = []
	for s: Dictionary in StaffServices.projection(app).services:
		if str(s.id) == sid: permis = s.candidats
	var lignes: Array = app.root_content.find_children("StaffRow_*", "Button", true, false)
	check(not permis.is_empty() and not lignes.is_empty() and lignes.all(func(l: Node): return str(l.get_meta("staff_id")) in permis), "Seuls les candidats de ce service (%d lignes, %d possibles)" % [lignes.size(), permis.size()])
	check(permis.size() < app.model.clubLife.staffCareer.candidates.size(), "Le filtre retire les autres métiers")
	await clic(app.navigation_controller._back, "Précédent")
	check(sur_organigramme(), "Précédent depuis les candidats : organigramme")

func vues() -> void:
	await clic(node("OrgaCandidats"), "Candidats")
	check(app.route == "Staff" and int(app.management_ui.staff.tab) == 1 and node("StaffFiltreService") == null, "Candidats : tous les candidats")
	await ouvrir_organigramme()
	await clic(node("OrgaVueListe"), "Vue en liste")
	check(app.route == "Staff" and int(app.management_ui.staff.tab) == 0 and node("StaffSearch") != null, "Vue en liste : le tableau de l'onglet Staff")
	await ouvrir_organigramme()
	await clic(node("OrgaTravail"), "Travail du club")
	check(app.route == "Travail du club", "Lien Travail du club")
	await ouvrir_organigramme()
	if node("OrgaMentorat") != null:
		await clic(node("OrgaMentorat"), "Mentorat")
		check(app.route == "Staff" and app.management_ui.get("club_page", {}).get("kind") == "mentorat", "Lien Mentorat")
	await ouvrir_organigramme()
	await clic(node("OrgaManager"), "Toi")
	check(app.route == "Carrière", "Toi : Carrière (%s)" % app.route)

func petit_ecran() -> void:
	await taille(1280, 720)
	await ouvrir_organigramme()
	check(node("OrgaColonne") == null and fenetre() == null, "1280 : cercles seuls, aucune fenêtre au repos")
	page_propre("1280")
	check(noeuds().all(func(n: Control) -> bool: return not str(n.name).begins_with("OrgaPlus_")), "1280 : tous les visages, sans « +N »")
	shot("organigramme-1280")
	var adjoint := du_role("assistant")
	await clic(noeud_de(str(adjoint.id)), "1280 : visage de l'adjoint")
	var f := fenetre()
	check(f != null, "1280 : la fiche en petite fenêtre")
	if f == null: return
	panneaux_propres(f, ["OrgaFiche", "OrgaPanneauService"], "1280 fenêtre")
	shot("organigramme-1280-fiche")
	await echap()
	check(fenetre() == null and not menu_carriere() and sur_organigramme(), "Échap ferme la fenêtre, sans menu")
	await clic(noeud_de(str(adjoint.id)), "1280 : visage (bis)")
	await clic(app.find_child("OrgaCiblePlus", true, false), "1280 : poste en plus")
	check(fenetre() != null, "1280 : la fenêtre reste après un réglage")
	if fenetre() != null: await clic(fenetre().find_child("OrgaCibleMoins", true, false), "1280 : retirer")
	if fenetre() != null: await clic(fenetre().find_child("OrgaFicheComplete", true, false), "1280 : Fiche complète")
	check(app.route == "Staff" and fenetre() == null, "1280 : Fiche complète depuis la fenêtre")
	await echap()
	check(sur_organigramme() and not menu_carriere() and fenetre() == null, "1280 : Échap revient à l'organigramme")
	await clic(node("OrgaCercle_medical"), "1280 : cercle Médical")
	check(fenetre() != null and fenetre().find_child("OrgaPanneauService", true, false) != null and fenetre().find_child("OrgaFiche", true, false) == null, "1280 : réglages du service")
	if fenetre() != null: panneaux_propres(fenetre(), ["OrgaPanneauService"], "1280 service")
	await echap()

func grand_ecran() -> void:
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(t.x, t.y)
		await ouvrir_organigramme()
		page_propre(str(t.x))
		panneaux_propres(app.root_content, ["OrgaFiche", "OrgaPanneauService", "OrgaServices"], str(t.x))
		if t.x > 2000: shot("organigramme-2560")

## Staff au maximum (et au-delà) dans un service, un service vide : modèle d'affichage retouché, aucune commande.
func charges() -> void:
	var origine: Dictionary = app.model.duplicate(true)
	var equipe: Array = []
	for team: Dictionary in app.model.staff.teams:
		if int(team.id) == int(app.model.club.id): equipe = team.members
	var projection: Dictionary = app.model.clubLife.staffServices
	var modele: Dictionary = equipe[0]
	for s: Dictionary in projection.services:
		if str(s.id) == "medical":
			var retires: Array = s.enPlus + s.surnombre
			for f: Dictionary in s.fonctions:
				retires.append_array(f.ids)
				f.ids = []
			s.enPlus = []; s.surnombre = []
			for i in range(equipe.size() - 1, -1, -1):
				if equipe[i].id in retires: equipe.remove_at(i)
		else:
			s.cible = 3
			for i in 9:
				var p: Dictionary = modele.duplicate(true)
				p.id = "essai-%s-%d" % [s.id, i]
				p.name = "Alexandre Delacroix-Montaigne" if i == 0 else "Bastien Vandenberghe"
				equipe.append(p)
				s.surnombre.append(p.id)
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(t.x, t.y)
		await ouvrir_organigramme()
		page_propre("staff chargé %d" % t.x)
		check(noeuds().any(func(n: Control) -> bool: return str(n.name).begins_with("OrgaPlus_")), "%d : « +N » quand le cercle est plein" % t.x)
		check(noeuds().any(func(n: Control) -> bool: return str(n.name).begins_with("OrgaVide_medical")), "%d : service vide = sièges à pourvoir" % t.x)
		if t.x >= 1600: panneaux_propres(app.root_content, ["OrgaFiche", "OrgaPanneauService", "OrgaServices"], "chargé %d" % t.x)
		shot("organigramme-charge-%d" % t.x)
	var plus := noeuds().filter(func(n: Control) -> bool: return str(n.name).begins_with("OrgaPlus_"))
	if not plus.is_empty():
		await clic(plus[0], "+N")
		check(app.find_child("StaffFenetreService", true, false) != null, "+N : tous les visages du service")
		await echap()
		check(app.find_child("StaffFenetreService", true, false) == null and not menu_carriere(), "Échap la ferme")
	app.model = origine
