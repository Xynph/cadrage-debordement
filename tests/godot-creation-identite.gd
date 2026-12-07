extends SceneTree
## Création de carrière, trois écrans « Identité », « Visage », « Parcours » (07/12/2026), Godot réel + moteur réel :
## - « Nouvelle carrière » ouvre « Identité » ; « Visage » éteint tant que genre, prénom et nom manquent ;
## - pour chaque genre et chaque tranche d'âge (30-39 … 60-69) saisis à « Identité », l'écran « Visage » montre exactement
##   les 8 visages de la banque du genre et de la tranche (textures 512 × 512) plus la case « importer » ; jamais un autre ;
## - changer le genre ou l'âge ne laisse jamais choisi un visage qui ne colle plus ; l'âge reste entre 30 et 69 ans ;
## - retour en arrière sans rien perdre, photo importée comprise ;
## - à 1280 × 720, 1920 × 1080 et 2560 × 1440, chaque écran : sans défilement, rien hors de la fenêtre ni de son panneau,
##   aucune pastille coupée, cibles ≥ 24 px ;
## - fiche complète → « Choisir mon club » → club → « Prendre les rênes » : l'identité est dans la carrière
##   (meta.identiteManager) et le visage choisi remplace l'icône du nœud « Manager » de l'organigramme.
## Imprime une ligne CREATION_IDENTITE {checks, failures}. Captures (rendu graphique) : CD_CREATION_IDENTITE_CAPTURES=<dossier>.
const Entry = preload("res://ui/entry_screens.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Visage = preload("res://ui/visage_manager.gd")
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_CREATION_IDENTITE_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.2).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 180000
	var calm := 0
	while calm < 12 and Time.get_ticks_msec() < until:
		calm = 0 if app.waiting or not app.queued_action.is_empty() else calm + 1
		await process_frame
	app.timer.stop()
	await settle()

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func press(name: String) -> bool:
	var button := node(name) as BaseButton
	if button == null or button.disabled or not button.is_visible_in_tree(): return false
	button.pressed.emit()
	await settle()
	await wait_engine()
	return true

func taille(l: int, h: int) -> void:
	root.size = Vector2i(l, h)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await create_timer(.3).timeout
	if app == null: return
	app._render()
	await settle(12)

func shot(nom: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	await settle(12)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%d.png" % [nom, root.size.x])) == OK, "Capture " + nom)

func visages_affiches() -> Array:
	var grille := node("CreationFacesGrid")
	if grille == null: return []
	return grille.get_children().filter(func(n: Node) -> bool: return str(n.name).begins_with("CreationFace_manager-")).map(func(n: Node) -> String: return str(n.name).trim_prefix("CreationFace_"))

func choisis() -> Array:
	var grille := node("CreationFacesGrid")
	if grille == null: return []
	return grille.get_children().filter(func(n: Node) -> bool: return bool(n.get_meta("choisi", false))).map(func(n: Node) -> String: return str(n.name))

func etat() -> Dictionary:
	return Identite.etat(app)

## Tenue d'une taille : page fixe, panneaux dans la fenêtre, contrôles dans leur panneau, rien de coupé, cibles ≥ 24 px.
func tenue(contexte: String) -> void:
	check(app.entry_scroll == null or not (app.entry_scroll as ScrollContainer).get_v_scroll_bar().visible, "La page ne défile pas · " + contexte)
	var fenetre := root.get_visible_rect().grow(1)
	# Écran « Visage » : grille, visage en grand et place des réglages ; « Identité » et « Parcours » : lignes de la fiche.
	var propres := ["CreationFaces", "CreationFaceStage", "CreationFaceTools"] if Identite.page(app) == "visage" else ["CreationSheetFields"]
	for id in ["CreationIdentityTitle", "CreationSheet", "CreationIdentityCard", "CreationIdentityNext", "CreationIdentityGabi", "CreationSteps"] + propres:
		var n := node(id)
		check(n != null and n.is_visible_in_tree() and fenetre.encloses(n.get_global_rect()), "%s dans la fenêtre · %s" % [id, contexte])
	for panneau_id in ["CreationFaces", "CreationSheetFields", "CreationIdentityCard"]:
		var panneau := node(panneau_id)
		if panneau == null: continue
		var cadre := panneau.get_global_rect().grow(1)
		for c: Control in panneau.find_children("*", "Control", true, false):
			if not c.is_visible_in_tree() or not (c is Button or c is Label or c is LineEdit or c is OptionButton): continue
			var r := c.get_global_rect()
			check(cadre.encloses(r), "%s dans %s (%s / %s) · %s" % [c.name, panneau_id, r, cadre, contexte])
			if c is Button or c is OptionButton:
				check(c.size.x + .5 >= c.get_combined_minimum_size().x, "%s non coupé (%d < %d) · %s" % [c.name, roundi(c.size.x), roundi(c.get_combined_minimum_size().x), contexte])
				check(r.size.x >= 24 and r.size.y >= 24, "Cible ≥ 24 px %s (%d × %d) · %s" % [c.name, roundi(r.size.x), roundi(r.size.y), contexte])
	# Lignes de la fiche : chaque contenu tient dans sa ligne.
	var champs := node("CreationSheetFields")
	if champs != null:
		for ligne: Control in champs.find_children("CreationRow*", "PanelContainer", true, false):
			var rangee := ligne.get_child(0) as Control
			check(rangee.get_combined_minimum_size().x <= ligne.size.x + 1, "Ligne %s tient (%d > %d) · %s" % [ligne.name, roundi(rangee.get_combined_minimum_size().x), roundi(ligne.size.x), contexte])

## Écran de la création : identite, visage ou parcours (comme le fil d'Ariane).
func aller(p: String) -> void:
	Identite.aller(app, p)
	await settle()

## Année de naissance choisie au menu (né le 1er janvier : `ans` ans au début de la carrière).
func naitre(ans: int) -> void:
	var annee := node("CreationBirthYear") as OptionButton
	var k := (Identite.DEBUT[0] - ans) - (Identite.DEBUT[0] - Visage.AGE_MAX - 1)
	annee.select(k); annee.item_selected.emit(k)
	await settle()

func nommer(prenom: String, nom: String) -> void:
	for champ in [["CreationFirstName", prenom], ["CreationLastName", nom]]:
		var l := node(champ[0]) as LineEdit
		l.text = champ[1]
		l.text_changed.emit(champ[1])
	await settle()

## Chaque genre × tranche (saisis à l'écran « Identité ») : exactement les 8 visages de la banque, 512 × 512, plus « importer ».
func categories() -> void:
	for genre in ["f", "h"]:
		await aller("identite")
		await press("CreationGenre_" + genre)
		for debut: int in Visage.TRANCHES:
			await aller("identite")
			await naitre(debut + 5)
			await aller("visage")
			var attendus := Visage.visages(genre, debut)
			var vus := visages_affiches()
			check(vus == Array(attendus), "%s %d-%d : les 8 visages de la catégorie (%s)" % [genre, debut, debut + 9, ", ".join(vus)])
			check(Visage.tranche(Identite.age(etat())) == debut and Identite.age(etat()) >= debut and Identite.age(etat()) <= debut + 9, "%s %d : âge dans la tranche (%d)" % [genre, debut, Identite.age(etat())])
			for id: String in attendus:
				var face := node("CreationFace_" + id)
				var tex: Texture2D = (face.get_node("Face") as TextureRect).texture if face != null and face.has_node("Face") else null
				check(tex != null and tex.get_size() == Vector2(512, 512), "Visage %s affiché en 512 × 512" % id)
			check(node("CreationFaceImport") != null and node("CreationFaceImport").is_visible_in_tree(), "%s %d : case « importer » présente" % [genre, debut])
			print("CREATION_CATEGORIE %s %d-%d : %s" % [genre, debut, debut + 9, " ".join(vus)])

## Tenue des trois écrans à une taille, avec captures v3-ecrans-<écran>-<largeur>.
func trois_ecrans(contexte: String, captures: bool) -> void:
	for p in ["identite", "visage", "parcours"]:
		await aller(p)
		check(Identite.page(app) == p, "Écran %s ouvert · %s" % [p, contexte])
		tenue("%s · %s" % [p, contexte])
		if captures: await shot("v3-ecrans-" + p)

func run() -> void:
	await taille(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(not app.model.is_empty(), "Application et catalogue réels prêts")
	Entry.begin_creation(app, true)
	await settle()
	await wait_engine()
	check(node("CreationIdentityTitle") != null and Identite.page(app) == "identite", "« Nouvelle carrière » ouvre l'écran « Identité »")
	check(node("CreationGenre_f") != null and node("CreationGenre_h") != null and node("CreationFacesGrid") == null, "Écran « Identité » : genre à choisir, aucune grille de visages")
	check((node("CreationIdentityNext") as Button).disabled, "« Visage » éteint tant que genre, prénom et nom manquent")
	check((node("CreationStepFace") as Button).disabled and (node("CreationStepPath") as Button).disabled, "Fil : « Visage » et « Parcours » fermés tant que l'identité manque")
	await shot("identite-vide")
	await press("CreationGenre_f")
	await nommer("Camille", "Arrabet")
	check(str(etat().genre) == "f" and not (node("CreationIdentityNext") as Button).disabled, "Genre, prénom et nom : « Visage » s'allume")
	check((node("CreationIdentityLast") as Label).text == "ARRABET", "Le nom s'affiche en grand à la frappe")
	check(not "ANCIENNE PRO" in node("CreationIdentityChips").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) and not "DEMI DE MÊLÉE" in node("CreationIdentityChips").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text), "Fiche : ni passé ni ancien poste avant l'écran « Parcours »")
	check(await press("CreationIdentityNext") and Identite.page(app) == "visage", "« Visage » ouvre l'écran des visages")
	check(visages_affiches().size() == 8 and node("CreationGenre_f") == null and node("CreationTranche_40") == null, "Écran « Visage » : les 8 visages du genre et de l'âge, sans pastilles de genre ni d'âge")
	check((node("CreationIdentityNext") as Button).disabled, "« Parcours » éteint tant qu'aucun visage n'est choisi")
	check(node("CreationFaceStage") != null and node("CreationFaceTools") != null, "Écran « Visage » : visage en grand et place des réglages à côté")
	await categories()
	# Visage choisi puis âge changé : plus aucun visage choisi.
	await aller("identite")
	await press("CreationGenre_f")
	await naitre(45)
	await aller("visage")
	await press("CreationFace_manager-f12")
	check(choisis() == ["CreationFace_manager-f12"] and str(etat().visage) == "manager-f12", "Un clic choisit un visage")
	var grand := node("CreationIdentityPortrait")
	check(grand != null and grand.has_node("Face") and (grand.get_node("Face") as TextureRect).texture == Visage.banque("manager-f12"), "Visage choisi en grand à droite")
	check(grand != null and grand.size.y >= root.size.y * .3, "Visage en grand (%d px)" % (roundi(grand.size.y) if grand != null else 0))
	await aller("identite")
	await naitre(55)
	await aller("visage")
	check(choisis().is_empty() and str(etat().visage).is_empty(), "Âge changé : le visage qui ne colle plus n'est plus choisi")
	await press("CreationFace_manager-f20")
	await aller("identite")
	await press("CreationGenre_h")
	await aller("visage")
	check(choisis().is_empty() and str(etat().visage).is_empty() and visages_affiches() == Array(Visage.visages("h", 50)), "Genre changé : grille des hommes, aucun visage choisi")
	# Année de naissance aux bornes : l'âge reste entre 30 et 69 ans, la grille suit.
	await aller("identite")
	var annee := node("CreationBirthYear") as OptionButton
	annee.select(0); annee.item_selected.emit(0)
	await settle()
	await aller("visage")
	check(Identite.age(etat()) == Visage.AGE_MAX and visages_affiches() == Array(Visage.visages("h", 60)), "Année la plus ancienne : 69 ans, visages 60-69 (%d)" % Identite.age(etat()))
	await aller("identite")
	annee = node("CreationBirthYear") as OptionButton
	annee.select(annee.item_count - 1); annee.item_selected.emit(annee.item_count - 1)
	await settle()
	await aller("visage")
	check(Identite.age(etat()) == Visage.AGE_MIN and visages_affiches() == Array(Visage.visages("h", 30)), "Année la plus récente : 30 ans, visages 30-39 (%d)" % Identite.age(etat()))
	# Fiche d'une manager de 45 ans, ancienne pro, demi de mêlée.
	await aller("identite")
	await press("CreationGenre_f")
	await naitre(45)
	await aller("visage")
	await press("CreationFace_manager-f15")
	check(not (node("CreationIdentityNext") as Button).disabled, "Visage choisi : « Parcours » s'allume")
	check(await press("CreationIdentityNext") and Identite.page(app) == "parcours", "« Parcours » ouvre l'écran du parcours")
	await press("CreationPast_pro")
	await press("CreationPosition_5")
	await press("CreationCharacter_methodique")
	check(not (node("CreationIdentityNext") as Button).disabled, "Fiche complète : « Choisir mon club » s'allume")
	check((node("CreationIdentityLast") as Label).text == "ARRABET", "Le nom s'affiche en grand dans la fiche")
	check(node("CreationPast_pro") != null and "ANCIENNE PRO" in (node("CreationIdentityChips").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)), "Passé accordé pour une manager (« Ancienne pro »)")
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		await trois_ecrans("%d × %d · femme 40-49" % [format.x, format.y], format.x != 2560)
	await aller("identite")
	# Nationalité au nom long dans « Autre » à 1280 : nom entier, drapeau à la taille de ceux des pastilles.
	await taille(1280, 720)
	var autre := node("CreationNationOther") as OptionButton
	var index_nz := -1
	for k in autre.item_count: if autre.get_item_text(k) == "Nouvelle-Zélande": index_nz = k
	check(index_nz > 0, "« Nouvelle-Zélande » dans « Autre » à 1280")
	if index_nz > 0:
		autre.select(index_nz); autre.item_selected.emit(index_nz)
		await settle(12)
		autre = node("CreationNationOther") as OptionButton
		var police := autre.get_theme_font("font")
		var texte_l := police.get_string_size("Nouvelle-Zélande", HORIZONTAL_ALIGNMENT_LEFT, -1, autre.get_theme_font_size("font_size")).x
		check(str(etat().nation) == "NZL" and autre.get_item_text(autre.selected) == "Nouvelle-Zélande", "« Autre » choisit la Nouvelle-Zélande")
		check(autre.size.x >= texte_l + autre.get_theme_constant("icon_max_width"), "« Nouvelle-Zélande » entier à 1280 (%d px pour %d)" % [roundi(autre.size.x), roundi(texte_l)])
		check(autre.get_theme_constant("icon_max_width") <= (node("CreationNation_FRA") as Button).get_theme_constant("icon_max_width"), "Drapeau de « Autre » pas plus grand que ceux des pastilles")
		tenue("1280 × 720 · nationalité au nom long")
		await shot("identite-autre-nation")
	# Photo importée puis visage de la banque : la photo reste dans sa case et se choisit de nouveau d'un clic.
	await aller("visage")
	var image := Image.create(512, 512, false, Image.FORMAT_RGB8)
	image.fill(Color(.55, .4, .3))
	var fichier: String = load("res://ui/visage_manager_photo.gd").enregistrer(image)
	check(not fichier.is_empty(), "Photo de recette enregistrée")
	etat().photo = fichier
	etat().photo_choisie = true
	app._render(false)
	await settle()
	check(choisis() == ["CreationFaceImport"] and Identite.payload(app).visage.get("type") == "photo", "Photo importée choisie")
	await press("CreationFace_manager-f15")
	var case_photo := node("CreationFaceImport")
	var tex_photo: Texture2D = (case_photo.get_node("Face") as TextureRect).texture if case_photo != null and case_photo.has_node("Face") else null
	check(choisis() == ["CreationFace_manager-f15"] and str(etat().photo) == fichier and tex_photo != null, "Visage de la banque choisi : la photo reste dans sa case")
	check(Identite.payload(app).visage == {"type": "banque", "id": "manager-f15"}, "Visage de la banque envoyé, pas la photo")
	await press("CreationFaceImport")
	check(choisis() == ["CreationFaceImport"] and Identite.payload(app).visage == {"type": "photo", "id": "manager-f15", "fichier": fichier}, "Un clic sur la case reprend la photo")
	# Retour en arrière sans rien perdre, photo comprise.
	var avant := Identite.payload(app)
	await aller("parcours")
	check(await press("CreationIdentityBack") and Identite.page(app) == "visage", "Retour du parcours au visage")
	check(choisis() == ["CreationFaceImport"], "Retour : la photo importée reste choisie")
	check(await press("CreationIdentityBack") and Identite.page(app) == "identite", "Retour du visage à l'identité")
	check("ANCIENNE PRO" in node("CreationIdentityChips").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) and "DEMI DE MÊLÉE" in node("CreationIdentityChips").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text), "Retour : passé et ancien poste restent dans la fiche")
	check(Identite.payload(app) == avant and (node("CreationFirstName") as LineEdit).text == "Camille", "Retour : rien de perdu (%s)" % JSON.stringify(Identite.payload(app)))
	await aller("visage")
	await press("CreationFace_manager-f15")
	etat().nation = "FRA"
	await taille(1920, 1080)
	# Homme de 62 ans, ancien international pilier, à 1280, 1920 et 2560.
	await aller("identite")
	await press("CreationGenre_h")
	await naitre(62)
	await aller("visage")
	await press("CreationFace_manager-h29")
	await aller("parcours")
	await press("CreationPast_international")
	await press("CreationPosition_1")
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		await trois_ecrans("%d × %d · homme 60-69" % [format.x, format.y], false)
	# Retour à la manager et création réelle, en avançant écran par écran.
	await taille(1920, 1080)
	await aller("identite")
	await press("CreationGenre_f")
	await naitre(45)
	check(await press("CreationIdentityNext"), "Identité → Visage")
	await press("CreationFace_manager-f15")
	check(await press("CreationIdentityNext"), "Visage → Parcours")
	await press("CreationPast_pro")
	await press("CreationPosition_5")
	var attendu := Identite.payload(app)
	check(not attendu.is_empty() and attendu.genre == "f" and attendu.visage == {"type": "banque", "id": "manager-f15"}, "Identité prête à partir (%s)" % JSON.stringify(attendu))
	check(await press("CreationIdentityNext"), "« Choisir mon club » ouvre l'étape Club")
	check(node("CreationStepIdentity") != null and node("CreationIdentityTitle") == null, "Étape Club : « Identité » dans le fil")
	var clubs: Array = app.root_content.find_children("CreationClub*", "Button", true, false).filter(func(b: Node) -> bool: return str(b.name).trim_prefix("CreationClub").is_valid_int() and (b as Control).is_visible_in_tree())
	check(not clubs.is_empty(), "Clubs proposés")
	if not clubs.is_empty():
		await press(str(clubs[0].name))
		check(await press("CreationNext"), "Étape 3 Carrière")
		check(await press("CreationStart"), "Prendre les rênes")
		until = Time.get_ticks_msec() + 180000
		while not app._has_career() and Time.get_ticks_msec() < until: await process_frame
		await wait_engine()
		var identite: Variant = app.model.get("meta", {}).get("identiteManager")
		check(identite is Dictionary and str(identite.prenom) == "Camille" and str(identite.visage.id) == "manager-f15" and str(identite.caractere) == "methodique", "Identité enregistrée dans la carrière (%s)" % JSON.stringify(identite))
		check(Visage.texture(app.model) != null, "Visage du manager résolu depuis la carrière")
		await Flow.settle_club_meetings(app, self, check)
		app.management_ui[app.Immersive.ClubCanvas.KEY] = "organigramme"
		app._navigate("Club")
		await settle(12)
		var fin := Time.get_ticks_msec() + 5000
		while node("OrgaManager") == null and Time.get_ticks_msec() < fin: await process_frame
		var manager := node("OrgaManager")
		var visage := manager.find_child("OrgaManagerVisage", true, false) as Control if manager != null else null
		check(visage != null, "Organigramme : le visage choisi au nœud « Manager »")
		if visage != null: check(manager.get_global_rect().grow(1).encloses(visage.get_global_rect()), "Organigramme : le visage tient dans son anneau (%s / %s)" % [visage.get_global_rect(), manager.get_global_rect()])
		await shot("organigramme-manager")
	print("CREATION_IDENTITE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
