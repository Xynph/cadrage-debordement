extends RefCounted
## Compétitions › Archives : « La courbe des saisons » (maquette B choisie par Léo, 07/12/2026,
## captures/audit-esthetique-20261207/maquettes/classements-archives/B.png).
## Haut : le rang de fin de saison du club en courbe, une colonne par saison teintée de la couleur de sa division, le
## champion de la division au-dessus, la montée ou la descente entre deux saisons, la Coupe sous la saison ; la saison en
## cours vit en pointillés. Six colonnes ; au-delà (jusqu'à 15 saisons détaillées, puis le relevé compact) : flèches.
## Bas : le classement de la saison choisie (évolution par rapport à la saison d'avant, lignes finales si la saison a été
## archivée en détail, `detail` de world-career.cjs), le podium, les phases finales, la Coupe, les mouvements et les titres.
## Une saison archivée sans détail montre ce qu'on a (rang, évolution, champion, finaliste), rien d'inventé.
## Un clic sur une saison la choisit ; écussons, noms et lignes ouvrent la fiche du club.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Zones = preload("res://ui/immersive08/standings_zones.gd")
const Tag = preload("res://ui/competition_tag.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const NationaleArchive = preload("res://ui/immersive08/nationale_archive.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const Club = preload("res://ui/club_views.gd")
const Monde = preload("res://ui/immersive08/dans_le_monde.gd")
const Actus = preload("res://ui/immersive08/dans_le_monde_actus.gd")

const W := 2248.0
const GAUCHE := 1500.0
const ECART := 24.0
const DROITE := 724.0
const COLONNES := 6
const HAUT := 80.0          ## haut du panneau de la courbe
const COURBE_H := 360.0
const BAS := 460.0          ## haut des deux panneaux du bas
const FIN := 1230.0         ## bas de la page (la page tient sans défilement)
const CLE := "competition_archives"
const PHASES := ["elimination", "barrage", "r16", "quarter", "semi", "final"]
const PASSAGES := ["access", "promotion"]  ## accession Top 14 / Pro D2 ou Pro D2 / Nationale, barrages japonais
const CUPS := ["champions", "challenge"]
const COURT := {"pool": "Poules", "r16": "8e de finale", "quarter": "¼ de finale", "semi": "½ finale", "final": "Finale", "barrage": "Barrage", "elimination": "Barrage", "access": "Accession", "promotion": "Barrages", "third-place": "3e place"}

# ---- Données -------------------------------------------------------------------------------------------------------

static func _i(v: Variant) -> int:
	# Le modèle vivant donne champion et finaliste comme fiche de club, les archives comme identifiant.
	if v is Dictionary: return _i(v.get("id"))
	return int(v) if v is int or v is float else (int(v) if v is String and str(v).is_valid_int() else -1)

static func _ids(values: Variant) -> Array:
	var out: Array = []
	if values is Array:
		for v: Variant in values: out.append(_i(v))
	return out

## Saisons dans l'ordre : relevé compact (au-delà de 15), archives détaillées, puis la saison en cours.
## Chaque saison : season, standings {ligue: [ids]}, champions {ligue: id}, finalists, movement, europe, detail, kind.
static func saisons(page) -> Array:
	var model: Dictionary = page.app.model
	var archives: Variant = model.get("archives", {})
	if not archives is Dictionary: archives = {}
	var out: Array = []
	for y: Variant in archives.get("annualResults", []):
		if y is Dictionary: out.append(_normaliser(y, "releve"))
	for y: Variant in archives.get("seasons", []):
		if y is Dictionary: out.append(_normaliser(y, "archive"))
	out.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.season) < int(b.season))
	var courante = _courante(page)
	if not courante.is_empty() and (out.is_empty() or int(out[-1].season) < int(courante.season)): out.append(courante)
	return out

static func _normaliser(y: Dictionary, kind: String) -> Dictionary:
	var champions = {}
	var brut: Variant = y.get("champions", {})
	if brut is Array:
		for t: Variant in brut:
			if t is Dictionary and t.get("clubId") != null: champions[str(t.get("leagueId", ""))] = _i(t.clubId)
	elif brut is Dictionary:
		for id: Variant in brut:
			if brut[id] != null: champions[str(id)] = _i(brut[id])
	var finalists = {}
	var fb: Variant = y.get("finalists", {})
	if fb is Dictionary:
		for id: Variant in fb:
			if fb[id] != null: finalists[str(id)] = _i(fb[id])
	var europe: Variant = y.get("europe", {})
	if not europe is Dictionary: europe = {}
	for cup: String in CUPS:
		var e: Variant = europe.get(cup)
		if e is Dictionary:
			if e.get("champion") != null and not champions.has(cup): champions[cup] = _i(e.champion)
			if e.get("finalist") != null and not finalists.has(cup): finalists[cup] = _i(e.finalist)
	var standings = {}
	var sb: Variant = y.get("standings", {})
	if sb is Dictionary:
		for id: Variant in sb: standings[str(id)] = _ids(sb[id])
	var detail: Variant = y.get("detail")
	return {"season": _i(y.get("season", 0)), "standings": standings, "champions": champions, "finalists": finalists,
		"movement": y.get("movement", {}) if y.get("movement") is Dictionary else {}, "europe": europe,
		"detail": detail if detail is Dictionary else {}, "kind": kind, "source": y}

## Saison en cours : classements vivants (rangs, lignes) des championnats du modèle.
static func _courante(page) -> Dictionary:
	var model: Dictionary = page.app.model
	var season = _i(model.get("meta", {}).get("season", 0))
	if season <= 0: return {}
	var standings = {}
	var lignes = {}
	var champions = {}
	var finalists = {}
	var ouvert = false
	var europe = {}
	for l: Variant in model.get("leagues", []):
		if not l is Dictionary: continue
		if l.has("pools"):
			# Coupe d'Europe : poules, qualifiés et vainqueur, comme dans les archives.
			var poules: Array = []
			for pool: Variant in l.get("pools", []):
				if pool is Dictionary: poules.append(_ids(pool.get("rows", [])))
				elif pool is Array: poules.append(_ids(pool))
			europe[str(l.id)] = {"pools": poules, "seeds": _ids(l.get("seeds", []))}
			if l.get("champion") != null: champions[str(l.id)] = _i(l.champion)
			if l.get("finalist") != null: finalists[str(l.id)] = _i(l.finalist)
			continue
		var rows: Array = l.get("rows", []).duplicate()
		for r: Variant in rows:
			if r is Dictionary and r.get("standingsOpen", false) == true: ouvert = true
		rows.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("rank", 99)) < int(b.get("rank", 99)))
		standings[str(l.id)] = rows.map(func(r: Dictionary): return _i(r.id))
		lignes[str(l.id)] = rows
		if l.get("champion") != null: champions[str(l.id)] = _i(l.champion)
		if l.get("finalist") != null: finalists[str(l.id)] = _i(l.finalist)
	# Montées et descentes déjà décidées (Élite / Accession), Nationale et Japon : projetés par le moteur.
	var mouvement: Variant = model.get("mouvementMonde")
	var source = {}
	if model.get("nationalePromotion") is Dictionary: source.nationale = model.nationalePromotion
	if model.get("japanPromotion") is Dictionary: source.japan = model.japanPromotion
	return {"season": season, "standings": standings, "champions": champions, "finalists": finalists,
		"movement": mouvement if mouvement is Dictionary else {}, "europe": europe, "detail": {}, "kind": "courante",
		"lignes": lignes, "ouvert": ouvert, "source": source}

## Avant le premier match, l'ordre du classement n'est pas un rang : rien à placer ni à comparer.
static func classee(saison: Dictionary) -> bool:
	return saison.get("ouvert", true) == true

static func ligue_du_club(saison: Dictionary, club_id: int) -> String:
	for id: String in saison.standings:
		if club_id in saison.standings[id]: return id
	return ""

static func rang(saison: Dictionary, ligue: String, club_id: int) -> int:
	if not classee(saison): return 0
	var table: Array = saison.standings.get(ligue, [])
	return table.find(club_id) + 1

## Rang d'arrivée en phase finale de la Coupe : [libellé, match (ko) du dernier tour ou []]. Rien si le club n'y était pas.
static func parcours_coupe(saison: Dictionary, club_id: int, page = null) -> Dictionary:
	for cup: String in CUPS:
		var e: Variant = saison.europe.get(cup)
		if not e is Dictionary: continue
		var engage = false
		for pool: Variant in e.get("pools", []):
			if club_id in _ids(pool): engage = true
		if not engage: continue
		var dernier: Array = []
		for k: Variant in _ko_tous(saison, page):
			if k is Array and k.size() == 7 and str(k[0]) == cup and club_id in [_i(k[2]), _i(k[3])]: dernier = k
		var libelle = "Poules"
		if saison.champions.get(cup) == club_id: libelle = "Vainqueur"
		elif saison.finalists.get(cup) == club_id: libelle = "Finale"
		elif not dernier.is_empty(): libelle = str(COURT.get(str(dernier[1]), str(dernier[1])))
		elif club_id in _ids(e.get("seeds", [])): libelle = "Phase finale"
		return {"cup": cup, "libelle": libelle, "match": dernier}
	return {}

# ---- Page ----------------------------------------------------------------------------------------------------------

static func etat(page) -> Dictionary:
	if not page.app.management_ui.get(CLE) is Dictionary: page.app.management_ui[CLE] = {}
	return page.app.management_ui[CLE]

static func construire(page) -> float:
	var titre = D.text(page, 230, 48, "LE CARNET DES SAISONS", 46, C.IVORY, 800, 1200)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "CompetitionPageTitle"
	var club_id = _i(page.own.get("id", -1))
	var liste = saisons(page)
	var st = etat(page)
	var total = liste.size()
	var debut = clampi(int(st.get("offset", maxi(0, total - COLONNES))), 0, maxi(0, total - COLONNES))
	st.offset = debut
	var choisie = -1
	for i in total:
		if int(liste[i].season) == int(st.get("season", -1)): choisie = i
	if choisie < 0:
		# Par défaut : la dernière saison close, sinon la saison en cours.
		choisie = total - 1
		if total >= 2 and liste[-1].kind == "courante": choisie = total - 2
	if choisie >= 0 and (choisie < debut or choisie >= debut + COLONNES): choisie = clampi(choisie, debut, mini(total, debut + COLONNES) - 1)
	var conteneur = Control.new()
	conteneur.name = "SeasonArchives"
	conteneur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(conteneur)
	D.place(conteneur, Rect2(0, 0, W, FIN))
	var cadre = D.rect(conteneur, Rect2(0, HAUT, W, COURBE_H), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	cadre.name = "CompetitionArchivesPage"
	if total == 1 and liste[0].kind == "courante": _premiere(page, cadre, liste[0], club_id)
	else: _courbe(page, cadre, liste, debut, choisie, club_id)
	var saison: Dictionary = liste[choisie] if choisie >= 0 else {}
	var precedente: Dictionary = liste[choisie - 1] if choisie >= 1 else {}
	# Le bas suit le championnat choisi (classements et phases finales de chaque championnat sont archivés) ;
	# une coupe ou un championnat absent cette saison-là : celui du club.
	var choix = str(page.league.get("id", ""))
	# Sans choix (le championnat du club) : la division du club cette saison-là.
	var du_club = ligue_du_club(saison, club_id) if not saison.is_empty() else ""
	# Choix explicite : fait dans le menu des archives, ou un autre championnat choisi au classement.
	var choisi_ailleurs: bool = str(st.get("ligue", "")) == choix or choix != str(page.state.get("club_league", choix))
	var ligue = choix if not saison.is_empty() and saison.standings.has(choix) and (choisi_ailleurs or du_club.is_empty()) else du_club
	if ligue.is_empty(): ligue = choix
	_classement(page, conteneur, saison, precedente, ligue, club_id)
	_droite(page, conteneur, saison, ligue, club_id)
	return FIN

## Saison courte « 2026-27 » pour les colonnes (le libellé complet reste dans le nom lu).
static func court(season: int) -> String:
	var label = G.season_label(season)
	var parts = label.split("-")
	if parts.size() == 2 and parts[0].length() == 4 and parts[1].length() == 4: return parts[0] + "-" + parts[1].substr(2)
	return label

static func _couleur(page, ligue: String) -> Color:
	return Tag.couleur(ligue, page.app.model) if not ligue.is_empty() else Charte.IVOIRE_2

static func _zones(page, ligue: String) -> Array:
	for l: Variant in page.app.model.get("leagues", []):
		if l is Dictionary and str(l.get("id")) == ligue and l.get("zones") is Array: return l.zones
	return []

static func _zone(zones: Array, r: int) -> Dictionary:
	for z: Variant in zones:
		if z is Dictionary and r >= int(z.get("from", 0)) and r <= int(z.get("to", 0)): return z
	return {}

static func _club(page, id: int) -> Dictionary:
	return page._target_club(page.app, str(id)) if id >= 0 else {}

static func _nom(page, id: int) -> String:
	var club = _club(page, id)
	return G.club_name(club) if not club.is_empty() else Club._archive_club(page.app, id)

## Écusson + nom cliquables vers la fiche du club (nom de nœud stable pour les tests et la navigation).
static func _club_lien(page, parent: Control, zone: Rect2, id: int, taille: int, couleur: Color, nom_noeud: String, ecusson := true, poids := 700) -> void:
	if id < 0: return
	var club = _club(page, id)
	var x = zone.position.x
	if ecusson and not club.is_empty():
		page._crest(parent, club, Rect2(x, zone.position.y + (zone.size.y - taille * 1.3) / 2.0, taille * 1.3, taille * 1.3))
		x += taille * 1.3 + 10
	var nom = _nom(page, id)
	var label = D.text(parent, x, zone.position.y + zone.size.y / 2.0 + taille * .36, nom, taille, couleur, poids, maxf(20.0, zone.end.x - x))
	label.name = nom_noeud + "_Nom"
	var bouton = page._entity_area(parent, zone, {"kind": "club", "id": str(id)}, nom_noeud, "Ouvrir le club · " + nom)
	if bouton != null: bouton.tooltip_text = nom

# ---- Première saison -----------------------------------------------------------------------------------------------

## Rien n'est archivé : la saison en cours en grand (stade, club, rang) et le trophée à gagner ; les suivantes, à venir, sur un fil.
static func _premiere(page, cadre: Control, s: Dictionary, club_id: int) -> void:
	var saison_id: int = int(s.season)
	var ligue: String = ligue_du_club(s, club_id)
	var h: float = 262.0
	var gauche: float = 1452.0
	var carte = D.rect(cadre, Rect2(20, 18, gauche, h), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	carte.name = "ArchiveSaison_%d" % saison_id
	Monde._image(carte, "actu-stade-%d" % (1 + posmod(saison_id, Actus.VARIANTES)), Rect2(0, 0, gauche, h), Charte.RAYON_CARTE)
	D.rect(carte, Rect2(0, 0, gauche, h), Color(Charte.NUIT, .55), Charte.RAYON_CARTE)
	var club = _club(page, club_id)
	if not club.is_empty(): Monde._crest(carte, club, Rect2(40, 32, 186, 198))
	var titre = D.text(carte, 262, 112, G.season_label(saison_id), 84, C.IVORY, 800, 620)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	D.fit_title(D.text(carte, 264, 176, _nom(page, club_id), 38, C.IVORY, 800, 620), 620, 50, 1, 26)
	D.chip(carte, Rect2(264, 196, 150, 40), "EN COURS", Charte.OR).name = "ArchiveEnCours"
	var club_data: Dictionary = page.app.model.get("club", {})
	var fait: String = str(club_data.get("goal", ""))
	if not fait.is_empty() and fait.length() <= 24: D.text(carte, 434, 225, fait, 26, Charte.IVOIRE_2, 700, 450)
	# Le rang, ou le premier coup d'envoi tant que personne n'a joué.
	var r: int = rang(s, ligue, club_id) if not ligue.is_empty() else 0
	var cx: float = gauche - 260.0
	if r > 0:
		var rond = D.rect(carte, Rect2(cx - 76, 34, 152, 152), Charte.PANNEAU, Charte.RAYON_PILULE, Charte.OR)
		rond.name = "ArchiveRang_%d" % saison_id
		var cerne = rond.get_theme_stylebox("panel") as StyleBoxFlat
		if cerne != null: cerne.set_border_width_all(maxi(3, C.px(6)))
		var chiffre = D.text(rond, 76, 106, str(r), 84, C.IVORY, 800, 140, HORIZONTAL_ALIGNMENT_CENTER)
		chiffre.name = "ArchiveRangChiffre_%d" % saison_id
		chiffre.add_theme_font_override("font", Charte.TITRE_GRAS)
		D.text(carte, cx, 232, "RANG ACTUEL", 26, C.IVORY, 800, 320, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var attente = Control.new()
		attente.name = "ArchiveRangAttente"
		attente.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(attente)
		D.place(attente, Rect2(cx - 220, 20, 440, 222))
		var date: String = _ouverture(page, club_id)
		D.text(attente, 220, 42, "PREMIER COUP D’ENVOI", 26, Charte.OR, 800, 430, HORIZONTAL_ALIGNMENT_CENTER)
		if not date.is_empty():
			D.text(attente, 220, 148, Monde._j_moins(page, date), 100, C.IVORY, 800, 430, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_FICHE)
			var jour: String = Monde.Reprise.day_text(date).replace(" 1 ", " 1er ")
			D.text(attente, 220, 200, jour.left(1).to_upper() + jour.substr(1), 32, C.IVORY, 800, 430, HORIZONTAL_ALIGNMENT_CENTER)
	_bouton_saison(page, carte, Rect2(0, 0, gauche, h), saison_id, ligue, r)
	# Le trophée du championnat.
	var x: float = gauche + 36.0
	var w: float = W - x - 20.0
	var coupe = D.rect(cadre, Rect2(x, 18, w, h), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	coupe.name = "ArchiveTrophee"
	if not ligue.is_empty():
		_image_trophee(coupe, ligue, Rect2(24, 14, 236, h - 28))
		var champion: int = s.champions.get(ligue, -1)
		var nom: String = _nom(page, champion) if champion >= 0 else Club.competition_name(ligue, page.app.model)
		var grand = D.fit_title(D.text(coupe, 290, 176, nom, 40, C.IVORY, 800, w - 310), w - 310, 88, 2, 26)
		D.text(coupe, 290, 124.0 - 42.0 * (int(grand.get_meta("fit_title_lines", 1)) - 1), "À GAGNER" if champion < 0 else "À NOUS" if champion == club_id else "GAGNÉ PAR", 26, Charte.OR, 800, w - 310)
		D.text(coupe, 290, 220, "%d clubs en course" % (s.standings[ligue] as Array).size(), 25, Charte.IVOIRE_2, 600, w - 310)
		page._entity_area(coupe, Rect2(0, 0, w, h), {"kind": "competition", "id": ligue}, "ArchiveTropheeLien", "Voir le classement")
	# Les saisons à venir : un fil, sans case vide.
	var pas: float = (W - 220.0) / (COLONNES - 1)
	D.rect(cadre, Rect2(110, 306, W - 220, 3), Charte.PANNEAU_3)
	for k in COLONNES:
		var px: float = 110.0 + k * pas
		var point = D.rect(cadre, Rect2(px - 10, 297, 20, 20), Charte.OR if k == 0 else Charte.PANNEAU, Charte.RAYON_PILULE, Charte.OR if k == 0 else Charte.IVOIRE_3)
		if k > 0: point.name = "ArchiveFantome_%d" % k
		D.text(cadre, px, 348, court(saison_id + k), 26, C.IVORY if k == 0 else Charte.IVOIRE_3, 700, 180, HORIZONTAL_ALIGNMENT_CENTER)

static func _image_trophee(parent: Control, competition: String, zone: Rect2) -> void:
	var image = TextureRect.new()
	image.texture = load("res://ui/entry_screens.gd")._trophy_texture(competition)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

## Prochaines rencontres de championnat, par club : {id: {date, adversaire, domicile}}.
static func _premieres_affiches(page) -> Dictionary:
	var out: Dictionary = {}
	for f: Dictionary in Actus.a_venir(page.app.model, Actus.ligues(page.app.model)):
		for k in 2:
			var moi: int = _i(f.home if k == 0 else f.away)
			if not out.has(moi): out[moi] = {"date": str(f.date), "adversaire": _i(f.away if k == 0 else f.home), "domicile": k == 0}
	return out

static func _ouverture(page, club_id: int) -> String:
	return str(_premieres_affiches(page).get(club_id, {}).get("date", ""))

# ---- Courbe --------------------------------------------------------------------------------------------------------

static func _courbe(page, cadre: Control, liste: Array, debut: int, choisie: int, club_id: int) -> void:
	var x0 = 96.0
	var largeur = (W - x0 - 64.0) / COLONNES
	var boite_y = 66.0
	var boite_h = 206.0
	var fin = mini(liste.size(), debut + COLONNES)
	# Échelle des rangs : la plus grande division montrée (16 au plus souvent).
	var maxi_rang = 14
	for i in range(debut, fin):
		var l = ligue_du_club(liste[i], club_id)
		if not l.is_empty(): maxi_rang = maxi(maxi_rang, liste[i].standings[l].size())
	var y_rang = func(r: int) -> float: return boite_y + 28.0 + (boite_h - 56.0) * float(r - 1) / float(maxi(1, maxi_rang - 1))
	# Axe : quelques rangs à gauche.
	for r: int in [1, 4, 7, 10, maxi_rang]:
		if r > maxi_rang: continue
		D.text(cadre, 86, y_rang.call(r) + 8, str(r), 20, Charte.IVOIRE_3, 600, 34, HORIZONTAL_ALIGNMENT_RIGHT)
	var points: Array = []
	for slot in COLONNES:
		var i = debut + slot
		var x = x0 + slot * largeur
		var zone_col = Rect2(x + 6, boite_y, largeur - 12, boite_h)
		if i >= liste.size():
			# Saison à venir : colonne fantôme.
			var ombre = D.rect(cadre, zone_col, Color(Charte.PANNEAU_2, .5), Charte.RAYON_CARTE)
			ombre.name = "ArchiveFantome_%d" % slot
			var futur: int = (int(liste[-1].season) if not liste.is_empty() else 0) + (i - liste.size() + 1)
			D.text(cadre, x + largeur / 2.0, boite_y + boite_h + 52, court(futur), 30, Charte.IVOIRE_3, 700, largeur - 20, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_GRAS)
			D.rect(cadre, Rect2(x + largeur / 2.0 - 60, 24, 120, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
			points.append({"x": x + largeur / 2.0, "fantome": true})
			continue
		var s: Dictionary = liste[i]
		var ligue = ligue_du_club(s, club_id)
		var teinte = _couleur(page, ligue)
		var choisi = i == choisie
		var col = D.rect(cadre, zone_col, Color(teinte, .10) if not ligue.is_empty() else Charte.PANNEAU_2, Charte.RAYON_CARTE, Charte.OR if choisi else Color(teinte, .25))
		col.name = "ArchiveSaison_%d" % int(s.season)
		if choisi:
			var style = col.get_theme_stylebox("panel") as StyleBoxFlat
			if style != null: style.set_border_width_all(maxi(2, C.px(3)))
		# Champion de la division au-dessus.
		var champion: int = s.champions.get(ligue if not ligue.is_empty() else str(page.league.get("id", "")), -1)
		# Archive sans classements (très ancienne projection) : le premier titre connu.
		if champion < 0 and s.standings.is_empty() and not s.champions.is_empty(): champion = int(s.champions.values()[0])
		if champion >= 0:
			page._icon(cadre, "trophy", Rect2(x + 14, 22, 26, 26), Charte.OR)
			_club_lien(page, cadre, Rect2(x + 46, 16, largeur - 60, 38), champion, 20, C.IVORY, "SeasonArchiveClub_%d" % champion if not _deja(cadre, "SeasonArchiveClub_%d" % champion) else "SeasonArchiveClub_%d_%d" % [champion, int(s.season)])
		elif s.kind == "courante":
			D.rect(cadre, Rect2(x + largeur / 2.0 - 60, 24, 120, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		# Saison et Coupe dessous.
		var label = D.text(cadre, x + 20, boite_y + boite_h + 52, court(int(s.season)), 30, C.IVORY if choisi else Charte.IVOIRE_2, 800, 150)
		label.add_theme_font_override("font", Charte.TITRE_GRAS)
		if s.kind == "courante":
			var pastille = D.chip(cadre, Rect2(x + largeur - 150, boite_y + boite_h + 26, 130, 34), "EN COURS", Charte.ROUGE)
			pastille.name = "ArchiveEnCours"
		else:
			var coupe = parcours_coupe(s, club_id, page)
			if not coupe.is_empty():
				var pastille = D.chip(cadre, Rect2(x + largeur - 170, boite_y + boite_h + 26, 158, 34), str(coupe.libelle).to_upper(), _couleur(page, coupe.cup))
				pastille.name = "ArchiveCoupe_%d" % int(s.season)
				pastille.tooltip_text = Club.competition_name(coupe.cup, page.app.model) + " · " + str(coupe.libelle)
				pastille.mouse_filter = Control.MOUSE_FILTER_PASS
		# Point du rang.
		var r = rang(s, ligue, club_id) if not ligue.is_empty() else 0
		if r <= 0 and s.kind == "courante":
			# Avant le premier match : la saison en cours rejoint la courbe fantôme, sans rang.
			points.append({"x": x + largeur / 2.0, "fantome": true, "courante": true})
		else:
			points.append({"x": x + largeur / 2.0, "y": y_rang.call(r) if r > 0 else 0.0, "rang": r, "courante": s.kind == "courante", "saison": s, "ligue": ligue})
		# La saison entière est un bouton : un clic la choisit.
		_bouton_saison(page, cadre, zone_col, int(s.season), ligue, r)
	# Lignes entre les points, puis les points par-dessus.
	for k in range(1, points.size()):
		var a: Dictionary = points[k - 1]
		var b: Dictionary = points[k]
		if a.get("fantome", false) or b.get("fantome", false) or int(a.rang) <= 0 or int(b.rang) <= 0: continue
		_trait(cadre, Vector2(a.x, a.y), Vector2(b.x, b.y), Charte.OR, b.courante)
		var sa: Dictionary = a.saison
		var mouvement = _mouvement(sa, a.ligue, b.ligue, club_id)
		if not mouvement.is_empty():
			var milieu = Vector2((a.x + b.x) / 2.0, (a.y + b.y) / 2.0)
			var monte: bool = mouvement == "MONTÉE"
			var couleur: Color = Charte.GAIN if monte else Charte.PERTE
			var fond = D.rect(cadre, Rect2(milieu.x - 78, milieu.y - 19, 156, 38), couleur, Charte.RAYON_PILULE)
			fond.name = "ArchiveMouvement_%d" % int(sa.season)
			Zones.mark(fond, "promotion-playoff" if monte else "relegation", Rect2(14, 11, 16, 16), Charte.NUIT)
			D.text(fond, 38, 27, mouvement, 21, Charte.NUIT, 800, 112)
	# Courbe fantôme : à plat sur le dernier rang connu, en pointillés (aucune trajectoire inventée).
	var dernier = {}
	for p: Dictionary in points:
		if not p.get("fantome", false) and int(p.get("rang", 0)) > 0: dernier = p
	# Aucun rang encore (première saison avant le premier match) : la courbe fantôme passe à mi-hauteur.
	if dernier.is_empty() and not points.is_empty(): dernier = {"x": points[0].x, "y": y_rang.call(int(ceil(maxi_rang / 2.0)))}
	var precedent: Dictionary = dernier
	for p: Dictionary in points:
		if not p.get("fantome", false) or float(p.x) < float(dernier.x): continue
		if p != dernier and float(p.x) > float(precedent.x): _trait(cadre, Vector2(precedent.x, dernier.y), Vector2(p.x, dernier.y), Charte.IVOIRE_3, true)
		var cercle = D.rect(cadre, Rect2(float(p.x) - 22, float(dernier.y) - 22, 44, 44), Color(0, 0, 0, 0), Charte.RAYON_PILULE, Charte.IVOIRE_2 if p.get("courante", false) else Charte.IVOIRE_3)
		if p.get("courante", false): cercle.name = "ArchiveRangAttente"
		precedent = p
	for p: Dictionary in points:
		if p.get("fantome", false) or int(p.get("rang", 0)) <= 0: continue
		var s: Dictionary = p.saison
		var titre: bool = s.champions.get(str(p.ligue)) == club_id
		var zone = _zone(_zones(page, str(p.ligue)), int(p.rang))
		var fond: Color = Charte.OR if titre or int(p.rang) == 1 else (Zones.tint(str(zone.kind)) if not zone.is_empty() else Charte.PANNEAU_3)
		var encre: Color = Charte.NUIT if fond != Charte.PANNEAU_3 else C.IVORY
		var cote = 52.0
		# Saison en cours : rond creux cerclé de la couleur de sa zone, ivoire hors zone (toujours lisible).
		var bord: Color = fond if fond != Charte.PANNEAU_3 else Charte.IVOIRE
		var rond = D.rect(cadre, Rect2(float(p.x) - cote / 2.0, float(p.y) - cote / 2.0, cote, cote), Charte.PANNEAU if p.courante else fond, Charte.RAYON_PILULE, bord if p.courante else Charte.PANNEAU)
		rond.name = "ArchiveRang_%d" % int(s.season)
		if p.courante:
			var cerne = rond.get_theme_stylebox("panel") as StyleBoxFlat
			if cerne != null: cerne.set_border_width_all(maxi(2, C.px(4)))
		var chiffre = D.text(rond, cote / 2.0, cote / 2.0 + 10, str(p.rang), 28, bord if p.courante else encre, 800, cote - 4, HORIZONTAL_ALIGNMENT_CENTER)
		chiffre.name = "ArchiveRangChiffre_%d" % int(s.season)
		chiffre.add_theme_font_override("font", Charte.TITRE_GRAS)
		if titre: page._icon(cadre, "trophy", Rect2(float(p.x) - 58, float(p.y) - 48, 34, 34), Charte.OR)
	# Plus de six saisons : flèches.
	if liste.size() > COLONNES:
		var avant = page._lien(cadre, Rect2(8, boite_y + boite_h / 2.0 - 30, 40, 60), "‹", func(): _decaler(page, -1), "ArchivesCourbePrevious", 40)
		avant.disabled = debut <= 0
		avant.tooltip_text = "Saisons précédentes"
		var apres = page._lien(cadre, Rect2(W - 56, boite_y + boite_h / 2.0 - 30, 40, 60), "›", func(): _decaler(page, 1), "ArchivesCourbeNext", 40)
		apres.disabled = debut >= liste.size() - COLONNES
		apres.tooltip_text = "Saisons suivantes"

static func _bouton_saison(page, cadre: Control, zone: Rect2, saison_id: int, ligue: String, r: int) -> void:
	var bouton = Button.new()
	bouton.name = "ArchiveChoisir_%d" % int(saison_id)
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.set_meta("immersive_style_applied", true)
	for look in ["normal", "hover", "pressed", "focus"]:
		var st = StyleBoxFlat.new()
		st.bg_color = Color(Charte.IVOIRE, .05) if look == "hover" else Color(0, 0, 0, 0)
		st.set_corner_radius_all(Charte.RAYON_CARTE)
		if look == "focus":
			st.border_color = Charte.IVOIRE
			st.set_border_width_all(maxi(2, C.px(2)))
		bouton.add_theme_stylebox_override(look, st)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var lu = "Saison " + G.season_label(saison_id) + (" · " + Club.competition_name(ligue, page.app.model) + " · " + str(r) + "e" if r > 0 else "")
	bouton.accessibility_name = lu
	bouton.tooltip_text = lu
	bouton.pressed.connect(func(): _choisir(page, saison_id))
	cadre.add_child(bouton)
	D.place(bouton, zone)

static func _deja(parent: Node, nom: String) -> bool:
	return parent.find_child(nom, true, false) != null

## Mouvement du club entre la saison `s` et la suivante : « MONTÉE », « DESCENTE » ou rien.
static func _mouvement(s: Dictionary, avant: String, apres: String, club_id: int) -> String:
	var m: Dictionary = s.movement
	if club_id in _ids(m.get("promoted", [])): return "MONTÉE"
	if club_id in _ids(m.get("relegated", [])): return "DESCENTE"
	if avant.is_empty() or apres.is_empty() or avant == apres: return ""
	if World.PROMOTION.get(avant) == apres: return "MONTÉE"
	if World.RELEGATION.get(avant) == apres: return "DESCENTE"
	return ""

## Trait entre deux points (unités du gabarit) ; pointillés pour la saison en cours et la courbe fantôme.
static func _trait(parent: Control, a: Vector2, b: Vector2, couleur: Color, pointille: bool) -> void:
	var longueur = a.distance_to(b)
	var pas = 18.0 if pointille else longueur
	var t = 0.0
	while t < longueur - 0.5:
		var ligne = Line2D.new()
		ligne.width = maxf(2.0, 4.0 * C.density)
		ligne.default_color = couleur
		ligne.antialiased = true
		var u = a.lerp(b, t / maxf(1.0, longueur))
		var v = a.lerp(b, minf(longueur, t + (pas * 0.55 if pointille else pas)) / maxf(1.0, longueur))
		ligne.points = PackedVector2Array([u * C.density, v * C.density])
		parent.add_child(ligne)
		t += pas

static func _choisir(page, saison: int) -> void:
	var app: Control = page.app
	etat(page).season = saison
	app._render(false)
	var cible = app.find_child("ArchiveChoisir_%d" % saison, true, false)
	if cible != null: FocusLater.grab(cible)

static func _decaler(page, sens: int) -> void:
	var app: Control = page.app
	var st = etat(page)
	st.offset = int(st.get("offset", 0)) + sens * COLONNES
	st.erase("season")
	app._render(false)
	var cible = app.find_child("ArchivesCourbe" + ("Previous" if sens < 0 else "Next"), true, false) as Button
	if cible != null and cible.disabled: cible = app.find_child("ArchivesCourbe" + ("Next" if sens < 0 else "Previous"), true, false) as Button
	if cible != null: FocusLater.grab(cible)

# ---- Classement de la saison choisie ---------------------------------------------------------------------------------

const PHASES_H := 208.0     ## hauteur des colonnes de phases finales (colonne de droite)
const TOURS_MAX := 4           ## colonnes de phases finales au plus
const TITRES_MAX := 8         ## titres montrés sur une ligne, les autres au survol de « +N »
const COLS := [["V", 900.0], ["N", 975.0], ["D", 1050.0], ["DIFF.", 1165.0], ["BONUS", 1270.0], ["PTS", 1365.0], ["J", 1450.0]]

static func _classement(page, parent: Control, saison: Dictionary, precedente: Dictionary, ligue: String, club_id: int) -> void:
	var panneau = D.rect(parent, Rect2(0, BAS, GAUCHE, FIN - BAS), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "ArchiveClassement"
	if saison.is_empty(): return
	var courante: bool = saison.kind == "courante"
	var nom_ligue: String = Club.competition_name(ligue, page.app.model)
	var menu: bool = page.has_method("_division_menu")
	var titre = (G.season_label(saison.season) if courante else "CLASSEMENT FINAL " + G.season_label(saison.season)) + ("" if menu and str(page.league.get("id", "")) == ligue else " · " + (_ligue_courte(page, ligue) if menu else nom_ligue))
	var entete = D.text(panneau, 24, 46, titre.to_upper(), 30, C.IVORY, 800, 560.0 if menu else 900.0)
	entete.add_theme_font_override("font", Charte.TITRE_GRAS)
	entete.name = "ArchiveClassementTitre"
	entete.tooltip_text = G.season_label(saison.season) + " · " + nom_ligue
	var suite = 24.0 + minf(560.0 if menu else 900.0, entete.get_theme_font("font").get_string_size(entete.text, HORIZONTAL_ALIGNMENT_LEFT, -1, entete.get_theme_font_size("font_size")).x / C.density) + 16.0
	if courante and classee(saison):
		D.chip(panneau, Rect2(suite, 20, 110, 34), "DIRECT", Charte.ROUGE).name = "ArchiveDirect"
		suite += 126.0
	# Championnat choisi : le même menu que le classement (les archives gardent toutes les divisions).
	if menu: _menu_division(page, panneau, suite)
	# Légende des zones (forme + mot court).
	var zones = _zones(page, ligue)
	var lx = GAUCHE - 24.0
	for k in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[k]
		var mot = Zones.short_label(z).to_upper()
		var w = 30.0 + mot.length() * 11.0
		lx -= w
		Zones.mark(panneau, str(z.kind), Rect2(lx, 28, 14, 14), Zones.tint(str(z.kind)))
		D.text(panneau, lx + 20, 42, mot, 17, Charte.IVOIRE_2, 700, w - 22)
	var table: Array = saison.standings.get(ligue, [])
	var lignes: Array = saison.detail.get("tables", {}).get(ligue, []) if saison.detail.get("tables") is Dictionary else []
	var vivantes: Array = saison.get("lignes", {}).get(ligue, [])
	var chiffres = courante or lignes.size() == table.size() and not table.is_empty()
	# Au plancher de 12 px (1280 × 720), l'en-tête descend d'un rien : « CLUB » ne mord plus sous le menu des championnats.
	var y = 77.0 if C.plancher > C.px(18) else 74.0
	D.text(panneau, 40, y, "#", 18, Charte.IVOIRE_3, 700, 40)
	D.text(panneau, 140, y, "CLUB", 18, Charte.IVOIRE_3, 700, 200)
	var attente: bool = courante and not classee(saison)
	var affiches: Dictionary = _premieres_affiches(page) if attente else {}
	if attente:
		# Personne n'a joué : la première affiche de chaque club remplace un tableau de zéros.
		D.text(panneau, 620, y, "PREMIER MATCH", 18, Charte.IVOIRE_3, 700, 320)
		D.text(panneau, 1210, y, "DATE", 18, Charte.IVOIRE_3, 700, 120, HORIZONTAL_ALIGNMENT_RIGHT)
		D.text(panneau, 1450, y, "PTS", 18, Charte.IVOIRE_3, 700, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	else: D.text(panneau, 780, y, "ÉVOL.", 18, Charte.IVOIRE_3, 700, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	if chiffres and not attente:
		for c: Array in COLS: D.text(panneau, float(c[1]), y, c[0], 18, Charte.IVOIRE_3, 700, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	var hauteur = minf(44.0, (FIN - BAS - 100.0) / maxf(1.0, float(table.size())))
	var taille = 21 if hauteur >= 40 else 19
	var avant_table: Array = precedente.get("standings", {}).get(ligue, []) if not precedente.is_empty() else []
	var avant_ligue: Dictionary = precedente.get("standings", {}) if not precedente.is_empty() else {}
	var rangs: bool = classee(saison)
	if not rangs:
		avant_table = []
		avant_ligue = {}
	for i in table.size():
		var id: int = table[i]
		var top = 86.0 + i * hauteur
		var nous = id == club_id
		var bande = Rect2(12, top, GAUCHE - 24, hauteur - 2)
		if nous: D.rect(panneau, bande, Charte.SELECTION, Charte.RAYON_PETIT).name = "ArchiveNous"
		var z = _zone(zones, i + 1) if rangs else {}
		if not z.is_empty(): D.rect(panneau, Rect2(14, top + 6, 5, hauteur - 14), Zones.tint(str(z.kind)), 2)
		var base = top + hauteur / 2.0 + taille * .36
		D.text(panneau, 54, base, str(i + 1) if rangs else "–", taille, C.IVORY if rangs else Charte.IVOIRE_3, 800, 44, HORIZONTAL_ALIGNMENT_RIGHT).name = "ArchiveRangLigne_%d" % id
		var club = _club(page, id)
		if not club.is_empty(): page._crest(panneau, club, Rect2(96, top + (hauteur - 32) / 2.0, 32, 32))
		var nom = D.text(panneau, 140, base, _nom(page, id), taille, Charte.OR if nous else C.IVORY, 700, 400)
		nom.name = "ArchiveNom_%d" % id
		if saison.champions.get(ligue) == id: page._icon(panneau, "trophy", Rect2(140 + minf(400.0, nom.get_theme_font("font").get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x / C.density) + 10, top + (hauteur - 24) / 2.0, 24, 24), Charte.OR)
		if attente: _premier_match(page, panneau, top, hauteur, base, taille, id, affiches.get(id, {}))
		else: _evolution(panneau, Rect2(560, top, 220, hauteur), id, i + 1, avant_table, ligue, avant_ligue, precedente)
		if chiffres and not attente:
			var v: Array = []
			if courante and i < vivantes.size():
				var r: Dictionary = vivantes[i]
				v = [int(r.get("won", 0)), int(r.get("drawn", 0)), int(r.get("lost", 0)), int(r.get("pf", 0)) - int(r.get("pa", 0)), int(r.get("bonus", 0)), int(r.get("points", 0)), int(r.get("played", 0))]
			elif i < lignes.size() and lignes[i] is Array and lignes[i].size() == 7:
				var l: Array = lignes[i]
				v = [int(l[1]), int(l[2]), int(l[3]), int(l[4]) - int(l[5]), int(l[6]), int(l[0]), int(l[1]) + int(l[2]) + int(l[3])]
			for k in v.size():
				var texte = ("+%d" % v[k]) if k == 3 and v[k] > 0 else str(v[k])
				var teinte: Color = C.IVORY
				if k == 0: teinte = Charte.GAIN
				elif k == 2: teinte = Charte.PERTE
				elif k == 3: teinte = Charte.GAIN if v[k] > 0 else (Charte.PERTE if v[k] < 0 else C.IVORY)
				elif k == 6: teinte = Charte.IVOIRE_2
				D.text(panneau, float(COLS[k][1]), base, texte, taille, teinte, 800 if k == 5 else 600, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		elif saison.finalists.get(ligue) == id:
			D.chip(panneau, Rect2(900, top + (hauteur - 30) / 2.0, 130, 30), "FINALISTE", Charte.IVOIRE_2)
		elif saison.champions.get(ligue) == id:
			D.chip(panneau, Rect2(900, top + (hauteur - 30) / 2.0, 130, 30), "CHAMPION", Charte.OR)
		page._entity_area(panneau, bande, {"kind": "club", "id": str(id)}, "ArchiveLigne_%d" % id, "Ouvrir le club · " + _nom(page, id))

## Avant le premier match : adversaire, lieu et date de la première affiche du club, points encore à prendre.
static func _premier_match(page, panneau: Control, top: float, hauteur: float, base: float, taille: int, id: int, affiche: Dictionary) -> void:
	D.text(panneau, 1450, base, "–", taille, Charte.IVOIRE_3, 800, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	if affiche.is_empty(): return
	var adverse: Dictionary = _club(page, int(affiche.adversaire))
	if not adverse.is_empty(): page._crest(panneau, adverse, Rect2(620, top + (hauteur - 32) / 2.0, 32, 32))
	D.text(panneau, 664, base, _nom(page, int(affiche.adversaire)), taille, C.IVORY, 600, 320).name = "ArchiveAffiche_%d_Nom" % id
	D.text(panneau, 1010, base, "Dom." if affiche.domicile else "Ext.", taille, Charte.GAIN if affiche.domicile else Charte.IVOIRE_2, 700, 80)
	D.text(panneau, 1210, base, Monde._jj_mm(affiche.date), taille, C.IVORY, 800, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	D.text(panneau, 1330, base, Monde._j_moins(page, affiche.date), taille, Charte.IVOIRE_2, 700, 100, HORIZONTAL_ALIGNMENT_RIGHT)

static func _ligue_courte(page, ligue: String) -> String:
	for l: Variant in page.app.model.get("leagues", []):
		if l is Dictionary and str(l.get("id")) == ligue and not str(l.get("shortName", "")).is_empty(): return str(l.shortName)
	return Club.competition_name(ligue, page.app.model)

## Menu des championnats du classement, mais le choix reste dans les archives.
static func _menu_division(page, panneau: Control, x: float) -> void:
	page._division_menu(panneau, x, 16, 360)
	var app: Control = page.app
	for item: Node in panneau.find_children("StandingsDivision_*", "Button", true, false):
		var bouton := item as Button
		for lien: Dictionary in bouton.pressed.get_connections(): bouton.pressed.disconnect(lien.callable)
		var id := str(bouton.name).trim_prefix("StandingsDivision_")
		bouton.pressed.connect(func():
			etat(page).ligue = id
			app.table_division = id
			app.management_ui.competition_page = {"kind": "archives"}
			app._render(false)
			var cible = app.find_child("StandingsDivisionMenu", true, false)
			if cible != null: FocusLater.grab(cible))

## Évolution par rapport à la saison d''avant : flèche et écart, « = », ou la division d'où vient le club.
static func _evolution(parent: Control, zone: Rect2, id: int, r: int, avant_table: Array, ligue: String, avant: Dictionary, precedente: Dictionary) -> void:
	var droite = zone.end.x
	var base = zone.position.y + zone.size.y / 2.0 + 7
	if precedente.is_empty() or avant.is_empty():
		D.text(parent, droite, base, "–", 20, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var p = avant_table.find(id)
	if p >= 0:
		var ecart = (p + 1) - r
		if ecart == 0:
			D.text(parent, droite, base, "=", 20, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
			return
		var couleur: Color = Charte.GAIN if ecart > 0 else Charte.PERTE
		D.text(parent, droite, base, str(absi(ecart)), 20, couleur, 800, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		Zones.mark(parent, "promotion-playoff" if ecart > 0 else "relegation", Rect2(droite - 64, zone.position.y + zone.size.y / 2.0 - 8, 16, 16), couleur)
		return
	var venu = ""
	for l: String in avant:
		if id in avant[l]: venu = l
	var mot = "PROMU" if World.PROMOTION.get(venu) == ligue else ("RELÉGUÉ" if World.RELEGATION.get(venu) == ligue else "")
	if mot.is_empty():
		D.text(parent, droite, base, "–", 20, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	D.chip(parent, Rect2(droite - 118, zone.position.y + (zone.size.y - 28) / 2.0, 118, 28), mot, Charte.GAIN if mot == "PROMU" else Charte.PERTE)

# ---- Colonne de droite : podium, phases finales, Coupe, mouvements, titres ------------------------------------------------

static func _droite(page, parent: Control, saison: Dictionary, ligue: String, club_id: int) -> void:
	var x = GAUCHE + ECART
	var panneau = D.rect(parent, Rect2(x, BAS, DROITE, FIN - BAS), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "ArchivePodium"
	if saison.is_empty(): return
	var courante: bool = saison.kind == "courante"
	page._icon(panneau, "trophy", Rect2(24, 22, 28, 28), Charte.OR)
	var titre = D.text(panneau, 62, 46, ("PODIUM" if courante else "PODIUM " + court(int(saison.season))), 30, C.IVORY, 800, 300)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	var etiquette = Tag.build(panneau, Rect2(DROITE - 324, 20, 300, 36), ligue, page.app.model, {"court": true, "pastille": true, "taille": 18, "ajuste": true, "nom": "ArchivePodiumLigue"})
	etiquette.position.x = C.px(DROITE - 24) - etiquette.size.x
	# Podium : 1 champion, 2 finaliste, 3 les demi-finalistes battus (si la saison a ses phases finales).
	var champion: int = saison.champions.get(ligue, -1)
	var finaliste: int = saison.finalists.get(ligue, -1)
	var ko = _ko(saison, ligue, page)
	var demis: Array = []
	for k: Array in ko:
		if str(k[0]) == ligue and str(k[1]) == "semi" and k[6] != null:
			demis.append(_i(k[3]) if _i(k[6]) == _i(k[2]) else _i(k[2]))
	# Petite finale jouée (Japon) : un seul troisième.
	for k: Array in ko:
		if str(k[0]) == ligue and str(k[1]) == "third-place" and k[6] != null: demis = [_i(k[6])]
	if courante and champion < 0 and not ko.any(func(k: Array): return str(k[0]) == ligue and str(k[1]) in PHASES):
		_a_prendre(page, panneau, saison, ligue, club_id)
		return
	var marches = [[1, 250.0, 150.0, [champion]], [0, 250.0, 110.0, [finaliste]], [2, 250.0, 80.0, demis]]
	var pied = 300.0
	for m: Array in marches:
		var ordre: int = m[0]
		var mx = 24.0 + ordre * 225.0
		var connus: Array = (m[3] as Array).filter(func(id: int): return id >= 0)
		var vide = connus.is_empty()
		var couleur: Color = [Charte.OR, Color("c9ccc6"), Color("c98a52")][[1, 0, 2].find(ordre)] if not vide else Charte.PANNEAU_3
		var marche = D.rect(panneau, Rect2(mx, pied - float(m[2]), 210, float(m[2])), couleur if not vide else Color(0, 0, 0, 0), Charte.RAYON_PETIT, Color(0, 0, 0, 0) if not vide else Charte.IVOIRE_3)
		marche.name = "ArchivePodium_%d" % ([1, 0, 2].find(ordre) + 1)
		D.text(marche, 105, 46, str([1, 0, 2].find(ordre) + 1), 40, Charte.NUIT if not vide else Charte.IVOIRE_3, 800, 60, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_GRAS)
		var haut = pied - float(m[2])
		if vide:
			D.rect(panneau, Rect2(mx + 80, haut - 84, 50, 56), Charte.PANNEAU_3, Charte.RAYON_PETIT)
			D.rect(panneau, Rect2(mx + 45, haut - 22, 120, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
			continue
		if connus.size() == 1:
			var id: int = connus[0]
			var club = _club(page, id)
			if not club.is_empty(): page._crest(panneau, club, Rect2(mx + 75, haut - 100, 60, 60))
			var nom = D.text(panneau, mx + 105, haut - 14, _nom(page, id), 19, Charte.OR if id == club_id else C.IVORY, 700, 210, HORIZONTAL_ALIGNMENT_CENTER)
			nom.name = "ArchivePodiumNom_%d" % id
			_sigle_si_coupe(nom, club)
			page._entity_area(panneau, Rect2(mx, haut - 104, 210, 104), {"kind": "club", "id": str(id)}, "ArchivePodiumClub_%d" % id, "Ouvrir le club · " + _nom(page, id))
		else:
			for j in connus.size():
				var id: int = connus[j]
				var club = _club(page, id)
				if not club.is_empty(): page._crest(panneau, club, Rect2(mx + 40 + j * 90, haut - 64, 44, 44))
				page._entity_area(panneau, Rect2(mx + 30 + j * 90, haut - 70, 64, 56), {"kind": "club", "id": str(id)}, "ArchivePodiumClub_%d" % id, "Ouvrir le club · " + _nom(page, id))
	# Phases finales : trois derniers tours de la division (barrage, demies, finale), scores lus dans le détail archivé.
	D.text(panneau, 24, 340, "PHASES FINALES", 18, Charte.IVOIRE_2, 800, 300)
	# Tours de la division, puis les matchs de passage enregistrés (accession, montée depuis la Nationale, barrages
	# japonais), visibles quel que soit le club du manager.
	var tours: Array = []
	for phase: String in PHASES:
		var matchs = ko.filter(func(k: Array): return str(k[0]) == ligue and str(k[1]) == phase)
		if not matchs.is_empty(): tours.append([phase, matchs])
	if tours.is_empty() and champion >= 0 and finaliste >= 0 and not courante:
		tours.append(["final", [[ligue, "final", champion, finaliste, null, null, champion]]])
	var passages: Array = []
	for phase: String in PASSAGES:
		var matchs = ko.filter(func(k: Array): return str(k[0]) != ligue and str(k[1]) == phase)
		if not matchs.is_empty(): passages.append([phase, matchs])
	passages = passages.slice(0, 1)
	# Tous les tours de la division (barrages, demies, finale ; quarts au Japon) et le passage : jusqu'à quatre colonnes.
	tours = tours.slice(maxi(0, tours.size() - (TOURS_MAX - passages.size()))) + passages
	var colonnes = maxi(3, tours.size())
	var cw = (DROITE - 48.0 - (colonnes - 1) * 12.0) / colonnes
	for t in colonnes:
		var tx = 24.0 + t * (cw + 12.0)
		if t >= tours.size():
			if courante or tours.is_empty():
				for j in 2: D.rect(panneau, Rect2(tx, 382 + j * 76, cw, 66), Color(0, 0, 0, 0), Charte.RAYON_PETIT, Charte.PANNEAU_3)
			continue
		var phase: String = tours[t][0]
		var matchs: Array = tours[t][1]
		D.text(panneau, tx + cw / 2.0, 368, str(COURT.get(phase, phase)).to_upper(), 16, Charte.IVOIRE_3, 700, cw, HORIZONTAL_ALIGNMENT_CENTER)
		var hauteur = minf(72.0, (PHASES_H - (matchs.size() - 1) * 8.0) / maxf(1.0, matchs.size()))
		var y0 = 382.0 + (PHASES_H - matchs.size() * hauteur - (matchs.size() - 1) * 8.0) / 2.0
		for j in matchs.size():
			_carte_match(page, panneau, Rect2(tx, y0 + j * (hauteur + 8), cw, hauteur), matchs[j], club_id, phase == "final" and str(matchs[j][0]) == ligue)
	# Coupe : parcours du club, dernier score.
	var coupe = parcours_coupe(saison, club_id, page)
	var yc = 616.0
	if not coupe.is_empty():
		Tag.build(panneau, Rect2(24, yc - 18, 300, 36), coupe.cup, page.app.model, {"court": true, "pastille": true, "taille": 18, "ajuste": true, "nom": "ArchiveCoupe"})
		var fin = DROITE - 24.0
		var m: Array = coupe.match
		if not m.is_empty():
			var nous_dom = _i(m[2]) == club_id
			var adverse = _i(m[3]) if nous_dom else _i(m[2])
			var pour = _i(m[4]) if nous_dom else _i(m[5])
			var contre = _i(m[5]) if nous_dom else _i(m[4])
			var gagne = m[6] != null and _i(m[6]) == club_id
			D.text(panneau, fin, yc + 9, "%d-%d" % [pour, contre], 24, Charte.GAIN if gagne else Charte.PERTE, 800, 90, HORIZONTAL_ALIGNMENT_RIGHT).name = "ArchiveCoupeScore"
			var club = _club(page, adverse)
			if not club.is_empty(): page._crest(panneau, club, Rect2(fin - 134, yc - 18, 36, 36))
			fin -= 150.0
		D.text(panneau, fin, yc + 8, str(coupe.libelle), 21, C.IVORY, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "ArchiveCoupeTour"
	# Mouvements de la division (montées, descentes, barrages : données de la saison, jamais de phrase).
	var lignes = mouvements(page, saison, ligue)
	var ym = 656.0
	for k in mini(lignes.size(), 2):
		var l = D.text(panneau, 24, ym + k * 28, lignes[k], 17, Charte.IVOIRE_2, 600, DROITE - 48)
		l.name = "ArchiveMouvementLigne_%d" % k
		_raccourcir(page, l)
		if k == 1 and lignes.size() > 2: l.tooltip_text = "\n".join(lignes)
	# Titres de la saison : logo de chaque compétition et écusson de son champion.
	_titres(page, panneau, saison, ligue)

## Aucun titre encore : le podium à prendre, trophée sur la plus haute marche, et ce que vaut chaque place du classement.
static func _a_prendre(page, panneau: Control, saison: Dictionary, ligue: String, club_id: int) -> void:
	var pied: float = 372.0
	for m: Array in [[1, 1, 148.0, Charte.OR, "Champion"], [2, 0, 108.0, Color("c9ccc6"), "Finaliste"], [3, 2, 78.0, Color("c98a52"), "Demi-finaliste"]]:
		var mx: float = 24.0 + int(m[1]) * 225.0
		var haut: float = pied - float(m[2])
		var marche = D.rect(panneau, Rect2(mx, haut, 210, float(m[2])), m[3], Charte.RAYON_PETIT)
		marche.name = "ArchivePodium_%d" % int(m[0])
		D.text(marche, 105, 56, str(m[0]), 52, Charte.NUIT, 800, 80, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_GRAS)
		if int(m[0]) == 1: _image_trophee(panneau, ligue, Rect2(mx + 20, 66, 170, haut - 70))
		else: D.text(panneau, mx + 105, haut - 16, str(m[4]), 26, Charte.IVOIRE_2, 700, 216, HORIZONTAL_ALIGNMENT_CENTER)
	var zones = _zones(page, ligue)
	var coupe = parcours_coupe(saison, club_id, page)
	var lignes = mouvements(page, saison, ligue)
	var titres: bool = not saison.champions.is_empty()
	var fond: float = (700.0 if titres else FIN - BAS - 12.0) - (0.0 if coupe.is_empty() else 52.0) - mini(lignes.size(), 2) * 30.0
	var y: float = 436.0
	if not zones.is_empty(): D.text(panneau, 24, 420, "CE QUE VAUT CHAQUE PLACE", 24, Charte.IVOIRE_2, 800, DROITE - 48)
	var pas: float = clampf((fond - y) / maxf(1.0, zones.size()), 58.0, 68.0)
	for z: Variant in zones:
		if not z is Dictionary or y + pas > fond + 1.0: continue
		var teinte: Color = Zones.tint(str(z.kind))
		var ligne = D.rect(panneau, Rect2(24, y, DROITE - 48, pas - 8), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		ligne.name = "ArchiveZone_%d" % int(z.get("from", 0))
		var c: float = (pas - 8) / 2.0
		Zones.mark(ligne, str(z.kind), Rect2(20, c - 12, 24, 24), teinte)
		D.text(ligne, 64, c + 12, Zones.span_text(z), 36, teinte, 800, 110).add_theme_font_override("font", Charte.TITRE_GRAS)
		D.text(ligne, 190, c + 10, str(z.get("label", "")), 27, C.IVORY, 700, DROITE - 270)
		y += pas
	if not coupe.is_empty():
		Tag.build(panneau, Rect2(24, y + 6, 300, 36), coupe.cup, page.app.model, {"court": true, "pastille": true, "taille": 18, "ajuste": true, "nom": "ArchiveCoupe"})
		D.text(panneau, DROITE - 24, y + 33, str(coupe.libelle), 24, C.IVORY, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "ArchiveCoupeTour"
		y += 52.0
	y = _rendez_vous(page, panneau, ligue, y + 10.0, fond)
	for k in mini(lignes.size(), 2):
		var l = D.text(panneau, 24, y + 24 + k * 30, lignes[k], 17, Charte.IVOIRE_2, 600, DROITE - 48)
		l.name = "ArchiveMouvementLigne_%d" % k
		_raccourcir(page, l)
	_titres(page, panneau, saison, ligue)

## Dates des phases finales du championnat (trois derniers tours), si la place le permet ; rend le bas.
static func _rendez_vous(page, panneau: Control, ligue: String, y: float, fond: float) -> float:
	var tours: Array = []
	for l: Variant in page.app.model.get("leagues", []):
		if not l is Dictionary or str(l.get("id")) != ligue or not l.get("bracket") is Dictionary: continue
		for tour: Variant in l.bracket.get("stages", []):
			if not tour is Dictionary or (tour.get("matches", []) as Array).is_empty() or not tour.matches[0].get("date") is String: continue
			tours.append([str(COURT.get(str(tour.get("phase", "")), "")), str(tour.matches[0].date)])
	tours = tours.slice(maxi(0, tours.size() - 3))
	if tours.is_empty() or fond - y < 110.0: return y - 10.0
	var h: float = minf(fond - y, 140.0)
	var w: float = (DROITE - 48.0 - (tours.size() - 1) * 12.0) / tours.size()
	for k in tours.size():
		var finale: bool = k == tours.size() - 1
		var carte = D.rect(panneau, Rect2(24 + k * (w + 12), y, w, h), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "ArchiveRendezVous_%d" % k
		D.text(carte, w / 2.0, h / 2.0 - 12, str(tours[k][0]).to_upper(), 24, Charte.OR if finale else Charte.IVOIRE_2, 800, w - 16, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(carte, w / 2.0, h / 2.0 + 36, Monde._jj_mm(tours[k][1]), 42, C.IVORY, 800, w - 16, HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", Charte.TITRE_GRAS)
	return y + h

## Compétitions dont les matchs à élimination concernent la division (mêmes règles que la page Phases finales).
static func _competitions(ligue: String) -> Array:
	match ligue:
		"elite": return ["elite", "access"]
		"accession": return ["accession", "access", "access-nationale"]
		"nationale": return ["nationale", "access-nationale"]
		"jlo-d1", "jlo-d2": return [ligue, "jlo-d1-d2"]
	return [ligue]

## Matchs à élimination [compétition, phase, club A, club B, score A, score B, vainqueur] : le détail archivé, ou
## pour la saison en cours les résultats déjà joués.
static func _ko(saison: Dictionary, ligue: String, page = null) -> Array:
	var gardees := _competitions(ligue)
	return _ko_tous(saison, page).filter(func(k: Array): return str(k[0]) in gardees)

static func _ko_tous(saison: Dictionary, page = null) -> Array:
	var ligue := ""
	var out: Array = []
	if saison.get("kind") == "courante" and page != null:
		for r: Variant in page.season_results:
			if not r is Dictionary or str(r.get("phase", "league")) in ["league", "pool"]: continue
			var comp := str(r.get("competitionId", r.get("leagueId", ligue)))
			var pair: Variant = r.get("pair")
			var score: Variant = r.get("score")
			if not pair is Array or pair.size() != 2 or not score is Array or score.size() != 2: continue
			out.push_front([comp, str(r.phase), _i(pair[0]), _i(pair[1]), _i(score[0]), _i(score[1]), _i(r.get("winner")) if _i(r.get("winner")) in [_i(pair[0]), _i(pair[1])] else null])
	else:
		for k: Variant in saison.get("detail", {}).get("ko", []):
			if k is Array and k.size() == 7: out.append(k)
	return out

static func _carte_match(page, parent: Control, zone: Rect2, k: Array, club_id: int, finale: bool) -> void:
	var carte = D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_PETIT, Charte.OR if finale else Color(0, 0, 0, 0))
	carte.name = "ArchiveMatch_%s_%s_%s" % [str(k[1]), str(_i(k[2])), str(_i(k[3]))]
	var lh = zone.size.y / 2.0
	for side in 2:
		var id = _i(k[2 + side])
		var score: Variant = k[4 + side]
		var gagnant = k[6] != null and _i(k[6]) == id
		var club = _club(page, id)
		if not club.is_empty(): page._crest(carte, club, Rect2(8, side * lh + (lh - 22) / 2.0, 22, 22))
		var couleur: Color = Charte.OR if id == club_id else (C.IVORY if gagnant or k[6] == null else Charte.IVOIRE_2)
		var nom = D.text(carte, 36, side * lh + lh / 2.0 + 6, _nom(page, id), 16, couleur, 700 if gagnant else 600, zone.size.x - (90 if score != null else 44))
		nom.name = "%s_%d_Nom" % [carte.name, side]
		_sigle_si_coupe(nom, club)
		if score != null: D.text(carte, zone.size.x - 8, side * lh + lh / 2.0 + 7, str(_i(score)), 19, couleur, 800, 44, HORIZONTAL_ALIGNMENT_RIGHT)
	page._entity_area(carte, Rect2(0, 0, zone.size.x, lh), {"kind": "club", "id": str(_i(k[2]))}, carte.name + "_A","Ouvrir le club · " + _nom(page, _i(k[2])))
	page._entity_area(carte, Rect2(0, lh, zone.size.x, lh), {"kind": "club", "id": str(_i(k[3]))}, carte.name + "_B","Ouvrir le club · " + _nom(page, _i(k[3])))

## Ligne de mouvement trop longue (1280) : noms courts des divisions, puis sigles des clubs ; la ligne entière au survol.
static func _raccourcir(page, label: Label) -> void:
	var depasse := func() -> bool: return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x > label.size.x + 1.0
	if not depasse.call(): return
	label.tooltip_text = label.text
	for l: Variant in page.app.model.get("leagues", []):
		if l is Dictionary and not str(l.get("shortName", "")).is_empty(): label.text = label.text.replace(str(l.get("name", "")), str(l.shortName))
	if not depasse.call(): return
	for l: Variant in page.app.model.get("leagues", []):
		if not l is Dictionary: continue
		for r: Variant in l.get("rows", []):
			if r is Dictionary and not str(r.get("abbr", "")).is_empty(): label.text = label.text.replace(str(r.get("name", "")), str(r.abbr))

## Nom trop long pour sa case (cartes de phases finales à 1280) : le sigle du club, le nom entier au survol.
static func _sigle_si_coupe(label: Label, club: Dictionary) -> void:
	var sigle := str(club.get("abbr", ""))
	if sigle.is_empty() or label.size.x <= 0: return
	if label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x > label.size.x + 1.0:
		label.tooltip_text = label.text
		label.text = sigle

## Lignes de mouvement utiles à la division montrée : montées et descentes de l'élite et de l'accession, barrage et
## frontière de la Division fédérale, barrages japonais (lignes spéciales d'avant, conservées).
static func mouvements(page, saison: Dictionary, ligue: String) -> Array[String]:
	var out: Array[String] = []
	var y: Dictionary = saison.get("source", {})
	if ligue in ["elite", "accession"]:
		for pair: Array in [["promoted", "Montée"], ["relegated", "Descente"]]:
			var ids: Array = _ids(saison.movement.get(pair[0], []))
			if ids.is_empty(): continue
			var noms = PackedStringArray()
			for id: int in ids: noms.append(_nom(page, id))
			out.append(pair[1] + ("s" if ids.size() > 1 else "") + " · " + ", ".join(noms))
	if ligue in ["accession", "nationale"]:
		out.append_array(NationaleArchive.movement_lines(page.app, y))
	if ligue in ["jlo-d1", "jlo-d2"]:
		for barrage: Dictionary in World.japan_barrages(y):
			out.append_array(World.japan_lines(page.app, barrage))
	return out

static func _titres(page, panneau: Control, saison: Dictionary, ligue: String) -> void:
	# Ordre : la division montrée, les coupes d'Europe, les divisions liées (montée, descente, passages), puis les autres.
	var proches: Array = [ligue] + CUPS + _competitions(ligue) + [World.PROMOTION.get(ligue, ""), World.RELEGATION.get(ligue, "")]
	var ids: Array = saison.champions.keys()
	ids.sort_custom(func(a: String, b: String):
		var ia = proches.find(a)
		var ib = proches.find(b)
		if ia < 0: ia = 99
		if ib < 0: ib = 99
		return ia < ib if ia != ib else a < b)
	if ids.is_empty(): return
	var montres: Array = ids if ids.size() <= TITRES_MAX else ids.slice(0, TITRES_MAX - 1)
	var reste: Array = ids.slice(montres.size())
	var cases: int = montres.size() + (1 if not reste.is_empty() else 0)
	var pas = minf(104.0, (DROITE - 48.0) / cases)
	var y = 708.0
	var x = 24.0
	for id: String in montres:
		var club_id: int = saison.champions[id]
		var nom: String = Club.competition_name(id, page.app.model)
		var lu = "Champion %s : %s" % [nom, _nom(page, club_id)]
		var bloc = Control.new()
		bloc.name = "ArchiveTitre_" + id.validate_node_name()
		bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(bloc)
		D.place(bloc, Rect2(x, y, pas - 8, 48))
		var logo = Tag.logo(id, page.app.model)
		if logo != null:
			var im = TextureRect.new()
			im.texture = logo
			im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			im.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bloc.add_child(im)
			D.place(im, Rect2(2, 9, 30, 30))
		else: page._icon(bloc, "trophy", Rect2(4, 11, 26, 26), Tag.couleur(id, page.app.model))
		var club = _club(page, club_id)
		if not club.is_empty(): page._crest(bloc, club, Rect2(38, 7, 34, 34))
		var lien = page._entity_area(bloc, Rect2(0, 0, pas - 8, 48), {"kind": "club", "id": str(club_id)}, "ArchiveTitreClub_" + id.validate_node_name(), lu)
		bloc.tooltip_text = lu
		bloc.set_meta("titre", lu)
		if lien != null: lien.tooltip_text = lu
		x += pas
	if not reste.is_empty():
		var noms := PackedStringArray()
		for id: String in reste: noms.append("Champion %s : %s" % [Club.competition_name(id, page.app.model), _nom(page, int(saison.champions[id]))])
		var plus = D.chip(panneau, Rect2(x, y + 7, pas - 8, 34), "+%d" % reste.size(), Charte.IVOIRE_2)
		plus.name = "ArchiveTitresAutres"
		plus.tooltip_text = "\n".join(noms)
		plus.mouse_filter = Control.MOUSE_FILTER_PASS