extends RefCounted
## Composition, terrain vertical vert (Léo, 21/11/2026) : terrain plein cadre vu du dessus, gazon du direct 2D, cartes
## flottantes. Maquette A « la feuille, comme FM » (07/12/2026) : le niveau en grand sur chaque maillot, à côté du
## portrait, et sous le nom la condition et le moral. L'attaque va vers le haut, les avants devant (en haut), l'arrière
## au fond (en bas, devant notre en-but). La liste de droite est dans tactics_liste.gd ; ici restent aussi les doublures,
## le glisser (aperçu, pastille de dépôt, panneau « Hors groupe ») et le visage de moral. Clics et touches (Espace
## prendre / poser, Suppr libérer, I carte joueur, Maj+Entrée fiche) : tactics_canvas.gd.
## Exemple : `Vertical.build(app, page, choisir, clavier, avis, bleus, 1301.0)`.
const Sante = preload("res://ui/pastilles_sante.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Brassard = preload("res://ui/immersive08/consignes_brassard.gd")
const SousPages = preload("res://ui/immersive08/tactics_sous_pages.gd")
const Poste = preload("res://ui/immersive08/tactics_poste.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Visuels = preload("res://ui/contextual/training_visuels.gd")
const Terrain2D = preload("res://ui/contextual/match_terrain_2d.gd")
const Discussion = preload("res://ui/discussion_joueur.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")

## Bandeau du terrain (titre, légende) au-dessus de la pelouse.
const BANDEAU := Rect2(0, 190, 770, 40)
const TERRAIN := Rect2(0, 238, 770, 1060)
const DROITE := 794.0

## Mètres : en-buts de 5 m (lisibles sans écraser le jeu), 100 m entre les lignes d'essai, 70 m de large.
const EN_BUT := 5.0
const LONGUEUR := 110.0
const LARGEUR := 70.0

## Place de chaque numéro : x en fraction de la largeur, y en fraction de la hauteur (0 = en haut, en-but adverse).
## Schéma de jeu, attaque vers le haut : avants devant (1-2-3, 4-5, 6-8-7), charnière, centres et ailiers, arrière au fond.
## Rangées du pack et demi de mêlée espacées d'au moins une hauteur de carte (0,126 × 1060 > 132) : deux cartes voisines
## ne se chevauchent jamais, un clic au bas d'une plaque ne choisit pas le joueur de la rangée suivante.
const PLACES := {1: Vector2(.27, .19), 2: Vector2(.5, .19), 3: Vector2(.73, .19), 4: Vector2(.38, .316), 5: Vector2(.62, .316),
	6: Vector2(.2, .442), 8: Vector2(.5, .442), 7: Vector2(.8, .442), 9: Vector2(.38, .568), 10: Vector2(.63, .65),
	11: Vector2(.11, .78), 12: Vector2(.37, .78), 13: Vector2(.63, .78), 14: Vector2(.89, .78), 15: Vector2(.5, .905)}
## Taille d'une carte du XV (unités du gabarit) ; petite fenêtre : un peu plus large, la police y a un plancher.
const CARTE := Vector2(156, 128)
const CARTE_COMPACTE := Vector2(180, 128)
## Petite fenêtre : cartes plus larges, les rangs serrés s'écartent d'autant (aucune carte sur une autre ni hors terrain).
const PLACES_COMPACTES := {1: .26, 3: .74, 11: .12, 14: .88}

# --- Terrain ---------------------------------------------------------------------------------------------------------

## Pelouse vue du dessus, plein cadre (la largeur s'étire un peu au-delà de l'échelle pour remplir la colonne) : bandes de tonte de 10 m, lignes blanches du XV (essai, 22 m,
## 10 m en tirets, médiane, 5 m et 15 m en tirets, poteaux), en-buts plus sombres.
class Pelouse extends Control:
	## Rectangle du terrain dans le contrôle (pixels), en-buts compris.
	var cadre := Rect2()

	func point(x_m: float, y_m: float) -> Vector2:
		# y_m : 0 = fond de l'en-but adverse (haut), LONGUEUR = fond de notre en-but (bas).
		return cadre.position + Vector2(x_m / LARGEUR * cadre.size.x, y_m / LONGUEUR * cadre.size.y)

	func _quad(y0: float, y1: float, couleur: Color) -> void:
		draw_colored_polygon(PackedVector2Array([point(0, y0), point(LARGEUR, y0), point(LARGEUR, y1), point(0, y1)]), couleur)

	func _ligne(y_m: float, couleur: Color, epaisseur: float, tirets: bool = false) -> void:
		if tirets: draw_dashed_line(point(0, y_m), point(LARGEUR, y_m), couleur, epaisseur, maxf(4.0, C.px(14)))
		else: draw_line(point(0, y_m), point(LARGEUR, y_m), couleur, epaisseur, true)

	func _draw() -> void:
		var fine := maxf(1.5, C.px(3))
		# Gazon et bandes de tonte (10 m), en-buts assombris.
		_quad(0, LONGUEUR, Terrain2D.GAZON)
		for k in 10:
			if k % 2 == 1: _quad(EN_BUT + k * 10.0, EN_BUT + (k + 1) * 10.0, Terrain2D.GAZON_TONTE)
		_quad(0, EN_BUT, Color(0, 0, 0, .14))
		_quad(LONGUEUR - EN_BUT, LONGUEUR, Color(0, 0, 0, .14))
		var blanc := Color(1, 1, 1, .92)
		var pale := Color(1, 1, 1, .6)
		# Lignes pleines : ballon mort, essai, 22 m, médiane ; tirets : 10 m, 5 m devant l'essai.
		for y: float in [0.0, LONGUEUR]: _ligne(y, blanc, fine)
		for y: float in [EN_BUT, LONGUEUR - EN_BUT]: _ligne(y, blanc, fine * 1.4)
		for y: float in [EN_BUT + 22.0, LONGUEUR - EN_BUT - 22.0, LONGUEUR / 2.0]: _ligne(y, blanc, fine)
		for y: float in [EN_BUT + 40.0, LONGUEUR - EN_BUT - 40.0]: _ligne(y, pale, fine, true)
		for y: float in [EN_BUT + 5.0, LONGUEUR - EN_BUT - 5.0]: _ligne(y, pale, fine * .8, true)
		# Touches, puis lignes des 5 m et des 15 m parallèles à la touche (tirets).
		draw_line(point(0, 0), point(0, LONGUEUR), blanc, fine, true)
		draw_line(point(LARGEUR, 0), point(LARGEUR, LONGUEUR), blanc, fine, true)
		for x: float in [5.0, 15.0, LARGEUR - 15.0, LARGEUR - 5.0]:
			draw_dashed_line(point(x, EN_BUT), point(x, LONGUEUR - EN_BUT), Color(1, 1, 1, .32), fine * .8, maxf(4.0, C.px(14)))
		# Poteaux (5,6 m entre les montants) sur chaque ligne d'essai.
		for y: float in [EN_BUT, LONGUEUR - EN_BUT]:
			var a := point(LARGEUR / 2.0 - 2.8, y)
			var b := point(LARGEUR / 2.0 + 2.8, y)
			draw_line(a, b, Charte.IVOIRE, fine * 2.2, true)
			for p: Vector2 in [a, b]: draw_circle(p, fine * 2.4, Charte.IVOIRE)

static func _pelouse(page: Control, zone: Rect2) -> Pelouse:
	var pelouse := Pelouse.new()
	pelouse.name = "TacticsPitch"
	pelouse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(pelouse)
	D.place(pelouse, zone)
	pelouse.cadre = Rect2(Vector2.ZERO, zone.size * C.density)
	return pelouse

## Repères sans phrase : « XV DE DÉPART » au-dessus du terrain, flèche d'attaque sur l'en-but adverse (en haut), à côté
## des poteaux.
static func _reperes(page: Control, pelouse: Pelouse) -> void:
	var t := Kit.titre(page, 0, BANDEAU.position.y + 32, "XV DE DÉPART", 28, 300)
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	t.name = "TacticsPitchTitle"
	# Sens d'attaque : pastille sur l'en-but adverse, à droite des poteaux.
	var haut := pelouse.point(LARGEUR * .77, EN_BUT * .5) / C.density + TERRAIN.position
	var large := Kit.largeur("▲ ATTAQUE", 17) + 28
	var fleche := D.rect(page, Rect2(haut.x - large / 2.0, haut.y - 16, large, 32), Color(Charte.PANNEAU, .88), Charte.RAYON_PILULE)
	fleche.name = "TacticsAttackDirection"
	fleche.mouse_filter = Control.MOUSE_FILTER_PASS
	fleche.tooltip_text = "Sens de l’attaque"
	D.text(fleche, large / 2.0, 23, "▲ ATTAQUE", 17, Charte.CONDITION, 700, large - 4, HORIZONTAL_ALIGNMENT_CENTER, true)

## Centre d'un numéro (unités du gabarit, dans la page).
static func _place(pelouse: Pelouse, numero: int) -> Vector2:
	var f: Vector2 = PLACES[numero]
	if C.dense(): f.x = float(PLACES_COMPACTES.get(numero, f.x))
	return pelouse.point(f.x * LARGEUR, f.y * LONGUEUR) / C.density + TERRAIN.position

# --- Cartes du XV ----------------------------------------------------------------------------------------------------

## Terrain jusqu'à `bas` (unités de la page) et les quinze maillots.
static func build(app: Control, page: Control, choisir: Callable, clavier: Callable, avis: Dictionary, bleus: Dictionary, bas: float) -> void:
	var pelouse := _pelouse(page, Rect2(TERRAIN.position, Vector2(TERRAIN.size.x, bas - TERRAIN.position.y)))
	var pris: Dictionary = Selection.state(app).get("pris", {}) if Selection.state(app).get("pris") is Dictionary else {}
	for numero: int in range(1, 16):
		var taille := CARTE_COMPACTE if C.dense() else CARTE
		carte(app, page, Rect2(_place(pelouse, numero) - taille / 2.0, taille), numero - 1, choisir, clavier, avis, bleus, pris)
	_reperes(page, pelouse)

## Portrait rond à anneau de condition, transparent à la souris (l'anneau dessiné arrêtait les clics et le glisser).
static func _portrait(person: Dictionary, cote: float) -> Control:
	var portrait := Visuels.portrait_anneau(person, cote * C.density, maxf(3.0, 4.0 * C.density))
	_transparent(portrait)
	return portrait

static func _transparent(noeud: Node) -> void:
	if noeud is Control: (noeud as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for enfant in noeud.get_children(): _transparent(enfant)

## Nom court en entier : la taille descend jusqu'à 13 plutôt que de couper.
static func _taille_nom(texte: String, largeur: float, taille: int) -> int:
	var t := taille
	while t > 13 and Kit.largeur(texte, t) > largeur: t -= 1
	return t

## Au moins une place de la feuille est prise.
static func _entamee(model: Dictionary) -> bool:
	return model.get("selection", {}).get("slots", []).any(func(s: Dictionary): return s.get("playerId") != null)

## Carte d'une place du XV : portrait rond (anneau = condition) et niveau au poste en grand, ovale du numéro aux
## couleurs du club, nom entier (clic = fiche, (i) = carte joueur), puis condition, « 2e » / « Dép. » et moral.
## Le (i) suit le nom quand les deux tiennent dans la carte ; sinon (toujours en petite fenêtre) il ferme la ligne du
## dessous, jamais sur le nom du voisin ni hors du terrain.
static func carte(app: Control, page: Control, zone: Rect2, slot: int, choisir: Callable, clavier: Callable, avis: Dictionary, bleus: Dictionary, pris: Dictionary) -> Button:
	var person := Selection.occupant(app.model, slot)
	var id := str(person.get("id", ""))
	var choisi: bool = app.selected_slot == slot
	var bouton := Selection.PlayerButton.new()
	bouton.name = "LineupSlot%02d" % (slot + 1)
	var w := zone.size.x
	var h := zone.size.y
	var remplacer := Selection.a_remplacer(app.model, slot)
	# Place qui bloque la feuille : contour rouge (pas sur une feuille toute vide, où toutes le seraient).
	var alerte := remplacer or (person.is_empty() and _entamee(app.model))
	var bord := Charte.DORE if choisi else Charte.PERTE if alerte else Color.TRANSPARENT
	bouton.set_meta("a_revoir", alerte)
	# Carte transparente : seule la plaque du nom est pleine (le gazon reste visible autour du portrait).
	var normal := C.box(Color.TRANSPARENT, bord, Charte.RAYON_CARTE, 0)
	normal.set_border_width_all(3 if choisi or alerte else 0)
	# Voile de survol sur une carte transparente : pas une tuile, donc sans ombre (celle de la plaque suffit).
	var survol := Charte.sans_ombre(C.box(Color(1, 1, 1, .1), bord, Charte.RAYON_CARTE, 0))
	survol.set_border_width_all(3 if choisi or alerte else 0)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	for etat in ["normal", "pressed", "disabled"]: bouton.add_theme_stylebox_override(etat, normal)
	bouton.add_theme_stylebox_override("hover", survol)
	bouton.add_theme_stylebox_override("hover_pressed", survol)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	page.add_child(bouton)
	D.place(bouton, zone)
	Selection.wire(bouton, app, id, slot, slot, str(person.get("name", "Poste vacant")))
	glisser(app, bouton, person, true)
	var bas_y := h - 58.0
	var cote := bas_y - 4.0
	var accessible := "Poste n° %d · " % (slot + 1)
	if person.is_empty():
		var vide := D.rect(bouton, Rect2((w - cote) / 2.0, 2, cote, cote), Color(Charte.PANNEAU, .7), Charte.RAYON_PILULE, Charte.IVOIRE_2)
		vide.name = "TacticsEmpty%02d" % (slot + 1)
		D.text(vide, cote / 2.0, cote / 2.0 + 9, str(slot + 1), 26, Charte.IVOIRE, 700, cote, HORIZONTAL_ALIGNMENT_CENTER, true)
		var pilule_v := D.rect(bouton, Rect2(4, cote + 12, w - 8, 30), Color(Charte.PANNEAU, .88), Charte.RAYON_PILULE)
		pilule_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(pilule_v, (w - 8) / 2.0, 21, "Poste vide", 16, Charte.PERTE, 700, w - 12, HORIZONTAL_ALIGNMENT_CENTER, true)
		accessible += "vide"
	else:
		var portrait := _portrait(person, cote)
		portrait.name = "TacticsFace%02d" % (slot + 1)
		bouton.add_child(portrait)
		var px := w / 2.0 - cote + 10.0
		portrait.position = Vector2(px, 2) * C.density
		portrait.size = Vector2(cote, cote) * C.density
		Kit.ovale(bouton, Rect2(px - 12, cote - 20, 36, 24), str(slot + 1), app.accent)
		var court := Kit.casse(str(person.get("name", "")), true)
		var pilule := D.rect(bouton, Rect2(2, bas_y, w - 4, h - bas_y - 2), Color(Charte.PANNEAU, .9), Charte.RAYON_CARTE)
		pilule.name = "TacticsCardPlate%02d" % (slot + 1)
		pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Nom entier : à défaut de place (petite fenêtre), le nom de famille seul plutôt qu'un nom coupé.
		var taille := _taille_nom(court, w - 16, 18)
		var cote_info := maxf(14.0, C.px(18)) / C.density
		var apres := 4.0 / C.density + cote_info
		# Grand écran : un nom long rétrécit un peu pour que son (i) reste à côté, comme les autres.
		while not C.dense() and taille > 15 and Kit.largeur(court, taille) + 6 + apres > w - 4: taille -= 1
		if Kit.largeur(court, taille) + 2 > w - 6 and court.find(". ") > 0: court = court.substr(court.find(". ") + 2)
		var largeur_nom := minf(w - 6, Kit.largeur(court, taille) + (2 if C.dense() else 6))
		var nom := Kit.nom(app, bouton, Rect2((w - largeur_nom) / 2.0, bas_y + (-1 if C.dense() else 1), largeur_nom, 28), court, id, "TacticsName%02d" % (slot + 1), Charte.IVOIRE, taille)
		var avec_info := largeur_nom + apres
		var info_dessous := C.dense() or avec_info > w - 4
		# Nom long : le couple nom + (i) glisse vers la gauche pour rester dans la carte.
		if not info_dessous: nom.position.x = minf(nom.position.x, (w - 2 - avec_info) * C.density)
		var note := Selection.lettre(app.model, person, slot)
		var familiarite := Selection.familiarite(app.model, person, slot)
		# Sous le nom : condition (couleur), poste d'appoint, visage du moral (pas à 1280, comme la maquette).
		var forme: Variant = person.get("condition")
		var texte_forme := "%d %%" % roundi(float(forme)) if forme is int or forme is float else ""
		var palier: Variant = null if C.dense() or Selection.nation(app) else palier_moral(_relation(app, id))
		# Blessé, suspendu ou absent : sa forme et son sourire n'apprennent rien, la place est à remplacer.
		var mot_remplacer := ("Remplacer" if C.dense() else "À remplacer") if remplacer else ""
		if remplacer:
			texte_forme = ""
			palier = null
			familiarite = -1
		var marque_l := Poste.largeur_marque(familiarite, true) if familiarite in [1, 2] else 0.0
		var morceaux: Array[float] = []
		if remplacer: morceaux.append(Kit.largeur(mot_remplacer, 17) + 6)
		if not texte_forme.is_empty(): morceaux.append(Kit.largeur(texte_forme, 17) + 6)
		if marque_l > 0: morceaux.append(marque_l)
		if palier != null: morceaux.append(22.0)
		if info_dessous: morceaux.append(cote_info)
		var total := maxf(0.0, morceaux.size() - 1) * 6.0
		for l: float in morceaux: total += l
		var x := (w - total) / 2.0
		var y := bas_y + (32.0 if C.dense() else 30.0)  # petite fenêtre : la condition ne colle pas au nom
		if remplacer:
			var lr := Kit.largeur(mot_remplacer, 17) + 6
			var a_faire := D.text(bouton, x, y + 18, mot_remplacer, 17, Charte.PERTE, 700, lr, HORIZONTAL_ALIGNMENT_LEFT, true)
			a_faire.name = "TacticsRemplacer%02d" % (slot + 1)
			a_faire.add_theme_font_override("font", Kit.texte_gras())
			x += lr + 6
		if not texte_forme.is_empty():
			var lf := Kit.largeur(texte_forme, 17) + 6
			var cond := D.text(bouton, x, y + 18, texte_forme, 17, Visuels.couleur_condition(float(forme)), 700, lf, HORIZONTAL_ALIGNMENT_LEFT, true)
			cond.name = "TacticsCondition%02d" % (slot + 1)
			cond.add_theme_font_override("font", Kit.texte_gras())
			x += lf + 6
		var marque := Rect2()
		if marque_l > 0:
			marque = Rect2(x, y + 1, marque_l, 22)
			x += marque_l + 6
		if palier != null:
			humeur(bouton, Rect2(x, y + 1, 22, 22), int(palier)).name = "TacticsMood%02d" % (slot + 1)
			x += 22.0 + 6
		if info_dessous: Carte.deplacer_info(nom, Vector2(x, y + 12 - cote_info / 2.0) * C.density - nom.position)
		var d := 48.0
		Poste.poser(bouton, Rect2(w / 2.0 + 8.0, (cote - d / 1.6) / 2.0 + 2.0, d, d / 1.6), note, familiarite, "TacticsPositionRating%02d" % (slot + 1), false, true, false, marque)
		# Santé : UNE seule pastille au plus, à gauche du portrait (sous le repère d'avis du staff).
		Sante.une(app, bouton, maxf(2.0, px - Sante.taille().x + 8.0), 28.0 if avis.has(slot) else 6.0, person)
		var sante := Sante.etats(app, person)
		accessible += "%s · %s" % [str(person.get("name", "")), Poste.accessible(note, familiarite)]
		# Brassard : « C » au bas du portrait, à droite (le numéro est à gauche), « V » pour le vice (consignes_brassard.gd).
		var brassard := "" if Selection.nation(app) else Brassard.marque(app, id)
		if not brassard.is_empty():
			var capitaine := brassard == "C"
			# Au moins 16 px réels ; le « V » sombre garde un filet ivoire pour se détacher d'un portrait sombre.
			var bl := maxf(30.0, 18.0 / C.density)
			var bh := maxf(26.0, 16.0 / C.density)
			var puce_b := Kit.puce(bouton, Rect2(w / 2.0 + 4.0 - bl, cote + 2.0 - bh, bl, bh), brassard, Charte.IVOIRE if capitaine else Charte.PANNEAU_3, Charte.ENCRE if capitaine else Charte.IVOIRE, "TacticsBrassard%02d" % (slot + 1))
			puce_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not capitaine: puce_b.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU_3, Charte.IVOIRE, Charte.RAYON_PETIT, 0))
			accessible += " · capitaine" if capitaine else " · vice-capitaine"
		if not sante.is_empty(): accessible += " · " + Sante.mot(sante[0]).to_lower()
		if remplacer: accessible += " · à remplacer"
		if not texte_forme.is_empty(): accessible += " · condition " + texte_forme
		if palier != null: accessible += " · moral : " + mot_moral(int(palier)).to_lower()
	if avis.has(slot):
		Kit.puce(bouton, Rect2(2, 2, 22, 24), "!", Charte.INTENSIF, Charte.ENCRE, "TacticsStaffAdviceMark%02d" % (slot + 1))
		accessible += " · " + str(avis[slot])
	if bleus.has(slot):
		Kit.puce(bouton, Rect2(w - 28, 2, 28, 22), "33", Charte.MORAL, Charte.ENCRE, "TacticsBleusMark%02d" % (slot + 1))
		accessible += " · liste des 33 : doit souffler"
	if not pris.is_empty():
		if str(pris.get("player_id", "")) == id and not id.is_empty():
			D.rect(bouton, Rect2(0, 0, w, 4), Charte.IVOIRE, Charte.RAYON_PILULE).name = "TacticsPris%02d" % (slot + 1)
		elif Selection.can_drop(app, Selection.payload(app, str(pris.get("player_id", "")), int(pris.get("source", -1))), slot):
			D.rect(bouton, Rect2(0, h - 4, w, 4), Charte.CONDITION, Charte.RAYON_PILULE).name = "TacticsCible%02d" % (slot + 1)
	bouton.accessibility_name = accessible
	bouton.pressed.connect(func(): choisir.call(slot))
	bouton.gui_input.connect(func(event: InputEvent): clavier.call(event, slot, bouton))
	return bouton

# --- Moral (visage du vestiaire) --------------------------------------------------------------------------------------

## Visage dessiné du moral : couleur de l'attitude, bouche du sourire à la moue (jamais la couleur seule).
class Humeur extends Control:
	var palier := 2
	var couleur := Charte.IVOIRE_2
	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		var centre := size / 2.0
		draw_circle(centre, r, couleur, true, -1.0, true)
		var epaisseur := maxf(1.2, r * .16)
		for sens: float in [-1.0, 1.0]:
			draw_circle(centre + Vector2(sens * r * .34, -r * .22), maxf(1.0, r * .13), Charte.ENCRE, true, -1.0, true)
		var courbe: float = [-.34, -.22, 0.0, .1, .22, .36][clampi(palier, 0, 5)]
		var points := PackedVector2Array()
		for i in 9:
			var t := i / 4.0 - 1.0
			points.append(centre + Vector2(t * r * .46, r * .36 + courbe * r * (0.6 - t * t)))
		draw_polyline(points, Charte.ENCRE, epaisseur, true)

static func humeur(parent: Control, zone: Rect2, palier: int) -> Humeur:
	var visage := Humeur.new()
	visage.palier = palier
	visage.couleur = couleur_moral(palier)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(visage)
	D.place(visage, zone)
	return visage

static func mot_moral(palier: int) -> String:
	return str(Discussion.ATTITUDES[clampi(palier, 0, Discussion.ATTITUDES.size() - 1)][0])

static func couleur_moral(palier: int) -> Color:
	return Discussion.ATTITUDES[clampi(palier, 0, Discussion.ATTITUDES.size() - 1)][1]

## Palier d'attitude (0 à 5) d'une entrée du vestiaire, comme la discussion avec le joueur ; null sans donnée.
static func palier_moral(relation: Variant) -> Variant:
	if not relation is Dictionary: return null
	var discussion: Variant = relation.get("discussion")
	if discussion is Dictionary and (discussion.get("attitude") is int or discussion.get("attitude") is float): return int(discussion.attitude)
	var score: Variant = relation.get("score")
	return Discussion.palier(score) if score is int or score is float else null

static func _relation(app: Control, id: String) -> Variant:
	var vie: Variant = app.model.get("clubLife", {})
	var relations: Variant = vie.get("relationships", {}) if vie is Dictionary else {}
	if relations is Dictionary:
		for p: Variant in relations.get("players", []):
			if p is Dictionary and str(p.get("id", "")) == id: return p
	return null

# --- Doublures en cases colorées -------------------------------------------------------------------------------------

static func _comptes(app: Control) -> Dictionary:
	var comptes := {}
	for poste in range(1, 16): comptes[poste] = 0
	for slot in 23:
		var person := Selection.occupant(app.model, slot)
		if person.is_empty(): continue
		for poste in _postes(person):
			if comptes.has(poste): comptes[poste] += 1
	return comptes

## Postes (1 à 15) doublés par un joueur du métier sur la feuille.
static func postes_doubles(app: Control) -> int:
	return _comptes(app).values().filter(func(n: int): return n >= 2).size()

## Pour chaque poste, nombre de joueurs du métier sur la feuille : vert ≥ 2, orange 1 (« seul »), rouge 0 ; le chiffre
## porte toujours l'info (jamais la couleur seule). Une case choisit le poste (ses candidats dessous).
static func doublures(app: Control, page: Control, zone: Rect2, choisir: Callable) -> Panel:
	var bloc := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "TacticsDepth"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var t := Kit.titre(bloc, 24, 34, "DOUBLURES", 24, 220)
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	if not Selection.nation(app) and not SousPages.rotation(app).is_empty():
		Kit.lien(bloc, Rect2(zone.size.x - 22, 6, 0, 36), "Rotation première ligne →",
			func(): SousPages.ouvrir(app, "rotation"), "TacticsRotationOpen", 20, true)
	var comptes := _comptes(app)
	var seuls := 0
	for poste in range(1, 16):
		if int(comptes[poste]) <= 1: seuls += 1
	var resume := _chip(bloc, Rect2(240, 10, 130, 30), ("✓ 15/15" if seuls == 0 else "! %d seul%s" % [seuls, "s" if seuls > 1 else ""]), Charte.CONDITION if seuls == 0 else Charte.INTENSIF, "TacticsDepthSummary")
	resume.tooltip_text = "Postes doublés par un joueur du métier"
	var ecart := 6.0
	var cw := (zone.size.x - 44 - 14 * ecart) / 15.0
	var ch := zone.size.y - 52 - 6
	for poste in range(1, 16):
		var place := Rect2(22 + (poste - 1) * (cw + ecart), 50, cw, ch)
		var compte: int = comptes[poste]
		var couleur := Charte.CONDITION if compte >= 2 else (Charte.INTENSIF if compte == 1 else Charte.PERTE)
		var case_ := Button.new()
		case_.name = "TacticsDepth%02d" % poste
		var choisi: bool = app.selected_slot == poste - 1
		var normal := C.box(Color(couleur, .16), Charte.IVOIRE if choisi else Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
		normal.set_border_width_all(2 if choisi else 0)
		var survol := C.box(Color(couleur, .3), Charte.IVOIRE if choisi else Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
		survol.set_border_width_all(2 if choisi else 0)
		var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
		focus.set_border_width_all(2)
		for etat in ["normal", "pressed", "disabled"]: case_.add_theme_stylebox_override(etat, normal)
		case_.add_theme_stylebox_override("hover", survol)
		case_.add_theme_stylebox_override("hover_pressed", survol)
		case_.add_theme_stylebox_override("focus", focus)
		case_.focus_mode = Control.FOCUS_ALL
		case_.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bloc.add_child(case_)
		D.place(case_, place)
		D.rect(case_, Rect2(0, 0, cw, 5), couleur, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(case_, cw / 2.0, ch * .5 + 4, str(poste), 24, Charte.IVOIRE, 700, cw - 4, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_GRAS)
		var c := D.text(case_, cw / 2.0, ch - 8, "×%d" % compte, 17, couleur, 700, cw - 4, HORIZONTAL_ALIGNMENT_CENTER, true)
		c.add_theme_font_override("font", Kit.texte_gras())
		case_.accessibility_name = "Poste n° %d · %d joueur%s du métier sur la feuille" % [poste, compte, "s" if compte > 1 else ""]
		case_.tooltip_text = case_.accessibility_name
		case_.pressed.connect(func(): choisir.call(poste - 1))
	return bloc

static func _chip(parent: Control, zone: Rect2, texte: String, couleur: Color, id: String) -> Panel:
	var p := D.rect(parent, zone, Color(couleur, .2), Charte.RAYON_PILULE)
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var l := D.text(p, zone.size.x / 2.0, zone.size.y / 2.0 + 7, texte, 18, couleur, 700, zone.size.x - 8, HORIZONTAL_ALIGNMENT_CENTER, true)
	l.add_theme_font_override("font", Kit.texte_gras())
	return p

static func _postes(person: Dictionary) -> Array[int]:
	var result: Array[int] = []
	var principal: Variant = person.get("primaryPosition")
	if principal is int or principal is float: result.append(int(principal))
	for autre: Variant in person.get("secondaryPositions", []):
		if (autre is int or autre is float) and int(autre) not in result: result.append(int(autre))
	return result

# --- Glisser : aperçu qui suit la souris, pastille au poste sur la place survolée -------------------------------------

## Tuile qui suit la souris pendant un glisser : portrait rond, nom et niveau au poste principal.
static func apercu_glisser(person: Dictionary, model: Dictionary = {}) -> Control:
	var boite := Control.new()
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var court := Kit.casse(str(person.get("name", "")), true)
	var l := Kit.largeur(court, 17) + 90 + 44
	var fond := D.rect(boite, Rect2(-30, -30, l, 60), Color(Charte.PANNEAU_3, .95), Charte.RAYON_PILULE, Charte.CONDITION)
	fond.name = "TacticsDragTile"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := _portrait(person, 52)
	fond.add_child(portrait)
	portrait.position = Vector2(4, 4) * C.density
	portrait.size = Vector2(52, 52) * C.density
	D.text(fond, 64, 37, court, 17, Charte.IVOIRE, 700, l - 114, HORIZONTAL_ALIGNMENT_LEFT, true)
	if not model.is_empty(): Poste.poser(fond, Rect2(l - 46, 19, 36, 22), Selection.lettre_principale(model, person), 3, "TacticsDragRating")
	boite.modulate = Color(1, 1, 1, .92)
	return boite

## Sur la place survolée : la pastille au poste du joueur traîné (note à ce poste + 2e poste / dépanne).
static func apercu_depot(app: Control, bouton: Control, data: Variant) -> void:
	if not data is Dictionary: return
	var slot := int(bouton.get("target_slot"))
	var person := Selection.player(app.model, str(data.get("player_id", "")))
	if person.is_empty(): return
	var w := bouton.size.x / C.density
	var h := bouton.size.y / C.density
	var note := Selection.lettre(app.model, person, slot) if slot < 15 else Selection.lettre_principale(app.model, person)
	var familiarite := Selection.familiarite(app.model, person, slot) if slot < 15 else 3
	var l := minf(w - 8, Poste.largeur(note, familiarite, 22, true) + 16)
	var cadre := D.rect(bouton, Rect2((w - l) / 2.0, h / 2.0 - 18, l, 36), Color(Charte.PANNEAU, .94), Charte.RAYON_PILULE, Charte.CONDITION)
	cadre.name = "TacticsDropPreview"
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Poste.poser(cadre, Rect2(8, 7, l - 16, 22), note, familiarite, "TacticsDropRating", false, true)

## Branche l'aperçu du glisser et la pastille de dépôt sur une place (terrain, banc) ou une tuile.
static func glisser(app: Control, bouton: Control, person: Dictionary, place: bool) -> void:
	if not person.is_empty(): bouton.set("make_preview", func(): return apercu_glisser(person, app.model))
	if place: bouton.set("apercu_depot", func(b: Control, data: Variant): apercu_depot(app, b, data))

# --- Hors groupe ---------------------------------------------------------------------------------------------------

const LIGNES := [["tous", "Tous", []], ["1re", "1re ligne", [1, 2, 3]], ["2e", "2e ligne", [4, 5]], ["3e", "3e ligne", [6, 7, 8]],
	["demis", "Demis", [9, 10]], ["arrieres", "Trois-quarts", [11, 12, 13, 14, 15]]]

static func principal(person: Dictionary) -> int:
	var p: Variant = person.get("primaryPosition")
	return int(p) if (p is int or p is float) else 99

static func hors_groupe_joueurs(app: Control) -> Array:
	var liste: Array = []
	for person: Variant in app.model.get("squad", []):
		if person is Dictionary and Selection.source(app.model, str(person.get("id", ""))) < 0: liste.append(person)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := principal(a)
		var pb := principal(b)
		return pa < pb if pa != pb else str(a.get("name", "")) < str(b.get("name", "")))
	return liste

## Pilule d'onglet ou de filtre : aplat si active.
static func styler_pilule(bouton: Button, actif: bool, couleur: Color = Charte.IVOIRE) -> void:
	var fond := C.box(couleur if actif else Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	for etat in ["normal", "pressed", "hover_pressed"]: bouton.add_theme_stylebox_override(etat, fond)
	bouton.add_theme_stylebox_override("hover", fond if actif else C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## Panneau « Hors groupe » : reçoit un joueur de la feuille glissé dessus (il quitte la feuille, sa place reste vide).
class DepotHorsGroupe extends Panel:
	var app: Control
	var survol := false
	var voile: Panel
	## Contour vert du dépôt, posé au-dessus des lignes (appelé une fois le contenu construit).
	func poser_voile() -> void:
		voile = Panel.new()
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bord := StyleBoxFlat.new()
		bord.bg_color = Color(Charte.CONDITION, .08)
		bord.border_color = Charte.CONDITION
		bord.set_border_width_all(3)
		bord.set_corner_radius_all(int(Charte.RAYON_PETIT * C.density))
		voile.add_theme_stylebox_override("panel", bord)
		voile.visible = false
		voile.z_index = 2
		add_child(voile)
		voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _marquer(ok: bool) -> void:
		survol = ok
		if voile != null: voile.visible = ok
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		var Sel: Script = load("res://ui/immersive08/tactics_selection.gd")
		var ok: bool = data is Dictionary and data.get("kind") == "tactics_player" and int(data.get("source_slot", -1)) >= 0 and Sel.editable(app)
		if ok != survol: _marquer(ok)
		return ok
	func _drop_data(_at: Vector2, data: Variant) -> void:
		var ok := _can_drop_data(_at, data)
		_marquer(false)
		if not ok: return
		var slot := int(data.source_slot)
		var lecture: Variant = app.management_ui.get("tactics_reading")
		if lecture is Dictionary: lecture["message"] = "Poste n° %d libéré." % (slot + 1)
		app._command("set_lineup", {"playerId": null, "slot": slot})
	func _notification(what: int) -> void:
		if (what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT) and survol: _marquer(false)
