extends RefCounted
## Onglet « Rapport » de la fiche d'un club (maquette A « Terrain et bandes », choix de Léo du 08/12/2026) : bandeau
## compact (classement, forme, réputation, effectif, prochain match), onglets et actions, leur XV en maillots sur le
## terrain (couleur = titularisations), bandes d'où partent les essais marqués / encaissés et essais par tranche de
## 10 minutes. Données : `club_sheet` (club-sheet.cjs `rapport`), rien n'est calculé ni inventé ici ; calculs et petites
## fenêtres communs avec la Préparation : preparation_adversaire.gd.
## `fiche` : la page de club_sheet_canvas.gd (données, actions, liens) ; `page` : canevas de Préparation caché, pour ses
## aides de dessin (aucun écran de Préparation n'est bâti, aucune commande envoyée). Gabarit 2248 × 1240.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const Club = preload("res://ui/club_views.gd")
const Calc = preload("res://ui/immersive08/preparation_adversaire.gd")

const HAUT_ENTETE := 132.0
const Y_ONGLETS := 148.0
const Y_CORPS := 224.0
const HAUT_CORPS := 1016.0
const LARGEUR_XV := 768.0
const X_DROITE := 790.0
const LARGEUR_DROITE := 1458.0
const HAUT_ZONES := 556.0
## Terrain vertical (l'équipe attaque vers le haut) : centre du rond de chaque maillot, en parts du terrain.
const PLACES := {1: Vector2(.17, .068), 2: Vector2(.5, .068), 3: Vector2(.83, .068), 4: Vector2(.32, .18), 5: Vector2(.68, .18),
	6: Vector2(.13, .285), 7: Vector2(.87, .285), 8: Vector2(.5, .31), 9: Vector2(.5, .425), 10: Vector2(.3, .53),
	12: Vector2(.44, .632), 13: Vector2(.66, .74), 11: Vector2(.13, .745), 14: Vector2(.87, .625), 15: Vector2(.5, .878)}
const ROND := 50.0
const PLAQUE := Vector2(176, 32)
const JOURS := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

static func construire(fiche: Control) -> void:
	_entete(fiche)
	_onglets(fiche)
	var zone := Control.new()
	zone.name = "ClubSheetWorkspace"
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	fiche.add_child(zone)
	D.place(zone, Rect2(0, Y_CORPS, 2248, HAUT_CORPS))
	fiche.workspace = zone
	var page: Control = load("res://ui/immersive08/preparation_canvas.gd").new()
	page.name = "RapportAdverseOutils"
	page.app = fiche.app
	page.visible = false
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.set_process_unhandled_key_input(false)
	# Le contexte de match de la Préparation n'est jamais lié ici (pas de commande de match depuis une fiche).
	if is_instance_valid(page.match_context): page.match_context.free()
	zone.add_child(page)
	var etat := Calc._etat(page, fiche, fiche.club_id, fiche.data)
	etat.fiche = fiche
	var rapport: Dictionary = etat.rapport
	etat.joues = int(rapport.get("matches", 0))
	etat.detailles = int(rapport.get("detailed", 0))
	_xv(etat, zone)
	_zones(etat, zone)
	_temps(etat, zone)

# ---- Bandeau -----------------------------------------------------------------------------------

static func _entete(fiche: Control) -> void:
	var data: Dictionary = fiche.data
	var identite: Dictionary = fiche._identity(fiche.club_id)
	var couleur := Color(str(G.identity(identite).get("color", data.get("color", "#2d6a4f"))))
	var hero := D.panel(fiche, Rect2(0, 0, 2248, HAUT_ENTETE), "", "", "", "ClubSheetHero")
	hero.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var degrade := Gradient.new()
	degrade.set_color(0, Color(couleur, .55))
	degrade.set_color(1, Color(couleur, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.width = 256
	texture.height = 4
	var fond := TextureRect.new()
	fond.name = "ClubColour"
	fond.texture = texture
	fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(fond)
	D.place(fond, Rect2(0, 0, 1300, HAUT_ENTETE))
	var blason := G.crest(identite, C.px(96))
	blason.name = "ClubSheetCrest"
	hero.add_child(blason)
	D.place(blason, Rect2(30, 18, 96, 96))
	var x := _reperes(fiche, hero)
	var place_nom := x - 190.0
	var titre := D.text(hero, 154, 68, str(data.get("name", G.club_name(identite))).to_upper(), 52, Charte.IVOIRE, 800, place_nom)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "ClubSheetName"
	var position := 154.0
	var ligue_id := str(data.get("leagueId", "")) if data.get("leagueId") != null else ""
	var ligue := str(data.get("leagueName", "")) if data.get("leagueName") != null else ""
	if ligue.is_empty() and not ligue_id.is_empty(): ligue = Club.competition_name(ligue_id, fiche.app.model)
	if not ligue.is_empty():
		var large := minf(R.largeur(ligue, 23) + 14.0, place_nom * .6)
		var lien := Link.name_link(fiche.app, hero, Rect2(position - 4, 82, large, 36), "competition", ligue_id, ligue, 23, Charte.IVOIRE, "ClubSheetLeague")
		lien.tooltip_text = "Ouvrir le classement · " + ligue
		position += large + 4.0
	var lieu: Array[String] = []
	var stade := str(data.get("stadium", "")) if data.get("stadium") != null else ""
	if not stade.is_empty(): lieu.append(stade)
	var places: Variant = data.get("capacity")
	if places is float or places is int: lieu.append("%s places" % fiche._thousands(places))
	if not lieu.is_empty() and x - position > 120.0:
		D.text(hero, position, 108, ("·  " if position > 154.0 else "") + ", ".join(lieu), 23, Charte.IVOIRE_2, 600, x - position - 24.0).name = "ClubSheetVenue"

## Repères de droite, posés de droite à gauche ; renvoie le bord gauche du premier.
static func _reperes(fiche: Control, hero: Control) -> float:
	var data: Dictionary = fiche.data
	var table: Dictionary = data.get("table", {})
	var x := 2224.0
	# Prochain match (ou match en cours quand la fiche vient du direct).
	var direct: Dictionary = fiche._match_en_cours()
	var suivant: Variant = data.get("next")
	var texte := "—"
	var adversaire := -1
	var titre := "PROCHAIN MATCH"
	if not direct.is_empty():
		titre = "MATCH EN COURS"
		var marque: Array = direct.get("score", [0, 0])
		texte = "%d′ · %d – %d" % [int(direct.get("minute", 0)), int(marque[0]), int(marque[1])]
	elif suivant is Dictionary:
		adversaire = int(suivant.get("opponent", -1))
		var nom := "contre nous" if adversaire == int(fiche.app.model.get("club", {}).get("id", -2)) else G.club_name(fiche._identity(adversaire))
		texte = "%s · %s" % [Calc._couper(nom, 30, 330), _quand(fiche.app, suivant)]
	var large := maxf(R.largeur(texte, 30), R.largeur(titre, 18)) + 10.0
	x -= large
	D.text(hero, x, 46, titre, 18, Charte.IVOIRE_3, 700, large)
	var valeur := D.text(hero, x, 94, texte, 30, Charte.DORE, 800, large)
	valeur.name = "ClubSheetNextMatch"
	# Un clic ouvre la préparation (c'est notre prochain match) ou la fiche de leur adversaire.
	var action := Callable()
	var aide := ""
	if _prochain_contre_eux(fiche):
		action = _preparer.bind(fiche)
		aide = "Préparer le match"
	elif adversaire >= 0 and Link.available(fiche.app, "club", adversaire):
		action = func(): fiche.app.navigation_controller.open_entity({"kind":"club", "id":str(adversaire)})
		aide = "Ouvrir · " + G.club_name(fiche._identity(adversaire))
	if action.is_valid(): _lien_repere(hero, Rect2(x - 8, 24, large + 16, 90), action, "ClubSheetNextMatchLink", aide)
	# Effectif : un clic ouvre l'onglet.
	var effectif := str(int(data.get("squadSize", 0)))
	var age := "%s ans" % fiche._decimal(data.get("averageAge"))
	x = _repere(hero, x, "EFFECTIF", effectif, age, Charte.IVOIRE, "ClubSheetSquadFigure")
	_lien_repere(hero, Rect2(x - 8, 24, R.largeur(effectif, 38) + R.largeur(age, 20) + 30, 90), fiche._select.bind(1), "ClubSheetSquadLink", "Effectif")
	var reputation: Variant = data.get("reputation")
	var mot := "—"
	if reputation is float or reputation is int: mot = str(fiche._reputation_text()).get_slice(" · ", 1)
	x = _repere(hero, x, "RÉPUTATION", mot, str(int(reputation)) if reputation is float or reputation is int else "", Charte.DORE, "ClubSheetReputation")
	var forme: Array = table.get("form", []) if table.get("form") is Array else []
	var large_forme := maxf(R.largeur("FORME", 18) + 10.0, forme.size() * 42.0 - 8.0 if not forme.is_empty() else 30.0)
	x -= large_forme + 44.0
	D.text(hero, x, 46, "FORME", 18, Charte.IVOIRE_3, 700, large_forme)
	if forme.is_empty(): D.text(hero, x, 94, "—", 30, Charte.IVOIRE_3, 800, 30)
	else: fiche._form(hero, Vector2(x, 64), forme, 34)
	var points := "%s pts · %s J" % [G.n(table.get("points", 0)), G.n(table.get("played", 0))]
	x = _repere(hero, x, "CLASSEMENT", fiche._rank_text(), points, Charte.IVOIRE, "ClubSheetRank")
	return x

## Un repère « titre / gros chiffre + précision » posé à gauche de `droite` ; renvoie son bord gauche.
static func _repere(hero: Control, droite: float, titre: String, valeur: String, precision: String, couleur: Color, id: String) -> float:
	var large_valeur := R.largeur(valeur, 38, 800) + 4.0
	var large_precision := R.largeur(precision, 20) + 4.0 if not precision.is_empty() else 0.0
	var large := maxf(large_valeur + (large_precision + 10.0 if large_precision > 0 else 0.0), R.largeur(titre, 18) + 4.0)
	var x := droite - large - 44.0
	D.text(hero, x, 46, titre, 18, Charte.IVOIRE_3, 700, large)
	D.text(hero, x, 94, valeur, 38, couleur, 800, large_valeur).name = id
	if large_precision > 0: D.text(hero, x + large_valeur + 10.0, 94, precision, 20, Charte.IVOIRE_2, 600, large_precision)
	return x

static func _lien_repere(hero: Control, zone: Rect2, action: Callable, id: String, aide: String) -> void:
	var cible := Control.new()
	cible.name = id + "Zone"
	hero.add_child(cible)
	D.place(cible, zone)
	R.cliquable(cible, action, id, aide)

## « aujourd’hui 15:00 », sinon « sam. 3 oct. · 15:00 ».
static func _quand(app: Control, match_prevu: Dictionary) -> String:
	var date := str(match_prevu.get("date", "")) if match_prevu.get("date") != null else ""
	var heure := str(match_prevu.get("kickoffLocal", "")) if match_prevu.get("kickoffLocal") != null else ""
	if date.length() < 10: return "date à fixer"
	var meta: Dictionary = app.model.get("meta", {})
	if date.left(10) == str(meta.get("calendarToday", meta.get("date", ""))).left(10): return ("aujourd’hui " + heure).strip_edges()
	var jour := int(Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_datetime_string(date.left(10) + "T12:00:00"))).weekday)
	var libelle := "%s %d %s" % [JOURS[jour], int(date.substr(8, 2)), MOIS[clampi(int(date.substr(5, 2)) - 1, 0, 11)]]
	return libelle if heure.is_empty() else libelle + " · " + heure

# ---- Onglets et actions ------------------------------------------------------------------------

## Notre prochain match est-il contre ce club ? (sinon le bouton « Préparer le match » n'existe pas).
static func _prochain_contre_eux(fiche: Control) -> bool:
	if fiche._own() or not fiche._match_en_cours().is_empty(): return false
	var suivant: Variant = fiche.app.model.get("next")
	if not suivant is Dictionary: return false
	return [suivant.get("home"), suivant.get("away")].any(func(c: Variant) -> bool: return c is Dictionary and c.get("id") != null and int(c.id) == fiche.club_id)

static func _preparer(fiche: Control) -> void:
	load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(fiche.app, "")

static func _onglets(fiche: Control) -> void:
	var x := 0.0
	for i in fiche.TABS.size():
		var actif: bool = i == fiche.active
		var large := R.largeur(fiche.TABS[i], 25) + 40.0 + (34.0 if actif else 0.0)
		var onglet := D.button(fiche, Rect2(x, Y_ONGLETS, large, 58), fiche.TABS[i], fiche._select.bind(i), false, fiche.TAB_ICONS[i] if actif else "", false, fiche.app.accent, "ClubSheetTab%d" % i)
		D.tab_state(onglet, Vector2(large, 58), actif, fiche.TAB_ICONS[i])
		if actif: onglet.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		else: onglet.icon = null
		onglet.alignment = HORIZONTAL_ALIGNMENT_CENTER
		onglet.toggle_mode = true
		onglet.button_pressed = actif
		x += large + 6.0
	var own: bool = fiche._own()
	var suivi: bool = fiche._followed()
	var en_match: bool = not fiche._match_en_cours().is_empty()
	var actions := []
	if _prochain_contre_eux(fiche): actions.append(["Préparer le match", "ClubSheetPrepare", "arrow", _preparer.bind(fiche), "Préparation du match"])
	if not own: actions.append(["Ne plus suivre" if suivi else "Suivre le club", "ClubSheetFollow", "close" if suivi else "star", fiche._follow.bind(not suivi), "Les résultats d’un club suivi arrivent dans tes actualités."])
	if not en_match:
		actions.append(["Calendrier", "ClubSheetCalendar", "calendar", fiche._calendar, "Calendrier de la saison de ce club : résultats et matchs à venir."])
		if not own:
			actions.append(["Comparer", "ClubSheetCompare", "tactic", fiche._compare, "Comparer ce club au tien."])
			actions.append(["Recruter chez eux", "ClubSheetRecruit", "search", fiche._recruit.bind(""), "Ouvrir le marché entre clubs sur cet effectif."])
	var droite := 2248.0
	for i in range(actions.size() - 1, -1, -1):
		var action: Array = actions[i]
		var large := R.largeur(action[0], 21) + 70.0
		droite -= large
		var bouton := D.button(fiche, Rect2(droite, Y_ONGLETS, large, 58), action[0], action[3], action[1] == "ClubSheetPrepare", action[2], true, fiche.app.accent, action[1])
		bouton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		bouton.tooltip_text = action[4]
		if action[1] == "ClubSheetFollow": _contour_dore(bouton)
		droite -= 10.0
	if en_match:
		var indisponible := "Calendrier : après le match" if own else "Calendrier, comparaison, recrutement : après le match"
		D.text(fiche, droite - 8, Y_ONGLETS + 37, indisponible, 20, Charte.IVOIRE_3, 600, droite - x - 16, HORIZONTAL_ALIGNMENT_RIGHT).name = "ClubSheetAfterMatch"

static func _contour_dore(bouton: Button) -> void:
	for etat: String in ["normal", "hover", "pressed"]:
		var style := bouton.get_theme_stylebox(etat) as StyleBoxFlat
		if style == null: continue
		var copie := style.duplicate() as StyleBoxFlat
		copie.border_color = Charte.DORE
		copie.set_border_width_all(maxi(1, C.px(2)))
		bouton.add_theme_stylebox_override(etat, copie)
	for cle: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: bouton.add_theme_color_override(cle, Charte.DORE)

# ---- Leur XV -----------------------------------------------------------------------------------

## Compositions disponibles : sans feuille de match, seul le XV probable existe (aucune pastille morte).
static func _modes(etat: Dictionary) -> Array:
	var disponibles := []
	for mode: Array in Calc.MODES_XV:
		if mode[0] == "habituel":
			if int(etat.matchs) > 0: disponibles.append(mode)
		else:
			var liste: Variant = etat.rapport.get(mode[0])
			if liste is Array and liste.any(func(v: Variant) -> bool: return v != null): disponibles.append(mode)
	return disponibles

static func _mode(etat: Dictionary) -> String:
	var disponibles := _modes(etat)
	for mode: Array in disponibles:
		if mode[0] == Calc.mode_xv: return Calc.mode_xv
	return str(disponibles[0][0]) if not disponibles.is_empty() else "habituel"

static func _xv(etat: Dictionary, zone: Control) -> void:
	var panneau := D.panel(zone, Rect2(0, 0, LARGEUR_XV, HAUT_CORPS), "Leur XV", "people", "", "RapportAdverseXV")
	var contenu := Control.new()
	contenu.name = "RapportAdverseXVPelouse"
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.add_child(contenu)
	D.place(contenu, Rect2(0, 0, LARGEUR_XV, HAUT_CORPS))
	_remplir_xv(etat, contenu)
	var x := 24.0
	for palier: Array in Calc.PALIERS:
		var rond := D.rect(panneau, Rect2(x, HAUT_CORPS - 33, 14, 14), palier[1], Charte.RAYON_PILULE)
		rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(panneau, x + 21, HAUT_CORPS - 19, str(palier[2]), 18, palier[1], 700, R.largeur(str(palier[2]), 18) + 4.0)
		x += 21.0 + R.largeur(str(palier[2]), 18) + 28.0
	D.text(panneau, LARGEUR_XV - 24, HAUT_CORPS - 19, "TITULARISATIONS", 18, Charte.IVOIRE_3, 700, LARGEUR_XV - x - 40.0, HORIZONTAL_ALIGNMENT_RIGHT)

static func _remplir_xv(etat: Dictionary, contenu: Control) -> void:
	for enfant in contenu.get_children():
		contenu.remove_child(enfant)
		enfant.queue_free()
	var page = etat.page
	var courant := _mode(etat)
	var disponibles := _modes(etat)
	var x := LARGEUR_XV - 18.0
	for i in range(disponibles.size() - 1, -1, -1):
		var mode: String = disponibles[i][0]
		var texte: String = disponibles[i][1]
		x -= R.largeur(texte, 18) + 24.0
		var actif := mode == courant
		var pastille := R.pastille(contenu, x, 35, texte, R.BLEU if actif else Charte.IVOIRE_2, "", "RapportAdverseXVMode_" + mode, 18)
		R.cliquable(pastille, func():
			Calc.mode_xv = mode
			_remplir_xv(etat, contenu), "RapportAdverseXVModeLien_" + mode, texte)
		x -= 8.0
	var terrain := Rect2(24, 70, LARGEUR_XV - 48, HAUT_CORPS - 116)
	var pelouse := D.rect(contenu, terrain, Charte.PELOUSE, Charte.RAYON_PETIT)
	pelouse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for bande in 8:
		var rayure := D.rect(contenu, Rect2(terrain.position.x, terrain.position.y + bande * terrain.size.y / 8.0, terrain.size.x, terrain.size.y / 16.0), Charte.PELOUSE_2)
		rayure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for repere: float in [.035, .2, .5, .8, .965]:
		var yy := terrain.position.y + terrain.size.y * repere
		D.line(contenu, Vector2(terrain.position.x, yy), Vector2(terrain.end.x, yy), Color(Charte.IVOIRE, .35), 2)
	var feuilles := int(etat.matchs)
	var maillots: Array = etat.rapport.get("maillots", [])
	for numero: int in PLACES.keys():
		var centre: Vector2 = terrain.position + terrain.size * (PLACES[numero] as Vector2)
		var choix: Array = Calc._au_maillot(etat, numero - 1, courant)
		var titul := int(choix[1]) if not choix.is_empty() else 0
		# Le moteur ne garde que les trois titulaires les plus fréquents du maillot : au-delà, la part est inconnue.
		var inconnue: bool = titul == 0 and courant != "habituel" and numero - 1 < maillots.size() and (maillots[numero - 1] as Array).size() >= 3
		var chiffree: bool = not choix.is_empty() and feuilles > 0 and not inconnue
		var part := float(titul) / maxf(1.0, float(feuilles))
		var teinte: Color = Calc.teinte_part(part) if chiffree else Charte.IVOIRE_3
		var rond := D.rect(contenu, Rect2(centre.x - ROND / 2.0, centre.y - ROND / 2.0, ROND, ROND), teinte, Charte.RAYON_PILULE, Charte.ENCRE)
		rond.name = "RapportAdverseRond%d" % numero
		rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chiffre := D.text(contenu, centre.x, centre.y + 9, str(numero), 25, Charte.ENCRE, 800, ROND, HORIZONTAL_ALIGNMENT_CENTER)
		chiffre.add_theme_font_override("font", Charte.TITRE_FICHE)
		chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var joueur: Dictionary = etat.effectif.get(str(choix[0]), {}) if not choix.is_empty() else {}
		var nom := Calc._nom_court(str(joueur.get("name", "—"))) if not joueur.is_empty() else "—"
		var gauche := clampf(centre.x - PLAQUE.x / 2.0, terrain.position.x + 2.0, terrain.end.x - PLAQUE.x - 2.0)
		var plaque := D.rect(contenu, Rect2(gauche, centre.y + ROND / 2.0 + 3, PLAQUE.x, PLAQUE.y), Color(Charte.PANNEAU, .9), Charte.RAYON_PETIT)
		plaque.mouse_filter = Control.MOUSE_FILTER_PASS
		var pourcent := "%d %%" % roundi(part * 100.0) if chiffree else ""
		var large_pourcent := R.largeur(pourcent, 16) + 4.0 if not pourcent.is_empty() else 0.0
		var place_nom := PLAQUE.x - 10.0 - large_pourcent
		if not joueur.is_empty():
			# Le nom mène à la fiche du joueur, comme dans l'effectif du club.
			var lien: Control = etat.fiche._player_link(plaque, Rect2(2, 0, place_nom, PLAQUE.y), joueur, 15, "RapportAdverseNom%d" % numero)
			var court := Calc._couper(nom.to_upper(), 15, place_nom - 10.0)
			if lien is Button: (lien as Button).text = court
			else: (lien as Label).text = court
			if lien.tooltip_text.is_empty(): lien.tooltip_text = str(joueur.get("name", ""))
		else:
			D.text(plaque, 6, 22, "—", 15, Charte.IVOIRE_3, 700, 40)
		if not pourcent.is_empty():
			D.text(plaque, PLAQUE.x - 6.0, 22, pourcent, 16, teinte, 800, large_pourcent, HORIZONTAL_ALIGNMENT_RIGHT).name = "RapportAdversePart%d" % numero
		# Le rond ouvre les titulaires de ce maillot.
		var bouton: Button = page._zone(contenu, Rect2(centre.x - ROND / 2.0 - 3, centre.y - ROND / 2.0 - 3, ROND + 6, ROND + 6), Calc._fenetre_maillot.bind(etat, numero - 1), "RapportAdverseMaillot%d" % numero, "Maillot %d · titulaires" % numero)
		Calc._survol_clair(page, bouton)

# ---- D'où partent leurs essais -----------------------------------------------------------------

## Totaux du titre : matchs détaillés, essais marqués et encaissés. Sans détail, les totaux des résultats s'ils
## existent, sinon « — » (jamais un zéro qui ne serait pas mesuré).
static func _totaux(etat: Dictionary) -> Array:
	var joues := int(etat.joues)
	var detailles := int(etat.detailles)
	var equipe: Dictionary = etat.fiche.data.get("team", {})
	var pour := str(Calc._filtre(etat.essais, true).size())
	var contre := str(Calc._filtre(etat.essais, false).size())
	if detailles == 0 and joues > 0:
		var connus := int(equipe.get("triesFor", 0)) + int(equipe.get("triesAgainst", 0)) > 0
		pour = str(int(equipe.get("triesFor", 0))) if connus else "—"
		contre = str(int(equipe.get("triesAgainst", 0))) if connus else "—"
	var matchs := str(joues) if detailles == 0 or detailles == joues else "%d/%d" % [detailles, joues]
	return [
		[matchs, "MATCH" if joues <= 1 else "MATCHS", Charte.IVOIRE, "RapportAdverseMatchs", etat.essais, "Tous les essais"],
		[pour, "MARQUÉS", R.VERT, "RapportAdversePour", Calc._filtre(etat.essais, true), "Essais marqués"],
		[contre, "ENCAISSÉS", R.ROUGE, "RapportAdverseContre", Calc._filtre(etat.essais, false), "Essais encaissés"],
	]

static func _zones(etat: Dictionary, zone: Control) -> void:
	var page = etat.page
	var panneau := D.panel(zone, Rect2(X_DROITE, 0, LARGEUR_DROITE, HAUT_ZONES), "D’où partent leurs essais", "target", "", "RapportAdverseZones")
	var droite := LARGEUR_DROITE - 24.0
	var totaux := _totaux(etat)
	for i in range(totaux.size() - 1, -1, -1):
		var total: Array = totaux[i]
		var large_valeur := R.largeur(str(total[0]), 36, 800) + 4.0
		var large := large_valeur + 8.0 + R.largeur(str(total[1]), 17) + 4.0
		droite -= large
		var bloc := Control.new()
		bloc.name = str(total[3])
		panneau.add_child(bloc)
		D.place(bloc, Rect2(droite, 4, large, 50))
		var valeur := D.text(bloc, 0, 38, str(total[0]), 36, total[2], 800, large_valeur)
		valeur.add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(bloc, large_valeur + 8.0, 38, str(total[1]), 17, Charte.IVOIRE_2, 700, large - large_valeur - 8.0)
		if not (total[4] as Array).is_empty(): R.cliquable(bloc, Calc._fenetre_essais.bind(etat, total[4], total[5]), "RapportAdverseTotal%d" % i, total[5])
		droite -= 30.0
	var x := 24.0
	for code: String in ["j", "b", "m"]:
		var origine: Array = Calc.ORIGINES[code]
		var trait := D.rect(panneau, Rect2(x, 83, 22, 8), origine[1], 3)
		trait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var libelle := str(origine[0]).to_upper()
		D.text(panneau, x + 30, 94, libelle, 18, Charte.IVOIRE_2, 700, R.largeur(libelle, 18) + 4.0)
		x += 30.0 + R.largeur(libelle, 18) + 30.0
	var sens := D.text(panneau, LARGEUR_DROITE - 54, 94, "LIGNE D’ESSAI", 18, Charte.IVOIRE_3, 700, R.largeur("LIGNE D’ESSAI", 18) + 4.0, HORIZONTAL_ALIGNMENT_RIGHT)
	sens.name = "RapportAdverseSens"
	page._marque(panneau, LARGEUR_DROITE - 44, 88, 18, "droite", Charte.IVOIRE_3)
	_bande(etat, panneau, 132.0, true)
	_bande(etat, panneau, 348.0, false)

## Une bande : quatre zones de départ de l'action, la ligne d'essai à droite ; `haut` : ligne de base de son titre.
static func _bande(etat: Dictionary, panneau: Panel, haut: float, pour: bool) -> void:
	var page = etat.page
	var essais: Array = Calc._filtre(etat.essais, pour)
	var couleur: Color = R.VERT if pour else R.ROUGE
	var suivi: bool = int(etat.detailles) > 0
	var titre := "MARQUÉS" if pour else "ENCAISSÉS"
	var large_titre := R.largeur(titre, 21) + 4.0
	D.text(panneau, 24, haut, titre, 21, couleur, 800, large_titre).name = "RapportAdverseBande" + ("Pour" if pour else "Contre")
	# Total par origine, aux couleurs de la légende ; un clic ouvre la liste.
	var x := 24.0 + large_titre + 22.0
	for code: String in ["j", "b", "m"]:
		var liste := essais.filter(func(e: Dictionary): return str(e.get("origin", "")) == code)
		if liste.is_empty(): continue
		var origine: Array = Calc.ORIGINES[code]
		var pastille := R.pastille(panneau, x, haut, str(liste.size()), origine[1], "", "RapportAdverseOrigine%s%s" % ["Pour" if pour else "Contre", code], 18)
		R.cliquable(pastille, Calc._fenetre_essais.bind(etat, liste, "%s · %s" % ["Marqués" if pour else "Encaissés", origine[0]]), "RapportAdverseOrigineLien%s%s" % ["Pour" if pour else "Contre", code], "%s : %d" % [origine[0], liste.size()])
		x += pastille.size.x / C.density + 10.0
	var comptes: Array = Calc._par_zone(essais)
	var maxi_zone := maxi(1, comptes.max())
	var large := (LARGEUR_DROITE - 48.0) / Calc.ZONES.size()
	var y := haut + 12.0
	var hauteur := 140.0
	for i in Calc.ZONES.size():
		var gauche := 24.0 + i * large
		var n: int = comptes[i]
		var voile := D.rect(panneau, Rect2(gauche, y, large - 2, hauteur), Color(couleur, .18 + .27 * float(n) / float(maxi_zone)) if n > 0 else Color(Charte.IVOIRE, .04), Charte.RAYON_PETIT)
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bouton: Button = page._zone(panneau, Rect2(gauche, y, large - 2, hauteur), Calc._fenetre_essais.bind(etat, Calc._filtre_zone(essais, i), "%s · %s" % ["Marqués" if pour else "Encaissés", Calc.ZONES[i][0]]), "RapportAdverseZone%s%d" % ["Pour" if pour else "Contre", i], "%d essai%s · %s" % [n, "s" if n > 1 else "", Calc.ZONES[i][0]])
		Calc._survol_clair(page, bouton)
		bouton.disabled = not suivi
		var chiffre := D.text(panneau, gauche + large / 2.0, y + 88, str(n) if suivi else "—", 60, couleur if n > 0 else Charte.IVOIRE_3, 800, large - 8, HORIZONTAL_ALIGNMENT_CENTER)
		chiffre.add_theme_font_override("font", Charte.TITRE_FICHE)
		chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if n > 0: _traits(panneau, essais, i, gauche + large / 2.0, y + 112)
		D.text(panneau, gauche + large / 2.0, y + hauteur + 26, str(Calc.ZONES[i][0]).to_upper(), 18, Charte.IVOIRE_2, 700, large, HORIZONTAL_ALIGNMENT_CENTER)
		if i > 0: D.line(panneau, Vector2(gauche - 1, y), Vector2(gauche - 1, y + hauteur), Color(Charte.IVOIRE, .35), 2)
	D.line(panneau, Vector2(LARGEUR_DROITE - 24, y), Vector2(LARGEUR_DROITE - 24, y + hauteur), Charte.IVOIRE, 3)

## Sous le chiffre d'une zone : un trait par origine, long à proportion de ses essais.
static func _traits(panneau: Panel, essais: Array, zone: int, centre: float, y: float) -> void:
	var dans: Array = Calc._filtre_zone(essais, zone)
	var unite := minf(24.0, 220.0 / maxf(1.0, float(dans.size())))
	var morceaux := []
	var total := 0.0
	for code: String in ["j", "b", "m"]:
		var n := dans.filter(func(e: Dictionary): return str(e.get("origin", "")) == code).size()
		var large := maxf(10.0, unite * n) if n > 0 else 12.0
		morceaux.append([large, Calc.ORIGINES[code][1] if n > 0 else Color(Charte.IVOIRE, .12)])
		total += large
	var x := centre - (total + 12.0) / 2.0
	for morceau: Array in morceaux:
		var trait := D.rect(panneau, Rect2(x, y, morceau[0], 9), morceau[1], 3)
		trait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x += float(morceau[0]) + 6.0

# ---- Essais par tranche de 10 min ----------------------------------------------------------------

static func _temps(etat: Dictionary, zone: Control) -> void:
	var page = etat.page
	var haut := HAUT_CORPS - HAUT_ZONES - 18.0
	var panneau := D.panel(zone, Rect2(X_DROITE, HAUT_ZONES + 18.0, LARGEUR_DROITE, haut), "Essais par tranche de 10 min", "calendar", "", "RapportAdverseTemps")
	if int(etat.detailles) == 0:
		var texte := "Aucun match joué" if int(etat.joues) == 0 else "Résultats seuls"
		var pastille := R.pastille(panneau, (LARGEUR_DROITE - R.largeur(texte, 26)) / 2.0 - 12.0, haut / 2.0 + 40.0, texte, Charte.IVOIRE_2, "", "RapportAdverseSansDetail", 26)
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	var x := LARGEUR_DROITE - 24.0
	for legende: Array in [["encaissés", R.ROUGE], ["marqués", R.VERT]]:
		var large := R.largeur(legende[0], 20) + 4.0
		x -= large
		D.text(panneau, x, 38, legende[0], 20, legende[1], 700, large)
		var carre := D.rect(panneau, Rect2(x - 22, 24, 14, 14), legende[1], 3)
		carre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x -= 48.0
	var pour: Array = Calc._par_tranche(Calc._filtre(etat.essais, true))
	var contre: Array = Calc._par_tranche(Calc._filtre(etat.essais, false))
	var maxi_t := maxi(1, maxi(pour.max(), contre.max()))
	var pas := (LARGEUR_DROITE - 48.0) / Calc.TRANCHES
	var sommet := 70.0
	var bas := haut - 44.0
	var milieu := (sommet + bas) / 2.0
	var demi := (bas - sommet) / 2.0 - 30.0
	D.line(panneau, Vector2(24, milieu), Vector2(LARGEUR_DROITE - 24, milieu), Color(Charte.IVOIRE, .3), 2)
	for t in Calc.TRANCHES:
		var gauche := 24.0 + t * pas
		var liste: Array = etat.essais.filter(func(e: Dictionary): return Calc._tranche(e) == t)
		page._survol_ligne(page._zone(panneau, Rect2(gauche + 4, sommet, pas - 8, haut - sommet - 8), Calc._fenetre_essais.bind(etat, liste, Calc._libelle_tranche(t)), "RapportAdverseTranche%d" % t, "%s · %d marqués · %d encaissés" % [Calc._libelle_tranche(t), pour[t], contre[t]]))
		for sens in 2:
			var n: int = pour[t] if sens == 0 else contre[t]
			if n == 0: continue
			var h := maxf(12.0, demi * float(n) / float(maxi_t))
			var couleur: Color = R.VERT if sens == 0 else R.ROUGE
			var barre := D.rect(panneau, Rect2(gauche + pas * .22, milieu - h - 2 if sens == 0 else milieu + 2, pas * .56, h), couleur, Charte.RAYON_PETIT)
			barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var chiffre := D.text(panneau, gauche + pas / 2.0, milieu - h - 10 if sens == 0 else milieu + h + 28, str(n), 24, couleur, 800, pas, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.add_theme_font_override("font", Charte.TITRE_FICHE)
			chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if liste.is_empty():
			var point := D.rect(panneau, Rect2(gauche + pas / 2.0 - 5, milieu - 5, 10, 10), Color(Charte.IVOIRE, .3), Charte.RAYON_PILULE)
			point.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(panneau, gauche + pas / 2.0, haut - 14, Calc._libelle_tranche(t), 18, Charte.IVOIRE_2, 600, pas, HORIZONTAL_ALIGNMENT_CENTER)
