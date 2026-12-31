extends RefCounted
## Création du manager, écrans 3 « Ton passé » et 4 « Ta fiche » (images validées par Léo le 31/12/2026,
## docs/etude-manager-personnalise-20261231.md) : à gauche les choix, à droite ce qu'ils changent ; puis le portrait, la grille des
## attributs (attributs_communs.gd) et l'appui et le poids de chaque choix. Les mots viennent de `passe_manager_mots.gd`, qui ne dit que ce que le moteur fait.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Visage = preload("res://ui/visage_manager.gd")
const I = preload("res://ui/immersive08/creation_identite.gd")
const Mots = preload("res://ui/immersive08/passe_manager_mots.gd")
const Attributs = preload("res://ui/immersive08/attributs_manager.gd")
const PAPIER := Color("efe7d3")
## Écrans de création : 14 px au moins (attributs_communs.gd suit d'ordinaire le plancher de 12).
const PLANCHER := 14

static func _phrase(texte: String, unites: float, couleur: Color, graisse := 500) -> Label:
	var l := I._t(texte, unites, couleur, I._police(Charte.TEXTE, 0, I._fs(unites), graisse))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func _pile(sep: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", I._ri(sep))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v

static func _rangee(sep: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", I._ri(sep))
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h

static func titre_passe(e: Dictionary) -> String:
	var m: Array = Mots.PASSES[str(e.passe)]
	return I._accord(e, m[0], m[1])

# ================================================================ 3 · ton passé

static func passe(app: Control, scene: Control, e: Dictionary) -> void:
	# Les valeurs d'office sont présélectionnées : rien n'oblige à cliquer.
	for cle in ["passe", "poste", "diplome", "rugby", "caractere"]: I._marquer(e, cle)
	var cadre := I._panneau("CreationSheetFields", .93, 2.2, 1.6)
	I._poser(scene, cadre, 2.5, 7, 62, 45.2)
	var col := _pile(0)
	cadre.add_child(col)
	var haut := _pile(.6)
	haut.name = "CreationRowPast"
	col.add_child(haut)
	haut.add_child(I._sur("Ton passé"))
	for rang in 2:
		var r := _rangee(.7)
		haut.add_child(r)
		for k in 3: r.add_child(_tuile(app, e, I.PASSES[rang * 3 + k]))
	I._ressort(col)
	var bas := _rangee(2.4)
	bas.name = "CreationRowPosition"
	col.add_child(bas)
	var gauche := _pile(.6)
	gauche.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bas.add_child(gauche)
	var tete := _rangee(.5)
	gauche.add_child(tete)
	tete.add_child(I._sur("Ton poste"))
	tete.add_child(C.fill(Control.new()))
	if I.passe_joueur(str(e.passe)):
		var nom := I._t(I.nom_poste(e, int(e.poste)).to_upper(), .95, Charte.CREME, Charte.TITRE_EXTRA, .06)
		nom.name = "CreationPositionName"
		tete.add_child(nom)
	var terrain := I._terrain(app, e)
	terrain.custom_minimum_size = Vector2(I._r(27), I._r(17.4))
	gauche.add_child(terrain)
	var droite := _pile(0)
	bas.add_child(droite)
	droite.add_child(_pilules(app, e, "CreationRowRugby", "Le rugby que tu défends", "rugby", I.RUGBY, "CreationRugby_"))
	I._ressort(droite)
	droite.add_child(_pilules(app, e, "CreationRowCharacter", "Ton caractère", "caractere", I.CARACTERES, "CreationCharacter_"))
	I._ressort(col)
	# Diplôme : une ligne discrète.
	var ligne := _rangee(.5)
	ligne.name = "CreationRowDiploma"
	col.add_child(ligne)
	var sur := I._sur("Ton diplôme")
	sur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sur.custom_minimum_size.x = I._r(8.6)
	ligne.add_child(sur)
	for d: Array in I.DIPLOMES:
		var valeur: String = d[0]
		ligne.add_child(I._pil(d[1], str(e.diplome) == valeur, null, func(): I._changer(app, "diplome", valeur), "CreationDiploma_" + valeur, "p"))
	_effets(scene, e)

static func _tuile(app: Control, e: Dictionary, p: Array) -> Button:
	var valeur: String = p[0]
	var actif := str(e.passe) == valeur
	var b := Button.new()
	b.name = "CreationPast_" + valeur
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = I._r(5.7)
	b.set_meta("choisi", actif)
	b.accessibility_name = "%s. %s" % [I._accord(e, p[1], p[2]), Mots.PASSES[valeur][2]]
	for look in ["normal", "hover", "pressed", "hover_pressed"]:
		var fond: Color = Charte.CREME if actif else (Charte.PANNEAU_3 if look == "hover" else Charte.PANNEAU_2)
		b.add_theme_stylebox_override(look, I._boite(fond, .75, Charte.CREME if actif else Charte.FILET, 1))
	b.add_theme_stylebox_override("focus", I._boite(Color.TRANSPARENT, .75, Charte.OR, 2))
	b.pressed.connect(func(): I._changer(app, "passe", valeur))
	var col := _pile(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = I._r(1.1); col.offset_right = -I._r(.5)
	col.add_child(I._t(I._accord(e, p[1], p[2]).to_upper(), 1.6, Charte.ENCRE if actif else Charte.CREME, Charte.TITRE_EXTRA, .03))
	col.add_child(I._t(Mots.PASSES[valeur][2], 1.05, Charte.ENCRE_2 if actif else Charte.GRIS_VERT, I._police(Charte.TEXTE, 0, I._fs(1.05), 500)))
	return b

static func _pilules(app: Control, e: Dictionary, nom: String, titre: String, cle: String, table: Array, prefixe: String) -> VBoxContainer:
	var v := _pile(.6)
	v.name = nom
	v.add_child(I._sur(titre))
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", I._ri(.5))
	grille.add_theme_constant_override("v_separation", I._ri(.5))
	v.add_child(grille)
	for d: Array in table:
		var valeur: String = d[0]
		grille.add_child(I._pil(I._accord(e, d[1], d[2]) if d.size() > 3 else d[1], str(e[cle]) == valeur, d[d.size() - 1], func(): I._changer(app, cle, valeur), prefixe + valeur))
	return v

static func _carte(id: String, titre: String, teinte: Color, texte: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = id
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", I._boite(Charte.PANNEAU_2, .75, Color.TRANSPARENT, 1, 1.2, 1.0))
	var v := _pile(.6)
	p.add_child(v)
	var marque := PanelContainer.new()
	marque.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	marque.add_theme_stylebox_override("panel", I._boite(Charte.PANNEAU.lerp(teinte, .18), .375, Color.TRANSPARENT, 1, .7, .12))
	marque.add_child(I._t(titre.to_upper(), .98, teinte, Charte.TITRE_EXTRA, .05))
	v.add_child(marque)
	var l := _phrase(texte, 1.15, Charte.CREME)
	l.name = "Texte"
	v.add_child(l)
	return p

## Droite : l'appui et le poids du passé choisi, ce qui arrive, le début de la première lettre.
static func _effets(scene: Control, e: Dictionary) -> void:
	var m: Array = Mots.PASSES[str(e.passe)]
	var cadre := I._panneau("CreationPastEffects", .93, 2.0, 1.6)
	I._poser(scene, cadre, 66.5, 7, 51, 45.2)
	var col := _pile(0)
	cadre.add_child(col)
	var tete := _pile(-.2)
	col.add_child(tete)
	tete.add_child(I._sur("Ce que ça change"))
	var titre := I._t(titre_passe(e).to_upper(), 2.6, Charte.CREME, Charte.TITRE_FICHE, .01)
	titre.name = "CreationPastTitle"
	tete.add_child(titre)
	I._ressort(col)
	var duo := _rangee(.8)
	col.add_child(duo)
	duo.add_child(_carte("CreationPastHelp", "Un appui", Charte.VERT_CLAIR, m[3]))
	duo.add_child(_carte("CreationPastWeight", "Un poids", Charte.DORE, m[4]))
	I._ressort(col)
	var temps := _pile(0)
	temps.name = "CreationPastTimes"
	col.add_child(temps)
	var lignes := [["À l’arrivée", m[5]], ["En saison", I._accord(e, m[6], str(m[6]).replace("tu es jugé comme un autre", "tu es jugée comme une autre"))]]
	for k in lignes.size():
		var ligne := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.content_margin_top = I._r(.5); s.content_margin_bottom = I._r(.5)
		if k < lignes.size() - 1:
			s.border_color = Charte.FILET
			s.border_width_bottom = 1
		ligne.add_theme_stylebox_override("panel", s)
		temps.add_child(ligne)
		var r := _rangee(.6)
		ligne.add_child(r)
		var t := I._t(str(lignes[k][0]).to_upper(), .95, Charte.IVOIRE_3, Charte.TITRE_GRAS, .07)
		t.custom_minimum_size.x = I._r(9.5)
		r.add_child(t)
		r.add_child(_phrase(lignes[k][1], 1.15, Charte.CREME))
	I._ressort(col)
	# Profil en direct : la grille commune, à la même place que partout ; ce que tes choix ont déplacé à côté du chiffre.
	_grille(col, "CreationPastProfile", 47.0, 32.0, e, "manager", {"aide": false, "muet": true})
	I._ressort(col)
	var papier := PanelContainer.new()
	papier.name = "CreationPastLetter"
	papier.add_theme_stylebox_override("panel", I._boite(PAPIER, .75, Color.TRANSPARENT, 1, 1.4, .9))
	col.add_child(papier)
	var v := _pile(.35)
	papier.add_child(v)
	v.add_child(I._t("QUELQU’UN T’ÉCRIRA", .95, Charte.CLUB, Charte.TITRE_EXTRA, .1))
	v.add_child(_phrase(m[10], 1.15, Charte.ENCRE))
	v.add_child(I._t(m[11], 1.05, Charte.ENCRE_2, I._police(Charte.TEXTE, 0, I._fs(1.05), 700)))

# ================================================================ 4 · ta fiche

## Lignes de la fiche : [nom, appui, poids, durée, teinte, clé].
static func lignes(app: Control, e: Dictionary) -> Array:
	var m: Array = Mots.PASSES[str(e.passe)]
	var out := [[titre_passe(e), m[7], m[8], m[9], _teinte(I.PASSES, str(e.passe)), "passe"]]
	if I.passe_joueur(str(e.passe)):
		out.append([I.nom_poste(e, int(e.poste))] + Mots.poste(int(e.poste)) + [Charte.CREME, "poste"])
	for bloc in [["rugby", I.RUGBY, Mots.RUGBY], ["caractere", I.CARACTERES, Mots.CARACTERES]]:
		for d: Array in bloc[1]:
			if d[0] == str(e[bloc[0]]):
				out.append([I._accord(e, d[1], d[2]) if d.size() > 3 else d[1]] + bloc[2][d[0]] + [d[d.size() - 1], bloc[0]])
	for d: Array in I.DIPLOMES:
		if d[0] == str(e.diplome): out.append(["Diplôme " + str(d[1]).to_lower()] + Mots.DIPLOMES[d[0]] + [d[2], "diplome"])
	var club := I._club_choisi(app, e)
	if not club.is_empty():
		var ici := int(app.management_ui.get("selected_club", -1)) == int(club.get("id", -2))
		out.append([G.club_name(club)] + Mots.COEUR["ici" if ici else "ailleurs"] + [Charte.CREME, "coeur"])
	return out

static func _teinte(table: Array, valeur: String) -> Color:
	for d: Array in table:
		if d[0] == valeur: return d[d.size() - 1]
	return Charte.CREME

## Grille commune posée dans un conteneur : `unites` de large, `pas` d'une ligne.
static func _grille(col: Control, nom: String, unites: float, pas: float, e: Dictionary, metier: String, options: Dictionary) -> void:
	var joueur := I.passe_joueur(str(e.passe))
	var profil := Attributs.profil(e, joueur)
	var large := I._r(unites) / C.density
	var cadre := Control.new()
	cadre.name = nom
	cadre.custom_minimum_size = Vector2(large, Attributs.Communs.hauteur(pas)) * C.density
	cadre.set_meta("profil", profil)
	col.add_child(cadre)
	var o := options.duplicate()
	o.pas = pas
	o.eteints = Attributs.reglages().sansEffet
	var avant: int = C.plancher
	C.plancher = PLANCHER
	Attributs.Communs.grille(cadre, Rect2(10, 0, large - 20.0, Attributs.Communs.hauteur(pas)), Attributs.en_grille(profil), metier, Attributs.effets(profil), [], Attributs.deplacements(e, joueur), o)
	C.plancher = avant

## « Ta fiche » : tes attributs au centre, les métiers à essayer dessous ; à droite, ce que tes choix changent aussi.
static func fiche(app: Control, scene: Control, e: Dictionary) -> void:
	_portrait(app, scene, e)
	var centre := I._panneau("CreationSheetAttributes", .93, 2.0, 1.4)
	I._poser(scene, centre, 30.5, 7, 55, 45.2)
	var milieu := _pile(0)
	centre.add_child(milieu)
	var tete := _rangee(.6)
	milieu.add_child(tete)
	tete.add_child(I._sur("Tes attributs"))
	tete.add_child(C.fill(Control.new()))
	var diplome := ""
	for d: Array in I.DIPLOMES:
		if d[0] == str(e.diplome): diplome = str(d[1])
	tete.add_child(I._t(("Diplôme %s : jusqu’à %d" % [diplome, int(Attributs.reglages().plafond.get(str(e.diplome), 20))]).to_upper(), .95, Charte.DORE, Charte.TITRE_EXTRA, .06))
	I._ressort(milieu)
	var metier := str(app.management_ui.get("creation_metier", "manager"))
	_grille(milieu, "CreationSheetGrid", 51.0, 52.0, e, metier, {})
	I._ressort(milieu)
	milieu.add_child(I._sur("Et dans un autre métier ?"))
	var large := I._r(51.0) / C.density
	var liste := Control.new()
	liste.name = "CreationSheetRoles"
	liste.custom_minimum_size = Vector2(large, 5 * 50.0) * C.density
	milieu.add_child(liste)
	var avant: int = C.plancher
	C.plancher = PLANCHER
	Attributs.Communs.metiers(liste, Rect2(0, 0, large, 5 * 50.0), metier, "manager", func(id: String):
		app.management_ui.creation_metier = id
		I.aller(app, "fiche"), true, 3)
	C.plancher = avant
	var cadre := I._panneau("CreationSheetTable", .93, 1.8, 1.4)
	I._poser(scene, cadre, 87.0, 7, 30.5, 45.2)
	var col := _pile(0)
	cadre.add_child(col)
	var surtitre := PanelContainer.new()
	surtitre.name = "CreationSheetRow_titre"
	surtitre.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	surtitre.add_child(I._sur("Ce que tes choix changent aussi"))
	col.add_child(surtitre)
	for l: Array in lignes(app, e):
		I._ressort(col)
		var rangee := PanelContainer.new()
		rangee.name = "CreationSheetRow_" + str(l[5])
		rangee.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		col.add_child(rangee)
		var bloc := _pile(.05)
		rangee.add_child(bloc)
		bloc.add_child(I._t(str(l[0]).to_upper(), 1.25, l[4], Charte.TITRE_EXTRA, .03))
		for k in 2:
			var r := _rangee(.5)
			bloc.add_child(r)
			r.add_child(_signe(k == 0))
			r.add_child(_phrase(l[1 + k], 1.02, Charte.CREME))
	I._poser(scene, I._retour("Surnom et tenue", func(): I.aller(app, I.TENUE), "CreationOutfitOpen"), 2.5, 54.8, 26, 2.8, "gauche")

## Appui (plus vert) ou poids (moins doré), dessinés : aucun mot de plus dans la ligne.
static func _signe(plus: bool) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(I._r(.9), I._r(1.2))
	s.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	s.draw.connect(func() -> void:
		var t: Color = Charte.VERT_CLAIR if plus else Charte.DORE
		var m := Vector2(I._r(.4), I._r(.85))
		var b := I._r(.32)
		var ep := maxf(2.0, I._r(.14))
		s.draw_line(m - Vector2(b, 0), m + Vector2(b, 0), t, ep)
		if plus: s.draw_line(m - Vector2(0, b), m + Vector2(0, b), t, ep))
	return s

static func _portrait(app: Control, scene: Control, e: Dictionary) -> void:
	var cadre := Panel.new()
	cadre.name = "CreationIdentityPortrait"
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.add_theme_stylebox_override("panel", I._boite(Charte.PANNEAU_3, .75))
	I._poser(scene, cadre, 2.5, 7, 26, 31)
	var face := Visage.vue(I.texture(e), "Face")
	cadre.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var noms := _pile(-.5)
	noms.name = "CreationIdentityName"
	I._poser(scene, noms, 2.5, 38.6, 26, 13.6)
	var prenom := I._t(str(e.prenom).strip_edges(), 2.2, Charte.GRIS_VERT, Charte.TITRE_GRAS, .02)
	prenom.name = "CreationIdentityFirst"
	prenom.clip_text = true
	prenom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	noms.add_child(prenom)
	var nom := I._t(str(e.nom).strip_edges().to_upper(), 6.0, Charte.CREME, Charte.TITRE_FICHE, .01)
	nom.name = "CreationIdentityLast"
	nom.set_meta("largeur", 25.5)
	noms.add_child(nom)
	I._ajuster_nom(nom)
	var ligne := _rangee(.8)
	noms.add_child(ligne)
	var nation := I._nation(str(e.nation))
	ligne.add_child(I._drapeau(nation[1], I._r(1.2)))
	ligne.add_child(I._t(("%s  ·  %d ans" % [nation[2], I.age(e)]).to_upper(), 1.25, Charte.GRIS_VERT, Charte.TITRE_GRAS, .04))
