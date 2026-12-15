extends "res://ui/immersive08/office_rangee_basse.gd"
## Bureau « C2 Grand terrain » (choix de Léo du 08/12/2026, avec l'image de fond) : socle commun aux quatre colonnes.
## Le Bureau ne fait rien sur place : chaque élément mène à son écran (joueur, lettre, club, match, jour, service).
## Ici : couleurs, corps avec plancher, panneau à titre, ligne cliquable, ouvertures, et la lecture des données du jeu
## (rien d'inventé : donnée absente = bloc absent ou « – »).
## Chaîne : rangée du bas ← ce socle ← colonne de gauche ← terrain ← colonnes de droite ← office_canvas.gd.

## Accent des portes et du survol du terrain (maquette C2) ; rouge, orange, vert seulement quand ils informent.
const Visuels = preload("res://ui/contextual/training_visuels.gd")
## Seuil de condition de la Composition (training_visuels.couleur_condition) : vert dès 75 %, orange dès 60 %, rouge dessous.
const CONDITION_BONNE := 75.0
const ACCENT := Color("9dc3e6")
const ROUGE := Charte.PERTE
const ORANGE := Charte.INTENSIF
const VERT := Charte.V
## Panneaux un peu transparents : la photo du Bureau (shell.fond_ecran) se voit entre et sous les blocs.
const PANNEAU_BUREAU := Color(0.043, 0.082, 0.09, 0.84)
const TIRET := "–"
const JOURS_COURTS_MIN := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const JOURS_LETTRE := ["D", "L", "M", "M", "J", "V", "S"]
const JOURS_LONGS := ["DIMANCHE", "LUNDI", "MARDI", "MERCREDI", "JEUDI", "VENDREDI", "SAMEDI"]
const MOIS_MIN := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

# ---------------------------------------------------------------------------------------------------------
# Corps et mesures (unités du gabarit 2560 × 1440 ; plancher de 12 px réels posé par office_canvas._composer)
# ---------------------------------------------------------------------------------------------------------

## Corps réellement affiché (unités) : jamais sous le plancher.
static func fz(u: float) -> float:
	return maxf(u, corps_min())

## Hauteur d'une ligne de texte (unités) au corps `u`.
static func lh(u: float, poids: int = 700) -> float:
	return C.font(poids).get_height(maxi(C.plancher, C.px(u))) / C.density

## Ascendante (unités) : pour poser une ligne de base sous un haut donné.
static func asc(u: float, poids: int = 700) -> float:
	return C.font(poids).get_ascent(maxi(C.plancher, C.px(u))) / C.density

## Largeur (unités) d'un texte au corps `u`.
static func lw(texte: String, u: float, poids: int = 700) -> float:
	return C.font(poids).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(u))).x / C.density

## Pas d'une ligne cliquable : au moins `design`, le texte et 24 px réels.
static func pas(design: float, u: float, lignes: int = 1) -> float:
	return atteinte(maxf(design, lh(u) * lignes + 8.0))

## Texte posé (ligne de base), transparent à la souris, réduit jusqu'au plancher s'il dépasse sa largeur.
static func _t(parent: Control, x: float, base: float, texte: String, u: float, couleur: Color = Charte.IVOIRE, poids: int = 700, largeur: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := D.text(parent, x, base, texte, roundi(u), couleur, poids, largeur, align)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if largeur > 0.0: _ajuste_texte(label, largeur, 1)
	return label

## Hauteur d'en-tête d'un bloc (titre + filet).
static func tete_h() -> float:
	return maxf(50.0, lh(24, 800) + 18.0)

# ---------------------------------------------------------------------------------------------------------
# Panneau à titre, porte du titre, ligne cliquable
# ---------------------------------------------------------------------------------------------------------

## Bloc : panneau voilé, titre en capitales italiques, porte « Écran → » à droite, pastille après le titre.
static func _bloc(page: Control, rectangle: Rect2, titre: String, id: String, porte: String = "", action: Callable = Callable(), pastille: String = "", teinte: Color = ROUGE) -> Panel:
	var card := Panel.new()
	card.name = id
	card.add_theme_stylebox_override("panel", Charte.style_panneau(PANNEAU_BUREAU, maxi(3, C.px(20)), 0))
	page.add_child(card)
	D.place(card, rectangle)
	# Pas de clip_contents : un panneau qui rogne son contenu rogne aussi sa propre ombre (charte, ombre des jetons) ; le contenu
	# de chaque bloc est dimensionné à la carte (suite godot-bureau-c2 : aucun texte coupé ni hors de sa carte).
	var w := rectangle.size.x
	var base := (tete_h() - 6.0) / 2.0 + asc(24, 800) * .5
	var droite := w - 14.0
	if not porte.is_empty() and action.is_valid():
		var lien := _lien(card, droite, maxf(0.0, (tete_h() - 6.0) / 2.0 - maxf(32, C.reach(32)) / 2.0), porte + " →", action, id + "Porte", 18, true)
		lien.add_theme_color_override("font_color", ACCENT)
		lien.accessibility_name = porte
		droite = lien.position.x / C.density - 8.0
	var label := _ex(D.text(card, 18, base, titre.to_upper(), 24, Charte.IVOIRE, 800, maxf(40.0, droite - 18.0)))
	label.name = "CardTitle"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ajuste_texte(label, maxf(40.0, droite - 18.0), 1)
	if not pastille.is_empty():
		var x := 18.0 + label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x / C.density + 12.0
		if x + R.largeur(pastille, 15) + 26.0 < droite: R.pastille(card, x, base - 2.0, pastille, teinte, "", id + "Pastille", 15)
	D.line(card, Vector2(14, tete_h() - 6.0), Vector2(w - 14, tete_h() - 6.0), Color(Charte.FILET, .9))
	return card

## Ligne entière cliquable (survol : la ligne s'allume) ; le dessin se pose ensuite sur la carte.
static func _ligne(card: Control, rectangle: Rect2, action: Callable, id: String, aide: String) -> Button:
	var bouton := _zone(card, _cible_24(rectangle), "", action, id, 18)
	bouton.tooltip_text = aide
	bouton.accessibility_name = aide
	return bouton

# ---------------------------------------------------------------------------------------------------------
# Ouvertures (rien ne change la partie : on navigue)
# ---------------------------------------------------------------------------------------------------------

static func _nav(app: Control) -> Node:
	var nav: Variant = app.get("navigation_controller")
	return nav if nav is Node and is_instance_valid(nav) else null

## Ouvre une entité du jeu (joueur, club, date, match) ; sinon l'écran de secours.
static func ouvrir(app: Control, cible: Dictionary, secours: String = "") -> void:
	var nav := _nav(app)
	if nav != null and not cible.is_empty() and nav.entity_available(cible) and (nav.open_entity(cible) or nav.en_attente(cible)): return
	if not secours.is_empty(): app._navigate(secours)

static func ouvrir_joueur(app: Control, id: String) -> void:
	ouvrir(app, {"kind": "player", "id": id}, "Effectif")

static func ouvrir_club(app: Control, club: Dictionary) -> void:
	Office.open_club_row(app, club)

static func ouvrir_match(app: Control, fixture: Dictionary) -> void:
	var cible := Office.score_reading_target(app, fixture) if bool(fixture.get("played", false)) else {}
	if cible.is_empty(): cible = Office.date_reading_target(app, fixture)
	ouvrir(app, cible, "Calendrier")

static func ouvrir_entrainement(app: Control) -> void:
	load("res://ui/immersive08/shell.gd").open_training(app)

# ---------------------------------------------------------------------------------------------------------
# Données du jeu
# ---------------------------------------------------------------------------------------------------------

static func _num(v: Variant) -> bool:
	return v is int or v is float

## Note de saison (moyenne des notes de match du moteur), null sans match noté.
## Même note que la colonne « Forme » de la Composition (une seule note par joueur à l'écran).
static func note_forme(model: Dictionary, id: String) -> Variant:
	return NotesMatch.forme_moyenne(model, id)

static func texte_note(v: Variant) -> String:
	return TIRET if v == null else ("%.1f" % float(v)).replace(".", ",")

## « blesse » (indisponible : blessé, suspendu, en sélection), « fatigue » (condition sous le vert de la Composition), sinon « ».
static func etat_joueur(p: Dictionary) -> String:
	if p.is_empty(): return ""
	if not U.indisponibilite(p).is_empty(): return "blesse"
	if _num(p.get("condition")) and float(p.condition) < CONDITION_BONNE: return "fatigue"
	return ""

## Prochain match du club : l'amical quand il passe avant la rencontre officielle (les amicaux ne sont pas dans
## model.calendar), sinon la prochaine rencontre officielle.
static func prochain_match(model: Dictionary) -> Dictionary:
	var amical := Amicaux.prochain(model)
	return amical if not amical.is_empty() else P.next_fixture(model)

## Adversaire de la rencontre : pour une sélection, l'équipe d'en face de la nation dirigée ; sinon celle du club.
static func adversaire_de(model: Dictionary, f: Dictionary) -> Dictionary:
	if Amicaux.selection(f): return f.get("home", {}) if Amicaux.cote_nous(model, f) == 1 else f.get("away", {})
	return Office.fixture_opponent(model, f)

## Identifiant de « notre » équipe dans la rencontre : la nation dirigée pour une sélection, sinon le club.
static func notre_id(model: Dictionary, f: Dictionary) -> Variant:
	if Amicaux.selection(f): return (f.get("away", {}) if Amicaux.cote_nous(model, f) == 1 else f.get("home", {})).get("id")
	return model.get("club", {}).get("id")

static func est_amical(model: Dictionary, f: Dictionary) -> bool:
	return str(f.get("competitionId", "")) == "amical" or (not f.is_empty() and f == Amicaux.prochain(model))

## Couleur de la condition, celle de la Composition.
static func couleur_condition(p: Dictionary) -> Color:
	return Visuels.couleur_condition(float(p.condition)) if _num(p.get("condition")) else Charte.IVOIRE_2

static func couleur_etat(etat: String) -> Color:
	return ROUGE if etat == "blesse" else ORANGE if etat == "fatigue" else Charte.IVOIRE

## Libellé court d'indisponibilité : « ✚ 3 sem. », « Suspendu », « Sélection ».
static func absence(p: Dictionary) -> String:
	match U.indisponibilite(p):
		"blesse":
			var s := int(ceilf(float(p.get("injury", 0))))
			return "✚ %d sem." % s if s > 0 else "✚"
		"suspendu": return "Suspendu"
		"selection": return "Sélection"
	return ""

static func condition(p: Dictionary) -> String:
	# Même arrondi que la Composition, la fiche et l'infirmerie médicale (roundi) : 74,6 se lit « 75 % » partout.
	return "%d %%" % roundi(float(p.condition)) if _num(p.get("condition")) else TIRET

## Modèle de la feuille du jour : celui du club, ou, quand la rencontre du jour est la sélection, sa feuille à la forme
## du club (tactics_nation.modele, même règle que l'avant-match : match_avant_socle._modele_du_jour).
static func feuille_du_jour(app: Control) -> Dictionary:
	if not Amicaux.selection(app.model.get("next")): return app.model
	var Nation: Script = load("res://ui/immersive08/tactics_nation.gd")
	if load("res://ui/national_sheet.gd").slots(Nation.international(app)).size() < 23: return app.model
	return Nation.modele(app)

## Feuille de match : 23 places {numero, joueur} (joueur vide si la place l'est), de la sélection du moteur.
static func feuille(model: Dictionary) -> Array:
	var places: Array = []
	var slots: Variant = model.get("selection", {}).get("slots") if model.get("selection") is Dictionary else null
	if slots is Array and not slots.is_empty():
		for s: Variant in slots:
			if not s is Dictionary: continue
			var slot := int(s.get("slot", -1))
			if slot < 0 or slot > 22: continue
			# Numéro de feuille : 1 à 15 pour les titulaires, 16 à 23 pour le banc (le poste suit la place).
			places.append({"slot": slot, "numero": slot + 1, "joueur": P.player(model, str(s.get("playerId", ""))) if s.get("playerId") != null else {}})
		places.sort_custom(func(a: Dictionary, b: Dictionary): return a.slot < b.slot)
		return places
	var ids: Array = model.get("lineup", []) if model.get("lineup") is Array else []
	var reserves: Array = model.get("reserves", []) if model.get("reserves") is Array else []
	for i in ids.size(): places.append({"slot": i, "numero": i + 1, "joueur": P.player(model, str(ids[i]))})
	for i in reserves.size(): places.append({"slot": 15 + i, "numero": 16 + i, "joueur": P.player(model, str(reserves[i]))})
	return places

## Messages essentiels : d'abord ceux qui attendent une réponse, puis les plus récents (ordre de la Réception).
static func messages_essentiels(app: Control) -> Dictionary:
	var reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	var lettres: Array = reception.display_order(app) if reception != null and not app.model.is_empty() and app.get("Immersive") != null else []
	var Reading: Script = load("res://ui/immersive08/reception_reading.gd")
	var a_faire: Array = []
	var autres: Array = []
	for m: Dictionary in lettres:
		if Reading.status(m, app.model).key == "todo": a_faire.append(m)
		else: autres.append(m)
	return {"a_faire": a_faire, "liste": a_faire + autres}

## Date ISO → [année, mois, jour] (vide si illisible).
static func _ymd(iso: String) -> Array:
	if iso.length() < 10: return []
	var p := iso.substr(0, 10).split("-")
	if p.size() != 3 or not p[0].is_valid_int() or not p[1].is_valid_int() or not p[2].is_valid_int(): return []
	return [int(p[0]), int(p[1]), int(p[2])]

static func jour_semaine(iso: String) -> int:
	var d := _ymd(iso)
	if d.is_empty(): return -1
	return Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict({"year": d[0], "month": d[1], "day": d[2], "hour": 12})).weekday

static func decaler(iso: String, jours: int) -> String:
	var d := _ymd(iso)
	if d.is_empty(): return ""
	var t := Time.get_unix_time_from_datetime_dict({"year": d[0], "month": d[1], "day": d[2], "hour": 12}) + jours * 86400
	return Time.get_date_string_from_unix_time(t)

## « 26/09 »
static func date_breve(iso: String) -> String:
	var d := _ymd(iso)
	return "%02d/%02d" % [d[2], d[1]] if not d.is_empty() else TIRET

static func aujourdhui(model: Dictionary) -> String:
	var t := str(model.get("meta", {}).get("calendarToday", ""))
	if t.length() < 10 and model.get("calendarPlanning") is Dictionary: t = str(model.calendarPlanning.get("today", ""))
	return t

## Lignes du classement de notre ligue.
static func lignes_ligue(model: Dictionary) -> Array:
	return _lignes_ligue(model)
