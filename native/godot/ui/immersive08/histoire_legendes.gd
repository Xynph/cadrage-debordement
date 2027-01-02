extends RefCounted
## Club › Histoire › Légendes, maquette A validée par Léo (07/12/2026) : à gauche le XV de légende sur la pelouse, à droite
## le Panthéon puis « Bientôt les adieux » (bouton « Les adieux » : histoire_adieux.gd), ou « Les cadres ». Données : model.legendesClub
## (contrat docs/legendes-contrat.md). Rose = avec toi, gris = avant toi, « – » = inconnu. Un joueur encore dans le jeu
## ouvre sa fiche ; la page ne défile pas, seules les deux listes de droite défilent.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const V = preload("res://ui/immersive08/histoire_visuels.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const Adieux = preload("res://ui/immersive08/histoire_adieux.gd")

## Joueur dont la ligne du Panthéon est mise en avant (retour de la scène « Au Panthéon »).
const SURLIGNE := "club_legendes_surligne"
const LARGEUR := 2248.0
const HAUTEUR := 1112.0
const XV_W := 1048.0
const DROITE_X := 1066.0
const DROITE_W := 1182.0
const LIGNE_H := 80.0
const ADIEU_H := 92.0
const ADIEUX_TETE := 78.0
const VIOLET := Color("b08cff")
## Place de chaque maillot sur la pelouse, en part de sa largeur et de sa hauteur (maquette A).
const PLACES := [Vector2(.22, .085), Vector2(.5, .085), Vector2(.78, .085), Vector2(.37, .248), Vector2(.63, .248), Vector2(.14, .335),
	Vector2(.86, .335), Vector2(.5, .415), Vector2(.28, .575), Vector2(.58, .59), Vector2(.12, .752), Vector2(.375, .765),
	Vector2(.625, .765), Vector2(.88, .752), Vector2(.5, .915)]
const MEDAILLE := "M7.5 3 12 9.5 16.5 3M12 21a5.7 5.7 0 1 0 0-11.4 5.7 5.7 0 0 0 0 11.4zM12 13.4v4"
const MAILLOT := "M8 4 3 7.5 5 11.5 7 10.5V20h10v-9.5l2 1 2-4L16 4c-.7 1.6-2.2 2.4-4 2.4S8.7 5.6 8 4z"

static func data(app: Control) -> Dictionary:
	return app.model.get("legendesClub") if app.model.get("legendesClub") is Dictionary else {}

static func construire(app: Control, canvas: Control) -> void:
	var page := Control.new()
	page.name = "ClubLegends"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 214, LARGEUR, HAUTEUR))
	var d := data(app)
	_xv(app, page, d)
	var adieux: Array = d.get("adieux", [])
	# Personne sur le départ : les cadres de l'effectif prennent la place.
	var lignes: Array = adieux if not adieux.is_empty() else d.get("cadres", [])
	# Ce panneau prend la place d'une ou deux lignes ; le Panthéon garde le reste.
	var bas := _hauteur_adieux(lignes) + 18.0 if not lignes.is_empty() else 0.0
	_pantheon(app, page, d, HAUTEUR - bas)
	if not adieux.is_empty(): _adieux(app, page, d, adieux)
	elif not lignes.is_empty(): _cadres(app, page, lignes)

# --- Outils communs (aussi utilisés par la scène) -----------------------------------------------------------------------

static func txt(v: Variant) -> String:
	return str(v) if v != null else ""

static func nombre(v: Variant) -> String:
	return V.milliers(v) if v != null else "–"

static func avec_toi(l: Dictionary) -> bool:
	return str(l.get("etat", "")) == "avecToi"

## Nom qui tient dans `place` sans points de suspension : entier, puis prénom réduit à l'initiale, puis nom seul.
static func court(nom: String, taille: float, place: float, mini_: float = 18.0) -> String:
	if V.largeur_texte(nom, mini_) <= place: return nom
	var mots := nom.split(" ", false)
	if mots.size() < 2: return nom
	var abrege := mots[0].left(1) + ". " + " ".join(mots.slice(1))
	if V.largeur_texte(abrege, mini_) <= place: return abrege
	return load("res://ui/person_name.gd").surname(nom)

static func initiales(nom: String) -> String:
	var out := ""
	for mot: String in nom.split(" ", false).slice(0, 2): out += mot.left(1).to_upper()
	return out if not out.is_empty() else "–"

## Identité à dessiner : le joueur de l'effectif, sinon la légende quand elle porte un visage ; vide = initiales.
static func personne(app: Control, l: Dictionary) -> Dictionary:
	if l.get("id") != null:
		var joueur: Dictionary = V._joueur(app, l.get("id"))
		if not joueur.is_empty(): return joueur
	if txt(l.get("appearanceId")).is_empty() and txt(l.get("portraitPath")).is_empty(): return {}
	var p := l.duplicate()
	p["name"] = txt(l.get("nom"))
	p["pos"] = txt(l.get("poste"))
	if l.get("age") == null: p.erase("age")
	return p

## Visage rond (ou initiales) cerclé de rose (avec toi) ou de gris (avant toi).
static func portrait(app: Control, parent: Control, zone: Rect2, l: Dictionary, anneau: Color, epaisseur: float = 3.0) -> Panel:
	var fond := D.rect(parent, zone, Color("2b3d3a"), 999)
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var p := personne(app, l)
	if p.is_empty():
		var t := int(zone.size.x * .38)
		V.ecrire(fond, 0, zone.size.y / 2.0 + t * .36, initiales(txt(l.get("nom"))), t, Charte.IVOIRE, 700, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var image: TextureRect = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
		image.name = "ClubLegendFace"
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.custom_minimum_size = Vector2.ZERO
		fond.add_child(image)
		D.place(image, Rect2(-zone.size.x * .04, 0, zone.size.x * 1.08, zone.size.y * 1.12))
	var bague := D.rect(parent, zone, Color.TRANSPARENT, 999, anneau)
	(bague.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(epaisseur)))
	return fond

static func cible_de(app: Control, l: Dictionary) -> Dictionary:
	if l.get("id") != null and EntityLink.available(app, "player", l.get("id")): return EntityLink.target("player", l.get("id"))
	return {}

## Mini-fiche au survol du (i), pour les joueurs de l'effectif seulement.
static func mini_fiche(app: Control, controle: Control, l: Dictionary, dedans: bool) -> void:
	if l.get("id") != null and not V._joueur(app, l.get("id")).is_empty():
		Carte.lier_info(app, controle, str(l.get("id")), "squad", Callable(), dedans)

static func _titre(parent: Control, trace: String, icone: String, texte: String, largeur: float) -> void:
	if trace.is_empty(): V.picto(parent, Rect2(24, 25, 28, 28), icone, Charte.DORE)
	else: V.trait_svg(parent, Rect2(24, 25, 28, 28), trace, Charte.DORE)
	var t := V.ecrire(parent, 68, 50, texte.to_upper(), 31, Charte.IVOIRE, 700, largeur)
	t.name = "CardTitle"

## Pastille posée par son bord droit ; rend le nouveau bord droit libre.
static func _pastille(parent: Control, droite: float, texte: String, couleur: Color, id: String) -> float:
	var l := V.largeur_texte(texte, 19) + 28
	V.puce(parent, droite - l / 2.0, 22, texte, Color(couleur, .16), couleur, "", 19, 34, id)
	return droite - l - 10

# --- XV de légende ----------------------------------------------------------------------------------------------------

static func _xv(app: Control, page: Control, d: Dictionary) -> void:
	var carte := V.panneau(page, Rect2(0, 0, XV_W, HAUTEUR), "ClubLegendsXV")
	_titre(carte, MAILLOT, "", "Le XV de légende", 520)
	var xv: Array = d.get("xv", [])
	var presents := xv.filter(func(m: Dictionary) -> bool: return m.get("joueur") is Dictionary).size()
	var droite := XV_W - 22.0
	var toi := int(d.get("compteurs", {}).get("xvAvecToi", 0))
	if toi > 0: droite = _pastille(carte, droite, "%d avec toi" % toi, Records.ROSE, "ClubLegendsWithYou")
	if presents < 15: _pastille(carte, droite, "%d / 15" % presents, Color("e8bd4f"), "ClubLegendsFilled")
	var zone := Rect2(18, 74, XV_W - 36, HAUTEUR - 92)
	var pelouse := D.rect(carte, zone, Color("1d4630"), 16)
	pelouse.name = "ClubLegendsPitch"
	pelouse.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	for i in 9:
		if i % 2 == 1: D.rect(pelouse, Rect2(0, i * zone.size.y / 9.0, zone.size.x, zone.size.y / 9.0), Color("1a402c"))
	for part: float in [.025, .5, .975]:
		D.line(pelouse, Vector2(24, zone.size.y * part), Vector2(zone.size.x - 24, zone.size.y * part), Color(Charte.IVOIRE, .22), 2)
	for i in mini(15, xv.size()):
		var maillot: Dictionary = xv[i]
		var centre: Vector2 = Vector2(zone.size.x, zone.size.y) * (PLACES[i] as Vector2)
		_maillot(app, carte, zone.position + centre, int(maillot.get("numero", i + 1)), maillot.get("joueur"), maillot.get("titulaire"))

static func _maillot(app: Control, carte: Control, centre: Vector2, numero: int, joueur: Variant, titulaire: Variant = null) -> void:
	var largeur := 232.0
	var cote := 78.0
	var boite := Control.new()
	boite.name = "ClubLegendShirt_%d" % numero
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(boite)
	D.place(boite, Rect2(centre.x - largeur / 2.0, centre.y - 70, largeur, 140))
	var rond := Rect2((largeur - cote) / 2.0, 0, cote, cote)
	var present := joueur is Dictionary
	var l: Dictionary = joueur if present else {}
	if present:
		var toi := avec_toi(l)
		boite.set_meta("etat", "avecToi" if toi else "avant")
		portrait(app, boite, rond, l, Records.ROSE if toi else Records.GRIS)
		var nom := court(txt(l.get("nom")), 22, largeur - 4)
		var t := V.taille_pour(nom, 22, largeur - 4)
		var etiquette := V.ecrire(boite, 0, 103, nom, t, Charte.IVOIRE, 700, largeur, HORIZONTAL_ALIGNMENT_CENTER)
		etiquette.name = "ClubLegendShirtName"
		etiquette.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
		if l.get("matchs") != null:
			var texte := "%s match%s" % [V.milliers(l.get("matchs")), "s" if int(l.matchs) > 1 else ""]
			V.puce(boite, largeur / 2.0, 112, texte, Color(Charte.NOIR_PANNEAU, .85), Records.ROSE if toi else Charte.IVOIRE, "", 17, 28, "ClubLegendShirtGames")
		var cible := cible_de(app, l)
		if not cible.is_empty():
			var lien := V.zone_cliquable(boite, Rect2(rond.position.x - 14, 0, cote + 28, 112), "ClubLegendShirtLink_%d" % numero, txt(l.get("nom")), 14)
			EntityLink.bind(lien, app, cible, txt(l.get("nom")))
			mini_fiche(app, lien, l, true)
	elif titulaire is Dictionary:
		_titulaire(app, boite, rond, numero, titulaire)
	else:
		boite.set_meta("etat", "vide")
		# Case vide : cercle en pointillé, comme la maquette.
		var vide := V.image_svg('<circle cx="39" cy="39" r="37" fill="#000000" fill-opacity="0.16" stroke="#%s" stroke-opacity="0.34" stroke-width="2.6" stroke-dasharray="7 6"/>' % Charte.IVOIRE.to_html(false), cote, cote, "0 0 78 78")
		boite.add_child(vide)
		D.place(vide, rond)
		V.ecrire(boite, 0, 106, "–", 24, Charte.IVOIRE_3, 700, largeur, HORIZONTAL_ALIGNMENT_CENTER).name = "ClubLegendShirtEmpty"
	var pion := Rect2(rond.position.x - 14, -4, 34, 34)
	D.rect(boite, pion, Charte.IVOIRE if present else Color(Charte.IVOIRE, .55), 999)
	V.ecrire(boite, pion.position.x, pion.position.y + 24, str(numero), 19, Charte.PANNEAU, 800, pion.size.x, HORIZONTAL_ALIGNMENT_CENTER)

## Titulaire du moment d'un maillot sans légende : visage estompé, cercle en pointillé, nom grisé, aucun chiffre.
static func _titulaire(app: Control, boite: Control, rond: Rect2, numero: int, l: Dictionary) -> void:
	var largeur := boite.size.x / C.density
	boite.set_meta("etat", "titulaire")
	var visage := portrait(app, boite, rond, l, Color.TRANSPARENT)
	visage.modulate = Color(1, 1, 1, .5)
	var pointille := V.image_svg('<circle cx="43" cy="43" r="41" fill="none" stroke="#%s" stroke-opacity="0.75" stroke-width="2.6" stroke-dasharray="7 6"/>' % Records.ROSE.to_html(false), rond.size.x + 8, rond.size.y + 8, "0 0 86 86")
	pointille.name = "ClubLegendShirtDashed"
	boite.add_child(pointille)
	D.place(pointille, rond.grow(4))
	var nom := court(txt(l.get("nom")), 22, largeur - 4)
	var etiquette := V.ecrire(boite, 0, 107, nom, V.taille_pour(nom, 22, largeur - 4), Charte.IVOIRE_3, 700, largeur, HORIZONTAL_ALIGNMENT_CENTER)
	etiquette.name = "ClubLegendShirtName"
	var cible := cible_de(app, l)
	if not cible.is_empty():
		var lien := V.zone_cliquable(boite, Rect2(rond.position.x - 14, 0, rond.size.x + 28, 112), "ClubLegendShirtLink_%d" % numero, txt(l.get("nom")), 14)
		EntityLink.bind(lien, app, cible, txt(l.get("nom")))
		mini_fiche(app, lien, l, true)

# --- Panthéon ----------------------------------------------------------------------------------------------------------

const COL_TITRES := 586.0
## Bords droits des colonnes de chiffres, de la droite vers la gauche.
const COLS := [1142.0, 1010.0, 878.0]
const CHIFFRES := [["matchs", "Matchs", "Games"], ["essais", "Essais", "Tries"], ["points", "Points", "Points"]]
const FRISE_X := 580.0

static func _liste(parent: Control, zone: Rect2, id: String, hauteur: float) -> Control:
	var defile := ScrollContainer.new()
	defile.name = id
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	parent.add_child(defile)
	D.place(defile, zone)
	var fond := Control.new()
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	fond.custom_minimum_size = Vector2(0, hauteur * C.density)
	fond.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(fond)
	return fond

static func _rangee(parent: Control, zone: Rect2, id: String, forte: bool) -> Panel:
	var rangee := D.rect(parent, zone, Charte.PANNEAU_2 if forte else Color.TRANSPARENT, 12)
	rangee.name = id
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := rangee.get_theme_stylebox("panel") as StyleBoxFlat
	rangee.mouse_entered.connect(func(): style.bg_color = Charte.PANNEAU_2)
	rangee.mouse_exited.connect(func():
		if not forte and not rangee.get_global_rect().has_point(rangee.get_global_mouse_position()): style.bg_color = Color.TRANSPARENT)
	if forte: D.rect(rangee, Rect2(0, 8, 5, zone.size.y - 16), Charte.DORE, 999)
	return rangee

static func _connue(membres: Array, cle: String) -> bool:
	return membres.any(func(l: Dictionary) -> bool: return l.get(cle) != null)

## Colonnes à montrer : {"chiffres": [[clé, libellé, id, bord droit]], "titres": x ou -1, "frise": [x0, x1, an0, an1] ou []}.
static func colonnes(membres: Array, saison: String) -> Dictionary:
	var presentes := CHIFFRES.filter(func(c: Array) -> bool: return _connue(membres, c[0]))
	var chiffres: Array = []
	for i in presentes.size():
		var c: Array = presentes[i]
		chiffres.append([c[0], c[1], c[2], COLS[presentes.size() - 1 - i]])
	var titres := COL_TITRES if _connue(membres, "titres") else -1.0
	var frise: Array = []
	# Ni essais ni points : les années de chacun se lisent sur une frise commune.
	if not _connue(membres, "essais") and not _connue(membres, "points") and (_connue(membres, "de") or _connue(membres, "a")):
		var annees: Array = []
		for l: Dictionary in membres:
			for cle: String in ["de", "a"]:
				if l.get(cle) != null: annees.append(int(l[cle]))
		var fin := int(annees.max())
		if saison.length() >= 4: fin = maxi(fin, int(saison.left(4)))
		var debut := int(annees.min())
		var droite := float(COLS[0]) - 24.0 if presentes.is_empty() else float(chiffres[0][3]) - 136.0
		if titres >= 0.0:
			titres = droite - 84.0
			droite = titres - 40.0
		frise = [FRISE_X, droite, debut, maxi(fin, debut + 1)]
	return {"chiffres": chiffres, "titres": titres, "frise": frise}

static func _pantheon(app: Control, page: Control, d: Dictionary, hauteur: float) -> void:
	var carte := V.panneau(page, Rect2(DROITE_X, 0, DROITE_W, hauteur), "ClubLegendsHall")
	_titre(carte, MEDAILLE, "", "Panthéon", 260)
	var membres: Array = d.get("pantheon", [])
	var droite := _pastille(carte, DROITE_W - 22.0, str(membres.size()), Color("e8bd4f"), "ClubLegendsCount")
	for cle: Array in [["Avec toi", Records.ROSE], ["Avant toi", Records.GRIS]]:
		var l := V.largeur_texte(str(cle[0]).to_upper(), 19) + 4
		droite -= l + 14
		V.ecrire(carte, droite, 46, str(cle[0]).to_upper(), 19, cle[1], 700, l)
		droite -= 38
		D.rect(carte, Rect2(droite, 33, 30, 11), cle[1], 999)
	var plan := colonnes(membres, txt(d.get("saison")))
	V.ecrire(carte, 104, 100, "JOUEUR", 18, Charte.IVOIRE_3, 700, 124).name = "ClubLegendHead_joueur"
	if float(plan.titres) >= 0.0: V.ecrire(carte, float(plan.titres), 100, "TITRES", 18, Charte.IVOIRE_3, 700, 90).name = "ClubLegendHead_titres"
	for col: Array in plan.chiffres:
		V.ecrire(carte, float(col[3]), 100, str(col[1]).to_upper(), 18, Charte.IVOIRE_3, 700, 124, HORIZONTAL_ALIGNMENT_RIGHT).name = "ClubLegendHead_" + str(col[0])
	var frise: Array = plan.frise
	if not frise.is_empty():
		var annees := [int(frise[2]), roundi((int(frise[2]) + int(frise[3])) / 2.0), int(frise[3])]
		var large: float = float(frise[1]) - float(frise[0])
		for i in 3:
			V.ecrire(carte, [float(frise[0]), float(frise[0]) + (large - 80) / 2.0, float(frise[1])][i], 100, str(annees[i]), 18, Charte.IVOIRE_3, 700, 80, [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][i]).name = "ClubLegendHead_annee%d" % i
	D.line(carte, Vector2(24, 112), Vector2(DROITE_W - 24, 112), Charte.FILET)
	if membres.is_empty():
		V.ecrire(carte, 0, hauteur / 2.0 + 20, "–", 44, Charte.IVOIRE_3, 700, DROITE_W, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var visible_h := hauteur - 124
	# Lignes entières seulement : leur hauteur s'ajuste à la place (jamais une ligne coupée au bas de la liste).
	var vues := maxi(1, floori(visible_h / LIGNE_H))
	var pas := visible_h / float(vues)
	var fond := _liste(carte, Rect2(12, 116, DROITE_W - 16, visible_h), "ClubLegendsHallList", pas * membres.size())
	var vise := str(app.management_ui.get(SURLIGNE, ""))
	app.management_ui.erase(SURLIGNE)
	var index_vise := -1
	for i in membres.size():
		var l: Dictionary = membres[i]
		var forte := not vise.is_empty() and txt(l.get("id")) == vise
		if forte: index_vise = i
		_membre(app, fond, i, pas, l, forte, plan)
	if index_vise >= 0:
		var defile := fond.get_parent() as ScrollContainer
		(func():
			if is_instance_valid(defile): defile.scroll_vertical = int(maxf(0.0, index_vise - vues / 2.0) * pas * C.density)).call_deferred()

static func _membre(app: Control, fond: Control, i: int, h: float, l: Dictionary, forte: bool, plan: Dictionary) -> void:
	var toi := avec_toi(l)
	var rangee := _rangee(fond, Rect2(0, i * h, DROITE_W - 36, h - 2), "ClubLegendRow_%d" % i, forte)
	rangee.set_meta("etat", "avecToi" if toi else "avant")
	if forte: rangee.set_meta("surligne", true)
	D.line(fond, Vector2(12, (i + 1) * h - 2), Vector2(DROITE_W - 36, (i + 1) * h - 2), Charte.FILET)
	var milieu := (h - 2) / 2.0
	portrait(app, rangee, Rect2(16, milieu - 30, 60, 60), l, Records.ROSE if toi else Color.TRANSPARENT)
	var nom := court(txt(l.get("nom")), 25, 440)
	var detail: Array[String] = []
	if not txt(l.get("poste")).is_empty(): detail.append(txt(l.get("poste")))
	if not txt(l.get("periode")).is_empty(): detail.append(txt(l.get("periode")))
	# Sans poste ni années, le nom se centre sur la ligne.
	Records._nom(app, rangee, Rect2(88, milieu - (34 if not detail.is_empty() else 18), 448, 36), nom, cible_de(app, l), "ClubLegendName_%d" % i, 25)
	var lien := rangee.find_child("ClubLegendName_%d" % i, false, false) as Control
	if lien != null: mini_fiche(app, lien, l, false)
	if not detail.is_empty():
		var texte := " · ".join(detail)
		V.ecrire(rangee, 92, milieu + 27, texte, V.taille_pour(texte, 18, 470), Records.ROSE if toi else Charte.IVOIRE_3, 600, 470)
	var frise: Array = plan.frise
	if not frise.is_empty() and (l.get("de") != null or l.get("a") != null): _annees(rangee, milieu, frise, l, toi)
	# Rien de connu sur la ligne : cases laissées vides, pas une rangée de « – ».
	var chiffres: Array = plan.chiffres
	var titres := float(plan.titres)
	if l.get("titres") == null and chiffres.all(func(c: Array) -> bool: return l.get(c[0]) == null): return
	if titres >= 0.0:
		var x := titres - 12
		if l.get("titres") != null and int(l.titres) > 0:
			var texte := str(int(l.titres))
			var w := V.largeur_texte(texte, 20) + 20 + 8 + 28
			V.puce(rangee, x + w / 2.0, milieu - 17, texte, Color("e8bd4f", .18), Color("e8bd4f"), "trophy", 20, 34, "ClubLegendTitles")
		else:
			V.ecrire(rangee, x + 4, milieu + 10, "0" if l.get("titres") != null else "–", 28, Charte.IVOIRE_3, 700, 60)
	for col: Array in chiffres:
		var valeur := nombre(l.get(col[0]))
		var couleur: Color = Charte.IVOIRE_3 if l.get(col[0]) == null else (Records.ROSE if toi else Charte.IVOIRE)
		V.ecrire(rangee, float(col[3]) - 12, milieu + 11, valeur, V.taille_pour(valeur, 30, 120, 800), couleur, 800, 124, HORIZONTAL_ALIGNMENT_RIGHT).name = "ClubLegend" + str(col[2])

## Années au club sur la frise commune (a absent : encore là).
static func _annees(rangee: Control, milieu: float, frise: Array, l: Dictionary, toi: bool) -> void:
	var x0 := float(frise[0]) - 12
	var large: float = float(frise[1]) - float(frise[0])
	var an0 := float(frise[2])
	var an1 := float(frise[3])
	D.rect(rangee, Rect2(x0, milieu - 1, large, 2), Color(Charte.IVOIRE, .12))
	var de := float(l.de) if l.get("de") != null else float(l.a)
	var a := float(l.a) if l.get("a") != null else (an1 if toi or l.get("de") == null else de)
	var debut := x0 + large * clampf((de - an0) / (an1 - an0), 0.0, 1.0)
	var fin := x0 + large * clampf((a - an0) / (an1 - an0), 0.0, 1.0)
	debut = minf(debut, x0 + large - 12)
	var barre := D.rect(rangee, Rect2(debut, milieu - 6, maxf(12.0, fin - debut), 12), Records.ROSE if toi else Records.GRIS, 6)
	barre.name = "ClubLegendYears"

# --- Bientôt les adieux -------------------------------------------------------------------------------------------------

static func _hauteur_adieux(adieux: Array) -> float:
	return ADIEUX_TETE + ADIEU_H * mini(2, adieux.size())

static func _adieux(app: Control, page: Control, d: Dictionary, adieux: Array) -> void:
	var h := _hauteur_adieux(adieux)
	var carte := V.panneau(page, Rect2(DROITE_X, HAUTEUR - h, DROITE_W, h), "ClubLegendsFarewells")
	V.picto(carte, Rect2(24, 25, 28, 28), "clock", Records.ORANGE)
	V.ecrire(carte, 68, 50, "BIENTÔT LES ADIEUX", 31, Charte.IVOIRE, 700, 600).name = "CardTitle"
	if adieux.size() > 2: _pastille(carte, DROITE_W - 22.0, str(adieux.size()), Records.ORANGE, "ClubLegendsFarewellCount")
	var fond := _liste(carte, Rect2(12, 70, DROITE_W - 16, ADIEU_H * mini(2, adieux.size())), "ClubLegendsFarewellList", ADIEU_H * adieux.size())
	var scenes := {}
	for s: Variant in d.get("scenes", []):
		if s is Dictionary and s.get("joueur") is Dictionary: scenes[txt(s.joueur.get("id"))] = s
	for i in adieux.size():
		var l: Dictionary = adieux[i]
		var rangee := _rangee(fond, Rect2(0, i * ADIEU_H, DROITE_W - 36, ADIEU_H - 2), "ClubFarewellRow_%d" % i, false)
		D.line(fond, Vector2(12, i * ADIEU_H), Vector2(DROITE_W - 36, i * ADIEU_H), Charte.FILET)
		var cible := _identite(app, rangee, i, l, "ClubFarewellName_%d" % i)
		var retraite := str(l.get("motif", "")) == "retraite"
		var motif := "Retraite" if retraite else "Fin de contrat"
		var couleur := VIOLET if retraite else Records.ORANGE
		var w := V.largeur_texte(motif, 20) + 56
		V.puce(rangee, 486 + w / 2.0, 28, motif, Color(couleur, .18), couleur, "", 20, 36, "ClubFarewellReason_%d" % i)
		_matchs(rangee, l)
		var scene: Variant = scenes.get(txt(l.get("id")))
		if scene is Dictionary:
			_bouton(rangee, Rect2(920, 18, 210, 54), "ClubFarewellScene_%d" % i, "Les adieux", func(): Adieux.ouvrir(app, scene))
		else:
			_fiche(app, rangee, cible, l, "ClubFarewellProfile_%d" % i)

## Visage et nom cliquable, poste ; rend la cible de la fiche (vide si le joueur n'en a pas).
static func _identite(app: Control, rangee: Control, i: int, l: Dictionary, id: String) -> Dictionary:
	portrait(app, rangee, Rect2(16, 13, 64, 64), l, Charte.VERT_CLAIR)
	var cible := cible_de(app, l)
	Records._nom(app, rangee, Rect2(92, 11, 360, 36), court(txt(l.get("nom")), 25, 350), cible, id, 25)
	var lien := rangee.find_child(id, false, false) as Control
	if lien != null: mini_fiche(app, lien, l, false)
	V.ecrire(rangee, 96, 72, txt(l.get("poste")), V.taille_pour(txt(l.get("poste")), 18, 360), Charte.IVOIRE_3, 600, 360)
	return cible

static func _matchs(rangee: Control, l: Dictionary) -> void:
	var valeur := nombre(l.get("matchs"))
	var vw := V.largeur_texte(valeur, 32, 800) + 6
	V.ecrire(rangee, 736, 57, valeur, 32, Records.ROSE if avec_toi(l) else Charte.IVOIRE, 800, vw)
	V.ecrire(rangee, 736 + vw + 6, 57, "MATCH" if l.get("matchs") != null and int(l.matchs) == 1 else "MATCHS", 18, Charte.IVOIRE_3, 700, 100)

static func _fiche(app: Control, rangee: Control, cible: Dictionary, l: Dictionary, id: String) -> void:
	if cible.is_empty(): return
	var fiche := _bouton(rangee, Rect2(920, 18, 210, 54), id, "Sa fiche", func(): pass)
	EntityLink.bind(fiche, app, cible, txt(l.get("nom")))

# --- Les cadres ---------------------------------------------------------------------------------------------------------

static func _cadres(app: Control, page: Control, cadres: Array) -> void:
	var h := _hauteur_adieux(cadres)
	var carte := V.panneau(page, Rect2(DROITE_X, HAUTEUR - h, DROITE_W, h), "ClubLegendsRegulars")
	V.picto(carte, Rect2(24, 25, 28, 28), "clock", Records.ORANGE)
	V.ecrire(carte, 68, 50, "LES CADRES", 31, Charte.IVOIRE, 700, 600).name = "CardTitle"
	for i in mini(2, cadres.size()):
		var l: Dictionary = cadres[i]
		var rangee := _rangee(carte, Rect2(12, 70 + i * ADIEU_H, DROITE_W - 36, ADIEU_H - 2), "ClubRegularRow_%d" % i, false)
		D.line(carte, Vector2(24, 70 + i * ADIEU_H), Vector2(DROITE_W - 24, 70 + i * ADIEU_H), Charte.FILET)
		var cible := _identite(app, rangee, i, l, "ClubRegularName_%d" % i)
		if l.get("age") != null:
			var age := "%d ans" % int(l.age)
			var w := V.largeur_texte(age, 20) + 56
			V.puce(rangee, 486 + w / 2.0, 28, age, Color(Charte.IVOIRE, .08), Charte.IVOIRE_2, "clock", 20, 36, "ClubRegularAge_%d" % i)
		_matchs(rangee, l)
		_fiche(app, rangee, cible, l, "ClubRegularProfile_%d" % i)

static func _bouton(parent: Control, zone: Rect2, id: String, texte: String, action: Callable) -> Button:
	var b := V.zone_cliquable(parent, zone, id, texte, 999)
	V.styler(b, Charte.PANNEAU_3, Color(Charte.IVOIRE, .16), 999, 1)
	var l := V.largeur_texte(texte, 21)
	var x := (zone.size.x - l - 34) / 2.0
	V.trait_svg(b, Rect2(x, zone.size.y / 2.0 - 12, 24, 24), MEDAILLE, Color("e8bd4f"))
	V.ecrire(b, x + 34, zone.size.y / 2.0 + 8, texte, 21, Charte.IVOIRE, 700, l + 6)
	b.pressed.connect(action)
	return b
