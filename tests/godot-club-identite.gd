extends SceneTree
## Écran « Ton club · Identité » (ui/immersive08/creation_club_identite.gd, cadre creation_club.gd) :
## - aucune entrée de la création n'y mène ; à 1280 × 720, 1920 × 1080 et 2560 × 1440 : sans défilement de page (seule la
##   liste des clubs défile), sans coupe ni chevauchement, textes d'au moins 14 px ;
## - frappe au clavier et clics réels : champs, couleurs, pays, division, club remplacé, Au hasard, onglets, liens,
##   « Fonder » et « ← Club » ; le blason suit le nom, le sigle, l'année et les couleurs ;
## - « Fonder » forme le champ `clubCree` du contrat (toutes les clés, aucune autre) ; nom ou stade d'un autre club refusé.
## Imprime CLUB_IDENTITE {checks, failures} et CLUB_CREE {champ, clubs} (contrôlé par le moteur s'il est présent).
## Captures (rendu graphique) : CD_CLUB_CAPTURES=<dossier> (+ CD_CLUB_TAILLE=1920x1080|2560x1440 ; sans taille : 1280x720).
const Cadre = preload("res://ui/immersive08/creation_club.gd")
const Onglet = preload("res://ui/immersive08/creation_club_identite.gd")
const Entry = preload("res://ui/entry_screens.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const CLES := ["clubId", "nom", "sigle", "ville", "surnom", "annee", "stade", "color", "color2", "blason", "maillots"]
const SAISIE := [["nom", "Morvelle XV"], ["sigle", "mxv"], ["ville", "Morvelle"], ["annee", "1907"], ["surnom", "Les Corsaires"], ["stade", "Stade des Ormeaux"]]

var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_CLUB_CAPTURES")
var taille := Vector2i(1280, 720)
var champ_final := {}

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func graphique() -> bool:
	return DisplayServer.get_name() != "headless"

func settle(frames := 6) -> void:
	if graphique(): await create_timer(.15).timeout
	for frame in frames: await process_frame
	var until := Time.get_ticks_msec() + 60000
	while app != null and app.waiting and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame
	if graphique(): await RenderingServer.frame_post_draw

func node(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control if is_instance_valid(app.root_content) else null

func etat() -> Dictionary:
	return app.management_ui.get("club_cree", {})

func souris(point: Vector2) -> void:
	for appui in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = appui
		ev.position = point
		ev.global_position = point
		root.push_input(ev)
		await process_frame

func clic(nom: String) -> bool:
	var b := node(nom)
	if b == null or not b.is_visible_in_tree():
		check(false, "Bouton « %s » visible" % nom)
		return false
	await souris(b.get_global_rect().get_center())
	await settle()
	return true

## Saisie au clavier, après un clic réel dans le champ.
func taper(nom: String, texte: String) -> void:
	if not await clic(nom): return
	var champ := node(nom) as LineEdit
	champ.select_all()
	for lettre in texte:
		for appui in [true, false]:
			var ev := InputEventKey.new()
			ev.pressed = appui
			ev.unicode = lettre.unicode_at(0)
			ev.keycode = OS.find_keycode_from_string(lettre.to_upper())
			root.push_input(ev)
		await process_frame
	await settle()

func ouvrir() -> void:
	app.management_ui[Entry.CREATION_STEP] = "club_cree"
	app._navigate("Création")
	await settle(10)

func fonder_actif() -> bool:
	var b := node("ClubCreeFonder") as Button
	return b != null and not b.disabled

# ---------------------------------------------------------------- mise en page

## Écusson existant (initiales de 11 px au moins, charte des blasons) ou portrait de Gabi découpé dans son médaillon.
func dans_ecusson(c: Control) -> bool:
	var n: Node = c
	while n != null and n != app.root_content:
		if str(n.name).begins_with("ClubCrest") or (n.get_script() != null and n is TextureRect and n.has_method("set_context")): return true
		n = n.get_parent()
	return false

func mise_en_page(contexte: String) -> void:
	var scroll := app.entry_scroll as ScrollContainer
	check(scroll != null and not scroll.get_v_scroll_bar().visible, "Page sans défilement · " + contexte)
	var vue := root.get_visible_rect().grow(1)
	var panneaux: Array[Control] = []
	for nom in ["ClubCreeForm", "ClubCreeClubs", "ClubCreeApercu", "ClubCreeGabi", "ClubCreePied"]:
		var p := node(nom)
		check(p != null and p.is_visible_in_tree(), "%s présent · %s" % [nom, contexte])
		if p == null: return
		check(vue.encloses(p.get_global_rect()), "%s entier %s · %s" % [nom, str(p.get_global_rect()), contexte])
		var voulu := p.get_combined_minimum_size()
		check(p.size.x + 1 >= voulu.x and p.size.y + 1 >= voulu.y, "%s sans débord (%s pour %s) · %s" % [nom, str(voulu.round()), str(p.size.round()), contexte])
		panneaux.append(p)
	for i in panneaux.size():
		for j in range(i + 1, panneaux.size()):
			check(not panneaux[i].get_global_rect().grow(-1).intersects(panneaux[j].get_global_rect().grow(-1)), "%s %s et %s %s sans chevauchement · %s" % [panneaux[i].name, str(panneaux[i].get_global_rect()), panneaux[j].name, str(panneaux[j].get_global_rect()), contexte])
	var gauche := node("ClubCreeGauche")
	var droite := node("ClubCreeApercu")
	var u: float = (node("CarnetCreation") as Container).get("u")
	var blocs: Array = [node("ClubCreeForm"), node("ClubCreeClubs")]
	for p: Control in blocs:
		check(p.get_combined_minimum_size().x <= 60.3 * u + 1, "%s dans sa colonne (%d pour %d) · %s" % [p.name, roundi(p.get_combined_minimum_size().x), roundi(60.3 * u), contexte])
	check(gauche != null and gauche.get_global_rect().end.y <= (node("ClubCreePied")).get_global_rect().position.y + 1, "Colonne gauche au-dessus du pied · " + contexte)
	check(droite.get_global_rect().end.y <= (node("ClubCreePied")).get_global_rect().position.y + 1, "Aperçu au-dessus du pied · " + contexte)
	var defile := node("ClubCreeListe") as ScrollContainer
	check(defile != null and defile.size.y >= 4 * 30, "Au moins quatre clubs visibles · " + contexte)
	for n: Node in app.root_content.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		var dans_liste := defile != null and defile.is_ancestor_of(c)
		var zone: Control = null
		for p in panneaux:
			if p == c or p.is_ancestor_of(c): zone = p
		if zone == null or dans_ecusson(c): continue
		var r := c.get_global_rect()
		if c is BaseButton or c is LineEdit or c is Label or c is TextureRect:
			check(r.position.x >= zone.get_global_rect().position.x - 1 and r.end.x <= zone.get_global_rect().end.x + 1, "« %s » dans la largeur de %s · %s" % [c.name, zone.name, contexte])
			if not dans_liste: check(r.position.y >= zone.get_global_rect().position.y - 1 and r.end.y <= zone.get_global_rect().end.y + 1, "« %s » dans la hauteur de %s · %s" % [c.name, zone.name, contexte])
		if c is Label:
			var l := c as Label
			var corps := l.get_theme_font_size("font_size")
			check(corps >= 14, "Texte d'au moins 14 px « %s » (%d) · %s" % [l.text, corps, contexte])
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
				check(large <= l.size.x + 1.5, "Texte non coupé « %s » (%d pour %d) · %s" % [l.text, roundi(large), roundi(l.size.x), contexte])
		if c is Button and not (c as Button).text.is_empty():
			check(c.size.x + 1 >= c.get_combined_minimum_size().x, "Bouton entier « %s » · %s" % [(c as Button).text, contexte])
		if c is LineEdit: champ_entier(c as LineEdit, contexte)

## Le texte tient entre les marges du champ (sinon sa première ou dernière lettre est coupée).
func champ_entier(e: LineEdit, contexte: String) -> void:
	var large := e.get_theme_font("font").get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.get_theme_font_size("font_size")).x
	var boite := e.get_theme_stylebox("normal")
	var place := e.size.x - boite.get_margin(SIDE_LEFT) - boite.get_margin(SIDE_RIGHT)
	check(large <= place + .5, "Champ « %s » lisible en entier (%d pour %d) · %s" % [e.text, roundi(large), roundi(place), contexte])

## Chaque division et chaque consigne du conseil, avec un rival au nom long : la rangée du bas ne coupe rien.
func repris_entier(contexte: String) -> void:
	var garde := int(etat().clubId)
	var vus := {}
	for c: Dictionary in Cadre.clubs(app):
		var cle := "%s|%s" % [c.get("division", ""), c.get("goal", "")]
		if vus.has(cle): continue
		vus[cle] = true
		etat().clubId = int(c.id)
		app.management_ui[Kit.PREVIEW_CACHE] = {"club": int(c.id), "rivals": [{"id": -1, "name": "Clermont-Ferrand Volcans XV"}]}
		Onglet._apercu(app, node("CarnetCreation"), node("ClubCreeApercu"))
		await settle(3)
		var droite := node("ClubCreeApercu")
		var rang := node("ClubCreeRepris")
		var voulu := droite.get_combined_minimum_size()
		check(droite.size.x + 1 >= voulu.x and droite.size.y + 1 >= voulu.y and droite.get_global_rect().grow(1).encloses(rang.get_global_rect()), "Rangée du bas dans sa colonne (%s pour %s) %s · %s" % [str(voulu.round()), str(droite.size.round()), cle, contexte])
		for n: Node in rang.find_children("*", "Label", true, false):
			var l := n as Label
			var mots: PackedStringArray = l.text.split(" ") if l.autowrap_mode != TextServer.AUTOWRAP_OFF else PackedStringArray([l.text])
			for m in mots:
				var large := l.get_theme_font("font").get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				check(large <= l.size.x + 1.5, "Rangée du bas, « %s » entier (%d pour %d) %s · %s" % [l.text, roundi(large), roundi(l.size.x), cle, contexte])
			check(l.get_line_count() <= 2 and l.get_visible_line_count() == l.get_line_count(), "Rangée du bas, « %s » sur deux lignes au plus (%d sur %d) %s · %s" % [l.text, l.get_visible_line_count(), l.get_line_count(), cle, contexte])
	check(vus.size() >= 8, "Divisions et consignes parcourues (%d) · %s" % [vus.size(), contexte])
	etat().clubId = garde
	app.management_ui.erase(Kit.PREVIEW_CACHE)
	app.management_ui.erase(Kit.PREVIEW_REQUESTED)

## Une frappe juste après le choix d'un club : l'aperçu arrive sans refaire le formulaire.
func frappe_pendant_apercu(club: Dictionary, contexte: String) -> void:
	app.management_ui.erase(Kit.PREVIEW_CACHE)
	app.management_ui.erase(Kit.PREVIEW_REQUESTED)
	Onglet.choisir_club(app, node("CarnetCreation"), int(club.id))
	# Le focus repris par la page refaite est posé à l'image suivante : le joueur clique ensuite dans le champ.
	await process_frame
	check(Kit.preview(app, int(club.id)).is_empty(), "Frappe avant l'arrivée de l'aperçu · " + contexte)
	var saisie := node("ClubCreeId_nom") as LineEdit
	saisie.grab_focus()
	var avant := saisie.get_instance_id()
	var until := Time.get_ticks_msec() + 60000
	while Kit.preview(app, int(club.id)).is_empty() and Time.get_ticks_msec() < until: await process_frame
	check(not Kit.preview(app, int(club.id)).is_empty(), "Aperçu du moteur reçu · " + contexte)
	var apres := node("ClubCreeId_nom") as LineEdit
	check(apres != null and apres.get_instance_id() == avant and apres.has_focus(), "L'aperçu ne reprend pas le champ en cours de frappe (champ refait : %s, focus : %s) · %s" % [str(apres == null or apres.get_instance_id() != avant), str(root.gui_get_focus_owner().name if root.gui_get_focus_owner() != null else "aucun"), contexte])
	await settle(6)

func shot(nom: String) -> void:
	if capture_dir.is_empty() or not graphique(): return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	await settle(10)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%d.png" % [nom, taille.x])) == OK, "Capture " + nom)

# ---------------------------------------------------------------- parcours

func sans_entree() -> void:
	Entry.begin_creation(app)
	await settle(10)
	check(node("CarnetCreation") != null and node("ClubCreeForm") == null, "Création ouverte sur le choix du club")
	var entrees: Array = app.root_content.find_children("*", "BaseButton", true, false).filter(func(b: Node): return b is Button and "créer" in (b as Button).text.to_lower() and "club" in (b as Button).text.to_lower())
	check(entrees.is_empty(), "Aucune entrée « Créer mon club » dans la création")
	check(not Onglet.recevoir_apercu(app), "Sur « Choisir son club », l'aperçu reçu redessine toute la page (Président, Rivaux)")

func ecran(format: Vector2i) -> void:
	var contexte := "%d × %d" % [format.x, format.y]
	root.size = format
	if graphique(): DisplayServer.window_set_size(format)
	await create_timer(.2).timeout
	for k in ["club_cree", Entry.CREATION_SELECTION]: app.management_ui.erase(k)
	await ouvrir()
	check(node("CreationTopbar") != null and node("ClubCreeForm") != null and node("ClubCreeOnglet_identite") != null, "Écran monté avec la barre de la création · " + contexte)
	check(not fonder_actif() and Cadre.payload(app).is_empty(), "Rien à fonder avant la saisie · " + contexte)
	mise_en_page(contexte + " · vide")
	await shot("identite-vide")
	for s: Array in SAISIE:
		await taper("ClubCreeId_" + s[0], s[1])
		var attendu: String = str(s[1]).to_upper() if s[0] == "sigle" else s[1]
		check(str(etat().get(s[0], "")) == attendu, "Frappe %s = %s (%s) · %s" % [s[0], attendu, str(etat().get(s[0])), contexte])
	var b: Dictionary = etat().brouillon
	check(b.ruban == "Morvelle XV" and b.initiales == "MXV" and b.annee == "1907" and b.inscription == "ruban_annee", "Le blason suit le nom, le sigle et l'année · %s · %s" % [str(b), contexte])
	check((node("ClubCreeNom") as Label).text == "MORVELLE XV", "L'aperçu suit la frappe · " + contexte)
	for c: Array in [["ClubCreeId_color_13264d", "color", "#13264d"], ["ClubCreeId_color2_1d7a3c", "color2", "#1d7a3c"], ["ClubCreeId_color2_c8202f", "color2", "#c8202f"]]:
		if await clic(c[0]): check(etat().get(c[1]) == c[2] and etat().brouillon.get("c1" if c[1] == "color" else "c2") == c[2], "Couleur %s, blason compris · %s" % [c[2], contexte])
	check(not fonder_actif(), "Pas de « Fonder » sans club remplacé · " + contexte)
	# Pays et divisions.
	for pays: String in ["GB", "JP", "international", "FR"]:
		if not await clic("ClubCreePays_" + pays): continue
		var rangees := Onglet.liste(app)
		check(etat().pays == pays and not rangees.is_empty() and rangees.all(func(c: Dictionary): return Entry._creation_country(c) == pays), "Liste du pays %s · %s" % [pays, contexte])
		mise_en_page(contexte + " · " + pays)
		if pays != "FR": await shot("identite-" + pays.to_lower())
	if await clic("ClubCreeDivision_accession"):
		check(Onglet.liste(app).all(func(c: Dictionary): return c.division == "accession"), "Division Accession seule · " + contexte)
	# Club remplacé, au clic sur sa ligne.
	var choix := Onglet.liste(app)
	await frappe_pendant_apercu(choix[mini(4, choix.size() - 1)], contexte)
	var cible: Dictionary = choix[mini(2, choix.size() - 1)]
	if await clic("ClubCreeClub_%d" % int(cible.id)):
		check(int(etat().clubId) == int(cible.id) and node("ClubCreeClub_%d" % int(cible.id)).get_meta("choisi"), "Club choisi et marqué · " + contexte)
	var until := Time.get_ticks_msec() + 60000
	while Kit.preview(app, int(cible.id)).is_empty() and Time.get_ticks_msec() < until: await process_frame
	await settle(10)
	var rivaux: Array = Kit.preview(app, int(cible.id)).get("rivals", [])
	var rival := node("ClubCreeRepris_rival")
	check(rival != null and (rivaux.is_empty() or (rival.find_child("Valeur", true, false) as Label).text != "—"), "Rival repris de l'aperçu du moteur · " + contexte)
	check((node("ClubCreeRepris_effectif").find_child("Valeur", true, false) as Label).text.is_valid_int(), "Effectif repris · " + contexte)
	check(str(etat().nom) == "Morvelle XV" and (node("ClubCreeId_nom") as LineEdit).text == "Morvelle XV", "La saisie reste après le choix du club · " + contexte)
	check(fonder_actif() and (node("ClubCreeFonder") as Button).text == "FONDER MORVELLE XV  →", "« Fonder Morvelle XV » actif · " + contexte)
	mise_en_page(contexte + " · rempli")
	await shot("identite")
	# Contrat « club créé ».
	var champ := Cadre.payload(app)
	var cles := champ.keys()
	cles.sort()
	var attendues := CLES.duplicate()
	attendues.sort()
	check(cles == attendues, "Toutes les clés du contrat, aucune autre : %s · %s" % [str(cles), contexte])
	check(champ.get("clubId") == int(cible.id) and champ.get("sigle") == "MXV" and champ.get("annee") == 1907 and champ.blason.annee == 1907 and champ.blason.initiales == "MXV" and champ.blason.etoiles is int, "Valeurs du contrat : %s · %s" % [str(champ), contexte])
	check(champ.maillots.keys().size() == 5 and champ.maillots.domicile.keys().size() == 9 and champ.maillots.domicile.c1 == "#13264d", "Maillots de départ aux couleurs du club · " + contexte)
	champ_final = champ
	# Nom et stade d'un autre club refusés (comme le moteur).
	var autre: Dictionary = choix[0] if int(choix[0].id) != int(cible.id) else choix[1]
	for essai: Array in [["nom", str(autre.name), "Morvelle XV"], ["stade", str(autre.stadium), "Stade des Ormeaux"], ["annee", "1700", "1907"], ["sigle", "M", "MXV"]]:
		await taper("ClubCreeId_" + essai[0], essai[1])
		check(Cadre.payload(app).is_empty() and not fonder_actif(), "%s « %s » refusé · %s" % [essai[0], essai[1], contexte])
		await taper("ClubCreeId_" + essai[0], essai[2])
		check(fonder_actif(), "%s corrigé · %s" % [essai[0], contexte])
	check(etat().brouillon.ruban == "Morvelle XV", "Le ruban a suivi les corrections du nom · " + contexte)
	# Le nom court le plus large.
	await taper("ClubCreeId_sigle", "wwww")
	champ_entier(node("ClubCreeId_sigle") as LineEdit, contexte + " · WWWW")
	await taper("ClubCreeId_sigle", "MXV")
	await repris_entier(contexte)
	Cadre.rafraichir(app, node("CarnetCreation"))
	await settle()
	# Onglets et liens.
	if await clic("ClubCreeOnglet_blason"):
		check(node("ClubCreeChoix") != null and node("ClubCreeForm") == null, "Onglet Blason ouvert · " + contexte)
		await clic("ClubCreeForme_moderne")
		await clic("ClubCreePartition_chevron")
		await clic("ClubCreeContour_double")
	if await clic("ClubCreeOnglet_identite"): check(node("ClubCreeForm") != null and etat().brouillon.forme == "moderne", "Retour à l'identité, blason gardé · " + contexte)
	if await clic("ClubCreeVersBlason"): check(node("ClubCreeChoix") != null, "Lien « Blason → » · " + contexte)
	if await clic("ClubCreeForme_rond"):
		if await clic("ClubCreeAnnuler"): check(node("ClubCreeForm") != null and etat().brouillon.forme == "moderne", "« Annuler » : blason d'avant et retour à l'identité · " + contexte)
	check((node("ClubCreeOnglet_maillots") as Button).disabled != Cadre.ouvert("maillots"), "Onglet Maillots selon son module · " + contexte)
	mise_en_page(contexte + " · blason refait")
	await shot("identite-blason")
	# Fonder.
	if await clic("ClubCreeFonder"):
		check(etat().get("fonde") is Dictionary and etat().fonde == Cadre.payload(app), "« Fonder » forme le champ clubCree · " + contexte)
		check((node("ClubCreeFonder") as Button).disabled, "« Fonder » une seule fois · " + contexte)
	# Au hasard : couleurs et club.
	var avant := [etat().color, etat().color2, etat().clubId]
	if await clic("ClubCreeHasard"):
		check([etat().color, etat().color2, etat().clubId] != avant and Onglet.liste(app).any(func(c: Dictionary): return int(c.id) == int(etat().clubId)), "Au hasard : couleurs et club de la liste · " + contexte)
		check(etat().brouillon.c1 == etat().color and etat().brouillon.forme == "moderne" and not etat().has("fonde"), "Le blason prend les couleurs, sa forme reste · " + contexte)
	mise_en_page(contexte + " · au hasard")
	await shot("identite-hasard")
	# Les noms les plus longs acceptés.
	await taper("ClubCreeId_nom", "Association Sportive de Morvelle")
	await taper("ClubCreeId_ville", "Saint-Pierre-de-la-Haute-Morvel")
	await taper("ClubCreeId_stade", "Stade Municipal des Ormeaux du Grand Val")
	mise_en_page_longue(contexte + " · noms longs")
	await shot("identite-long")
	if await clic("ClubCreeRetour"):
		check(node("ClubCreeForm") == null and str(app.management_ui.get(Entry.CREATION_STEP)) == "club" and node("CarnetCreation") != null, "« ← Club » revient au choix du club · " + contexte)
	await ouvrir()
	check((node("ClubCreeId_nom") as LineEdit).text == "Association Sportive de Morvelle", "Club en cours gardé au retour · " + contexte)

## Textes au maximum : les panneaux ne débordent pas (les noms trop longs sont réduits ou finissent par « … »).
func mise_en_page_longue(contexte: String) -> void:
	var vue := root.get_visible_rect().grow(1)
	for nom in ["ClubCreeForm", "ClubCreeClubs", "ClubCreeApercu", "ClubCreePied", "ClubCreeGabi"]:
		var p := node(nom)
		check(p != null and vue.encloses(p.get_global_rect()) and p.size.x + 1 >= p.get_combined_minimum_size().x and p.size.y + 1 >= p.get_combined_minimum_size().y, "%s tient · %s" % [nom, contexte])
	check(not node("ClubCreeGabi").get_global_rect().intersects(node("ClubCreePied").get_global_rect()), "Gabi et boutons séparés · " + contexte)

func run() -> void:
	var demande := OS.get_environment("CD_CLUB_TAILLE")
	if "x" in demande: taille = Vector2i(int(demande.get_slice("x", 0)), int(demande.get_slice("x", 1)))
	root.size = taille
	if graphique(): DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(not app.model.is_empty(), "Application et catalogue réels prêts")
	await sans_entree()
	for format: Vector2i in ([taille] if not capture_dir.is_empty() else [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]):
		await ecran(format)
	var clubs: Array = app.pack_manager.creation_catalogue().map(func(c: Dictionary): return {"id": int(c.id), "name": c.name, "stadium": c.get("stadium", "")})
	print("CLUB_CREE ", JSON.stringify({"champ": champ_final, "clubs": clubs}))
	print("CLUB_IDENTITE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.queue_free()
	app = null
	await settle()
	quit(0 if failures.is_empty() else 1)
