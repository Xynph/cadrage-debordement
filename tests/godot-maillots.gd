extends SceneTree
## Maillots d'un club créé (ui/maillot.gd), leur branchement (ui/tenue_club.gd, terrain 2D) et l'onglet « Ton club ·
## Maillots » (ui/immersive08/creation_maillots.gd) :
## - chaque motif, col, manches, short, chaussettes, position du blason et chacune des 21 teintes se dessine, de face et
##   de dos, en grand comme en petit ; nom et numéro du dos en tracés ; chaque valeur change bien le dessin ;
## - clubs existants inchangés : maillot, short, chaussettes et planche restent les images recolorées ; au terrain 2D,
##   mêmes couleurs et mêmes encres qu'avant pour toutes les affiches du catalogue ;
## - club créé simulé : maillot dessiné ; au terrain 2D, domicile chez lui, en déplacement domicile puis extérieur puis
##   alternatif quand les couleurs se confondent ;
## - onglet à 1280 × 720, 1920 × 1080 et 2560 × 1440 : sans défilement ni débord, clics réels (souris), dans le cadre
##   « Ton club » (champ `maillots` du contrat, Annuler et Valider vers l'identité, aperçu de l'identité).
## Imprime une ligne MAILLOTS {checks, failures}. Captures (rendu graphique) : CD_MAILLOTS_CAPTURES=<dossier>
## (+ CD_MAILLOTS_TAILLE=1920x1080|2560x1440 ; sans taille : 1280x720).
const Maillot = preload("res://ui/maillot.gd")
const Blason = preload("res://ui/blason.gd")
const Cadre = preload("res://ui/immersive08/creation_club.gd")
const Onglet = preload("res://ui/immersive08/creation_maillots.gd")
const G = preload("res://ui/game_skin.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Terrain = preload("res://ui/contextual/match_terrain_2d.gd")
const Charte = preload("res://ui/charte.gd")
const MORVELLE := {"forme": "moderne", "partition": "chevron", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "embleme": "ballon",
	"inscription": "ruban_annee", "contour": "double", "etoiles": 2, "ruban": "Morvelle XV", "initiales": "MXV", "annee": "1907"}
const DOM := {"motif": "cerceaux", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "col": "polo", "manches": "corps", "short": "c3", "chaussettes": "cerclees", "blason": "coeur"}
const EXT := {"motif": "chevron", "c1": "#f4f1e8", "c2": "#13264d", "c3": "#c8202f", "col": "rond", "manches": "corps", "short": "c1", "chaussettes": "revers", "blason": "coeur"}
const ALT := {"motif": "echarpe", "c1": "#111315", "c2": "#c8202f", "c3": "#d9a52b", "col": "v", "manches": "corps", "short": "c1", "chaussettes": "bicolores", "blason": "coeur"}

var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_MAILLOTS_CAPTURES")
var taille := Vector2i(1280, 720)
## Champ `clubCree` formé avec des maillots choisis à l'écran (contrôlé par le moteur dans godot-maillots.cjs).
var champ_final: Dictionary = {}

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

func image_de(source: String, contexte: String) -> Image:
	var image := Image.new()
	var ok := image.load_svg_from_string(source, 1.0) == OK
	check(ok, "SVG lisible · " + contexte)
	if not ok: return null
	var n := 0
	var pas := maxi(1, image.get_width() / 24)
	for y in range(0, image.get_height(), pas):
		for x in range(0, image.get_width(), pas):
			if image.get_pixel(x, y).a > .5: n += 1
	check(n > 10, "Dessin non vide (%d × %d) · %s" % [image.get_width(), image.get_height(), contexte])
	check(not "<text" in source and not "<filter" in source and not "textPath" in source, "Ni texte ni filtre (ThorVG) · " + contexte)
	return image

func differents(images: Array, contexte: String) -> void:
	var vus := {}
	for image: Image in images:
		if image != null: vus[hash(image.get_data())] = true
	check(vus.size() == images.size(), "%d dessins différents sur %d · %s" % [vus.size(), images.size(), contexte])

func variante(cle: String, valeur: String) -> Dictionary:
	var k := DOM.duplicate()
	k[cle] = valeur
	return k

func toutes_les_valeurs() -> void:
	var motifs: Array = []
	for m: String in Blason.cles(Maillot.MOTIFS):
		motifs.append(image_de(Maillot.svg(variante("motif", m), 308), "motif " + m))
		image_de(Maillot.svg(variante("motif", m), 40), "motif %s en petit" % m)
		image_de(Maillot.svg(variante("motif", m), 308, true, 10, "Arrabet"), "motif %s de dos" % m)
		image_de(Maillot.svg_pastille(variante("motif", m), 40), "pastille " + m)
	differents(motifs, "14 motifs")
	check(motifs.size() == 14, "14 motifs (%d)" % motifs.size())
	var pastilles: Array = Blason.cles(Maillot.MOTIFS).map(func(m: String) -> Image: return image_de(Maillot.svg_pastille(variante("motif", m), 40), "pastille " + m))
	differents(pastilles, "14 pastilles")
	differents(Blason.cles(Maillot.COLS).map(func(v: String) -> Image: return image_de(Maillot.svg(variante("col", v), 308), "col " + v)), "3 cols")
	differents(Blason.cles(Maillot.MANCHES).map(func(v: String) -> Image: return image_de(Maillot.svg(variante("manches", v), 308), "manches " + v)), "3 manches")
	for v: String in Blason.cles(Maillot.SHORTS): image_de(Maillot.svg_short(variante("short", v), 206), "short " + v)
	differents(["c1", "c2", "c3", "noir"].map(func(v: String) -> Image: return image_de(Maillot.svg_short(variante("short", v), 206), "short " + v)), "4 shorts")
	differents(Blason.cles(Maillot.CHAUSSETTES).map(func(v: String) -> Image: return image_de(Maillot.svg_chaussettes(variante("chaussettes", v), 190), "chaussettes " + v)), "4 chaussettes")
	for t: Array in Blason.PALETTE:
		for c: String in ["c1", "c2", "c3"]:
			image_de(Maillot.svg(variante(c, t[1]), 120), "%s=%s" % [c, t[0]])
			image_de(Maillot.svg_short(variante(c, t[1]), 100), "short %s=%s" % [c, t[0]])
			image_de(Maillot.svg_chaussettes(variante(c, t[1]), 100), "chaussettes %s=%s" % [c, t[0]])
	# Dos : nom et numéro en tracés ; un nom long reste dans le maillot ; numéros 1 à 23.
	var dos := Maillot.svg(DOM, 308, true, 10, "Arrabet")
	check(dos.count('<path transform="translate(') >= ("ARRABET".length() + 2) * 2, "Nom et numéro tracés (liseré et plein)")
	check(not '<path transform="translate(' in Maillot.svg(DOM, 308), "Aucune lettre de face")
	differents([image_de(dos, "dos 10"), image_de(Maillot.svg(DOM, 308, true, 23, "Arrabet"), "dos 23"), image_de(Maillot.svg(DOM, 308, true, 10, ""), "dos sans nom"), image_de(Maillot.svg(DOM, 308, true, 10, "Wwwwwwwwwwwwwwww"), "dos nom long")], "dos")
	# Blason posé sur le maillot : cœur ou centre, et rien de dos.
	var nu := Maillot.texture(DOM, 308).get_image()
	var coeur := Maillot.texture(DOM, 308, MORVELLE).get_image()
	var centre := Maillot.texture(variante("blason", "centre"), 308, MORVELLE).get_image()
	differents([nu, coeur, centre], "blason absent, cœur, centre")
	var zone := func(image: Image, x: float, y: float) -> Color: return image.get_pixel(roundi((x + 4) * image.get_width() / 308.0), roundi((y + 4) * image.get_height() / 324.0))
	check(zone.call(coeur, 196, 92) != zone.call(nu, 196, 92) and zone.call(coeur, 110, 92) == zone.call(nu, 110, 92), "Blason sur le cœur")
	check(zone.call(centre, 150, 96) != zone.call(nu, 150, 96), "Blason au centre")
	check(Maillot.texture(DOM, 308, null, true, 10, "A") == Maillot.texture(DOM.duplicate(), 308, MORVELLE, true, 10, "A"), "Aucun blason de dos")
	check(Maillot.texture(DOM, 120) == Maillot.texture(DOM.duplicate(), 120), "Texture en cache")
	# Données : contrat exact, valeurs fausses ramenées, nom au dos propre.
	var j := Maillot.normaliser_jeux({"domicile": {"motif": "zzz", "c1": "rouge", "bas": "x"}, "numero": 99, "nomDos": " --Le  Grand_42!  "})
	check(j.keys() == ["domicile", "exterieur", "alternatif", "nomDos", "numero"], "Clés des maillots : " + str(j.keys()))
	check(j.domicile.keys() == ["motif", "c1", "c2", "c3", "col", "manches", "short", "chaussettes", "blason"], "Clés d'un jeu : " + str(j.domicile.keys()))
	check(j.domicile.motif == "cerceaux" and j.domicile.c1 == Maillot.DEFAUT.c1 and j.numero == 23 and j.nomDos == "Le Grand42", "Valeurs bornées : " + str(j))
	check(Maillot.normaliser_jeux({}).numero == 10 and Maillot.normaliser_jeux({"numero": 0}).numero == 1, "Numéro de 1 à 23")

func planches() -> void:
	if capture_dir.is_empty(): return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var planche := Image.create(7 * 200, 3 * 220 + 160, false, Image.FORMAT_RGBA8)
	planche.fill(Color("14201f"))
	var poser := func(tex: Texture2D, x: int, y: int) -> void:
		var image := tex.get_image()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		planche.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(x, y))
	var motifs := Blason.cles(Maillot.MOTIFS)
	for i in motifs.size():
		var k := variante("motif", motifs[i])
		k.col = Blason.cles(Maillot.COLS)[i % 3]
		k.manches = Blason.cles(Maillot.MANCHES)[i % 3]
		poser.call(Maillot.texture(k, 190, MORVELLE), (i % 7) * 200 + 5, (i / 7) * 220 + 5)
		poser.call(Maillot.texture_pastille(k, 44), (i % 7) * 200 + 150, (i / 7) * 220 + 172)
	for i in 4:
		poser.call(Maillot.texture(DOM, 190, null, true, [1, 10, 15, 23][i], ["Arrabet", "Le Grand", "", "Wwwwwwwwwwwwwwww"][i]), i * 200 + 5, 2 * 220 + 5)
		poser.call(Maillot.texture_short(variante("short", Blason.cles(Maillot.SHORTS)[i]), 160), i * 200 + 20, 3 * 220 + 10)
		poser.call(Maillot.texture_chaussettes(variante("chaussettes", Blason.cles(Maillot.CHAUSSETTES)[i]), 150), 4 * 200 + i * 150, 3 * 220 + 10)
	var centre := variante("blason", "centre")
	centre.col = "v"
	poser.call(Maillot.texture(centre, 190, MORVELLE), 4 * 200 + 5, 2 * 220 + 5)
	check(planche.save_png(capture_dir.path_join("maillots-planche.png")) == OK, "Capture de la planche")

# ---------------------------------------------------------------- clubs existants et club créé

func catalogue() -> Array:
	var clubs: Array = (app.model.get("meta", {}).get("champCatalogue", []) as Array).duplicate()
	var courant: Variant = app.model.get("club")
	if courant is Dictionary: clubs.append(courant)
	return clubs

## Le choix des couleurs du terrain 2D tel qu'il était avant les maillots dessinés.
func couleurs_d_avant(equipes: Array) -> Array:
	var couleurs: Array[Color] = [Charte.CLUB, Charte.IVOIRE_2]
	var encres: Array[Color] = [Charte.IVOIRE, Charte.ENCRE]
	for cote in 2:
		var club: Dictionary = equipes[cote]
		var teinte := str(club.get("presentation", {}).get("color", club.get("color", "")))
		if not teinte.is_empty(): couleurs[cote] = Color.from_string(teinte, couleurs[cote])
	var a: Color = couleurs[0]
	var b: Color = couleurs[1]
	if Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() + absf(a.get_luminance() - b.get_luminance()) < 0.28:
		couleurs[1] = Charte.IVOIRE_2 if couleurs[0].get_luminance() < 0.6 else Charte.ENCRE_2
	for cote in 2:
		encres[cote] = Charte.ENCRE if couleurs[cote].get_luminance() > 0.55 else Charte.IVOIRE
	return [couleurs, encres]

func clubs_existants() -> void:
	var clubs := catalogue()
	check(clubs.size() >= 20, "Catalogue des clubs lu (%d)" % clubs.size())
	var images := 0
	for club: Dictionary in clubs:
		var nom := G.club_name(club)
		check(not Maillot.porte(club), "Aucun maillot dessiné pour un club existant · " + nom)
		var identite := G.identity(club)
		var face: TextureRect = Tenue.maillot(identite)
		if face == null: continue
		images += 1
		check(face.get_meta("banque_image", "") == "maillot-%s-face" % Tenue.motif(identite) and face.material is ShaderMaterial, "Maillot recoloré d'avant · " + nom)
		face.free()
		var planche: Control = Tenue.planche(identite, 200.0)
		check(planche != null and planche.get_child_count() == 4 and planche.get_children().all(func(n: Node) -> bool: return n.has_meta("banque_image")), "Planche d'avant · " + nom)
		if planche != null: planche.free()
	check(images > 0, "Maillots de la banque d'images présents (%d)" % images)
	# Terrain 2D : mêmes couleurs et mêmes encres qu'avant, pour toutes les affiches.
	var ecarts := 0
	var affiches := 0
	for a: Dictionary in clubs:
		for b: Dictionary in clubs:
			var terrain := Terrain.new()
			terrain.regler_equipes([a, b])
			var avant := couleurs_d_avant([a, b])
			if terrain.couleurs != avant[0] or terrain.encres != avant[1] or terrain.tenues != [{}, {}]: ecarts += 1
			affiches += 1
			terrain.free()
	check(ecarts == 0, "Terrain 2D inchangé pour les clubs existants (%d écarts sur %d affiches)" % [ecarts, affiches])

func duo(a: String, b: String) -> Array[Color]:
	return [Color(a), Color(b)]

func club_cree(jeux := {}) -> Dictionary:
	var maillots := {"domicile": DOM, "exterieur": EXT, "alternatif": ALT, "nomDos": "Arrabet", "numero": 10}
	maillots.merge(jeux, true)
	return {"id": 900, "name": "Morvelle XV", "presentation": {"name": "Morvelle XV", "abbr": "MXV", "slug": "cree-900",
		"color": DOM.c1, "color2": DOM.c2, "blason": MORVELLE, "maillots": maillots}}

func adversaire(couleur: String) -> Dictionary:
	return {"id": 901, "name": "Adversaire", "presentation": {"name": "Adversaire", "abbr": "ADV", "color": couleur}}

func branchements() -> void:
	var identite: Dictionary = club_cree().presentation
	var face: TextureRect = Tenue.maillot(identite)
	check(face != null and face.name == "ClubKitShirt" and not face.has_meta("banque_image") and face.texture != null, "Club créé : maillot dessiné")
	check(Tenue.couleurs(identite) == duo(DOM.c1, DOM.c2), "Club créé : ses deux couleurs")
	var planche: Control = Tenue.planche(identite, 300.0)
	check(planche != null and planche.get_child_count() == 4, "Club créé : planche de quatre pièces")
	if planche != null:
		check(planche.get_children().map(func(n: Node) -> String: return str(n.name)) == ["ClubKitShirt", "ClubKitShirtBack", "ClubKitShort", "ClubKitChaussettes"], "Club créé : face, dos, short, chaussettes")
		check(planche.get_children().all(func(n: Node) -> bool: return not n.has_meta("banque_image") and (n as TextureRect).texture != null), "Club créé : aucune image de la banque")
		planche.free()
	face.free()
	# Terrain 2D : [affiche, jeu attendu du club créé, camp du créé, l'adversaire change-t-il].
	var terrain := Terrain.new()
	terrain.regler_equipes([club_cree(), adversaire("#e6c229")])
	check(terrain.tenues[0] == DOM and terrain.couleurs[0] == Color(DOM.c1) and terrain.couleurs[1] == Color("#e6c229") and terrain.tenues[1] == {}, "Chez lui : domicile, l'adversaire garde sa couleur")
	terrain.regler_equipes([club_cree(), adversaire(DOM.c1)])
	check(terrain.tenues[0] == DOM and terrain.couleurs[1] in [Charte.IVOIRE_2, Charte.ENCRE_2], "Chez lui : l'adversaire confondu change")
	terrain.regler_equipes([club_cree(), adversaire(DOM.c2)])
	check(terrain.couleurs[1] in [Charte.IVOIRE_2, Charte.ENCRE_2], "Chez lui : cerceaux rouges contre rouge, l'adversaire change")
	terrain.regler_equipes([adversaire("#e6c229"), club_cree()])
	check(terrain.tenues[1] == DOM and terrain.couleurs == duo("#e6c229", DOM.c1), "En déplacement sans confusion : son domicile")
	terrain.regler_equipes([adversaire(DOM.c1), club_cree()])
	check(terrain.tenues[1] == EXT and terrain.couleurs == duo(DOM.c1, EXT.c1), "En déplacement, confondu : l'extérieur, l'hôte garde sa couleur")
	check(terrain.encres[1] == Charte.ENCRE, "Numéros sombres sur le maillot clair")
	terrain.regler_equipes([adversaire(DOM.c1), club_cree({"exterieur": DOM})])
	check(terrain.tenues[1] == ALT, "Domicile et extérieur confondus : l'alternatif")
	var proche := DOM.duplicate()
	proche.c1 = "#1d3566"
	check(Maillot.confondus(Maillot.dominantes(proche), [Color(DOM.c1)]), "L'alternatif d'essai se confond aussi")
	terrain.regler_equipes([adversaire(DOM.c1), club_cree({"exterieur": DOM, "alternatif": proche})])
	check(terrain.tenues[1] == proche, "Les trois confondus : la plus éloignée des tenues de rechange")
	terrain.regler_equipes([adversaire(DOM.c1), adversaire("#1d7a3c")])
	check(terrain.tenues == [{}, {}], "Affiche sans club créé : aucun motif gardé")
	terrain.free()

## Terrain 2D réel : trente pastilles, le club créé chez lui puis en déplacement.
func terrain_2d() -> void:
	var cas := [["match-2d-domicile", [club_cree(), adversaire("#e6c229")], 0], ["match-2d-exterieur", [adversaire(DOM.c1), club_cree()], 1],
		["match-2d-adverse", [club_cree(), adversaire("#d9a52b")], 1]]
	for c: Array in cas:
		var terrain := Terrain.new()
		terrain.pelouse = true
		terrain.camp = c[2]
		terrain.densite = root.size.y / 1440.0
		terrain.size = Vector2(root.size)
		terrain.regler_equipes(c[1])
		for cote in 2:
			for poste in 15:
				var x := 30.0 + (poste % 5) * 5.0 + cote * 25.0 + (poste / 5) * 1.5
				terrain.places["%d:%d" % [cote, poste]] = Vector2(x, 8.0 + (poste / 5) * 20.0 + (poste % 5) * 4.0)
		root.add_child(terrain)
		terrain.queue_redraw()
		await settle()
		check(terrain.centres_dessin.size() == 30, "Trente pastilles dessinées · " + str(c[0]))
		if graphique() and not capture_dir.is_empty():
			DirAccess.make_dir_recursive_absolute(capture_dir)
			var vue := root.get_texture().get_image()
			check(vue.save_png(capture_dir.path_join("%s-%d.png" % [c[0], root.size.x])) == OK, "Capture " + str(c[0]))
		terrain.queue_free()
		await settle()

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

func etat() -> Dictionary:
	return app.management_ui.get("club_cree", {})

func jeux() -> Dictionary:
	return Onglet.jeux(etat())

func jeu() -> Dictionary:
	return jeux()[etat().jeu]

func mise_en_page(contexte: String) -> void:
	var scroll := app.entry_scroll as ScrollContainer
	check(scroll != null and not scroll.get_v_scroll_bar().visible and not scroll.get_h_scroll_bar().visible, "Sans défilement · " + contexte)
	var vue := root.get_visible_rect().grow(1)
	var apercu := node("ClubCreeApercu")
	var choix := node("ClubCreeChoix")
	check(apercu != null and choix != null, "Panneaux présents · " + contexte)
	if apercu == null or choix == null: return
	check(vue.encloses(apercu.get_global_rect()) and vue.encloses(choix.get_global_rect()), "Panneaux entiers · " + contexte)
	check(not apercu.get_global_rect().intersects(choix.get_global_rect()), "Aperçu et choix côte à côte · " + contexte)
	for p: Control in [apercu, choix]:
		var mini_: Vector2 = p.get_combined_minimum_size()
		check(p.size.x + 1 >= mini_.x and p.size.y + 1 >= mini_.y, "%s sans débord (%s pour %s) · %s" % [p.name, str(mini_.round()), str(p.size.round()), contexte])
	for n: Node in app.root_content.find_children("ClubCree*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is BaseButton or c is LineEdit): continue
		check(vue.encloses(c.get_global_rect()), "« %s » à l'écran · %s" % [c.name, contexte])
		for p: Control in [apercu, choix]:
			if p.is_ancestor_of(c): check(p.get_global_rect().grow(1).encloses(c.get_global_rect()), "« %s » dans son panneau · %s" % [c.name, contexte])
	for paire: Array in [["ClubCreePied", "ClubCreeGabi"], ["ClubCreeActions", "ClubCreeOnglets"], ["ClubCreeCopier", "ClubCreeHasard"], ["ClubCreePied", "ClubCreeChoix"], ["ClubCreeGabi", "ClubCreeApercu"]]:
		var a := node(paire[0])
		var b := node(paire[1])
		check(a != null and b != null and not a.get_global_rect().intersects(b.get_global_rect()), "%s et %s sans chevauchement · %s" % [paire[0], paire[1], contexte])
	for nom: String in ["ClubCreeMaillotFace", "ClubCreeMaillotDos", "ClubCreeShort", "ClubCreeChaussettes"]:
		var v := node(nom) as TextureRect
		check(v != null and v.texture != null and v.size.x > 40 and v.size.y > 40 and apercu.get_global_rect().grow(1).encloses(v.get_global_rect()), "%s dessiné dans l'aperçu · %s" % [nom, contexte])
	for t: Node in app.root_content.find_children("*", "Label", true, false):
		var l := t as Label
		if l.is_visible_in_tree() and (choix.is_ancestor_of(l) or apercu.is_ancestor_of(l)):
			check(l.get_theme_font_size("font_size") >= 14, "Texte d'au moins 14 px « %s » · %s" % [l.text, contexte])
			check(l.size.x + 1 >= l.get_combined_minimum_size().x, "Texte entier « %s » · %s" % [l.text, contexte])

func shot(nom: String) -> void:
	if capture_dir.is_empty() or not graphique(): return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	await settle(10)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%d.png" % [nom, taille.x])) == OK, "Capture " + nom)

func ecran(format: Vector2i) -> void:
	root.size = format
	if graphique(): DisplayServer.window_set_size(format)
	await create_timer(.2).timeout
	app.management_ui["club_cree"] = {"version": 1, "onglet": "identite", "nom": "Morvelle XV", "sigle": "MXV", "ville": "Morvelle", "annee": "1907",
		"color": DOM.c1, "color2": DOM.c2, "brouillon": MORVELLE.duplicate()}
	await monter()
	var contexte := "%d × %d" % [format.x, format.y]
	check(node("ClubCreeForm") != null and node("ClubCreeMaillotFace") == null, "L'écran s'ouvre sur l'identité · " + contexte)
	if not await clic("ClubCreeOnglet_maillots"): return
	check(etat().get("onglet") == "maillots" and node("ClubCreeMaillotFace") != null, "Onglet Maillots ouvert au clic · " + contexte)
	# Premiers maillots : ceux de la maquette, aux couleurs du club ; rien n'est encore enregistré.
	check(jeux().domicile == DOM and jeux().exterieur == EXT and jeux().alternatif == ALT and not etat().has("maillots"), "Maillots de départ aux couleurs du club : " + str(jeux()))
	check((node("ClubCreeCopier") as Button).disabled, "Copier le domicile grisé sur le domicile · " + contexte)
	check((node("ClubCreeEcartMot") as Label).text == "FORT", "Écart domicile / extérieur fort · " + contexte)
	var champ := node("ClubCreeNomDos") as LineEdit
	check(champ != null, "Champ du nom au dos · " + contexte)
	if champ != null:
		champ.text = "Arrabet_!"
		champ.text_changed.emit("Arrabet_!")
		await settle()
		check(jeux().nomDos == "Arrabet" and champ.text == "Arrabet" and node("ClubCreeNomDos") == champ, "Nom tapé, filtré, champ gardé · " + contexte)
	mise_en_page(contexte)
	await shot("maillots")
	for c: Array in [["ClubCreeMotif_damier", "motif", "damier"], ["ClubCreeCol_v", "col", "v"], ["ClubCreeManches_c2", "manches", "c2"],
			["ClubCreeShort_noir", "short", "noir"], ["ClubCreeChaussettes_bicolores", "chaussettes", "bicolores"], ["ClubCreeBlason_centre", "blason", "centre"],
			["ClubCreeCouleur_c1_1d7a3c", "c1", "#1d7a3c"], ["ClubCreeCouleur_c2_f4cd1e", "c2", "#f4cd1e"], ["ClubCreeCouleur_c3_111315", "c3", "#111315"]]:
		if await clic(c[0]): check(jeu().get(c[1]) == c[2], "Clic %s → %s = %s (%s) · %s" % [c[0], c[1], c[2], str(jeu().get(c[1])), contexte])
	check(jeux().exterieur == EXT and jeux().alternatif == ALT, "Les autres jeux ne bougent pas · " + contexte)
	if await clic("ClubCreeNumeroPlus"): check(jeux().numero == 11, "Numéro suivant · " + contexte)
	if await clic("ClubCreeNumeroMoins"):
		await clic("ClubCreeNumeroMoins")
		check(jeux().numero == 9 and (node("ClubCreeNumeroValeur") as Label).text == "9", "Numéro précédent · " + contexte)
	mise_en_page(contexte + " · damier")
	await shot("maillots-damier")
	var m: Dictionary = etat().get("maillots", {})
	check(m.keys() == ["domicile", "exterieur", "alternatif", "nomDos", "numero"] and m.domicile.motif == "damier" and m.numero == 9 and Cadre.maillots(etat()) == m, "Maillots écrits au format du contrat · " + contexte)
	var libre: Dictionary = Cadre.clubs(app)[0]
	etat().merge({"clubId": int(libre.id), "stade": "Stade des Ormeaux", "surnom": ""}, true)
	champ_final = Cadre.payload(app)
	check(champ_final.get("maillots") == m, "Les maillots choisis partent dans le champ clubCree · " + contexte)
	etat().fonde = {}
	if await clic("ClubCreeCol_rond"): check(not etat().has("fonde"), "Un changement rouvre « Fonder » · " + contexte)
	if await clic("ClubCreeValider"):
		check(node("ClubCreeForm") != null and etat().maillots.domicile.motif == "damier", "Valider revient à l'identité, maillots gardés · " + contexte)
		var apercu := node("ClubCreeMaillot_domicile") as TextureRect
		check(apercu != null and apercu.texture != null and apercu.texture == Maillot.texture(etat().maillots.domicile, apercu.texture.get_width(), etat().brouillon), "L'aperçu de l'identité montre le maillot choisi · " + contexte)
		await shot("maillots-identite")
	var gardes := jeux().duplicate(true)
	if not await clic("ClubCreeVersMaillots"): return
	check(etat().onglet == "maillots", "Lien « Modifier → » de l'identité · " + contexte)
	if await clic("ClubCreeJeu_exterieur"):
		check(etat().jeu == "exterieur" and not (node("ClubCreeCopier") as Button).disabled, "Jeu extérieur affiché · " + contexte)
	if await clic("ClubCreeCopier"):
		check(jeux().exterieur == jeux().domicile, "Copier le domicile · " + contexte)
		check((node("ClubCreeEcartMot") as Label).text == "FAIBLE", "Écart faible entre deux tenues identiques · " + contexte)
	await shot("maillots-copie")
	# Page reconstruite en cours de route (réponse du moteur, fenêtre redimensionnée) : « Annuler » garde son repère.
	await monter()
	check(etat().onglet == "maillots" and jeux().exterieur == jeux().domicile, "Page reconstruite sur le même onglet · " + contexte)
	if await clic("ClubCreeAnnuler"): check(jeux() == gardes and node("ClubCreeForm") != null, "Annuler reprend les maillots d'avant et revient à l'identité · " + contexte)
	await clic("ClubCreeOnglet_maillots")
	if await clic("ClubCreeJeu_alternatif"):
		var avant := jeux().duplicate(true)
		var change := false
		for essai in 4:
			if not await clic("ClubCreeHasard"): break
			if jeux().alternatif != avant.alternatif:
				change = true
				break
		check(change and jeux().domicile == avant.domicile and jeux().exterieur == avant.exterieur, "Au hasard change le seul jeu affiché · " + contexte)
		mise_en_page(contexte + " · au hasard")
		await shot("maillots-alternatif")
	# Retour au blason puis aux maillots : rien n'est perdu.
	var garde := jeux().duplicate(true)
	if await clic("ClubCreeOnglet_blason"):
		check(node("ClubCreeMaillotFace") == null and node("ClubCreeGrandBlason") != null, "Retour au blason · " + contexte)
		if await clic("ClubCreeOnglet_maillots"): check(jeux() == garde and etat().jeu == "alternatif", "Maillots retrouvés · " + contexte)
	# Revenir aux maillots de départ : de nouveau rien d'enregistré, ils suivent les couleurs du club.
	app.management_ui.club_cree.erase("maillots")
	etat().jeu = "domicile"
	Cadre.changer(app, "color", "#1d7a3c")
	Cadre.rafraichir(app, node("CarnetCreation"))
	await settle()
	check(jeux().domicile.c1 == "#1d7a3c", "Sans choix, les maillots suivent la couleur du club · " + contexte)
	await clic("ClubCreeMotif_uni")
	await clic("ClubCreeMotif_cerceaux")
	check(not etat().has("maillots"), "Revenu au départ : rien d'enregistré · " + contexte)

func run() -> void:
	var demande := OS.get_environment("CD_MAILLOTS_TAILLE")
	if "x" in demande: taille = Vector2i(int(demande.get_slice("x", 0)), int(demande.get_slice("x", 1)))
	root.size = taille
	if graphique(): DisplayServer.window_set_size(root.size)
	toutes_les_valeurs()
	planches()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(not app.model.is_empty(), "Application et catalogue réels prêts")
	clubs_existants()
	branchements()
	for format: Vector2i in ([taille] if not capture_dir.is_empty() else [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]):
		await ecran(format)
	app.visible = false
	await terrain_2d()
	var clubs: Array = app.pack_manager.creation_catalogue().map(func(c: Dictionary): return {"id": int(c.id), "name": c.name, "stadium": c.get("stadium", "")})
	print("CLUB_CREE ", JSON.stringify({"champ": champ_final, "clubs": clubs}))
	print("MAILLOTS ", JSON.stringify({"checks": checks, "failures": failures}))
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
