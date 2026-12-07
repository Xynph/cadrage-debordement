extends RefCounted
## Écran 02 · Création de carrière, le manager en trois écrans successifs (maquette A de Léo du 07/12/2026, découpée
## le même jour : un seul écran était trop chargé) :
## 1. « Qui es-tu ? » (Identité) : genre, prénom, nom, naissance et âge, nationalité, club de cœur ;
## 2. « Ton visage » : les 8 visages du genre et de la tranche d'âge (banque art/managers, ui/visage_manager.gd), une case
##    pour importer sa photo (ui/visage_manager_photo.gd) et « Au hasard » ;
## 3. « Ton parcours » : passé, ancien poste, diplôme, ton rugby, caractère.
## À droite, la fiche résumé se remplit d'un écran à l'autre. Un clic choisit ; le gros bouton avance, « ← » revient
## sans rien perdre (l'état reste dans management_ui) ; le dernier ouvre le choix du club.
## L'âge (révolu au début de la carrière, 13/07/2026) est borné à ce que couvrent les visages (30 à 69 ans) ; changer
## le genre ou l'âge ne laisse jamais choisi un visage qui ne colle plus. L'identité part au moteur avec la carrière
## (champ `manager` de new_career, native/engine/identite-manager.cjs) ; rien n'est enregistré avant « Prendre les rênes ».
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const Visage = preload("res://ui/visage_manager.gd")
const PORTRAIT = preload("res://guide/coach_portrait.gd")
const Identity = preload("res://ui/player_identity.gd")

const ETAT := "creation_manager"
const ETAPE := "creation_step"
## Écran de l'étape « toi » : identite → visage → parcours (07/12/2026 : l'écran unique était trop chargé).
const PAGE := "creation_toi"
## [écran, libellé du fil, nom du lien du fil, titre, bouton pour avancer]
const PAGES := [["identite", "Identité", "CreationStepIdentity", "QUI ES-TU ?", "Visage  →"],
	["visage", "Visage", "CreationStepFace", "TON VISAGE", "Parcours  →"],
	["parcours", "Parcours", "CreationStepPath", "TON PARCOURS", "Choisir mon club  →"]]
## Début de la carrière Monde (worker.cjs, identite-manager.cjs DEBUT_CARRIERE) : l'âge affiché est celui de ce jour.
const DEBUT := [2026, 7, 13]
const MOIS := ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre"]
## [code moteur, drapeau, nom] : cinq nations en pastilles, les autres dans « Autre ».
const NATIONS := [["FRA", "fr", "France"], ["ENG", "gb-eng", "Angleterre"], ["IRL", "ie", "Irlande"], ["RSA", "za", "Afrique du Sud"], ["NZL", "nz", "Nouvelle-Zélande"],
	["SCO", "gb-sct", "Écosse"], ["WAL", "gb-wls", "Pays de Galles"], ["ITA", "it", "Italie"], ["AUS", "au", "Australie"], ["ARG", "ar", "Argentine"],
	["FIJ", "fj", "Fidji"], ["SAM", "ws", "Samoa"], ["TGA", "to", "Tonga"], ["JPN", "jp", "Japon"], ["GEO", "ge", "Géorgie"], ["ESP", "es", "Espagne"],
	["POR", "pt", "Portugal"], ["ROU", "ro", "Roumanie"], ["USA", "us", "États-Unis"], ["CAN", "ca", "Canada"]]
const NATIONS_PASTILLES := 5
## [valeur, masculin, féminin, couleur] ; les trois premiers : passé de joueur (ancien poste demandé).
const PASSES := [["international", "International", "Internationale", Charte.CONFIANCE], ["pro", "Pro", "Pro", Charte.MORAL], ["amateur", "Amateur", "Amateur", Charte.CONDITION],
	["formateur", "Formateur", "Formatrice", Charte.INTENSIF], ["preparateur", "Préparateur", "Préparatrice", Charte.DORE], ["analyste", "Analyste", "Analyste", Charte.REPOS]]
const POSTES := [[1, "Pilier", "Pilier"], [2, "Talonneur", "Talon."], [3, "2e ligne", "2e l."], [4, "3e ligne", "3e l."], [5, "Demi de mêlée", "Mêlée"],
	[6, "Ouverture", "Ouv."], [7, "Centre", "Centre"], [8, "Ailier", "Ailier"], [9, "Arrière", "Arrière"]]
const DIPLOMES := [["initial", "Initial", Charte.IVOIRE_2], ["confirme", "Confirmé", Charte.CONDITION], ["avance", "Avancé", Charte.MORAL], ["elite", "Élite", Charte.CONFIANCE]]
const RUGBY := [["conquete", "Conquête", Charte.PERTE], ["large", "Jeu large", Charte.MORAL], ["occupation", "Occupation", Charte.INTENSIF], ["equilibre", "Équilibre", Charte.CONDITION]]
## [valeur, masculin, féminin, couleur]
const CARACTERES := [["calme", "Calme", "Calme", Charte.REPOS], ["passionne", "Passionné", "Passionnée", Charte.PERTE], ["methodique", "Méthodique", "Méthodique", Charte.MORAL], ["franc", "Franc", "Franche", Charte.INTENSIF]]
const NOM_VALIDE := "^[\\p{L}](?:[\\p{L}' ’-]{0,22}[\\p{L}])?$"

# ================================================================ état

## État de la fiche (management_ui) avec ses valeurs de départ : genre à choisir, 45 ans, France.
static func etat(app: Control) -> Dictionary:
	if not app.management_ui.get(ETAT) is Dictionary:
		app.management_ui[ETAT] = {"genre": "", "prenom": "", "nom": "", "jour": 1, "mois": 1, "annee": DEBUT[0] - 45,
			"nation": "FRA", "visage": "", "photo": "", "passe": "pro", "poste": 5, "diplome": "confirme", "rugby": "equilibre",
			"caractere": "calme", "club": -1}
	return app.management_ui[ETAT]

static func feminin(e: Dictionary) -> bool:
	return str(e.get("genre", "")) == "f"

static func _accord(e: Dictionary, masculin: String, feminin_: String) -> String:
	return feminin_ if feminin(e) else masculin

static func jours_du_mois(annee: int, mois: int) -> int:
	if mois == 2: return 29 if (annee % 4 == 0 and annee % 100 != 0) or annee % 400 == 0 else 28
	return 30 if mois in [4, 6, 9, 11] else 31

## Âge révolu au début de la carrière.
static func age(e: Dictionary) -> int:
	var a := DEBUT[0] - int(e.annee)
	if DEBUT[1] < int(e.mois) or (DEBUT[1] == int(e.mois) and DEBUT[2] < int(e.jour)): a -= 1
	return a

## Date bornée : jour valide pour le mois, âge entre 30 et 69 ans au début de la carrière.
static func borner(e: Dictionary) -> void:
	e.annee = clampi(int(e.annee), DEBUT[0] - Visage.AGE_MAX - 1, DEBUT[0] - Visage.AGE_MIN)
	e.mois = clampi(int(e.mois), 1, 12)
	e.jour = clampi(int(e.jour), 1, jours_du_mois(int(e.annee), int(e.mois)))
	if age(e) > Visage.AGE_MAX:
		e.annee = DEBUT[0] - Visage.AGE_MAX - 1
		if age(e) > Visage.AGE_MAX: e.mois = DEBUT[1]; e.jour = DEBUT[2] + 1
	if age(e) < Visage.AGE_MIN:
		e.annee = DEBUT[0] - Visage.AGE_MIN
		if age(e) < Visage.AGE_MIN: e.mois = DEBUT[1]; e.jour = DEBUT[2]
	e.jour = clampi(int(e.jour), 1, jours_du_mois(int(e.annee), int(e.mois)))
	# Jamais un visage de la banque qui ne colle plus au genre ou à l'âge.
	if not str(e.visage).is_empty() and not Visage.convient(str(e.visage), str(e.genre), age(e)): e.visage = ""

## Photo importée et choisie : un visage de la banque cliqué ensuite la laisse dans sa case, re-sélectionnable.
static func photo_active(e: Dictionary) -> bool:
	return not str(e.photo).is_empty() and bool(e.get("photo_choisie", true))

static func passe_joueur(passe: String) -> bool:
	return passe in ["international", "pro", "amateur"]

static func nom_valide(texte: String) -> bool:
	return RegEx.create_from_string(NOM_VALIDE).search(texte) != null

static func complet(e: Dictionary) -> bool:
	return identite_ok(e) and (not str(e.visage).is_empty() or photo_active(e))

## Champ `manager` de new_career ; {} tant que la fiche n'est pas complète (création comme avant).
static func payload(app: Control) -> Dictionary:
	if not app.management_ui.get(ETAT) is Dictionary: return {}
	var e: Dictionary = app.management_ui[ETAT]
	borner(e)
	if not complet(e): return {}
	var visage := {"type": "banque", "id": str(e.visage)}
	if photo_active(e):
		# Photo importée : le visage de repli (fichier absent) est celui choisi, sinon le premier de la tranche.
		var repli := str(e.visage) if not str(e.visage).is_empty() else Visage.visages(str(e.genre), Visage.tranche(age(e)))[0]
		visage = {"type": "photo", "id": repli, "fichier": str(e.photo)}
	return {"genre": str(e.genre), "prenom": str(e.prenom).strip_edges(), "nom": str(e.nom).strip_edges(),
		"naissance": "%04d-%02d-%02d" % [int(e.annee), int(e.mois), int(e.jour)], "nation": str(e.nation), "visage": visage,
		"passe": str(e.passe), "poste": int(e.poste) if passe_joueur(str(e.passe)) else null, "diplome": str(e.diplome),
		"rugby": str(e.rugby), "caractere": str(e.caractere), "clubCoeur": int(e.club) if int(e.club) >= 0 else null}

## Texture du visage choisi (photo importée, sinon banque) ; null sans visage.
static func texture(e: Dictionary) -> Texture2D:
	if photo_active(e):
		var tex := Visage.photo(str(e.photo))
		if tex != null: return tex
	return Visage.banque(str(e.visage)) if not str(e.visage).is_empty() else null

static func _changer(app: Control, cle: String, valeur: Variant) -> void:
	var e := etat(app)
	e[cle] = valeur
	if cle == "passe" and passe_joueur(str(valeur)) and int(e.poste) < 1: e.poste = 5
	borner(e)
	app._render(false)

## « Au hasard » : un visage de la banque tiré parmi ceux du genre et de l'âge (côté écran, jamais le hasard du jeu) ;
## une photo importée reste dans sa case.
static func au_hasard(app: Control) -> void:
	var e := etat(app)
	if not str(e.genre) in ["f", "h"]: return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var choix := Visage.visages(str(e.genre), Visage.tranche(age(e)))
	e.visage = choix[rng.randi_range(0, choix.size() - 1)]
	e.photo_choisie = false
	app._render(false)

# ---------------------------------------------------------------- écrans successifs

## Genre, prénom et nom valides : l'écran « Visage » s'ouvre.
static func identite_ok(e: Dictionary) -> bool:
	return str(e.genre) in ["f", "h"] and nom_valide(str(e.prenom)) and nom_valide(str(e.nom))

## Écran de l'étape en cours (identite, visage, parcours).
static func page(app: Control) -> String:
	var p := str(app.management_ui.get(PAGE, "identite"))
	return p if p in ["identite", "visage", "parcours"] else "identite"

static func accessible(e: Dictionary, p: String) -> bool:
	match p:
		"identite": return true
		"visage": return identite_ok(e)
	return complet(e)

## L'écran peut-il passer au suivant ?
static func page_ok(e: Dictionary, p: String) -> bool:
	return identite_ok(e) if p == "identite" else complet(e)

static func aller(app: Control, p: String) -> void:
	if not accessible(etat(app), p): return
	app.management_ui[ETAPE] = "toi"
	app.management_ui[PAGE] = p
	app._render()

static func suivant(app: Control) -> void:
	var e := etat(app)
	var p := page(app)
	if not page_ok(e, p): return
	match p:
		"identite": aller(app, "visage")
		"visage": aller(app, "parcours")
		_:
			app.management_ui[ETAPE] = "club"
			app._render()

## « 4 Club » du fil : seulement une fois la fiche complète.
static func aller_club(app: Control) -> void:
	if not complet(etat(app)): return
	app.management_ui[ETAPE] = "club"
	app._render()

static func precedent(app: Control) -> void:
	match page(app):
		"visage": aller(app, "identite")
		"parcours": aller(app, "visage")

# ================================================================ page

static func build(app: Control) -> Control:
	var screen: Vector2i = app.get_window().size
	C.configure(screen.y, screen.x)
	var e := etat(app)
	borner(e)
	var page := C.v(0)
	page.name = "CarnetCreation"
	page.set_meta("creation_club_step", true)
	page.set_meta("creation_identite_step", true)
	var installed: Array = app.pack_manager.installed("creation")
	var preferred: String = app.pack_manager.selected_id("creation")
	var pack_label := "Jeu de base"
	for pack: Dictionary in installed:
		if str(pack.get("id", "")) == preferred: pack_label = load("res://ui/pack_views.gd").titre_personnalisation(app, preferred, "creation")
	var p := page(app)
	if not accessible(e, p):
		p = "identite"
		app.management_ui[PAGE] = p
	if p == "parcours": e.parcours_vu = true
	var index := ["identite", "visage", "parcours"].find(p)
	page.set_meta("creation_ctx", {"etape": "toi", "page": p, "selected": {}, "teams": [], "preferred": preferred, "pack_name": pack_label})
	G.fill(page, true)
	page.theme = load("res://ui/immersive08/legacy_style.gd").theme(C.IVORY)
	var titre := C.label(str(PAGES[index][3]), 37, C.IVORY, true, 800)
	titre.name = "CreationIdentityTitle"
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	page.add_child(titre)
	var ecart := Control.new()
	ecart.custom_minimum_size.y = C.px(14)
	page.add_child(ecart)
	# Gauche : l'écran en cours ; droite : la fiche résumé qui se remplit d'un écran à l'autre, et Gabi.
	var rangee := C.h(28)
	rangee.name = "CreationIdentityRow"
	C.fill(rangee, true)
	page.add_child(rangee)
	match p:
		"identite": _page_identite(app, rangee, e, screen)
		"visage": _visages(app, rangee, e)
		_: _page_parcours(app, rangee, e, screen)
	var cote := C.v(18)
	cote.name = "CreationSheet"
	cote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cote.size_flags_stretch_ratio = 1.55 if p == "visage" else 1.0
	rangee.add_child(cote)
	if p == "visage":
		_scene_visage(cote, e)
	else:
		_resultat(app, cote, e)
		cote.add_child(C.fill(Control.new(), true))
		var gabi := C.h(0)
		cote.add_child(gabi)
		_gabi(gabi)
	var bas := C.h(16)
	bas.name = "CreationIdentityFoot"
	var ecart_bas := Control.new()
	ecart_bas.custom_minimum_size.y = C.px(14)
	page.add_child(ecart_bas)
	page.add_child(bas)
	if p != "identite":
		var retour: Button = load("res://ui/immersive08/creation_canvas.gd")._lien("←  " + str(PAGES[index - 1][1]), func(): precedent(app), "CreationIdentityBack", 20)
		retour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bas.add_child(retour)
	bas.add_child(C.fill(Control.new()))
	var go: Button = load("res://ui/creation_lignes.gd")._bouton_or(str(PAGES[index][4]), func(): suivant(app), "CreationIdentityNext", page_ok(e, p))
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.clip_text = false
	go.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	go.custom_minimum_size.x = maxf(go.custom_minimum_size.x, C.px(340))
	bas.add_child(go)
	return page

static func _panneau(parent: Node, id: String, ratio: float) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = id
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 18), Charte.RAYON_PANNEAU))
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cadre.size_flags_stretch_ratio = ratio
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(cadre)
	var col := C.v(12)
	cadre.add_child(col)
	return col

static func _caps(texte: String, taille: int = 16, couleur: Color = Charte.IVOIRE_2) -> Label:
	var l := C.label(texte.to_upper(), taille, couleur, true, 700)
	l.add_theme_font_override("font", Charte.TITRE_GRAS)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

## Pilule de choix (clic direct) ; le choix actif est cerclé de crème et coché.
static func _pilule(texte: String, actif: bool, couleur: Color, action: Callable, id: String, taille: int = 17, icone: Texture2D = null) -> Button:
	var b: Button = load("res://ui/creation_lignes.gd")._choix(texte.to_upper(), actif, couleur, action, id, "", taille)
	b.add_theme_font_override("font", Charte.TITRE_GRAS)
	b.clip_text = false
	b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if icone != null:
		b.icon = icone
		b.add_theme_constant_override("icon_max_width", C.px(26))
	return b

# ---------------------------------------------------------------- visages

## Écran « Visage » : la grille seule, en grand ; les 8 visages du genre et de l'âge saisis à l'écran « Identité »,
## plus la case « importer » et « Au hasard ».
static func _visages(app: Control, rangee: HBoxContainer, e: Dictionary) -> void:
	var col := _panneau(rangee, "CreationFaces", 1.0)
	var tranche := Visage.tranche(age(e))
	var grille := GrilleVisages.new()
	grille.name = "CreationFacesGrid"
	grille.ecart = C.px(16)
	C.fill(grille, true)
	col.add_child(grille)
	if str(e.genre) in ["f", "h"]:
		for id: String in Visage.visages(str(e.genre), tranche):
			var visage_id := id
			grille.add_child(_case(Visage.banque(id), str(e.visage) == id and not photo_active(e), func(): _choisir_visage(app, visage_id), "CreationFace_" + id, id))
		# Case « importer » : disponible quels que soient le genre et l'âge.
		var photo := Visage.photo(str(e.photo)) if not str(e.photo).is_empty() else null
		# Photo gardée dans sa case : un clic la choisit de nouveau ; déjà choisie, un clic en importe une autre.
		var importer := _case(photo, photo != null and photo_active(e), func(): _cliquer_photo(app), "CreationFaceImport", "Importer")
		if photo == null:
			# Dossier et « + » au centre de la case.
			var centre := CenterContainer.new()
			centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
			importer.add_child(centre)
			centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var ligne := C.h(4)
			ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
			centre.add_child(ligne)
			var plus := C.label("+", 56, Charte.IVOIRE_2, true, 800)
			plus.add_theme_font_override("font", Charte.TITRE_EXTRA)
			plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ligne.add_child(plus)
			ligne.add_child(C.icon("folder", 72, Charte.IVOIRE_2))
		else:
			var badge := C.icon("folder", 26, Charte.IVOIRE)
			importer.add_child(badge)
			badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
			badge.offset_left = C.px(8); badge.offset_top = -C.px(34)
		importer.tooltip_text = "Importer une photo"
		grille.add_child(importer)
	var pied := C.h(10)
	col.add_child(pied)
	pied.add_child(C.fill(Control.new()))
	var hasard: Button = load("res://ui/immersive08/creation_canvas.gd")._lien("Au hasard", func(): au_hasard(app), "CreationIdentityRandom", 17)
	hasard.icon = C.icon_texture("renew", Charte.IVOIRE_2)
	hasard.add_theme_constant_override("icon_max_width", C.px(22))
	pied.add_child(hasard)

static func _choisir_visage(app: Control, id: String) -> void:
	var e := etat(app)
	e.visage = id
	e.photo_choisie = false
	app._render(false)

static func _cliquer_photo(app: Control) -> void:
	var e := etat(app)
	if not str(e.photo).is_empty() and not photo_active(e) and Visage.photo(str(e.photo)) != null:
		e.photo_choisie = true
		app._render(false)
		return
	_importer(app)

static func _importer(app: Control) -> void:
	load("res://ui/visage_manager_photo.gd").choisir(app, func(fichier: String):
		if fichier.is_empty() or not app.is_inside_tree(): return
		var e := etat(app)
		e.photo = fichier
		e.photo_choisie = true
		app._render(false))

## Case de la grille : visage carré aux coins arrondis, cerclé de doré et coché quand il est choisi.
static func _case(tex: Texture2D, choisi: bool, action: Callable, id: String, libelle: String) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = libelle
	b.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var rayon := Charte.RAYON_CARTE
	var normal := Visuel._boite(Charte.PANNEAU_3, Color.TRANSPARENT, rayon, 0)
	var survol := Visuel._boite(Charte.PANNEAU_2, Charte.IVOIRE_3, rayon, 0)
	var focus := Visuel._boite(Color.TRANSPARENT, Charte.IVOIRE, rayon, 0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", focus)
	b.set_meta("choisi", choisi)
	if tex != null:
		var face := Visage.vue(tex, "Face")
		b.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if choisi:
		var cadre := Panel.new()
		cadre.name = "Choisi"
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := Visuel._boite(Color.TRANSPARENT, Charte.OR, rayon, 0)
		s.set_border_width_all(maxi(2, C.px(5)))
		cadre.add_theme_stylebox_override("panel", s)
		b.add_child(cadre)
		cadre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var coche := Panel.new()
		coche.name = "Coche"
		coche.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coche.add_theme_stylebox_override("panel", Visuel._boite(Charte.OR, Color.TRANSPARENT, Charte.RAYON_PILULE, 0))
		b.add_child(coche)
		var cote := C.px(40)
		coche.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		coche.offset_left = -cote - C.px(10); coche.offset_right = -C.px(10)
		coche.offset_top = C.px(10); coche.offset_bottom = C.px(10) + cote
		var icone := C.icon("check", 28, Charte.ENCRE)
		coche.add_child(icone)
		icone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for bord in ["offset_left", "offset_top"]: icone.set(bord, C.px(6))
		for bord in ["offset_right", "offset_bottom"]: icone.set(bord, -C.px(6))
	b.pressed.connect(action)
	return b

## Grille carrée qui remplit sa place sans jamais déborder : `colonnes` × `lignes` cases carrées centrées.
class GrilleVisages extends Container:
	var colonnes := 3
	var lignes := 3
	var ecart := 12
	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN: return
		var cases := get_children().filter(func(n: Node): return n is Control and (n as Control).visible)
		if cases.is_empty(): return
		var cote := floorf(minf((size.x - ecart * (colonnes - 1)) / colonnes, (size.y - ecart * (lignes - 1)) / lignes))
		cote = maxf(cote, 8.0)
		var largeur := cote * colonnes + ecart * (colonnes - 1)
		var hauteur := cote * lignes + ecart * (lignes - 1)
		var depart := Vector2((size.x - largeur) / 2.0, (size.y - hauteur) / 2.0)
		for i in cases.size():
			var x := i % colonnes
			var y := i / colonnes
			fit_child_in_rect(cases[i], Rect2(depart + Vector2(x, y) * (cote + ecart), Vector2(cote, cote)))
	func _get_minimum_size() -> Vector2:
		return Vector2(60, 60)

# ---------------------------------------------------------------- fiche

## Panneau des lignes d'un écran (fond rayé, une ligne par donnée).
static func _lignes(rangee: HBoxContainer) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = "CreationSheetFields"
	var s := Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 0)
	s.content_margin_top = C.px(10); s.content_margin_bottom = C.px(10)
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(s, Charte.RAYON_PANNEAU))
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cadre.size_flags_stretch_ratio = 1.7
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rangee.add_child(cadre)
	var lignes := C.v(0)
	cadre.add_child(lignes)
	return lignes

## Écran « Identité » : genre, prénom et nom, naissance, nationalité, club de cœur.
static func _page_identite(app: Control, rangee: HBoxContainer, e: Dictionary, screen: Vector2i) -> void:
	var lignes := _lignes(rangee)
	var compact := screen.x < 1600
	var i := 0
	var r := _ligne(lignes, "CreationRowGender", "Tu es", i); i += 1
	for g in [["f", "Femme"], ["h", "Homme"]]:
		var valeur: String = g[0]
		r.add_child(_pilule(g[1], str(e.genre) == valeur, Charte.IVOIRE_2, func(): _changer(app, "genre", valeur), "CreationGenre_" + valeur, 20))
	# Prénom et nom.
	r = _ligne(lignes, "CreationRowName", "Prénom", i); i += 1
	r.add_child(_champ(app, "prenom", "CreationFirstName"))
	var nom_caps := _caps("Nom", 16)
	r.add_child(nom_caps)
	r.add_child(_champ(app, "nom", "CreationLastName"))
	# Naissance et âge.
	r = _ligne(lignes, "CreationRowBirth", "Naissance", i); i += 1
	var jours: Array = []
	for j in jours_du_mois(int(e.annee), int(e.mois)): jours.append(str(j + 1))
	r.add_child(_menu(jours, int(e.jour) - 1, func(k: int): _changer(app, "jour", k + 1), "CreationBirthDay", C.px(110)))
	r.add_child(_menu(MOIS, int(e.mois) - 1, func(k: int): _changer(app, "mois", k + 1), "CreationBirthMonth", C.px(190)))
	var annees: Array = []
	var premiere := DEBUT[0] - Visage.AGE_MAX - 1
	for a in range(premiere, DEBUT[0] - Visage.AGE_MIN + 1): annees.append(str(a))
	r.add_child(_menu(annees, int(e.annee) - premiere, func(k: int): _changer(app, "annee", premiere + k), "CreationBirthYear", C.px(140)))
	var age_l := C.label("%d ans" % age(e), 30, Charte.IVOIRE, true, 800)
	age_l.name = "CreationAge"
	age_l.add_theme_font_override("font", Charte.TITRE_EXTRA)
	age_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(age_l)
	# Nationalité : cinq pastilles, les autres dans « Autre ».
	r = _ligne(lignes, "CreationRowNation", "Nationalité", i); i += 1
	var pastilles := 3 if compact else NATIONS_PASTILLES
	var dans_autre := true
	for k in pastilles:
		var n: Array = NATIONS[k]
		var code: String = n[0]
		if str(e.nation) == code: dans_autre = false
		r.add_child(_pilule(n[2], str(e.nation) == code, Charte.IVOIRE_2, func(): _changer(app, "nation", code), "CreationNation_" + code, 16, Identity.flag_texture(n[1])))
	var autres: Array = ["Autre"]
	var choisi := 0
	for k in range(pastilles, NATIONS.size()):
		autres.append(NATIONS[k][2])
		if str(e.nation) == NATIONS[k][0]: choisi = autres.size() - 1
	var autre := _menu(autres, choisi if dans_autre else 0, func(k: int):
		if k > 0: _changer(app, "nation", NATIONS[pastilles + k - 1][0]), "CreationNationOther", C.px(260))
	# Noms longs (« Nouvelle-Zélande ») jamais coupés ; drapeau à la taille de ceux des pastilles.
	autre.clip_text = false
	autre.fit_to_longest_item = true
	autre.add_theme_constant_override("icon_max_width", C.px(26))
	if dans_autre:
		for k in NATIONS.size():
			if NATIONS[k][0] == str(e.nation): autre.set_item_icon(choisi, Identity.flag_texture(NATIONS[k][1]))
	r.add_child(autre)
	# Club de cœur (facultatif).
	r = _ligne(lignes, "CreationRowHeartClub", "Club de cœur", i); i += 1
	var clubs: Array = app.pack_manager.creation_catalogue().filter(func(c: Dictionary): return c.get("playable", true))
	clubs.sort_custom(func(a: Dictionary, b: Dictionary): return G.club_name(a) < G.club_name(b))
	var noms: Array = ["—"]
	var club_choisi := 0
	for k in clubs.size():
		noms.append(G.club_name(clubs[k]))
		if int(clubs[k].id) == int(e.club): club_choisi = k + 1
	r.add_child(_menu(noms, club_choisi, func(k: int): _changer(app, "club", int(clubs[k - 1].id) if k > 0 else -1), "CreationHeartClub", C.px(420)))

## Écran « Parcours » : passé, ancien poste, diplôme, ton rugby, caractère.
static func _page_parcours(app: Control, rangee: HBoxContainer, e: Dictionary, screen: Vector2i) -> void:
	var lignes := _lignes(rangee)
	var compact := screen.x < 1600
	var i := 0
	# Passé : joueur puis technicien.
	var r := _ligne(lignes, "CreationRowPast", "Passé", i); i += 1
	if not compact: r.add_child(_caps("Joueur", 13, Charte.IVOIRE_3))
	for k in PASSES.size():
		var p: Array = PASSES[k]
		if k == 3 and not compact: r.add_child(_caps("Technicien", 13, Charte.IVOIRE_3))
		var valeur: String = p[0]
		r.add_child(_pilule(_accord(e, p[1], p[2]), str(e.passe) == valeur, p[3], func(): _changer(app, "passe", valeur), "CreationPast_" + valeur, 16))
	# Ancien poste (passé de joueur seulement).
	r = _ligne(lignes, "CreationRowPosition", "Ancien poste", i); i += 1
	var joueur := passe_joueur(str(e.passe))
	for p: Array in POSTES:
		var numero: int = p[0]
		var b := _pilule(p[2] if compact else p[1], joueur and int(e.poste) == numero, Charte.MORAL, func(): _changer(app, "poste", numero), "CreationPosition_%d" % numero, 16)
		b.disabled = not joueur
		if not joueur: b.modulate = Color(1, 1, 1, .35)
		r.add_child(b)
	# Diplôme, ton rugby, caractère.
	r = _ligne(lignes, "CreationRowDiploma", "Diplôme", i); i += 1
	for d: Array in DIPLOMES:
		var valeur: String = d[0]
		r.add_child(_pilule(d[1], str(e.diplome) == valeur, d[2], func(): _changer(app, "diplome", valeur), "CreationDiploma_" + valeur, 16))
	r = _ligne(lignes, "CreationRowRugby", "Ton rugby", i); i += 1
	for d: Array in RUGBY:
		var valeur: String = d[0]
		r.add_child(_pilule(d[1], str(e.rugby) == valeur, d[2], func(): _changer(app, "rugby", valeur), "CreationRugby_" + valeur, 16))
	r = _ligne(lignes, "CreationRowCharacter", "Caractère", i); i += 1
	for d: Array in CARACTERES:
		var valeur: String = d[0]
		r.add_child(_pilule(_accord(e, d[1], d[2]), str(e.caractere) == valeur, d[3], func(): _changer(app, "caractere", valeur), "CreationCharacter_" + valeur, 16))

## Ligne de la fiche (fond rayé) : étiquette en capitales à gauche, contenu à droite.
static func _ligne(parent: Node, id: String, titre: String, index: int) -> HBoxContainer:
	var ligne := PanelContainer.new()
	ligne.name = id
	var s := Visuel._boite(Color(Charte.CREME, .035) if index % 2 == 0 else Color.TRANSPARENT, Color.TRANSPARENT, 0, 0)
	s.content_margin_left = C.px(24); s.content_margin_right = C.px(24)
	ligne.add_theme_stylebox_override("panel", s)
	ligne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(ligne)
	var r := C.h(10)
	ligne.add_child(r)
	var l := _caps(titre, 16)
	l.custom_minimum_size.x = C.px(200)
	l.clip_text = true
	r.add_child(l)
	return r

static func _champ(app: Control, cle: String, id: String) -> LineEdit:
	var e := etat(app)
	var champ := LineEdit.new()
	champ.name = id
	champ.text = str(e[cle])
	champ.max_length = 24
	champ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	champ.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	champ.add_theme_font_override("font", Charte.TEXTE)
	champ.add_theme_font_size_override("font_size", C.font_px(24))
	champ.custom_minimum_size.y = maxi(25, C.px(C.reach(58)))
	champ.accessibility_name = "Prénom" if cle == "prenom" else "Nom"
	_style_champ(champ, true)
	champ.text_changed.connect(func(texte: String):
		etat(app)[cle] = texte
		_style_champ(champ, texte.is_empty() or nom_valide(texte.strip_edges()))
		_rafraichir(app))
	return champ

static func _style_champ(champ: LineEdit, valide: bool) -> void:
	for look in ["normal", "focus"]:
		var s := Visuel._boite(Charte.PANNEAU_3, Charte.OR if look == "focus" and valide else (Charte.PERTE if not valide else Charte.FILET), Charte.RAYON_PETIT, 0)
		s.content_margin_left = C.px(16); s.content_margin_right = C.px(16)
		champ.add_theme_stylebox_override(look, s)
	champ.add_theme_color_override("font_color", Charte.IVOIRE)
	champ.add_theme_color_override("caret_color", Charte.OR)

## Nom en grand et bouton « Choisir mon club » mis à jour à la frappe (sans redessiner la page).
static func _rafraichir(app: Control) -> void:
	var e := etat(app)
	var prenom := app.find_child("CreationIdentityFirst", true, false) as Label
	if prenom != null: prenom.text = str(e.prenom).strip_edges() if not str(e.prenom).strip_edges().is_empty() else "Prénom"
	var nom := app.find_child("CreationIdentityLast", true, false) as Label
	if nom != null: nom.text = str(e.nom).strip_edges().to_upper() if not str(e.nom).strip_edges().is_empty() else "NOM"
	var go := app.find_child("CreationIdentityNext", true, false) as Button
	if go != null: go.disabled = not page_ok(e, page(app))
	for lien: Array in [["CreationStepFace", "visage"], ["CreationStepPath", "parcours"], ["CreationStepClub", "club"]]:
		var etape := app.find_child(lien[0], true, false) as Button
		if etape != null: etape.disabled = not accessible(e, lien[1])

static func _menu(items: Array, choisi: int, action: Callable, id: String, largeur: int) -> OptionButton:
	var o := OptionButton.new()
	o.name = id
	for t in items: o.add_item(str(t))
	o.select(clampi(choisi, 0, items.size() - 1))
	o.add_theme_font_override("font", Charte.TEXTE)
	o.add_theme_font_size_override("font_size", C.font_px(22))
	o.custom_minimum_size = Vector2(largeur, maxi(25, C.px(C.reach(54))))
	o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	o.clip_text = true
	o.fit_to_longest_item = false
	o.item_selected.connect(action)
	return o

## Résultat en grand : médaillon du visage, prénom, NOM, nationalité, âge, passé, ancien poste.
static func _resultat(app: Control, parent: Node, e: Dictionary) -> void:
	var cadre := PanelContainer.new()
	cadre.name = "CreationIdentityCard"
	var s := Visuel._boite(Charte.PANNEAU.lerp(Charte.OR, .08), Color.TRANSPARENT, Charte.RAYON_PANNEAU, 0)
	s.content_margin_left = C.px(28); s.content_margin_right = C.px(28)
	s.content_margin_top = C.px(16); s.content_margin_bottom = C.px(16)
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(s, Charte.RAYON_PANNEAU))
	parent.add_child(cadre)
	var r := C.h(28)
	cadre.add_child(r)
	var d := float(C.px(176))
	var tex := texture(e)
	var medaillon: Control = Visage.disque(tex, d, Charte.OR, maxf(2.0, C.px(5)), "CreationIdentityPortrait")
	medaillon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if tex == null:
		var vide := C.icon("people", 70, Charte.IVOIRE_3)
		medaillon.add_child(vide)
		vide.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	r.add_child(medaillon)
	var col := C.v(2)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(col)
	r.add_child(col)
	_noms_puces(col, e, C.h(10))

## Écran « Visage » : le visage choisi en grand, la fiche (prénom, NOM, pastilles) dessous ;
## la colonne d'à côté garde la place des futurs réglages du visage (une catégorie à la fois), Gabi en bas.
static func _scene_visage(parent: Node, e: Dictionary) -> void:
	var cadre := PanelContainer.new()
	cadre.name = "CreationIdentityCard"
	var s := Visuel._boite(Charte.PANNEAU.lerp(Charte.OR, .08), Color.TRANSPARENT, Charte.RAYON_PANNEAU, 0)
	s.content_margin_left = C.px(24); s.content_margin_right = C.px(24)
	s.content_margin_top = C.px(20); s.content_margin_bottom = C.px(20)
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(s, Charte.RAYON_PANNEAU))
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(cadre)
	var r := C.h(24)
	cadre.add_child(r)
	var scene := C.v(10)
	scene.name = "CreationFaceStage"
	scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene.size_flags_stretch_ratio = 1.5
	r.add_child(scene)
	var cadre_visage := AspectRatioContainer.new()
	cadre_visage.ratio = 1.0
	cadre_visage.stretch_mode = AspectRatioContainer.STRETCH_FIT
	cadre_visage.alignment_horizontal = AspectRatioContainer.ALIGNMENT_BEGIN
	C.fill(cadre_visage, true)
	scene.add_child(cadre_visage)
	var tex := texture(e)
	var portrait := Panel.new()
	portrait.name = "CreationIdentityPortrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	portrait.add_theme_stylebox_override("panel", Visuel._boite(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	cadre_visage.add_child(portrait)
	if tex != null:
		var face := Visage.vue(tex, "Face")
		portrait.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var vide := C.icon("people", 110, Charte.IVOIRE_3)
		portrait.add_child(vide)
		vide.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var anneau := Panel.new()
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bord := Visuel._boite(Color.TRANSPARENT, Charte.OR, Charte.RAYON_CARTE, 0)
	bord.set_border_width_all(maxi(2, C.px(5)))
	anneau.add_theme_stylebox_override("panel", bord)
	portrait.add_child(anneau)
	anneau.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var puces := HFlowContainer.new()
	puces.add_theme_constant_override("h_separation", C.px(10))
	puces.add_theme_constant_override("v_separation", C.px(6))
	_noms_puces(scene, e, puces)
	# Place réservée aux réglages du visage ; Gabi en bas.
	var reglages := C.v(0)
	reglages.name = "CreationFaceTools"
	reglages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reglages.size_flags_stretch_ratio = 1.0
	r.add_child(reglages)
	reglages.add_child(C.fill(Control.new(), true))
	var gabi := C.h(0)
	reglages.add_child(gabi)
	_gabi(gabi)

## Prénom, NOM en grand et pastilles (nationalité, âge, passé, ancien poste) de la fiche.
static func _noms_puces(col: Node, e: Dictionary, puces: Container) -> void:
	var prenom := C.label(str(e.prenom).strip_edges() if not str(e.prenom).strip_edges().is_empty() else "Prénom", 34, Charte.IVOIRE if not str(e.prenom).strip_edges().is_empty() else Charte.IVOIRE_3, true, 700)
	prenom.name = "CreationIdentityFirst"
	prenom.add_theme_font_override("font", Charte.TITRE_GRAS)
	prenom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(prenom)
	var nom := C.label(str(e.nom).strip_edges().to_upper() if not str(e.nom).strip_edges().is_empty() else "NOM", 64, Charte.IVOIRE if not str(e.nom).strip_edges().is_empty() else Charte.IVOIRE_3, true, 800)
	nom.name = "CreationIdentityLast"
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(nom)
	puces.name = "CreationIdentityChips"
	col.add_child(puces)
	for n: Array in NATIONS:
		if n[0] == str(e.nation):
			var p := Visuel._puce(str(n[2]).to_upper(), Charte.IVOIRE_2, "", 16)
			var drapeau := TextureRect.new()
			drapeau.texture = Identity.flag_texture(n[1])
			drapeau.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			drapeau.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			drapeau.custom_minimum_size = Vector2(C.px(28), C.px(20))
			drapeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
			(p.get_child(0) as Container).add_child(drapeau)
			(p.get_child(0) as Container).move_child(drapeau, 0)
			puces.add_child(p)
	var age_p := C.label("%d ans" % age(e), 26, Charte.IVOIRE, true, 800)
	age_p.name = "CreationIdentityAge"
	age_p.add_theme_font_override("font", Charte.TITRE_EXTRA)
	age_p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	puces.add_child(age_p)
	# Passé et ancien poste : seulement une fois l'écran « Parcours » ouvert (restent ensuite, retour compris).
	if not bool(e.get("parcours_vu", false)): return
	for p: Array in PASSES:
		if p[0] == str(e.passe):
			var texte: String = (_accord(e, "Ancien ", "Ancienne ") + _accord(e, p[1], p[2]).to_lower()) if passe_joueur(str(e.passe)) else _accord(e, p[1], p[2])
			puces.add_child(Visuel._puce(texte.to_upper(), p[3], "", 16))
	if passe_joueur(str(e.passe)):
		for p: Array in POSTES:
			if int(p[0]) == int(e.poste): puces.add_child(Visuel._puce(str(p[1]).to_upper(), Charte.MORAL, "", 16))

# ---------------------------------------------------------------- Gabi

static func _gabi(parent: HBoxContainer) -> void:
	var row := C.h(0)
	row.name = "CreationIdentityGabi"
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(row)
	var medal: Control = load("res://ui/immersive08/creation_canvas.gd").Medaillon.new()
	medal.name = "CreationIdentityGabiPortrait"
	medal.custom_minimum_size = Vector2(C.px(72), C.px(72))
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(medal)
	var face := PORTRAIT.new() as TextureRect
	medal.disc.add_child(face)
	face.set_context("territoire")
	var bulle: Control = load("res://ui/creation_lignes.gd").bulle("Enchanté, coach.", "CreationIdentityGabiText", 18)
	bulle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var mot := bulle.find_child("CreationIdentityGabiText", true, false) as Label
	if mot != null: mot.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(bulle)
