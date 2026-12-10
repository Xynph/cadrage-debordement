extends Control
## Socle de l'écran Préparation : constantes, état de la page, pièces de dessin communes (marques, panneaux, boutons, zones cliquables, pastilles),
## choix d'onglet, ouverture de fiches (club, joueur) et petits accesseurs du dossier. Chaîne de l'écran :
## socle ← preparation_dossier.gd ← preparation_xv.gd ← preparation_canvas.gd (fichier public).
const FocusLater := preload("res://ui/focus_later.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const SeasonPreparation = preload("res://ui/immersive08/season_preparation.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const Decisions = preload("res://ui/decision_views.gd")
const MatchContext = preload("res://ui/preparation_match_context.gd")
const Briefing = preload("res://ui/preparation_briefing.gd")
const PersonName = preload("res://ui/person_name.gd")
const Link = preload("res://ui/entity_link.gd")
const Charte = preload("res://ui/charte.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const Savoir = preload("res://ui/player_knowledge_text.gd")
const Notation = preload("res://ui/notation_staff.gd")
const MiniFiche = preload("res://ui/immersive08/mini_fiche.gd")
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const RapportAdverse = preload("res://ui/immersive08/preparation_adversaire.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Consignes = preload("res://ui/immersive08/preparation_consignes.gd")
const Rapport = preload("res://ui/immersive08/preparation_rapport.gd")
const TABS = ["Dossier", "Consignes", "Entrainement"]
const CHAMP_DOSSIER_PENDING = "Le dossier adverse sera disponible la semaine du match."

## Couleurs franches des maquettes choisies (07/12/2026) : nous / eux, attaque / défense, états. Jamais seules.
const NOUS := Color("38c6f4")
const EUX := Color("ff5ea8")
const ATTAQUE := Color("ff8a3d")
const DEFENSE := Color("3fd0e0")
const PRET := Color("5fd68f")
const AVOIR := Color("ffb547")
const ALERTE := Color("ff5c6c")
const ETOILE := Color("f2d24b")
const GAZON := Color("23663f")
const GAZON_2 := Color("1e5a37")

var app: Control
var state: Dictionary
var active_tab := 0
var focus_ready := false
var reports: Dictionary
var fixture: Dictionary
var match_context := MatchContext.new()
## Unités du gabarit libres sous les 1230 de la page : les panneaux du dossier s'allongent d'autant.
var supplement := 0.0


## ---- Pièces des maquettes du 07/12/2026 : dégradé, visages, pastilles, liens, bouton doré, terrain et jetons -----

## Aplat arrondi à dégradé horizontal (bandeaux des deux clubs) : `arrets` = [[part 0-1, couleur]…].
class Degrade extends Control:
	var arrets: Array = []
	var rayon := 18.0
	var vertical := false

	func _draw() -> void:
		if arrets.size() < 2 or size.x <= 0 or size.y <= 0: return
		var r := minf(rayon, minf(size.x, size.y) / 2.0)
		var contour := PackedVector2Array()
		for coin: Array in [[Vector2(size.x - r, r), -PI / 2.0], [Vector2(size.x - r, size.y - r), 0.0], [Vector2(r, size.y - r), PI / 2.0], [Vector2(r, r), PI]]:
			for i in 9: contour.append(coin[0] + Vector2.from_angle(float(coin[1]) + PI / 2.0 * i / 8.0) * r)
		var longueur := size.y if vertical else size.x
		for i in arrets.size() - 1:
			var x0: float = float(arrets[i][0]) * longueur
			var x1: float = float(arrets[i + 1][0]) * longueur
			var tranche := PackedVector2Array([Vector2(-1, x0), Vector2(size.x + 1, x0), Vector2(size.x + 1, x1), Vector2(-1, x1)]) if vertical else PackedVector2Array([Vector2(x0, -1), Vector2(x1, -1), Vector2(x1, size.y + 1), Vector2(x0, size.y + 1)])
			for morceau: PackedVector2Array in Geometry2D.intersect_polygons(contour, tranche):
				var couleurs := PackedColorArray()
				for point in morceau:
					couleurs.append((arrets[i][1] as Color).lerp(arrets[i + 1][1], clampf(((point.y if vertical else point.x) - x0) / maxf(.01, x1 - x0), 0.0, 1.0)))
				draw_polygon(morceau, couleurs)

func _degrade(parent: Node, rectangle: Rect2, arrets: Array, rayon: float = 24.0) -> Degrade:
	var fond := Degrade.new()
	fond.arrets = arrets
	fond.rayon = rayon * C.density
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fond)
	D.place(fond, rectangle)
	return fond

## Largeur d'un texte dans la police qui le DESSINE (unités du gabarit) : Anton est plus large que la police par défaut
## de `D.text`, un chiffre mesuré autrement est coupé (« 29 » affiché « 2… »).
static func _large_police(texte: String, police: Font, taille: int) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / maxf(.01, C.density)

## Hauteur libre de l'espace de travail au-delà des 1230 unités de la page (le Bureau descend jusque-là). Calculée avant
## la mise en page, avec les mesures de la coque (shell.gd) : barre du haut, rail, marges et pied de page.
func _place_en_plus() -> float:
	var marge: Control = app.get("workspace_inset")
	if marge == null or not is_instance_valid(marge): return 0.0
	var scene := marge.get_parent() as Control
	var travail := scene.get_parent() as Control
	var coque := travail.get_parent() as Control
	var gabarit := coque.get_parent() as Control
	var dessus := 0.0
	for enfant: Control in travail.get_children():
		if enfant != scene and enfant.visible: dessus += enfant.get_combined_minimum_size().y
	var rail := 0.0
	for enfant: Control in coque.get_children():
		if enfant != travail and enfant.visible: rail += enfant.get_combined_minimum_size().x
	var facteur := minf(1.0, (gabarit.size.x - rail) / float(C.px(2312)))
	if facteur <= 0.0 or gabarit.scale.y <= 0.0: return 0.0
	var pied := maxf(C.px(44), 38.0 / gabarit.scale.y)
	var libre := (gabarit.size.y - dessus) / facteur - marge.get_theme_constant("margin_top") - marge.get_theme_constant("margin_bottom") - pied - C.px(16)
	# 4 unités de marge : les arrondis au pixel ne font jamais apparaître de barre de défilement (720p).
	return clampf(floorf(libre / C.density - 1230.0) - 4.0, 0.0, 160.0)

func _icone(parent: Node, x: float, centre_y: float, cote: float, id: String, couleur: Color) -> TextureRect:
	var image := C.icon(id, int(cote), couleur)
	image.custom_minimum_size = Vector2.ZERO
	parent.add_child(image)
	D.place(image, Rect2(x, centre_y - cote / 2.0, cote, cote))
	return image

## Visage rond (portrait du joueur ou du membre du staff) avec son anneau ; `eteint` : absent (visage assombri).
## `paresseux` : visage chargé au fil de l'eau (terrains pleins) ; faux : immédiat.
func _visage(parent: Node, rectangle: Rect2, personne: Dictionary, anneau: Color = Color.TRANSPARENT, eteint: bool = false, paresseux: bool = true) -> Panel:
	var cadre := D.rect(parent, rectangle, Charte.PANNEAU_3, 999)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	if str(personne.get("id", "")).is_empty():
		_icone(cadre, rectangle.size.x * .2, rectangle.size.y / 2.0, rectangle.size.x * .6, "person", Charte.IVOIRE_3)
		_anneau_visage(parent, rectangle, anneau)
		return cadre
	var image: Control = G.portrait_lazy(int(personne.get("portraitIndex", 0)), C.px(rectangle.size.x), personne) if paresseux else G.portrait(int(personne.get("portraitIndex", 0)), C.px(rectangle.size.x), personne)
	image.custom_minimum_size = Vector2.ZERO
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	D.place(image, Rect2(0, rectangle.size.y * .04, rectangle.size.x, rectangle.size.y * 1.1))
	# Voile découpé par le cadre : le shader des visages composés ignore `modulate`.
	if eteint: D.rect(cadre, Rect2(Vector2.ZERO, rectangle.size), Color(Charte.ENCRE, .52)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anneau_visage(parent, rectangle, anneau)
	return cadre

## Anneau posé après le visage : l'image découpée recouvrirait sa bordure.
func _anneau_visage(parent: Node, rectangle: Rect2, couleur: Color) -> void:
	if couleur.a <= 0.0: return
	var anneau := D.rect(parent, rectangle, Color.TRANSPARENT, 999, couleur)
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(anneau.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3.5)))

## Pastille (voile + icône + mot) centrée verticalement sur `centre_y` ; renvoie sa largeur en unités du gabarit.
func _pill(parent: Control, x: float, centre_y: float, texte: String, couleur: Color, icone: String = "", id: String = "", taille: int = 18) -> float:
	var fond := R.pastille(parent, x, centre_y + float(taille) * .28, texte, couleur, icone, id, taille)
	return fond.size.x / maxf(.01, C.density)

func _largeur_pill(texte: String, icone: String = "", taille: int = 18) -> float:
	return 26.0 + R.largeur(texte, taille) + (float(taille) + 9.0 if not icone.is_empty() else 0.0)

## Lien d'en-tête : icône, mot, (flèche) ; largeur ajustée au texte. `droite` : bord droit ; renvoie la largeur.
func _lien_entete(parent: Node, droite: float, centre_y: float, texte: String, icone: String, action: Callable, id: String, taille: int = 21, fleche: bool = false) -> float:
	var largeur := R.largeur(texte, taille) + 24.0 + (float(taille) + 10.0 if not icone.is_empty() else 0.0) + (float(taille) + 6.0 if fleche else 0.0)
	var bouton := _bouton(parent, Rect2(droite - largeur, centre_y - 24, largeur, 48), texte, action, "lien", icone, id)
	bouton.add_theme_font_override("font", C.font(700))
	bouton.add_theme_font_size_override("font_size", C.font_px(taille))
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bouton.add_theme_constant_override("icon_max_width", C.px(taille + 2))
	bouton.add_theme_constant_override("h_separation", C.px(8))
	if fleche: _icone(bouton, largeur - float(taille) - 8.0, bouton.size.y / maxf(.01, C.density) / 2.0, float(taille) - 2.0, "arrow", Charte.IVOIRE)
	return largeur

## Le seul aplat doré de l'écran, comme sur les maquettes : « Adopter » le plan du staff ; adopté : contour et coche.
func _bouton_or(parent: Node, rectangle: Rect2, libelle: String, action: Callable, id: String, adopte: bool, taille: int = 24) -> Button:
	var bouton := _bouton(parent, rectangle, libelle, action, "lien", "check" if adopte else "arrow", id)
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.add_theme_font_override("font", Charte.TITRE_EXTRA)
	bouton.add_theme_font_size_override("font_size", C.font_px(taille))
	bouton.add_theme_constant_override("icon_max_width", C.px(taille))
	var encre: Color = Charte.IVOIRE_2 if adopte else Charte.ENCRE
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: bouton.add_theme_color_override(etat, encre)
	bouton.icon = C.icon_texture("check" if adopte else "arrow", encre)
	var normal := _pilule(Color.TRANSPARENT, Charte.FILET) if adopte else _pilule(Charte.OR)
	var survol := _pilule(Charte.PANNEAU_2, Charte.FILET) if adopte else _pilule(Charte.OR_VIF)
	bouton.add_theme_stylebox_override("normal", normal)
	bouton.add_theme_stylebox_override("hover", survol)
	bouton.add_theme_stylebox_override("pressed", survol)
	bouton.add_theme_stylebox_override("hover_pressed", survol)
	bouton.add_theme_stylebox_override("disabled", _pilule(Color.TRANSPARENT, Charte.FILET))
	var focus := _pilule(Color.TRANSPARENT, Charte.IVOIRE)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	return bouton

## Croix médicale d'une pastille ronde de côté `cote`, dessinée : l'icône y perdait sa barre verticale en 720p.
static func _croix(pastille: Control, cote: float) -> void:
	var epais := maxf(4.0, 2.0 / maxf(.01, C.density))
	var bras := cote * .6
	for barre: Rect2 in [Rect2((cote - bras) / 2.0, (cote - epais) / 2.0, bras, epais), Rect2((cote - epais) / 2.0, (cote - bras) / 2.0, epais, bras)]:
		D.rect(pastille, barre, Charte.IVOIRE, 4).mouse_filter = Control.MOUSE_FILTER_IGNORE

## Pastille cliquable (`R.cliquable`) dont la cible garde au moins 24 px en petite fenêtre : le dessin ne bouge pas.
static func _cliquable(cible: Control, action: Callable, id: String, aide: String = "") -> Button:
	var bouton: Button = R.cliquable(cible, action, id, aide)
	if not C.dense(): return bouton
	var dx := maxf(0.0, float(C.px(C.reach(cible.size.x / C.density))) - cible.size.x) / 2.0
	var dy := maxf(0.0, float(C.px(C.reach(cible.size.y / C.density))) - cible.size.y) / 2.0
	if dx <= 0.0 and dy <= 0.0: return bouton
	bouton.offset_left = -dx
	bouton.offset_right = dx
	bouton.offset_top = -dy
	bouton.offset_bottom = dy
	C._garder_dessin(bouton, dx, dy)
	return bouton

## Largeur d'un nom cliquable : le texte et son « i » collé derrière.
func _largeur_nom(nom: String, taille: int) -> float:
	return R.largeur(nom, taille) + 12.0 + maxf(24.0, 16.0 / maxf(.01, C.density))

## Nom court d'un jeton de terrain : « E. CLEGG », sinon « CLEGG », sinon coupé.
func _nom_jeton(nom: String, taille: int, largeur: float) -> String:
	var complet := RapportAdverse._nom_court(nom)
	if R.largeur(complet, taille) <= largeur: return complet
	return RapportAdverse._couper(PersonName.surname(nom), taille, largeur)

## Nom qui tient dans `largeur` unités : « E. CLEGG », sinon « CLEGG », corps réduit avant toute coupe. Rend [texte, corps].
func _nom_ajuste(nom: String, taille: int, largeur: float) -> Array:
	var complet := RapportAdverse._nom_court(nom)
	if R.largeur(complet, taille) <= largeur: return [complet, taille]
	var famille := PersonName.surname(nom)
	var corps := taille
	while corps > 15 and R.largeur(famille, corps) > largeur: corps -= 1
	return [RapportAdverse._couper(famille, corps, largeur), corps]

static func _motif_court(texte: String) -> String:
	return str({"SÉLECTION": "SÉL.", "SUSPENDU": "SUSP."}.get(texte, texte.replace(" SEM.", " S.")))

## Pelouse à bandes et lignes ; `horizontale` : les équipes jouent de gauche à droite (sinon de bas en haut).
func _pelouse(parent: Node, rectangle: Rect2, horizontale: bool) -> Panel:
	var fond := D.rect(parent, rectangle, GAZON, 16)
	fond.name = "Pelouse"
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var bandes := 16 if horizontale else 11
	for i in bandes:
		if i % 2 == 0: continue
		var pas := (rectangle.size.x if horizontale else rectangle.size.y) / bandes
		D.rect(fond, Rect2(i * pas, 0, pas, rectangle.size.y) if horizontale else Rect2(0, i * pas, rectangle.size.x, pas), GAZON_2)
	var lignes: Array = [[.015, false], [.24, true], [.5, false], [.76, true], [.985, false]] if horizontale else [[.012, false], [.22, true], [.5, false], [.78, true], [.988, false]]
	for ligne: Array in lignes:
		var position_ligne: float = float(ligne[0]) * (rectangle.size.x if horizontale else rectangle.size.y)
		var longueur := rectangle.size.y if horizontale else rectangle.size.x
		var morceaux: int = int(longueur / 26.0) if ligne[1] else 1
		for i in morceaux:
			var debut := i * longueur / morceaux
			var fin := debut + longueur / morceaux * (.55 if ligne[1] else 1.0)
			var a := Vector2(position_ligne, debut) if horizontale else Vector2(debut, position_ligne)
			var b := Vector2(position_ligne, fin) if horizontale else Vector2(fin, position_ligne)
			D.line(fond, a, b, Color(Charte.IVOIRE, .3 if ligne[1] else .45), 2)
	return fond

## Joueur posé sur le terrain : visage, numéro, état (absent / à surveiller / homme du match), nom (fiche) et lettre.
## `drapeaux` : {absent: texte de l'absence ou "", surveiller: bool, etoile: infobulle ou ""} et, si le visage mène
## ailleurs qu'à la fiche, {face: Callable, face_id, face_aide}. Renvoie la case.
func _jeton(parent: Node, centre: Vector2, joueur: Dictionary, numero: int, drapeaux: Dictionary, club_id: int, id_case: String, id_nom: String, d: float, large: float) -> Panel:
	var h_plaque := C.reach(30.0) if C.dense() else 30.0
	var case := Panel.new()
	case.name = id_case
	case.set_meta("jeton", true)
	case.mouse_filter = Control.MOUSE_FILTER_IGNORE
	case.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(case)
	D.place(case, Rect2(centre.x - large / 2.0, centre.y - d / 2.0 - 2.0, large, d + 5.0 + h_plaque))
	var milieu := large / 2.0
	if joueur.is_empty():
		var vide := D.rect(case, Rect2(milieu - d / 2.0, 2, d, d), Color(Charte.PANNEAU, .5), 999, Color(Charte.IVOIRE, .3))
		D.text(vide, d / 2.0, d / 2.0 + 8, str(numero), 22, Charte.IVOIRE_2, 800, d, HORIZONTAL_ALIGNMENT_CENTER)
		if drapeaux.has("face"): _rond_cliquable(_zone(case, Rect2(milieu - d / 2.0, 2, d, d), drapeaux.face, str(drapeaux.face_id), str(drapeaux.face_aide)))
		return case
	var absence := str(drapeaux.get("absent", ""))
	var anneau: Color = ALERTE if not absence.is_empty() else AVOIR if drapeaux.get("surveiller", false) else ETOILE if not str(drapeaux.get("etoile", "")).is_empty() else Color(Charte.PANNEAU, .9)
	_visage(case, Rect2(milieu - d / 2.0, 2, d, d), joueur, anneau, not absence.is_empty())
	if drapeaux.has("face"):
		_rond_cliquable(_zone(case, C.reach_rect(Rect2(milieu - d / 2.0, 2, d, d)), drapeaux.face, str(drapeaux.face_id), str(drapeaux.face_aide)))
	elif _joueur_ouvrable(joueur, club_id):
		var zone := _zone_joueur(case, Rect2(milieu - d / 2.0, 2, d, d), joueur, club_id, id_case.replace("Cell", "CellZone"))
		_rond_cliquable(zone)
		zone.tooltip_text = "" if absence.is_empty() else str(joueur.get("name", "")) + " · " + absence
	var maillot := D.rect(case, Rect2(milieu - d / 2.0 - 8.0, d - 22.0, 26, 26), Charte.ENCRE, 999, PRET.darkened(.25))
	maillot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(maillot, 13, 19, str(numero), 17, Charte.IVOIRE, 800, 26, HORIZONTAL_ALIGNMENT_CENTER)
	if not absence.is_empty():
		var croix := D.rect(case, Rect2(milieu + d / 2.0 - 20.0, d - 22.0, 24, 24), ALERTE, 999)
		_croix(croix, 24)
		# La pastille de l'absence est posée quand tout le terrain est dessiné (`_ranger_absences`).
		case.set_meta("absence", {"texte": str(drapeaux.get("absent_court", absence)).to_upper(), "milieu": milieu, "d": d, "bas": d + 5.0 + h_plaque})
	elif drapeaux.get("surveiller", false):
		_marque(case, milieu + d / 2.0 - 14.0, 8, 20, "losange", AVOIR).name = id_case + "Losange"
	elif not str(drapeaux.get("etoile", "")).is_empty():
		var rond := D.rect(case, Rect2(milieu + d / 2.0 - 16.0, -2, 22, 22), ETOILE, 999)
		rond.tooltip_text = str(drapeaux.etoile)
		_icone(rond, 4, 11, 14, "star", Charte.ENCRE)
	# Plaque : nom (fiche complète, mini-fiche sur le « i ») puis la lettre du staff.
	var lettre := Notation.lettre_champ(joueur, "rating", false, app.model)
	var a_lettre := int(lettre.get("bas", -1)) >= 0
	var place_lettre := 30.0 if a_lettre else 6.0
	var place_info := maxf(24.0, 16.0 / maxf(.01, C.density))
	var nom := _nom_jeton(str(joueur.get("name", "")), 18, large - 14.0 - place_lettre - place_info)
	var large_nom := R.largeur(nom, 18) + 10.0 + place_info
	var plaque_l := 8.0 + large_nom + place_lettre
	var plaque := D.rect(case, Rect2(milieu - plaque_l / 2.0, d + 5.0, plaque_l, h_plaque), Color(Charte.ENCRE, .88), 999)
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lien := _lien_joueur(case, Rect2(milieu - plaque_l / 2.0 + 6.0, d + 5.0, large_nom, h_plaque), joueur, 18, id_nom, club_id, nom)
	lien.set_meta("jersey", numero)
	if not absence.is_empty() and lien is Button:
		for etat in ["font_color", "font_focus_color"]: (lien as Button).add_theme_color_override(etat, ALERTE.lightened(.3))
	if a_lettre: Notation.pastille_note(case, milieu + plaque_l / 2.0 - 28.0, d + 5.0 + h_plaque / 2.0, lettre, 25, id_case + "Lettre")
	return case

## Pose la pastille d'absence de chaque jeton là où elle ne recouvre ni visage, ni nom, ni repère, ni autre pastille :
## à droite du visage, sinon à gauche ou au-dessus, toujours auprès de son joueur ; texte abrégé si le mot entier ne trouve pas de place,
## et à défaut la croix rouge seule (le motif reste dans l'infobulle du joueur). `terrain` : unités, repère des cases.
func _ranger_absences(parent: Node, terrain: Rect2, obstacles: Array = []) -> void:
	var echelle := maxf(.01, C.density)
	var cases: Array = parent.get_children().filter(func(n: Node): return n is Panel and not n.is_queued_for_deletion() and n.has_meta("jeton"))
	var prises: Array[Rect2] = []
	for obstacle: Rect2 in obstacles: prises.append(obstacle)
	# Visage de chaque jeton (premier enfant) : une pastille reste plus près du sien que de tout autre.
	var visages: Array[Rect2] = []
	for case: Control in cases:
		var visage := case.get_child(0) as Control
		visages.append(Rect2((case.position + visage.position) / echelle, visage.size / echelle))
	var marge := maxf(6.0, 3.0 / echelle)
	for case: Control in cases:
		for enfant: Node in case.get_children():
			if enfant is Control: prises.append(Rect2((case.position + enfant.position) / echelle, (enfant as Control).size / echelle))
	for case: Control in cases:
		if not case.has_meta("absence"): continue
		var infos: Dictionary = case.get_meta("absence")
		var milieu: float = infos.milieu
		var d: float = infos.d
		var court := str(infos.texte)
		var abrege := _motif_court(court)
		var origine := case.position / echelle
		var sien := visages[cases.find(case)]
		var posee := false
		for texte: String in [court, abrege]:
			var large := R.largeur(texte, 16) + 14.0
			var haut := maxf(26.0, float(C.font_px(16)) / echelle + 8.0)
			var droite := milieu + d / 2.0 + 4.0
			var gauche := milieu - d / 2.0 - 2.0 - large
			for place: Vector2 in [Vector2(droite, 2), Vector2(gauche, 2), Vector2(droite, -4), Vector2(gauche, -4), Vector2(gauche - 8, 2), Vector2(droite, 10), Vector2(gauche - 8, 10), Vector2(droite, 18), Vector2(gauche - 8, 18), Vector2(droite - 6, -8), Vector2(gauche + 6, -8), Vector2(milieu - large / 2.0, -haut), Vector2(droite, d / 2.0), Vector2(gauche, d / 2.0 - 8)]:
				var zone := Rect2(origine + place, Vector2(large, haut))
				if not terrain.encloses(zone) or prises.any(func(autre: Rect2): return autre.intersects(zone)): continue
				var chez_lui := _ecart(zone, sien) + marge
				if visages.any(func(autre: Rect2): return autre != sien and _ecart(zone, autre) < chez_lui): continue
				var duree := D.rect(case, Rect2(place, zone.size), ALERTE, 999)
				duree.name = str(case.name) + "Absence"
				D.text(duree, large / 2.0, haut / 2.0 + 6.0, texte, 16, Charte.ENCRE, 800, large, HORIZONTAL_ALIGNMENT_CENTER)
				prises.append(zone)
				posee = true
				break
			if posee: break

## Distance entre deux rectangles (0 s'ils se touchent).
static func _ecart(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x)), maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))).length()

## Survol et focus ronds d'une zone posée sur un visage.
func _rond_cliquable(zone: Button) -> void:
	zone.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .12), Charte.IVOIRE, 999, 0))
	zone.add_theme_stylebox_override("pressed", C.box(Color(Charte.IVOIRE, .18), Charte.IVOIRE, 999, 0))
	zone.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 999, 0))

## Absence d'un joueur d'un autre club : [texte complet, court] ou ["", ""] s'il est disponible.
func _absence(joueur: Dictionary) -> Array:
	var semaines := int(joueur.get("injury", 0))
	if semaines > 0: return ["Blessé · %d semaine%s" % [semaines, "s" if semaines > 1 else ""], "%d sem." % semaines]
	if int(joueur.get("suspension", 0)) > 0: return ["Suspendu", "Suspendu"]
	if joueur.get("onInternationalDuty", false): return ["En sélection nationale", "Sélection"]
	return ["", ""]


## ---- Pièces communes de la direction artistique (design/ux/11-preparation.md, revue du 19/11/2026) --------------------

## Marque pleine dessinée (flèche haut / bas, losange, égalité) : jamais un glyphe de police, toujours accompagnée d'un mot.
class Marque extends Control:
	var forme := "haut"
	var couleur := Charte.IVOIRE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		match forme:
			"haut": draw_colored_polygon(PackedVector2Array([Vector2(w * .5, h * .08), Vector2(w * .96, h * .92), Vector2(w * .04, h * .92)]), couleur)
			"bas": draw_colored_polygon(PackedVector2Array([Vector2(w * .04, h * .08), Vector2(w * .96, h * .08), Vector2(w * .5, h * .92)]), couleur)
			"cadenas":
				draw_rect(Rect2(w * .12, h * .45, w * .76, h * .5), couleur)
				draw_arc(Vector2(w * .5, h * .45), w * .26, PI, TAU, 16, couleur, maxf(1.5, w * .1))
			"droite": draw_colored_polygon(PackedVector2Array([Vector2(w * .1, h * .04), Vector2(w * .94, h * .5), Vector2(w * .1, h * .96)]), couleur)
			"losange": draw_colored_polygon(PackedVector2Array([Vector2(w * .5, 0), Vector2(w, h * .5), Vector2(w * .5, h), Vector2(0, h * .5)]), couleur)
			_:
				draw_rect(Rect2(w * .1, h * .22, w * .8, h * .2), couleur)
				draw_rect(Rect2(w * .1, h * .58, w * .8, h * .2), couleur)

static func _style(fond: Color, bord: Color = Color.TRANSPARENT, epaisseur: int = 0, bas_seulement: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(0)
	if bord.a > 0.0 and epaisseur > 0:
		style.border_color = bord
		if bas_seulement: style.border_width_bottom = epaisseur
		else: style.set_border_width_all(epaisseur)
	return style

static func _pilule(fond: Color, contour: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := C.box(fond, contour, Charte.RAYON_PILULE, 12)
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style

static func _nombre(valeur: Variant) -> bool:
	return valeur is int or valeur is float

## Titre de panneau ou chiffre fort : Barlow Condensed italique (inclinaison du logo).
func _titre(parent: Node, x: float, baseline: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, largeur: float = 0.0, aligne: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := D.text(parent, x, baseline, valeur, taille, couleur, 700, largeur, aligne)
	label.add_theme_font_override("font", Charte.TITRE_GRAS_ITALIQUE)
	return label

func _texte(parent: Node, x: float, baseline: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, largeur: float = 0.0, aligne: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return D.text(parent, x, baseline, valeur, taille, couleur, 500, largeur, aligne, true)

## Petite étiquette en capitales (colonnes, repères).
func _etiquette(parent: Node, x: float, baseline: float, valeur: String, largeur: float = 0.0, aligne: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return D.text(parent, x, baseline, valeur.to_upper(), 15, Charte.IVOIRE_2, 600, largeur, aligne)

func _panneau(parent: Node, rectangle: Rect2, titre: String, id: String, legende: String = "") -> Panel:
	var panel := Panel.new()
	panel.name = id
	panel.add_theme_stylebox_override("panel", Charte.ombrer_droit(_style(Charte.PANNEAU)))
	parent.add_child(panel)
	D.place(panel, rectangle)
	if not titre.is_empty():
		var entete := _titre(panel, 20, 40, titre.to_upper(), 26, Charte.IVOIRE, rectangle.size.x - 40)
		entete.name = "CardTitle"
		if not legende.is_empty():
			var droite := _etiquette(panel, rectangle.size.x - 20, 38, legende, rectangle.size.x * .6, HORIZONTAL_ALIGNMENT_RIGHT)
			droite.name = "CardCaption"
	return panel

func _marque(parent: Node, x: float, centre_y: float, taille: float, forme: String, couleur: Color) -> Marque:
	var marque := Marque.new()
	marque.forme = forme
	marque.couleur = couleur
	marque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(marque)
	D.place(marque, Rect2(x, centre_y - taille / 2.0, taille, taille))
	return marque

func _barre(parent: Node, rectangle: Rect2, fond: Color, bord: Color = Color.TRANSPARENT) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(fond, bord, 2 if bord.a > 0.0 else 0))
	parent.add_child(panel)
	D.place(panel, rectangle)
	return panel

## Rayure d'une ligne sur deux (rang impair), comme l'Effectif (ui/survol_ligne.gd).
func _rayer(parent: Control, rectangle: Rect2, rang: int) -> void:
	var rayure := SurvolLigne.rayure(parent, rang)
	if rayure != null: D.place(rayure, rectangle)

## Survol de ligne commun sur la zone cliquable d'une ligne (la rayure est posée à part par `_rayer`).
func _survol_ligne(zone: Button) -> Button:
	var fond = SurvolLigne.appliquer(zone, false, Color.TRANSPARENT, app.accent)
	fond.sans_rayure = true
	return zone

## Pastille de forme ovale : la lettre V / N / D est toujours écrite.
func _pastille(parent: Control, rectangle: Rect2, lettre: String, nom: String) -> Panel:
	var couleur: Color = Charte.PERTE if lettre == "D" else Charte.N if lettre == "N" else Charte.V
	var panel := Panel.new()
	panel.name = nom
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _style(Color(couleur, .16), couleur, 2)
	style.set_corner_radius_all(maxi(1, C.px(rectangle.size.y / 2.0)))
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	D.place(panel, rectangle)
	D.text(panel, rectangle.size.x / 2.0, rectangle.size.y / 2.0 + 6, lettre, 17, Charte.IVOIRE, 700, rectangle.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	return panel

## Boutons de la charte : « lien » (texte ivoire + flèche), « ivoire » (une action principale par écran, jamais l'or),
## « onglet » (actif : fond relevé et filet ivoire dessous), « choix » (consigne ; choisie : cadre ivoire + coche).
func _bouton(parent: Node, rectangle: Rect2, libelle: String, action: Callable, mode: String, icone: String, id: String, choisi: bool = false) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.text = libelle
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.clip_text = true
	bouton.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT if mode in ["choix", "onglet"] else HORIZONTAL_ALIGNMENT_RIGHT
	var titre := mode in ["ivoire", "onglet"]
	bouton.add_theme_font_override("font", Charte.TITRE_GRAS if titre else C.font(600))
	bouton.add_theme_font_size_override("font_size", C.font_px(21 if titre else 18))
	var texte: Color = Charte.IVOIRE_2 if mode == "onglet" and not choisi else Charte.IVOIRE
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		bouton.add_theme_color_override(etat, texte)
	bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	var normal := _style(Charte.PANNEAU_3 if (mode == "onglet" and choisi) or (mode == "choix" and choisi) else Charte.PANNEAU_2 if mode == "choix" else Charte.IVOIRE if mode == "ivoire" else Color.TRANSPARENT, Charte.IVOIRE if choisi else Color.TRANSPARENT, 3 if mode == "onglet" else 2, mode == "onglet")
	var survol := _style(Charte.IVOIRE_2 if mode == "ivoire" else Charte.PANNEAU_3 if (mode == "onglet" and choisi) else Charte.PANNEAU_2, Charte.IVOIRE if choisi else Color.TRANSPARENT, 3 if mode == "onglet" else 2, mode == "onglet")
	var enfonce := _style(Charte.IVOIRE_2 if mode == "ivoire" else Charte.PANNEAU_3, Charte.IVOIRE if choisi else Color.TRANSPARENT, 3 if mode == "onglet" else 2, mode == "onglet")
	var focus := _style(Color.TRANSPARENT, Charte.IVOIRE, 2)
	var inactif := _style(Charte.PANNEAU_3 if mode == "ivoire" else Color.TRANSPARENT)
	if mode in ["onglet", "ivoire"]:
		# Charte finale : pilule. Onglet actif = aplat crème ; bouton « ivoire » = pilule à contour (un seul aplat doré : Continuer).
		var plein := mode == "onglet" and choisi
		normal = _pilule(Charte.IVOIRE if plein else Color.TRANSPARENT, Charte.FILET if mode == "ivoire" else Color.TRANSPARENT)
		survol = _pilule(Charte.IVOIRE if plein else Charte.PANNEAU_2, Charte.IVOIRE_3 if mode == "ivoire" else Color.TRANSPARENT)
		enfonce = _pilule(Charte.IVOIRE if plein else Charte.PANNEAU_3, Charte.IVOIRE if mode == "ivoire" else Color.TRANSPARENT)
		inactif = _pilule(Color.TRANSPARENT, Charte.FILET if mode == "ivoire" else Color.TRANSPARENT)
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			bouton.add_theme_color_override(etat, Charte.PANNEAU if plein else (Charte.IVOIRE_2 if mode == "onglet" and etat == "font_color" else Charte.IVOIRE))
	# Focus clavier : arrondi comme la pilule et tracé autour d'elle (visible aussi sur la pilule ivoire de l'actif).
	if mode in ["onglet", "ivoire"]:
		focus = _pilule(Color.TRANSPARENT, Charte.IVOIRE)
		focus.set_border_width_all(2)
		focus.set_expand_margin_all(maxf(2.0, C.px(4)))
	# Lien : focus arrondi lui aussi, jamais un cadre à angles vifs.
	if mode == "lien":
		focus = _pilule(Color.TRANSPARENT, Charte.IVOIRE)
		focus.set_border_width_all(2)
	# Choix d'une consigne : pilule aussi (choisie = contour crème, sinon contour FILET), jamais un rectangle à angles vifs.
	if mode == "choix":
		normal = _pilule(Charte.PANNEAU_3 if choisi else Charte.PANNEAU_2, Charte.IVOIRE if choisi else Charte.FILET)
		survol = _pilule(Charte.PANNEAU_3, Charte.IVOIRE if choisi else Charte.IVOIRE_3)
		enfonce = _pilule(Charte.PANNEAU_3, Charte.IVOIRE)
		inactif = _pilule(Color.TRANSPARENT, Charte.FILET)
		focus = _pilule(Color.TRANSPARENT, Charte.IVOIRE)
		focus.set_border_width_all(2)
	for style: StyleBoxFlat in [normal, survol, enfonce, inactif]:
		style.content_margin_left = C.px(12)
		style.content_margin_right = C.px(12)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
	bouton.add_theme_stylebox_override("normal", normal)
	bouton.add_theme_stylebox_override("hover", survol)
	bouton.add_theme_stylebox_override("pressed", enfonce)
	bouton.add_theme_stylebox_override("hover_pressed", enfonce)
	bouton.add_theme_stylebox_override("disabled", inactif)
	bouton.add_theme_stylebox_override("focus", focus)
	if not icone.is_empty():
		bouton.icon = C.icon_texture(icone, Charte.PANNEAU if mode == "onglet" and choisi else Charte.IVOIRE)
		bouton.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bouton.expand_icon = true
		bouton.add_theme_constant_override("icon_max_width", C.px(20))
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, C.reach_rect(rectangle))
	return bouton

## Zone cliquable d'une ligne (posée AVANT son texte : les libellés laissent passer la souris).
func _zone(parent: Node, rectangle: Rect2, action: Callable, id: String, infobulle: String) -> Button:
	var zone := Button.new()
	zone.name = id
	zone.flat = true
	zone.focus_mode = Control.FOCUS_ALL
	zone.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	zone.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	zone.add_theme_stylebox_override("hover", _style(Charte.PANNEAU_2))
	zone.add_theme_stylebox_override("pressed", _style(Charte.PANNEAU_3))
	var cadre := _style(Color.TRANSPARENT, Charte.IVOIRE, 2)
	cadre.set_corner_radius_all(maxi(8, C.px(14)))
	zone.add_theme_stylebox_override("focus", cadre)
	zone.tooltip_text = infobulle
	zone.accessibility_name = infobulle
	zone.pressed.connect(action)
	parent.add_child(zone)
	D.place(zone, rectangle)
	return zone

func _largeur(valeur: String, taille: int, gras: bool = false) -> float:
	var police: Font = C.font(700) if gras else C.BODY
	return police.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / maxf(C.density, .01)

func _couleur_club(club: Dictionary, nous: bool) -> Color:
	if nous: return app.accent
	var identite := G.identity(club)
	var brut := str(identite.get("color", club.get("color", "")))
	return Color.from_string(brut, Color(0, 0, 0, 0)) if not brut.is_empty() else Color(0, 0, 0, 0)

## Adjoint du staff du club (fonction « adjoint »), lu dans les vraies données ; {} si le club n'en a pas.
func _adjoint() -> Dictionary:
	var club_id: Variant = app.model.get("club", {}).get("id")
	var equipes: Array = app.model.get("staff", {}).get("teams", [])
	var trouve := {}
	for equipe: Dictionary in equipes:
		for membre: Dictionary in equipe.get("members", []):
			var fonction := (str(membre.get("roleLabel", "")) + " " + str(membre.get("role", ""))).to_lower()
			if not (fonction.contains("adjoint") or str(membre.get("role", "")) == "assistant"): continue
			if equipe.get("id") == club_id: return membre
			if trouve.is_empty(): trouve = membre
	return trouve

func _choose(index: int) -> void:
	if index == active_tab:
		# « Dossier adverse » allumé sur une sous-page : il ramène au dossier.
		if index == 0 and not str(state.get("sub", "")).is_empty():
			_ouvrir_sous("")
			return
		var current := find_child("PreparationTab" + TABS[index], true, false) as Button
		current.set_pressed_no_signal(true)
		return
	if app.body_scroll != null: state.outer[active_tab] = app.body_scroll.scroll_vertical
	state.tab = index
	state.sub = ""
	state.focus[index] = "PreparationTab" + TABS[index]
	var owner := app
	owner._render()
	if index == 2:
		var next := owner.find_child("TrainingTab0", true, false) as Button
		if next != null: FocusLater.grab(next)

## Sous-pages du dossier (« conseils », « adversaire », « xv », « planning », « reprise ») ; « reperes » = petite fenêtre.
## Chaque ouverture est une étape d'historique (Précédent / Suivant de la coque).
func _ouvrir_sous(sous_page: String) -> void:
	if app.body_scroll != null: state.outer[0] = 0 if not sous_page.is_empty() else state.outer[0]
	state.sub = sous_page
	app._render()
	if is_instance_valid(app.navigation_controller): app.navigation_controller.observe("Préparation")

func _section(id: String, haut: float = 257.0) -> Control:
	var section := Control.new()
	section.name = id
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(section)
	D.place(section, Rect2(0, haut, 2248, 1230.0 - haut))
	return section

## Panneau arrondi de la charte, sans titre (le titre est posé par l'appelant).
func _carte(parent: Node, rectangle: Rect2, id: String) -> Panel:
	return D.panel(parent, rectangle, "", "", "", id)

## Titre de carte en capitales (Barlow extra) ; nom « CardTitle ».
func _intitule(parent: Node, x: float, baseline: float, valeur: String, taille: int = 30, couleur: Color = Charte.IVOIRE) -> Label:
	var label := D.text(parent, x, baseline, valeur.to_upper(), taille, couleur, 800, R.largeur(valeur.to_upper(), taille, 800) + 8.0)
	label.add_theme_font_override("font", Charte.TITRE_EXTRA)
	label.name = "CardTitle"
	return label

## « 2e · 4 pts » ; vide tant que le classement n'est pas ouvert, et le jour d'un amical.
func _classement_court(club: Dictionary) -> String:
	if Amicaux.est(app.model.get("next")) or club.is_empty() or not P.standings_open(club) or P.rank_ordinal(club) == "—" or not _nombre(club.get("points")): return ""
	return "%s · %d pt%s" % [P.rank_ordinal(club), int(club.points), "s" if absi(int(club.points)) > 1 else ""]

func _position_courte() -> String:
	match P.fixture_position(fixture, app.model.club.get("id")):
		"TERRAIN NEUTRE": return "Terrain neutre"
		"À DOMICILE": return "Domicile"
	return "Extérieur"

func _tactic_label(options: Array, id: Variant) -> String:
	for entry: Dictionary in options:
		if entry.get("id") == id: return str(entry.get("label", "—"))
	return "—"

func _opponent() -> Dictionary:
	var opponent: Dictionary = reports.get("opponent", {})
	if opponent.is_empty():
		for key in ["home", "away"]:
			var club: Dictionary = fixture.get(key, {})
			if not club.is_empty() and club.get("id") != app.model.club.get("id"): return club
		return {}
	for key in ["home", "away"]:
		var club: Dictionary = fixture.get(key, {})
		if club.get("id") == opponent.get("id"): return club
	return _club(opponent.get("id"))

func _club(id: Variant) -> Dictionary:
	for club: Dictionary in app.model.get("league", []):
		if club.get("id") == id: return club
	for club: Dictionary in app.model.get("meta", {}).get("catalogue", []):
		if club.get("id") == id: return club
	return {"name":reports.get("opponent", {}).get("name", "Club"), "abbr":"XV"}

func _crest(parent: Node, data: Dictionary, rectangle: Rect2) -> void:
	var crest := G.crest(data, C.px(rectangle.size.x))
	parent.add_child(crest)
	D.place(crest, rectangle)

func _ouvrir_club_xv(club_id: int) -> void:
	app.management_ui.club_sheet = {"id":club_id, "tab":2, "sort":"fam", "descending":false}
	app.navigation_controller.open_entity({"kind":"club", "id":str(club_id)})

## Fiche d'un club (onglet « Vue d'ensemble ») : forme, résultats, confrontations.
func _ouvrir_club(club: Dictionary) -> void:
	if club.get("id") == null: return
	app.navigation_controller.open_entity({"kind":"club", "id":str(int(club.get("id")))})

## Clic sur un joueur (carte, case, ligne) : sa fiche si le jeu en a une, sinon l'XV de son club.
func _ouvrir_joueur(joueur: Dictionary, club_id: int) -> void:
	var pid := str(joueur.get("id", ""))
	for genre: String in ["player", "market"]:
		if Link.available(app, genre, pid):
			app.navigation_controller.open_entity({"kind":genre, "id":pid})
			return
	# Joueur d'un autre club : sa fiche (comme depuis l'effectif de la page club), sinon l'XV de son club.
	if load("res://ui/dossier_adverse.gd").ouvrir(app, pid, str(joueur.get("name", ""))): return
	if club_id >= 0: _ouvrir_club_xv(club_id)

## Joueur adverse ou du club ouvrable (fiche ou XV de son club) ; jamais un bouton factice.
func _joueur_ouvrable(joueur: Dictionary, club_id: int) -> bool:
	var pid := str(joueur.get("id", ""))
	for genre: String in ["player", "market"]:
		if Link.available(app, genre, pid): return true
	if load("res://ui/dossier_adverse.gd").disponible(app, pid): return true
	return club_id >= 0 and Link.available(app, "club", str(club_id))

## Zone cliquable pour toute une carte ou une case (posée avant le texte) : clic = fiche, survol = mini-fiche.
func _zone_joueur(parent: Node, rectangle: Rect2, joueur: Dictionary, club_id: int, id: String) -> Button:
	var pid := str(joueur.get("id", ""))
	var zone := _zone(parent, C.reach_rect(rectangle), _ouvrir_joueur.bind(joueur, club_id), id, "Ouvrir · " + str(joueur.get("name", "")))
	var source := "squad" if not P.player(app.model, pid).is_empty() else "market" if Link.available(app, "market", pid) else "adverse"
	load("res://ui/carte_joueur_survol.gd").lier(app, zone, pid, source)
	return zone

## Nom de joueur adverse ou du club : clic = fiche (la sienne si elle existe, sinon l'XV de son club), survol = mini-fiche.
func _lien_joueur(parent: Node, rectangle: Rect2, joueur: Dictionary, taille: int, id: String, club_id: int, legende: String = "") -> Control:
	var pid := str(joueur.get("id", ""))
	var nom := str(joueur.get("name", "—")) if legende.is_empty() else legende
	rectangle = C.reach_rect(rectangle)
	for genre: String in ["player", "market"]:
		if Link.available(app, genre, pid):
			var lien := Link.name_link(app, parent, rectangle, genre, pid, nom, taille, Charte.IVOIRE, id)
			var source := "squad" if not P.player(app.model, pid).is_empty() else "market"
			load("res://ui/carte_joueur_survol.gd").lier_info(app, lien, pid, source, Callable(), true)
			return lien
	if not _joueur_ouvrable(joueur, club_id):
		# Aucune fiche ni club ouvrable : simple texte, jamais un nom qui ressemble à un lien.
		var etiquette := C.label(nom, taille, Charte.IVOIRE, true, 700)
		etiquette.name = id
		etiquette.clip_text = true
		etiquette.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		etiquette.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		parent.add_child(etiquette)
		etiquette.position = (rectangle.position + Vector2(4, 0)) * C.density
		etiquette.size = rectangle.size * C.density
		return etiquette
	var bouton := Link.styled_button(parent, rectangle, nom, taille, Charte.IVOIRE, id)
	bouton.tooltip_text = "Ouvrir · " + nom
	bouton.set_meta("entity_kind", "player")
	bouton.set_meta("entity_id", pid)
	bouton.pressed.connect(_ouvrir_joueur.bind(joueur, club_id))
	load("res://ui/carte_joueur_survol.gd").lier_info(app, bouton, pid, "adverse", Callable(), true)
	return bouton
