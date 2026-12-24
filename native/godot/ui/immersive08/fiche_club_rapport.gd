extends RefCounted
## Onglet « Rapport » de la fiche d'un club (maquette A « Terrain et bandes », choix de Léo du 08/12/2026) : leur XV en
## maillots sur le terrain (couleur = titularisations), bandes d'où partent les essais marqués / encaissés et essais par
## tranche de 10 minutes ; rangée d'onglets et d'actions de toute la fiche (« Préparer le match » compris). Le bandeau
## reste celui de la fiche (club_sheet_carte.gd). Données : `club_sheet` (club-sheet.cjs `rapport`), rien n'est inventé
## ici ; calculs et petites fenêtres communs avec la Préparation : preparation_adversaire.gd.
## `fiche` : la page de club_sheet_canvas.gd (données, actions, liens) ; `page` : canevas de Préparation caché, pour ses
## aides de dessin (aucun écran de Préparation n'est bâti, aucune commande envoyée). Gabarit 2248 × 1240.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Calc = preload("res://ui/immersive08/preparation_adversaire.gd")

const Y_ONGLETS := 320.0
## Espace de l'onglet sous la rangée d'actions (ClubSheetWorkspace).
const HAUT_CORPS := 844.0
const LARGEUR_XV := 768.0
const X_DROITE := 790.0
const LARGEUR_DROITE := 1458.0
const HAUT_ZONES := 458.0
## Terrain vertical (l'équipe attaque vers le haut) : centre du rond de chaque maillot, en parts du terrain.
const PLACES := {1: Vector2(.17, .055), 2: Vector2(.5, .055), 3: Vector2(.83, .055), 4: Vector2(.32, .165), 5: Vector2(.68, .165),
	6: Vector2(.13, .277), 7: Vector2(.87, .277), 8: Vector2(.5, .305), 9: Vector2(.5, .417), 10: Vector2(.3, .53),
	12: Vector2(.44, .642), 13: Vector2(.66, .756), 11: Vector2(.13, .745), 14: Vector2(.87, .625), 15: Vector2(.5, .878)}
const ROND := 46.0
const PLAQUE := Vector2(204, 30)

static func construire(fiche: Control) -> void:
	var zone: Control = fiche.workspace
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

# ---- Onglets et actions ------------------------------------------------------------------------

## Notre prochain match est-il contre ce club ? (sinon le bouton « Préparer le match » n'existe pas).
static func _prochain_contre_eux(fiche: Control) -> bool:
	if fiche._own() or not fiche._match_en_cours().is_empty(): return false
	var suivant: Variant = fiche.app.model.get("next")
	if not suivant is Dictionary: return false
	return [suivant.get("home"), suivant.get("away")].any(func(c: Variant) -> bool: return c is Dictionary and c.get("id") != null and int(c.id) == fiche.club_id)

static func _preparer(fiche: Control) -> void:
	load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(fiche.app, "")

static func onglets(fiche: Control) -> void:
	var x := 0.0
	for i in fiche.TABS.size():
		var actif: bool = i == fiche.active
		var large := R.largeur(fiche.TABS[i], 25) + 84.0
		var rect := Rect2(x, Y_ONGLETS, large, 58)
		var onglet := D.button(fiche, rect, fiche.TABS[i], fiche._select.bind(i), false, fiche.TAB_ICONS[i], false, fiche.app.accent, "ClubSheetTab%d" % i)
		D.tab_state(onglet, rect.size, actif, fiche.TAB_ICONS[i])
		onglet.toggle_mode = true
		onglet.button_pressed = actif
		x += large + 4.0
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
		var large := R.largeur(action[0], 21) + 66.0
		droite -= large
		var bouton := D.button(fiche, Rect2(droite, Y_ONGLETS, large, 58), action[0], action[3], action[1] == "ClubSheetPrepare", action[2], true, fiche.app.accent, action[1])
		bouton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		bouton.tooltip_text = action[4]
		if action[1] == "ClubSheetFollow": _contour_dore(bouton)
		droite -= 8.0
	if en_match:
		var indisponible := "Calendrier : disponible après le match" if own else "Calendrier, comparaison, recrutement : disponibles après le match"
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

## Joueur au maillot : [id, titularisations à ce maillot] ou [] (vide). « Habituel » est le XV type de la fiche (un joueur
## n'y occupe qu'un maillot, comme l'onglet « XV type ») ; les autres compositions viennent du rapport.
static func _au_maillot(etat: Dictionary, index: int, mode: String) -> Array:
	var type: Variant = etat.fiche.data.get("xv")
	var cases: Array = type.get("slots", []) if type is Dictionary else []
	if mode != "habituel" or index >= cases.size(): return Calc._au_maillot(etat, index, mode)
	var case: Dictionary = cases[index]
	return [str(case.id), int(case.get("starts", 0))] if case.get("id") != null else []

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
	# Sans feuille connue, les ronds gris ne veulent pas dire « < 30 % » : pas de légende.
	if int(etat.matchs) <= 0:
		return
	var x := 24.0
	for palier: Array in Calc.PALIERS:
		var rond := D.rect(panneau, Rect2(x, HAUT_CORPS - 27, 14, 14), palier[1], Charte.RAYON_PILULE)
		rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(panneau, x + 21, HAUT_CORPS - 13, str(palier[2]), 18, palier[1], 700, R.largeur(str(palier[2]), 18) + 4.0)
		x += 21.0 + R.largeur(str(palier[2]), 18) + 28.0
	D.text(panneau, LARGEUR_XV - 24, HAUT_CORPS - 13, "TITULARISATIONS", 18, Charte.IVOIRE_3, 700, LARGEUR_XV - x - 40.0, HORIZONTAL_ALIGNMENT_RIGHT)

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
	var terrain := Rect2(24, 62, LARGEUR_XV - 48, HAUT_CORPS - 102)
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
		var choix: Array = _au_maillot(etat, numero - 1, courant)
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
			# Nom trop long pour la plaque : le nom de famille seul avant de le couper.
			var court := nom.to_upper()
			if R.largeur(court, 15) > place_nom - 8.0 and court.find(" ") > 0: court = court.substr(court.find(" ") + 1)
			court = Calc._couper(court, 15, place_nom - 8.0)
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
		var tiret := D.rect(panneau, Rect2(x, 75, 22, 8), origine[1], 3)
		tiret.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var libelle := str(origine[0]).to_upper()
		D.text(panneau, x + 30, 86, libelle, 18, Charte.IVOIRE_2, 700, R.largeur(libelle, 18) + 4.0)
		x += 30.0 + R.largeur(libelle, 18) + 30.0
	var sens := D.text(panneau, LARGEUR_DROITE - 54, 86, "LIGNE D’ESSAI", 18, Charte.IVOIRE_3, 700, R.largeur("LIGNE D’ESSAI", 18) + 4.0, HORIZONTAL_ALIGNMENT_RIGHT)
	sens.name = "RapportAdverseSens"
	page._marque(panneau, LARGEUR_DROITE - 44, 80, 18, "droite", Charte.IVOIRE_3)
	_bande(etat, panneau, 120.0, true)
	_bande(etat, panneau, 298.0, false)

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
	var y := haut + 10.0
	var hauteur := 110.0
	for i in Calc.ZONES.size():
		var gauche := 24.0 + i * large
		var n: int = comptes[i]
		var voile := D.rect(panneau, Rect2(gauche, y, large - 2, hauteur), Color(couleur, .18 + .27 * float(n) / float(maxi_zone)) if n > 0 else Color(Charte.IVOIRE, .04), Charte.RAYON_PETIT)
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bouton: Button = page._zone(panneau, Rect2(gauche, y, large - 2, hauteur), Calc._fenetre_essais.bind(etat, Calc._filtre_zone(essais, i), "%s · %s" % ["Marqués" if pour else "Encaissés", Calc.ZONES[i][0]]), "RapportAdverseZone%s%d" % ["Pour" if pour else "Contre", i], "%d essai%s · %s" % [n, "s" if n > 1 else "", Calc.ZONES[i][0]])
		Calc._survol_clair(page, bouton)
		bouton.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		bouton.disabled = not suivi
		var chiffre := D.text(panneau, gauche + large / 2.0, y + 70, str(n) if suivi else "—", 54, couleur if n > 0 else Charte.IVOIRE_3, 800, large - 8, HORIZONTAL_ALIGNMENT_CENTER)
		chiffre.add_theme_font_override("font", Charte.TITRE_FICHE)
		chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if n > 0: _traits(panneau, essais, i, gauche + large / 2.0, y + 88)
		D.text(panneau, gauche + large / 2.0, y + hauteur + 24, str(Calc.ZONES[i][0]).to_upper(), 18, Charte.IVOIRE_2, 700, large, HORIZONTAL_ALIGNMENT_CENTER)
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
		var tiret := D.rect(panneau, Rect2(x, y, morceau[0], 9), morceau[1], 3)
		tiret.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x += float(morceau[0]) + 6.0

# ---- Essais par tranche de 10 min ----------------------------------------------------------------

static func _temps(etat: Dictionary, zone: Control) -> void:
	var page = etat.page
	var haut := HAUT_CORPS - HAUT_ZONES - 14.0
	var panneau := D.panel(zone, Rect2(X_DROITE, HAUT_ZONES + 14.0, LARGEUR_DROITE, haut), "Essais par tranche de 10 min", "calendar", "", "RapportAdverseTemps")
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
	var sommet := 62.0
	var bas := haut - 34.0
	var milieu := (sommet + bas) / 2.0
	# Petite fenêtre : chiffres et minutes au plancher de 12 px, les barres leur laissent un peu plus de place.
	var demi := (bas - sommet) / 2.0 - (36.0 if C.dense() else 28.0)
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
		D.text(panneau, gauche + pas / 2.0, haut - 10, Calc._libelle_tranche(t), 18, Charte.IVOIRE_2, 600, pas, HORIZONTAL_ALIGNMENT_CENTER)
