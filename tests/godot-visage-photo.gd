extends SceneTree
## Photo du manager importée (ui/visage_manager_photo.gd) : chargement (refus propres), recadrage 512 × 512 borné,
## copie locale `<sha256>.webp` relue par visage_manager.gd, fenêtre de recadrage (glisser, molette, zoom, ✓, ✕,
## Échap, Entrée, refus visible, tenue à 1280 × 720, 1920 × 1080, 2560 × 1440). Sans dialogue de fichier.
## Captures (rendu fenêtré seulement) : CD_VISAGE_PHOTO_CAPTURES=<dossier> → recadrage-1920.png et recadrage-1280.png.
## Fichiers jetables : user://rl27-photo-agent-<pid>/ et les seules copies créées ici dans user://visages-manager/.
const VisagePhoto = preload("res://ui/visage_manager_photo.gd")
const VisageManager = preload("res://ui/visage_manager.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Charte = preload("res://ui/charte.gd")

var failures: Array[String] = []
var checks := 0
var dossier := ""
var copies: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, detail: String) -> bool:
	checks += 1
	if not condition: failures.append(detail)
	return condition

func finish() -> void:
	_nettoyer()
	print("VISAGEPHOTO " + JSON.stringify({"passed": failures.is_empty(), "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func settle(n: int = 2) -> void:
	for i in n: await process_frame

## Quatre quarts de couleur franche : haut gauche rouge, haut droite vert, bas gauche bleu, bas droite blanc.
func quadrants(l: int, h: int) -> Image:
	var image := Image.create(l, h, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, l / 2, h / 2), Color.RED)
	image.fill_rect(Rect2i(l / 2, 0, l - l / 2, h / 2), Color.GREEN)
	image.fill_rect(Rect2i(0, h / 2, l / 2, h - h / 2), Color.BLUE)
	image.fill_rect(Rect2i(l / 2, h / 2, l - l / 2, h - h / 2), Color.WHITE)
	return image

func proche(a: Color, b: Color, tol: float = 0.08) -> bool:
	return absf(a.r - b.r) < tol and absf(a.g - b.g) < tol and absf(a.b - b.b) < tol

func run() -> void:
	dossier = "user://rl27-photo-agent-%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(dossier)
	if not OS.get_environment("CD_VISAGE_PHOTO_CAPTURES").is_empty() and DisplayServer.get_name() != "headless":
		await captures()
		finish()
		return
	test_charger()
	test_recadrer()
	test_enregistrer()
	await test_fenetre()
	finish()

func test_charger() -> void:
	var absent := VisagePhoto.charger(dossier + "absent.png")
	check(not absent.ok and absent.erreur == VisagePhoto.ILLISIBLE and absent.image == null, "Fichier absent refusé : %s" % absent)
	check(not VisagePhoto.charger("").ok, "Chemin vide refusé")
	var faux := FileAccess.open(dossier + "faux.png", FileAccess.WRITE)
	faux.store_string("Ceci n'est pas une image.\n")
	faux.close()
	var lu := VisagePhoto.charger(dossier + "faux.png")
	check(not lu.ok and lu.erreur == VisagePhoto.ILLISIBLE, "Texte renommé .png refusé : %s" % lu)
	# En-tête PNG valide mais données tronquées : illisible, sans plantage.
	var tronque := quadrants(400, 400).save_png_to_buffer().slice(0, 60)
	var ft := FileAccess.open(dossier + "tronque.png", FileAccess.WRITE)
	ft.store_buffer(tronque)
	ft.close()
	lu = VisagePhoto.charger(dossier + "tronque.png")
	check(not lu.ok and lu.erreur == VisagePhoto.ILLISIBLE, "PNG tronqué refusé : %s" % lu)
	quadrants(200, 300).save_png(dossier + "petite.png")
	lu = VisagePhoto.charger(dossier + "petite.png")
	check(not lu.ok and lu.erreur == VisagePhoto.TROP_PETITE, "Image de 200 px refusée : %s" % lu)
	var large := Image.create(8200, 300, false, Image.FORMAT_RGB8)
	large.save_png(dossier + "large.png")
	lu = VisagePhoto.charger(dossier + "large.png")
	check(not lu.ok and lu.erreur == VisagePhoto.TROP_GRANDE, "Image de 8200 px refusée : %s" % lu)
	var lourd := FileAccess.open(dossier + "lourd.png", FileAccess.WRITE)
	var zeros := PackedByteArray()
	zeros.resize(VisagePhoto.POIDS_MAX + 1)
	lourd.store_buffer(zeros)
	lourd.close()
	lu = VisagePhoto.charger(dossier + "lourd.png")
	check(not lu.ok and lu.erreur == VisagePhoto.TROP_LOURD, "Fichier de plus de 20 Mo refusé : %s" % lu)
	DirAccess.remove_absolute(dossier + "lourd.png")
	var source := quadrants(800, 600)
	source.save_png(dossier + "valide.png")
	source.save_jpg(dossier + "valide.jpg", 0.95)
	source.save_webp(dossier + "valide.webp", false)
	source.save_webp(dossier + "valide-perte.webp", true, 0.8)
	for nom: String in ["valide.png", "valide.jpg", "valide.webp", "valide-perte.webp"]:
		lu = VisagePhoto.charger(dossier + nom)
		if check(lu.ok and lu.image is Image, "Image valide lue : " + nom + " %s" % lu.erreur):
			var image: Image = lu.image
			check(image.get_size() == Vector2i(800, 600), nom + " : 800 × 600, lu %s" % image.get_size())
			check(proche(image.get_pixel(100, 100), Color.RED) and proche(image.get_pixel(700, 500), Color.WHITE), nom + " : contenu intact")
	# Chemin absolu (dialogue natif) et extension trompeuse (JPEG nommé .png) : le contenu fait foi.
	DirAccess.copy_absolute(dossier + "valide.jpg", dossier + "jpeg-nomme.png")
	lu = VisagePhoto.charger(ProjectSettings.globalize_path(dossier + "jpeg-nomme.png"))
	check(lu.ok, "JPEG nommé .png, chemin absolu : lu")
	var entete := VisagePhoto.entete_image(FileAccess.get_file_as_bytes(dossier + "valide.jpg"))
	check(entete.format == "jpg" and entete.taille == Vector2i(800, 600), "En-tête JPEG : %s" % entete)
	entete = VisagePhoto.entete_image(FileAccess.get_file_as_bytes(dossier + "valide.webp"))
	check(entete.format == "webp" and entete.taille == Vector2i(800, 600), "En-tête WebP sans perte : %s" % entete)
	entete = VisagePhoto.entete_image(FileAccess.get_file_as_bytes(dossier + "valide-perte.webp"))
	check(entete.format == "webp" and entete.taille == Vector2i(800, 600), "En-tête WebP avec perte : %s" % entete)
	# Photo de téléphone : orientation EXIF 6 (tournée d'un quart) dans un APP1 inséré après SOI.
	var jpg := FileAccess.get_file_as_bytes(dossier + "valide.jpg")
	var exif := PackedByteArray([0xFF, 0xE1, 0x00, 0x22, 0x45, 0x78, 0x69, 0x66, 0, 0, 0x49, 0x49, 0x2A, 0x00, 0x08, 0, 0, 0,
		0x01, 0x00, 0x12, 0x01, 0x03, 0x00, 0x01, 0, 0, 0, 0x06, 0x00, 0, 0, 0, 0, 0, 0])
	var tourne := jpg.slice(0, 2)
	tourne.append_array(exif)
	tourne.append_array(jpg.slice(2))
	var fe := FileAccess.open(dossier + "tourne.jpg", FileAccess.WRITE)
	fe.store_buffer(tourne)
	fe.close()
	check(VisagePhoto.entete_image(tourne).orientation == 6, "Orientation EXIF lue")
	lu = VisagePhoto.charger(dossier + "tourne.jpg")
	if check(lu.ok, "JPEG orienté lu"):
		var droit: Image = lu.image
		check(droit.get_size() == Vector2i(600, 800), "Orientation 6 : image redressée en 600 × 800, lu %s" % droit.get_size())
		# Quart d'horaire : le haut gauche (rouge) passe en haut à droite.
		check(proche(droit.get_pixel(500, 100), Color.RED) and proche(droit.get_pixel(100, 100), Color.BLUE), "Orientation 6 : contenu tourné")

func test_recadrer() -> void:
	var source := quadrants(800, 600)
	var r := VisagePhoto.recadrer(source, Vector2(200, 150), 200)
	if check(r != null and r.get_size() == Vector2i(512, 512), "Recadrage en 512 × 512"):
		check(proche(r.get_pixel(256, 256), Color.RED), "Centre du recadrage : rouge (haut gauche)")
	r = VisagePhoto.recadrer(source, Vector2(600, 450), 100)
	check(r != null and proche(r.get_pixel(256, 256), Color.WHITE) and proche(r.get_pixel(5, 5), Color.WHITE), "Centre du recadrage : blanc (bas droite)")
	r = VisagePhoto.recadrer(source, Vector2(400, 300), 200)
	check(r != null and proche(r.get_pixel(100, 100), Color.RED) and proche(r.get_pixel(400, 100), Color.GREEN)
		and proche(r.get_pixel(100, 400), Color.BLUE) and proche(r.get_pixel(400, 400), Color.WHITE), "Recadrage au centre : quatre quarts")
	var bord := VisagePhoto.recadrer(source, Vector2(-500, -500), 300)
	var coin := VisagePhoto.recadrer(source, Vector2(150, 150), 300)
	check(bord != null and coin != null and bord.get_data() == coin.get_data(), "Centre hors image ramené au coin")
	var trop := VisagePhoto.recadrer(source, Vector2(9999, 0), 5000)
	var entier := VisagePhoto.recadrer(source, Vector2(500, 300), 600)
	check(trop != null and entier != null and trop.get_data() == entier.get_data(), "Côté trop grand ramené à 600, bord droit")
	check(VisagePhoto.recadrer(null, Vector2.ZERO, 10) == null and VisagePhoto.recadrer(Image.new(), Vector2.ZERO, 10) == null, "Image vide : null")
	check(VisagePhoto.borner(Vector2(800, 600), Vector2(0, 600), 200) == Vector2(100, 500), "Bornage du centre")

func garder(nom: String) -> void:
	if nom.is_empty() or nom in copies: return
	if not FileAccess.file_exists(VisageManager.DOSSIER_PHOTOS + nom): return
	copies.append(nom)

func test_enregistrer() -> void:
	var image := VisagePhoto.recadrer(quadrants(800, 600), Vector2(400, 300), 600)
	var avant := _existants()
	var nom := VisagePhoto.enregistrer(image)
	var re := RegEx.create_from_string("^[0-9a-f]{64}\\.webp$")
	check(re.search(nom) != null, "Nom sha256 : " + nom)
	if not avant.has(nom): garder(nom)
	var octets := image.save_webp_to_buffer(true, VisagePhoto.QUALITE)
	var lus := FileAccess.get_file_as_bytes(VisageManager.DOSSIER_PHOTOS + nom)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(lus)
	check(h.finish().hex_encode() + ".webp" == nom, "Fichier écrit = octets du nom")
	check(VisagePhoto.enregistrer(image) == nom, "Mêmes octets, même nom")
	check(VisagePhoto.enregistrer(image.duplicate() as Image) == nom, "Copie de l'image, même nom")
	var tex := VisageManager.photo(nom)
	check(tex != null and tex.get_width() == 512 and tex.get_height() == 512, "Relu par visage_manager.gd photo() en 512 × 512")
	var vt := VisageManager.texture_visage({"type": "photo", "id": "manager-f07", "fichier": nom})
	check(vt == tex, "texture_visage rend la photo")
	var autre := VisagePhoto.recadrer(quadrants(800, 600), Vector2(200, 150), 200)
	var nom2 := VisagePhoto.enregistrer(autre)
	if not avant.has(nom2): garder(nom2)
	check(re.search(nom2) != null and nom2 != nom, "Autre image, autre nom")
	var petite := Image.create(300, 300, false, Image.FORMAT_RGB8)
	petite.fill(Color.DARK_GREEN)
	var nom3 := VisagePhoto.enregistrer(petite)
	if not avant.has(nom3): garder(nom3)
	var t3 := VisageManager.photo(nom3)
	check(t3 != null and t3.get_width() == 512, "Image de 300 px remise en 512 à l'enregistrement")
	check(VisagePhoto.enregistrer(null) == "" and VisagePhoto.enregistrer(Image.new()) == "", "Image vide : aucun fichier")

func _existants() -> PackedStringArray:
	if not DirAccess.dir_exists_absolute(VisageManager.DOSSIER_PHOTOS): return PackedStringArray()
	return DirAccess.get_files_at(VisageManager.DOSSIER_PHOTOS)

func cadre_de(f: Control):
	return f.find_child("VisagePhotoCadre", true, false)

func souris(cadre, bouton: int, appui: bool, ou: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = bouton
	e.pressed = appui
	e.position = ou
	cadre._gui_input(e)

func glisser(cadre, de: Vector2, delta: Vector2) -> void:
	souris(cadre, MOUSE_BUTTON_LEFT, true, de)
	var m := InputEventMouseMotion.new()
	m.position = de + delta
	m.relative = delta
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	cadre._gui_input(m)
	souris(cadre, MOUSE_BUTTON_LEFT, false, de + delta)

func touche(f, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	f._input(e)

func test_fenetre() -> void:
	var hote := Control.new()
	hote.name = "HoteRecadrage"
	root.add_child(hote)
	hote.position = Vector2.ZERO
	hote.size = Vector2(1600, 900)
	var source := quadrants(1200, 800)
	var rendus: Array[String] = []
	var rappel := func(nom: String) -> void: rendus.append(nom)
	var f = VisagePhoto.fenetre(hote, source, rappel)
	await settle()
	check(f != null and f.name == VisagePhoto.NOM and f.get_parent() == hote, "Fenêtre ouverte sur l'hôte")
	check(f.is_in_group(PetiteFenetre.GROUPE) and PetiteFenetre.ouverte(self) == f, "Petite fenêtre inscrite (Échap commun)")
	var cadre = cadre_de(f)
	var apercu := f.find_child("VisagePhotoApercu", true, false) as Control
	var valider := f.find_child("VisagePhotoValider", true, false) as Button
	var annuler := f.find_child("VisagePhotoAnnuler", true, false) as Button
	var zoom := f.find_child("VisagePhotoZoom", true, false) as HSlider
	var refus := f.find_child("VisagePhotoRefus", true, false) as Control
	var autre := f.find_child("VisagePhotoAutre", true, false) as Button
	if not check(cadre != null and apercu != null and valider != null and annuler != null and zoom != null and refus != null, "Pièces de la fenêtre présentes"):
		return
	check(not refus.visible and not valider.disabled and apercu.visible, "Image valide : pas de refus, ✓ actif, aperçu rond")
	check(autre != null and not autre.visible, "Sans dialogue : pas de bouton Autre")
	check(is_equal_approx(cadre.size.x, cadre.size.y) and cadre.size.x > 200.0, "Cadre carré : %s" % cadre.size)
	check(is_equal_approx(cadre.cote, 800.0) and is_equal_approx(zoom.value, 0.0), "Départ : image entière (côté 800), zoom 0")
	# L'image couvre toujours le cadre : aucun bord vide.
	var couvre := func() -> bool:
		var r: Rect2 = Rect2(cadre.centre - Vector2(cadre.cote, cadre.cote) / 2.0, Vector2(cadre.cote, cadre.cote))
		return r.position.x >= -0.01 and r.position.y >= -0.01 and r.end.x <= 1200.01 and r.end.y <= 800.01
	check(couvre.call(), "Départ : cadre couvert")
	# Molette : zoom avant autour du pointeur, puis arrière.
	var cote0: float = cadre.cote
	souris(cadre, MOUSE_BUTTON_WHEEL_UP, true, cadre.size / 2.0)
	check(cadre.cote < cote0 and zoom.value > 0.0, "Molette avant : côté %0.1f < %0.1f, zoom %0.3f" % [cadre.cote, cote0, zoom.value])
	for i in 30: souris(cadre, MOUSE_BUTTON_WHEEL_UP, true, Vector2(10, 10))
	check(is_equal_approx(cadre.cote, cadre.cote_min) and couvre.call(), "Zoom borné au plus près, cadre couvert")
	souris(cadre, MOUSE_BUTTON_WHEEL_DOWN, true, cadre.size / 2.0)
	check(cadre.cote > cadre.cote_min, "Molette arrière : côté plus grand")
	# Glisser : la photo suit la souris (vers la gauche = on voit plus à droite).
	var c0: Vector2 = cadre.centre
	glisser(cadre, cadre.size / 2.0, Vector2(-60, 0))
	check(cadre.centre.x > c0.x and is_equal_approx(cadre.centre.y, c0.y), "Glisser à gauche : centre %s → %s" % [c0, cadre.centre])
	for i in 40: glisser(cadre, cadre.size / 2.0, Vector2(-200, -200))
	check(couvre.call() and is_equal_approx(cadre.centre.x, 1200.0 - cadre.cote / 2.0), "Glisser au-delà : bloqué au bord, cadre couvert")
	# Curseur de zoom.
	zoom.value = 0.0
	check(is_equal_approx(cadre.cote, 800.0) and couvre.call(), "Curseur à 0 : image entière")
	zoom.value = 1.0
	check(is_equal_approx(cadre.cote, cadre.cote_min), "Curseur à 1 : au plus près")
	# Clavier (sans souris) : flèches et +/-.
	var c1: Vector2 = cadre.centre
	var k := InputEventKey.new()
	k.keycode = KEY_LEFT
	k.pressed = true
	cadre._gui_input(k)
	check(cadre.centre.x < c1.x or is_equal_approx(c1.x, cadre.cote / 2.0), "Flèche gauche : la photo se déplace")
	# Aperçu rond : même région que le cadre.
	var face = apercu.find_child("VisagePhotoApercuFace", true, false)
	check(face != null and face.cadre == cadre and face.size.x > 50.0 and is_equal_approx(face.size.x, face.size.y), "Aperçu rond : la région du cadre, carré")
	# Tenue à trois tailles d'écran (toile du jeu 1600 × 900 en 16:9 ; et en pixels bruts).
	var panneau := f.find_child("VisagePhotoPanneau", true, false) as Control
	for taille: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1440), Vector2(1600, 900), Vector2(1600, 1000)]:
		hote.size = taille
		await settle()
		var p := Rect2(panneau.position, panneau.size)
		var dedans := p.position.x >= 0 and p.position.y >= 0 and p.end.x <= taille.x and p.end.y <= taille.y
		var part := p.size.y / taille.y
		check(dedans and part > 0.45 and part < 0.8, "Fenêtre à %s : %s, %d %% de la hauteur" % [taille, p, roundi(part * 100.0)])
		for b: Control in [valider, annuler, zoom]:
			var rb := Rect2(b.position, b.size)
			check(Rect2(Vector2.ZERO, panneau.size).encloses(rb), "%s dans le panneau à %s" % [b.name, taille])
		check(valider.size.y >= 25.0 and cadre.size.x > 0.4 * taille.y, "Cibles et cadre lisibles à %s" % taille)
	hote.size = Vector2(1600, 900)
	await settle()
	# ✓ : enregistre et rend le nom ; la fenêtre se ferme.
	zoom.value = 0.0
	var avant := _existants()
	valider.pressed.emit()
	await settle()
	check(rendus.size() == 1 and RegEx.create_from_string("^[0-9a-f]{64}\\.webp$").search(rendus[0] if rendus.size() > 0 else "") != null, "✓ : quand_fini reçoit un nom valide %s" % [rendus])
	if rendus.size() > 0:
		if not avant.has(rendus[0]): garder(rendus[0])
		var tex := VisageManager.photo(rendus[0])
		check(tex != null and tex.get_width() == 512, "Photo validée relue en 512")
	check(not is_instance_valid(f) or f.is_queued_for_deletion() or f.get_parent() == null, "✓ : fenêtre fermée")
	check(PetiteFenetre.ouverte(self) == null, "✓ : plus de petite fenêtre")
	# ✕ : rien n'est appelé.
	f = VisagePhoto.fenetre(hote, source, rappel)
	await settle()
	(f.find_child("VisagePhotoAnnuler", true, false) as Button).pressed.emit()
	await settle()
	check(rendus.size() == 1 and not is_instance_valid(f), "✕ : fermée sans appel")
	# Échap : rien n'est appelé ; Échap commun (petite_fenetre.gd) aussi.
	f = VisagePhoto.fenetre(hote, source, rappel)
	await settle()
	touche(f, KEY_ESCAPE)
	await settle()
	check(rendus.size() == 1 and not is_instance_valid(f), "Échap : fermée sans appel")
	f = VisagePhoto.fenetre(hote, source, rappel)
	await settle()
	check(PetiteFenetre.fermer_derniere(self), "Échap commun : la fenêtre se ferme")
	await settle()
	check(rendus.size() == 1 and not is_instance_valid(f), "Échap commun : fermée sans appel")
	# Entrée : valide.
	f = VisagePhoto.fenetre(hote, source, rappel)
	await settle()
	glisser(cadre_de(f), Vector2(100, 100), Vector2(40, 0))
	touche(f, KEY_ENTER)
	await settle()
	check(rendus.size() == 2 and rendus[1].length() == 69, "Entrée : validée %s" % [rendus])
	if rendus.size() > 1 and not avant.has(rendus[1]): garder(rendus[1])
	# Refus : fichier illisible dans la fenêtre (icône + deux mots), ✓ inactif, Entrée sans effet.
	var lu := VisagePhoto.charger(dossier + "faux.png")
	f = VisagePhoto.fenetre(hote, lu.image, rappel)
	f.montrer_erreur(lu.erreur)
	await settle()
	var texte := f.find_child("VisagePhotoRefusTexte", true, false) as Label
	check((f.find_child("VisagePhotoRefus", true, false) as Control).visible and texte.text == VisagePhoto.ILLISIBLE, "Refus visible : « %s »" % texte.text)
	check(texte.text.split(" ").size() <= 2, "Refus en deux mots au plus")
	check((f.find_child("VisagePhotoValider", true, false) as Button).disabled, "Refus : ✓ inactif")
	check(not (f.find_child("VisagePhotoZoom", true, false) as Control).visible, "Refus : pas de curseur de zoom sans image")
	var autre_b := f.find_child("VisagePhotoAutre", true, false) as Button
	var marge_autre := (autre_b.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_left
	check(marge_autre >= 8.0, "Bouton Autre : icône décollée du bord (%0.1f px)" % marge_autre)
	touche(f, KEY_ENTER)
	await settle()
	check(rendus.size() == 2 and is_instance_valid(f), "Refus : Entrée sans effet")
	# Une autre image dans la même fenêtre (bouton Autre du choix de fichier).
	f.changer(VisagePhoto.charger(dossier + "valide.png"))
	await settle()
	check(not (f.find_child("VisagePhotoRefus", true, false) as Control).visible and not (f.find_child("VisagePhotoValider", true, false) as Button).disabled, "Autre image : refus effacé, ✓ actif")
	check((f.find_child("VisagePhotoZoom", true, false) as Control).visible, "Autre image : curseur de zoom revenu")
	touche(f, KEY_ESCAPE)
	await settle()
	check(rendus.size() == 2, "Échap après changement : rien")
	hote.queue_free()
	await settle()

## Captures de la fenêtre dans le vrai rendu : fond ardoise de l'écran, visage de la banque comme photo importée.
func captures() -> void:
	var sortie := OS.get_environment("CD_VISAGE_PHOTO_CAPTURES")
	await settle(3)
	var fond := ColorRect.new()
	fond.color = Charte.ARDOISE
	root.add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hote := Control.new()
	root.add_child(hote)
	hote.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tex := VisageManager.banque("manager-h11")
	var image: Image = tex.get_image() if tex != null else null
	if image != null and image.is_compressed(): image.decompress()
	if not check(image != null and not image.is_empty(), "Visage de la banque pour la capture"):
		return
	# Photo plus haute que large, comme un portrait de téléphone : la banque en haut, un fond en bas.
	var photo := Image.create(image.get_width(), image.get_height() * 4 / 3, false, Image.FORMAT_RGBA8)
	photo.fill(Color("3b4a52"))
	image.convert(Image.FORMAT_RGBA8)
	photo.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	DirAccess.make_dir_recursive_absolute(sortie)
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(taille)
		root.size = taille
		await settle(4)
		var f = VisagePhoto.fenetre(hote, photo, func(_n: String) -> void: pass)
		await settle(4)
		var cadre = cadre_de(f)
		souris(cadre, MOUSE_BUTTON_WHEEL_UP, true, cadre.size * Vector2(0.5, 0.4))
		souris(cadre, MOUSE_BUTTON_WHEEL_UP, true, cadre.size * Vector2(0.5, 0.4))
		await settle(6)
		var nom := "recadrage-%d" % taille.x
		var shot := root.get_texture().get_image()
		check(shot != null and shot.get_size() == taille, "Capture %s aux dimensions demandées : %s" % [nom, shot.get_size() if shot != null else Vector2i.ZERO])
		check(shot != null and shot.save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
		# Coins hors du rond assombris : pixel du coin du cadre plus sombre que la photo au même endroit.
		var vers_pixels: Transform2D = root.get_final_transform() * cadre.get_global_transform_with_canvas()
		var coin_px := Vector2i(vers_pixels * Vector2(6, 6))
		var r: Rect2 = cadre.region_affichee()
		var attendu := photo.get_pixel(int(r.position.x + 6.0 / cadre.size.x * r.size.x), int(r.position.y + 6.0 / cadre.size.y * r.size.y))
		var vu := shot.get_pixel(coin_px.x, coin_px.y)
		check(vu.get_luminance() < 0.75 * attendu.get_luminance(), "Coin hors du rond assombri : %s pour %s" % [vu, attendu])
		print("CAPTURE %s %s" % [sortie.path_join(nom + ".png"), shot.get_size() if shot != null else Vector2i.ZERO])
		# Refus dans la même fenêtre, bouton « Autre » visible : ni curseur ni « − + ».
		f.rechoisir = func() -> void: pass
		f.changer(VisagePhoto._refus(VisagePhoto.ILLISIBLE))
		await settle(4)
		check(root.get_texture().get_image().save_png(sortie.path_join("recadrage-refus-%d.png" % taille.x)) == OK, "Capture recadrage-refus-%d" % taille.x)
		f.annuler()
		await settle(2)

func _nettoyer() -> void:
	for nom in copies: DirAccess.remove_absolute(VisageManager.DOSSIER_PHOTOS + nom)
	if DirAccess.dir_exists_absolute(VisageManager.DOSSIER_PHOTOS) and DirAccess.get_files_at(VisageManager.DOSSIER_PHOTOS).is_empty() \
		and DirAccess.get_directories_at(VisageManager.DOSSIER_PHOTOS).is_empty() and not copies.is_empty():
		DirAccess.remove_absolute(VisageManager.DOSSIER_PHOTOS)
	if dossier.is_empty() or not dossier.begins_with("user://rl27-photo-agent-"): return
	for nom in DirAccess.get_files_at(dossier): DirAccess.remove_absolute(dossier + nom)
	DirAccess.remove_absolute(dossier)
