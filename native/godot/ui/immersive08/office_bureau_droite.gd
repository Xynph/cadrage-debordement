extends "res://ui/immersive08/office_bureau_terrain.gd"
## Bureau C2, colonnes de droite : CLASSEMENT complet, CALENDRIER, MES JOUEURS (meilleurs de la saison) ; PROCHAIN
## ADVERSAIRE (ce que le jeu montre déjà), INFIRMERIE, ENTRAÎNEMENT (7 jours), LE CLUB ; et la rangée d'accès du haut.

const Defi = preload("res://ui/immersive08/office_defi.gd")
const COULEURS_SEANCE := {"strength": Color("d0756c"), "speed": Color("4fcb78"), "team": Color("7fbf7a"), "skills": Color("d4e35c"),
	"kicking": Color("e0a04a"), "tactics": Color("a88bd6"), "video": Color("5b9bd5"), "recovery": Color("4fb3a9"), "match": Color("d9634f")}
const MOTS_SEANCE := {"strength": "Force", "speed": "Vitesse", "team": "Équipe", "skills": "Techn.", "kicking": "Pied",
	"tactics": "Tact.", "video": "Vidéo", "recovery": "Récup.", "match": "Match"}

# ---------------------------------------------------------------------------------------------------------
# Rangée d'accès (seulement des écrans qui existent)
# ---------------------------------------------------------------------------------------------------------

static func acces_h() -> float:
	return atteinte(maxf(46.0, lh(20) + 14.0))

static func _acces(page: Control, app: Control, r: Rect2) -> void:
	var rangee := Control.new()
	rangee.name = "OfficeAcces"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(rangee)
	D.place(rangee, r)
	var entrees: Array = [["Vue d'ensemble", ""], ["Réception", "Réception"], ["Calendrier", "Calendrier"], ["Classements", "Classements"],
		["Effectif", "Effectif"], ["Composition", "Composition"], ["Finances", "Finances"]]
	if app.model.get("international") is Dictionary and not app.model.international.is_empty(): entrees.append(["Sélections", "Sélections"])
	var x := 0.0
	for e: Array in entrees:
		var actif := str(e[1]).is_empty()
		var largeur := lw(str(e[0]), 19, 800) + 32.0
		if x + largeur > r.size.x * .8: break
		var fond := D.rect(rangee, Rect2(x, 4.0, largeur, r.size.y - 8.0), Charte.PANNEAU_3 if actif else Color(Charte.PANNEAU, .55), 999)
		fond.name = "OfficeAccesFond%d" % entrees.find(e)
		if not actif:
			var route := str(e[1])
			_ligne(rangee, Rect2(x, 4.0, largeur, r.size.y - 8.0), func(): app._navigate(route), "OfficeAcces" + route.validate_node_name(), str(e[0]))
		_t(rangee, x + 16.0, (r.size.y - lh(19)) / 2.0 + asc(19), str(e[0]), 19, Charte.IVOIRE if actif else Charte.IVOIRE_2, 800, largeur - 30.0)
		x += largeur + 6.0
	# « Mon carnet → » (#1397, demande de Léo) : le carnet de carrière garde son entrée au Bureau, à droite de la rangée.
	var carnet_w := lw("Mon carnet →", 19, 800) + 24.0
	if x + carnet_w <= r.size.x:
		var lien := _ligne(rangee, Rect2(r.size.x - carnet_w, 4.0, carnet_w, r.size.y - 8.0), func(): Office.open_notebook(app), "OpenCoachNotebook", "Mon carnet")
		lien.tooltip_text = "Mon carnet"
		_t(rangee, r.size.x - 12.0, (r.size.y - lh(19)) / 2.0 + asc(19), "Mon carnet →", 19, ACCENT, 800, carnet_w - 20.0, HORIZONTAL_ALIGNMENT_RIGHT)

# ---------------------------------------------------------------------------------------------------------
# Classement
# ---------------------------------------------------------------------------------------------------------

static func pas_classement() -> float:
	return atteinte(maxf(32.0, lh(18) + 6.0))

static func entete_tableau() -> float:
	return lh(13, 600) + 8.0

static func classement_h(n: int) -> float:
	return tete_h() + entete_tableau() + n * pas_classement() + 6.0

static func _classement(card: Panel, app: Control, w: float, h: float) -> void:
	var toutes := lignes_ligue(app.model)
	var own: Variant = app.model.get("club", {}).get("id")
	var next := P.next_fixture(app.model)
	var adversaire: Variant = Office.fixture_opponent(app.model, next).get("id") if not next.is_empty() else null
	var pc := pas_classement()
	var nombre := int((h - tete_h() - entete_tableau() - 6.0) / pc)
	var lignes := _fenetre_classement(toutes, own, adversaire, maxi(3, nombre))
	var y := tete_h()
	# Noms entiers avant tout : si le plus long ne tient pas, la colonne J s'efface, puis les écussons ; jamais un nom coupé.
	var plus_long := 0.0
	for row: Dictionary in lignes:
		if not row.has("ecart"): plus_long = maxf(plus_long, lw(G.club_name(row), 18, 800))
	var ec := minf(24.0, pc - 8.0)
	var specs: Array = [["RG", 34.0, HORIZONTAL_ALIGNMENT_CENTER], ["CLUB", -1.0, HORIZONTAL_ALIGNMENT_LEFT], ["J", 30.0, HORIZONTAL_ALIGNMENT_CENTER], ["DIFF.", 56.0, HORIZONTAL_ALIGNMENT_CENTER], ["PTS", 42.0, HORIZONTAL_ALIGNMENT_CENTER]]
	var cols := _colonnes(w, specs)
	var avec_j := true
	if cols[1].w - ec - 10.0 < plus_long:
		specs.remove_at(2)
		avec_j = false
		cols = _colonnes(w, specs)
	if cols[1].w - ec - 10.0 < plus_long: ec = 0.0
	var c_diff: Dictionary = cols[3] if avec_j else cols[2]
	var c_pts: Dictionary = cols[4] if avec_j else cols[3]
	_entete(card, cols, y)
	y += entete_tableau()
	for i in lignes.size():
		var row: Dictionary = lignes[i]
		var ry := y + i * pc
		var base := ry + (pc - lh(18)) / 2.0 + asc(18)
		if row.has("ecart"):
			_t(card, cols[1].x, base, "… +%d" % int(row.ecart), 16, Charte.IVOIRE_3, 700, 200)
			continue
		var nous: bool = row.get("id") == own
		var eux: bool = adversaire != null and row.get("id") == adversaire
		if nous: D.rect(card, Rect2(10, ry + 1, w - 20, pc - 2), Color(Charte.SELECTION, .95), 4)
		elif eux: D.rect(card, Rect2(10, ry + 1, w - 20, pc - 2), Color(Charte.PANNEAU_3, .9), 4)
		var club: Dictionary = row
		_ligne(card, Rect2(10, ry + 1, w - 20, pc - 2), func(): ouvrir_club(app, club), "OfficeStandingRow_%s" % G.n(row.get("id", i)).validate_node_name(), G.club_name(row))
		var zone := Zones.of(row)
		if not zone.is_empty(): D.rect(card, Rect2(11, ry + 5, 3, pc - 10), Zones.tint(str(zone.get("kind", ""))), 1)
		_t(card, cols[0].x + cols[0].w / 2.0, base, str(int(row.get("rank", i + 1))) if _num(row.get("rank")) else str(i + 1), 18, Charte.IVOIRE_2, 800, cols[0].w, HORIZONTAL_ALIGNMENT_CENTER)
		if ec > 0.0: _blason_couleurs(card, row, Rect2(cols[1].x, ry + (pc - ec) / 2.0, ec, ec))
		_t(card, cols[1].x + (ec + 8.0 if ec > 0.0 else 0.0), base, G.club_name(row), 18, Charte.IVOIRE, 800 if nous or eux else 700, cols[1].w - ec - 10.0)
		if avec_j: _t(card, cols[2].x + cols[2].w / 2.0, base, G.n(row.get("played", 0)), 17, Charte.IVOIRE_2, 600, cols[2].w, HORIZONTAL_ALIGNMENT_CENTER)
		var diff := int(row.get("pf", 0)) - int(row.get("pa", 0)) if _num(row.get("pf")) and _num(row.get("pa")) else 0
		_t(card, c_diff.x + c_diff.w / 2.0, base, ("+%d" % diff) if diff > 0 else str(diff), 17, VERT if diff > 0 else ROUGE if diff < 0 else Charte.IVOIRE_2, 700, c_diff.w, HORIZONTAL_ALIGNMENT_CENTER)
		_t(card, c_pts.x + c_pts.w / 2.0, base, G.n(row.get("points", 0)), 18, Charte.IVOIRE, 800, c_pts.w, HORIZONTAL_ALIGNMENT_CENTER)

## Colonnes d'un tableau : [{x, w, titre, align}] ; largeur -1 = colonne élastique.
static func _colonnes(w: float, specs: Array) -> Array:
	var fixe := 0.0
	for s: Array in specs:
		if float(s[1]) > 0.0: fixe += float(s[1])
	var x := 20.0
	var sortie: Array = []
	for s: Array in specs:
		var l: float = float(s[1]) if float(s[1]) > 0.0 else maxf(60.0, w - 40.0 - fixe - 8.0 * (specs.size() - 1))
		sortie.append({"x": x, "w": l, "titre": s[0], "align": s[2]})
		x += l + 8.0
	return sortie

static func _entete(card: Panel, cols: Array, y: float) -> void:
	for c: Dictionary in cols:
		var ancre: float = c.x + (c.w / 2.0 if c.align == HORIZONTAL_ALIGNMENT_CENTER else c.w if c.align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)
		_t(card, ancre, y + 4.0 + asc(13, 600), str(c.titre), 13, Charte.IVOIRE_3, 600, c.w, c.align)

# ---------------------------------------------------------------------------------------------------------
# Calendrier
# ---------------------------------------------------------------------------------------------------------

static func pas_calendrier() -> float:
	return atteinte(maxf(32.0, lh(17) + 6.0))

## Nos rencontres (calendrier du club), dans l'ordre des dates.
static func nos_matchs(model: Dictionary) -> Array:
	var own: Variant = model.get("club", {}).get("id")
	var liste: Array = model.get("calendar", []).filter(func(f: Variant): return f is Dictionary and (f.get("home", {}).get("id") == own or f.get("away", {}).get("id") == own))
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.get("date", "")) < str(b.get("date", "")) if str(a.get("date", "")) != str(b.get("date", "")) else int(a.get("week", 0)) < int(b.get("week", 0)))
	return liste

## `nombre` rencontres autour d'aujourd'hui : deux jouées au plus, puis les suivantes.
static func fenetre_calendrier(model: Dictionary, nombre: int) -> Array:
	var liste := nos_matchs(model)
	var premier := liste.size()
	for i in liste.size():
		if not bool(liste[i].get("played", false)):
			premier = i
			break
	# Deux rencontres jouées au plus avant la prochaine ; une seule ligne : la prochaine rencontre elle-même.
	var debut := clampi(premier - mini(2, maxi(0, nombre - 1)), 0, maxi(0, liste.size() - nombre))
	return liste.slice(debut, debut + nombre)

static func _calendrier(card: Panel, app: Control, w: float, h: float) -> void:
	var pc := pas_calendrier()
	var defi_c: Dictionary = Defi.defi(app.model) if Defi.variante == "C" else {}
	var nombre := int((h - tete_h() - entete_tableau() - 4.0) / pc) - (1 if not defi_c.is_empty() else 0)
	var liste := fenetre_calendrier(app.model, maxi(1, nombre))
	var own: Variant = app.model.get("club", {}).get("id")
	var next := P.next_fixture(app.model)
	var y := tete_h()
	var cols := _colonnes(w, [["DATE", 66.0, HORIZONTAL_ALIGNMENT_LEFT], ["CLUB", -1.0, HORIZONTAL_ALIGNMENT_LEFT], ["LIEU", 46.0, HORIZONTAL_ALIGNMENT_CENTER], ["RÉSULTAT", 96.0, HORIZONTAL_ALIGNMENT_CENTER]])
	# Noms entiers : si le plus long ne tient pas, les autres colonnes se resserrent à leur contenu (jamais un nom coupé).
	var plus_long := 0.0
	for f: Dictionary in liste: plus_long = maxf(plus_long, lw(G.club_name(Office.fixture_opponent(app.model, f)), 17, 700))
	if cols[1].w < plus_long:
		var w_date := maxf(lw("DATE", 13, 600), lw("00/00", 16, 700)) + 4.0
		var w_lieu := maxf(lw("LIEU", 13, 600), lw("N", 16, 700)) + 4.0
		var w_res := maxf(lw("RÉSULTAT", 13, 600), lw("00:00", 17, 800)) + 4.0
		cols = _colonnes(w, [["DATE", w_date, HORIZONTAL_ALIGNMENT_LEFT], ["CLUB", -1.0, HORIZONTAL_ALIGNMENT_LEFT], ["LIEU", w_lieu, HORIZONTAL_ALIGNMENT_CENTER], ["RÉSULTAT", w_res, HORIZONTAL_ALIGNMENT_CENTER]])
	_entete(card, cols, y)
	y += entete_tableau()
	if not defi_c.is_empty():
		Defi.ligne_calendrier(card, app, Rect2(10, y + 1, w - 20, pc - 2), defi_c)
		y += pc
	if liste.is_empty(): _t(card, 20, y + 30, TIRET, 20, Charte.IVOIRE_3)
	for i in liste.size():
		var f: Dictionary = liste[i]
		var ry := y + i * pc
		var base := ry + (pc - lh(17)) / 2.0 + asc(17)
		var adv := Office.fixture_opponent(app.model, f)
		if not next.is_empty() and f.get("id") == next.get("id"): D.rect(card, Rect2(10, ry + 1, w - 20, pc - 2), Color(Charte.SELECTION, .95), 4)
		var fixture := f
		_ligne(card, Rect2(10, ry + 1, w - 20, pc - 2), func(): ouvrir_match(app, fixture), "OfficeCalendrier%d" % (i + 1), G.club_name(adv) + " · " + date_breve(str(f.get("date", ""))))
		_t(card, cols[0].x, base, date_breve(str(f.get("date", ""))), 16, Charte.IVOIRE_2, 700, cols[0].w)
		_t(card, cols[1].x, base, G.club_name(adv), 17, Charte.IVOIRE, 700, cols[1].w)
		var lieu := P.fixture_location_kind(f, own)
		_t(card, cols[2].x + cols[2].w / 2.0, base, {"home": "D", "away": "E", "neutral": "N"}.get(lieu, TIRET), 16, Charte.IVOIRE_2, 700, cols[2].w, HORIZONTAL_ALIGNMENT_CENTER)
		var score: Variant = f.get("score")
		if bool(f.get("played", false)) and score is Array and score.size() == 2:
			var nous_dom: bool = f.get("home", {}).get("id") == own
			var pour := int(score[0] if nous_dom else score[1])
			var contre := int(score[1] if nous_dom else score[0])
			var c := VERT if pour > contre else ROUGE if pour < contre else Charte.IVOIRE_2
			_t(card, cols[3].x + cols[3].w / 2.0, base, "%d-%d" % [pour, contre], 17, c, 800, cols[3].w, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var heure := str(f.get("kickoffLocal", ""))
			_t(card, cols[3].x + cols[3].w / 2.0, base, heure if heure.length() >= 4 else TIRET, 16, Charte.IVOIRE_2, 700, cols[3].w, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------------------------------------
# Mes joueurs (statistiques de saison du moteur : notes de match)
# ---------------------------------------------------------------------------------------------------------

static func pas_stat() -> float:
	return atteinte(maxf(48.0, lh(14, 600) + lh(18, 800) + 10.0))

## [{libelle, joueur, valeur}] : meilleure note, essais, points, plaquages, mètres (seulement si non nul).
static func meilleurs(model: Dictionary) -> Array:
	var joueurs: Variant = NotesMatch.bilan(model).get("joueurs", {})
	if not joueurs is Dictionary or joueurs.is_empty(): return []
	var sortie: Array = []
	for crit: Array in [["Meilleure note", "moyenne", true], ["Essais", "essais", false], ["Points au pied et en jeu", "points", false], ["Plaquages", "plaquages", false], ["Mètres gagnés", "metres", false]]:
		var meilleur_id := ""
		var meilleur := -1.0
		for id: String in joueurs:
			var j: Variant = joueurs[id]
			if not j is Dictionary or int(j.get("matchs", 0)) <= 0 or not _num(j.get(crit[1])): continue
			if P.player(model, id).is_empty(): continue
			if float(j[crit[1]]) > meilleur:
				meilleur = float(j[crit[1]])
				meilleur_id = id
		if meilleur_id.is_empty() or meilleur <= 0.0: continue
		sortie.append({"libelle": crit[0] if crit[1] != "points" else "Points", "joueur": P.player(model, meilleur_id), "valeur": texte_note(meilleur) if crit[2] else G.n(roundi(meilleur))})
	return sortie

static func _mes_joueurs(card: Panel, app: Control, w: float, h: float, liste: Array) -> void:
	var ps := pas_stat()
	var y := tete_h()
	var nombre := mini(liste.size(), int((h - y - 4.0) / ps))
	for i in nombre:
		var s: Dictionary = liste[i]
		var p: Dictionary = s.joueur
		var ry := y + i * ps
		if i > 0: D.line(card, Vector2(16, ry), Vector2(w - 16, ry), Color(Charte.FILET, .7))
		_ligne(card, Rect2(10, ry + 1, w - 20, ps - 2), func(): ouvrir_joueur(app, str(p.id)), "OfficeStat%d" % (i + 1), "%s · %s" % [s.libelle, p.get("name", "")])
		var cote := minf(40.0, ps - 10.0)
		_portrait_cercle(card, Rect2(20, ry + (ps - cote) / 2.0, cote, cote), p)
		var x := 20.0 + cote + 12.0
		var vw := lw(str(s.valeur), 26, 800) + 6.0
		var haut := ry + (ps - lh(14, 600) - lh(18, 800)) / 2.0
		_t(card, x, haut + asc(14, 600), str(s.libelle), 14, Charte.IVOIRE_3, 600, w - 30 - x - vw)
		_t(card, x, haut + lh(14, 600) + asc(18, 800), str(p.get("name", "")), 18, Charte.IVOIRE, 800, w - 30 - x - vw)
		_t(card, w - 20, ry + (ps - lh(26, 800)) / 2.0 + asc(26, 800), str(s.valeur), 26, Charte.IVOIRE, 800, vw, HORIZONTAL_ALIGNMENT_RIGHT)

# ---------------------------------------------------------------------------------------------------------
# Prochain adversaire (ce que le jeu montre déjà : club, lieu, date, rang, forme)
# ---------------------------------------------------------------------------------------------------------

static func adversaire_h() -> float:
	return tete_h() + maxf(64.0, lh(24, 800) + lh(15, 600) + 10.0) + 2.0 * pas(34.0, 17) + 8.0

static func _adversaire(card: Panel, app: Control, w: float, h: float) -> void:
	var y := tete_h() + 4.0
	var live := Office.live_match(app.model)
	if not live.is_empty():
		var titre := _t(card, 20, y + asc(18), str(live.heading), 18, ORANGE, 800, w - 40)
		titre.name = "OfficeLiveHeading"
		var score := _t(card, 20, y + lh(18) + asc(30, 800), str(live.score), 30, Charte.IVOIRE, 800, w - 40)
		score.name = "OfficeLiveScore"
		var etat := _t(card, 20, y + lh(18) + lh(30, 800) + asc(16, 600), str(live.state), 16, Charte.IVOIRE_2, 600, w - 40)
		etat.name = "OfficeLiveState"
		_ligne(card, Rect2(10, y, w - 20, h - y - 6), func(): app._navigate("Match"), "OfficeLiveOpen", "Match en cours")
		return
	var next := prochain_match(app.model)
	if next.is_empty():
		_ligne(card, Rect2(10, y, w - 20, pas(40, 20)), func(): app._navigate("Calendrier"), "OfficeCalendarAction", "Calendrier")
		_t(card, 20, y + pas(40, 20) / 2.0 + asc(20) * .4, TIRET, 20, Charte.IVOIRE_3)
		return
	var adv := adversaire_de(app.model, next)
	var own: Variant = notre_id(app.model, next)
	var selection := Amicaux.selection(next)
	var bloc := maxf(64.0, lh(24, 800) + lh(15, 600) + 10.0)
	# Amical : ni dossier adverse ni avant-match (comme l'ancienne affiche) ; le bloc reste informatif.
	var match_amical := est_amical(app.model, next) or selection
	if not match_amical: _ligne(card, Rect2(10, y, w - 20, bloc), func(): ouvrir_club(app, adv), "OfficeOpponentFileAction", G.club_name(adv))
	var ec := minf(56.0, bloc - 8.0)
	_blason_couleurs(card, adv, Rect2(20, y + (bloc - ec) / 2.0, ec, ec)).name = "OfficeOpponentCrest"
	var x := 20.0 + ec + 12.0
	var haut := y + (bloc - lh(24, 800) - lh(15, 600)) / 2.0
	var lieu: String = {"home": "domicile", "away": "extérieur", "neutral": "terrain neutre"}.get(P.fixture_location_kind(next, own), "")
	# Derby : la pastille « DERBY » (même élément que partout) se pose à droite du nom, qui lui laisse sa place.
	var derby := not match_amical and P.is_derby(app.model)
	var place_derby := 110.0 if derby else 0.0
	var nom := _t(card, x, haut + asc(24, 800), G.club_name(adv), 24, Charte.IVOIRE, 800, w - 24 - x - place_derby)
	nom.name = "OfficeScheduledOpponent"
	if derby:
		var puce := D.derby_chip(card, Rect2(w - 20 - 98, haut + (lh(24, 800) - 30.0) / 2.0, 98, 30))
		puce.tooltip_text = ""
		puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var quand := P.fixture_date(next)
	var amical := "%s %d/%d" % [CompetitionTag.texte("amical", app.model), int(next.get("numero", 1)), int(next.get("total", 1))] if match_amical and not selection else ""
	if selection: amical = CompetitionTag.texte(str(next.get("international", {}).get("competitionId", "")), app.model)
	var detail := " · ".join([amical, quand, lieu].filter(func(t: String): return not t.is_empty()))
	# Ligne trop longue (amical en petite fenêtre) : le lieu, puis l'heure, s'effacent plutôt que de couper.
	if lw(detail, 15, 600) > w - 24 - x: detail = " · ".join([amical, quand].filter(func(t: String): return not t.is_empty()))
	if lw(detail, 15, 600) > w - 24 - x: detail = " · ".join([amical, quand.get_slice(" · ", 0)].filter(func(t: String): return not t.is_empty()))
	_t(card, x, haut + lh(24, 800) + asc(15, 600), detail, 15, Charte.IVOIRE_2, 600, w - 24 - x).name = "OfficeFixtureDate"
	y += bloc + 4.0
	var row := _ligne_club(app.model, adv.get("id"))
	var pl := pas(34.0, 17)
	if not row.is_empty() and bool(row.get("standingsOpen", true)):
		_ligne(card, Rect2(10, y, w - 20, pl), func(): Office.open_current_standings(app), "OfficeStandingsAction", "Classement")
		var b := y + (pl - lh(17)) / 2.0 + asc(17)
		_t(card, 20, b, "Classement", 16, Charte.IVOIRE_3, 600, 160)
		_t(card, w - 20, b, "%se · %s pts" % [G.n(row.get("rank", TIRET)), G.n(row.get("points", 0))], 18, Charte.IVOIRE, 800, 200, HORIZONTAL_ALIGNMENT_RIGHT)
		y += pl
		var forme: Array = row.get("form", []) if row.get("form") is Array else []
		if not forme.is_empty() and not match_amical:
			_ligne(card, Rect2(10, y, w - 20, pl), func(): ouvrir_club(app, adv), "OfficeOpponentForm", "Forme")
			_t(card, 20, y + (pl - lh(17)) / 2.0 + asc(17), "Forme", 16, Charte.IVOIRE_3, 600, 120)
			var n := mini(5, forme.size())
			var d := minf(26.0, pl - 8.0)
			for i in n:
				var lettre := str(forme[i])
				var c: Color = VERT if lettre == "V" else ROUGE if lettre == "D" else Charte.IVOIRE_2
				var px := w - 20 - (n - i) * (d + 5.0)
				D.rect(card, Rect2(px, y + (pl - d) / 2.0, d, d), c, 999)
				_t(card, px + d / 2.0, y + (pl - d) / 2.0 + d / 2.0 + asc(14, 800) * .36, lettre, 14, Charte.PANNEAU, 800, d, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------------------------------------
# Infirmerie : indisponibles puis joueurs à surveiller
# ---------------------------------------------------------------------------------------------------------

static func pas_infirmerie() -> float:
	return atteinte(maxf(30.0, lh(17) + 6.0))

static func infirmerie(model: Dictionary) -> Array:
	var blesses: Array = []
	var surveilles: Array = []
	for p: Dictionary in model.get("squad", []):
		var e := etat_joueur(p)
		if e == "blesse": blesses.append(p)
		elif e == "fatigue": surveilles.append(p)
	blesses.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.get("injury", 0)) > float(b.get("injury", 0)))
	surveilles.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.get("condition", 100)) < float(b.get("condition", 100)))
	return blesses + surveilles

static func _bloc_infirmerie(card: Panel, app: Control, w: float, h: float, liste: Array) -> void:
	var pi := pas_infirmerie()
	var y := tete_h()
	if liste.is_empty():
		_t(card, 20, y + pi / 2.0 + asc(18) * .4, TIRET, 18, Charte.IVOIRE_3)
		return
	var place := maxi(1, int((h - y - 4.0) / pi))
	var nombre := mini(liste.size(), place)
	# Liste plus longue que le bloc : la dernière ligne dit combien restent (« +N »), et ouvre l'Effectif.
	if liste.size() > place and place > 1:
		nombre = place - 1
		var ry_plus := y + nombre * pi
		var restants := liste.size() - nombre
		_ligne(card, Rect2(10, ry_plus, w - 20, pi), func(): app._navigate("Effectif"), "OfficeInfirmeriePlus", "%d autres · Effectif" % restants)
		_t(card, 20, ry_plus + (pi - lh(17)) / 2.0 + asc(17), "+%d" % restants, 17, Charte.IVOIRE_2, 800, w - 40)
	for i in nombre:
		var p: Dictionary = liste[i]
		var ry := y + i * pi
		var e := etat_joueur(p)
		var valeur := absence(p) if e == "blesse" else condition(p)
		_ligne(card, Rect2(10, ry, w - 20, pi), func(): ouvrir_joueur(app, str(p.id)), "OfficeInfirmerie%d" % (i + 1), "%s · %s" % [p.get("name", ""), valeur])
		var b := ry + (pi - lh(17)) / 2.0 + asc(17)
		var vw := lw(valeur, 17, 800) + 4.0
		_t(card, w - 20, b, valeur, 17, ROUGE if e == "blesse" else couleur_condition(p), 800, vw, HORIZONTAL_ALIGNMENT_RIGHT)
		_t(card, 20, b, _nom_court(str(p.get("name", ""))), 17, Charte.IVOIRE, 800, w - 50 - vw)

# ---------------------------------------------------------------------------------------------------------
# Entraînement : les 7 jours à partir d'aujourd'hui (séances du programme, jour de match)
# ---------------------------------------------------------------------------------------------------------

static func entrainement_h() -> float:
	return tete_h() + atteinte(maxf(64.0, lh(14, 800) + lh(14, 700) + 14.0)) + 10.0

static func semaine(model: Dictionary) -> Array:
	var debut := aujourdhui(model)
	if debut.is_empty(): return []
	var seances: Array = model.get("calendarPlanning", {}).get("sessions", []) if model.get("calendarPlanning") is Dictionary else []
	var matchs: Dictionary = {}
	for f: Dictionary in nos_matchs(model): matchs[str(f.get("date", ""))] = f
	var sortie: Array = []
	for i in 7:
		var d := decaler(debut, i)
		var kind := ""
		var libelle := ""
		var fait := false
		if matchs.has(d):
			kind = "match"; libelle = "Match"; fait = bool(matchs[d].get("played", false))
		else:
			for s: Variant in seances:
				if s is Dictionary and str(s.get("date", "")) == d:
					kind = str(s.get("kind", "")); libelle = str(s.get("label", MOTS_SEANCE.get(kind, ""))); fait = bool(s.get("completed", false))
					break
		sortie.append({"date": d, "kind": kind, "libelle": libelle, "fait": fait, "jour": jour_semaine(d)})
	return sortie

static func _entrainement(card: Panel, app: Control, w: float, h: float, jours: Array) -> void:
	var y := tete_h() + 2.0
	var th := h - y - 8.0
	var tw := (w - 28.0 - 4.0 * 6) / 7.0
	# Mots courts sous la lettre du jour s'ils tiennent tous ; sinon la couleur seule (la séance est dans l'infobulle).
	var avec_mot := true
	for j: Dictionary in jours:
		var mot := str(MOTS_SEANCE.get(j.kind, TIRET)) if not str(j.kind).is_empty() else TIRET
		if lw(mot, 13, 700) > tw - 6.0: avec_mot = false
	for i in jours.size():
		var j: Dictionary = jours[i]
		var r := Rect2(14.0 + i * (tw + 4.0), y, tw, th)
		var c: Color = COULEURS_SEANCE.get(str(j.kind), Charte.PANNEAU_3)
		var fond := D.rect(card, r, Color(c, .35 if j.fait else .9) if not str(j.kind).is_empty() else Charte.PANNEAU_3, 7)
		fond.name = "OfficeJour%d" % (i + 1)
		if i == 0: D.rect(card, r, Color.TRANSPARENT, 7, Charte.IVOIRE).name = "OfficeJourAujourdhui"
		var aide := "%s %s · %s" % [JOURS_COURTS_MIN[maxi(0, int(j.jour))], date_breve(str(j.date)), str(j.libelle) if not str(j.libelle).is_empty() else TIRET]
		_ligne(card, r, func(): ouvrir_entrainement(app), "OfficeJourSeance%d" % (i + 1), aide)
		var encre := Charte.PANNEAU if not str(j.kind).is_empty() and not j.fait else Charte.IVOIRE
		var lettre: String = JOURS_LETTRE[int(j.jour)] if int(j.jour) >= 0 else TIRET
		_t(card, r.position.x + tw / 2.0, r.position.y + 6.0 + asc(14, 800), lettre, 14, encre, 800, tw - 4.0, HORIZONTAL_ALIGNMENT_CENTER)
		if avec_mot:
			var mot := str(MOTS_SEANCE.get(j.kind, TIRET)) if not str(j.kind).is_empty() else TIRET
			_t(card, r.position.x + tw / 2.0, r.end.y - 6.0 - lh(13) + asc(13), mot, 13, encre, 700, tw - 4.0, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------------------------------------
# Le club : une ligne par service, chiffre du moteur, porte vers l'écran
# ---------------------------------------------------------------------------------------------------------

static func pas_club() -> float:
	return atteinte(maxf(32.0, lh(17) + 6.0))

## [libellé, valeur, couleur, action, id] ; une ligne n'existe que si le moteur donne sa donnée.
static func lignes_club(app: Control) -> Array:
	var model: Dictionary = app.model
	var sortie: Array = []
	var recrutement: Variant = model.get("decisions", {}).get("recruitment") if model.get("decisions") is Dictionary else null
	if recrutement is Dictionary and recrutement.get("reports") is Array:
		var n: int = recrutement.reports.size()
		sortie.append(["Recrutement", P.plural(n, "rapport", "rapports"), Charte.IVOIRE, func(): app._navigate("Recrutement"), "OfficeClubRecrutement"])
	var ventes: Variant = model.get("sales")
	if ventes is Dictionary and ventes.get("offers") is Array:
		var n: int = ventes.offers.size()
		sortie.append(["Offres reçues", G.n(n), ORANGE if n > 0 else Charte.IVOIRE, func():
			app.set_meta("open_player_sales", true)
			app._navigate("Recrutement"), "OfficeClubOffres"])
	var fins := P.contracts_ending(model).size()
	sortie.append(["Fins de contrat", G.n(fins), ORANGE if fins > 0 else Charte.IVOIRE, func(): Office.open_roster_contracts(app), "OfficeClubContrats"])
	var meta: Dictionary = model.get("meta", {})
	if _num(meta.get("trust")): sortie.append(["Direction", "conseil %d" % roundi(float(meta.trust)), Charte.CONFIANCE, func(): app._navigate("Club"), "OfficeClubDirection"])
	if _num(meta.get("morale")): sortie.append(["Vestiaire", "moral %d" % roundi(float(meta.morale)), Charte.MORAL, func(): app._navigate("Vestiaire"), "OfficeClubVestiaire"])
	var jeunes: Variant = model.get("clubLife", {}).get("youthDevelopment") if model.get("clubLife") is Dictionary else null
	# Les jeunes du centre (U18 + U21) : la liste de la Formation, pas le suivi qui compte aussi les jeunes professionnels.
	var du_centre: Variant = model.get("decisions", {}).get("development", {}).get("academy") if model.get("decisions") is Dictionary else null
	if jeunes is Dictionary and bool(jeunes.get("available", false)) and du_centre is Array:
		sortie.append(["Formation", P.plural(du_centre.size(), "jeune", "jeunes"), Charte.IVOIRE, func(): app._navigate("Formation"), "OfficeClubFormation"])
	if model.get("international") is Dictionary and not model.international.is_empty():
		var appeles := 0
		for p: Dictionary in model.get("squad", []):
			if U.indisponibilite(p) == "selection": appeles += 1
		sortie.append(["Sélections", P.plural(appeles, "appelé", "appelés"), Charte.IVOIRE, func(): app._navigate("Sélections"), "OfficeClubSelections"])
	return sortie

static func _club(card: Panel, app: Control, w: float, h: float, lignes: Array) -> void:
	var pc := pas_club()
	var y := tete_h()
	var nombre := mini(lignes.size(), int((h - y - 4.0) / pc))
	for i in nombre:
		var l: Array = lignes[i]
		var ry := y + i * pc
		_ligne(card, Rect2(10, ry, w - 20, pc), l[3], str(l[4]), "%s · %s" % [l[0], l[1]])
		var b := ry + (pc - lh(17)) / 2.0 + asc(17)
		var vw := lw(str(l[1]), 17, 800) + 4.0
		_t(card, w - 20, b, str(l[1]), 17, l[2], 800, vw, HORIZONTAL_ALIGNMENT_RIGHT)
		_t(card, 20, b, str(l[0]), 17, Charte.IVOIRE, 800, w - 50 - vw)
