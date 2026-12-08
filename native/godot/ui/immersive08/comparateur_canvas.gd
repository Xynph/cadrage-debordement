extends RefCounted
## Écran pleine page « Comparateur » (décision de Léo du 19/11/2026 : jamais de petite fenêtre), mise en page « A »
## choisie par Léo le 07/12/2026 (captures/nuit-20261207/comparaison/A.png) : en tête, une carte par joueur (visage,
## nom, poste, âge, statut) et, au milieu, « Au même poste » (quatre visages : un clic remplace le second joueur) ;
## dessous, la toile à 8 axes (comparateur_radar.gd) entre les deux colonnes « Sur le terrain » / « Pour le club »
## (comparateur_colonnes.gd), chacune avec ses deux actions vers les vrais écrans.
## Le sélecteur « Changer » de chaque carte garde la liste complète (mon effectif puis le marché) pour un autre poste.
## Échap, « ← Retour » et Précédent ramènent à l'écran d'origine (étape d'historique de la route « Comparateur »).
## Lecture seule : la mémoire des joueurs est `management_ui.compare` (2 maximum), partagée avec l'Effectif.
## Exemple : `Comparateur.ouvrir(app, "world:champ:…")`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Identity = preload("res://ui/player_identity.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const PersonName = preload("res://ui/person_name.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Base = preload("res://ui/immersive08/recruitment_comparison.gd")
const Radar = preload("res://ui/immersive08/comparateur_radar.gd")
const Colonnes = preload("res://ui/immersive08/comparateur_colonnes.gd")
const ROUTE := "Comparateur"
const MAX := 2
const LARGEUR := 2248.0
const HAUTEUR := 1244.0
## Bandeau des têtes : y, hauteur ; cartes de côté et carte « Au même poste » au milieu.
const Y_TETE := 118.0
const H_TETE := 140.0
const L_CARTE := 870.0
const L_MILIEU := 468.0
## Colonnes et toile.
const Y_COLONNES := 282.0
const H_COLONNES := 956.0
const RAYON := 280.0

## Ouvre le comparateur ; `ajouter` rejoint la mémoire (le plus ancien cède la place s'il y en a déjà deux).
static func ouvrir(app: Control, ajouter: String = "") -> void:
	var memoire: Array = app.management_ui.compare
	if not ajouter.is_empty() and not ajouter in memoire:
		if memoire.size() >= MAX: memoire.remove_at(0)
		memoire.append(ajouter)
	if app.route != ROUTE: app.management_ui.comparateur_origine = app.route
	# Cadre de focus à l'ouverture seulement si l'on vient au clavier (focus déjà visible) ; à la souris, le focus est posé
	# sans cadre et la première touche de navigation le montre.
	var avant := app.get_viewport().gui_get_focus_owner()
	var au_clavier := avant != null and avant.has_focus(true)
	app._navigate(ROUTE)
	var premier := app.root_content.find_child("ComparateurNom0", true, false) as Control
	if premier != null: premier.grab_focus.call_deferred(not au_clavier)

## Retour à l'écran d'où l'on vient (même mécanisme que Précédent).
static func retour(app: Control) -> void:
	var navigation: Node = app.get("navigation_controller")
	if is_instance_valid(navigation) and navigation._destination(-1) >= 0:
		navigation._travel(-1)
		return
	app._navigate(str(app.management_ui.get("comparateur_origine", "Effectif")))

static func _origine(app: Control) -> String:
	return {"Effectif": "← Retour à l’effectif", "Recrutement": "← Retour au recrutement", "Formation": "← Retour à la formation"}.get(str(app.management_ui.get("comparateur_origine", "Effectif")), "← Retour")

static func caption(app: Control) -> String:
	return "Comparateur · %d joueur%s" % [app.management_ui.compare.size(), "s" if app.management_ui.compare.size() > 1 else ""]

static func build(app: Control, canvas: Control) -> void:
	var page := Control.new()
	page.name = "ImmersiveComparateur"
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, LARGEUR, HAUTEUR))
	_construire(app, page)

static func _construire(app: Control, page: Control) -> void:
	var reserve: Array = Base.pool(app.model)
	var propres: Array = app.model.get("squad", []).map(func(p: Dictionary): return str(p.get("id", "")))
	var memoire: Array = app.management_ui.compare
	# Joueur d'un autre club ajouté depuis le marché entre clubs (08/12/2026) : pris dans le marché entre clubs (mêmes données
	# que son dossier, fiche du club vendeur demandée pour ses qualités), seulement s'il est dans la mémoire du comparateur.
	for id: Variant in memoire:
		if reserve.any(func(p: Dictionary): return str(p.get("id", "")) == str(id)): continue
		var autre: Dictionary = load("res://ui/prospect_profile.gd").projected_person(app, "interclub", str(id))
		if autre.is_empty(): continue
		autre["id"] = str(id)
		autre["__interclub"] = true
		load("res://ui/prospect_profile.gd").demander_qualites(app, autre)
		reserve.append(autre)
	var ids: Array = memoire.filter(func(id): return reserve.any(func(p: Dictionary): return str(p.get("id", "")) == str(id))).slice(0, MAX)
	memoire.assign(ids)
	var retour_lien := Kit.lien(page, Rect2(0, 4, 0, 38), _origine(app), func(): retour(app), "ComparateurRetour", 20)
	retour_lien.accessibility_name = _origine(app) + " · Échap"
	C.style_bouton_lien(retour_lien, 20)
	Kit.touche(page, retour_lien.size.x / C.density + 10, 32, "Échap")
	var titre := Kit.titre_page(page, 0, 98, "Comparateur", 56, 900)
	titre.name = "ComparateurTitre"
	Pieces.info(page, Pieces.largeur_titre("COMPARATEUR", 56) + 24.0, 64.0, "▲ : meilleure lettre\nClic sur un axe : ses qualités\nClic sur un visage : il remplace le second joueur", "ComparateurAide")
	var joueurs: Array[Dictionary] = []
	for i in MAX:
		var trouve: Dictionary = {}
		var id := str(ids[i]) if i < ids.size() else ""
		for p: Dictionary in reserve:
			if str(p.get("id", "")) == id: trouve = Base.prepared(app, p, id in propres)
		joueurs.append(trouve)
	var xs_tete := [0.0, LARGEUR - L_CARTE]
	for i in MAX: _tete(app, page, i, xs_tete[i], joueurs[i], reserve, propres)
	_meme_poste(app, page, joueurs, reserve, propres)
	Colonnes.construire(app, page, joueurs, [0.0, LARGEUR - Colonnes.LARGEUR], Y_COLONNES, H_COLONNES)
	# Toile au centre (idée FM27 n° 9, radar choisi par Léo le 23/11/2026 ; place de la maquette A du 07/12/2026).
	Radar.construire(app, page, joueurs, Vector2(LARGEUR / 2.0, Y_COLONNES + H_COLONNES / 2.0 - 10.0), RAYON, 200.0)

## Carte d'un joueur (ou emplacement vide « Choisir un joueur → ») ; sélecteur « Changer » dans le coin intérieur.
static func _tete(app: Control, page: Control, i: int, x: float, joueur: Dictionary, reserve: Array, propres: Array) -> void:
	var droite := i == 1
	var couleur: Color = Radar.COULEURS[i]
	var carte := Panel.new()
	carte.name = "ComparateurTete" + str(i)
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.NOIR_PANNEAU, Charte.RAYON_PANNEAU))
	page.add_child(carte)
	D.place(carte, Rect2(x, Y_TETE, L_CARTE, H_TETE))
	var choix := _selecteur(app, i, joueur, reserve, propres)
	var l_choix := 190.0
	var vide := joueur.is_empty()
	if vide:
		var emplacement := Button.new()
		emplacement.name = "ComparateurVide" + str(i)
		emplacement.text = "Choisir un joueur →"
		emplacement.alignment = HORIZONTAL_ALIGNMENT_CENTER
		emplacement.add_theme_font_override("font", C.BODY)
		emplacement.add_theme_font_size_override("font_size", maxi(12, C.px(24)))
		for nom: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			emplacement.add_theme_color_override(nom, Charte.IVOIRE_2)
		for etat: String in ["normal", "hover", "pressed", "focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Charte.PANNEAU if etat == "normal" else Charte.PANNEAU_2
			style.border_color = Charte.IVOIRE if etat == "focus" else Color(couleur, .5)
			style.set_border_width_all(1 if etat != "focus" else 2)
			style.set_corner_radius_all(C.px(Charte.RAYON_PANNEAU))
			emplacement.add_theme_stylebox_override(etat, style)
		emplacement.pressed.connect(func(): choix.show_popup())
		page.add_child(emplacement)
		D.place(emplacement, Rect2(x, Y_TETE, L_CARTE, H_TETE))
		page.add_child(choix)
		D.place(choix, C.reach_rect(Rect2(x + (12.0 if droite else L_CARTE - l_choix - 12.0), Y_TETE + 12, l_choix, 40)))
		return
	page.add_child(choix)
	D.place(choix, C.reach_rect(Rect2(x + (16.0 if droite else L_CARTE - l_choix - 16.0), Y_TETE + 14, l_choix, 40)))
	D.rect(page, Rect2(x, Y_TETE + H_TETE - 5, L_CARTE, 5), couleur, 3).name = "RadarLisere" + str(i)
	var id := str(joueur.get("id", ""))
	var mien := id in propres
	var cote := 116.0
	var vignette := G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(cote), joueur)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(vignette)
	D.place(vignette, Rect2(L_CARTE - 14 - cote if droite else 14.0, 10, cote, cote))
	# Nom : marque de la toile (● / ■) puis le nom court ; clic = fiche, survol = carte joueur.
	var bord := 14.0 + cote + 22.0
	# Marge de droite du nom : le (i) posé après lui doit tenir avant « Changer ».
	var l_nom := L_CARTE - bord - l_choix - 96.0
	var marque := D.text(carte, L_CARTE - bord if droite else bord, 52, Radar.MARQUES[i], 26, couleur, 800, 30, HORIZONTAL_ALIGNMENT_RIGHT if droite else HORIZONTAL_ALIGNMENT_LEFT)
	marque.name = "ComparateurMarque" + str(i)
	var nom := Button.new()
	nom.name = "ComparateurNom" + str(i)
	nom.text = Kit.casse(str(joueur.get("name", "")), true).to_upper()
	nom.flat = true
	nom.clip_text = true
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nom.alignment = HORIZONTAL_ALIGNMENT_RIGHT if droite else HORIZONTAL_ALIGNMENT_LEFT
	nom.focus_mode = Control.FOCUS_ALL
	nom.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	nom.accessibility_name = str(joueur.get("name", "")) + " · fiche joueur"
	nom.tooltip_text = str(joueur.get("name", ""))
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.add_theme_font_size_override("font_size", maxi(14, C.px(40)))
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		nom.add_theme_color_override(etat, couleur.lightened(.15) if etat == "font_hover_color" else couleur)
	var plat := C.box(Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0)
	focus.set_border_width_all(2)
	for etat: String in ["normal", "hover", "pressed"]: nom.add_theme_stylebox_override(etat, plat)
	nom.add_theme_stylebox_override("focus", focus)
	var source := "squad" if mien else "adverse" if joueur.get("__interclub", false) else "market"
	nom.pressed.connect(func(): _ouvrir_fiche(app, id, source))
	carte.add_child(nom)
	D.place(nom, Rect2(L_CARTE - bord - 44.0 - l_nom if droite else bord + 34.0, 12, l_nom, 60))
	CarteSurvol.lier_info(app, nom, id, source, Callable(), false)
	# Pastilles : drapeau, poste et âge, statut (feuille de match pour les miens, connaissance pour une piste).
	var pastilles: Array = []
	var age := "%s · %s ans" % [str(joueur.get("pos", "")), G.n(joueur.get("age", "—"))]
	pastilles.append([age.to_upper(), Charte.IVOIRE_2, "ComparateurPoste" + str(i)])
	if mien:
		var statut := Commune.statut_feuille(joueur, "squad")
		var mot := "Titulaire" if statut.begins_with("titulaire") else ("Remplaçant" if statut.begins_with("remplaçant") else "Hors groupe")
		pastilles.append([mot.to_upper(), Pieces.VERT if mot == "Titulaire" else Charte.IVOIRE_2, "ComparateurStatut" + str(i)])
	else:
		var stade := str(joueur.get("knowledge", {}).get("stage", "")) if joueur.get("knowledge") is Dictionary else ""
		var mot := {"deep": "Piste bien connue", "observed": "Piste observée"}.get(stade, "Piste non observée") as String
		pastilles.append([mot.to_upper(), {"deep": Pieces.VERT, "observed": Pieces.BLEU}.get(stade, Pieces.ORANGE), "ComparateurStatut" + str(i)])
	var faits: Dictionary = joueur.get("playerFacts", {}) if joueur.get("playerFacts") is Dictionary else {}
	var drapeau := Identity.flag_texture(str(faits.get("flagCode", ""))) if faits.get("flagCode") is String else null
	var px := bord
	var py := 84.0
	if droite:
		pastilles.reverse()
		px = L_CARTE - bord
		for p: Array in pastilles:
			var w := Pieces.largeur_pastille(str(p[0]), "", 17)
			px -= w
			Pieces.pastille(carte, px, py, str(p[0]), "", str(p[2]), "", p[1], Charte.PANNEAU_3, Callable(), 17)
			px -= 10.0
	if drapeau != null:
		var image := TextureRect.new()
		image.name = "ComparateurDrapeau" + str(i)
		image.texture = drapeau
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(image)
		D.place(image, Rect2(px - 32.0 if droite else px, py + 7, 32, 20))
		if not droite: px += 42.0
	if not droite:
		for p: Array in pastilles:
			px += Pieces.pastille(carte, px, py, str(p[0]), "", str(p[2]), "", p[1], Charte.PANNEAU_3, Callable(), 17) + 10.0

## Sélecteur de la colonne : liste complète (mon effectif puis le marché) dans une pastille « Changer ».
static func _selecteur(app: Control, i: int, joueur: Dictionary, reserve: Array, propres: Array) -> OptionButton:
	var choix := OptionButton.new()
	choix.name = "ComparateurJoueur" + str(i)
	choix.accessibility_name = "Joueur " + str(i + 1) + " : choisir le joueur à comparer"
	choix.fit_to_longest_item = false
	choix.clip_text = true
	choix.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choix.add_theme_font_override("font", C.BODY)
	choix.add_theme_font_size_override("font_size", maxi(12, C.px(19)))
	choix.get_popup().add_theme_font_size_override("font_size", maxi(12, C.px(19)))
	# Le texte du joueur choisi est déjà sur la carte : la pastille ne dit que « Changer ».
	for nom: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		choix.add_theme_color_override(nom, Color.TRANSPARENT)
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.PANNEAU_2 if etat != "hover" else Charte.PANNEAU_3
		style.border_color = Charte.IVOIRE if etat == "focus" else Charte.FILET
		style.set_border_width_all(1 if etat != "focus" else 2)
		style.set_corner_radius_all(Charte.RAYON_PILULE)
		style.content_margin_left = C.px(18)
		style.content_margin_right = C.px(12)
		choix.add_theme_stylebox_override(etat, style)
	var vide := joueur.is_empty()
	var courant := -1
	if vide:
		choix.add_item("Choisir un joueur")
		choix.set_item_metadata(0, "")
	for p: Dictionary in reserve:
		var id := str(p.get("id", ""))
		var mien := id in propres
		choix.add_item("%s · %s%s" % [str(p.get("name", id)), str(p.get("pos", "")), "" if mien else " · piste"])
		choix.set_item_metadata(choix.item_count - 1, id)
		if not vide and id == str(joueur.get("id", "")): courant = choix.item_count - 1
	choix.select(0 if vide else maxi(0, courant))
	choix.item_selected.connect(func(index: int): _choisir(app, i, str(choix.get_item_metadata(index))))
	var mot := D.text(choix, 18, 27, "Changer ▾", 18, Charte.IVOIRE_2, 600, 150, HORIZONTAL_ALIGNMENT_LEFT, true)
	mot.name = "ComparateurChanger" + str(i)
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return choix

## Quatre joueurs au poste du premier : le second d'abord (cerclé), puis les mieux notés (lettre MONTRÉE, puis le nom) du
## même côté que lui (mon effectif ou le marché ; sans second : l'autre côté que le premier), complétés par l'autre côté.
static func candidats(app: Control, joueurs: Array, reserve: Array, propres: Array) -> Array:
	var a: Dictionary = joueurs[0] if joueurs.size() > 0 else {}
	if a.is_empty(): return []
	var b: Dictionary = joueurs[1] if joueurs.size() > 1 else {}
	var poste := str(a.get("pos", ""))
	var id_a := str(a.get("id", ""))
	var id_b := str(b.get("id", ""))
	var mien_b: bool = bool(b.get("__own", false)) if not b.is_empty() else not bool(a.get("__own", false))
	var liste: Array = reserve.filter(func(p: Dictionary): return str(p.get("pos", "")) == poste and not str(p.get("id", "")) in [id_a, id_b])
	var rang := func(p: Dictionary) -> float: return Notation.rang_tri(p, "rating", str(p.get("id", "")) in propres, app.model)
	liste.sort_custom(func(p: Dictionary, q: Dictionary):
		var cp: bool = (str(p.get("id", "")) in propres) == mien_b
		var cq: bool = (str(q.get("id", "")) in propres) == mien_b
		if cp != cq: return cp
		return Notation.avant_lettre(rang.call(p), rang.call(q), p, q))
	var sortie: Array = []
	if not b.is_empty() and str(b.get("pos", "")) == poste: sortie.append(b)
	for p: Dictionary in liste:
		if sortie.size() >= 4: break
		sortie.append(p)
	return sortie

static func _meme_poste(app: Control, page: Control, joueurs: Array, reserve: Array, propres: Array) -> void:
	var carte := Panel.new()
	carte.name = "ComparateurMemePoste"
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.NOIR_PANNEAU, Charte.RAYON_PANNEAU))
	page.add_child(carte)
	var x0 := (LARGEUR - L_MILIEU) / 2.0
	D.place(carte, Rect2(x0, Y_TETE, L_MILIEU, H_TETE))
	var t := D.text(carte, L_MILIEU / 2.0, 28, "AU MÊME POSTE", 16, Charte.IVOIRE_2, 800, L_MILIEU - 20, HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_font_override("font", Charte.TITRE_GRAS)
	var liste := candidats(app, joueurs, reserve, propres)
	if liste.is_empty():
		D.text(carte, L_MILIEU / 2.0, 90, "—", 26, Charte.IVOIRE_3, 800, 60, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var id_b := str((joueurs[1] as Dictionary).get("id", "")) if joueurs.size() > 1 else ""
	var pas := 108.0
	var depart := (L_MILIEU - pas * liste.size()) / 2.0
	for n in liste.size():
		var p: Dictionary = liste[n]
		var id := str(p.get("id", ""))
		var choisi := id == id_b
		var cx := depart + pas * n + pas / 2.0
		var rond := 62.0
		var cadre := D.rect(carte, Rect2(cx - rond / 2.0, 40, rond, rond), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var visage := G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(rond), p)
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(visage)
		D.place(visage, Rect2(0, 0, rond, rond))
		D.rect(carte, Rect2(cx - rond / 2.0 - 2, 38, rond + 4, rond + 4), Color.TRANSPARENT, Charte.RAYON_PILULE, Radar.COULEURS[1] if choisi else Charte.FILET).name = "ComparateurMemePosteRond%d" % n
		var nom := D.text(carte, cx, 126, PersonName.surname(str(p.get("name", ""))).to_upper(), 15, Radar.COULEURS[1] if choisi else Charte.IVOIRE_2, 800, pas - 6, HORIZONTAL_ALIGNMENT_CENTER)
		nom.add_theme_font_override("font", Charte.TITRE_GRAS)
		var bouton := Pieces.rendre_cliquable(D.rect(carte, Rect2(cx - pas / 2.0 + 2, 34, pas - 4, 102), Color.TRANSPARENT), Vector2(pas - 4, 102),
			func(): _choisir(app, 1, id), "ComparateurMemePoste%d" % n, str(p.get("name", "")), str(p.get("name", "")), Charte.RAYON_PETIT)
		bouton.set_meta("player_id", id)
		bouton.set_meta("choisi", choisi)

static func _choisir(app: Control, colonne: int, id: String) -> void:
	if id.is_empty(): return
	var liste: Array = app.management_ui.compare.duplicate()
	liste.erase(id)
	if colonne < liste.size(): liste[colonne] = id
	else: liste.append(id)
	app.management_ui.compare.assign(liste.slice(0, MAX))
	app.management_ui.comparateur_focus = "ComparateurJoueur" + str(colonne)
	app._render(false)
	var cible := app.root_content.find_child("ComparateurJoueur" + str(colonne), true, false) as Control
	if cible != null: cible.grab_focus.call_deferred()

static func _ouvrir_fiche(app: Control, id: String, source: String) -> void:
	if source == "adverse":
		load("res://ui/immersive08/transfert_kit.gd").ouvrir_fiche(app, id)
		return
	app.navigation_controller.open_entity({"kind": "player" if source == "squad" else "market", "id": id})
