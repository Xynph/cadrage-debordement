extends "res://ui/immersive08/office_bureau_gauche.gd"
## Bureau C2, colonne du milieu : « MON XV POUR <jour> » sur un grand terrain vertical (15 titulaires : numéro, nom,
## note de saison, condition ; indisponible en rouge, à surveiller en orange), banc 16-23 avec notes, portes Plan de jeu
## et avant-match. Survol d'un joueur : cerclé, avec l'étiquette de sa destination ; clic : sa fiche.

## Place des numéros 1 à 15 sur le terrain (fraction de largeur, fraction de hauteur), avants en haut.
## Largeur de chaque numéro sur le terrain (la hauteur vient de RANGS) ; rangées voisines en quinconce quand c'est possible.
const POSTES := {1: Vector2(.2, 0), 2: Vector2(.5, 0), 3: Vector2(.8, 0), 4: Vector2(.35, 0), 5: Vector2(.65, 0),
	6: Vector2(.1, 0), 8: Vector2(.5, 0), 7: Vector2(.9, 0), 9: Vector2(.3, 0), 10: Vector2(.7, 0),
	11: Vector2(.08, 0), 12: Vector2(.37, 0), 13: Vector2(.63, 0), 14: Vector2(.92, 0), 15: Vector2(.5, 0)}
## Rangée de chaque numéro sur le terrain (0 : première ligne … 5 : arrière).
const RANGS := {1: 0, 2: 0, 3: 0, 4: 1, 5: 1, 6: 2, 7: 2, 8: 2, 9: 3, 10: 3, 11: 4, 12: 4, 13: 4, 14: 4, 15: 5}
const ETIQUETTE := Color(0.047, 0.067, 0.078, 0.84)

static func titre_xv(model: Dictionary) -> String:
	var next := prochain_match(model)
	var date := str(next.get("date", ""))
	var j := jour_semaine(date) if not next.is_empty() else -1
	if j < 0: return "Mon XV"
	# « samedi » dit le prochain samedi : au-delà d'une semaine, la date (« Mon XV pour le 05/09 »).
	var auj := aujourdhui(model)
	if not auj.is_empty() and date > decaler(auj, 6): return "Mon XV pour le " + date_breve(date)
	return "Mon XV pour " + JOURS_LONGS[j].to_lower()

static func a_remplacer(places: Array) -> int:
	var n := 0
	for p: Dictionary in places:
		if int(p.slot) < 15 and (p.joueur.is_empty() or etat_joueur(p.joueur) == "blesse"): n += 1
	return n

## Pastille de « Mon XV » : places jamais remplies, ou blessés à remplacer.
static func places_a_pourvoir(places: Array) -> String:
	var n := a_remplacer(places)
	if n == 0: return ""
	var vides := places.filter(func(p: Dictionary) -> bool: return int(p.slot) < 15 and p.joueur.is_empty()).size()
	return ("%d place%s vide%s" % [n, "s" if n > 1 else "", "s" if n > 1 else ""]) if vides == n else "%d à remplacer" % n

static func pas_banc() -> float:
	return atteinte(maxf(32.0, lh(18) + 6.0))

static func porte_h() -> float:
	return atteinte(maxf(44.0, lh(17) + 14.0))

static func _xv(card: Panel, app: Control, w: float, h: float, places: Array) -> void:
	var pad := 16.0
	var y := tete_h()
	var bas := h - pad
	# Portes en pied : Plan de jeu, puis l'avant-match s'il y a un prochain match.
	var ph := porte_h()
	var next := prochain_match(app.model)
	var portes: Array = [["Plan de jeu", "", func(): app._navigate("Plan de jeu"), "OfficeXvPlanDeJeu"]]
	if not next.is_empty() and not est_amical(app.model, next):
		# Le jour de match, la porte porte le nom du bouton Continuer de la barre (« Préparation », « Avant-match »…).
		var nom_barre := str(app.continue_name()) if app.has_method("continue_name") else ""
		var nom_porte := nom_barre.substr(0, 1) + nom_barre.substr(1).to_lower() if nom_barre in ["PRÉPARATION", "AVANT-MATCH", "DIRECT", "APRÈS-MATCH"] else "Avant-match"
		# Sélection : pas de Préparation du club, la porte mène à l'avant-match.
		var route := "Match" if Amicaux.selection(next) else "Préparation"
		portes.append([nom_porte, G.club_name(adversaire_de(app.model, next)), func(): app._navigate(route), "OfficePreparationAction"])
	var pw := (w - pad * 2 - 10.0 * (portes.size() - 1)) / portes.size()
	for i in portes.size():
		_porte(card, Rect2(pad + i * (pw + 10.0), bas - ph, pw, ph), portes[i])
	bas -= ph + 10.0
	# Banc : 16 à 23 sur deux colonnes.
	var banc: Array = places.filter(func(p: Dictionary): return int(p.slot) >= 15)
	if not banc.is_empty():
		var pb := pas_banc()
		var lignes := ceili(banc.size() / 2.0)
		var banc_h := lh(14) + 4.0 + lignes * pb
		var by := bas - banc_h
		_t(card, pad + 2, by + asc(14), "REMPLAÇANTS", 14, Charte.IVOIRE_3, 800, 300)
		var cw := (w - pad * 2 - 8.0) / 2.0
		for i in banc.size():
			var place: Dictionary = banc[i]
			_remplacant(card, app, Rect2(pad + (i / lignes) * (cw + 8.0), by + lh(14) + 4.0 + (i % lignes) * pb, cw, pb - 4.0), place)
		bas = by - 8.0
	# Terrain.
	var terrain := Rect2(pad, y + 4.0, w - pad * 2, bas - y - 4.0)
	_pelouse(card, terrain)
	# Visages (choix de Léo, 08/12) : le plus grand rond possible, jusqu'à 72 unités (~60 px réels en 1920), sur toute la
	# hauteur du terrain en six rangées. Deux joueurs de rangées différentes trop proches en largeur doivent être séparés
	# d'un bloc entier (rond, nom, « note · % ») ; le rond est réduit jusqu'à ce que tout tienne, puis seulement la ligne
	# « note · % » s'efface (le signe d'absence reste sur le rond). Jamais de chevauchement.
	# Nom long : jusqu'à un tiers du terrain, recentré vers l'intérieur au bord (ailes) plutôt que coupé.
	var nom_max := terrain.size.x / 3.4
	var titulaires: Array = places.filter(func(p: Dictionary): return int(p.slot) < 15)
	var xs := {}
	var xs_nom := {}
	var largeurs := {}
	for place: Dictionary in titulaires:
		var n_ := int(place.numero)
		var pos: Vector2 = POSTES.get(n_, Vector2(.5, .5))
		xs[n_] = terrain.position.x + 12.0 + pos.x * (terrain.size.x - 24.0)
		var p_: Dictionary = place.joueur
		largeurs[n_] = minf(lw(_nom_court(str(p_.get("name", ""))) if not p_.is_empty() else TIRET, 19, 800) + 14.0, nom_max)
		xs_nom[n_] = clampf(float(xs[n_]), terrain.position.x + 4.0 + float(largeurs[n_]) / 2.0, terrain.end.x - 4.0 - float(largeurs[n_]) / 2.0)
	var haut_utile := terrain.size.y - 16.0
	var avec_sous := true
	var d := 72.0
	var ecarts: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	for _essai in 200:
		var texte_h := lh(19, 800) + (lh(15) + 1.0 if avec_sous else 0.0)
		var bloc := d + 2.0 + texte_h
		# Contraintes : pour deux joueurs de rangées ra < rb, l'écart vertical juste nécessaire pour qu'aucune pièce de
		# l'un (rond avec pastille et signe, puis nom et « note · % ») ne touche une pièce de l'autre : deux rangées
		# décalées en largeur s'emboîtent (rond à côté du nom), deux joueurs l'un sous l'autre sont séparés d'un bloc.
		var demi_rond := d / 2.0 + maxf(d * .5, lh(15, 800)) * .3 + 3.0
		var contraintes: Array = []
		for i in titulaires.size():
			for j in range(i + 1, titulaires.size()):
				var ni := int(titulaires[i].numero)
				var nj := int(titulaires[j].numero)
				if int(RANGS.get(ni, 0)) == int(RANGS.get(nj, 0)): continue
				var haut_n := ni if int(RANGS.get(ni, 0)) < int(RANGS.get(nj, 0)) else nj
				var bas_n := nj if haut_n == ni else ni
				# Pièces [centre, demi-largeur, haut, bas] à partir du haut du rond.
				var pieces_haut := [[float(xs[haut_n]), demi_rond, 0.0, d], [float(xs_nom[haut_n]), float(largeurs[haut_n]) / 2.0, d + 2.0, bloc]]
				var pieces_bas := [[float(xs[bas_n]), demi_rond, 0.0, d], [float(xs_nom[bas_n]), float(largeurs[bas_n]) / 2.0, d + 2.0, bloc]]
				var besoin := 0.0
				for a: Array in pieces_haut:
					for b: Array in pieces_bas:
						if absf(float(a[0]) - float(b[0])) < float(a[1]) + float(b[1]) + 4.0: besoin = maxf(besoin, float(a[3]) - float(b[2]) + 4.0)
				if besoin > 0.0: contraintes.append([int(RANGS.get(haut_n, 0)), int(RANGS.get(bas_n, 0)), besoin])
		contraintes.sort_custom(func(u: Array, v: Array): return u[1] - u[0] < v[1] - v[0])
		ecarts = [0.0, 0.0, 0.0, 0.0, 0.0]
		for c: Array in contraintes:
			var somme := 0.0
			for k in range(c[0], c[1]): somme += float(ecarts[k])
			if somme < float(c[2]):
				for k in range(c[0], c[1]): ecarts[k] = float(ecarts[k]) + (float(c[2]) - somme) / float(c[1] - c[0])
		var total := bloc
		for e: float in ecarts: total += e
		if total <= haut_utile or (d <= 24.0 and not avec_sous):
			var reste := maxf(0.0, haut_utile - total) / 5.0
			for k in 5: ecarts[k] = float(ecarts[k]) + reste
			break
		if d * C.density * echelle < 26.0 and avec_sous:
			avec_sous = false
			d = 72.0
			continue
		d -= 2.0
	var hauts: Array = [0.0]
	for k in 5: hauts.append(float(hauts[k]) + float(ecarts[k]))
	for place: Dictionary in titulaires:
		var cx: float = xs[int(place.numero)]
		var top := terrain.position.y + 8.0 + float(hauts[int(RANGS.get(int(place.numero), 0))])
		_titulaire(card, app, Vector2(cx, top), d, nom_max, place, avec_sous, float(xs_nom[int(place.numero)]))

static func _pelouse(card: Panel, r: Rect2) -> void:
	var fond := D.rect(card, r, Charte.PELOUSE, Charte.RAYON_CARTE)
	fond.name = "OfficeXvTerrain"
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var bandes := 9
	for i in bandes:
		if i % 2 == 1: D.rect(fond, Rect2(0, r.size.y * i / bandes, r.size.x, r.size.y / bandes + 1), Charte.PELOUSE_2)
	for f: float in [.08, .3, .5, .7, .92]:
		D.line(fond, Vector2(0, r.size.y * f), Vector2(r.size.x, r.size.y * f), Color(Charte.CREME, .18 if f != .5 else .3), 2 if f == .5 else 1)

## Pastille aux couleurs de notre club (choix de Léo du 08/12/2026) : fond = couleur du club (sa deuxième si la première
## est dorée, l'or restant à Continuer), encre claire ou sombre selon le contraste, liseré de la deuxième couleur, ou
## crème / nuit si la pastille se confond avec la pelouse. {fond, encre, liseré}.
static func pastille_club(model: Dictionary) -> Dictionary:
	var identite := G.identity(model.get("club", {}))
	var fond := IdentiteClub.primary(identite)
	var second := IdentiteClub.secondary(identite, fond)
	if Charte._proche_de_l_or(fond) and not Charte._proche_de_l_or(second):
		var t := fond
		fond = second
		second = t
	# L'or reste à Continuer : un club tout or garde sa teinte assombrie, un liseré or devient l'encre.
	if Charte._proche_de_l_or(fond): fond = Color.from_hsv(fond.h, fond.s, .4)
	var encre := Charte.IVOIRE if Charte.contraste(Charte.IVOIRE, fond) >= Charte.contraste(Charte.NUIT, fond) else Charte.NUIT
	var lisere := second
	if Charte._proche_de_l_or(lisere) or Charte.contraste(lisere, fond) < 1.6: lisere = encre
	if minf(Charte.contraste(fond, Charte.PELOUSE), Charte.contraste(fond, Charte.PELOUSE_2)) < 1.8 and minf(Charte.contraste(lisere, Charte.PELOUSE), Charte.contraste(lisere, Charte.PELOUSE_2)) < 1.8:
		lisere = Charte.CREME if fond.get_luminance() < .45 else Charte.NUIT
	return {"fond": fond, "encre": encre, "lisere": lisere}

## Un titulaire : pastille numérotée aux couleurs du club (blessé ou absent : pastille éteinte et signe rouge ✚ / !),
## nom sur étiquette sombre, note · condition (le % seul porte la fatigue) ; survol cerclé + destination.
static func _titulaire(card: Panel, app: Control, haut_centre: Vector2, d: float, nom_max: float, place: Dictionary, avec_sous: bool = true, nom_cx: float = NAN) -> void:
	var p: Dictionary = place.joueur
	var numero := str(place.numero)
	var etat := etat_joueur(p)
	var couleurs := pastille_club(app.model)
	var fond: Color = couleurs.fond
	var encre: Color = couleurs.encre
	if p.is_empty() or etat == "blesse":
		fond = Charte.PANNEAU_3
		encre = Charte.IVOIRE_2
	var cx := haut_centre.x
	var top := haut_centre.y
	var rond := D.rect(card, Rect2(cx - d / 2.0, top, d, d), fond, 999, couleurs.lisere if not p.is_empty() and etat != "blesse" else Charte.IVOIRE_3)
	rond.name = "OfficeXvNumero" + numero
	var style_rond := rond.get_theme_stylebox("panel") as StyleBoxFlat
	if style_rond != null: style_rond.set_border_width_all(maxi(2, C.px(3)))
	if p.is_empty():
		_t(rond, d / 2.0, d / 2.0 + asc(fz(22), 800) * .36, numero, 22, encre, 800, d, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		# Visage du joueur (même source que l'Effectif : portrait du jeu, repli compris) dans l'anneau aux couleurs du club ;
		# blessé ou absent : visage éteint. Numéro en petite pastille accrochée en bas à gauche.
		var e := maxf(3.0, d * .1)
		var visage := _portrait_cercle(card, Rect2(cx - d / 2.0 + e, top + e, d - 2.0 * e, d - 2.0 * e), p)
		visage.name = "OfficeXvVisage" + numero
		if etat == "blesse": visage.modulate = Color(.55, .55, .55, .8)
		var s := maxf(d * .5, lh(15, 800))
		var pastille := D.rect(card, Rect2(cx - d / 2.0 - s * .3, top + d - s * .85, s, s), couleurs.fond if etat != "blesse" else Charte.PANNEAU_3, 999, couleurs.lisere if etat != "blesse" else Charte.IVOIRE_3)
		pastille.name = "OfficeXvPastille" + numero
		var style_p := pastille.get_theme_stylebox("panel") as StyleBoxFlat
		if style_p != null: style_p.set_border_width_all(maxi(1, C.px(2)))
		_t(pastille, s / 2.0, s / 2.0 + asc(fz(15), 800) * .36, numero, 15, couleurs.encre if etat != "blesse" else Charte.IVOIRE_2, 800, s, HORIZONTAL_ALIGNMENT_CENTER)
	if etat == "blesse":
		# Signe d'absence (forme, pas seulement couleur) : rond rouge à croix blanche (blessé) ou « ! » (suspendu, sélection).
		var s := maxf(d * .46, lh(15, 800))
		var signe := D.rect(card, Rect2(cx + d / 2.0 - s * .7, top - s * .3, s, s), ROUGE, 999, Charte.IVOIRE)
		signe.name = "OfficeXvAbsent" + numero
		var croix := absence(p).begins_with("✚")
		_t(signe, s / 2.0, s / 2.0 + asc(15, 800) * .36, "✚" if croix else "!", 15, Charte.IVOIRE, 800, s, HORIZONTAL_ALIGNMENT_CENTER)
	var nom := _nom_court(str(p.get("name", ""))) if not p.is_empty() else TIRET
	var nom_w := minf(lw(nom, 19, 800) + 14.0, nom_max)
	var ny := top + d + 2.0
	var nx := cx if is_nan(nom_cx) else nom_cx
	var etiquette := D.rect(card, Rect2(nx - nom_w / 2.0, ny, nom_w, lh(19, 800)), ETIQUETTE, 5)
	etiquette.name = "OfficeXvNom" + numero
	_t(card, nx, ny + asc(19, 800), nom, 19, Charte.IVOIRE_2 if etat == "blesse" else Charte.IVOIRE, 800, nom_w - 14.0, HORIZONTAL_ALIGNMENT_CENTER)
	# Sans note de saison (aucun match joué) : la condition seule, jamais un tiret qui se lirait « - 100 % ».
	var note: Variant = note_forme(app.model, str(p.get("id", ""))) if not p.is_empty() else null
	var sous := absence(p) if etat == "blesse" else ((texte_note(note) + "  " if note != null else "") + condition(p) if not p.is_empty() else "")
	if not sous.is_empty() and avec_sous:
		var sw := lw(sous, 15, 700) + 10.0
		D.rect(card, Rect2(nx - sw / 2.0, ny + lh(19, 800) + 1.0, sw, lh(15)), ETIQUETTE, 4)
		_t(card, nx, ny + lh(19, 800) + 1.0 + asc(15), sous, 15, ROUGE if etat == "blesse" else couleur_condition(p), 700, sw - 10.0, HORIZONTAL_ALIGNMENT_CENTER)
	if p.is_empty(): return
	# Survol : anneau autour du rond, sans texte (aucune bulle au survol) ; clic : fiche du joueur.
	var anneau := D.rect(card, Rect2(cx - d / 2.0 - 5.0, top - 5.0, d + 10.0, d + 10.0), Color.TRANSPARENT, 999, ACCENT)
	anneau.name = "OfficeXvSurvol" + numero
	var style := anneau.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null: style.set_border_width_all(maxi(2, C.px(4)))
	anneau.visible = false
	var texte_dest := "Fiche de " + nom.capitalize()
	var zone_w := maxf(d, nom_w) + 8.0
	var bouton := Link.styled_button(card, _cible_24(Rect2(cx - zone_w / 2.0, top - 4.0, zone_w, d + 8.0 + lh(19, 800) + lh(15))), "", 18, Charte.IVOIRE, "OfficeXvJoueur" + numero)
	for etat_style in ["normal", "hover", "pressed", "focus"]: bouton.add_theme_stylebox_override(etat_style, StyleBoxEmpty.new())
	bouton.tooltip_text = texte_dest
	bouton.accessibility_name = texte_dest
	var id := str(p.get("id", ""))
	bouton.pressed.connect(func(): ouvrir_joueur(app, id))
	var montrer := func(oui: bool):
		if is_instance_valid(anneau): anneau.visible = oui
	bouton.mouse_entered.connect(montrer.bind(true))
	bouton.mouse_exited.connect(montrer.bind(false))
	bouton.focus_entered.connect(montrer.bind(true))
	bouton.focus_exited.connect(montrer.bind(false))
	# Le dessin du survol passe au-dessus des voisins.
	card.move_child(anneau, card.get_child_count() - 1)

## Un remplaçant : « 16 NOM … note » sur une ligne qui s'allume ; clic : sa fiche.
static func _remplacant(card: Panel, app: Control, r: Rect2, place: Dictionary) -> void:
	var p: Dictionary = place.joueur
	var numero := str(place.numero)
	D.rect(card, r, Color(Charte.PANNEAU_3, .9), 6)
	var nom := _nom_court(str(p.get("name", ""))) if not p.is_empty() else TIRET
	if not p.is_empty():
		_ligne(card, r, func(): ouvrir_joueur(app, str(p.id)), "OfficeXvBanc" + numero, "Fiche de " + nom.capitalize())
	var etat := etat_joueur(p)
	var base := r.position.y + (r.size.y - lh(18)) / 2.0 + asc(18)
	var droite_txt := absence(p) if etat == "blesse" else texte_note(note_forme(app.model, str(p.get("id", "")))) if not p.is_empty() else ""
	var dw := lw(droite_txt, 17) + 4.0 if not droite_txt.is_empty() else 0.0
	var nw := lw(numero, 18, 800) + 8.0
	_t(card, r.position.x + 8.0, base, numero, 18, Charte.IVOIRE_3, 800, nw)
	_t(card, r.position.x + 8.0 + nw, base, nom, 18, ROUGE if etat == "blesse" else Charte.IVOIRE, 800, r.size.x - 24.0 - nw - dw)
	if dw > 0.0: _t(card, r.end.x - 8.0, base, droite_txt, 17, ROUGE if etat == "blesse" else Charte.IVOIRE_2, 700, dw, HORIZONTAL_ALIGNMENT_RIGHT)

## Porte en pied du XV : libellé, valeur, flèche ; la ligne s'allume au survol.
static func _porte(card: Panel, r: Rect2, porte: Array) -> void:
	D.rect(card, r, Color(Charte.PANNEAU_3, .95), 8)
	_ligne(card, r, porte[2], str(porte[3]), str(porte[0]) + ((" · " + str(porte[1])) if not str(porte[1]).is_empty() else ""))
	var base := r.position.y + (r.size.y - lh(17)) / 2.0 + asc(17)
	var lw0 := lw(str(porte[0]), 15, 600) + 10.0
	var place := r.size.x - 50.0
	var valeur := str(porte[1])
	# Sans place pour le libellé et la valeur entiers : le libellé seul (la valeur reste dans l'infobulle).
	if not valeur.is_empty() and lw0 + lw(valeur, 17, 800) + 4.0 > place: valeur = ""
	_t(card, r.position.x + 12.0, base, str(porte[0]), 15 if not valeur.is_empty() else 17, Charte.IVOIRE_2 if not valeur.is_empty() else Charte.IVOIRE, 600 if not valeur.is_empty() else 800, place)
	if not valeur.is_empty(): _t(card, r.position.x + 12.0 + lw0, base, valeur, 17, Charte.IVOIRE, 800, place - lw0)
	_t(card, r.end.x - 12.0, base, "→", 18, ACCENT, 800, 24, HORIZONTAL_ALIGNMENT_RIGHT)
