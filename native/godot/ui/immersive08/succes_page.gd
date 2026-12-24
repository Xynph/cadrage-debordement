extends Control
## Club › Histoire › « Succès » (choix de Léo, variante C du 19/12/2026) : tuiles chiffres, sous-onglets Tous / Débloqués / À venir,
## bandeau des six derniers succès obtenus (ou « À commencer » sans succès), puis tableau par groupes. Affichage seul :
## les données viennent de la commande de lecture `succes_carriere` (native/engine/succes-carriere.cjs → model.succes), demandée à
## l'ouverture de l'onglet et gardée pour l'instant courant. Un clic sur un succès ouvre l'écran de son groupe.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const FicheClub = preload("res://ui/immersive08/club_sheet_canvas.gd")

const LARGEUR := 2248.0
const HAUTEUR := 1112.0
const ORDRE := ["parcours", "jeunes", "matchs", "club", "recrutement"]
## [titre, pictogramme, couleur de la charte]
const GROUPES := {
	"parcours": ["Parcours", "trophy", Charte.ATTRIBUT_65],
	"jeunes": ["Jeunes", "school", Charte.REPOS],
	"matchs": ["Matchs", "ball", Charte.MORAL],
	"club": ["Club", "shield", Charte.CONFIANCE],
	"recrutement": ["Recrutement", "people", Charte.ATTRIBUT_55],
}
const ICONES := {
	"premier_titre": "trophy", "trois_titres": "trophy", "titres_consecutifs": "renew", "coupe_europe": "globe", "finale_europe": "star",
	"double": "shield", "montee": "rating", "podium": "flag",
	"premier_forme": "school", "cinq_formes": "school", "dix_formes": "school", "premiere_convocation": "mail", "premiere_titularisation": "person",
	"trois_jeunes_titulaires": "people", "premier_essai_jeune": "ball", "jeune_trente_matchs": "calendar", "jeunes_dix_essais": "ball",
	"premiere_victoire": "check", "dix_victoires": "check", "cinquante_victoires": "check", "saison_sans_defaite": "shield", "grande_saison": "target",
	"large_victoire": "bolt", "festival": "bolt", "mille_points": "star", "cent_essais": "ball",
	"fidele_cinquante": "person", "fidele_quatre_saisons": "calendar", "capitaine_stable": "flag", "objectifs_tenus": "target", "objectifs_trois": "target",
	"stade_garni": "people", "realisateur": "star",
	"premiere_recrue": "search", "cinq_recrues": "people", "signature_libre": "mail", "premiere_vente": "money", "gros_transfert": "money",
	"belle_vente": "money", "plus_value": "rating", "vente_formation": "school",
}
## Écran ouvert par un clic sur un succès, selon son groupe (navigation existante du shell).
const CIBLES := {"parcours": "Rivalités", "jeunes": "Formation", "matchs": "Effectif", "club": "Club", "recrutement": "Recrutement"}
const COL := {"statut": [28.0, 190.0], "nom": [210.0, 590.0], "groupe": [820.0, 250.0], "condition": [1090.0, 540.0], "progression": [1660.0, 300.0], "saison": [1990.0, 200.0]}
const TRIS := ["statut", "nom", "groupe", "condition", "progression", "saison"]
const ENTETES := {"statut": "STATUT", "nom": "SUCCÈS", "groupe": "GROUPE", "condition": "CONDITION", "progression": "PROGRESSION", "saison": "SAISON"}
const META := "succes_donnees"
const DEMANDE := "succes_demande"

var app: Control
var d: Dictionary
var etat: Dictionary
var visibles: Array = []
var h_ligne := 40.0

# ---------------------------------------------------------------------------------------------------------------
## Pose la page dans la zone des pages de l'Histoire du club (0, 214).
static func construire(owner_app: Control, canvas: Control) -> void:
	if not owner_app.management_ui.get("succes") is Dictionary:
		owner_app.management_ui.succes = {"onglet": "tous", "groupe": "", "tri": "", "sens": 1}
	var page: Control = new()
	page.app = owner_app
	page.etat = owner_app.management_ui.succes
	page.d = lue(owner_app)
	page.name = "SuccesPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 214, LARGEUR, HAUTEUR))
	page._construire()

## Instant des données : la lecture est refaite quand la date ou l'historique change.
static func instant(owner_app: Control) -> String:
	return FicheClub.stamp(owner_app)

## Données gardées pour l'instant courant, sinon {} (la page les redemande).
static func lue(owner_app: Control) -> Dictionary:
	var fraiche: Variant = owner_app.model.get("succes")
	if fraiche is Dictionary: poser_donnees(owner_app, fraiche)
	var garde: Dictionary = owner_app.get_meta(META, {})
	return garde.get("donnees", {}) if garde.get("instant", "") == instant(owner_app) else {}

## Garde des données pour l'instant courant (lecture du moteur, ou exemple d'un essai).
static func poser_donnees(owner_app: Control, donnees: Dictionary) -> void:
	owner_app.set_meta(META, {"instant": instant(owner_app), "donnees": donnees})

static func _demander(owner_app: Control) -> void:
	var cle := instant(owner_app)
	if owner_app.get_meta(DEMANDE, "") == cle or owner_app.waiting: return
	owner_app.set_meta(DEMANDE, cle)
	# Jamais pendant la construction de la page : la réponse la reconstruit.
	owner_app.call_deferred("_command", "succes_carriere", {})

static func cible_de(groupe: String) -> String: return str(CIBLES.get(groupe, ""))

## Un clic ouvre l'écran du groupe ; Parcours : Compétitions › Rivalités, onglet Palmarès (rivalry_canvas.TABS[2]).
static func ouvrir(owner_app: Control, groupe: String) -> bool:
	var cible := cible_de(groupe)
	if cible.is_empty(): return false
	if groupe == "parcours":
		if not owner_app.management_ui.get("rivalry") is Dictionary: owner_app.management_ui.rivalry = {}
		owner_app.management_ui.rivalry.tab = 2
	owner_app._navigate(cible)
	return true

# ---------------------------------------------------------------------------------------------------------------
static func saison_txt(n: Variant) -> String:
	if n == null: return "—"
	return SeasonLabel.label(n)

static func couleur(groupe: String) -> Color: return GROUPES[groupe][2]

static func progression(x: Dictionary) -> float:
	if x.obtenu: return 100.0
	var re := RegEx.new()
	re.compile("^([0-9\\s\u202f]+) / ([0-9\\s\u202f]+)")
	var m := re.search(str(x.fait))
	if m == null: return 0.0
	var a := float(m.get_string(1).replace("\u202f", "").replace(" ", ""))
	var b := float(m.get_string(2).replace("\u202f", "").replace(" ", ""))
	return clampf(a / maxf(b, 1.0) * 100.0, 0.0, 100.0)

static func statut(x: Dictionary) -> String:
	if x.obtenu: return "OBTENU"
	return "EN COURS" if progression(x) > 0.0 else "À FAIRE"

func txt(parent: Control, zone: Rect2, valeur: String, taille: float, couleur_: Color, poids: int = 700, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, police: Font = null) -> Label:
	var l := Label.new()
	l.text = valeur
	l.add_theme_font_override("font", police if police != null else C.font(poids))
	l.add_theme_font_size_override("font_size", C.font_px(taille))
	l.add_theme_color_override("font_color", couleur_)
	l.add_theme_constant_override("line_spacing", 0)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("immersive_style_applied", true)
	parent.add_child(l)
	D.place(l, zone)
	return l

func ico(parent: Control, zone: Rect2, id: String, couleur_: Color) -> TextureRect:
	var t := C.icon(id, int(zone.size.x), couleur_)
	t.custom_minimum_size = Vector2.ZERO
	parent.add_child(t)
	D.place(t, zone)
	return t

func larg(valeur: String, taille: float, poids: int = 700) -> float:
	return C.font(poids).get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

func rafraichir() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_construire()

# ---------------------------------------------------------------------------------------------------------------
func _construire() -> void:
	h_ligne = C.reach(40.0)
	if d.is_empty():
		_attente()
		return
	_tuiles()
	_onglets()
	_recents()
	_table(_haut_table())

## Pas encore de données : cadre des tuiles à tirets ; « Réessayer » si le moteur n'a pas pu répondre.
func _attente() -> void:
	var rate: bool = app.get_meta(DEMANDE, "") == instant(app) and not app.waiting
	var panneau := D.rect(self, Rect2(0, 0, LARGEUR, 88), Charte.PANNEAU, Charte.RAYON_CARTE)
	panneau.name = "SuccesAttente"
	txt(panneau, Rect2(24, 20, 300, 48), "—", 48, Charte.IVOIRE_3, 800)
	if rate:
		var b := Button.new()
		b.name = "SuccesReessayer"
		b.text = "Réessayer"
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TITRE_GRAS)
		b.add_theme_font_size_override("font_size", C.font_px(22))
		D.tab_state(b, Vector2(200, 52), true, "")
		b.pressed.connect(func():
			app.remove_meta(DEMANDE)
			app._render(false))
		add_child(b)
		D.place(b, Rect2(LARGEUR - 240, 18, 200, 52))
	else:
		_demander(app)

func _compte(onglet: String) -> int:
	var n := 0
	for x: Dictionary in d.liste:
		if onglet == "tous" or (onglet == "obtenus") == bool(x.obtenu): n += 1
	return n

func _filtrer() -> void:
	visibles = []
	for x: Dictionary in d.liste:
		if etat.onglet == "obtenus" and not x.obtenu: continue
		if etat.onglet == "avenir" and x.obtenu: continue
		if not str(etat.groupe).is_empty() and x.groupe != etat.groupe: continue
		visibles.append(x)
	var tri := str(etat.tri)
	if tri.is_empty(): return
	var sens := int(etat.sens)
	visibles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va: Variant = _valeur(a, tri)
		var vb: Variant = _valeur(b, tri)
		if va == vb: return ORDRE.find(a.groupe) < ORDRE.find(b.groupe)
		return (va < vb) if sens > 0 else (va > vb))

func _valeur(x: Dictionary, tri: String) -> Variant:
	match tri:
		"statut": return 0 if x.obtenu else (1 if progression(x) > 0.0 else 2)
		"groupe": return ORDRE.find(x.groupe)
		"nom": return str(x.titre).to_lower()
		"condition", "progression": return -progression(x)
		_: return int(x.saison) if x.saison != null else 99999
	return 0

# ---------------------------------------------------------------------------------------------------------------
## Tuiles chiffres de l'Effectif (squad_entete._tuile), cliquables.
func _tuiles() -> void:
	var obtenus: Array = d.liste.filter(func(x): return x.obtenu)
	var dernier: Dictionary = {}
	for x: Dictionary in obtenus:
		if dernier.is_empty() or int(x.saison) >= int(dernier.saison): dernier = x
	var meilleur: Dictionary = {}
	for g: Dictionary in d.groupes:
		if meilleur.is_empty() or float(g.obtenus) / float(g.total) > float(meilleur.obtenus) / float(meilleur.total): meilleur = g
	var defs: Array = [
		{"id": "Obtenus", "cap": "OBTENUS", "val": str(int(d.obtenus)), "suf": "/ %d" % int(d.total), "l": 250.0, "taille": 48, "act": "obtenus"},
		{"id": "AVenir", "cap": "À VENIR", "val": str(int(d.total) - int(d.obtenus)), "suf": "", "l": 190.0, "taille": 48, "act": "avenir"},
	]
	if int(d.obtenus) > 0:
		defs.append({"id": "Groupe", "cap": "GROUPE LE PLUS AVANCÉ", "val": str(GROUPES[meilleur.id][0]), "suf": "%d / %d" % [int(meilleur.obtenus), int(meilleur.total)], "l": 470.0, "taille": 36, "act": "groupe:" + str(meilleur.id), "couleur": couleur(str(meilleur.id))})
		defs.append({"id": "Dernier", "cap": "DERNIER OBTENU · " + saison_txt(dernier.saison), "val": str(dernier.titre), "suf": "", "l": 560.0, "taille": 30, "act": "obtenus"})
	else:
		defs.append({"id": "Groupe", "cap": "GROUPES", "val": "5", "suf": "à commencer", "l": 330.0, "taille": 48, "act": "tous"})
		defs.append({"id": "Dernier", "cap": "DERNIER OBTENU", "val": "—", "suf": "", "l": 330.0, "taille": 48, "act": "tous"})
	var x := LARGEUR
	for i in range(defs.size() - 1, -1, -1):
		var t: Dictionary = defs[i]
		x -= float(t.l)
		_tuile(Rect2(x, 0, float(t.l), 88), t)
		x -= 14.0

func _plat(fond: Color, bord: Color, epaisseur: int) -> StyleBoxFlat:
	var s := C.box(fond, bord, Charte.RAYON_CARTE, 0)
	s.set_border_width_all(epaisseur)
	return s

func _tuile(zone: Rect2, t: Dictionary) -> void:
	var b := Button.new()
	b.name = "SuccesTuile" + str(t.id)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = "%s %s %s" % [t.cap, t.val, t.suf]
	b.add_theme_stylebox_override("normal", _plat(Charte.PANNEAU, Color.TRANSPARENT, 0))
	b.add_theme_stylebox_override("hover", _plat(Charte.PANNEAU_2, Color.TRANSPARENT, 0))
	b.add_theme_stylebox_override("pressed", _plat(Charte.PANNEAU_3, Color.TRANSPARENT, 0))
	b.add_theme_stylebox_override("focus", _plat(Color.TRANSPARENT, Charte.IVOIRE, 2))
	add_child(b)
	D.place(b, zone)
	txt(b, Rect2(16, 4 if C.dense() else 8, zone.size.x - 28, 26), str(t.cap), 17, C.MUTED, 700)
	var taille: int = int(t.taille)
	var col: Color = t.get("couleur", Charte.IVOIRE)
	var l := larg(str(t.val), taille, 800)
	txt(b, Rect2(16, 34, minf(l + 8, zone.size.x - 30), 48), str(t.val), taille, col, 800).name = "SuccesTuileValeur"
	if not str(t.suf).is_empty():
		txt(b, Rect2(16 + l + 14, 44, zone.size.x - l - 44, 34), str(t.suf), 20, Charte.IVOIRE_2, 600)
	var act: String = t.act
	b.pressed.connect(func():
		if act.begins_with("groupe:"):
			etat.groupe = act.substr(7)
			etat.onglet = "tous"
		elif act == "obtenus" or act == "avenir":
			etat.onglet = act
			etat.groupe = ""
		else:
			etat.onglet = "tous"
			etat.groupe = ""
		rafraichir())

func _onglets() -> void:
	var x := 0.0
	var liste := [["tous", "Tous"], ["obtenus", "Débloqués"], ["avenir", "À venir"]]
	for t: Array in liste:
		var libelle := "%s %d" % [t[1], _compte(t[0])]
		var choisi: bool = etat.onglet == t[0]
		var largeur := Kit.largeur(libelle, 19) + 44
		var b := Button.new()
		b.name = "SuccesOnglet_" + t[0]
		b.text = libelle
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TITRE_GRAS if choisi else Charte.TITRE)
		b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(21)))
		var h := C.reach(44.0)
		D.tab_state(b, Vector2(largeur, h), choisi, "")
		var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 18)
		focus.set_border_width_all(2)
		focus.set_expand_margin_all(2)
		b.add_theme_stylebox_override("focus", focus)
		b.toggle_mode = true
		b.button_pressed = choisi
		var cible: String = t[0]
		b.pressed.connect(func():
			etat.onglet = cible
			rafraichir())
		add_child(b)
		D.place(b, Rect2(x, 44 - h / 2.0, largeur, h))
		x += largeur + 8

# ---------------------------------------------------------------------------------------------------------------
func _statut(parent: Control, zone: Rect2, x: Dictionary) -> void:
	var s := statut(x)
	var col: Color = Charte.VERT_CLAIR if x.obtenu else (Charte.IVOIRE if s == "EN COURS" else Charte.IVOIRE_2)
	var forme := "check" if x.obtenu else ("hourglass" if s == "EN COURS" else "lock")
	ico(parent, Rect2(zone.position.x, zone.position.y + (zone.size.y - 22) / 2.0, 22, 22), forme, col)
	txt(parent, Rect2(zone.position.x + 32, zone.position.y, zone.size.x - 32, zone.size.y), s, 19, col, 800, HORIZONTAL_ALIGNMENT_LEFT, Charte.TITRE_GRAS)

## Barre de progression : seulement pour un succès pas encore obtenu.
func _gauge(parent: Control, zone: Rect2, x: Dictionary) -> void:
	if x.obtenu: return
	var g := C.gauge(progression(x), couleur(str(x.groupe)), 8)
	g.custom_minimum_size = Vector2.ZERO
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	D.place(g, zone)

func _brancher(bouton: Button, groupe: String) -> void:
	var cible := cible_de(groupe)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not cible.is_empty() else Control.CURSOR_ARROW
	if cible.is_empty(): return
	bouton.pressed.connect(func(): ouvrir(app, groupe))

func _icone_succes(parent: Control, x: float, y: float, cote: float, item: Dictionary) -> void:
	var col := couleur(str(item.groupe))
	var fond := D.rect(parent, Rect2(x, y, cote, cote), Color(col, .16), Charte.RAYON_PETIT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico(fond, Rect2(cote * .16, cote * .16, cote * .68, cote * .68), ICONES.get(item.id, "star"), col)

func _ligne(x: Dictionary, index: int, parent: Control, haut: float) -> void:
	var row := Button.new()
	row.name = "SuccesLigne_" + str(x.id)
	row.focus_mode = Control.FOCUS_ALL
	row.accessibility_name = "%s, %s" % [x.titre, x.fait]
	parent.add_child(row)
	D.place(row, Rect2(0, haut, LARGEUR, h_ligne))
	SurvolLigne.appliquer(row, false, Color.TRANSPARENT, app.accent)
	if index % 2 == 1:
		var bande := D.rect(row, Rect2(0, 0, LARGEUR, h_ligne), Color(Charte.CREME, 0.045))
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.line(row, Vector2(0, h_ligne - 1), Vector2(LARGEUR, h_ligne - 1), Color(Charte.FILET, .5))
	var cote := h_ligne - 10.0
	_statut(row, Rect2(COL.statut[0], 0, COL.statut[1], h_ligne), x)
	_icone_succes(row, COL.nom[0], 5, cote, x)
	txt(row, Rect2(COL.nom[0] + cote + 16, 0, COL.nom[1] - cote - 16, h_ligne), str(x.titre), 21, Charte.IVOIRE, 700)
	var g := str(x.groupe)
	txt(row, Rect2(COL.groupe[0], 0, COL.groupe[1], h_ligne), str(GROUPES[g][0]), 20, couleur(g), 700)
	txt(row, Rect2(COL.condition[0], 0, COL.condition[1], h_ligne), str(x.fait), 20, Charte.IVOIRE, 500)
	_gauge(row, Rect2(COL.progression[0], (h_ligne - 9) / 2.0, COL.progression[1], 9), x)
	txt(row, Rect2(COL.saison[0], 0, COL.saison[1], h_ligne), saison_txt(x.saison), 20, Charte.VERT_CLAIR if x.obtenu else Charte.IVOIRE_3, 600)
	_brancher(row, g)

func _entete_tableau(panneau: Control, h_entete: float) -> void:
	var entete := D.rect(panneau, Rect2(0, 0, LARGEUR, h_entete), Charte.BANDEAU_ENTETE, 0)
	entete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: String in TRIS:
		var col: Array = COL[k]
		var b := Button.new()
		b.name = "SuccesTri_" + k
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var fleche := (" ▲" if int(etat.sens) > 0 else " ▼") if str(etat.tri) == k else ""
		b.text = str(ENTETES[k]) + fleche
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", Charte.TITRE_GRAS)
		b.add_theme_font_size_override("font_size", C.font_px(19))
		for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, Charte.IVOIRE if str(etat.tri) == k else Charte.IVOIRE_3)
		var foc := C.box(Color.TRANSPARENT, Charte.DORE, 6, 0)
		foc.set_border_width_all(2)
		b.add_theme_stylebox_override("focus", foc)
		b.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0))
		b.pressed.connect(func():
			if str(etat.tri) == k: etat.sens = -int(etat.sens)
			else:
				etat.tri = k
				etat.sens = 1
			rafraichir())
		panneau.add_child(b)
		D.place(b, Rect2(col[0] - (6.0 if k == "statut" else 0.0), 0, col[1] + 6.0, h_entete))

func _defile(panneau: Control, haut: float, bas: float) -> Control:
	var defile := ScrollContainer.new()
	defile.name = "SuccesDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(defile)
	D.place(defile, Rect2(0, haut, LARGEUR, bas - haut))
	var contenu := Control.new()
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(contenu)
	return contenu

# ---------------------------------------------------------------------------------------------------------------
func _carte(zone: Rect2, x: Dictionary, recent: bool) -> void:
	var b := Button.new()
	b.name = "SuccesCarte_" + str(x.id)
	b.focus_mode = Control.FOCUS_ALL
	b.accessibility_name = str(x.titre)
	b.add_theme_stylebox_override("normal", _plat(Charte.PANNEAU, Color.TRANSPARENT, 0))
	b.add_theme_stylebox_override("hover", _plat(Charte.PANNEAU_2, Color.TRANSPARENT, 0))
	b.add_theme_stylebox_override("pressed", _plat(Charte.PANNEAU_3, Color.TRANSPARENT, 0))
	b.add_theme_stylebox_override("focus", _plat(Color.TRANSPARENT, Charte.IVOIRE, 2))
	add_child(b)
	D.place(b, zone)
	_icone_succes(b, 16, 16, 64, x)
	# Titre sur une ou deux lignes dans une boîte de hauteur fixe : le retour à la ligne est celui du Label
	# (mesure réelle), jamais une largeur estimée ; centré, il ne décale ni le texte ni la jauge.
	var dispo := zone.size.x - 108.0
	var titre := txt(b, Rect2(96, 8, dispo, 52), str(x.titre), 21, Charte.IVOIRE, 700)
	titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Sans retour à la ligne le Label s'était élargi à son texte (taille minimale) ; la boîte est rendue en fin d'image.
	titre.set_deferred("size", Vector2(dispo, 52) * C.density)
	var bas := 66.0
	_brancher(b, str(x.groupe))
	if recent:
		ico(b, Rect2(96, bas + 6, 22, 22), "check", Charte.VERT_CLAIR)
		txt(b, Rect2(126, bas, zone.size.x - 140, 34), "Saison " + saison_txt(x.saison), 20, Charte.VERT_CLAIR, 700)
	else:
		# Texte et jauge à la même hauteur sur toutes les cartes, titre sur une ou deux lignes.
		txt(b, Rect2(96, 66, dispo, 30), str(x.fait), 19, Charte.IVOIRE_2, 500)
		_gauge(b, Rect2(96, 99, zone.size.x - 120, 9), x)

func _haut_table() -> float: return 266.0

func _recents() -> void:
	var obtenus: Array = d.liste.filter(func(x): return x.obtenu)
	obtenus.sort_custom(func(a, b): return int(a.saison) > int(b.saison))
	# Six cartes jusqu'à 1080p ; quatre en 720p, où les titres longs ne tiendraient pas.
	var n := 6 if C.density >= 0.75 else 4
	var cartes: Array = obtenus.slice(0, n)
	var legende := "DERNIERS SUCCÈS"
	if cartes.is_empty():
		legende = "À COMMENCER"
		for g: String in ORDRE:
			for x: Dictionary in d.liste:
				if x.groupe == g and not x.obtenu:
					cartes.append(x)
					break
		cartes = cartes.slice(0, n)
	var l := (LARGEUR - 14.0 * (n - 1)) / n
	var cap := txt(self, Rect2(0, 108, 600, 24), legende, 17, C.MUTED, 700)
	cap.name = "SuccesRecentsTitre"
	for i in cartes.size():
		_carte(Rect2(i * (l + 14.0), 138, l, 114), cartes[i], not obtenus.is_empty())

func _table(haut: float) -> void:
	_filtrer()
	var bas := HAUTEUR
	var panneau := D.rect(self, Rect2(0, haut, LARGEUR, bas - haut), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "SuccesTableau"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	var h_entete := C.reach(36.0)
	_entete_tableau(panneau, h_entete)
	var contenu := _defile(panneau, h_entete, bas - haut)
	var h_groupe := C.reach(34.0)
	var y := 0.0
	var index := 0
	for g: String in ORDRE:
		var du_groupe: Array = visibles.filter(func(x): return x.groupe == g)
		if du_groupe.is_empty(): continue
		var gr: Dictionary = {}
		for q: Dictionary in d.groupes:
			if q.id == g: gr = q
		var bande := D.rect(contenu, Rect2(0, y, LARGEUR, h_groupe), Color(couleur(g), .12))
		bande.name = "SuccesGroupe_" + g
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico(bande, Rect2(28, (h_groupe - 22) / 2.0, 22, 22), str(GROUPES[g][1]), couleur(g))
		txt(bande, Rect2(64, 0, 400, h_groupe), str(GROUPES[g][0]).to_upper(), 20, couleur(g), 800, HORIZONTAL_ALIGNMENT_LEFT, Charte.TITRE_GRAS)
		txt(bande, Rect2(COL.condition[0], 0, 300, h_groupe), "%d / %d" % [int(gr.obtenus), int(gr.total)], 20, couleur(g), 800, HORIZONTAL_ALIGNMENT_LEFT, Charte.TITRE_GRAS)
		var gg := C.gauge(100.0 * float(gr.obtenus) / float(gr.total), couleur(g), 8)
		gg.custom_minimum_size = Vector2.ZERO
		gg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bande.add_child(gg)
		D.place(gg, Rect2(COL.progression[0], (h_groupe - 9) / 2.0, COL.progression[1], 9))
		y += h_groupe
		for x: Dictionary in du_groupe:
			_ligne(x, index, contenu, y)
			index += 1
			y += h_ligne
	contenu.custom_minimum_size = Vector2(LARGEUR * C.density, y * C.density)
