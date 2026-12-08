extends "res://ui/immersive08/office_bureau_gauche.gd"
## Bureau C2, colonne du milieu : « MON XV POUR <jour> » sur un grand terrain vertical (15 titulaires : numéro, nom,
## note de saison, condition ; indisponible en rouge, à surveiller en orange), banc 16-23 avec notes, portes Plan de jeu
## et avant-match. Survol d'un joueur : cerclé, avec l'étiquette de sa destination ; clic : sa fiche.

## Place des numéros 1 à 15 sur le terrain (fraction de largeur, fraction de hauteur), avants en haut.
const POSTES := {1: Vector2(.2, .02), 2: Vector2(.5, .02), 3: Vector2(.8, .02), 4: Vector2(.36, .17), 5: Vector2(.64, .17),
	6: Vector2(.13, .32), 8: Vector2(.5, .34), 7: Vector2(.87, .32), 9: Vector2(.37, .5), 10: Vector2(.63, .56),
	11: Vector2(.1, .73), 12: Vector2(.36, .72), 13: Vector2(.62, .76), 14: Vector2(.9, .73), 15: Vector2(.5, 1.0)}
const ETIQUETTE := Color(0.047, 0.067, 0.078, 0.84)

static func titre_xv(model: Dictionary) -> String:
	var next := P.next_fixture(model)
	var j := jour_semaine(str(next.get("date", ""))) if not next.is_empty() else -1
	return "Mon XV pour " + JOURS_LONGS[j].to_lower() if j >= 0 else "Mon XV"

static func a_remplacer(places: Array) -> int:
	var n := 0
	for p: Dictionary in places:
		if int(p.slot) < 15 and (p.joueur.is_empty() or etat_joueur(p.joueur) == "blesse"): n += 1
	return n

static func pas_banc() -> float:
	return atteinte(maxf(32.0, lh(18) + 6.0))

static func porte_h() -> float:
	return atteinte(maxf(44.0, lh(17) + 14.0))

static func _xv(card: Panel, app: Control, w: float, h: float, places: Array) -> void:
	var pad := 14.0
	var y := tete_h()
	var bas := h - pad
	# Portes en pied : Plan de jeu, puis l'avant-match s'il y a un prochain match.
	var ph := porte_h()
	var next := P.next_fixture(app.model)
	var portes: Array = [["Plan de jeu", "", func(): app._navigate("Plan de jeu"), "OfficeXvPlanDeJeu"]]
	if not next.is_empty():
		portes.append(["Avant-match", G.club_name(Office.fixture_opponent(app.model, next)), func(): app._navigate("Préparation"), "OfficePreparationAction"])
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
	var d := clampf(terrain.size.y * .07, 34.0, 52.0)
	var bloc_h := d + 2.0 + lh(19) + lh(15)
	var nom_max := terrain.size.x / 4.4
	for place: Dictionary in places:
		if int(place.slot) >= 15: continue
		var pos: Vector2 = POSTES.get(int(place.numero), Vector2(.5, .5))
		var cx := terrain.position.x + 12.0 + pos.x * (terrain.size.x - 24.0)
		var top := terrain.position.y + 8.0 + pos.y * (terrain.size.y - 16.0 - bloc_h)
		_titulaire(card, app, Vector2(cx, top), d, nom_max, place)

static func _pelouse(card: Panel, r: Rect2) -> void:
	var fond := D.rect(card, r, Charte.PELOUSE, 10)
	fond.name = "OfficeXvTerrain"
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var bandes := 9
	for i in bandes:
		if i % 2 == 1: D.rect(fond, Rect2(0, r.size.y * i / bandes, r.size.x, r.size.y / bandes + 1), Charte.PELOUSE_2)
	for f: float in [.08, .3, .5, .7, .92]:
		D.line(fond, Vector2(0, r.size.y * f), Vector2(r.size.x, r.size.y * f), Color(Charte.CREME, .18 if f != .5 else .3), 2 if f == .5 else 1)

## Un titulaire : rond numéroté (couleur d'état), nom sur étiquette sombre, note · condition ; survol cerclé + destination.
static func _titulaire(card: Panel, app: Control, haut_centre: Vector2, d: float, nom_max: float, place: Dictionary) -> void:
	var p: Dictionary = place.joueur
	var numero := str(place.numero)
	var etat := etat_joueur(p)
	var fond := Charte.IVOIRE if etat == "" else couleur_etat(etat)
	if p.is_empty(): fond = Charte.PANNEAU_3
	var cx := haut_centre.x
	var top := haut_centre.y
	var rond := D.rect(card, Rect2(cx - d / 2.0, top, d, d), fond, 999)
	rond.name = "OfficeXvNumero" + numero
	_t(rond, d / 2.0, d / 2.0 + asc(fz(22), 800) * .36, numero, 22, Charte.PANNEAU if etat != "blesse" and not p.is_empty() else Charte.IVOIRE, 800, d, HORIZONTAL_ALIGNMENT_CENTER)
	var nom := _nom_court(str(p.get("name", ""))) if not p.is_empty() else TIRET
	var nom_w := minf(lw(nom, 19, 800) + 14.0, nom_max)
	var ny := top + d + 2.0
	var etiquette := D.rect(card, Rect2(cx - nom_w / 2.0, ny, nom_w, lh(19, 800)), ETIQUETTE, 5)
	etiquette.name = "OfficeXvNom" + numero
	_t(card, cx, ny + asc(19, 800), nom, 19, couleur_etat(etat) if etat != "" else Charte.IVOIRE, 800, nom_w - 14.0, HORIZONTAL_ALIGNMENT_CENTER)
	var sous := absence(p) if etat == "blesse" else (texte_note(note_saison(app.model, str(p.get("id", "")))) + "  " + condition(p) if not p.is_empty() else "")
	if not sous.is_empty():
		var sw := lw(sous, 15, 700) + 10.0
		D.rect(card, Rect2(cx - sw / 2.0, ny + lh(19, 800) + 1.0, sw, lh(15)), ETIQUETTE, 4)
		_t(card, cx, ny + lh(19, 800) + 1.0 + asc(15), sous, 15, ROUGE if etat == "blesse" else ORANGE if etat == "fatigue" else Charte.IVOIRE_2, 700, sw - 10.0, HORIZONTAL_ALIGNMENT_CENTER)
	if p.is_empty(): return
	# Survol : anneau autour du rond et étiquette de destination au-dessus ; clic : fiche du joueur.
	var anneau := D.rect(card, Rect2(cx - d / 2.0 - 5.0, top - 5.0, d + 10.0, d + 10.0), Color.TRANSPARENT, 999, ACCENT)
	anneau.name = "OfficeXvSurvol" + numero
	var style := anneau.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null: style.set_border_width_all(maxi(2, C.px(4)))
	anneau.visible = false
	var texte_dest := "Fiche de " + nom.capitalize()
	var tw := lw(texte_dest, 16, 800) + 18.0
	var tag := D.rect(card, Rect2(cx - tw / 2.0, top - lh(16) - 14.0, tw, lh(16) + 6.0), Color("e8eef2"), 6)
	tag.name = "OfficeXvDestination" + numero
	_t(tag, 9.0, 3.0 + asc(16), texte_dest, 16, Color("10161b"), 800, tw - 18.0)
	tag.visible = false
	tag.z_index = 2
	var zone_w := maxf(d, nom_w) + 8.0
	var bouton := Link.styled_button(card, _cible_24(Rect2(cx - zone_w / 2.0, top - 4.0, zone_w, d + 8.0 + lh(19, 800) + lh(15))), "", 18, Charte.IVOIRE, "OfficeXvJoueur" + numero)
	for etat_style in ["normal", "hover", "pressed", "focus"]: bouton.add_theme_stylebox_override(etat_style, StyleBoxEmpty.new())
	bouton.tooltip_text = texte_dest
	bouton.accessibility_name = texte_dest
	var id := str(p.get("id", ""))
	bouton.pressed.connect(func(): ouvrir_joueur(app, id))
	var montrer := func(oui: bool):
		if is_instance_valid(anneau): anneau.visible = oui
		if is_instance_valid(tag): tag.visible = oui
	bouton.mouse_entered.connect(montrer.bind(true))
	bouton.mouse_exited.connect(montrer.bind(false))
	bouton.focus_entered.connect(montrer.bind(true))
	bouton.focus_exited.connect(montrer.bind(false))
	# Le dessin du survol passe au-dessus des voisins.
	card.move_child(anneau, card.get_child_count() - 1)
	card.move_child(tag, card.get_child_count() - 1)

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
	var droite_txt := absence(p) if etat == "blesse" else texte_note(note_saison(app.model, str(p.get("id", "")))) if not p.is_empty() else ""
	var dw := lw(droite_txt, 17) + 4.0 if not droite_txt.is_empty() else 0.0
	var nw := lw(numero, 18, 800) + 8.0
	_t(card, r.position.x + 8.0, base, numero, 18, Charte.IVOIRE_3, 800, nw)
	_t(card, r.position.x + 8.0 + nw, base, nom, 18, couleur_etat(etat), 800, r.size.x - 24.0 - nw - dw)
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
