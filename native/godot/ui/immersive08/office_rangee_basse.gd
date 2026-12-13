extends "res://ui/immersive08/office_priorites_groupe.gd"
## Écran Bureau : CLASSEMENT complet de la ligue (extrait autour du club si la hauteur manque) et sa légende, COURRIER (cinq premières lettres de la Réception), prochains matchs (ancienne colonne de Gabi, gardés tant qu'ils sont appelés).

# ---------------------------------------------------------------------------------------------------------
# Classement
# ---------------------------------------------------------------------------------------------------------

## Toutes les lignes de la ligue du club (même source que P.standings, sans extrait).
static func _lignes_ligue(model: Dictionary) -> Array:
	var rows: Array = model.get("league", [])
	for league: Dictionary in model.get("leagues", []):
		if league.get("id") == model.get("meta", {}).get("leagueId"): rows = league.get("rows", [])
	return rows

## Classement de la ligue : TOUTES les lignes quand la hauteur le permet (rang, écusson sans lettres, club, J, V-N-D,
## diff. colorée, pts, forme en pastilles) ; notre ligne et celle du prochain adversaire surlignées ; zones (liseré,
## symbole, légende). Hauteur insuffisante (bloc réduit) : l'extrait d'avant autour du club (6 lignes, 4 si large).
## Hauteur <= 0 : hauteur du contrat (760). Types alignés sur la redéfinition de office_canvas.gd.
static func _standings(card: Panel, app: Control, largeur: int = 740, hauteur_bloc: int = -1) -> void:
	var w := float(largeur)
	var h := float(hauteur_bloc) if hauteur_bloc > 0 else 760.0
	var model: Dictionary = app.model
	var hauteur := h
	if card.size.y > 0.0 and C.density > 0.0: hauteur = minf(h, card.size.y / C.density)
	var toutes := _lignes_ligue(model)
	var haut := 112.0
	var legende_h := 44.0
	# Ligne cliquable d'au moins 24 px réels à l'écran.
	var stride_min := pas_classement_min(hauteur_bloc > 0)
	var zones_ligue := Zones.visible(toutes)
	# Sans zone à légender (début de saison), la place de la légende revient aux lignes.
	if zones_ligue.is_empty(): legende_h = 10.0
	var places := int((hauteur - haut - legende_h) / stride_min)
	# Toute la ligue ne tient pas : en-têtes de colonnes collés au filet du titre et légende des zones sur la ligne du titre
	# (à la place de la pastille de la ligue, déjà sur la carte du match) avant de cacher le moindre club.
	var serre := false
	var legende_en_titre := false
	if hauteur_bloc > 0 and not toutes.is_empty() and toutes.size() > places:
		serre = true
		haut = HAUT_CLASSEMENT_SERRE
		legende_en_titre = not zones_ligue.is_empty() and _legende_tient_en_titre(card, zones_ligue, w)
		if zones_ligue.is_empty() or legende_en_titre: legende_h = LEGENDE_SERREE_H
		# Tolérance d'arrondi (taille du panneau en pixels) : la place calculée par la page suffit à la ligne près.
		places = int((hauteur - haut - legende_h) / stride_min + .05)
	var complet := not toutes.is_empty() and toutes.size() <= places
	var adversaire_id: Variant = null
	var prochain := P.next_fixture(model)
	if not prochain.is_empty():
		var adverse := Office.fixture_opponent(model, prochain)
		if not adverse.is_empty(): adversaire_id = adverse.get("id")
	# Page tenue sur un écran : sans la place de toute la ligue, une fenêtre autour de notre club et de l'adversaire
	# (1er et dernier si possible) ; « Complet → » ouvre le classement entier.
	var fenetre := hauteur_bloc > 0 and not complet and places >= 4 and toutes.size() > places
	var rows: Array = toutes if complet else _fenetre_classement(toutes, model.club.get("id"), adversaire_id, places) if fenetre else short_rows(P.standings(model), model.club.get("id"), STANDINGS_ROWS if w >= 900 else 6)
	if fenetre: complet = true
	# L'extrait (bloc réduit, hors du Bureau d'aujourd'hui qui montre toujours la ligue entière) garde son pas d'origine.
	var stride := clampf(floorf((hauteur - haut - legende_h) / maxf(1.0, rows.size())), stride_min, maxf(44.0, stride_min)) if complet else 34.0
	if not complet: haut = 104.0
	var zones := Zones.visible(rows)
	# Colonnes (unités), de droite à gauche ; la forme et V-N-D disparaissent seulement sur un bloc étroit.
	var avec_forme := w >= 680
	var avec_vnd := w >= 600
	# Pastilles de forme : au moins 18 × 15 px réels (lettre lisible au plancher de 12 px) ; la colonne s'élargit d'autant.
	var pas_forme := maxf(29.0, (21.0 if C.density >= .6 else 18.0) / maxf(C.density, .1))
	var forme_h := maxf(22.0, 15.0 / maxf(C.density, .1))
	var forme_x := w - 24.0 - (pas_forme * 5.0 - 3.0) if avec_forme else w - 8.0
	# Colonnes chiffrées à la largeur réelle de leur contenu (en-tête compris, corps réel au plancher de 12 px) : toute la
	# place restante va au nom du club, jamais tronqué.
	var taille_col := 21 if stride >= 40.0 else 20
	var mesure := func(textes: Array, corps: int, poids: int) -> float:
		var plus := 0.0
		for t: Variant in textes: plus = maxf(plus, C.font(poids).get_string_size(str(t), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(corps))).x / C.density)
		return plus
	var textes_pts: Array = ["PTS"]
	var textes_diff: Array = ["DIFF."]
	var textes_vnd: Array = ["V-N-D"]
	var textes_j: Array = ["J"]
	for club: Dictionary in rows:
		if club.has("ecart"): continue
		var e := int(club.get("pf", 0)) - int(club.get("pa", 0))
		textes_pts.append(G.n(club.get("points", 0)))
		textes_diff.append("%+d" % e if e != 0 else "0")
		textes_vnd.append("%s-%s-%s" % [G.n(club.get("won", 0)), G.n(club.get("drawn", 0)), G.n(club.get("lost", 0))])
		textes_j.append(G.n(club.get("played", 0)))
	var g := maxf(12.0, 9.0 / maxf(C.density, .1))
	var w_pts := maxf(mesure.call(textes_pts.slice(1), taille_col + 1, 800), mesure.call(["PTS"], 16, 700))
	var w_diff := maxf(mesure.call(textes_diff.slice(1), taille_col - 1, 600), mesure.call(["DIFF."], 16, 700))
	var w_vnd := maxf(mesure.call(textes_vnd.slice(1), taille_col - 1, 500), mesure.call(["V-N-D"], 16, 700))
	var w_j := maxf(mesure.call(textes_j.slice(1), taille_col - 1, 500), mesure.call(["J"], 16, 700))
	var pts_x := forme_x - g
	var diff_x := pts_x - w_pts - g
	var vnd_x := diff_x - w_diff - g - w_vnd / 2.0
	var played_x := (vnd_x - w_vnd / 2.0 - g - w_j / 2.0) if avec_vnd else (diff_x - w_diff - g - w_j / 2.0)
	var rank_x := 72.0 if not zones.is_empty() else 44.0
	var crest_x := rank_x + 26.0
	var name_x := crest_x + 36.0
	var name_w := played_x - w_j / 2.0 - g - name_x
	_lien(card, w - 20, 14, "Complet →", func(): app._navigate("Classements"), "OfficeStandingsAction", 20, true)
	var titre_x := 24.0 + _largeur_titre(card, "CLASSEMENT") + 14.0
	var titre_fin := w - 20.0 - _largeur("Complet →", 20) - 30.0
	if legende_en_titre: _zone_legend(card, zones_ligue, _zone_note(model), titre_x, 43, titre_fin - titre_x)
	else: _badge_ligue(card, app, titre_x, titre_fin)
	D.rect(card, Rect2(16, 58 if serre else 68, w - 32, 26 if serre else 34), Color(Charte.NUIT, .22), Charte.RAYON_PETIT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var entetes: Array = [["RG", rank_x, HORIZONTAL_ALIGNMENT_CENTER], ["CLUB", name_x, HORIZONTAL_ALIGNMENT_LEFT], ["J", played_x, HORIZONTAL_ALIGNMENT_CENTER], ["DIFF.", diff_x, HORIZONTAL_ALIGNMENT_RIGHT], ["PTS", pts_x, HORIZONTAL_ALIGNMENT_RIGHT]]
	if avec_vnd: entetes.append(["V-N-D", vnd_x, HORIZONTAL_ALIGNMENT_CENTER])
	if avec_forme: entetes.append(["FORME", forme_x, HORIZONTAL_ALIGNMENT_LEFT])
	for entete: Array in entetes: D.text(card, entete[1], 78 if serre else 92, entete[0], 16, Charte.IVOIRE_3, 700, 90, entete[2]).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var taille := 21 if stride >= 40.0 else 20
	for i in rows.size():
		var club: Dictionary = rows[i]
		var y := haut + i * stride
		if club.has("ecart"):
			# Clubs masqués (fenêtre) : une ligne « … +N » à leur place, clic = classement complet.
			if i > 0: D.line(card, Vector2(16, y), Vector2(w - 16, y), Charte.FILET)
			var masques := int(club.ecart)
			D.text(card, name_x, y + stride / 2.0 + 8.0, "… +%d" % masques, taille, Charte.IVOIRE_2, 700, name_w).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_zone_simple(card, Rect2(16, y, w - 32, stride), func(): app._navigate("Classements"), "OfficeStandingsGap_%d" % i, "Classement complet · %d clubs" % masques).set_meta("masques", masques)
			continue
		var own: bool = club.get("id") == model.club.get("id")
		var rival: bool = adversaire_id != null and club.get("id") == adversaire_id
		var box := Rect2(16, y, w - 32, stride)
		if i > 0 and not own and not rows[i - 1].get("id") == model.club.get("id"): D.line(card, Vector2(16, y), Vector2(w - 16, y), Charte.FILET)
		if own: D.rect(card, box, Charte.SELECTION, 8)
		# Ligne de l'adversaire : voile à sa couleur ; son texte garde au moins 4,5:1 sur ce voile (pas seulement sur le panneau).
		var voile_rival := Charte.PANNEAU.lerp(Charte.club_trait(_couleur_club(club)), .16)
		if rival: D.rect(card, box, voile_rival, 8).name = "OfficeStandingOpponent"
		var hit := Office.standing_action(app, club)
		card.add_child(hit)
		D.place(hit, box)
		var zone := Zones.of(club)
		if not zone.is_empty():
			var kind := str(zone.get("kind", ""))
			var edge := D.rect(hit, Rect2(0, 3, 4, stride - 6), Zones.tint(kind))
			edge.name = "StandingsZoneEdge"
			var side := Zones.mark_side(Zones.BUREAU_MARK_PX)
			Zones.mark(hit, kind, Rect2(10, (stride - side) / 2.0, side, side), Zones.tint(kind))
		elif own:
			D.rect(hit, Rect2(0, 3, 4, stride - 6), Charte.club_trait(app.accent))
		var base := y + stride / 2.0 + 8.0
		var ouvert := P.standings_open(club)
		var ecrit := Charte.club_texte(app.accent) if own else Charte._eclaircir(_couleur_club(club), voile_rival, 4.5) if rival else Charte.IVOIRE
		D.text(card, rank_x, base, G.n(club.get("rank", "—")) if ouvert else "–", taille, Charte.IVOIRE, 700, 40, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blason_couleurs(card, club, Rect2(crest_x, y + (stride - 26.0) / 2.0, 26, 26))
		# Nom entier : le corps descend jusqu'au plancher de 12 px réels plutôt que de couper.
		var nom := _ajuste_texte(D.text(card, name_x, base, G.club_name(club), taille, ecrit, 700 if own or rival else 600, name_w), name_w, 1)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(card, played_x, base, G.n(club.get("played", 0)), taille - 1, Charte.IVOIRE_2, 500, 40, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ecart := int(club.get("pf", 0)) - int(club.get("pa", 0))
		var teinte_diff: Color = R.VERT if ecart > 0 else R.ROUGE if ecart < 0 else Charte.IVOIRE_2
		D.text(card, diff_x, base, "%+d" % ecart if ecart != 0 else "0", taille - 1, teinte_diff, 600, 70, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(card, pts_x, base, G.n(club.get("points", 0)), taille + 1, Charte.IVOIRE, 800, 60, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if avec_vnd and club.has("won"): D.text(card, vnd_x, base, "%s-%s-%s" % [G.n(club.get("won", 0)), G.n(club.get("drawn", 0)), G.n(club.get("lost", 0))], taille - 1, Charte.IVOIRE_2, 500, 96, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var forme: Variant = club.get("form", [])
		if avec_forme and forme is Array:
			var dernieres: Array = forme.slice(maxi(0, forme.size() - 5))
			for k in dernieres.size(): _pastille_forme(card, Rect2(forme_x + k * pas_forme, y + (stride - forme_h) / 2.0, pas_forme - 3.0, forme_h), str(dernieres[k]))
	var bas := haut + rows.size() * stride
	if not zones.is_empty() and not legende_en_titre: _zone_legend(card, zones, _zone_note(model), 26, bas + 26, w - 52)

## Classement resserré (toute la ligue ne tient pas sinon) : haut du tableau (titre, filet, en-têtes) et marge du bas
## quand la légende passe sur la ligne du titre.
const HAUT_CLASSEMENT_SERRE := 86.0
const LEGENDE_SERREE_H := 8.0

## Pas minimal (unités) d'une ligne du classement : cible cliquable d'au moins 24 px réels.
static func pas_classement_min(page: bool = true) -> float:
	return atteinte(C.reach(34.0)) if page else C.reach(34.0)

## Hauteur de bloc (unités) qui montre toute la ligue en disposition resserrée (légende sur la ligne du titre si elle y tient).
static func classement_complet_h(model: Dictionary, largeur: float) -> float:
	var toutes := _lignes_ligue(model)
	var zones := Zones.visible(toutes)
	var legende := LEGENDE_SERREE_H if zones.is_empty() or _legende_tient_en_titre(null, zones, largeur) else 44.0
	return HAUT_CLASSEMENT_SERRE + toutes.size() * pas_classement_min() + legende

## Vrai si la légende des zones (symboles et libellés courts) tient entre le titre CLASSEMENT et « Complet → ».
static func _legende_tient_en_titre(card: Control, zones: Array, w: float) -> bool:
	var titre := _largeur_titre(card, "CLASSEMENT") if card != null else _largeur("CLASSEMENT", 26, Charte.TITRE_EXTRA_ITALIQUE)
	var place := w - 20.0 - _largeur("Complet →", 20) - 30.0 - (24.0 + titre + 14.0)
	var side := Zones.mark_side(Zones.BUREAU_MARK_PX)
	var besoin := 0.0
	for i in zones.size():
		besoin += (20.0 if i > 0 else 0.0) + side + 5.0 + _largeur(Zones.short_label(zones[i]), 18, C.font(600)) + 4.0
	return besoin <= place

## Fenêtre de `nombre` lignes (ordre du classement) : notre club, l'adversaire et le haut du classement, puis les
## voisins de ces trois repères, alternativement. Chaque trou de deux clubs ou plus devient une ligne « … +N » (marqueur
## {"ecart": N}) qui prend une des `nombre` places ; un trou d'un seul club montre ce club à la place du marqueur.
static func _fenetre_classement(toutes: Array, own_id: Variant, adversaire_id: Variant, nombre: int) -> Array:
	if toutes.size() <= nombre: return toutes.duplicate()
	var index := func(id: Variant) -> int:
		for i in toutes.size():
			if id != null and toutes[i].get("id") == id: return i
		return -1
	var centres: Array[int] = []
	for i: int in [index.call(own_id), index.call(adversaire_id), 0]:
		if i >= 0 and not centres.has(i): centres.append(i)
	# Clubs d'une zone (qualification, barrage, relégation) : jamais cachés derrière « … +N ».
	for i in toutes.size():
		if not Zones.of(toutes[i]).is_empty() and not centres.has(i): centres.append(i)
	var m := nombre
	while m >= 1:
		var choisis: Array[int] = []
		for c in centres:
			if choisis.size() < m: choisis.append(c)
		var ecart := 1
		while choisis.size() < m and ecart < toutes.size():
			for c in centres:
				for i in [c + ecart, c - ecart]:
					if choisis.size() < m and i >= 0 and i < toutes.size() and not choisis.has(i): choisis.append(i)
			ecart += 1
		choisis.sort()
		# Trous d'un seul club : le club lui-même (même place que le marqueur).
		var bornes: Array = Array(choisis)
		bornes.append(toutes.size())
		var complets: Array = []
		var precedent := -1
		for i: int in bornes:
			if i - precedent == 2: complets.append(precedent + 1)
			if i < toutes.size(): complets.append(i)
			precedent = i
		var sortie: Array = []
		precedent = -1
		complets.append(toutes.size())
		for i: int in complets:
			if i - precedent > 1: sortie.append({"ecart": i - precedent - 1})
			if i < toutes.size(): sortie.append(toutes[i])
			precedent = i
		if sortie.size() <= nombre: return sortie
		m -= 1
	return toutes.slice(0, nombre)

## Pastille de forme pleine (V vert, N gris-vert, D rouge), lettre à l'encre sombre : la couleur dit le résultat, la lettre le confirme.
static func _pastille_forme(parent: Control, zone: Rect2, lettre: String) -> void:
	var couleur: Color = R.ROUGE if lettre == "D" else Charte.N if lettre == "N" else R.VERT
	var fond := D.rect(parent, zone, couleur, 999)
	fond.name = "OfficeFormPill"
	fond.tooltip_text = {"V": "Victoire", "N": "Nul", "D": "Défaite"}.get(lettre, lettre)
	D.text(fond, zone.size.x / 2.0, zone.size.y / 2.0 + 6, lettre, 16, Charte.ENCRE, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE

## Couleur d'un club de classement (identité du jeu), pour surligner l'adversaire.
static func _couleur_club(club: Dictionary) -> Color:
	var texte := str(G.identity(club).get("color", club.get("color", "")))
	return Color(texte) if texte.begins_with("#") and texte.length() >= 7 else R.ORANGE

## Pastille de la compétition (couleur fixe de la ligue) à droite du titre du classement, si elle tient.
static func _badge_ligue(card: Panel, app: Control, x: float, fin: float) -> void:
	var nom := P.league_name(app.model)
	var id := str(app.model.get("meta", {}).get("leagueId", ""))
	if id.is_empty() or nom.is_empty(): return
	var couleur: Color = load("res://ui/immersive08/dans_le_monde_actus.gd").couleur(id)
	if x + R.largeur(nom, 17) + 60.0 > fin: return
	var fond := R.pastille(card, x, 43, nom, couleur, "trophy", "OfficeStandingsLeague", 17)
	fond.tooltip_text = nom

## Note du règlement de la ligue du club (« Pas de relégation cette saison. »), vide sinon.
static func _zone_note(model: Dictionary) -> String: return Zones.bureau_note(model)  # note courte, sinon complète si elle tient

## Légende courte, limitée aux zones de l'extrait : « ★ Demi-finale directe · ▼ Relégation » (symboles dessinés),
## puis la note du règlement seulement si elle tient sur la même ligne.
static func _zone_legend(card: Panel, zones: Array, note: String, x: float, baseline: float, width: float) -> Control:
	var group := Control.new()
	group.name = "StandingsZoneLegend"
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(group)
	D.place(group, Rect2(x, baseline - 18, width, 24))
	var cursor := 0.0
	var side := Zones.mark_side(Zones.BUREAU_MARK_PX)
	for i in zones.size():
		var kind := str(zones[i].get("kind", ""))
		if i > 0:
			D.text(group, cursor + 10, 18, "·", 18, Charte.IVOIRE_2, 600, 20, HORIZONTAL_ALIGNMENT_CENTER)
			cursor += 20
		var mark := Zones.mark(group, kind, Rect2(cursor, 19 - side, side, side), Zones.tint(kind))
		mark.name = "StandingsZoneLegendMark_" + kind
		var label := D.text(group, cursor + side + 5, 18, Zones.short_label(zones[i]), 18, Charte.IVOIRE, 600)
		label.name = "StandingsZoneLegendItem_%d" % i
		label.set_meta("zone_kind", kind)
		cursor += side + 5 + label.size.x / C.density
	var spoken := Zones.legend_text(zones)
	if not note.is_empty():
		var room := width - cursor - 20
		if C.font(500).get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(18))).x / C.density <= room:
			var written := D.text(group, cursor + 20, 18, note, 18, Charte.IVOIRE_2, 500)
			written.name = "StandingsZoneNote"
			spoken += ". " + note
	group.set_meta("legend_text", spoken)
	group.accessibility_name = "Zones du classement : " + spoken
	group.tooltip_text = group.accessibility_name
	return group

# ---------------------------------------------------------------------------------------------------------
# Courrier
# ---------------------------------------------------------------------------------------------------------

## Identifiant du message dans la Réception (même calcul que reception_canvas : empreinte + numéro d'occurrence,
## les exemplaires identiques comptés du plus ancien au plus récent).
static func message_ids(messages: Array) -> Array[String]:
	var ids: Array[String] = []
	ids.resize(messages.size())
	var occurrences := {}
	for index in range(messages.size() - 1, -1, -1):
		var texte := str(messages[index])
		occurrences[texte] = int(occurrences.get(texte, 0)) + 1
		ids[index] = texte.sha256_text() + "-" + str(occurrences[texte])
	return ids

static func open_message(app: Control, id: String) -> void:
	load("res://ui/immersive08/reception_canvas.gd").open_message(app, id)

## Courrier : les cinq premières lettres de la Réception (même ordre que sa liste) ; expéditeur (portrait d'un joueur
## ou d'un agent, sinon icône du service teintée), catégorie en pastille colorée, objet, vignette, point de non-lu.
static func _journal(card: Panel, app: Control, largeur: Variant = 736.0, hauteur: Variant = 430.0) -> void:
	var w := float(largeur)
	var h := float(hauteur)
	_lien(card, w - 20, 14, "Réception →", func(): app._navigate("Réception"), "OfficeInboxAction", 20, true)
	var reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	var lettres: Array = []
	if reception != null and not app.model.is_empty() and app.get("Immersive") != null: lettres = reception.display_order(app)
	if lettres.is_empty():
		D.text(card, 26, 110, "Le journal s’ouvrira avec ta carrière.", 21, Charte.IVOIRE_2, 400, w - 52, HORIZONTAL_ALIGNMENT_LEFT, true)
		return
	var marques: Dictionary = app.management_ui.get("reception", {}).get("marks", {}) if app.management_ui.get("reception") is Dictionary else {}
	var non_lus := int(reception.unread(app))
	var x := 24.0 + _largeur_titre(card, "COURRIER") + 14.0
	if non_lus > 0 and x + 200.0 < w - 160.0:
		var pastille := R.pastille(card, x, 43, "%d non lu%s" % [non_lus, "s" if non_lus > 1 else ""], R.ORANGE, "mail", "OfficeJournalUnread", 17)
		pastille.tooltip_text = "Courriers non lus"
	var haut := 68.0
	var nombre := mini(5, lettres.size())
	# Objet trop long pour une ligne au plus petit corps : toutes les lettres passent sur trois lignes (expéditeur, objet
	# sur deux lignes), avec la hauteur réelle des polices (jamais coupé ni chevauché ; moins de lettres s'il le faut).
	var deux_lignes := _objets_deux_lignes(app, lettres, w)
	var pas_min := pas_lettre(app, w)
	# Bloc plus haut que cinq lettres (Gabi effacé du bloc Saison) : une ou deux lettres de plus, chacune gardant au
	# moins le pas minimal et un objet qui tient dans sa hauteur.
	while nombre < mini(7, lettres.size()) and (h - haut - 10.0) / (nombre + 1) >= maxf(64.0, pas_min) and (deux_lignes or not _objets_deux_lignes(app, lettres.slice(nombre, nombre + 1), w)):
		nombre += 1
	var pas := clampf(floorf((h - haut - 10.0) / nombre), pas_min, maxf(76.0, pas_min))
	nombre = mini(nombre, int((h - haut - 6.0) / pas))
	# Lettres réparties sur toute la hauteur du bloc (un quart de pas en plus au plus) : pas de vide sous la dernière.
	if nombre > 0: pas = clampf(floorf((h - haut - 10.0) / nombre), pas_min, maxf(76.0, pas_min * 1.25))
	var Messages: Script = load("res://ui/immersive08/reception_messages.gd")
	var BanqueImages: Script = load("res://ui/banque_images.gd")
	for i in nombre:
		var message: Dictionary = lettres[i]
		var y := haut + i * pas
		var rang := str(i + 1)
		var texte := str(message.get("text", ""))
		var titre := str(message.get("subject", message.get("pack_subject", reception._subject(texte))))
		var service := str(reception._service(message))
		var teinte: Color = Messages.couleur(service) if Messages != null else Charte.IVOIRE_2
		var non_lu: bool = reception.members(message).any(func(id: String): return not marques.get(id, {}).get("read", false))
		D.line(card, Vector2(20, y), Vector2(w - 20, y), Color(Charte.FILET, .7))
		var ligne := _zone(card, Rect2(16, y + 1, w - 32, pas - 2), "", open_message.bind(app, str(message.id)), "OfficeJournalMessage" + rang, 21)
		ligne.tooltip_text = "Ouvrir la lettre · " + titre
		ligne.accessibility_name = ("Non lu · " if non_lu else "") + str(reception._sender(app, message)) + " · " + service + " · " + titre
		if non_lu: D.rect(card, Rect2(20, y + pas / 2.0 - 5, 10, 10), teinte, 999).name = "OfficeJournalUnreadDot" + rang
		var cote := minf(48.0, pas - 16.0)
		_expediteur(card, app, message, Rect2(38, y + (pas - cote) / 2.0, cote, cote), teinte, service)
		var x_texte := 38.0 + cote + 14.0
		# Vignette à droite : XV de la journée (clic = XV type), sinon l'image du thème du courrier.
		var vw := minf(108.0, (pas - 12.0) * 1.6)
		var vignette_zone := Rect2(w - 20 - vw, y + 6, vw, pas - 12)
		# Objet entier avant tout : sans place au plus petit corps (16, plancher 12 px), la vignette photo s'efface.
		var objet_plein := place_info(app.model, titre, 16, C.BODY)
		var mesure_objet := func(t: String) -> float: return C.BODY.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(16))).x / C.density
		# Objet trop long même sur toute la largeur : pas de (i) (le nom reste cliquable), plutôt qu'un objet coupé.
		var avec_info: bool = mesure_objet.call(objet_plein) <= w - 26.0 - x_texte
		if not avec_info: objet_plein = titre
		var expediteur := str(reception._sender(app, message))
		var avec_pastille := U.fold(expediteur) != U.fold(service)
		var pill_w := (R.largeur(service, 15) + 26.0) if avec_pastille else 0.0
		# Expéditeur entier au plus petit corps (14, plancher 12 px) : sinon la vignette photo s'efface, puis la pastille.
		var expediteur_min := _largeur(expediteur, 14, C.font(700)) + 2.0
		var objet_tient: bool = mesure_objet.call(objet_plein) <= vignette_zone.position.x - 14.0 - x_texte
		var expediteur_tient: bool = expediteur_min <= vignette_zone.position.x - 14.0 - x_texte - pill_w - 12.0
		var vignette := _vignette_xv(app, texte, vignette_zone)
		var avec_vignette := vignette != null
		if vignette != null: card.add_child(vignette)
		elif BanqueImages != null and objet_tient and expediteur_tient: avec_vignette = _vignette_photo(card, BanqueImages.texture(reception.photo_resultat(texte)), vignette_zone)
		var droite := (vignette_zone.position.x - 14.0) if avec_vignette else (w - 26.0)
		if avec_pastille and expediteur_min > droite - x_texte - pill_w - 12.0:
			avec_pastille = false
			pill_w = 0.0
		# Ligne 1 : expéditeur puis catégorie en pastille ; ligne 2 : objet (ou blessé + durée).
		var nom_w := minf(_largeur(expediteur, 17, C.font(700)) + 2.0, droite - x_texte - (pill_w + 12.0 if avec_pastille else 0.0))
		var ligne1 := y + pas / 2.0 - 6.0
		var ligne2 := y + pas / 2.0 + 22.0
		var long_objet: bool = deux_lignes and mesure_objet.call(objet_plein) > droite - x_texte
		var corps_objet := 21
		if deux_lignes:
			# Trois lignes réelles : expéditeur (corps 17 au plus), puis l'objet au corps 16 sur une ou deux lignes.
			corps_objet = 16
			var marge := maxf(2.0, (pas - _hauteur_ligne(C.font(700), 17) - 2.0 * _hauteur_ligne(C.BODY, 16)) / 2.0)
			ligne1 = y + marge + C.font(700).get_ascent(maxi(C.plancher, C.px(17))) / C.density
			ligne2 = y + marge + _hauteur_ligne(C.font(700), 17) + C.BODY.get_ascent(maxi(C.plancher, C.px(16))) / C.density
		_ajuste_texte(D.text(card, x_texte, ligne1, expediteur, 17, Charte.IVOIRE_2, 700, maxf(40.0, nom_w)), maxf(40.0, nom_w), 14).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if avec_pastille: R.pastille(card, x_texte + nom_w + 12.0, ligne1, service, teinte, "", "OfficeJournalCategory" + rang, 15)
		var blessure := RegEx.create_from_string("^(.+?) (?:s’est blessée?|est blessée?|se blesse) .*?(\\d+) semaine").search(texte.get_slice(char(10), 0))
		if blessure != null:
			var nom := blessure.get_string(1)
			var largeur_nom := minf(_largeur(nom, corps_objet, C.BODY), droite - x_texte - 130)
			var label_nom := D.text(card, x_texte, ligne2, nom, corps_objet, Charte.IVOIRE, 700 if non_lu else 600, largeur_nom + 4, HORIZONTAL_ALIGNMENT_LEFT, true)
			label_nom.name = "OfficeJournalTitre" + rang
			if message.has("pack_subject"):
				label_nom.text = nom
				label_nom.tooltip_text = nom
			# La pastille laisse la place du (i) posé juste après le nom.
			var blesses := names_in(app.model, nom)
			# Commotion : la date du protocole remplace la durée annoncée par la brève.
			var duree := "%s sem." % blessure.get_string(2)
			if not blesses.is_empty() and blesses[0] is Dictionary: duree = preload("res://ui/club_mail.gd").duree_blessure(blesses[0], duree)
			var marque := R.pastille(card, x_texte + largeur_nom + 16 + info_px() / C.density, ligne2, "✚ " + duree, R.ROUGE, "", "OfficeJournalBlessure" + rang, 15 if deux_lignes else 18)
			if not blesses.is_empty() and blesses[0] is Dictionary and blesses[0].has("id"):
				var cible := {"kind": "player", "id": str(blesses[0].id)}
				if app.navigation_controller.entity_available(cible):
					R.cliquable(marque, func(): app.navigation_controller.open_entity(cible), "OfficeJournalBlessureOuvrir" + rang, "Fiche de " + nom)
			noms_cliquables(app, card, Rect2(x_texte, ligne2 - 22, largeur_nom + 4, 30), nom, corps_objet, C.BODY)
			continue
		titre = objet_plein
		var objet := D.text(card, x_texte, ligne2, titre, corps_objet, Charte.IVOIRE if non_lu else Color(Charte.IVOIRE, .78), 700 if non_lu else 500, droite - x_texte, HORIZONTAL_ALIGNMENT_LEFT, true)
		if message.has("pack_subject") or message.has("club_mail"):
			objet.text = titre
			objet.tooltip_text = titre
		_ajuste_texte(objet, droite - x_texte, 16)
		if long_objet:
			# Objet trop long pour une ligne au plancher : deux lignes, sans points de suspension.
			objet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			objet.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			objet.max_lines_visible = 2
			objet.size.y = objet.get_theme_font("font").get_height(objet.get_theme_font_size("font_size")) * 2.0
		objet.name = "OfficeJournalTitre" + rang
		objet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		noms_cliquables(app, card, Rect2(x_texte, ligne2 - 22, droite - x_texte, 30), titre, roundi(objet.get_theme_font_size("font_size") / C.density), C.BODY, avec_info)

## Hauteur (unités) d'une ligne de texte au corps demandé (plancher de 12 px réels compris).
static func _hauteur_ligne(police: Font, corps: int) -> float:
	return police.get_height(maxi(C.plancher, C.px(corps))) / C.density

## Vrai si l'objet d'une des cinq premières lettres ne tient pas sur une ligne au plus petit corps (16, plancher 12 px).
static func _objets_deux_lignes(app: Control, lettres: Array, w: float) -> bool:
	var reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	var place := w - 26.0 - 100.0
	for message: Dictionary in lettres.slice(0, 5):
		var titre := str(message.get("subject", message.get("pack_subject", reception._subject(str(message.get("text", ""))))))
		if C.BODY.get_string_size(place_info(app.model, titre, 16, C.BODY), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(16))).x / C.density > place: return true
	return false

## Pas vertical minimal (unités) d'une lettre du COURRIER : deux lignes, ou trois si un objet passe sur deux lignes.
static func pas_lettre(app: Control, w: float) -> float:
	var reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	var lettres: Array = []
	if reception != null and not app.model.is_empty() and app.get("Immersive") != null: lettres = reception.display_order(app)
	if _objets_deux_lignes(app, lettres, w): return maxf(56.0, ceilf(_hauteur_ligne(C.font(700), 17) + 2.0 * _hauteur_ligne(C.BODY, 16) + 8.0))
	return maxf(56.0, corps_min() * 2.0 + 14.0)

## Visage de l'expéditeur (règle commune ui/immersive08/expediteur_courrier.gd : courrier médical d'un seul joueur = son
## visage, sinon le médecin ; autre courrier = le joueur qui signe), puis agent nommé, sinon icône du service.
static func _expediteur(card: Panel, app: Control, message: Dictionary, zone: Rect2, teinte: Color, service: String) -> void:
	var reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	var expediteur: Script = load("res://ui/immersive08/expediteur_courrier.gd")
	var mail: Dictionary = message.club_mail if message.get("club_mail") is Dictionary else {}
	var regle: Dictionary = expediteur.visage(mail, app.model.get("squad", []))
	if regle.get("joueur") is Dictionary:
		_portrait_cercle(card, zone, regle.joueur, teinte).name = "OfficeJournalFace"
		return
	if expediteur.poser(card, zone, regle, "OfficeJournal") != null: return
	var agent: Dictionary = reception._mail_agent(app, message)
	if not agent.is_empty():
		var visage: Control = load("res://ui/agent_joueur.gd").poser_portrait(card, zone, agent, "OfficeJournalAgent")
		if visage != null: visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	var fond := D.rect(card, zone, Color(teinte, .16), 999)
	fond.name = "OfficeJournalService"
	var image := C.icon(str(reception.SERVICE_ICONS.get(service, "home")), C.px(zone.size.x * .5), teinte)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(image)
	D.place(image, Rect2(zone.size.x * .25, zone.size.y * .25, zone.size.x * .5, zone.size.y * .5))

## Vignette photo (banque d'images du jeu) aux coins de carte, recadrée sans déformation.
static func _vignette_photo(card: Panel, texture: Texture2D, zone: Rect2) -> bool:
	if texture == null: return false
	var cadre := D.rect(card, zone, Charte.PANNEAU_3, Charte.RAYON_PETIT)
	cadre.name = "OfficeJournalThumb"
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return true

## Vignette cliquable du XV (équipe-type de la journée ou de la saison) d'une lettre du courrier ; null si la lettre n'en est pas une.
static func _vignette_xv(app: Control, message: String, zone: Rect2) -> Button:
	if not message.begins_with("XV de ") or not EquipeType.disponible(app.model): return null
	var saison := message.begins_with("XV de la saison")
	var ligues: Array = NotesMatch.bilan(app.model).get("equipeType", {}).get("ligues", [])
	var cible: Dictionary = ligues[0] if not ligues.is_empty() else {}
	var equipe: Variant = cible.get("saison" if saison else "journee")
	if not equipe is Dictionary: return null
	var vignette: Button = EquipeType.vignette(equipe, Rect2(0, 0, zone.size.x, zone.size.y), func(): EquipeType.ouvrir(app, str(cible.get("id", "")), "saison" if saison else "journee"))
	D.place(vignette, zone)
	return vignette

# ---------------------------------------------------------------------------------------------------------
# Prochains matchs (colonne de Gabi ; la colonne reste la même sans Gabi)
# ---------------------------------------------------------------------------------------------------------

## Trois prochains matchs : date, adversaire (blason et nom ouvrent le club), terrain, journée ; la ligne
## ouvre l'avant-match (le prochain) ou le calendrier du jour. `recent` : gardé pour la signature historique.
static func _timeline(card: Panel, app: Control, _recent: Variant, w: int = GABI_WIDTH) -> Callable:
	_titre(card, "PROCHAINS MATCHS")
	var calendrier := _lien(card, w - 20, 12, "Tout le calendrier →", func(): app._navigate("Calendrier"), "OfficeCalendarAction", 20, true)
	_dernier_resultat(card, app, 24 + _largeur("PROCHAINS MATCHS", 26, Charte.TITRE_EXTRA_ITALIQUE) + 28, calendrier.position.x / C.density - 16)
	# Trois matchs dans la colonne de Gabi ; Gabi désactivé, la colonne entière est à eux : on la remplit (jusqu'à 16)
	# au lieu de laisser un grand panneau vide sous trois lignes.
	var nombre := clampi(int((card.size.y / C.density - 70.0) / 42.0), 3, 16)
	var fixtures := Office.upcoming_matches(app.model, nombre)
	if fixtures.is_empty():
		D.text(card, 25, 100, "Aucune rencontre programmée pour le moment.", 21, Charte.IVOIRE_2, 500, w - 50, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in fixtures.size():
		var fixture: Dictionary = fixtures[i]
		var y := 62 + i * 42
		var chez_nous: bool = fixture.get("home", {}).get("id") == app.model.club.id
		var adversaire: Dictionary = fixture.get("away", {}) if chez_nous else fixture.get("home", {})
		var lieu := P.fixture_location_kind(fixture, app.model.club.id)
		var mot: String = {"neutral": "Neutre", "home": "Domicile", "away": "Extérieur"}.get(lieu, "Terrain à confirmer")
		var cle := str(fixture.get("id", fixture.get("date", ""))).validate_node_name()
		if i > 0: D.line(card, Vector2(12, y), Vector2(w - 12, y), Charte.FILET)
		var cible := {"kind": "date", "id": fixture.get("date")}
		var ligne: Callable = func():
			if i == 0 and app.model.get("next") is Dictionary and not app.model.next.is_empty(): app._navigate("Préparation")
			elif Office.reading_available(app, cible): app.navigation_controller.open_entity(cible)
			else: app._navigate("Calendrier")
		var tuile := _zone(card, Rect2(12, y, w - 24, 40), "", ligne, "OfficeTimelineTile" + str(i), 20)
		tuile.tooltip_text = ("Préparer le match · " if i == 0 else "Ouvrir le calendrier · ") + Office.timeline_period(fixture)
		tuile.accessibility_name = tuile.tooltip_text
		var date := D.text(card, 26, y + 29, Office.timeline_period(fixture), 19, Charte.IVOIRE, 600, 220)
		date.name = "OfficeTimelineDate%d" % i
		var local := P.fixture_date(fixture, true)
		if not local.is_empty(): Office.describe_fixture(date, local)
		_label_reading(app, card, date, Office.date_reading_target(app, fixture), "OfficeTimelineDateLink_" + cle, date.text)
		var ecusson := Office.opponent_crest(adversaire, 28)
		ecusson.name += str(i)
		card.add_child(ecusson)
		D.place(ecusson, Rect2(262, y + 8, 28, 28))
		Office.reading_overlay(app, card, Rect2(262, y + 8, 28, 28), Office.club_reading_target(app, adversaire), "OfficeTimelineClubCrest_" + cle, G.club_name(adversaire))
		var nom := D.text(card, 300, y + 29, G.club_name(adversaire), 20, Charte.IVOIRE, 600, w - 300 - 190)
		Office.describe_fixture(nom, nom.text + " · " + mot)
		_label_reading(app, card, nom, Office.club_reading_target(app, adversaire), "OfficeTimelineClubName_" + cle, nom.text)
		var marque := C.icon(C.fixture_location_icon(lieu, true), 22, Charte.IVOIRE_2)
		marque.name = "OfficeVenueIcon%d" % i
		card.add_child(marque)
		D.place(marque, Rect2(w - 176, y + 11, 22, 22))
		D.text(card, w - 146, y + 29, mot, 18, Charte.IVOIRE_2, 500, 90, HORIZONTAL_ALIGNMENT_LEFT, true)
		var etape := Office.short_fixture_label(app.model, fixture).get_slice(" · ", 1)
		if etape.is_empty(): etape = Office.short_fixture_label(app.model, fixture)
		D.text(card, w - 24, y + 29, etape.left(8), 18, Charte.IVOIRE_2, 500, 60, HORIZONTAL_ALIGNMENT_RIGHT, true)
	return Callable()

## Dernier résultat (bloc « Résultats » d'avant #1017, réduit à la rencontre la plus récente) dans l'en-tête des
## prochains matchs : pastille V / N / D et score de notre côté (ouvre la rencontre), écusson adverse (ouvre le club).
static func _dernier_resultat(card: Panel, app: Control, x: float, fin: float) -> void:
	var joues: Array = app.model.get("calendar", []).filter(func(fixture: Dictionary):
		var score: Variant = fixture.get("score")
		return fixture.get("played", false) and score is Array and score.size() == 2)
	if joues.is_empty(): return
	var fixture: Dictionary = joues[-1]
	var club_id: Variant = app.model.club.id
	var cote := 0 if fixture.get("home", {}).get("id") == club_id else 1
	var adversaire: Dictionary = fixture.get("away", {}) if cote == 0 else fixture.get("home", {})
	var score: Array = fixture.score
	var lettre := "N"
	if score[cote] != score[1 - cote] or fixture.get("winner") != null:
		var gagne: bool = (fixture.get("winner") == club_id) if score[cote] == score[1 - cote] else score[cote] > score[1 - cote]
		lettre = "V" if gagne else "D"
	var texte := "%s – %s" % [G.n(score[cote]), G.n(score[1 - cote])]
	var largeur := _largeur(texte, 21, C.font(700)) + 4
	if x + 38 + largeur + 10 + 28 > fin: return
	var cle := str(fixture.get("id", fixture.get("date", ""))).validate_node_name()
	var resume := " · ".join([Office.timeline_period(fixture), G.club_name(adversaire), texte])
	_pastille(card, x, 16, lettre)
	var points := D.text(card, x + 38, 36, texte, 21, Charte.IVOIRE, 700, largeur)
	points.name = "OfficeRecentScore"
	Office.describe_fixture(points, resume)
	Office.reading_overlay(app, card, Rect2(x - 4, 10, 38 + largeur + 8, 32), Office.score_reading_target(app, fixture), "OfficeRecentFixture_" + cle, "Rencontre · " + resume)
	var ecusson := Office.opponent_crest(adversaire, 28)
	ecusson.name = "OfficeRecentCrest"
	card.add_child(ecusson)
	D.place(ecusson, Rect2(x + 38 + largeur + 10, 12, 28, 28))
	Office.reading_overlay(app, card, Rect2(x + 38 + largeur + 10, 12, 28, 28), Office.club_reading_target(app, adversaire), "OfficeRecentClubCrest_" + cle, G.club_name(adversaire))
