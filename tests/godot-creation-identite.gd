extends SceneTree
## Création de carrière, quatre écrans « Identité », « Visage » (maquette A « Plein stade » du 07/12/2026), « Ton passé » et
## « Ta fiche » (images du 31/12/2026), et la page facultative « Surnom et tenue », Godot réel + moteur réel :
## - « Ton passé » : le passé choisi dit son appui et son poids ; « Ta fiche » : une ligne par choix, rien pour plus tard ;
## - « Surnom et tenue » : jamais touché, rien n'est envoyé ; un vrai clic de souris choisit ; surnom, appel, tenue, couleurs,
##   accessoire se voient dans l'aperçu ; écusson et couleurs du club de cœur seulement ; « Au hasard » ; enregistré avec la
##   carrière, surnom à l'organigramme ;
## - « Nouvelle carrière » ouvre « Identité », Homme choisi d'emblée ; « Visage » éteint tant que prénom et nom manquent ;
## - aucune photo nulle part tant qu'aucun visage n'est choisi (silhouette) ; la fiche ne montre que ce qui a été choisi ;
## - club de cœur : écussons en accès direct, « Aucun », tous les clubs ; ancien poste sur le terrain (le groupe s'allume) ;
##   diplôme en une ligne ; sans clic à « Ton passé », les valeurs par défaut d'avant partent au moteur ;
## - pour chaque genre et chaque tranche d'âge (30-39 … 60-69) saisis à « Identité », l'écran « Visage » montre exactement
##   les 8 visages de la banque du genre et de la tranche (textures 512 × 512) plus la case « importer » ; jamais un autre ;
## - atelier du visage : chaque visage de la banque a ses calques et chaque réglage proposé change son portrait ; visage
##   choisi, l'atelier remplace la fiche, un clic applique, casquette et couleur de cheveux ne se cumulent pas, une photo
##   n'a pas de réglages, les réglages sont enregistrés avec le manager ;
## - changer le genre ou l'âge ne laisse jamais choisi un visage qui ne colle plus ; l'âge reste entre 30 et 69 ans ;
## - retour en arrière sans rien perdre, photo importée comprise ;
## - à 1280 × 720, 1920 × 1080 et 2560 × 1440, chaque écran : sans défilement, rien hors de la fenêtre ni de son panneau,
##   aucune pastille coupée, cibles ≥ 24 px, aucun texte sous 14 px ;
## - fiche complète → « Choisir mon club » → club → « Prendre les rênes » : l'identité est dans la carrière
##   (meta.identiteManager) et le visage choisi remplace l'icône du nœud « Manager » de l'organigramme.
## Imprime une ligne CREATION_IDENTITE {checks, failures}. Captures (rendu graphique) : CD_CREATION_IDENTITE_CAPTURES=<dossier>.
const Entry = preload("res://ui/entry_screens.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Visage = preload("res://ui/visage_manager.gd")
const Atelier = preload("res://ui/visage_atelier.gd")
const Perso = preload("res://ui/immersive08/creation_personnage.gd")
const Mots = preload("res://ui/immersive08/passe_manager_mots.gd")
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

## Valeurs affichées par la fiche (8 lignes, dans l'ordre) ; "" pour une ligne vide (« · · · »).
func fiche() -> Array:
	var chips := node("CreationIdentityChips")
	if chips == null: return []
	return chips.find_children("Valeur", "PanelContainer", true, false).map(func(v: Node) -> String: return "" if bool(v.get_meta("vide", false)) else ((v.find_child("Texte", true, false) as Label).text))

## Aucun visage affiché hors de la grille (grand cadre compris) : silhouette seulement.
func aucune_photo() -> bool:
	var cadre := node("CreationIdentityPortrait")
	if cadre == null or cadre.has_node("Face") or not cadre.has_node("CreationFaceSilhouette"): return false
	var grille := node("CreationFacesGrid")
	for t: Node in app.root_content.find_children("*", "TextureRect", true, false):
		if grille != null and grille.is_ancestor_of(t): continue
		if (t as TextureRect).texture != null and str((t as TextureRect).texture.resource_path).contains("/art/managers/"): return false
	return true

## Tenue d'une taille : page fixe, panneaux dans la fenêtre, contrôles dans leur panneau, rien de coupé, cibles ≥ 24 px.
func tenue(contexte: String) -> void:
	check(app.entry_scroll == null or not (app.entry_scroll as ScrollContainer).get_v_scroll_bar().visible, "La page ne défile pas · " + contexte)
	var fenetre := root.get_visible_rect().grow(1)
	# Écran « Visage » : grille, visage en grand et place des réglages ; « Identité » et « Parcours » : lignes de la fiche.
	var propres := ["CreationFaces"] if Identite.page(app) == "visage" else ["CreationSheetFields"]
	var atelier := Identite.page(app) == "visage" and not Identite.categories(etat()).is_empty()
	var attendus := ["CreationIdentityTitle", "CreationSheet", "CreationFaceTools" if atelier else "CreationIdentityCard", "CreationIdentityNext", "CreationIdentityPortrait", "CreationIdentityName", "CreationSteps"] + propres
	if Identite.page(app) == "parcours":
		attendus = ["CreationIdentityTitle", "CreationSheetFields", "CreationPastEffects", "CreationPastHelp", "CreationPastWeight", "CreationPastTimes", "CreationPastLetter", "CreationIdentityNext", "CreationIdentityBack", "CreationSteps"]
	if Identite.page(app) == "fiche":
		attendus = ["CreationIdentityTitle", "CreationIdentityPortrait", "CreationIdentityName", "CreationSheetTable", "CreationOutfitOpen", "CreationIdentityNext", "CreationIdentityBack", "CreationSteps"]
	if Identite.page(app) == Identite.TENUE:
		attendus = ["CreationIdentityTitle", "CreationPersoPreview", "CreationPersoFields", "CreationPersoRandom", "CreationPersoCard", "CreationPersoWardrobe", "CreationPersoReaction", "CreationPersoPress", "CreationIdentityNext", "CreationIdentityBack", "CreationSteps"]
	for id in attendus:
		var n := node(id)
		check(n != null and n.is_visible_in_tree() and fenetre.encloses(n.get_global_rect()), "%s dans la fenêtre · %s" % [id, contexte])
	for panneau_id in ["CreationFaces", "CreationSheetFields", "CreationIdentityCard", "CreationFaceTools", "CreationPersoFields", "CreationPersoPreview", "CreationPastEffects", "CreationSheetTable"]:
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
	# Aucun texte sous 14 px ; aucun texte d'une ligne coupé (hors « … » voulus).
	for c: Control in app.root_content.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is LineEdit): continue
		if c is Button and (c as Button).text.is_empty(): continue
		check(c.get_theme_font_size("font_size") >= 14, "Texte ≥ 14 px %s (%d) · %s" % [c.name, c.get_theme_font_size("font_size"), contexte])
		if c is Label and not (c as Label).clip_text and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(c.get_combined_minimum_size().x <= c.size.x + 1, "%s entier (%d > %d) · %s" % [c.name, roundi(c.get_combined_minimum_size().x), roundi(c.size.x), contexte])
	# Cases de club : nom entier dans la case.
	for b: Control in app.root_content.find_children("CreationHeartClub*", "Button", true, false):
		var nom := b.find_child("Nom", true, false) as Label
		if nom != null and nom.autowrap_mode == TextServer.AUTOWRAP_OFF: check(b.get_global_rect().grow(1).encloses(nom.get_global_rect()) and nom.get_combined_minimum_size().x <= nom.size.x + 1, "Nom de %s dans sa case · %s" % [b.name, contexte])
		# Nom sur plusieurs lignes : toutes visibles, jamais coupé par « … ».
		if nom != null and nom.autowrap_mode != TextServer.AUTOWRAP_OFF: check(nom.max_lines_visible < 0 or nom.get_line_count() <= nom.max_lines_visible, "Nom de %s entier, sans « … » (%d lignes) · %s" % [b.name, nom.get_line_count(), contexte])
	# Fiche : aucune valeur coupée par « … » (un nom trop long passe sous son titre).
	var cartes := node("CreationIdentityChips")
	if cartes != null:
		for v: Node in cartes.find_children("Texte", "Label", true, false):
			check(not (v as Label).text.ends_with("…") and (v as Label).get_combined_minimum_size().x <= (v as Label).size.x + 1, "Fiche : « %s » entier · %s" % [(v as Label).text, contexte])
	# Lignes de la fiche : chaque contenu tient dans sa ligne.
	var champs := node("CreationSheetFields") if node("CreationSheetFields") != null else node("CreationPersoFields")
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

## Chaque visage de la banque a ses calques, et chaque réglage proposé change vraiment son portrait.
func banque_atelier() -> void:
	for genre in ["f", "h"]:
		for debut: int in Visage.TRANCHES:
			for id: String in Visage.visages(genre, debut):
				var base := Visage.banque(id)
				var options := Atelier.options(id)
				var temoin := Atelier.composer(id, base, {})
				check(temoin != null and options.casquette and options.micro, "%s : atelier présent" % id)
				if temoin == null: continue
				for cle: String in Atelier.CLES:
					var valeurs: Array = options[cle] if options[cle] is Array else ([true] if options[cle] else [])
					for v: Variant in valeurs:
						var image := Atelier.composer(id, base, {cle: v})
						check(image != null and image.get_data() != temoin.get_data(), "%s : %s %s change le portrait" % [id, cle, v])
			await process_frame

## Boutons de réglage affichés par l'atelier.
func reglages_affiches() -> Array:
	var panneau := node("CreationFaceTools")
	return [] if panneau == null else panneau.find_children("CreationFaceSetting_*", "Button", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())

## Atelier du visage choisi : chaque catégorie tient à l'écran, chaque mot est entier, un clic applique au grand portrait.
func atelier(contexte: String, captures: bool) -> void:
	var id := str(etat().visage)
	check(node("CreationFaceTools") != null and node("CreationIdentityCard") == null, "Visage choisi : l'atelier remplace la fiche · " + contexte)
	for c: Array in Identite.categories(etat()):
		await press("CreationFaceCategory_" + str(c[0]))
		tenue("atelier %s · %s" % [c[0], contexte])
		var ligne := node("CreationIdentityLine") as Control
		check(ligne.get_global_rect().end.x <= (node("CreationFaceTools") as Control).get_global_rect().position.x + 1, "La ligne sous le nom ne passe pas sur les réglages · " + contexte)
		for b: Button in reglages_affiches():
			var l := b.get_parent().get_child(1) as Label
			var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			check(large <= l.size.x + 1, "« %s » entier (%d > %d) · %s" % [l.text, roundi(large), roundi(l.size.x), contexte])
		var proposes: Array = reglages_affiches().map(func(b: Node) -> String: return str(b.name)).filter(func(n: String) -> bool: return not n.ends_with("_origine"))
		check(not proposes.is_empty(), "Catégorie %s : au moins un réglage · %s" % [c[0], contexte])
		if proposes.is_empty(): continue
		await press(proposes[-1])
		var cle := str(proposes[-1]).trim_prefix("CreationFaceSetting_").get_slice("_", 0)
		check(Identite.reglages(etat(), id).has(cle) and bool(node(proposes[-1]).get_meta("choisi", false)), "Un clic applique %s · %s" % [proposes[-1], contexte])
		var grand := node("CreationIdentityPortrait").get_node("Face") as TextureRect
		check(grand.texture != Visage.banque(id), "Grand portrait composé · %s %s" % [c[0], contexte])
		if captures: await shot("atelier-" + str(c[0]))

## Choix qui ne vont pas ensemble, retrait d'un accessoire, retour à la photo d'origine.
func atelier_regles() -> void:
	var id := str(etat().visage)
	var options := Atelier.options(id)
	etat().reglages = {}
	app._render(false)
	await settle()
	if options.casquette and not (options.teinte as Array).is_empty():
		await press("CreationFaceCategory_cheveux")
		await press("CreationFaceSetting_teinte_" + str(options.teinte[0]))
		await press("CreationFaceCategory_accessoires")
		await press("CreationFaceSetting_casquette_true")
		check(Identite.reglages(etat(), id) == {"casquette": true}, "Casquette : plus d'autre couleur de cheveux (%s)" % JSON.stringify(Identite.reglages(etat(), id)))
		await press("CreationFaceSetting_casquette_true")
		check(Identite.reglages(etat(), id).is_empty() and Identite.payload(app).visage == {"type": "banque", "id": id}, "Second clic : accessoire retiré, visage d'origine envoyé")
	await press("CreationFaceCategory_yeux")
	if (options.yeux as Array).has("verts"):
		await press("CreationFaceSetting_yeux_verts")
		check(Identite.payload(app).visage == {"type": "banque", "id": id, "reglages": {"yeux": "verts"}}, "Réglages envoyés avec le visage (%s)" % JSON.stringify(Identite.payload(app).visage))
		await press("CreationFaceSetting_yeux_origine")
		check(Identite.reglages(etat(), id).is_empty(), "« D'origine » retire le réglage")


## Textes de la ligne sous le nom (nation ou naissance, âge, passé).
func ligne_nom() -> Array:
	var l := node("CreationIdentityLine")
	return [] if l == null else l.find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)

## Accords de l'écran, femme et homme : date au « 1er », titres des deux rangées, chaque passé, chaque poste (pilules,
## tête du terrain, fiche, ligne sous le nom) ; ce qui part au moteur ne change pas avec le genre.
func accords() -> void:
	# passé : [masculin, féminin] ; maillot : [poste du moteur, masculin, féminin, dans la phrase au masculin, au féminin].
	var passes := {"international": ["International", "Internationale"], "pro": ["Pro", "Pro"], "amateur": ["Amateur", "Amatrice"],
		"formateur": ["Formateur", "Formatrice"], "preparateur": ["Préparateur", "Préparatrice"], "analyste": ["Analyste", "Analyste"]}
	var postes := {1: [1, "Pilier", "Pilière", "pilier", "pilière"], 2: [2, "Talonneur", "Talonneuse", "talonneur", "talonneuse"],
		4: [3, "2e ligne", "2e ligne", "2e ligne", "2e ligne"], 6: [4, "3e ligne", "3e ligne", "3e ligne", "3e ligne"],
		9: [5, "Demi de mêlée", "Demi de mêlée", "demi de mêlée", "demi de mêlée"], 10: [6, "Ouverture", "Ouverture", "demi d’ouverture", "demi d’ouverture"],
		12: [7, "Centre", "Centre", "centre", "centre"], 11: [8, "Ailier", "Ailière", "ailier", "ailière"], 15: [9, "Arrière", "Arrière", "arrière", "arrière"]}
	await taille(1280, 720)
	var nation_avant := str(etat().nation)
	for genre in ["f", "h"]:
		var f := 1 if genre == "f" else 0
		await aller("identite")
		await press("CreationGenre_" + genre)
		await naitre(45)
		etat().jour = 1
		etat().mois = 1
		app._render(false)
		await settle()
		check(ligne_nom().any(func(t: String) -> bool: return t.begins_with("NÉE LE 1ER JANVIER " if genre == "f" else "NÉ LE 1ER JANVIER ")), "%s : « le 1er janvier » (%s)" % [genre, ligne_nom()])
		etat().jour = 2
		app._render(false)
		await settle()
		check(ligne_nom().any(func(t: String) -> bool: return " LE 2 JANVIER " in t), "%s : « le 2 janvier » (%s)" % [genre, ligne_nom()])
		etat().nation = "NZL"
		await aller("visage")
		await press("CreationFace_manager-%s%s" % [genre, "15" if genre == "f" else "14"])
		await aller("parcours")
		for passe: String in passes:
			var nom: String = passes[passe][f]
			check(mots_de("CreationPast_" + passe).has(nom.to_upper()), "%s : case « %s » (%s)" % [genre, nom, mots_de("CreationPast_" + passe)])
		for passe: String in passes:
			await press("CreationPast_" + passe)
			var nom: String = passes[passe][f]
			if not Identite.passe_joueur(passe):
				check(texte("CreationPastTitle") == Mots.PASSES[passe][f].to_upper(), "%s %s : titre « %s »" % [genre, passe, texte("CreationPastTitle")])
				check(node("CreationPositionName") == null, "%s %s : aucun poste demandé" % [genre, passe])
				check(Identite.payload(app).passe == passe and Identite.payload(app).poste == null, "%s %s : valeur envoyée inchangée" % [genre, passe])
				continue
			check(texte("CreationPastTitle") == Mots.PASSES[passe][f].to_upper(), "%s %s : titre « %s »" % [genre, passe, texte("CreationPastTitle")])
			for maillot: int in postes:
				await press("CreationJersey_%d" % maillot)
				var poste: Array = postes[maillot]
				var libelle: String = poste[1 + f]
				check((node("CreationPositionName") as Label).text == libelle.to_upper(), "%s : poste « %s » en tête du terrain" % [genre, libelle])
				check((node("CreationJersey_%d" % maillot) as Button).accessibility_name == "%d · %s" % [maillot, libelle], "%s : maillot %d « %s »" % [genre, maillot, libelle])
				check(Identite.payload(app).passe == passe and Identite.payload(app).poste == poste[0], "%s %s %d : valeur envoyée inchangée" % [genre, passe, maillot])
		# Le passé et le poste se lisent encore sous le nom à « Identité ».
		await press("CreationPast_international")
		await press("CreationJersey_10")
		await aller("identite")
		check(fiche()[3] == ("ANCIENNE INTERNATIONALE" if genre == "f" else "ANCIEN INTERNATIONAL") and fiche()[4] == "OUVERTURE · 10", "%s : passé et poste dans la fiche (%s)" % [genre, fiche()])
		await aller("parcours")
		for passe: String in passes:
			await press("CreationPast_" + passe)
			tenue("1280 × 720 · %s · %s" % [genre, passe])
			await shot("passe-%s-%s" % [passe, genre])
			await aller("fiche")
			tenue("1280 × 720 · %s · fiche %s" % [genre, passe])
			await aller("parcours")
		await press("CreationJersey_2")
		await press("CreationPast_amateur")
		await taille(1920, 1080)
		await shot("accords-parcours-" + genre)
		await taille(1280, 720)
		await shot("accords-parcours-" + genre)
	etat().nation = nation_avant

## Vrai clic de souris au milieu du contrôle (la fenêtre le reçoit comme celui du joueur).
func clic(name: String) -> void:
	var c := node(name)
	check(c != null and c.is_visible_in_tree(), "Cible du clic présente : " + name)
	if c == null: return
	var point := c.get_global_transform_with_canvas() * (c.size / 2.0)
	var souris := InputEventMouseMotion.new()
	souris.position = point
	souris.global_position = point
	root.push_input(souris, true)
	for enfonce in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = enfonce
		e.position = point
		e.global_position = point
		root.push_input(e, true)
		await process_frame
	await settle()
	await wait_engine()

func texte(name: String) -> String:
	var l := node(name) as Label
	return l.text if l != null else "<absent>"

func pilule(name: String) -> String:
	var b := node(name) as Button
	return b.text if b != null else "<absent>"

func choisie(name: String) -> bool:
	var n := node(name)
	return n != null and bool(n.get_meta("choisi", false))

func taper(name: String, valeur: String) -> void:
	var champ := node(name) as LineEdit
	check(champ != null, "Champ présent : " + name)
	if champ == null: return
	champ.grab_focus()
	champ.text = valeur
	champ.text_changed.emit(valeur)
	await settle()
	check(node(name) == champ and champ.has_focus(), "La frappe garde le champ et le curseur : " + name)

func tag(name: String) -> String:
	var n := node(name)
	return (n.find_child("Texte", true, false) as Label).text if n != null else "<absent>"

## Textes d'un contrôle et de ses enfants.
func mots_de(name: String) -> Array:
	var n := node(name)
	return n.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text) if n != null else []

## Écran « Ta fiche » : une ligne par choix, exactement ce que le passé change, le club de cœur seulement s'il est choisi.
func ta_fiche() -> void:
	await taille(1920, 1080)
	await aller("parcours")
	check(pilule("CreationIdentityNext") == "TA FICHE  →", "« Ton passé » → « Ta fiche » (%s)" % pilule("CreationIdentityNext"))
	await clic("CreationIdentityNext")
	check(Identite.page(app) == "fiche" and texte("CreationIdentityTitle") == "CE QUE TON PASSÉ CHANGE", "Vrai clic : « Ta fiche » s'ouvre")
	check(pilule("CreationIdentityNext") == "CHOISIR MON CLUB  →" and pilule("CreationIdentityBack") == "←  TON PASSÉ", "Pied : club et retour (%s / %s)" % [pilule("CreationIdentityNext"), pilule("CreationIdentityBack")])
	var lignes: Array = app.root_content.find_children("CreationSheetRow_*", "PanelContainer", true, false).map(func(n: Node) -> String: return str(n.name).trim_prefix("CreationSheetRow_"))
	check(lignes == ["titre", "passe", "poste", "rugby", "caractere", "diplome"], "Sans club de cœur : cinq lignes (%s)" % [lignes])
	check(mots_de("CreationSheetRow_passe") == [Mots.PASSES.pro[1].to_upper(), Mots.PASSES.pro[7], Mots.PASSES.pro[8], Mots.PASSES.pro[9]], "Ligne du passé (%s)" % [mots_de("CreationSheetRow_passe")])
	check(mots_de("CreationSheetRow_poste")[1].contains("demi de mêlée"), "Ligne du poste (%s)" % [mots_de("CreationSheetRow_poste")])
	for l: Label in app.root_content.find_children("*", "Label", true, false):
		check(not l.text.to_lower().contains("plus tard") and not l.text.to_lower().contains("et ensuite"), "Rien n'est promis pour plus tard (%s)" % l.text)
	await shot("fiche")
	var club: Dictionary = Identite.clubs_directs(Identite._clubs(app), etat())[0]
	etat().club = int(club.id)
	app._render(false)
	await settle(12)
	check(node("CreationSheetRow_coeur") != null and mots_de("CreationSheetRow_coeur").has(Mots.COEUR.ailleurs[1]), "Club de cœur : sa ligne")
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		tenue("%d × %d · fiche avec club de cœur" % [format.x, format.y])
		await shot("fiche-coeur")
	etat().club = -1
	etat().passe = "formateur"
	app._render(false)
	await settle()
	check(node("CreationSheetRow_poste") == null, "Formateur : aucune ligne de poste")
	etat().passe = "pro"
	await taille(1920, 1080)

## Page « Surnom et tenue » : femme, ancienne pro, demi de mêlée, diplôme avancé, sans club de cœur à l'entrée.
func personnage() -> void:
	await taille(1920, 1080)
	await aller("parcours")
	await aller("fiche")
	await clic("CreationOutfitOpen")
	check(Identite.page(app) == Identite.TENUE and texte("CreationIdentityTitle") == "SURNOM ET TENUE", "Vrai clic : « Surnom et tenue » s'ouvre")
	check(pilule("CreationIdentityNext") == "VALIDER  →" and pilule("CreationIdentityBack") == "←  TA FICHE", "Pied : valider et retour à la fiche")
	for id in ["CreationJersey_9", "CreationDiploma_avance", "CreationRugby_large", "CreationPast_pro"]:
		check(node(id) == null, "« Surnom et tenue » ne redemande pas le passé (%s)" % id)
	check(not Identite.payload(app).is_empty() and not Identite.payload(app).has("personnage"), "Écran non touché : aucune clé « personnage » (%s)" % JSON.stringify(Identite.payload(app)))
	check(choisie("CreationOutfit_survetement") and choisie("CreationColors_club") and choisie("CreationAccessory_rien") and choisie("CreationAddress_coach") and choisie("CreationNicknameNone") and node("CreationTown") == null and node("CreationSpecialtyRow") == null, "Valeurs de départ présélectionnées")
	check(node("CreationAddress_surnom") == null and node("CreationPersoNickname") == null, "Sans surnom : ni pilule ni ligne de surnom")
	check(int(etat().club) == -1 and node("CreationPersoCrest") == null, "Sans club de cœur : aucun écusson")
	var neutre := Perso.couleurs(app, etat(), "club")
	check(neutre == [Perso.NEUTRE_1, Perso.NEUTRE_2], "Sans club de cœur : teintes neutres")
	check(texte("CreationPersoReply") == "Bien reçu, coach.", "Réponse (%s)" % texte("CreationPersoReply"))
	check(texte("CreationPersoHeadline") == "ARRABET VEUT UN RUGBY COMPLET", "Titre de presse (%s)" % texte("CreationPersoHeadline"))
	for club: Dictionary in Identite._clubs(app):
		if texte("CreationPersoHeadline").contains(load("res://ui/game_skin.gd").club_name(club).to_upper()): check(false, "Le titre de presse cite un club : " + texte("CreationPersoHeadline"))
	check(tag("CreationPersoOrigin") == "FRANCE" and tag("CreationPersoPosition") == "EX-DEMI DE MÊLÉE" and tag("CreationPersoDiploma") == "DIPLÔME SUPÉRIEUR" and texte("CreationPersoAge") == "45 ans", "Carte : pays, âge, ex-poste, diplôme (%s, %s, %s, %s)" % [tag("CreationPersoOrigin"), tag("CreationPersoPosition"), tag("CreationPersoDiploma"), texte("CreationPersoAge")])
	var dessin := node("CreationPersoOutfitDrawing") as TextureRect
	check(dessin != null and dessin.texture != null and dessin.size.y >= root.size.y * .2, "La tenue est dessinée en grand")
	tenue("1920 × 1080 · personnage vierge")
	await shot("perso-vierge")
	# Surnom proposé, puis appel par le surnom.
	await clic("CreationNicknameChoice0")
	check(choisie("CreationNicknameChoice0") and (node("CreationNickname") as LineEdit).text == "La Stratège" and texte("CreationPersoNickname") == "« La Stratège »", "Un clic prend le surnom proposé")
	check(Identite.payload(app).get("personnage", {}).get("surnom") == "La Stratège", "Écran touché : « personnage » envoyé")
	check(pilule("CreationAddress_surnom") == "STRATÈGE" and pilule("CreationAddress_patron") == "PATRONNE" and pilule("CreationAddress_prenom") == "CAMILLE" and pilule("CreationAddress_civilite") == "MADAME ARRABET", "« On t'appelle » accordé")
	await clic("CreationAddress_patron")
	check(texte("CreationPersoReply") == "Bien reçu, patronne.", "(%s)" % texte("CreationPersoReply"))
	await clic("CreationAddress_civilite")
	check(texte("CreationPersoReply") == "Bien reçu, Madame Arrabet.", "(%s)" % texte("CreationPersoReply"))
	await clic("CreationAddress_surnom")
	check(texte("CreationPersoReply") == "Bien reçu, Stratège.", "(%s)" % texte("CreationPersoReply"))
	check(texte("CreationPersoHeadline").begins_with("« LA STRATÈGE » "), "Titre de presse au surnom (%s)" % texte("CreationPersoHeadline"))
	await clic("CreationNicknameNone")
	check(str(Perso.perso(etat()).appel) == "coach" and node("CreationAddress_surnom") == null, "« Aucun » : l'appel revient à « coach »")
	# Saisie libre : surnom, refus d'un texte impossible.
	await taper("CreationNickname", "Camou")
	check(texte("CreationPersoNickname") == "« Camou »" and pilule("CreationAddress_surnom") == "CAMOU", "Surnom tapé : aperçu et pilule suivent")
	await taper("CreationNickname", "Camou <3")
	check((node("CreationIdentityNext") as Button).disabled and (node("CreationStepClub") as Button).disabled, "Surnom impossible : on n'avance pas")
	Identite.aller_club(app)
	await settle()
	check(Identite.page(app) == Identite.TENUE and node("CreationPersoFields") != null, "Surnom impossible : pas d'étape Club")
	await taper("CreationNickname", "Camou")
	check(not (node("CreationIdentityNext") as Button).disabled and not (node("CreationStepClub") as Button).disabled, "Corrigé : on avance")
	await clic("CreationAddress_surnom")
	await taper("CreationNickname", "")
	check(node("CreationAddress_surnom") == null and choisie("CreationAddress_coach") and texte("CreationPersoReply") == "Bien reçu, coach." and str(Identite.payload(app).personnage.appel) == "coach", "Surnom effacé alors qu'on se fait appeler par lui : « Coach » allumé")
	await taper("CreationNickname", "Camou")
	check(choisie("CreationAddress_surnom"), "Surnom retapé : l'appel revient au surnom")
	await clic("CreationAddress_coach")
	# Surnom tapé à l'autre genre : jamais réécrit, champ et carte disent la même chose.
	await taper("CreationNickname", "Le Sorcier")
	check((node("CreationNickname") as LineEdit).text == "Le Sorcier" and texte("CreationPersoNickname") == "« Le Sorcier »" and str(Identite.payload(app).personnage.surnom) == "Le Sorcier", "Surnom tapé gardé tel quel (%s)" % texte("CreationPersoNickname"))
	app._render(false)
	await settle()
	check((node("CreationNickname") as LineEdit).text == "Le Sorcier" and texte("CreationPersoNickname") == "« Le Sorcier »", "Après redessin aussi")
	check(Identite.payload(app).personnage.pays == "FRA" and Identite.payload(app).personnage.ville == "" and Identite.payload(app).personnage.specialites == [], "Origine et spécialités plus demandées : nationalité et listes vides")
	# Chaque tenue, couleur et accessoire se dessine.
	var vus: Array = []
	for t: Array in Perso.TENUES:
		await clic("CreationOutfit_" + str(t[0]))
		var d := node("CreationPersoOutfitDrawing") as TextureRect
		check(texte("CreationOutfitName") == str(t[1]).to_upper() and d != null and d.texture != null, "Tenue %s choisie et dessinée" % t[0])
		if d != null and d.texture != null:
			var donnees: PackedByteArray = d.texture.get_image().get_data()
			check(not donnees in vus, "Tenue %s : dessin différent" % t[0])
			vus.append(donnees)
			check(d.texture.get_image().get_used_rect().size.x > d.texture.get_width() / 2, "Tenue %s : dessin non vide" % t[0])
		await shot("perso-tenue-" + str(t[0]))
	await clic("CreationOutfit_survetement")
	for t: Array in Perso.TEINTES:
		await clic("CreationColors_" + str(t[0]))
		check(choisie("CreationColors_" + str(t[0])) and str(Identite.payload(app).personnage.teinte) == t[0], "Couleurs " + str(t[0]))
	await clic("CreationColors_club")
	for a: Array in Perso.ACCESSOIRES:
		await clic("CreationAccessory_" + str(a[0]))
		var acc := node("CreationPersoAccessory") as TextureRect
		check(choisie("CreationAccessory_" + str(a[0])) and (acc != null and acc.texture != null) == (a[0] in ["casquette", "bonnet"]), "Accessoire " + str(a[0]))
		await shot("perso-avec-" + str(a[0]))
	await clic("CreationAccessory_casquette")
	# Club de cœur : ses couleurs et son écusson sur la tenue et la casquette.
	var club: Dictionary = Identite.clubs_directs(Identite._clubs(app), etat())[0]
	Identite._changer(app, "club", int(club.id))
	await settle(12)
	check(node("CreationPersoCrest") != null and node("CreationPersoCapCrest") != null, "Club de cœur : écusson sur la tenue et la casquette")
	initiales(club, "1920")
	check(Perso.couleurs(app, etat(), "club")[0] != Perso.NEUTRE_1, "Club de cœur : ses couleurs")
	var habit := node("CreationPersoOutfitDrawing") as Control
	if node("CreationPersoCrest") != null: check(habit.get_global_rect().encloses((node("CreationPersoCrest") as Control).get_global_rect()), "L'écusson est sur le vêtement")
	check(not texte("CreationPersoHeadline").contains(load("res://ui/game_skin.gd").club_name(club).to_upper()), "Le club de cœur n'est pas cité par la presse")
	await clic("CreationAddress_coach")
	await clic("CreationNicknameChoice0")
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		tenue("%d × %d · personnage rempli" % [format.x, format.y])
		initiales(club, str(format.x))
		await shot("perso-rempli")
	await taille(1920, 1080)
	for t: Array in Perso.TENUES:
		await clic("CreationOutfit_" + str(t[0]))
		initiales(club, str(t[0]))
		await shot("perso-ecusson-" + str(t[0]))
	await clic("CreationOutfit_survetement")
	# « Au hasard » : tirage dans les listes.
	await taille(1920, 1080)
	var tirages: Array = []
	for k in 6:
		await clic("CreationPersoRandom")
		var d: Dictionary = Identite.payload(app).personnage
		tirages.append(JSON.stringify(d))
		check(d.pays == "FRA" and d.appel in Perso.APPELS, "Au hasard : %s" % JSON.stringify(d))
	check(tirages.any(func(t: String) -> bool: return t != tirages[0]), "« Au hasard » change")
	# Textes les plus longs, aux trois tailles, femme puis homme (accords).
	var avant: Dictionary = etat().duplicate(true)
	etat().prenom = "Marie-Charlotte Joséphin"
	etat().nom = "Etcheverrigaray-Lassalle"
	var p := Perso.perso(etat())
	p.surnom = "La Grande Inarrêtable"
	p.appel = "civilite"
	p.accessoire = "bonnet"
	p.tenue = "doudoune"
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		tenue("%d × %d · personnage, textes longs" % [format.x, format.y])
		await shot("perso-long")
	await taille(1920, 1080)
	etat().genre = "h"
	etat().visage = "manager-h14"
	p.surnom = "La Stratège"
	p.propose = true
	app._render(false)
	await settle()
	check(pilule("CreationNicknameChoice0") == "LE STRATÈGE" and (node("CreationNickname") as LineEdit).text == "Le Stratège" and pilule("CreationAddress_patron") == "PATRON" and pilule("CreationAddress_civilite").begins_with("MONSIEUR "), "Accords au masculin")
	check(tag("CreationPersoPosition") == "EX-DEMI DE MÊLÉE", "Ex-poste au masculin")
	app.management_ui[Identite.ETAT] = avant
	app._render(false)
	await settle()
	# Retour sans rien perdre.
	var choisi: Dictionary = Identite.payload(app).personnage
	await clic("CreationIdentityBack")
	check(Identite.page(app) == "fiche", "Retour à la fiche")
	await clic("CreationOutfitOpen")
	check(Identite.page(app) == Identite.TENUE and Identite.payload(app).personnage == choisi, "Retour : surnom et tenue gardés")
	await clic("CreationIdentityNext")
	check(Identite.page(app) == "fiche", "« Valider » revient à la fiche")

## Initiales du club lisibles sur la tenue et sur la casquette.
func initiales(club: Dictionary, contexte: String) -> void:
	var abrege := str(load("res://ui/game_skin.gd").identity(club).get("abbr", "XV"))
	for id in ["CreationPersoCrest", "CreationPersoCapCrest"]:
		var ecu := node(id) as Control
		if ecu == null: continue
		if ecu is TextureRect and ecu.find_children("*", "Label", true, false).is_empty():
			continue
		var l: Label = ecu as Label if ecu is Label else ecu.find_children("*", "Label", true, false)[0] as Label
		check(l.is_visible_in_tree() and l.text == abrege and l.get_theme_font_size("font_size") >= 14, "Initiales %s sur %s (%s, %d px) · %s" % [abrege, id, l.text, l.get_theme_font_size("font_size"), contexte])

## Tenue des quatre écrans à une taille, avec captures v5-ecrans-<écran>-<largeur>.
func quatre_ecrans(contexte: String, captures: bool) -> void:
	for p in ["identite", "visage", "parcours", "fiche", Identite.TENUE]:
		await aller(p)
		check(Identite.page(app) == p, "Écran %s ouvert · %s" % [p, contexte])
		tenue("%s · %s" % [p, contexte])
		if captures: await shot("v5-ecrans-" + p)

## Le conseil « choisis ton club » de Gabi ne s'affiche pas sur « Qui es-tu ? » : il attend la page du club.
func conseil_de_gabi() -> void:
	var guide: Control = load("res://guide/coach_guide.gd").new()
	app.add_child(guide)
	guide.setup(app)
	guide.speech.set_muted(true)
	guide.profile.data.muted = true
	guide.consider_context("Création", app.model, "snapshot", true)
	check(not guide.expanded and "club" not in guide.profile.data.seen, "Conseil du club absent de « Qui es-tu ? »")
	var avant: Variant = app.management_ui.get("creation_step")
	app.management_ui["creation_step"] = "club"
	guide.consider_context("Création", app.model, "snapshot", true)
	check(guide.expanded and guide.current_id == "club", "Conseil du club délivré à la page du club")
	guide.close()
	if avant == null: app.management_ui.erase("creation_step")
	else: app.management_ui["creation_step"] = avant
	app.remove_child(guide)
	guide.queue_free()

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
	check(node("CreationGenre_f") != null and str(etat().genre) == "h" and bool(node("CreationGenre_h").get_meta("choisi", false)) and not bool(node("CreationGenre_f").get_meta("choisi", true)) and node("CreationFacesGrid") == null, "Écran « Identité » : Homme choisi d'emblée, aucune grille de visages")
	check((node("CreationIdentityNext") as Button).disabled, "« Visage » éteint tant que prénom et nom manquent")
	check((node("CreationIdentityMissing") as Label).text == "Il manque ton prénom et ton nom.", "Le bouton éteint dit ce qui manque")
	check(aucune_photo(), "Aucune photo avant le choix : silhouette dans le grand cadre")
	check(fiche() == ["FRANCE", "45 ANS", "", "", "", "", "", ""], "Fiche de départ : nation et âge seulement (%s)" % [fiche()])
	check(node("CreationStadium") != null and node("CreationStadium").is_visible_in_tree(), "Stade en fond")
	conseil_de_gabi()
	# Naissance : flèches d'un an et liste entière de l'année.
	var annee_avant := int(etat().annee)
	await press("CreationBirthYearNext")
	check(int(etat().annee) == annee_avant + 1, "Flèche « › » de l'année : un an de plus")
	await press("CreationBirthYearPrev")
	check(int(etat().annee) == annee_avant, "Flèche « ‹ » de l'année : un an de moins")
	# Club de cœur : cinq écussons, « Aucun », tous les clubs ; la fiche suit.
	var directs: Array = app.root_content.find_children("CreationHeartClub_*", "Button", true, false).filter(func(b: Node) -> bool: return str(b.name).trim_prefix("CreationHeartClub_").is_valid_int())
	check(directs.size() == Identite.CLUBS_DIRECTS and node("CreationHeartClub_none") != null, "Club de cœur : %d écussons et « Aucun » (%d)" % [Identite.CLUBS_DIRECTS, directs.size()])
	var tous := node("CreationHeartClub") as OptionButton
	var jouables: Array = app.pack_manager.creation_catalogue().filter(func(c: Dictionary): return c.get("playable", true))
	var dans_liste := 0
	if tous != null:
		for k in tous.item_count: if not tous.is_item_separator(k): dans_liste += 1
	check(tous != null and dans_liste == jouables.size(), "« Tous les clubs » : chaque club jouable (%d / %d)" % [dans_liste, jouables.size()])
	if not directs.is_empty():
		var premier := int(str(directs[0].name).trim_prefix("CreationHeartClub_"))
		await press(str(directs[0].name))
		check(int(etat().club) == premier and fiche()[2] != "", "Un clic choisit le club de cœur, la fiche l'affiche")
	await press("CreationHeartClub_none")
	check(int(etat().club) == -1 and fiche()[2] == "AUCUN", "« Aucun » : plus de club de cœur")
	# L'écran a été reconstruit : la liste d'avant est libérée (et vaut null), on relit la nouvelle.
	tous = node("CreationHeartClub") as OptionButton
	check(tous != null, "« Tous les clubs » toujours là après « Aucun »")
	if tous != null:
		var ailleurs := -1
		for k in tous.item_count:
			if tous.is_item_separator(k): continue
			if not directs.any(func(b: Node) -> bool: return str(b.name) == "CreationHeartClub_%d" % tous.get_item_id(k)): ailleurs = k; break
		if ailleurs >= 0:
			var id_ailleurs := tous.get_item_id(ailleurs)
			tous.select(ailleurs); tous.item_selected.emit(ailleurs)
			await settle()
			check(int(etat().club) == id_ailleurs and node("CreationHeartClub_%d" % id_ailleurs) != null and bool(node("CreationHeartClub_%d" % id_ailleurs).get_meta("choisi", false)), "Club pris dans la liste : son écusson passe en accès direct, choisi")
		# Club au nom le plus long : entier dans la fiche et sous son écusson, à 1280 comme à 1920.
		var plus_long := -1
		var long_texte := ""
		tous = node("CreationHeartClub") as OptionButton
		for k in tous.item_count:
			if not tous.is_item_separator(k) and tous.get_item_text(k).length() > long_texte.length():
				plus_long = tous.get_item_id(k)
				long_texte = tous.get_item_text(k)
		check(plus_long >= 0, "Club au nom le plus long trouvé (%s)" % long_texte)
		print("CREATION_CLUB_LONG %s" % long_texte)
		if plus_long >= 0:
			Identite._changer(app, "club", plus_long)
			for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
				await taille(format.x, format.y)
				check(fiche()[2] == long_texte.to_upper(), "Fiche : « %s » entier (%s)" % [long_texte, fiche()[2]])
				tenue("%d × %d · club de cœur au nom long" % [format.x, format.y])
				await shot("v5-club-long")
	await press("CreationHeartClub_none")
	check((node("CreationStepFace") as Button).disabled and (node("CreationStepPath") as Button).disabled and (node("CreationStepSheet") as Button).disabled, "Fil : « Visage », « Ton passé » et « Ta fiche » fermés tant que l'identité manque")
	await shot("identite-vide")
	await press("CreationGenre_f")
	await nommer("Camille", "Arrabet")
	check(str(etat().genre) == "f" and not (node("CreationIdentityNext") as Button).disabled, "Genre, prénom et nom : « Visage » s'allume")
	check((node("CreationIdentityMissing") as Label).text.is_empty(), "Plus rien ne manque")
	check((node("CreationIdentityLast") as Label).text == "ARRABET", "Le nom s'affiche en grand à la frappe")
	check(fiche().slice(3) == ["", "", "", "", ""], "Fiche : rien du parcours avant de le choisir")
	check(await press("CreationIdentityNext") and Identite.page(app) == "visage", "« Visage » ouvre l'écran des visages")
	check(visages_affiches().size() == 8 and node("CreationGenre_f") == null and node("CreationTranche_40") == null, "Écran « Visage » : les 8 visages du genre et de l'âge, sans pastilles de genre ni d'âge")
	check((node("CreationIdentityNext") as Button).disabled, "« Parcours » éteint tant qu'aucun visage n'est choisi")
	check(choisis().is_empty() and aucune_photo(), "Écran « Visage » : aucun visage choisi d'office, silhouette dans le grand cadre")
	check(node("CreationIdentityPortrait") != null and node("CreationIdentityCard") != null and node("CreationFaceTools") == null, "Écran « Visage » : grand cadre et fiche à côté, aucun réglage inactif")
	Identite.aller(app, "parcours")
	await settle()
	check(Identite.page(app) == "visage", "Pas de parcours sans visage choisi")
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
	check(node("CreationFaceTools") != null, "Visage choisi : réglages à droite")
	await banque_atelier()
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
	# Parcours ouvert : les valeurs enregistrées par défaut sont présélectionnées et lues dans la fiche (demande du 07/12).
	var choisis_parcours: Array = app.root_content.find_children("CreationPast_*", "Button", true, false).filter(func(b: Node) -> bool: return bool(b.get_meta("choisi", false))).map(func(b: Node) -> String: return str(b.name))
	check(choisis_parcours == ["CreationPast_pro"] and bool(node("CreationJersey_9").get_meta("choisi", false)) and bool(node("CreationDiploma_confirme").get_meta("choisi", false)), "Parcours ouvert : pro, 9 et Confirmé présélectionnés (%s)" % [choisis_parcours])
	check(texte("CreationPastTitle") == "ANCIENNE PRO" and texte("CreationPositionName") == "DEMI DE MÊLÉE", "« Ton passé » ouvert : valeurs par défaut lues (%s)" % texte("CreationPastTitle"))
	var defaut := Identite.payload(app)
	check(defaut.passe == "pro" and defaut.poste == 5 and defaut.diplome == "confirme" and defaut.rugby == "equilibre" and defaut.caractere == "calme", "Sans clic, les valeurs par défaut d'avant partent au moteur (%s)" % JSON.stringify(defaut))
	await press("CreationPast_pro")
	# Terrain : un clic sur le 7, tout le groupe de la 3e ligne s'allume.
	await press("CreationJersey_7")
	var groupe: Array = app.root_content.find_children("CreationJersey_*", "Button", true, false).filter(func(b: Node) -> bool: return bool(b.get_meta("groupe", false))).map(func(b: Node) -> String: return str(b.name).trim_prefix("CreationJersey_"))
	groupe.sort()
	check(int(etat().poste) == 4 and groupe == ["6", "7", "8"] and bool(node("CreationJersey_7").get_meta("choisi", false)), "Terrain : le 7 choisit la 3e ligne, 6-7-8 allumés (%s)" % [groupe])
	var nom_poste_l := node("CreationPositionName") as Label
	check(nom_poste_l != null and nom_poste_l.text == "3E LIGNE" and not node("CreationPositionField").get_global_rect().intersects(nom_poste_l.get_global_rect()), "Nom du poste en tête du terrain, hors des maillots")
	await press("CreationJersey_9")
	await press("CreationDiploma_avance")
	check(str(etat().diplome) == "avance" and choisie("CreationDiploma_avance") and not choisie("CreationDiploma_confirme"), "Un clic choisit le diplôme")
	await press("CreationCharacter_methodique")
	check(not (node("CreationIdentityNext") as Button).disabled, "Fiche complète : « Ta fiche » s'allume")
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		await quatre_ecrans("%d × %d · femme 40-49" % [format.x, format.y], format.x != 2560)
	# Atelier : femme (carré, couleurs, yeux, tenue, accessoires) puis homme (barbe), aux trois tailles.
	var visage_avant := str(etat().visage)
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		await aller("visage")
		etat().reglages = {}
		app._render(false)
		await settle()
		await atelier("%d × %d · femme" % [format.x, format.y], true)
	await atelier_regles()
	etat().reglages = {}
	check(str(etat().visage) == visage_avant, "Atelier : le visage choisi ne change pas")
	await aller("identite")
	# Nationalité au nom long dans « + » à 1280 : nom entier, drapeau à la taille de ceux des pastilles.
	await taille(1280, 720)
	check(node("CreationNation_NZL") != null, "« Nouvelle-Zélande » en pastille")
	var autre := node("CreationNationOther") as OptionButton
	var index_nz := -1
	for k in autre.item_count: if autre.get_item_text(k) == "ÉTATS-UNIS": index_nz = k
	check(index_nz > 0, "« États-Unis » dans « + » à 1280")
	if index_nz > 0:
		autre.select(index_nz); autre.item_selected.emit(index_nz)
		await settle(12)
		autre = node("CreationNationOther") as OptionButton
		var police := autre.get_theme_font("font")
		var texte_l := police.get_string_size("ÉTATS-UNIS", HORIZONTAL_ALIGNMENT_LEFT, -1, autre.get_theme_font_size("font_size")).x
		check(str(etat().nation) == "USA" and autre.get_item_text(autre.selected) == "ÉTATS-UNIS" and bool(autre.get_meta("choisi", false)), "« + » choisit les États-Unis, affichés choisis en capitales comme les pastilles")
		check(autre.size.x >= texte_l + autre.get_theme_constant("icon_max_width"), "« États-Unis » entier à 1280 (%d px pour %d)" % [roundi(autre.size.x), roundi(texte_l)])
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
	check(node("CreationFaceTools") == null and node("CreationIdentityCard") != null, "Photo importée : pas de réglages, la fiche reste")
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
	check(fiche()[3] == "ANCIENNE PRO" and fiche()[4] in ["DEMI DE MÊLÉE · 9", "MÊLÉE · 9"] and not "" in fiche().slice(5), "Retour : passé et ancien poste restent dans la fiche, en entier (%s)" % [fiche()])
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
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		etat().reglages = {}
		app._render(false)
		await settle()
		await atelier("%d × %d · homme" % [format.x, format.y], false)
	etat().reglages = {}
	await taille(1920, 1080)
	await press("CreationFace_manager-h31")
	for cat in ["barbe", "tenue"]: await press("CreationFaceCategory_" + cat); await shot("atelier-homme-" + cat)
	await press("CreationFace_manager-h29")
	await aller("parcours")
	await press("CreationPast_international")
	await press("CreationJersey_1")
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(format.x, format.y)
		await quatre_ecrans("%d × %d · homme 60-69" % [format.x, format.y], false)
	await accords()
	# Retour à la manager et création réelle, en avançant écran par écran.
	await taille(1920, 1080)
	await aller("identite")
	await press("CreationGenre_f")
	await naitre(45)
	check(await press("CreationIdentityNext"), "Identité → Visage")
	await press("CreationFace_manager-f15")
	etat().reglages = {}
	await press("CreationFaceCategory_tenue")
	await press("CreationFaceSetting_tenue_vert")
	await press("CreationFaceCategory_accessoires")
	await press("CreationFaceSetting_micro_true")
	var regles := {"tenue": "vert", "micro": true}
	check(Identite.reglages(etat(), "manager-f15") == regles, "Réglages retenus (%s)" % JSON.stringify(Identite.reglages(etat(), "manager-f15")))
	check(await press("CreationIdentityNext"), "Visage → Parcours")
	await press("CreationPast_pro")
	await press("CreationJersey_9")
	var attendu := Identite.payload(app)
	check(not attendu.is_empty() and attendu.genre == "f" and attendu.visage == {"type": "banque", "id": "manager-f15", "reglages": regles} and not attendu.has("personnage"), "Identité prête à partir, sans « personnage » (%s)" % JSON.stringify(attendu))
	await ta_fiche()
	await personnage()
	Perso.perso(etat()).surnom = "La Stratège"
	app._render(false)
	await settle()
	attendu = Identite.payload(app)
	check(attendu.get("personnage", {}).get("surnom") == "La Stratège", "Personnage prêt à partir (%s)" % JSON.stringify(attendu.get("personnage")))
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
		check(identite is Dictionary and identite.visage.get("reglages") == regles, "Réglages du visage enregistrés dans la carrière (%s)" % JSON.stringify(identite))
		check(identite is Dictionary and identite.get("personnage") == attendu.personnage, "Personnage enregistré dans la carrière (%s / %s)" % [JSON.stringify(identite.get("personnage") if identite is Dictionary else null), JSON.stringify(attendu.personnage)])
		var tex := Visage.texture(app.model)
		check(tex != null and tex != Visage.banque("manager-f15"), "Visage composé résolu depuis la carrière")
		await Flow.settle_club_meetings(app, self, check)
		app.management_ui[app.Immersive.ClubCanvas.KEY] = "organigramme"
		app._navigate("Club")
		await settle(12)
		var fin := Time.get_ticks_msec() + 5000
		while node("OrgaManager") == null and Time.get_ticks_msec() < fin: await process_frame
		var manager := node("OrgaManager")
		var visage := manager.find_child("OrgaManagerVisage", true, false) as Control if manager != null else null
		check(visage != null, "Organigramme : le visage choisi au nœud « Manager »")
		var mots: Array = manager.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text) if manager != null else []
		check(mots.has("MANAGER") and mots.has("C. Arrabet"), "Organigramme : le nom du manager sous son visage (%s)" % [mots])
		if visage != null: check(manager.get_global_rect().grow(1).encloses(visage.get_global_rect()), "Organigramme : le visage tient dans son anneau (%s / %s)" % [visage.get_global_rect(), manager.get_global_rect()])
		var surnom_l := manager.find_child("OrgaManagerSurnom", true, false) as Label if manager != null else null
		check(surnom_l != null and surnom_l.text == "« La Stratège »", "Organigramme : le surnom sous le nom (%s)" % [mots])
		if surnom_l != null:
			for autre_n: Control in app.root_content.find_children("Orga*", "BaseButton", true, false):
				if autre_n != manager and autre_n.is_visible_in_tree(): check(not autre_n.get_global_rect().intersects(surnom_l.get_global_rect()), "Organigramme : le surnom ne passe pas sur %s" % autre_n.name)
		await shot("organigramme-manager")
	print("CREATION_IDENTITE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
