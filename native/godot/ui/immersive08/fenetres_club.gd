extends RefCounted
## Les trois fenêtres de la fiche d'un club (« Comparer », « Calendrier », « Tenue complète ») dans un même cadre (revue
## des écrans du 01/01/2027, accord de Léo) : ardoise des petites fenêtres du jeu, écusson et titre en tête, « Fermer » à
## droite, voile derrière. La fenêtre native garde son nom, son titre, Échap et sa fermeture ; seul le dessin change.
## Appelé par club_sheet_canvas.gd, qui porte les données. `rangee_match` sert aussi à la fiche d'un prêté (fiche_pret.gd).
## Cotes en unités du gabarit (C.density), comme la page derrière.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Link = preload("res://ui/entity_link.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Competition = preload("res://ui/competition_tag.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const Ardoise = preload("res://ui/contextual/match_menu_joueur.gd")
const ImmersiveDialogs = preload("res://ui/immersive08/dialogs.gd")
const Confirmation = preload("res://ui/immersive08/petite_confirmation.gd")

const MARGE := 32.0
const TETE := 96.0
const RAIL := Color(0.949, 0.925, 0.863, .13)
const TEINTES := {"V": Color("54de81"), "N": Color("a9b2b0"), "D": Color("ef8477")}
const MOIS := ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre"]
const JOURS := ["Dim.", "Lun.", "Mar.", "Mer.", "Jeu.", "Ven.", "Sam."]
const LIGNE := 56.0
const MOIS_HAUT := 54.0

# ---- Cadre ------------------------------------------------------------------------------------------

## Fenêtre vide de `taille` (contenu, hors marges) : à remplir puis à `montrer`.
static func cadre(app: Control, nom: String, titre: String, surtitre: String, grand: String, club: Dictionary, taille: Vector2) -> AcceptDialog:
	var d := AcceptDialog.new()
	d.name = nom
	d.title = titre
	app._prepare_dialog(d, C.px(taille.x + 2.0 * MARGE))
	d.borderless = true
	d.transparent = true
	d.transparent_bg = true
	var fond := Ardoise.style_ardoise(C.px(MARGE), false)
	fond.set_content_margin(SIDE_TOP, C.px(MARGE + TETE))
	d.add_theme_stylebox_override("panel", fond)
	d.add_theme_constant_override("buttons_separation", 0)
	d.get_ok_button().hide()
	d.set_meta("fenetre_club", Vector2(taille.x + 2.0 * MARGE, taille.y + 2.0 * MARGE + TETE))
	var tete := _contenu(d, "FenetreClubTete")
	var x := 0.0
	if not club.is_empty():
		var ecusson: Control = G.crest(club, C.px(68), 7.5)
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tete.add_child(ecusson)
		D.place(ecusson, Rect2(0, -TETE - 2, 68, 68))
		x = 86.0
	D.text(tete, x, -TETE + 18, surtitre.to_upper(), 22, Charte.IVOIRE_2, 700, 400)
	var nom_club := D.text(tete, x, -TETE + 60, grand.to_upper(), 38, Charte.IVOIRE, 800, taille.x - x - 180)
	nom_club.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom_club.name = "FenetreClubTitre"
	var fermer := Kit.bouton_ivoire(tete, Rect2(taille.x - 150, -TETE + 6, 150, 50), "Fermer", d.queue_free, nom + "Fermer")
	fermer.text = "Fermer"
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	Confirmation._voiler(d, app)
	return d

## Calque posé dans la zone de contenu ; l'habillage général des fenêtres (legacy_style.gd) n'y touche pas.
static func _contenu(d: AcceptDialog, nom: String) -> Control:
	var calque := Control.new()
	calque.name = nom
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.set_meta("immersive_style_applied", true)
	d.add_child(calque)
	return calque

static func montrer(app: Control, d: AcceptDialog) -> void:
	# La tête passe au-dessus du contenu (le bouton « Fermer » reste cliquable).
	d.move_child(d.get_node("FenetreClubTete"), -1)
	app.add_child(d)
	var taille: Vector2 = d.get_meta("fenetre_club")
	ImmersiveDialogs.show_centered(d, Vector2i(C.px(taille.x), C.px(taille.y)))
	var fermer := d.find_child(str(d.name) + "Fermer", true, false) as Button
	if fermer != null and fermer.is_visible_in_tree(): fermer.grab_focus()

## Identité d'un club : classements, catalogue, puis notre club.
static func club_de(app: Control, id: int) -> Dictionary:
	for division: Variant in app.model.get("leagues", []):
		for club: Variant in division.get("rows", []):
			if int(club.get("id", -1)) == id: return club
	for club: Variant in app.catalogue:
		if int(club.get("id", -1)) == id: return club
	var notre: Variant = app.model.get("club")
	return notre if notre is Dictionary and int(notre.get("id", -1)) == id else {}

# ---- Comparer ---------------------------------------------------------------------------------------

const COMPARER := Vector2(1160, 666)
const COL := [280.0, 410.0, 410.0]
const AXE := 30.0
const TETE_DUEL := 162.0
const RANGEE := 72.0

## `lignes` : [libellé, notre texte, leur texte, notre part, leur part, sens]. Part de 0 à 1 (barre) ou -1 (pas de barre) ;
## sens : 1 nous devant, -1 eux devant, 0 sans avantage.
static func comparer(app: Control, titre: String, nous: Dictionary, eux: Dictionary, nom_eux: String, lignes: Array) -> void:
	var d := cadre(app, "ClubSheetComparison", titre, "Comparer", "Face à face", {}, COMPARER)
	var grille := GridContainer.new()
	grille.name = "ClubSheetComparisonGrid"
	grille.columns = 3
	grille.set_meta("immersive_style_applied", true)
	grille.add_theme_constant_override("h_separation", C.px(AXE))
	grille.add_theme_constant_override("v_separation", 0)
	d.add_child(grille)
	var Carte: Script = load("res://ui/immersive08/club_sheet_carte.gd")
	var teintes: Array = []
	for club: Dictionary in [nous, eux]: teintes.append(Carte.lisere(Color(str(G.identity(club).get("color", "#2d6a4f")))))
	_case(grille, "", 0, TETE_DUEL, 28, Charte.IVOIRE_2)
	for i in 2:
		var club: Dictionary = [nous, eux][i]
		var tete := _case(grille, G.club_name(club) if i == 0 else nom_eux, i + 1, TETE_DUEL, 28, Charte.IVOIRE)
		var marge := StyleBoxEmpty.new()
		marge.content_margin_top = C.px(108)
		tete.add_theme_stylebox_override("normal", marge)
		if club.is_empty(): continue
		var ecusson: Control = G.crest(club, C.px(104), 7.5)
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tete.add_child(ecusson)
		D.place(ecusson, Rect2(COL[1] - 104 if i == 0 else 0.0, -4, 104, 104))
	# Trait de partage entre les deux clubs.
	D.rect(grille.get_child(1), Rect2(COL[1] + AXE / 2.0 - 1, 4, 2, COMPARER.y - 8), Color(Charte.IVOIRE, .16))
	for ligne: Array in lignes:
		var libelle := _case(grille, str(ligne[0]), 0, RANGEE, 25, Charte.IVOIRE_2, 600)
		libelle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		D.line(libelle, Vector2(0, 0), Vector2(COMPARER.x, 0), Color(Charte.IVOIRE, .10))
		for i in 2:
			var devant: bool = int(ligne[5]) == (1 if i == 0 else -1)
			var derriere: bool = int(ligne[5]) == (-1 if i == 0 else 1)
			var valeur := _case(grille, str(ligne[1 + i]), i + 1, RANGEE, 32, Charte.IVOIRE_2 if derriere else Charte.IVOIRE)
			if devant: valeur.name = "ClubSheetComparisonAvance"
			valeur.add_theme_constant_override("line_spacing", 0)
			var part := float(ligne[3 + i])
			var large: float = COL[i + 1]
			D.rect(valeur, Rect2(0, 54, large, 10), RAIL, 5)
			if part > 0.0:
				var plein := maxf(10.0, large * clampf(part, 0.0, 1.0))
				D.rect(valeur, Rect2(large - plein if i == 0 else 0.0, 54, plein, 10), teintes[i], 5)
	montrer(app, d)

static func _case(grille: GridContainer, texte: String, colonne: int, haut: float, corps: int, couleur: Color, poids: int = 800) -> Label:
	var l := C.label(texte, corps, couleur, true, poids)
	l.custom_minimum_size = Vector2(C.px(COL[colonne]), C.px(haut))
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if colonne == 1 else HORIZONTAL_ALIGNMENT_LEFT
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("immersive_style_applied", true)
	grille.add_child(l)
	return l

# ---- Calendrier -------------------------------------------------------------------------------------

const CALENDRIER := Vector2(1180, 820)

static func calendrier(app: Control, club: Dictionary, nom_club: String, id: int, matchs: Array) -> void:
	var d := cadre(app, "ClubCalendarDialog", "Calendrier · " + nom_club, "Calendrier", nom_club, club, CALENDRIER)
	d.set_meta("navigation_read_only", true)
	d.set_meta("entity_kind", "club-calendar")
	d.set_meta("entity_id", str(id))
	_bilan(d.get_node("FenetreClubTete"), matchs)
	var defile := ScrollContainer.new()
	defile.name = "ClubCalendarScroll"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.set_meta("immersive_style_applied", true)
	d.add_child(defile)
	var corps := Control.new()
	corps.name = "ClubCalendarBody"
	defile.add_child(corps)
	var y := 0.0
	var mois := ""
	var prochain := -1
	var vise := 0.0
	for i in matchs.size():
		if not matchs[i].get("played", false):
			prochain = i
			break
	var rang := 0
	for i in matchs.size():
		var f: Dictionary = matchs[i]
		var iso := str(f.get("date")) if f.get("date") != null else ""
		var cle := iso.left(7)
		if cle != mois or i == 0:
			mois = cle
			rang = 0
			if i > 0: y += 12.0
			D.text(corps, 12, y + 36, "%s %s" % [MOIS[clampi(int(cle.right(2)) - 1, 0, 11)], cle.left(4)] if cle.length() == 7 else "Date à fixer", 26, Charte.IVOIRE, 800, 500)
			y += MOIS_HAUT
		if i == prochain: vise = y
		rangee_match(app, corps, Rect2(0, y, 1158, LIGNE), f, {"nom": "ClubCalendarRow%d" % i, "lien": "ClubCalendarOpponent%d" % i, "rang": rang, "prochain": i == prochain, "fenetre": d})
		y += LIGNE
		rang += 1
	if matchs.is_empty(): D.text(corps, 12, 60, "Aucun match programmé cette saison.", 26, Charte.IVOIRE_2, 600, 900)
	corps.custom_minimum_size = Vector2(C.px(1158), C.px(y + 8))
	montrer(app, d)
	# Ouvert sur le prochain match, un résultat encore visible au-dessus.
	if prochain > 2:
		var id_defile := defile.get_instance_id()
		var cible := C.px(maxf(0.0, vise - 3.0 * LIGNE))
		var placer := func():
			var s := instance_from_id(id_defile) as ScrollContainer
			if s != null and s.is_inside_tree(): s.scroll_vertical = cible
		for passe in 2: app.get_tree().create_timer(.02 + passe * .08).timeout.connect(placer)

## Victoires, nuls et défaites de la saison, à gauche de « Fermer » ; rien avant le premier match.
static func _bilan(tete: Control, matchs: Array) -> void:
	var joues: Array = matchs.filter(func(f: Dictionary) -> bool: return f.get("played", false))
	if joues.is_empty(): return
	var x := CALENDRIER.x - 180.0
	for code: String in ["D", "N", "V"]:
		var n := joues.filter(func(f: Dictionary) -> bool: return str(f.get("outcome", "")) == code).size()
		x -= 78.0
		var case := D.rect(tete, Rect2(x, -TETE + 6, 70, 50), Color(TEINTES[code], .16), Charte.RAYON_PETIT)
		case.name = "ClubCalendarBilan" + code
		D.text(case, 35, 34, "%d %s" % [n, code], 26, TEINTES[code], 800, 66, HORIZONTAL_ALIGNMENT_CENTER)
	(tete.get_node("FenetreClubTitre") as Label).size.x = C.px(x - 86.0 - 16.0)

## Une rencontre : jour, lieu en pastille, écusson et adversaire, résultat en couleur ou heure du coup d'envoi, compétition.
## `options` : nom, lien (nom du bouton), rang (rayure), prochain, fenetre (à fermer au clic), mois (jour et mois écrits),
## competition (faux : sans la colonne).
static func rangee_match(app: Control, parent: Control, zone: Rect2, f: Dictionary, options: Dictionary = {}) -> Control:
	var large := zone.size.x
	var milieu := zone.size.y / 2.0
	var ligne := D.rect(parent, zone, Color(Charte.IVOIRE, .13) if options.get("prochain", false) else Color.TRANSPARENT, Charte.RAYON_PETIT)
	ligne.name = str(options.get("nom", "Rencontre"))
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	if not options.get("prochain", false):
		var rayure: Variant = SurvolLigne.rayure(ligne, int(options.get("rang", 0)))
		if rayure != null: D.place(rayure, Rect2(0, 0, large, zone.size.y))
	var iso := str(f.get("date")) if f.get("date") != null else ""
	var jour := "—"
	if iso.length() >= 10:
		var n := int(iso.substr(8, 2))
		if options.get("mois", false): jour = load("res://ui/immersive08/transfert_kit.gd").date_courte(iso)
		else: jour = "%s %s" % [JOURS[int(Time.get_datetime_dict_from_datetime_string(iso.left(10), true).get("weekday", 0))], "1er" if n == 1 else str(n)]
	D.text(ligne, 12, milieu + 9, jour, 25, Charte.IVOIRE_2, 600, 112)
	var neutre: bool = f.get("neutral", false)
	var chez: bool = f.get("home", false)
	D.chip(ligne, Rect2(128, milieu - 17, 92, 34), "Neutre" if neutre else "Dom." if chez else "Ext.", Charte.IVOIRE_2 if neutre else Charte.GAIN if chez else Charte.INTENSIF)
	var id := int(f.get("opponent", -1))
	var adversaire := club_de(app, id)
	var ecusson: Control = G.crest(adversaire, C.px(42), 7.5)
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(ecusson)
	D.place(ecusson, Rect2(236, milieu - 21, 42, 42))
	var avec_competition: bool = options.get("competition", true)
	var x_resultat := large - (486.0 if avec_competition else 166.0)
	var notre: bool = id == int(app.model.get("club", {}).get("id", -2))
	var zone_nom := Rect2(290, milieu - 20, x_resultat - 306, 40)
	var nom := G.club_name(adversaire)
	var encre := Charte.VERT_CLAIR if notre else Charte.IVOIRE
	var bouton := Link.name_link(app, ligne, zone_nom, "club", id, nom, 26, encre, str(options.get("lien", "")))
	if bouton is Button and options.get("fenetre") is Window:
		# Même destination, avec la fenêtre d'origine pour l'historique, puis elle se ferme.
		for c: Dictionary in (bouton as Button).pressed.get_connections(): (bouton as Button).pressed.disconnect(c.callable)
		Link.bind(bouton, app, Link.target("club", id), nom, options.fenetre)
		(bouton as Button).pressed.connect((options.fenetre as Window).queue_free)
	# Petite fenêtre : le bouton grandit vers le bas (hauteur minimale) ; il reste centré sur sa ligne.
	bouton.resized.connect(_centrer.bind(bouton))
	_centrer(bouton)
	if f.get("played", false):
		var code := str(f.get("outcome", "N"))
		var case := D.rect(ligne, Rect2(x_resultat, milieu - 18, 36, 36), TEINTES.get(code, TEINTES.N), 7)
		D.text(case, 18, 27, code, 24, Charte.PANNEAU, 800, 36, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(ligne, x_resultat + 48, milieu + 10, "%d–%d" % [int(f.get("for", 0)), int(f.get("against", 0))], 28, Charte.IVOIRE, 800, 106)
	else:
		var heure: Variant = f.get("kickoffLocal")
		if heure is String and not (heure as String).is_empty(): D.text(ligne, x_resultat, milieu + 9, heure, 25, Charte.IVOIRE if options.get("prochain", false) else Charte.IVOIRE_2, 700, 80)
	if avec_competition:
		if options.get("prochain", false): R.pastille(ligne, x_resultat + 76, milieu + 7, "Prochain", Charte.IVOIRE, "", "ClubCalendarNext", 20)
		Competition.build(ligne, Rect2(large - 274, milieu - 18, 264, 36), str(f.get("competitionId", "")), app.model, {"court": true, "taille": 22, "logo": 28})
	return ligne

static func _centrer(nom: Control) -> void:
	var ligne := nom.get_parent() as Control
	if ligne != null: nom.position.y = roundf((ligne.size.y - nom.size.y) / 2.0)

# ---- Tenue complète ---------------------------------------------------------------------------------

const TENUE := Vector2(1260, 430)

static func tenue(app: Control, club: Dictionary) -> void:
	var planche := Tenue.planche(club, 300.0 * C.density)
	if planche == null: return
	var nom := G.club_name(club)
	var d := cadre(app, "ClubKitDialog", "Tenue · " + nom, "Tenue complète", nom, club, TENUE)
	var corps := _contenu(d, "ClubKitBoard")
	var pieces := planche.get_children()
	var larges: Array[float] = [336.0, 336.0, 336.0, 192.0]
	var legendes := ["Maillot, face", "Maillot, dos", "Short", "Chaussettes"]
	var x := 0.0
	for i in mini(pieces.size(), 4):
		var piece := pieces[i] as Control
		var carte := D.rect(corps, Rect2(x, 0, larges[i], TENUE.y), Charte.PANNEAU, Charte.RAYON_CARTE)
		carte.name = "ClubKitCarte%d" % i
		planche.remove_child(piece)
		piece.custom_minimum_size = Vector2.ZERO
		carte.add_child(piece)
		# Images carrées à marges transparentes : même côté pour les quatre, sinon les chaussettes rétrécissent dans leur carte étroite.
		var cote := TENUE.y - 76.0
		D.place(piece, Rect2((larges[i] - cote) / 2.0, 10, cote, cote))
		D.text(carte, larges[i] / 2.0, TENUE.y - 24, legendes[i], 24, Charte.IVOIRE_2, 700, larges[i] - 16, HORIZONTAL_ALIGNMENT_CENTER)
		x += larges[i] + 20.0
	planche.free()
	montrer(app, d)
