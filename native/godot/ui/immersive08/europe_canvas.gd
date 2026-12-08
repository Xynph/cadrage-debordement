extends Control
## Page « Préparer l’Europe » : liste européenne en neuf colonnes par poste (maquette B choisie par Léo le 08/12/2026).
## Un clic sur un joueur l'inscrit ou le retire (42 au plus), « Valider la liste » l'enregistre dans la carrière
## (commande `epcr_validate`, native/engine/liste-europe.cjs). Aucun effet sur la composition ni les matchs.
## À l'ouverture : la liste validée de la saison, sinon la proposition du staff, faite sur les lettres montrées (jamais un
## chiffre caché). Le brouillon vit dans `management_ui.europe` : il survit à un nouveau rendu, à l'aller-retour vers une
## fiche et à la sortie de la page, jusqu'à la validation, une autre saison ou une autre coupe.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")
const PersonName = preload("res://ui/person_name.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const ROUTE := "Préparation Europe"
const REQUETE := "europe_requete"
const PLAFOND := 42
const PREMIERES_LIGNES := 10   ## piliers et talonneurs exigés (moins si l'effectif en a moins), comme le moteur
## [titre, maillots, nombre conseillé] : 42 au total.
const COLONNES := [["Piliers", [1, 3], 6], ["Talonneurs", [2], 3], ["2e ligne", [4, 5], 6], ["3e ligne", [6, 7, 8], 7],
	["Mêlée", [9], 3], ["Ouvreurs", [10], 3], ["Centres", [12, 13], 5], ["Ailiers", [11, 14], 5], ["Arrières", [15], 4]]
const LARGEUR := 2248.0
const HAUT_COLONNES := 248.0
const BAS := 1244.0
const ECART := 10.0
const TETE := 84.0   ## en-tête d'une colonne (titre, barre, « NIV. POT. »)
const PIED := 66.0   ## « Avis du staff »
var app: Control
var preview: Dictionary
var selected: Dictionary = {}
var cards: Array[Button] = []
var etat: Dictionary
var pending := false
var count: Label
var inscrits: Label
var places: Label
var statut: Panel
var statut_texte: Label
var verify: Button
var cellules: Array[Panel] = []
var _entetes: Array = []
var _commandes: Array[Button] = []
var _joueurs: Dictionary = {}
var _rangs: Dictionary = {}

## Ouvre la page si le moteur projette une préparation européenne.
static func open(owner_app: Control) -> void:
	if not owner_app.model.get("epcrPreparation") is Dictionary: return
	if owner_app.route != ROUTE:
		owner_app.management_ui.europe_origine = owner_app.route
		var brouillon: Variant = owner_app.management_ui.get("europe")
		if brouillon is Dictionary: brouillon.refus = ""
	owner_app._navigate(ROUTE)
	var cible := owner_app.root_content.find_child("EpcrValidate", true, false) as Control
	if cible != null: cible.grab_focus.call_deferred()

static func retour(owner_app: Control) -> void:
	var navigation: Node = owner_app.get("navigation_controller")
	if is_instance_valid(navigation) and navigation._destination(-1) >= 0:
		navigation._travel(-1)
		return
	owner_app._navigate(str(owner_app.management_ui.get("europe_origine", "Effectif")))

static func build(owner_app: Control, canvas: Control) -> void:
	var page: Control = load("res://ui/immersive08/europe_canvas.gd").new()
	page.app = owner_app
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, LARGEUR, BAS))
	page._construire()

# ---------------------------------------------------------------- données

## Colonne du joueur : son poste principal.
static func colonne_de(p: Dictionary) -> int:
	var principaux: Variant = p.get("primaryPositions")
	var numero: Variant = p.get("primaryPosition")
	if not (numero is int or numero is float) and principaux is Array and not (principaux as Array).is_empty(): numero = principaux[0]
	for k in COLONNES.size():
		if (numero is int or numero is float) and int(numero) in COLONNES[k][1]: return k
	return COLONNES.size() - 1

## Ordre du staff : lettre de niveau montrée, puis lettre de potentiel montrée, puis le nom.
func _avant(a: String, b: String) -> bool:
	var ra: Vector2 = _rangs[a]
	var rb: Vector2 = _rangs[b]
	if ra.x != rb.x: return ra.x > rb.x
	if ra.y != rb.y: return ra.y > rb.y
	return Notation.nom_avant(_joueurs[a], _joueurs[b])

func _de_la_colonne(k: int) -> Array:
	var ids: Array = _joueurs.keys().filter(func(id: String): return colonne_de(_joueurs[id]) == k)
	ids.sort_custom(_avant)
	return ids

## Proposition du staff : le nombre conseillé par poste, assez de piliers et talonneurs, puis les meilleurs jusqu'à 42.
func proposition() -> Dictionary:
	var choix := {}
	for k in COLONNES.size():
		for id: String in _de_la_colonne(k).slice(0, int(COLONNES[k][2])): choix[id] = true
	var avants: Array = _joueurs.keys().filter(func(id: String): return colonne_de(_joueurs[id]) < 2)
	avants.sort_custom(_avant)
	var manque := mini(PREMIERES_LIGNES, avants.size()) - avants.filter(func(id: String): return choix.has(id)).size()
	for id: String in avants:
		if manque <= 0: break
		if choix.has(id): continue
		choix[id] = true
		manque -= 1
	# Trop plein : le moins bon du poste (hors première ligne) le plus fourni sort.
	while choix.size() > PLAFOND:
		var sortant := ""
		var fourni := 0
		for k in range(2, COLONNES.size()):
			var pris := _de_la_colonne(k).filter(func(id: String): return choix.has(id))
			if pris.size() > fourni:
				fourni = pris.size()
				sortant = pris.back()
		if sortant.is_empty(): break
		choix.erase(sortant)
	var reste: Array = _joueurs.keys().filter(func(id: String): return not choix.has(id))
	reste.sort_custom(_avant)
	for id: String in reste:
		if choix.size() >= PLAFOND: break
		choix[id] = true
	return choix

func _validee() -> Variant:
	var data: Variant = app.model.get("epcrPreparation")
	var liste: Variant = data.get("validated") if data is Dictionary and data.get("competitionId") == preview.get("competitionId") else null
	return liste.get("ids", []) if liste is Dictionary else null

## Brouillon identique à la liste enregistrée.
func est_validee() -> bool:
	var liste: Variant = _validee()
	if not liste is Array or (liste as Array).size() != selected.size(): return false
	for id: Variant in liste:
		if not selected.has(str(id)): return false
	return true

func _ids() -> Array:
	var ids: Array = []
	for candidate: Dictionary in preview.get("candidates", []):
		if selected.has(str(candidate.id)): ids.append(str(candidate.id))
	return ids

# ---------------------------------------------------------------- construction

func _construire() -> void:
	name = "EpcrPreparationDialog"
	var data: Variant = app.model.get("epcrPreparation")
	if not data is Dictionary: data = {}
	preview = data
	var equipe := {}
	for p: Dictionary in app.model.get("squad", []): equipe[str(p.get("id", ""))] = p
	for candidate: Dictionary in preview.get("candidates", []):
		var id := str(candidate.id)
		var p: Dictionary = equipe.get(id, candidate)
		_joueurs[id] = p
		_rangs[id] = Vector2(Notation.rang_tri(p, "rating", true, app.model), Notation.rang_tri(p, "potential", true, app.model))
	var club: Variant = app.model.get("club", {}).get("id")
	if app.management_ui.get("europe", {}).get("club", club) != club: app.management_ui.erase("europe")
	etat = app.management_ui.get("europe", {})
	if not app.management_ui.has("europe") or etat.get("competition") != data.get("competitionId") or etat.get("season") != data.get("season"):
		etat = {"competition": data.get("competitionId"), "season": data.get("season"), "selected": {}, "ordre": [], "refus": "", "pret": false}
		app.management_ui.europe = etat
	if not bool(etat.pret):
		var liste: Variant = _validee()
		if liste is Array:
			for id: Variant in liste: selected[str(id)] = true
		else: selected = proposition()
		# Ordre des cartes figé à l'ouverture (inscrits d'abord) : un clic ne les fait jamais sauter.
		for k in COLONNES.size():
			var ids := _de_la_colonne(k)
			etat.ordre.append(ids.filter(func(id: String): return selected.has(id)) + ids.filter(func(id: String): return not selected.has(id)))
		etat.selected = selected.duplicate()
		etat.pret = true
		etat.club = club
	else:
		for id: String in etat.selected:
			if _joueurs.has(id): selected[id] = true
	_titre()
	_bandeau()
	var largeur := (LARGEUR - ECART * (COLONNES.size() - 1)) / COLONNES.size()
	for k in COLONNES.size(): _colonne(k, Rect2(k * (largeur + ECART), HAUT_COLONNES, largeur, BAS - HAUT_COLONNES))
	var requete: Dictionary = app.get_meta(REQUETE, {})
	pending = is_same(requete.get("brouillon"), etat)
	_actualiser()

func _titre() -> void:
	var titre := Kit.titre_page(self, 0, 60, "Préparer l’Europe", 56, 800)
	titre.name = "EuropeTitre"
	var coupe: String = str(app.pack_manager.competition(str(preview.get("competitionId", "")), "career").get("name", "Coupe d’Europe"))
	var x := minf(800.0, titre.get_theme_font("font").get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x / C.density) + 28
	Kit.texte(self, x, 58, coupe + " · " + str(preview.get("season", "")), Charte.IVOIRE_2, 1290 - x, 22)
	var droite := LARGEUR
	for def: Array in [["EuropeEffectif", "Effectif →", func(): app._navigate("Effectif"), 190.0],
		["EpcrSelectNone", "✕ Vider", func(): _remplacer({}), 170.0],
		["EpcrStaffProposal", "Proposition du staff", func(): _remplacer(proposition()), 320.0],
		["EuropeRetour", "← Retour", func(): retour(app), 180.0]]:
		droite -= float(def[3])
		var b := _bouton(self, Rect2(droite, 14, def[3], 58), def[1], def[0], def[2], 22)
		if def[0] == "EpcrSelectNone": b.add_theme_color_override("font_color", Charte.PERTE)
		if def[0] == "EuropeRetour": b.accessibility_name = "Retour à l’écran d’origine · Échap"
		elif def[0] != "EuropeEffectif": _commandes.append(b)
		droite -= 14

func _bouton(parent: Control, zone: Rect2, texte: String, id: String, action: Callable, taille: int) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.pressed.connect(action)
	parent.add_child(b)
	C.style_bouton_contour(b, taille)
	for look in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := b.get_theme_stylebox(look).duplicate() as StyleBoxFlat
		style.content_margin_left = C.px(8)
		style.content_margin_right = C.px(8)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		b.add_theme_stylebox_override(look, style)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	D.place(b, C.reach_rect(zone))
	return b

## Compteur en 42 cases, état de la liste et grand bouton de validation (l'action principale de l'écran).
func _bandeau() -> void:
	var fond := D.panel(self, Rect2(0, 92, LARGEUR, 140), "", "", "", "EpcrBandeau")
	count = D.text(fond, 28, 104, "", 84, Charte.IVOIRE, 800, 120)
	count.name = "EpcrPreparationCount"
	count.add_theme_font_override("font", Charte.TITRE_FICHE)
	D.text(fond, 150, 100, "/ %d" % PLAFOND, 34, Charte.IVOIRE_3, 700, 90)
	var x := 256.0
	var pas := 1060.0 / PLAFOND
	for i in PLAFOND: cellules.append(D.rect(fond, Rect2(x + i * pas, 46, pas - 5, 38), Charte.PANNEAU_3, 6))
	inscrits = D.text(fond, x, 112, "", 22, Charte.IVOIRE_3, 700, 400)
	places = D.text(fond, x + 1055, 112, "", 22, Charte.IVOIRE_3, 700, 400, HORIZONTAL_ALIGNMENT_RIGHT)
	statut = D.rect(fond, Rect2(1346, 42, 370, 56), Charte.PANNEAU_3, 28)
	statut.name = "EpcrStatut"
	statut_texte = D.text(statut, 185, 37, "", 24, Charte.IVOIRE, 700, 354, HORIZONTAL_ALIGNMENT_CENTER)
	statut_texte.name = "EpcrStatutTexte"
	verify = Button.new()
	verify.name = "EpcrValidate"
	verify.pressed.connect(valider)
	fond.add_child(verify)
	verify.add_theme_font_override("font", Charte.TITRE_FICHE)
	verify.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(46)))
	D.place(verify, Rect2(1736, 14, 498, 112))

func _style_valider(validee: bool) -> void:
	var fond := Charte.VERT_FRANC if validee else Charte.OR
	for look in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.OR_VIF if look == "hover" and not validee else fond
		style.set_corner_radius_all(Charte.RAYON_PILULE)
		style.anti_aliasing = true
		if look == "focus":
			style.draw_center = false
			style.border_color = Charte.CREME
			style.set_border_width_all(maxi(2, C.px(4)))
			style.set_expand_margin_all(C.px(6))
		verify.add_theme_stylebox_override(look, style)
	var encre := Charte.CREME if validee else Charte.ENCRE
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		verify.add_theme_color_override(key, encre)

func _colonne(k: int, zone: Rect2) -> void:
	var fond := D.panel(self, zone, "", "", "", "EpcrColonne%d" % k)
	var w := zone.size.x
	D.text(fond, 12, 31, str(COLONNES[k][0]).to_upper(), 24, Charte.IVOIRE, 800, w - 84)
	var compte := D.text(fond, w - 12, 31, "", 26, Charte.IVOIRE, 800, 70, HORIZONTAL_ALIGNMENT_RIGHT)
	compte.name = "EpcrColonneCompte%d" % k
	D.rect(fond, Rect2(12, 42, w - 24, 7), Charte.PANNEAU_3, 4)
	var barre := D.rect(fond, Rect2(12, 42, w - 24, 7), Charte.CONDITION, 4)
	D.text(fond, w - 68, 76, "NIV.", 20, Charte.IVOIRE_3, 700, 52, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(fond, w - 24, 76, "POT.", 20, Charte.IVOIRE_3, 700, 52, HORIZONTAL_ALIGNMENT_CENTER)
	_entetes.append({"compte": compte, "barre": barre, "largeur": w - 24})
	var ids: Array = (etat.ordre[k] as Array).filter(func(id: String): return _joueurs.has(id)) if k < etat.ordre.size() else []
	# Recrue arrivée après l'ouverture de la page : ajoutée en bas de sa colonne.
	for id: String in _de_la_colonne(k):
		if not id in ids: ids.append(id)
	var place := zone.size.y - TETE - PIED
	var pas := minf(86.0, floorf(place / maxi(1, ids.size())))
	for i in ids.size(): _carte(fond, Rect2(6, TETE + i * pas, w - 12, pas - 4), ids[i])
	var avis := _bouton(fond, Rect2(8, zone.size.y - 58, w - 16, 48), "Avis du staff", "EpcrStaffColumn%d" % k, func(): avis_du_staff(k), 22)
	_commandes.append(avis)

## Nom entier s'il tient, sinon initiale et patronyme, sinon patronyme.
func _nom_ajuste(nom: String, largeur_px: float, corps: int) -> String:
	var police := C.font(700)
	for essai: String in [Kit.casse(nom), Kit.casse(PersonName.initial_and_surname(nom)), Kit.casse(PersonName.surname(nom))]:
		if police.get_string_size(essai, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x <= largeur_px: return essai
	return Kit.casse(PersonName.surname(nom))

func _carte(parent: Control, zone: Rect2, id: String) -> void:
	var p: Dictionary = _joueurs[id]
	var carte := Button.new()
	carte.name = "EpcrCandidate%d" % cards.size()
	carte.set_meta("player_id", id)
	carte.focus_mode = Control.FOCUS_ALL
	carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(carte)
	D.place(carte, zone)
	cards.append(carte)
	carte.pressed.connect(func(): basculer(id))
	carte.gui_input.connect(func(event: InputEvent):
		var touche := event as InputEventKey
		if touche != null and touche.pressed and not touche.echo and touche.keycode == KEY_I and not touche.ctrl_pressed:
			carte.accept_event()
			_fiche(id))
	var w := zone.size.x
	var h := zone.size.y
	var deux_lignes := h >= 52.0
	var contenu := Control.new()
	contenu.name = "Contenu"
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(contenu)
	D.place(contenu, Rect2(0, 0, w, h))
	var gauche := 12.0
	if deux_lignes and C.density >= .75 and h >= 62.0:
		var portrait: Control = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(36), p)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenu.add_child(portrait)
		D.place(portrait, Rect2(8, (h - 36) / 2.0, 36, 36))
		gauche = 50.0
	var pastille := clampf(h * .5, 28.0, 34.0) if deux_lignes else minf(30.0, h - 2.0)
	var centre := h - pastille / 2.0 - 3.0 if deux_lignes else h / 2.0
	var x_pot := w - 8 - pastille
	var x_niv := x_pot - 14 - pastille
	var note := Notation.resume(app.model, p, true)
	var largeur_nom := (w - gauche - 6) if deux_lignes else x_niv - gauche - 4
	var corps := C.font_px(24)
	var nom := D.text(contenu, gauche, minf(h * .42, 34.0) if deux_lignes else h / 2.0 + 8, _nom_ajuste(str(p.get("name", id)), C.px(largeur_nom), corps), 24, Charte.IVOIRE, 700, largeur_nom)
	nom.name = "EpcrNom"
	if deux_lignes:
		var age := "%d ans" % int(p.get("age", 0)) if p.has("age") else ""
		var age_label := D.text(contenu, gauche, centre + 7, age, 20, Charte.IVOIRE_2, 500, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		# Largeur mesurée sur la police : la taille du Label n'est pas encore calculée à ce stade.
		var large := age_label.get_theme_font("font").get_string_size(age, HORIZONTAL_ALIGNMENT_LEFT, -1, age_label.get_theme_font_size("font_size")).x
		age_label.name = "EpcrAge"
		var apres := gauche + large / C.density + 2
		var cible := clampf(x_niv - apres - 1, 28.0, 40.0)
		_bouton_fiche(carte, Rect2(minf(apres, x_niv - cible - 1), centre - 18, cible, 36), id)
	var niv := Notation.pastille_note(contenu, x_niv, centre, note.niveau_note, pastille, "EpcrNiveau")
	niv.set_meta("joueur", id)
	D.text(contenu, x_pot - 7, centre + 7, "›", 22, Charte.IVOIRE_3, 700, 14, HORIZONTAL_ALIGNMENT_CENTER)
	Notation.pastille(contenu, x_pot, centre, int(note.potentiel), pastille, "EpcrPotentiel")
	carte.accessibility_name = "%s · niveau %s · potentiel %s" % [str(p.get("name", id)), Notation.texte_note(note.niveau_note), Notation.texte_lettre(int(note.potentiel))]

## (i) : survol = carte joueur, clic = fiche complète. Le clic sur la carte reste l'inscription.
func _bouton_fiche(carte: Button, zone: Rect2, id: String) -> void:
	var b := Button.new()
	b.name = "EpcrFiche_" + id.validate_node_name()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	carte.add_child(b)
	D.place(b, zone)
	var icone := C.icon("info", 18, Charte.IVOIRE_2)
	b.add_child(icone)
	D.place(icone, Rect2((zone.size.x - 18) / 2.0, (zone.size.y - 18) / 2.0, 18, 18))
	b.pressed.connect(func(): _fiche(id))
	CarteSurvol.lier(app, b, id, "squad")

func _fiche(id: String) -> void:
	CarteSurvol.cacher(app)
	app.selected_player = id
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": ""})

# ---------------------------------------------------------------- actions

func basculer(id: String) -> void:
	if pending: return
	if selected.has(id): selected.erase(id)
	elif selected.size() < PLAFOND: selected[id] = true
	else:
		etat.refus = "%d joueurs maximum" % PLAFOND
		_actualiser()
		return
	_modifie()

## Le poste prend le choix de la proposition globale sans jamais toucher aux autres postes. Places comptées après avoir
## vidé le poste : s'il en manque, les meilleurs entrent et la pastille dit « 42 max ».
func avis_du_staff(k: int) -> void:
	if pending: return
	var staff := proposition()
	var voulus: Array = []
	for id: String in _de_la_colonne(k):
		selected.erase(id)
		if staff.has(id): voulus.append(id)
	var libres := maxi(0, PLAFOND - selected.size())
	for id: String in voulus.slice(0, libres): selected[id] = true
	etat.selected = selected.duplicate()
	etat.refus = "%d max" % PLAFOND if voulus.size() > libres else ""
	_actualiser()

func _remplacer(choix: Dictionary) -> void:
	if pending: return
	selected = choix
	_modifie()

func _modifie() -> void:
	etat.selected = selected.duplicate()
	etat.refus = ""
	_actualiser()

func valider() -> void:
	if pending or est_validee(): return
	if app.waiting:
		etat.refus = "Action en cours"
		_actualiser()
		return
	var ids := _ids()
	app.set_meta(REQUETE, {"brouillon": etat})
	etat.refus = ""
	pending = true
	_actualiser()
	if not app._command("epcr_validate", {"registeredIds": ids, "competitionId": preview.get("competitionId", "")}):
		recevoir_echec("Liste non enregistrée", app)

func _actualiser() -> void:
	var n := selected.size()
	count.text = str(n)
	count.add_theme_color_override("font_color", Charte.CONDITION)
	inscrits.text = "INSCRITS %d" % n
	places.text = "%d PLACE%s" % [PLAFOND - n, "S" if PLAFOND - n > 1 else ""] if n < PLAFOND else "COMPLET"
	for i in cellules.size(): (cellules[i].get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Charte.CONDITION if i < n else Charte.PANNEAU_3
	var validee := est_validee()
	var refus := str(etat.get("refus", ""))
	var texte := refus if not refus.is_empty() else "Envoi…" if pending else "✓ Validée" if validee else "● À valider"
	var teinte := Charte.PERTE if not refus.is_empty() else Charte.CONDITION if validee else Charte.INTENSIF
	statut_texte.text = texte
	statut_texte.tooltip_text = texte
	statut_texte.add_theme_color_override("font_color", teinte)
	var boite := statut.get_theme_stylebox("panel") as StyleBoxFlat
	boite.bg_color = Color(teinte, .14)
	boite.border_color = Color(teinte, .7)
	boite.set_border_width_all(1)
	verify.text = "✓ LISTE VALIDÉE" if validee else "VALIDER LA LISTE"
	verify.disabled = pending or validee
	_style_valider(validee)
	for b in _commandes: b.disabled = pending
	for carte in cards: _style_carte(carte, selected.has(str(carte.get_meta("player_id"))))
	for k in _entetes.size():
		var membres := _joueurs.keys().filter(func(id: String): return colonne_de(_joueurs[id]) == k)
		var pris := membres.filter(func(id: String): return selected.has(id)).size()
		var besoin := int(COLONNES[k][2])
		var couleur := Charte.INTENSIF if pris < besoin else Charte.CONDITION
		var entete: Dictionary = _entetes[k]
		entete.compte.text = "%d/%d" % [pris, besoin]
		entete.compte.add_theme_color_override("font_color", couleur)
		entete.barre.visible = pris > 0
		entete.barre.size.x = C.px(float(entete.largeur) * minf(1.0, float(pris) / besoin))
		(entete.barre.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = couleur

func _style_carte(carte: Button, inscrit: bool) -> void:
	if carte.has_meta("inscrit") and bool(carte.get_meta("inscrit")) == inscrit: return
	carte.set_meta("inscrit", inscrit)
	for look in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(C.px(12))
		style.bg_color = Charte.PANNEAU_3 if inscrit else Color(Charte.CREME, 0.0)
		if look == "hover": style.bg_color = Charte.SELECTION
		style.border_color = Charte.CONDITION if inscrit else Color(Charte.CREME, .14)
		if inscrit: style.border_width_left = maxi(3, C.px(6))
		else: style.set_border_width_all(1)
		carte.add_theme_stylebox_override(look, style)
	var focus := StyleBoxFlat.new()
	focus.set_corner_radius_all(C.px(12))
	focus.draw_center = false
	focus.border_color = Charte.OR
	focus.set_border_width_all(2)
	carte.add_theme_stylebox_override("focus", focus)
	(carte.get_node("Contenu") as Control).modulate.a = 1.0 if inscrit else .55

# ---------------------------------------------------------------- réponses du moteur

## La requête appartient au brouillon soumis, même si une autre page est ouverte à la réponse.
static func recevoir_modele(_value: Dictionary, owner_app: Control) -> void:
	var requete: Dictionary = owner_app.get_meta(REQUETE, {})
	if requete.is_empty(): return
	owner_app.remove_meta(REQUETE)
	var donnees: Dictionary = requete.brouillon
	donnees.refus = ""
	_relire_si_affiche(owner_app, donnees)

## Refus : raison courte du moteur en pastille ; rendez-vous obligatoire nommé ; autre message long (panne) résumé.
static func recevoir_echec(message: String, owner_app: Control) -> void:
	var requete: Dictionary = owner_app.get_meta(REQUETE, {})
	if requete.is_empty(): return
	owner_app.remove_meta(REQUETE)
	var donnees: Dictionary = requete.brouillon
	# Préfixe des refus de native/engine/club-meetings.cjs.
	if message.begins_with("Rendez-vous du club"): donnees.refus = "Rendez-vous en attente"
	else: donnees.refus = message if message.length() <= 32 else "Liste non enregistrée"
	_relire_si_affiche(owner_app, donnees)

static func _relire_si_affiche(owner_app: Control, donnees: Dictionary) -> void:
	if owner_app.route != ROUTE or not is_instance_valid(owner_app.root_content): return
	var page: Control = owner_app.root_content.find_child("EpcrPreparationDialog", true, false)
	if page != null and is_same(page.etat, donnees): page._relire()

func _relire() -> void:
	pending = false
	var data: Variant = app.model.get("epcrPreparation")
	if data is Dictionary: preview = data
	_actualiser()
	FocusLater.grab(verify)
