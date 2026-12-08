extends SceneTree
## Blason d'un club créé (ui/blason.gd) et écran « Ton club · Blason » (ui/immersive08/creation_blason.gd) :
## - chaque forme, partition, emblème, inscription, contour, nombre d'étoiles et chacune des 21 teintes se dessine sans
##   erreur, en grand (256 px) comme en petit (18 px, simplifié : ni ruban, ni année, ni initiales) ; les lettres du
##   ruban, de l'année et des initiales sont bien des tracés ;
## - clubs existants inchangés : aucun club du catalogue n'a la clé `blason`, et crest(), l'écusson recoloré, la texture
##   des surfaces 3D et les disques des centres gardent leur dessin d'avant ; un club qui porte `blason` passe partout par
##   le nouveau dessin ;
## - écran à 1280 × 720, 1920 × 1080 et 2560 × 1440 : sans défilement, panneaux entiers et sans chevauchement, clics
##   réels (souris) sur forme, partition, couleur, emblème, inscription, contour, étoiles, Au hasard, Annuler, Valider
##   (qui reviennent à l'onglet Identité, tests/godot-club-identite.gd).
## Imprime une ligne BLASON {checks, failures}. Captures (rendu graphique) : CD_BLASON_CAPTURES=<dossier>
## (+ CD_BLASON_TAILLE=1920x1080|2560x1440 ; sans taille : 1280x720).
const Blason = preload("res://ui/blason.gd")
const Ecran = preload("res://ui/immersive08/creation_blason.gd")
const G = preload("res://ui/game_skin.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Centre = preload("res://ui/immersive08/centre_visuel.gd")
const Pieces = preload("res://ui/immersive08/centre_compact_pieces.gd")
const MORVELLE := {"forme": "moderne", "partition": "chevron", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "embleme": "ballon",
	"inscription": "ruban_annee", "contour": "double", "etoiles": 2, "ruban": "Morvelle XV", "initiales": "MXV", "annee": "1907"}

var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_BLASON_CAPTURES")
var taille := Vector2i(1280, 720)

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.15).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func graphique() -> bool:
	return DisplayServer.get_name() != "headless"

# ---------------------------------------------------------------- dessin

func opaques(image: Image) -> int:
	var n := 0
	var pas := maxi(1, image.get_width() / 24)
	for y in range(0, image.get_height(), pas):
		for x in range(0, image.get_width(), pas):
			if image.get_pixel(x, y).a > .5: n += 1
	return n

func dessin(b: Dictionary, hauteur: int, contexte: String) -> Image:
	var source := Blason.svg(b, hauteur)
	var image := Image.new()
	var ok := image.load_svg_from_string(source, 1.0) == OK
	check(ok, "SVG lisible · " + contexte)
	if not ok: return null
	check(image.get_height() == hauteur and opaques(image) > 10, "Blason dessiné (%d × %d) · %s" % [image.get_width(), image.get_height(), contexte])
	return image

func toutes_les_valeurs() -> void:
	var vus := 0
	for cle: String in ["forme", "partition", "embleme", "inscription", "contour"]:
		var liste: Array = {"forme": Blason.FORMES, "partition": Blason.PARTITIONS, "embleme": Blason.EMBLEMES, "inscription": Blason.INSCRIPTIONS, "contour": Blason.CONTOURS}[cle]
		for v: String in Blason.cles(liste):
			for h in [18, 256]:
				var b := MORVELLE.duplicate()
				b[cle] = v
				dessin(b, h, "%s=%s à %d px" % [cle, v, h])
				vus += 1
	for n in 4:
		var b := MORVELLE.duplicate()
		b.etoiles = n
		dessin(b, 256, "%d étoiles" % n)
	for t: Array in Blason.PALETTE:
		for c: String in ["c1", "c2", "c3"]:
			var b := MORVELLE.duplicate()
			b[c] = t[1]
			dessin(b, 96, "%s=%s" % [c, t[0]])
	check(vus == (10 + 16 + 16 + 5 + 4) * 2, "Toutes les valeurs parcourues (%d)" % vus)
	# Lettres en tracés : ruban, année, initiales, emblème « lettres » ; rien de tout cela en petit.
	var grand := Blason.svg(MORVELLE, 256)
	check(grand.count('<path transform="translate(') >= "MORVELLEXV1907".length(), "Ruban et année en lettres tracées")
	check(not "<text" in grand and not "filter" in grand and not "textPath" in grand, "Ni texte, ni filtre dans le SVG (ThorVG)")
	var petit := Blason.svg(MORVELLE, 18)
	check(not '<path transform="translate(' in petit and not "Q100 238" in petit, "En petit : ni ruban ni lettres")
	var lettres := MORVELLE.duplicate()
	lettres.embleme = "lettres"
	lettres.inscription = "initiales"
	check(Blason.svg(lettres, 256).count('<path transform="translate(') >= 6, "Initiales et emblème « lettres » tracés")
	# Valeurs inconnues ou manquantes : blason de départ, jamais d'erreur.
	var vide := Blason.normaliser({})
	check(vide.forme == "classique" and vide.etoiles == 0 and vide.c1 == Blason.DEFAUT.c1, "Blason vide normalisé")
	var faux := Blason.normaliser({"forme": "zzz", "c1": "rouge", "etoiles": "9", "ruban": "x".repeat(80)})
	check(faux.forme == "classique" and faux.c1 == Blason.DEFAUT.c1 and faux.etoiles == 3 and faux.ruban.length() == 32, "Valeurs fausses bornées")
	corrections()
	# Cache : même blason, même texture.
	check(Blason.texture(MORVELLE, 40) == Blason.texture(MORVELLE.duplicate(), 40), "Texture en cache")
	# Planche des blasons (captures) : toutes les formes, partitions et emblèmes, et la lisibilité à 18 px.
	if not capture_dir.is_empty(): planches()

## Ruban entier jusqu'à 32 signes, pas de bande sans texte ; un blason créé tient dans le bandeau de match et ne reprend
## pas les photos du club remplacé.
func corrections() -> void:
	var long := MORVELLE.duplicate()
	long.inscription = "ruban"
	long.ruban = "Association Sportive de Morvelle"
	check(Blason.normaliser(long).ruban == long.ruban and Blason.svg(long, 256).count('<path transform="translate(') >= long.ruban.replace(" ", "").length(), "Ruban de 32 signes écrit en entier")
	var sans := MORVELLE.duplicate()
	sans.ruban = ""
	sans.inscription = "ruban"
	check(not "Q100 238" in Blason.svg(sans, 256), "Sans texte : pas de ruban")
	sans.inscription = "ruban_annee"
	var svg := Blason.svg(sans, 256)
	check(not "Q100 238" in svg and svg.count('<path transform="translate(') >= 4, "Sans texte : l'année reste")
	var plaques: Control = load("res://ui/contextual/live_view.gd").new()
	for essai: Array in [[{"id": 5, "name": "Morvelle XV", "presentation": {"id": 5, "name": "Morvelle XV", "blason": MORVELLE}}, 56], [{"id": 5, "name": "Morvelle XV", "color": "#13264d"}, 84]]:
		var case: Control = plaques.ecusson_club(essai[0], 56)
		var dedans := case.get_child(0) as Control
		check(dedans != null and is_equal_approx(dedans.size.x, float(essai[1])) and is_equal_approx(case.custom_minimum_size.x, 56.0), "Écusson du bandeau à %d px dans sa case de 56 (%s)" % [essai[1], str(dedans.size if dedans != null else null)])
		case.free()
	plaques.free()
	# « stadium.png » porte le nom d'un stade peint sur sa tribune : jamais pour un club créé.
	for kind: Array in [["city", "club-forest.png"], ["stadium", "entry-ground.png"]]:
		var neutre: Texture2D = G._territory_texture({"id": 5, "blason": MORVELLE}, kind[0], true)
		check(neutre != null and neutre.resource_path.ends_with(str(kind[1])), "Club créé : visuel neutre (%s)" % kind[0])
		check(G._territory_texture({"id": 5, "blason": MORVELLE}, kind[0], false) == null, "Club créé : aucune photo propre (%s)" % kind[0])
		check(G._territory_texture({"id": 5}, kind[0], true) is AtlasTexture, "Club existant : sa photo (%s)" % kind[0])

func planches() -> void:
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var planche := Image.create(16 * 120, 4 * 160 + 3 * 40, false, Image.FORMAT_RGBA8)
	planche.fill(Color("0f1718"))
	var rangs := [["forme", Blason.cles(Blason.FORMES)], ["partition", Blason.cles(Blason.PARTITIONS)], ["embleme", Blason.cles(Blason.EMBLEMES)], ["inscription", Blason.cles(Blason.INSCRIPTIONS) + Blason.cles(Blason.CONTOURS)]]
	for r in rangs.size():
		var valeurs: Array = rangs[r][1]
		for i in valeurs.size():
			var b := MORVELLE.duplicate()
			var cle: String = rangs[r][0]
			if r == 3 and i >= Blason.INSCRIPTIONS.size(): cle = "contour"
			b[cle] = valeurs[i]
			var image := dessin(b, 150, "planche")
			if image == null: continue
			image.convert(Image.FORMAT_RGBA8)
			planche.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(i * 120 + (120 - image.get_width()) / 2, r * 160 + 5))
	# Lisibilité : le même blason de 16 à 64 px.
	var x := 10
	for h in [16, 18, 20, 24, 32, 40, 48, 64]:
		var image := dessin(MORVELLE, h, "taille %d" % h)
		if image == null: continue
		image.convert(Image.FORMAT_RGBA8)
		planche.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(x, 4 * 160 + 100 - h))
		x += image.get_width() + 24
	check(planche.save_png(capture_dir.path_join("blason-planche.png")) == OK, "Capture de la planche")

# ---------------------------------------------------------------- clubs existants

func clubs_existants() -> void:
	var catalogue: Array = app.model.get("meta", {}).get("champCatalogue", [])
	var clubs: Array = catalogue.duplicate()
	var courant: Variant = app.model.get("club")
	if courant is Dictionary: clubs.append(courant)
	check(clubs.size() >= 20, "Catalogue des clubs lu (%d)" % clubs.size())
	var avec := 0
	var recolores := 0
	for club: Dictionary in clubs:
		if G.identity(club).get("blason") is Dictionary: avec += 1
		var crest := G.crest(club, 56)
		if crest.name == "ClubCrestRecolored": recolores += 1
		check(crest.name != "ClubCrestCree", "Club existant, crest() d'avant · " + G.club_name(club))
		var ecu: Control = Tenue.ecusson(club, 40)
		check(ecu == null or ecu.name == "ClubCrestRecolored", "Club existant, écusson recoloré · " + G.club_name(club))
		var reel := G.crest_texture(club)
		check(reel == null or not reel is ImageTexture or str(G.identity(club).get("logoPath", "")) != "", "Club existant, blason officiel ou du pack seulement · " + G.club_name(club))
		crest.free()
		if ecu != null: ecu.free()
	check(avec == 0, "Aucun club existant ne porte la clé blason (%d)" % avec)
	check(recolores > 0, "Écussons recolorés toujours là (%d)" % recolores)
	# Disques des centres : inchangés sans club, blason dessiné avec un club créé.
	var hote := Control.new()
	root.add_child(hote)
	var rond := Pieces._blason(hote, "Centre Nord", Color.RED)
	check(rond.get_child_count() == 1 and rond.get_child(0) is Label, "Disque d'un centre inchangé")
	# Club créé : même fiche qu'un club existant, avec `blason` : le nouveau dessin partout.
	var cree: Dictionary = (catalogue[0] as Dictionary).duplicate(true) if not catalogue.is_empty() else {"name": "Morvelle XV"}
	var presentation: Dictionary = G.identity(cree).duplicate(true)
	presentation.blason = MORVELLE
	cree.presentation = presentation
	var c1 := G.crest(cree, 56)
	check(c1.name == "ClubCrestCree" and (c1 as TextureRect).texture != null, "Club créé : crest() dessine son blason")
	var c2: Control = Tenue.ecusson(cree, 30)
	check(c2 != null and c2.name == "ClubCrestCree", "Club créé : écusson direct (récap, match) = son blason")
	check(G.crest_surface_texture(cree) is ImageTexture, "Club créé : texture des surfaces 3D = son blason")
	var c3 := Pieces._blason(hote, "Morvelle", Color.RED, 26, cree)
	check(c3.get_child_count() == 1 and c3.get_child(0).name == "ClubCrestCree", "Club créé : disque des centres = son blason")
	c1.free()
	c2.free()
	hote.free()

# ---------------------------------------------------------------- écran

func node(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control if is_instance_valid(app.root_content) else null

func monter() -> void:
	app.management_ui["creation_step"] = "club_cree"
	app._navigate("Création")
	await settle(10)

func clic(nom: String) -> bool:
	var b := node(nom)
	if b == null or not b.is_visible_in_tree():
		check(false, "Bouton « %s » visible" % nom)
		return false
	var centre := b.get_global_rect().get_center()
	for appui in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = appui
		ev.position = centre
		ev.global_position = centre
		root.push_input(ev)
		await process_frame
	await settle()
	return true

func brouillon() -> Dictionary:
	return app.management_ui.get("club_cree", {}).get("brouillon", {})

func mise_en_page(contexte: String) -> void:
	var scroll := app.entry_scroll as ScrollContainer
	check(scroll != null and not scroll.get_v_scroll_bar().visible, "Sans défilement · " + contexte)
	var vue := root.get_visible_rect().grow(1)
	var apercu := node("ClubCreeApercu")
	var choix := node("ClubCreeChoix")
	check(apercu != null and choix != null, "Panneaux présents · " + contexte)
	if apercu == null or choix == null: return
	check(vue.encloses(apercu.get_global_rect()) and vue.encloses(choix.get_global_rect()), "Panneaux entiers · " + contexte)
	check(not apercu.get_global_rect().intersects(choix.get_global_rect()), "Aperçu et choix côte à côte · " + contexte)
	check(apercu.size.y + 1 >= apercu.get_combined_minimum_size().y, "Aperçu sans débord (%d pour %d) · %s" % [roundi(apercu.get_combined_minimum_size().y), roundi(apercu.size.y), contexte])
	check(choix.size.y + 1 >= choix.get_combined_minimum_size().y and choix.size.x + 1 >= choix.get_combined_minimum_size().x,
		"Choix sans débord (%s pour %s) · %s" % [str(choix.get_combined_minimum_size().round()), str(choix.size.round()), contexte])
	for n: Node in app.root_content.find_children("ClubCree*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is BaseButton or c is LineEdit): continue
		check(vue.encloses(c.get_global_rect()), "« %s » à l'écran · %s" % [c.name, contexte])
		if c.get_parent() is HBoxContainer and c.name.begins_with("ClubCree") and not c.name.begins_with("ClubCreeCouleur"):
			check(choix.get_global_rect().grow(1).encloses(c.get_global_rect()) or not choix.is_ancestor_of(c), "« %s » dans son panneau · %s" % [c.name, contexte])
	var pied := node("ClubCreePied")
	check(pied != null and not pied.get_global_rect().intersects(choix.get_global_rect()), "Boutons sous les panneaux · " + contexte)
	for t: Node in app.root_content.find_children("*", "Label", true, false):
		var l := t as Label
		if l.is_visible_in_tree() and l.is_inside_tree() and choix.is_ancestor_of(l):
			check(l.get_theme_font_size("font_size") >= 14, "Texte d'au moins 14 px « %s » · %s" % [l.text, contexte])

func shot(nom: String) -> void:
	if capture_dir.is_empty() or not graphique(): return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	await settle(10)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%d.png" % [nom, taille.x])) == OK, "Capture " + nom)

func ecran(format: Vector2i) -> void:
	root.size = format
	if graphique(): DisplayServer.window_set_size(format)
	await create_timer(.2).timeout
	app.management_ui["club_cree"] = {"version": 1, "onglet": "blason", "nom": "Morvelle XV", "sigle": "MXV", "ville": "Morvelle", "annee": "1907"}
	await monter()
	var contexte := "%d × %d" % [format.x, format.y]
	check(node("ClubCreeChoix") != null and node("CreationTopbar") != null, "Écran monté avec la barre de la création · " + contexte)
	check(brouillon().get("ruban") == "Morvelle XV" and brouillon().get("annee") == "1907", "Blason de départ au nom du club · " + contexte)
	# Le blason de la maquette, choisi au clic.
	for c: Array in [["ClubCreeForme_moderne", "forme", "moderne"], ["ClubCreePartition_chevron", "partition", "chevron"], ["ClubCreeContour_double", "contour", "double"],
			["ClubCreeEtoiles_2", "etoiles", 2], ["ClubCreeInscription_ruban_annee", "inscription", "ruban_annee"], ["ClubCreeEmbleme_ballon", "embleme", "ballon"],
			["ClubCreeCouleur_c2_c8202f", "c2", "#c8202f"]]:
		if await clic(c[0]): check(brouillon().get(c[1]) == c[2], "Clic %s → %s = %s (%s) · %s" % [c[0], c[1], str(c[2]), str(brouillon().get(c[1])), contexte])
	mise_en_page(contexte)
	await shot("blason")
	check(node("ClubCreeValider") != null and not (node("ClubCreeValider") as Button).disabled, "Valider actif avant validation · " + contexte)
	if await clic("ClubCreeValider"):
		var cree: Dictionary = app.management_ui.club_cree
		check(cree.get("blason") is Dictionary and cree.blason.forme == "moderne" and cree.blason.etoiles == 2, "Blason validé enregistré · " + contexte)
		check(node("ClubCreeForm") != null, "Valider revient à l'identité · " + contexte)
	await clic("ClubCreeOnglet_blason")
	# Ruban tapé : l'aperçu suit, le reste ne bouge pas.
	var champ := node("ClubCreeChamp_ruban") as LineEdit
	if champ != null:
		champ.text = "Morvelle"
		champ.text_changed.emit("Morvelle")
		await settle()
		check(brouillon().ruban == "Morvelle" and node("ClubCreeChamp_ruban") == champ, "Ruban tapé, champ gardé · " + contexte)
	if await clic("ClubCreeAnnuler"): check(brouillon().ruban == "Morvelle XV" and node("ClubCreeForm") != null, "Annuler revient au blason validé et à l'identité · " + contexte)
	await clic("ClubCreeOnglet_blason")
	# Couleur, emblème, au hasard.
	if await clic("ClubCreeCouleur_c1_1d7a3c"): check(brouillon().c1 == "#1d7a3c", "Clic couleur de fond · " + contexte)
	if await clic("ClubCreeEmbleme_lettres"): check(brouillon().embleme == "lettres", "Clic emblème lettres · " + contexte)
	var avant := brouillon().duplicate()
	var change := false
	for essai in 4:
		if not await clic("ClubCreeHasard"): break
		if brouillon() != avant:
			change = true
			break
	check(change, "Au hasard change le blason · " + contexte)
	mise_en_page(contexte + " · au hasard")
	await shot("blason-hasard")
	# Année refusée par le moteur : pas de validation, et un onglet n'en garde rien.
	var annee := node("ClubCreeChamp_annee") as LineEdit
	check(annee != null, "Champ de l'année · " + contexte)
	if annee != null:
		for essai: Array in [["3000", true], ["19a7", true], ["1700", true], ["", false], ["1907", false]]:
			annee.text = essai[0]
			annee.text_changed.emit(essai[0])
			await settle()
			check((node("ClubCreeValider") as Button).disabled == essai[1], "Année « %s » : Valider %s · %s" % [essai[0], "bloqué" if essai[1] else "permis", contexte])
		annee.text = "3000"
		annee.text_changed.emit("3000")
		if await clic("ClubCreeOnglet_identite"): check(brouillon().annee == "1907", "Année refusée oubliée en changeant d'onglet (%s) · %s" % [brouillon().annee, contexte])
		await clic("ClubCreeOnglet_blason")
	# Onglets : Identité et Blason ouverts, Maillots selon son module.
	check(not (node("ClubCreeOnglet_identite") as Button).disabled and not (node("ClubCreeOnglet_blason") as Button).disabled and (node("ClubCreeOnglet_maillots") as Button).disabled != Ecran.Cadre.ouvert("maillots"), "Onglets prévus · " + contexte)

func run() -> void:
	var demande := OS.get_environment("CD_BLASON_TAILLE")
	if "x" in demande: taille = Vector2i(int(demande.get_slice("x", 0)), int(demande.get_slice("x", 1)))
	root.size = taille
	if graphique(): DisplayServer.window_set_size(root.size)
	toutes_les_valeurs()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(not app.model.is_empty(), "Application et catalogue réels prêts")
	clubs_existants()
	for format: Vector2i in ([taille] if not capture_dir.is_empty() else [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]):
		await ecran(format)
	print("BLASON ", JSON.stringify({"checks": checks, "failures": failures}))
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
