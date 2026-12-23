extends RefCounted
## Effectif › Capitaines (22/12/2026, comme FM) : le brassard se décide pour la saison. À gauche tout l'effectif avec ce qui
## aide à choisir (âge, matchs, caractère et rang dans le vestiaire, Leadership, jeu collectif, discipline) ; à droite l'ordre
## du brassard : capitaine, vice-capitaine, suppléants numérotés (monter, descendre, retirer). Cases à cocher et « Ajouter aux
## suppléants ». Données : `clubLife.consignesCapitaine` (native/engine/consignes-capitaine.cjs), commande `brassard`.
## Discipline : effet du Leadership du porteur sur nos pénalités (−8 % à +4 %), en ▲ / ▼ et jauge ; le chiffre n'est écrit
## que si le staff connaît le Leadership du joueur (sinon signe pâle, sans chiffre). Qualités dans l'échelle du profil.
const Brassard = preload("res://ui/immersive08/consignes_brassard.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const PersonName = preload("res://ui/person_name.gd")
const PlayerAttributes = preload("res://ui/player_attributes.gd")
const Echelle = preload("res://ui/echelle_attributs.gd")
const Socle = preload("res://ui/immersive08/squad_socle.gd")

const LARGEUR := 2248.0
const Y0 := 196.0
const HAUTEUR_MIN := 1180.0
const H_ENTETE := 44.0
const H_LIGNE := 46.0
const H_PIED := 68.0
const RANGS := {"relais": "RELAIS", "cadre": "CADRE", "jeune": "JEUNE"}
const TRAITS := {"Competiteur": "Compétiteur"}
## Colonnes du tableau : [clé, titre, largeur, tri possible].
## Tri d'ouverture : l'ordre du brassard (C, V, 1, 2…), puis le reste au Leadership.
const TRI_DEFAUT := "ordre"
## Suppléant : hauteur d'une ligne et côté des boutons monter / descendre / retirer (au moins 24 px réels à 1280 × 720).
const H_SUPPLEANT := 64.0
const COTE_BOUTON := 52.0
const COLONNES := [["poste", "POSTE", 236.0, false], ["age", "ÂGE", 60.0, true], ["matchs", "MATCHS", 88.0, true], ["trait", "CARACTÈRE", 164.0, false],
	["rang", "VESTIAIRE", 130.0, false], ["leadership", "LEADERSHIP", 144.0, true], ["teamwork", "JEU COLLECTIF", 164.0, true], ["discipline", "PÉNALITÉS", 130.0, true]]


static func ouverts(app: Control) -> bool:
	return not Brassard.vue(app.model).is_empty()

static func _etat(app: Control) -> Dictionary:
	return app.management_ui.roster

static func _id(valeur: Variant) -> String:
	return "" if valeur == null else str(valeur)

static func _joueur(app: Control, id: String) -> Dictionary:
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

static func _candidat(v: Dictionary, id: String) -> Dictionary:
	for c: Variant in v.get("candidats", []):
		if c is Dictionary and str(c.get("id", "")) == id: return c
	return {}

## Qualité lue par le staff : valeur du milieu (tri, couleur), texte dans l'échelle du profil, sûr ou non.
static func qualite(p: Dictionary, cle: String) -> Dictionary:
	var plage := PlayerAttributes.plage(p, cle)
	if not plage.is_empty():
		var milieu := (float(plage.min) + float(plage.max)) / 2.0
		return {"valeur": milieu, "texte": Echelle.texte_plage(float(plage.min), float(plage.max)), "sur": false}
	var valeurs: Variant = p.get("attributesV2")
	var v: Variant = valeurs.get(cle) if valeurs is Dictionary else null
	if not (v is int or v is float): return {"valeur": -1.0, "texte": "—", "sur": false}
	return {"valeur": float(v), "texte": Echelle.texte(v), "sur": true}

## Rôle d'un joueur dans l'ordre du brassard : "C", "V", "1"… ou "".
static func marque(v: Dictionary, id: String) -> String:
	if id.is_empty(): return ""
	if _id(v.get("capitaine")) == id: return "C"
	if _id(v.get("vice")) == id: return "V"
	var rang: int = (v.get("suppleants", []) as Array).find(id)
	return str(rang + 1) if rang >= 0 else ""

static func _suppleants(app: Control, liste: Array, focus: String = "") -> void:
	if not focus.is_empty(): _etat(app).focus = focus
	app._command("brassard", {"role": "suppleants", "playerIds": liste})

static func _nommer(app: Control, role: String, id: String) -> void:
	_etat(app).focus = "Capitaines_" + role
	app._command("brassard", {"role": role, "playerId": null if id.is_empty() else id})

static func _cocher(app: Control, id: String, coche: bool) -> void:
	var coches: Array = _etat(app).get("cap_coches", [])
	coches = coches.filter(func(x: Variant) -> bool: return str(x) != id)
	if coche: coches.append(id)
	_etat(app).cap_coches = coches
	_etat(app).focus = "CapitainesCase_" + id.validate_node_name()
	app._render(false)

static func _ajouter(app: Control) -> void:
	var v := Brassard.vue(app.model)
	var liste: Array = (v.get("suppleants", []) as Array).duplicate()
	for id: Variant in _etat(app).get("cap_coches", []):
		if liste.size() >= int(v.get("maxSuppleants", 8)): break
		if marque(v, str(id)).is_empty() and not _joueur(app, str(id)).is_empty(): liste.append(str(id))
	_etat(app).cap_coches = []
	_suppleants(app, liste, "CapitainesAjouter")

static func _trier(app: Control, cle: String) -> void:
	var etat := _etat(app)
	if str(etat.get("cap_tri", TRI_DEFAUT)) == cle: etat.cap_desc = not bool(etat.get("cap_desc", true))
	else:
		etat.cap_tri = cle
		etat.cap_desc = true
	etat.focus = "CapitainesTri_" + cle
	app._render(false)

static func _ordonnes(app: Control, v: Dictionary) -> Array:
	var etat := _etat(app)
	var cle := str(etat.get("cap_tri", TRI_DEFAUT))
	var sens := 1.0 if bool(etat.get("cap_desc", true)) else -1.0
	var suppleants: Array = v.get("suppleants", [])
	var lignes: Array = []
	for p: Variant in app.model.get("squad", []):
		if not p is Dictionary: continue
		var c := _candidat(v, str(p.get("id", "")))
		if c.is_empty(): continue
		var valeur := 0.0
		match cle:
			"age": valeur = float(p.get("age", 0))
			"matchs": valeur = float(c.get("matchs", 0))
			"teamwork": valeur = float(qualite(p, "teamwork").valeur)
			"discipline": valeur = -float(c.get("penalites", 0))
			"ordre":
				# Ordre du brassard : capitaine, vice, suppléants dans leur ordre, puis le reste de l'effectif au Leadership.
				var role := marque(v, str(p.get("id", "")))
				valeur = float(qualite(p, "leadership").valeur)
				if role == "C": valeur = 2000.0
				elif role == "V": valeur = 1999.0
				elif not role.is_empty(): valeur = 1990.0 - float(suppleants.find(str(p.get("id", ""))))
			_: valeur = float(qualite(p, "leadership").valeur)
		lignes.append([valeur * sens, str(p.get("name", "")), p, c])
	lignes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	return lignes

static func construire(page: Control, app: Control, bas: float) -> void:
	C.cibles_suivies(page)
	page.custom_minimum_size.y = HAUTEUR_MIN * C.density
	var corps := Corps.new()
	corps.name = "CapitainesCorps"
	corps.app = app
	corps.bas_defaut = bas
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(corps)
	corps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	corps.demander()

## Dessiné une fois la hauteur réelle de la page connue (le tableau la remplit, la liste défile dedans).
class Corps extends Control:
	var app: Control
	var bas_defaut := 0.0
	var bas_dessine := 0.0
	var demande := false

	func _notification(quoi: int) -> void:
		if quoi == NOTIFICATION_RESIZED and is_inside_tree() and not is_queued_for_deletion(): demander()

	func demander() -> void:
		if demande: return
		demande = true
		dessiner.call_deferred()

	func dessiner() -> void:
		demande = false
		if not is_instance_valid(app) or is_queued_for_deletion() or not is_inside_tree(): return
		var Page: Script = load("res://ui/immersive08/capitaines_page.gd")
		var h := floorf(size.y / Page.C.density) - 4.0
		if h < Page.HAUTEUR_MIN - 4.0: h = bas_defaut
		if absf(h - bas_dessine) < 6.0: return
		bas_dessine = h
		for enfant: Node in get_children():
			remove_child(enfant)
			enfant.queue_free()
		Page.dessiner(self, app, h)
		var cible := find_child(str(app.management_ui.roster.get("focus", "")), true, false) as Control if not str(app.management_ui.roster.get("focus", "")).is_empty() else null
		if cible != null and cible.focus_mode != Control.FOCUS_NONE and cible.is_visible_in_tree(): cible.grab_focus.call_deferred()

static func dessiner(parent: Control, app: Control, bas: float) -> void:
	var v := Brassard.vue(app.model)
	if v.is_empty(): return
	# Présentation retenue (direction artistique, 22/12/2026) : effectif à gauche, panneau « Capitaines » à droite, comme FM.
	var l_ordre := 700.0
	_tableau(parent, app, v, Rect2(0, Y0, LARGEUR - l_ordre - 20.0, bas - Y0))
	_ordre(parent, app, v, Rect2(LARGEUR - l_ordre, Y0, l_ordre, bas - Y0))

# ---------------------------------------------------------------- tableau de l'effectif

static func _tableau(parent: Control, app: Control, v: Dictionary, zone: Rect2) -> void:
	var fond := D.rect(parent, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	fond.name = "CapitainesTable"
	fond.clip_contents = true
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	var w := zone.size.x
	D.rect(fond, Rect2(0, 0, w, H_ENTETE), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT)
	# Colonnes calées à droite ; le nom prend le reste.
	var total := 0.0
	for c: Array in COLONNES: total += float(c[2])
	var x_colonnes := w - total - 12.0
	var x_nom := 112.0
	var etat := _etat(app)
	var tri := str(etat.get("cap_tri", TRI_DEFAUT))
	D.text(fond, x_nom, 30, "JOUEUR", 21, Charte.IVOIRE_3, 700, 200)
	D.text(fond, x_colonnes - 44.0, 30, "XV", 21, Charte.IVOIRE_3, 700, 40).name = "CapitainesEntete_xv"
	var par_ordre := tri == "ordre"
	D.text(fond, 14, 30, "N°" + ((" ▾" if bool(etat.get("cap_desc", true)) else " ▴") if par_ordre else ""), 21, Charte.IVOIRE if par_ordre else Charte.IVOIRE_3, 700, 90).name = "CapitainesEntete_ordre"
	var tri_ordre := Plan._bouton(fond, Rect2(0, 0, 100, H_ENTETE), _trier.bind(app, "ordre"), "CapitainesTri_ordre", "", 6)
	tri_ordre.tooltip_text = ""
	tri_ordre.accessibility_name = "Trier : ordre du brassard"
	var x := x_colonnes
	var places := {}
	for c: Array in COLONNES:
		places[c[0]] = [x, float(c[2])]
		var actif: bool = tri == c[0]
		var titre := str(c[1]) + ((" ▾" if bool(etat.get("cap_desc", true)) else " ▴") if actif else "")
		D.text(fond, x + 8, 30, titre, 21, Charte.IVOIRE if actif else Charte.IVOIRE_3, 700, float(c[2]) - 10).name = "CapitainesEntete_" + str(c[0])
		if bool(c[3]):
			var bouton := Plan._bouton(fond, Rect2(x, 0, float(c[2]), H_ENTETE), _trier.bind(app, str(c[0])), "CapitainesTri_" + str(c[0]), "", 6)
			bouton.tooltip_text = ""
			bouton.accessibility_name = "Trier : " + str(c[1]).to_lower()
		x += float(c[2])
	var modifiable := bool(v.get("modifiable", false))
	var defile := ScrollContainer.new()
	defile.name = "CapitainesScroll"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_glisser(app, v, defile, "", "effectif", modifiable)
	fond.add_child(defile)
	# Nombre entier de lignes : jamais une ligne tranchée au bas du tableau.
	D.place(defile, Rect2(0, H_ENTETE, w, zone.size.y - H_ENTETE - H_PIED))
	# En pixels entiers, comme les lignes : la liste s'arrête au bas d'une ligne.
	defile.size.y = floorf(defile.size.y / _h_ligne_px()) * _h_ligne_px()
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", 0)
	lignes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(lignes)
	var coches: Array = etat.get("cap_coches", [])
	var rang := 0
	for entree: Array in _ordonnes(app, v):
		_ligne(lignes, app, v, entree[2], entree[3], rang, w, x_nom, x_colonnes, places, coches, modifiable)
		rang += 1
	if int(etat.get("cap_scroll", 0)) > 0: defile.set_deferred("scroll_vertical", int(etat.cap_scroll))
	defile.get_v_scroll_bar().value_changed.connect(func(valeur: float): etat.cap_scroll = int(valeur))
	# Pied : « Ajouter aux suppléants » pour les joueurs cochés.
	var y_pied := zone.size.y - H_PIED
	D.line(fond, Vector2(0, y_pied), Vector2(w, y_pied), Color(Charte.FILET, .9))
	var places_libres := int(v.get("maxSuppleants", 8)) - (v.get("suppleants", []) as Array).size()
	var a_ajouter := coches.filter(func(id: Variant) -> bool: return marque(v, str(id)).is_empty() and not _joueur(app, str(id)).is_empty()).size()
	var ajouter := Button.new()
	ajouter.name = "CapitainesAjouter"
	ajouter.text = "Ajouter aux suppléants · %d" % a_ajouter if places_libres > 0 else "Suppléants complets · %d / %d" % [int(v.get("maxSuppleants", 8)), int(v.get("maxSuppleants", 8))]
	ajouter.focus_mode = Control.FOCUS_ALL
	ajouter.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Contour, jamais doré : « Continuer » porte déjà le seul aplat doré de l'écran.
	C.style_bouton_contour(ajouter, 21)
	Ferme.si(ajouter, not modifiable or a_ajouter == 0 or places_libres <= 0, Ferme.periode(app) if not modifiable else "complet" if places_libres <= 0 else "choix_requis", "", Ferme.ECRAN)
	ajouter.pressed.connect(_ajouter.bind(app))
	fond.add_child(ajouter)
	var l_bouton := 360.0
	# Raison écrite une fois au pied : le match ou la saison ferme aussi cases, listes et flèches de l’écran.
	var raison := Rect2(20.0, y_pied, w - l_bouton - 60.0, H_PIED)
	if not modifiable: Ferme.entete(fond, raison, Ferme.periode(app), "CapitainesFerme")
	elif ajouter.disabled: Ferme.etiquette(fond, raison, "complet" if places_libres <= 0 else "choix_requis", "CapitainesAjouterFerme")
	D.place(ajouter, Rect2(w - l_bouton - 20.0, y_pied + (H_PIED - 48.0) / 2.0, l_bouton, 48))

## Hauteur d'une ligne du tableau en pixels entiers (le conteneur arrondirait, une ligne finirait tranchée).
static func _h_ligne_px() -> float:
	return roundf(H_LIGNE * C.density)

static func _ligne(lignes: VBoxContainer, app: Control, v: Dictionary, p: Dictionary, c: Dictionary, rang: int, w: float, x_nom: float, x_colonnes: float, places: Dictionary, coches: Array, modifiable: bool) -> void:
	var id := str(p.get("id", ""))
	var ligne := Control.new()
	ligne.name = "CapitainesLigne_" + id.validate_node_name()
	ligne.set_meta("player_id", id)
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	ligne.custom_minimum_size = Vector2(w * C.density, _h_ligne_px())
	lignes.add_child(ligne)
	load("res://ui/survol_ligne.gd").rayer_ligne(ligne, rang)
	_glisser(app, v, ligne, id, "effectif", modifiable)
	var milieu := H_LIGNE / 2.0
	var base := milieu + 8.0
	var role := marque(v, id)
	if role.is_empty():
		var case_ := CheckBox.new()
		case_.name = "CapitainesCase_" + id.validate_node_name()
		case_.button_pressed = coches.has(id)
		Ferme.si(case_, not modifiable, Ferme.periode(app), "", Ferme.ECRAN)
		case_.accessibility_name = "Cocher " + str(p.get("name", ""))
		Kit.styler_case(case_)
		_case_nette(case_)
		case_.toggled.connect(func(coche: bool): _cocher(app, id, coche))
		ligne.add_child(case_)
		D.place(case_, C.reach_rect(Rect2(14, milieu - 15, 34, 30)))
	else:
		_puce_role(ligne, Rect2(12, milieu - 15, 36, 30), role, "CapitainesMarque_" + id.validate_node_name())
	var cote := H_LIGNE - 8.0
	var visage: Control = load("res://ui/carnet_skin.gd").portrait_lazy(0, int(cote * C.density), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(visage)
	D.place(visage, Rect2(60, 4, cote, cote))
	var nom := Kit.nom(app, ligne, Rect2(x_nom, milieu - 16, x_colonnes - x_nom - 84.0, 32), PersonName.initial_and_surname(str(p.get("name", "—"))), id, "CapitainesNom_" + id.validate_node_name(), Charte.IVOIRE, 22)
	nom.tooltip_text = ""
	# Titulaire de la feuille du jour : petit point vert clair au bout du nom (le brassard se porte sur le terrain).
	if bool(c.get("xv", false)):
		var point := D.rect(ligne, Rect2(x_colonnes - 34.0, milieu - 6, 12, 12), Charte.VERT_CLAIR, Charte.RAYON_PILULE)
		point.name = "CapitainesXV_" + id.validate_node_name()
	for cle: String in places:
		var x: float = places[cle][0] + 8.0
		var l: float = places[cle][1] - 10.0
		match cle:
			"poste": D.text(ligne, x, base, Socle.primary_caption(p), 21, Charte.IVOIRE_2, 500, l, HORIZONTAL_ALIGNMENT_LEFT, true)
			"age": D.text(ligne, x, base, str(int(p.get("age", 0))) if p.get("age") != null else "—", 21, Charte.IVOIRE_2, 500, l, HORIZONTAL_ALIGNMENT_LEFT, true)
			"matchs": D.text(ligne, x, base, str(int(c.get("matchs", 0))), 21, Charte.IVOIRE_2, 500, l, HORIZONTAL_ALIGNMENT_LEFT, true)
			"trait":
				var trait_ := str(c.get("trait", ""))
				D.text(ligne, x, base, str(TRAITS.get(trait_, trait_)) if not trait_.is_empty() else "—", 21, Charte.IVOIRE, 500, l, HORIZONTAL_ALIGNMENT_LEFT, true)
			"rang":
				var r := str(c.get("hierarchie", "groupe"))
				if RANGS.has(r):
					var lr := R.largeur(str(RANGS[r]), 21, 700) + 22.0
					var pastille := D.rect(ligne, Rect2(x, milieu - 15, lr, 30), Charte.PANNEAU_3, Charte.RAYON_PETIT)
					D.text(pastille, lr / 2.0, 22, str(RANGS[r]), 21, Charte.IVOIRE if r != "jeune" else Charte.REPOS, 700, lr, HORIZONTAL_ALIGNMENT_CENTER)
				else: D.text(ligne, x, base, "—", 21, Charte.IVOIRE_3, 500, l, HORIZONTAL_ALIGNMENT_LEFT, true)
			"leadership", "teamwork":
				var q := qualite(p, cle)
				var texte := D.text(ligne, x, base, str(q.texte), 23, Echelle.couleur(q.valeur) if float(q.valeur) >= 0.0 else Charte.IVOIRE_3, 700, l)
				texte.name = "Capitaines_%s_%s" % [cle, id.validate_node_name()]
				texte.set_meta("fourchette", not bool(q.sur))
			"discipline": discipline_courte(ligne, x, base, int(c.get("penalites", 0)), bool(qualite(p, "leadership").sur), "CapitainesDiscipline_" + id.validate_node_name())

## Pastille de rôle : « C » en ivoire plein, « V » et numéros de suppléant sur panneau.
static func _puce_role(parent: Control, zone: Rect2, role: String, id: String) -> Panel:
	var plein := role == "C"
	var puce := D.rect(parent, zone, Charte.IVOIRE if plein else Charte.PANNEAU_3, Charte.RAYON_PETIT, Color.TRANSPARENT if plein else Color(Charte.CREME, .28))
	puce.name = id
	D.text(puce, zone.size.x / 2.0, zone.size.y / 2.0 + 8.0, role, 22, Charte.ENCRE if plein else Charte.IVOIRE, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	return puce

## Discipline d'une ligne : ▲ (moins de pénalités) / ▼ / = et l'écart en points de pour cent ; signe seul et pâle si le
## staff ne connaît pas le Leadership du joueur.
static func discipline_courte(parent: Control, x: float, base: float, penalites: int, sur: bool, id: String) -> void:
	# Nos pénalités avec lui au brassard : « −6 % » en vert, « +2 % » en rouge ; le signe seul, pâle, si le staff doute.
	var signe := "−" if penalites < 0 else "+" if penalites > 0 else "="
	var couleur: Color = Charte.GAIN if penalites < 0 else Charte.PERTE if penalites > 0 else Charte.IVOIRE_2
	if not sur: couleur = Color(couleur, .45)
	var texte := signe + ("%d %%" % absi(penalites) if sur and penalites != 0 else "")
	var label := D.text(parent, x, base, texte, 21, couleur, 700, 130)
	label.name = id
	label.set_meta("penalites", penalites)
	label.set_meta("sur", sur)

# ---------------------------------------------------------------- ordre du brassard

static func _ordre(parent: Control, app: Control, v: Dictionary, zone: Rect2) -> void:
	var fond := D.rect(parent, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	fond.name = "CapitainesOrdre"
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	var w := zone.size.x
	D.text(fond, 28, 50, "CAPITAINES", 32, Charte.IVOIRE, 800, 400).add_theme_font_override("font", Charte.TITRE_FICHE)
	var y := 76.0
	y = _titulaire(fond, app, v, "capitaine", "Capitaine", Rect2(16, y, w - 32, 112)) + 10.0
	y = _titulaire(fond, app, v, "vice", "Vice-capitaine", Rect2(16, y, w - 32, 112))
	y = _jauge(fond, app, v, Rect2(16, y + 6, w - 32, 78)) + 12.0
	var suppleants: Array = v.get("suppleants", [])
	D.text(fond, 28, y + 24, "SUPPLÉANTS", 22, Charte.IVOIRE_3, 700, 200)
	D.text(fond, 28 + _mesure("SUPPLÉANTS", 22) + 30.0, y + 24, "%d / %d" % [suppleants.size(), int(v.get("maxSuppleants", 8))], 22, Charte.IVOIRE_2, 700, 120).name = "CapitainesCompte"
	if not suppleants.is_empty(): D.text(fond, w - 16 - COTE_BOUTON - 24.0, y + 24, "LEADERSHIP", 21, Charte.IVOIRE_3, 700, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 40.0
	var modifiable := bool(v.get("modifiable", false))
	# Les huit emplacements sont toujours là : les libres attendent un joueur déposé ou coché.
	var places := maxi(int(v.get("maxSuppleants", 8)), suppleants.size())
	var pas := minf(H_SUPPLEANT, (zone.size.y - y - 16.0) / float(maxi(places, 1)))
	for i in places:
		var rangee := Rect2(16, y + i * pas, w - 32, pas - 6.0)
		if i < suppleants.size(): _suppleant(fond, app, v, i, rangee, modifiable)
		else: _place_libre(fond, app, v, i, rangee, modifiable)

## Capitaine ou vice : pastille, visage, nom, Leadership, liste « Changer ». Rend le bas de la carte.
static func _titulaire(fond: Control, app: Control, v: Dictionary, role: String, titre: String, zone: Rect2) -> float:
	var carte := D.rect(fond, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "CapitainesCarte_" + role
	var id := _id(v.get(role))
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	_glisser(app, v, carte, id, role, bool(v.get("modifiable", false)))
	var p := _joueur(app, id)
	var h := zone.size.y
	_puce_role(carte, Rect2(16, h / 2.0 - 22, 44, 44), "C" if role == "capitaine" else "V", "CapitainesRole_" + role)
	var x := 76.0
	if not p.is_empty():
		var cote := h - 24.0
		var visage: Control = load("res://ui/carnet_skin.gd").portrait(0, int(cote * C.density), p)
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(visage)
		D.place(visage, Rect2(x, 12, cote, cote))
		x += cote + 14.0
	var l_liste := 200.0
	var dy := (h - 112.0) / 2.0
	D.text(carte, x, dy + 36, titre.to_upper(), 21, Charte.IVOIRE_3, 700, zone.size.x - x - l_liste - 28.0)
	if p.is_empty():
		D.text(carte, x, dy + 76, "—", 28, Charte.IVOIRE_3, 700, 80).name = "CapitainesNomRole_" + role
	else:
		var nom := Kit.nom(app, carte, Rect2(x, dy + 44, zone.size.x - x - l_liste - 70.0, 36), PersonName.initial_and_surname(str(p.get("name", ""))), id, "CapitainesNomRole_" + role, Charte.IVOIRE, 26)
		nom.tooltip_text = ""
		var q := qualite(p, "leadership")
		var l_titre := _mesure("Leadership", 21) + 12.0
		D.text(carte, x, dy + 102, "Leadership", 21, Charte.IVOIRE_2, 500, l_titre, HORIZONTAL_ALIGNMENT_LEFT, true)
		D.text(carte, x + l_titre, dy + 102, str(q.texte), 23, Echelle.couleur(q.valeur) if float(q.valeur) >= 0.0 else Charte.IVOIRE_3, 700, 110).name = "CapitainesLeadership_" + role
		if _id(v.get("porteur")) == id: _ce_match(carte, x + _mesure(titre.to_upper(), 21) + 18.0, dy + 13.0)
	_liste_changer(carte, app, v, role, titre, id, Rect2(zone.size.x - l_liste - 16.0, h / 2.0 - 24, l_liste, 48))
	return zone.position.y + h

## Liste « Changer » : tout l'effectif, au Leadership.
static func _liste_changer(carte: Control, app: Control, v: Dictionary, role: String, titre: String, id: String, zone: Rect2) -> void:
	var liste := OptionButton.new()
	liste.name = "Capitaines_" + role
	liste.accessibility_name = "Changer le " + titre.to_lower()
	var ids: Array = [""]
	liste.add_item("—")
	var retenu := 0
	var lignes: Array = []
	for j: Variant in app.model.get("squad", []):
		if j is Dictionary and not _candidat(v, str(j.get("id", ""))).is_empty(): lignes.append([float(qualite(j, "leadership").valeur), str(j.get("name", "")), j])
	lignes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	for e: Array in lignes:
		var j: Dictionary = e[2]
		ids.append(str(j.get("id", "")))
		liste.add_item("%s · %s" % [PersonName.initial_and_surname(str(j.get("name", ""))), qualite(j, "leadership").texte])
		if str(j.get("id", "")) == id: retenu = ids.size() - 1
	liste.select(retenu)
	liste.fit_to_longest_item = false
	liste.clip_text = true
	liste.text = "Changer"
	Ferme.si(liste, not bool(v.get("modifiable", false)), Ferme.periode(app), "", Ferme.ECRAN)
	Kit.styler_liste(liste)
	liste.add_theme_font_size_override("font_size", C.font_px(21))
	liste.get_popup().add_theme_font_size_override("font_size", C.font_px(21))
	liste.get_popup().max_size = Vector2i(C.px(520), C.px(760))
	liste.item_selected.connect(func(index: int): _nommer(app, role, str(ids[index])))
	carte.add_child(liste)
	D.place(liste, zone)

## « CE MATCH » : celui qui portera le brassard avec la feuille du jour.
static func _ce_match(parent: Control, x: float, y: float) -> void:
	var l := R.largeur("CE MATCH", 21, 700) + 20.0
	var pastille := D.rect(parent, Rect2(x, y, l, 30), Charte.VOILE_VERT, Charte.RAYON_PETIT)
	pastille.name = "CapitainesCeMatch"
	D.text(pastille, l / 2.0, 22, "CE MATCH", 21, Charte.VERT_CLAIR, 700, l, HORIZONTAL_ALIGNMENT_CENTER)

## Jauge « Discipline » du porteur du jour : repère du neutre, curseur vers la droite quand nos pénalités baissent.
static func _jauge(fond: Control, app: Control, v: Dictionary, zone: Rect2) -> float:
	var bloc := Control.new()
	bloc.name = "CapitainesDiscipline"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(bloc)
	D.place(bloc, zone)
	var d: Variant = v.get("discipline")
	var w := zone.size.x
	D.text(bloc, 12, 30, "DISCIPLINE", 21, Charte.IVOIRE_3, 700, 200)
	var rail := Rect2(12, 50, w - 24, 12)
	D.rect(bloc, rail, Charte.PANNEAU_3, Charte.RAYON_PILULE)
	if not d is Dictionary:
		D.text(bloc, w - 12, 30, "—", 21, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		return zone.position.y + zone.size.y
	var mini := float(d.get("min", -8))
	var maxi_ := float(d.get("max", 4))
	var penalites := int(d.get("penalites", 0))
	var sur := bool(qualite(_joueur(app, _id(v.get("porteur"))), "leadership").sur)
	# Axe retourné : à gauche +4 % de pénalités (pire), à droite −8 % (mieux).
	var part := func(valeur: float) -> float: return (maxi_ - valeur) / (maxi_ - mini)
	var x_neutre: float = rail.position.x + rail.size.x * float(part.call(0.0))
	var x_curseur: float = rail.position.x + rail.size.x * float(part.call(float(penalites)))
	var couleur: Color = Charte.GAIN if penalites < 0 else Charte.PERTE if penalites > 0 else Charte.IVOIRE_2
	if not sur: couleur = Color(couleur, .45)
	if penalites != 0:
		var plein := D.rect(bloc, Rect2(minf(x_neutre, x_curseur), rail.position.y, absf(x_curseur - x_neutre), rail.size.y), couleur, Charte.RAYON_PILULE)
		plein.name = "CapitainesDisciplinePlein"
	D.rect(bloc, Rect2(x_neutre - 1.5, rail.position.y - 3, 3, rail.size.y + 6), Charte.IVOIRE_2)
	# Simple repère droit, pas un bouton : la jauge se lit, elle ne se règle pas.
	var curseur := D.rect(bloc, Rect2(x_curseur - 2, rail.position.y - 6, 4, rail.size.y + 12), Charte.IVOIRE if sur else Charte.IVOIRE_3)
	curseur.name = "CapitainesDisciplineCurseur"
	curseur.set_meta("penalites", penalites)
	var signe := "−" if penalites < 0 else "+" if penalites > 0 else "="
	var texte := "Pénalités " + signe + ("%d %%" % absi(penalites) if sur and penalites != 0 else "")
	var valeur := D.text(bloc, w - 12, 30, texte, 21, couleur, 700, 320, HORIZONTAL_ALIGNMENT_RIGHT)
	valeur.name = "CapitainesDisciplineValeur"
	valeur.set_meta("sur", sur)
	return zone.position.y + zone.size.y

static func _petit(parent: Control, zone: Rect2, glyphe: String, action: Callable, id: String, nom: String, verrou: String, bout: bool = false) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.text = glyphe
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = nom
	C.style_bouton_contour(bouton, 21)
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for etat: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := bouton.get_theme_stylebox(etat).duplicate() as StyleBoxFlat
		if style == null: continue
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.set_corner_radius_all(maxi(2, C.px(Charte.RAYON_PETIT)))
		bouton.add_theme_stylebox_override(etat, style)
	Ferme.si(bouton, not verrou.is_empty(), verrou, "", Ferme.ECRAN)
	# Première ligne « ▲ » et dernière « ▼ » : bout de liste, les rangs numérotés le montrent.
	bouton.disabled = bouton.disabled or bout
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton

static func _suppleant(fond: Control, app: Control, v: Dictionary, i: int, zone: Rect2, modifiable: bool) -> void:
	var suppleants: Array = v.get("suppleants", [])
	var id := str(suppleants[i])
	var p := _joueur(app, id)
	var ligne := D.rect(fond, zone, Charte.PANNEAU_2 if i % 2 == 0 else Charte.PANNEAU, Charte.RAYON_PETIT)
	ligne.name = "CapitainesSuppleant_%d" % i
	ligne.set_meta("player_id", id)
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := zone.size.y
	var cote := minf(44.0, h - 6.0)
	ligne.mouse_default_cursor_shape = Control.CURSOR_DRAG if modifiable else Control.CURSOR_ARROW
	_glisser(app, v, ligne, id, "suppleant:%d" % i, modifiable)
	_puce_role(ligne, Rect2(12, h / 2.0 - 15, 36, 30), str(i + 1), "CapitainesRang_%d" % i)
	var verrou := "" if modifiable else Ferme.periode(app)
	var echanger := func(a: int, b: int, focus: String):
		var liste := suppleants.duplicate()
		var t: Variant = liste[a]
		liste[a] = liste[b]
		liste[b] = t
		_suppleants(app, liste, focus)
	var b := minf(COTE_BOUTON, h - 6.0)
	_petit(ligne, Rect2(58, (h - b) / 2.0, b, b), "▲", echanger.bind(i, i - 1, "CapitainesMonter_%d" % maxi(i - 1, 0)), "CapitainesMonter_%d" % i, "Monter", verrou, i == 0)
	_petit(ligne, Rect2(58 + b + 12, (h - b) / 2.0, b, b), "▼", echanger.bind(i, i + 1, "CapitainesDescendre_%d" % mini(i + 1, suppleants.size() - 1)), "CapitainesDescendre_%d" % i, "Descendre", verrou, i >= suppleants.size() - 1)
	var x := 58 + 2 * b + 26.0
	var visage: Control = load("res://ui/carnet_skin.gd").portrait(0, int(cote * C.density), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(visage)
	D.place(visage, Rect2(x, (h - cote) / 2.0, cote, cote))
	x += cote + 12.0
	var q := qualite(p, "leadership")
	var l_valeur := 84.0
	var fin := zone.size.x - b - 14.0
	var nom := Kit.nom(app, ligne, Rect2(x, h / 2.0 - 16, fin - l_valeur - 12.0 - x, 32), PersonName.initial_and_surname(str(p.get("name", "—"))), id, "CapitainesSuppleantNom_%d" % i, Charte.IVOIRE, 22)
	nom.tooltip_text = ""
	D.text(ligne, fin - 10.0, h / 2.0 + 8, str(q.texte), 23, Echelle.couleur(q.valeur) if float(q.valeur) >= 0.0 else Charte.IVOIRE_3, 700, l_valeur, HORIZONTAL_ALIGNMENT_RIGHT)
	_petit(ligne, Rect2(zone.size.x - b - 8.0, (h - b) / 2.0, b, b), "✕", func():
		var liste := suppleants.duplicate()
		liste.remove_at(i)
		_suppleants(app, liste, "CapitainesAjouter"), "CapitainesRetirer_%d" % i, "Retirer des suppléants", verrou)

## Largeur d'un texte courant en unités du gabarit, plancher de 12 px réels compris (1280 × 720).
static func _mesure(texte: String, taille: int) -> float:
	return Charte.texte_moyen().get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(taille))).x / C.density

## Emplacement libre de suppléant : numéro pâle et cadre en creux ; reçoit un joueur déposé.
static func _place_libre(fond: Control, app: Control, v: Dictionary, i: int, zone: Rect2, modifiable: bool) -> void:
	var ligne := D.rect(fond, zone, Color(Charte.PANNEAU_2, .35), Charte.RAYON_PETIT, Color(Charte.CREME, .14))
	ligne.name = "CapitainesPlace_%d" % i
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	_glisser(app, v, ligne, "", "suppleant:%d" % i, modifiable)
	var h := zone.size.y
	var puce := D.rect(ligne, Rect2(12, h / 2.0 - 15, 36, 30), Color.TRANSPARENT, Charte.RAYON_PETIT, Color(Charte.CREME, .18))
	D.text(puce, 18, 23, str(i + 1), 22, Charte.IVOIRE_3, 800, 36, HORIZONTAL_ALIGNMENT_CENTER)

## Case à cocher nette : cadre ivoire vide, ou carré ivoire plein avec une coche sombre.
static func _case_nette(case_: CheckBox) -> void:
	var cote := maxi(16, C.px(30))
	var vide := _image_case(cote, false, 1.0)
	var pleine := _image_case(cote, true, 1.0)
	case_.add_theme_icon_override("unchecked", vide)
	case_.add_theme_icon_override("checked", pleine)
	case_.add_theme_icon_override("unchecked_disabled", _image_case(cote, false, .4))
	case_.add_theme_icon_override("checked_disabled", _image_case(cote, true, .4))

static var _cases := {}
static func _image_case(cote: int, coche: bool, alpha: float) -> ImageTexture:
	var cle := "%d|%s|%s" % [cote, coche, alpha]
	if _cases.has(cle): return _cases[cle]
	var image := Image.create(cote, cote, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var epais := maxi(2, roundi(cote / 9.0))
	var ivoire := Color(Charte.IVOIRE, alpha)
	var bord := Color(Charte.IVOIRE_2, alpha)
	for x in cote:
		for y in cote:
			var au_bord := x < epais or y < epais or x >= cote - epais or y >= cote - epais
			if coche: image.set_pixel(x, y, ivoire)
			elif au_bord: image.set_pixel(x, y, bord)
	if coche:
		# Coche : deux segments épais, en encre sur l'ivoire.
		var points := [Vector2(.22, .52), Vector2(.42, .72), Vector2(.78, .28)]
		for k in 2:
			var a: Vector2 = points[k] * float(cote)
			var b: Vector2 = points[k + 1] * float(cote)
			var pas := int(a.distance_to(b) * 2.0) + 1
			for t in pas + 1:
				var p := a.lerp(b, float(t) / float(pas))
				for dx in range(-epais, epais + 1):
					for dy in range(-epais, epais + 1):
						if dx * dx + dy * dy > epais * epais: continue
						var px := int(p.x) + dx
						var py := int(p.y) + dy
						if px >= 0 and py >= 0 and px < cote and py < cote: image.set_pixel(px, py, Color(Charte.ENCRE, alpha))
	var texture := ImageTexture.create_from_image(image)
	_cases[cle] = texture
	return texture

# ---------------------------------------------------------------- cliqué-déposé

## Un joueur se prend sur sa ligne du tableau, sur la carte du capitaine ou du vice, sur une ligne de suppléant, et se
## dépose sur une carte (il prend le rôle), sur un suppléant ou un emplacement libre (il s'y range, les autres se
## décalent), ou sur le tableau (il quitte l'ordre du brassard). `cible` : "capitaine", "vice", "suppleant:<rang>", "effectif".
static func _glisser(app: Control, v: Dictionary, controle: Control, id: String, cible: String, modifiable: bool) -> void:
	var prendre := Callable()
	if modifiable and not id.is_empty():
		prendre = func(_ou: Vector2) -> Variant:
			var p := _joueur(app, id)
			var apercu := Label.new()
			apercu.text = "  %s  " % PersonName.initial_and_surname(str(p.get("name", "")))
			apercu.add_theme_font_override("font", C.font(700))
			apercu.add_theme_font_size_override("font_size", C.font_px(22))
			apercu.add_theme_color_override("font_color", Charte.ENCRE)
			# Ivoire, jamais doré : « Continuer » garde le seul aplat doré de l'écran.
			apercu.add_theme_stylebox_override("normal", C.box(Charte.IVOIRE, Color.TRANSPARENT, 99, 8))
			controle.set_drag_preview(apercu)
			return {"brassard": id}
	var accepte := func(_ou: Vector2, data: Variant) -> bool: return modifiable and depot_permis(v, cible, data)
	var poser := func(_ou: Vector2, data: Variant) -> void:
		if modifiable and depot_permis(v, cible, data): deposer(app, cible, str(data.brassard))
	controle.set_drag_forwarding(prendre, accepte, poser)

static func depot_permis(v: Dictionary, cible: String, data: Variant) -> bool:
	if not (data is Dictionary and data.has("brassard")): return false
	var id := str(data.brassard)
	var role := marque(v, id)
	match cible:
		"capitaine": return role != "C"
		"vice": return role != "V"
		"effectif": return not role.is_empty()
	if role == "C" or role == "V": return false
	var suppleants: Array = v.get("suppleants", [])
	var rang := int(cible.get_slice(":", 1))
	if role.is_empty(): return suppleants.size() < int(v.get("maxSuppleants", 8))
	# Déjà suppléant : pas sur lui-même, ni sur un emplacement libre s'il est déjà le dernier.
	return mini(rang, suppleants.size() - 1) != suppleants.find(id)

static func deposer(app: Control, cible: String, id: String) -> void:
	var v := Brassard.vue(app.model)
	if v.is_empty() or not bool(v.get("modifiable", false)) or not depot_permis(v, cible, {"brassard": id}): return
	var role := marque(v, id)
	if cible == "capitaine" or cible == "vice":
		_nommer(app, cible, id)
		return
	var liste: Array = (v.get("suppleants", []) as Array).duplicate()
	if cible == "effectif":
		if role == "C": _nommer(app, "capitaine", "")
		elif role == "V": _nommer(app, "vice", "")
		else:
			liste.erase(id)
			_suppleants(app, liste, "CapitainesAjouter")
		return
	var rang := mini(int(cible.get_slice(":", 1)), liste.size() - (0 if role.is_empty() else 1))
	liste.erase(id)
	liste.insert(clampi(rang, 0, liste.size()), id)
	_suppleants(app, liste, "CapitainesMonter_%d" % clampi(rang, 0, liste.size() - 1))
