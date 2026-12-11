extends SceneTree
## Lettre de Niveau centrée dans son rond (demande de Léo du 04/12/2026 : « la lettre est souvent un peu basse dans le
## cercle »), carrière Monde réelle (profil préparé au jour de match par tests/godot-lettre-centree.cjs), vrai moteur.
## Pour chaque pastille-lettre (E- … S+, simple ou double « B/A ») de l'Effectif, de la Composition (terrain, banc,
## candidats), de la carte joueur, de la mini-fiche, de la fiche joueur, de la fiche d'un autre club et de la fenêtre
## Équipe du direct (banc, médaillons du terrain), à 1280 × 720, 1920 × 1080 et 2560 × 1440, plus un banc d'essai
## de toutes les lettres à toutes les tailles de rond utilisées par le jeu :
##  - centre de l'ENCRE réelle des glyphes (boîtes des glyphes rendus par le TextServer, posées à la ligne de base que
##    le Label trace : marge haute du style + ascent de la ligne) comparé au centre du rond (ou de sa moitié pour une
##    pastille double), en pixels réels de l'écran ;
##  - tolérance : 4 % du diamètre du rond, horizontalement et verticalement (0,6 px pour le plus petit rond du jeu,
##    15 px à 1280 × 720 ; 2,6 px pour le plus grand, 64 unités à 2560 × 1440) : sous ce seuil l'écart ne se voit pas ;
##  - le rendu arrondit la position de chaque Control dans son parent (gui/common/snap_controls_to_pixels) : la lettre
##    est mesurée à sa position arrondie dans son rond ;
##  - affichage graphique : même contrôle sur les vrais pixels (boîte des pixels d'encre de la lettre comparée au
##    centre du rond lu lui aussi sur les pixels),
##    tolérance max(1 px, 4 % du diamètre) (1 px = pas de la rastérisation), et zooms recadrés dans CD_LETTRE_OUTPUT.
const C = preload("res://ui/immersive08/components.gd")
var Notation: Script = load("res://ui/notation_staff.gd")
var Carte: Script = load("res://ui/carte_joueur_survol.gd")
var MiniFiche: Script = load("res://ui/immersive08/mini_fiche.gd")
const TOLERANCE := 0.04
const TOLERANCE_PIXELS_MIN := 1.0
var app: Control
var echecs: Array[String] = []
var controles := 0
var sortie := OS.get_environment("CD_LETTRE_OUTPUT")
var resolution := ""
var bilan: Dictionary = {}
var pixels: Dictionary = {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre(commande: String) -> void:
	await poser(2)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, commande + " : réponse du vrai moteur " + str(app.last_error))
	if app.timer: app.timer.stop()
	await poser(10)

func taille(v: Vector2i) -> void:
	root.size = v
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(v)
	resolution = "%dx%d" % [v.x, v.y]
	await poser(12)

func graphique() -> bool:
	return DisplayServer.get_name() != "headless"

# --- Mesure ------------------------------------------------------------------------------------------------------

## Boîte d'encre réelle (glyphes rendus par le TextServer), relative à l'origine du tracé (ligne de base).
func encre(police: Font, texte: String, corps: int) -> Rect2:
	var ts := TextServerManager.get_primary_interface()
	var ligne := TextLine.new()
	ligne.add_string(texte, police, corps)
	var x := 0.0
	var boite := Rect2()
	var vide := true
	for g: Dictionary in ts.shaped_text_get_glyphs(ligne.get_rid()):
		var rid: RID = g.get("font_rid", RID())
		var cran := Vector2i(int(g.get("font_size", corps)), 0)
		for n in maxi(1, int(g.get("repeat", 1))):
			if rid.is_valid():
				var r := encre_glyphe(ts, rid, cran, int(g.index))
				if r.size.x > 0.0 and r.size.y > 0.0:
					r.position += Vector2(x + float(g.get("x_off", 0.0)), float(g.get("y_off", 0.0)))
					boite = r if vide else boite.merge(r)
					vide = false
			x += float(g.get("advance", 0.0))
	return boite

## Encre d'un glyphe au sous-pixel, lue dans son image rendue (couverture des rangées et colonnes de bord).
func encre_glyphe(ts: TextServer, rid: RID, cran: Vector2i, index: int) -> Rect2:
	var dim := ts.font_get_glyph_size(rid, cran, index)
	if dim.x <= 0.0 or dim.y <= 0.0: return Rect2()
	var boite := Rect2(ts.font_get_glyph_offset(rid, cran, index), dim)
	var n := ts.font_get_glyph_texture_idx(rid, cran, index)
	var image: Image = ts.font_get_texture_image(rid, cran, n) if n >= 0 else null
	var uv := Rect2i(ts.font_get_glyph_uv_rect(rid, cran, index))
	verifier(image != null and not image.is_empty() and uv.size.x > 0 and Rect2i(Vector2i.ZERO, image.get_size()).encloses(uv), "image du glyphe %d lisible" % index)
	if image == null or image.is_empty() or uv.size.x <= 0 or uv.size.y <= 0 or not Rect2i(Vector2i.ZERO, image.get_size()).encloses(uv): return boite
	var haut := -1
	var bas := -1
	var gauche := -1
	var droite := -1
	var rangees := PackedFloat32Array()
	var colonnes := PackedFloat32Array()
	rangees.resize(uv.size.y)
	colonnes.resize(uv.size.x)
	for y in uv.size.y:
		for x in uv.size.x:
			var a := image.get_pixel(uv.position.x + x, uv.position.y + y).a
			rangees[y] = maxf(rangees[y], a)
			colonnes[x] = maxf(colonnes[x], a)
	for i in uv.size.y:
		if rangees[i] > 0.04:
			if haut < 0: haut = i
			bas = i
	for i in uv.size.x:
		if colonnes[i] > 0.04:
			if gauche < 0: gauche = i
			droite = i
	if haut < 0 or gauche < 0: return boite
	var e := Vector2(dim.x / uv.size.x, dim.y / uv.size.y)
	var a0 := Vector2(gauche + 1.0 - colonnes[gauche], haut + 1.0 - rangees[haut])
	var a1 := Vector2(droite + colonnes[droite], bas + rangees[bas])
	return Rect2(boite.position + a0 * e, (a1 - a0) * e)

## Origine du tracé d'un Label d'une ligne (repère du Label) : marge du style, alignement, ascent de la ligne.
func origine_label(l: Label) -> Vector2:
	var police := l.get_theme_font("font")
	var corps := l.get_theme_font_size("font_size")
	var style := l.get_theme_stylebox("normal")
	var ligne := TextLine.new()
	ligne.add_string(l.text, police, corps)
	var ts := TextServerManager.get_primary_interface()
	var asc := ts.shaped_text_get_ascent(ligne.get_rid())
	var dim := ligne.get_size()
	var marge := style.get_offset() if style != null else Vector2.ZERO
	var interieur := l.size - (style.get_minimum_size() if style != null else Vector2.ZERO)
	var o := marge
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: o.x += (interieur.x - dim.x) / 2.0
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: o.x += interieur.x - dim.x
	if l.vertical_alignment == VERTICAL_ALIGNMENT_CENTER: o.y += (interieur.y - dim.y) / 2.0
	elif l.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM: o.y += interieur.y - dim.y
	return o + Vector2(0.0, asc)

func est_lettre(t: String) -> bool:
	if t in Notation.LETTRES: return true
	var parts := t.split("/")
	return parts.size() == 2 and parts[0] in Notation.LETTRES and parts[1] in Notation.LETTRES

## Pastilles-lettres visibles sous `racine` : Label d'une lettre dont le parent (le rond) porte la méta « lettre », ou
## Label à fond qui porte lui-même la méta (ancien badge du banc du direct).
func pastilles(racine: Node, groupes: Dictionary, defaut: String) -> Array:
	var liste: Array = []
	for n in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or not est_lettre(l.text): continue
		var rond: Control = null
		if l.has_meta("lettre"): rond = l
		elif l.get_parent() is Control and (l.get_parent() as Control).has_meta("lettre") and l.text in Notation.LETTRES: rond = l.get_parent()
		if rond == null: continue
		var attendu := rond.size / 2.0
		if rond != l and rond.has_meta("incertaine"):
			var soeurs := rond.get_children().filter(func(c: Node) -> bool: return c is Label)
			attendu = Vector2(rond.size.x * (0.27 + 0.46 * float(mini(1, soeurs.find(l)))), rond.size.y / 2.0)
		var groupe := defaut
		var a: Node = l
		while a != null and a != racine.get_parent():
			var trouve := ""
			for prefixe: String in groupes:
				if str(a.name).begins_with(prefixe): trouve = groupes[prefixe]
			if not trouve.is_empty():
				groupe = trouve
				break
			a = a.get_parent()
		liste.append({"label": l, "rond": rond, "attendu": attendu, "groupe": groupe})
	return liste

func noter(groupe: String, texte: String, dx: float, dy: float, d: float) -> void:
	var cle := groupe + " @ " + resolution
	var s: Dictionary = bilan.get(cle, {"n": 0, "hors": 0, "dy_max": 0.0, "dx_max": 0.0, "part_max": 0.0, "dy_somme": 0.0, "pire": "", "d_min": 1e9, "d_max": 0.0})
	s.n += 1
	s.dy_somme += dy
	s.d_min = minf(s.d_min, d)
	s.d_max = maxf(s.d_max, d)
	var part := maxf(absf(dx), absf(dy)) / d
	if absf(dy) > absf(s.dy_max): s.dy_max = dy
	if absf(dx) > absf(s.dx_max): s.dx_max = dx
	if part > s.part_max:
		s.part_max = part
		s.pire = texte
	if absf(dx) > TOLERANCE * d or absf(dy) > TOLERANCE * d: s.hors += 1
	bilan[cle] = s

func mesurer(racine: Node, defaut: String, groupes: Dictionary = {}) -> Array:
	var liste := pastilles(racine, groupes, defaut)
	for p: Dictionary in liste:
		var l: Label = p.label
		var rond: Control = p.rond
		var police := l.get_theme_font("font")
		var corps := l.get_theme_font_size("font_size")
		var xr := rond.get_global_transform_with_canvas()
		var ecart: Vector2
		if l == rond:
			ecart = xr.basis_xform(origine_label(l) + encre(police, l.text, corps).get_center() - (p.attendu as Vector2))
		else:
			# Le rendu arrondit la position de chaque Control dans son parent (gui/common/snap_controls_to_pixels) :
			# la lettre est tracée à sa position arrondie dans le rond.
			ecart = xr.basis_xform(l.get_transform().basis_xform(origine_label(l) + encre(police, l.text, corps).get_center()) + l.position.round() - (p.attendu as Vector2))
		var d := xr.basis_xform(Vector2(0.0, rond.size.y)).length()
		noter(p.groupe, l.text, ecart.x, ecart.y, d)
	verifier(not liste.is_empty() or defaut.begins_with("Mini") or defaut.begins_with("Carte"), "%s @ %s : des pastilles-lettres à mesurer" % [defaut, resolution])
	if graphique(): await pixels_ecran(liste, defaut)
	return liste

## Médaillons du terrain du direct : badge de niveau dessiné (draw_string) sur le calque.
func mesurer_medaillons(fenetre: Control) -> void:
	var vus := 0
	for n in fenetre.find_children("*", "Button", true, false):
		if not ("calque" in n and "niveau" in n and "niveau_bas" in n) or str(n.niveau).is_empty() or not (n as Control).is_visible_in_tree(): continue
		vus += 1
		var info: Variant = n.get_meta("badge_niveau", null)
		verifier(info is Dictionary, "Match · médaillons @ %s : badge de niveau mesurable (« %s »)" % [resolution, n.niveau])
		if not info is Dictionary: continue
		var calque: Control = n.calque
		var xf := calque.get_global_transform_with_canvas()
		var e := encre(C.EXTRA_BOLD, str(info.texte), int(info.corps))
		var a: Vector2 = xf * ((info.origine as Vector2) + e.get_center())
		var b: Vector2 = xf * (info.boite as Rect2).get_center()
		noter("Match · médaillons", str(info.texte), a.x - b.x, a.y - b.y, xf.basis_xform(Vector2(0.0, (info.boite as Rect2).size.y)).length())
	verifier(vus > 0, "Match · médaillons @ %s : des badges de niveau sur le terrain" % resolution)

# --- Contrôle par les pixels et zooms (affichage graphique) -------------------------------------------------------

func _proche(a: Color, b: Color, tol: float) -> bool:
	return absf(a.r - b.r) <= tol and absf(a.g - b.g) <= tol and absf(a.b - b.b) <= tol

func pixels_ecran(liste: Array, ecran: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var vue := Rect2(Vector2.ZERO, Vector2(image.get_size()))
	var choisis: Array = []
	var textes_vus: Array = []
	for p: Dictionary in liste:
		var l: Label = p.label
		var rond: Control = p.rond
		if rond.has_meta("incertaine"): continue
		var style: StyleBox = rond.get_theme_stylebox("panel") if rond is Panel else rond.get_theme_stylebox("normal")
		if not style is StyleBoxFlat: continue
		var fond := (style as StyleBoxFlat).bg_color
		var encre_c := l.get_theme_color("font_color")
		if Vector3(fond.r - encre_c.r, fond.g - encre_c.g, fond.b - encre_c.b).length() < 0.25: continue
		var xr := rond.get_global_transform_with_canvas()
		var r: Rect2 = xr * Rect2(Vector2.ZERO, rond.size)
		if not vue.encloses(r.grow(2)): continue
		var d := r.size.y
		# Centre du rond TRACÉ (le rendu arrondit les positions des Control) : centre de la couverture du rond sur deux
		# rangées et deux colonnes à ± 0,36 × le diamètre du centre, hors de la lettre.
		var c := centre_rond(image, r.get_center(), d, fond)
		if not c.is_finite(): continue
		# Rond intact (ni recouvert, ni estompé) : son fond en haut et en bas, hors de la lettre.
		if not (_proche(image.get_pixelv(Vector2i(c + Vector2(0, -0.38 * d))), fond, .1) and _proche(image.get_pixelv(Vector2i(c + Vector2(0, 0.38 * d))), fond, .1)): continue
		# Bords de l encre au sous-pixel : couverture (0 à 1) la plus forte de chaque rangée et de chaque colonne, dans
		# un disque de 0,40 × le diamètre (le liseré anticrénelé du rond, vers 0,5, n est pas de l encre).
		var u := Vector3(encre_c.r - fond.r, encre_c.g - fond.g, encre_c.b - fond.b)
		var x0 := int(r.position.x)
		var y0 := int(r.position.y)
		var rangees := PackedFloat32Array()
		var colonnes := PackedFloat32Array()
		rangees.resize(int(r.end.y) - y0 + 2)
		colonnes.resize(int(r.end.x) - x0 + 2)
		var compte := 0
		for y in range(y0, int(r.end.y) + 1):
			for x in range(x0, int(r.end.x) + 1):
				if (Vector2(x + 0.5, y + 0.5) - c).length() > 0.40 * d: continue
				var px := image.get_pixel(x, y)
				var t := clampf(Vector3(px.r - fond.r, px.g - fond.g, px.b - fond.b).dot(u) / u.length_squared(), 0.0, 1.0)
				if t >= 0.5: compte += 1
				rangees[y - y0] = maxf(rangees[y - y0], t)
				colonnes[x - x0] = maxf(colonnes[x - x0], t)
		if compte < 4: continue
		var bords := func(profil: PackedFloat32Array) -> Vector2:
			var premier := -1
			var dernier := -1
			for i in profil.size():
				if profil[i] > 0.15:
					if premier < 0: premier = i
					dernier = i
			return Vector2(premier + 1.0 - profil[premier], dernier + profil[dernier])
		var bv: Vector2 = bords.call(rangees)
		var bh: Vector2 = bords.call(colonnes)
		var bmin := Vector2(x0 + bh.x, y0 + bv.x)
		var bmax := Vector2(x0 + bh.y, y0 + bv.y)
		var ce := (bmin + bmax) / 2.0
		var dx := ce.x - c.x
		var dy := ce.y - c.y
		var tol := maxf(TOLERANCE_PIXELS_MIN, TOLERANCE * d)
		var cle := ecran + " @ " + resolution
		var s: Dictionary = pixels.get(cle, {"n": 0, "hors": 0, "dy_max": 0.0, "dx_max": 0.0, "pire": "", "dy_somme": 0.0, "dx_somme": 0.0})
		s.n += 1
		s.dy_somme += dy
		s.dx_somme += dx
		if absf(dy) > absf(s.dy_max):
			s.dy_max = dy
			s.pire = l.text
		if absf(dx) > absf(s.dx_max): s.dx_max = dx
		if absf(dx) > tol or absf(dy) > tol:
			s.hors += 1
			print("LETTRE_PIXEL_HORS %s « %s » rond %s dx %+.1f dy %+.1f encre %s-%s (%d px) nom %s" % [cle, l.text, str(r), dx, dy, str(bmin), str(bmax), compte, str(rond.get_path()).get_file()])
		pixels[cle] = s
		if not l.text in textes_vus and choisis.size() < 8:
			textes_vus.append(l.text)
			choisis.append(r)
	if not sortie.is_empty() and not choisis.is_empty() and resolution in ["1280x720", "2560x1440"]: zoom(image, choisis, ecran)

## Centre d'un rond plein de couleur `fond` tracé autour de `c0` (diamètre `d` px) : barycentre de sa couverture
## (0 à 1 entre le décor voisin et `fond`) sur les rangées c0.y ± 0,36 d et les colonnes c0.x ± 0,36 d. La corde d'un
## cercle est symétrique autour de son centre, anticrénelage compris. Renvoie Vector2.INF si le décor n'est pas lisible.
func centre_rond(image: Image, c0: Vector2, d: float, fond: Color) -> Vector2:
	var res := Vector2.ZERO
	for axe in 2:
		var somme := 0.0
		for signe: float in [-1.0, 1.0]:
			var fixe := int(floorf((c0.y if axe == 0 else c0.x) + signe * 0.36 * d))
			var debut := int(floorf((c0.x if axe == 0 else c0.y) - 0.62 * d))
			var fin := int(ceilf((c0.x if axe == 0 else c0.y) + 0.62 * d))
			var long := image.get_width() if axe == 0 else image.get_height()
			var large := image.get_height() if axe == 0 else image.get_width()
			if debut < 0 or fin >= long or fixe < 0 or fixe >= large: return Vector2.INF
			var decor_a := image.get_pixel(debut, fixe) if axe == 0 else image.get_pixel(fixe, debut)
			var decor_b := image.get_pixel(fin, fixe) if axe == 0 else image.get_pixel(fixe, fin)
			if not _proche(decor_a, decor_b, .06): return Vector2.INF
			var u := Vector3(fond.r - decor_a.r, fond.g - decor_a.g, fond.b - decor_a.b)
			if u.length() < 0.15: return Vector2.INF
			var masse := 0.0
			var moment := 0.0
			for i in range(debut, fin + 1):
				var px := image.get_pixel(i, fixe) if axe == 0 else image.get_pixel(fixe, i)
				var t := clampf(Vector3(px.r - decor_a.r, px.g - decor_a.g, px.b - decor_a.b).dot(u) / u.length_squared(), 0.0, 1.0)
				masse += t
				moment += t * (i + 0.5)
			# Corde attendue : d × racine(1 − 0,72²) ≈ 0,694 d ; sinon autre chose est tracé là (voisin, survol).
			if absf(masse - 0.694 * d) > maxf(2.0, 0.12 * d): return Vector2.INF
			somme += moment / masse
		res[axe] = somme / 2.0
	return res

## Bande de zooms : chaque rond recadré (marge 35 %), agrandi au plus proche à 120 px de haut.
func zoom(image: Image, rects: Array, ecran: String) -> void:
	var h := 120
	var morceaux: Array[Image] = []
	var largeur := 8
	for r: Rect2 in rects:
		var z := Rect2i(r.grow(r.size.y * 0.35))
		z = z.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		var m := image.get_region(z)
		m.resize(maxi(1, int(round(float(z.size.x) * h / z.size.y))), h, Image.INTERPOLATE_NEAREST)
		morceaux.append(m)
		largeur += m.get_width() + 8
	var bande := Image.create(largeur, h + 16, false, image.get_format())
	bande.fill(Color("0e1013"))
	var x := 8
	for m in morceaux:
		bande.blit_rect(m, Rect2i(Vector2i.ZERO, m.get_size()), Vector2i(x, 8))
		x += m.get_width() + 8
	var nom := ("zoom-%s-%s.png" % [ecran, resolution]).to_lower().replace(" · ", "-").replace(" ", "-").replace("’", "").replace("'", "")
	bande.save_png(sortie.path_join(nom))
	print("LETTRE_ZOOM ", sortie.path_join(nom))

# --- Parcours ------------------------------------------------------------------------------------------------------

## Toutes les lettres (une seule note, jamais deux : décision de Léo du 04/12) à toutes les tailles de rond posées par le jeu, aux trois densités.
func banc_essai() -> void:
	var avant := C.density
	for densite: float in [0.5, 0.75, 1.0]:
		C.density = densite
		resolution = "densité %s" % densite
		var boite := Control.new()
		boite.name = "BancEssaiLettres"
		app.add_child(boite)
		var y := 0.0
		for t: float in [18.0 * 1.35, 21.0 * 1.4, 22.0 * 1.4, 28.0, 30.0, 32.0, 34.0, 36.8, 44.0, 46.0, 54.0, 64.0, 70.0]:
			var x := 0.0
			for i in Notation.LETTRES.size():
				Notation.pastille_note(boite, x, y + t / 2.0, {"bas": i, "haut": i}, t)
				x += t + 4.0
			y += t + 4.0
		await poser(2)
		var liste := pastilles(boite, {}, "Banc d'essai")
		for p: Dictionary in liste:
			var l: Label = p.label
			var police := l.get_theme_font("font")
			var corps := l.get_theme_font_size("font_size")
			var a: Vector2 = l.position.round() + l.get_transform().basis_xform(origine_label(l) + encre(police, l.text, corps).get_center())
			var b: Vector2 = p.attendu
			if p.rond != l.get_parent(): continue
			noter("Banc d'essai", l.text, a.x - b.x, a.y - b.y, (p.rond as Control).size.y)
		# 13 tailles × 18 pastilles rondes (plus de pastille double depuis le 04/12/2026 : une seule note).
		verifier(liste.size() == 13 * 18, "banc d'essai : %d lettres posées" % liste.size())
		boite.free()
	C.density = avant

func lien_club_autre() -> BaseButton:
	var adversaire := int(OS.get_environment("CD_LETTRE_ADVERSAIRE"))
	for n: Node in app.root_content.find_children("*", "BaseButton", true, false):
		if n.get_meta("entity_kind", "") == "club" and (n as Control).is_visible_in_tree() and int(n.get_meta("entity_id", "-1")) == adversaire: return n
	return null

func ecrans() -> void:
	var joueur := str((app.model.squad as Array)[0].id)
	app._navigate("Effectif")
	await poser(14)
	await mesurer(app.root_content, "Effectif")
	app._navigate("Composition")
	await poser(14)
	await mesurer(app.root_content, "Composition", {"LineupSlot": "Composition terrain", "TacticsPitch": "Composition terrain", "TacticsBench": "Composition banc", "BenchPlayer": "Composition banc", "TacticsCandidates": "Composition candidats"})
	var ancre := app.root_content.find_child("TacticsPitch", true, false) as Control
	if ancre == null: ancre = app.root_content
	var carte: Control = Carte.montrer(app, joueur, "squad", ancre)
	await poser(4)
	verifier(carte != null, "carte joueur ouverte @ " + resolution)
	if carte != null: await mesurer(carte, "Carte joueur")
	Carte.cacher(app)
	var mini: Control = MiniFiche.montrer(app, joueur, "squad", ancre)
	await poser(4)
	verifier(mini != null, "mini-fiche ouverte @ " + resolution)
	if mini != null: await mesurer(mini, "Mini-fiche")
	MiniFiche.cacher(app)
	await poser(2)
	app.navigation_controller.open_entity({"kind": "player", "id": joueur})
	await poser(14)
	await mesurer(app.root_content, "Fiche joueur")
	app._navigate("Classements")
	await poser(20)
	var lien := lien_club_autre()
	verifier(lien != null, "l'adversaire déjà affronté, cliquable au classement @ " + resolution)
	if lien == null: return
	lien.pressed.emit()
	await attendre("fiche club")
	for onglet: int in [1]:
		var bouton := app.root_content.find_child("ClubSheetTab%d" % onglet, true, false) as BaseButton
		verifier(bouton != null, "fiche club : onglet %d @ %s" % [onglet, resolution])
		if bouton == null: continue
		bouton.pressed.emit()
		await attendre("onglet %d" % onglet)
		await mesurer(app.root_content, "Fiche club effectif")

func direct() -> void:
	await taille(Vector2i(1920, 1080))
	var director := app.find_child("ContextualDirector", true, false)
	app._command("begin_match", {})
	await attendre("begin_match")
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if director != null and director.view != null and director.view.has_method("_continue") and scene is Dictionary:
		director.view._continue(true)
		await attendre("match_talk_continue")
	var limite := Time.get_ticks_msec() + 30000
	while app.find_child("ContextualLiveMatch", true, false) == null and Time.get_ticks_msec() < limite: await process_frame
	var vue := app.find_child("ContextualLiveMatch", true, false)
	verifier(vue != null and "equipe" in vue, "direct ouvert avec la fenêtre Équipe")
	if vue == null or not "equipe" in vue: return
	var fenetre: Control = vue.equipe
	limite = Time.get_ticks_msec() + 30000
	while not (app.model.get("live", {}) is Dictionary and app.model.live.get("direct") is Dictionary) and Time.get_ticks_msec() < limite: await process_frame
	await poser(10)
	var bouton: Button = vue.find_child("MatchBetweenTeam", true, false)
	if bouton == null: bouton = vue.find_child("MatchTeamButton", true, false)
	verifier(bouton != null, "bouton ÉQUIPE du direct")
	if bouton == null: return
	bouton.disabled = false
	bouton.pressed.emit()
	limite = Time.get_ticks_msec() + 30000
	while not (bool(app.model.get("live", {}).get("paused", false)) and not app.waiting) and Time.get_ticks_msec() < limite: await process_frame
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(v)
		fenetre.update_frame(app.model)
		await poser(12)
		await mesurer(fenetre, "Match · Équipe", {"TeamBenchLevel": "Match · banc"})
		mesurer_medaillons(fenetre)
		contenu_dans_cartes(fenetre, "Match · banc")
		for b: Control in cartes_banc(fenetre):
			verifier_poste(b)
			var lien := b.find_child("TeamBenchName", true, false) as Button
			if lien != null: verifier(lien.text == str(lien.accessibility_name) and not lien.text.ends_with("…"), "Match · banc @ %s : nom « %s » entier" % [resolution, lien.text])
	await banc_incertain(fenetre)

## Tout le contenu d'une carte de remplaçant (nom, poste, « ✓ Prêt », minutes) reste dans sa carte : rien ne passe
## sous la carte du dessous (défaut vu le 04/12 à 1280 × 720 : « ✓ Prêt » à moitié caché).
func contenu_dans_cartes(fenetre: Control, etape: String) -> void:
	var cartes := cartes_banc(fenetre)
	verifier(not cartes.is_empty(), "%s @ %s : cartes du banc" % [etape, resolution])
	for b: Control in cartes:
		var carte := b.get_global_rect()
		var bas := carte.position.y
		var pire := ""
		for n: Node in b.find_children("*", "Control", true, false):
			var c := n as Control
			if not c.is_visible_in_tree() or c.size.y <= 0.0: continue
			var r := c.get_global_rect()
			if r.end.y > bas:
				bas = r.end.y
				pire = str(c.name)
		verifier(bas <= carte.end.y + 0.5, "%s @ %s : contenu de %s dans sa carte (bas %.1f, « %s », carte jusqu'à %.1f)" % [etape, resolution, b.name, bas, pire, carte.end.y])

## Poste du remplaçant : entier s'il tient, sinon son sigle (« 2L »), jamais « … » ni rogné.
func verifier_poste(b: Control) -> void:
	var poste := b.find_child("TeamBenchPost", true, false) as Label
	verifier(poste != null, "Match · banc @ %s : poste de %s" % [resolution, b.name])
	if poste == null: return
	var complet := str(poste.accessibility_name)
	var largeur := poste.get_theme_font("font").get_string_size(poste.text, HORIZONTAL_ALIGNMENT_LEFT, -1, poste.get_theme_font_size("font_size")).x
	verifier(not poste.text.ends_with("…") and largeur <= poste.size.x + 1.0 and (poste.text == complet or poste.text.length() <= 3), "Match · banc @ %s : poste « %s » (de « %s ») entier ou en sigle (%.0f px dans %.0f px)" % [resolution, poste.text, complet, largeur, poste.size.x])

## Cartes des remplaçants (TeamBench16 … TeamBench23), pas leurs liens de nom.
func cartes_banc(fenetre: Control) -> Array:
	return fenetre.find_children("TeamBench*", "Button", true, false).filter(func(b: Node) -> bool: return str(b.name).trim_prefix("TeamBench").is_valid_int())

## Banc du direct, staff pas sûr (connaissance partielle des qualités : nouvelle recrue, retour de prêt) : chaque
## remplaçant garde UNE note (l'estimation du staff, décision de Léo du 04/12/2026), centrée et entière dans sa carte,
## nom entier, aux trois tailles.
func banc_incertain(fenetre: Control) -> void:
	var ids: Array = []
	for b: Node in cartes_banc(fenetre):
		var lien := b.find_child("TeamBenchName", true, false)
		if lien != null and lien.has_meta("fiche_joueur"): ids.append(str(lien.get_meta("fiche_joueur")))
	verifier(ids.size() >= 4, "Match · banc incertain : remplaçants trouvés (%d)" % ids.size())
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) in ids:
			var k: Dictionary = p.get("knowledge", {}) if p.get("knowledge") is Dictionary else {}
			k["qualitesLargeur"] = 6.0
			p["knowledge"] = k
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(v)
		fenetre.update_frame(app.model)
		await poser(12)
		var doubles := 0
		for b: Node in cartes_banc(fenetre):
			var badge := b.find_child("TeamBenchLevel", true, false) as Control
			if badge == null: continue
			var rond := badge.get_child(0) as Control if badge.get_child_count() > 0 else badge
			if rond.has_meta("incertaine"): doubles += 1
			var carte := (b as Control).get_global_rect()
			var r := rond.get_global_rect()
			var lien := b.find_child("TeamBenchName", true, false) as Control
			var nom := lien.get_global_rect() if lien != null else Rect2()
			verifier(r.position.x >= carte.position.x and r.end.x <= carte.end.x - 2.0, "Match · banc incertain @ %s : pastille « %s » entière dans la carte %s (pastille %.0f-%.0f, carte %.0f-%.0f)" % [resolution, str(badge.get_meta("lettre", "")), b.name, r.position.x, r.end.x, carte.position.x, carte.end.x])
			verifier(nom.size == Vector2.ZERO or nom.end.x <= r.position.x, "Match · banc incertain @ %s : le nom ne passe pas sous la pastille (%s : nom %.1f-%.1f « %s » corps %d, cadre %.1f, pastille dès %.1f ; bouton %s min %s mini %s échelle %s)" % [resolution, b.name, nom.position.x, nom.end.x, str(lien.get("text")) if lien != null else "", lien.get_theme_font_size("font_size") if lien != null else 0, (lien.get_parent() as Control).size.x if lien != null else 0.0, r.position.x, str(lien.size) if lien != null else "", str(lien.custom_minimum_size) if lien != null else "", str(lien.get_minimum_size()) if lien != null else "", str(lien.get_global_transform().get_scale()) if lien != null else ""])
			# Nom TOUJOURS entier (décision de Léo, 04/12) : jamais « … » ni lettres rognées ; poste entier ou son sigle.
			if lien is Button:
				var bouton := lien as Button
				var largeur := bouton.get_theme_font("font").get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bouton.get_theme_font_size("font_size")).x
				var cadre_nom := bouton.get_parent() as Control
				verifier(bouton.text == str(bouton.accessibility_name) and not bouton.text.ends_with("…") and largeur <= cadre_nom.size.x + 1.0, "Match · banc incertain @ %s : nom « %s » entier (texte %.0f px, place %.0f px)" % [resolution, bouton.text, largeur, cadre_nom.size.x])
			verifier_poste(b)
		# Staff pas sûr : UNE seule note, son estimation, sans signe (décision de Léo du 04/12/2026).
		verifier(doubles == 0, "Match · banc incertain @ %s : une seule note par remplaçant, jamais deux (%d pastilles doubles)" % [resolution, doubles])
		for b: Control in cartes_banc(fenetre):
			var badge := b.find_child("TeamBenchLevel", true, false) as Control
			if badge != null: verifier(str(badge.get_meta("lettre", "")) in Notation.LETTRES, "Match · banc incertain @ %s : note « %s » d'une seule lettre (%s)" % [resolution, str(badge.get_meta("lettre", "")), b.name])
		await mesurer(fenetre, "Match · banc incertain", {"TeamBenchLevel": "Match · banc incertain"})
		contenu_dans_cartes(fenetre, "Match · banc incertain")

func executer() -> void:
	await taille(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre("ouverture")
	if is_instance_valid(app.coach): app.coach.close()
	await banc_essai()
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(v)
		await ecrans()
	await direct()
	fin()

func fin() -> void:
	var cles := bilan.keys()
	cles.sort()
	for cle: String in cles:
		var s: Dictionary = bilan[cle]
		print("LETTRE_ECART %s : %d lettres, %d hors tolérance, dy max %+.2f px, dx max %+.2f px, dy moyen %+.2f px, pire %.1f %% du rond (« %s »), rond %.1f-%.1f px" % [cle, s.n, s.hors, s.dy_max, s.dx_max, s.dy_somme / maxf(1.0, s.n), s.part_max * 100.0, s.pire, s.d_min, s.d_max])
		verifier(s.hors == 0, "%s : %d/%d lettres décentrées de plus de 4 %% du rond (dy max %+.2f px, dx max %+.2f px, pire %.1f %% « %s »)" % [cle, s.hors, s.n, s.dy_max, s.dx_max, s.part_max * 100.0, s.pire])
	cles = pixels.keys()
	cles.sort()
	for cle: String in cles:
		var s: Dictionary = pixels[cle]
		print("LETTRE_PIXELS %s : %d ronds lus, %d hors tolérance, dy max %+.2f px (« %s »), dx max %+.2f px, dy moyen %+.2f px, dx moyen %+.2f px" % [cle, s.n, s.hors, s.dy_max, s.pire, s.dx_max, s.dy_somme / maxf(1.0, s.n), s.dx_somme / maxf(1.0, s.n)])
		verifier(s.hors == 0, "pixels %s : %d/%d lettres décentrées (dy max %+.1f px « %s », dx max %+.1f px)" % [cle, s.hors, s.n, s.dy_max, s.pire, s.dx_max])
	print("LETTRE ", JSON.stringify({"controles": controles, "echecs": echecs}))
	if app != null: app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
