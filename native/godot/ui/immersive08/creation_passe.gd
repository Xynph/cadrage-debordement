extends RefCounted
## Création du manager, écrans 3 « Ton passé » et 4 « Ta fiche » (images validées par Léo le 31/12/2026,
## docs/etude-manager-personnalise-20261231.md) : à gauche les choix, à droite ce qu'ils changent ; puis le portrait et une ligne
## « appui / poids / durée » par choix. Les mots viennent de `passe_manager_mots.gd`, qui ne dit que ce que le moteur fait.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Visage = preload("res://ui/visage_manager.gd")
const I = preload("res://ui/immersive08/creation_identite.gd")
const Mots = preload("res://ui/immersive08/passe_manager_mots.gd")
const Attributs = preload("res://ui/immersive08/attributs_manager.gd")
const PAPIER := Color("efe7d3")
## Largeurs des colonnes de la fiche, en unités (choix, appui, poids, durée).
const COLONNES := [18.5, 25.0, 23.0, 12.2]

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
	var titre := I._t(titre_passe(e).to_upper(), 3.4, Charte.CREME, Charte.TITRE_FICHE, .01)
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
		s.content_margin_top = I._r(.55); s.content_margin_bottom = I._r(.55)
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
	# Profil en direct : ce que l'ensemble des choix donne de plus fort et de plus faible.
	var profil := Attributs.profil(e, I.passe_joueur(str(e.passe)))
	var bandes := _pile(.35)
	bandes.name = "CreationPastProfile"
	col.add_child(bandes)
	for bande: Array in [["Points forts", Attributs.extremes(profil, 4, true)], ["À travailler", Attributs.extremes(profil, 3, false)]]:
		var r := HFlowContainer.new()
		r.add_theme_constant_override("h_separation", I._ri(.9))
		r.add_theme_constant_override("v_separation", 0)
		bandes.add_child(r)
		var t := I._t(str(bande[0]).to_upper(), .95, Charte.IVOIRE_3, Charte.TITRE_GRAS, .07)
		t.custom_minimum_size.x = I._r(9.1)
		r.add_child(t)
		for a: Array in bande[1]:
			var duo_a := HBoxContainer.new()
			duo_a.add_theme_constant_override("separation", I._ri(.35))
			r.add_child(duo_a)
			duo_a.add_child(I._t(Attributs.nom(a[0]), 1.05, Charte.CREME, I._police(Charte.TEXTE, 0, I._fs(1.05), 500)))
			duo_a.add_child(I._t(str(a[1]), 1.2, Attributs.couleur(a[1]), Charte.TITRE_EXTRA))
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

static func fiche(app: Control, scene: Control, e: Dictionary) -> void:
	_portrait(app, scene, e)
	var cadre := I._panneau("CreationSheetTable", .93, 2.0, .9)
	I._poser(scene, cadre, 30.5, 7, 87, 30.4)
	_attributs(scene, e)
	var col := _pile(0)
	cadre.add_child(col)
	var tout: Array = [["Ton choix", "Un appui", "Un poids", "Durée", Charte.IVOIRE_3, "titre"]] + lignes(app, e)
	for k in tout.size():
		var l: Array = tout[k]
		var rangee := PanelContainer.new()
		rangee.name = "CreationSheetRow_" + str(l[5])
		var s := StyleBoxFlat.new()
		s.draw_center = false
		if k < tout.size() - 1:
			s.border_color = Charte.FILET
			s.border_width_bottom = 1
		rangee.add_theme_stylebox_override("panel", s)
		rangee.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rangee.size_flags_stretch_ratio = .4 if k == 0 else 1.0
		col.add_child(rangee)
		var r := _rangee(1.4)
		rangee.add_child(r)
		for c in 4: r.add_child(_cellule(app, e, l, k == 0, c))
	I._poser(scene, I._retour("Surnom et tenue", func(): I.aller(app, I.TENUE), "CreationOutfitOpen"), 2.5, 54.8, 26, 2.8, "gauche")

## Les dix-sept attributs de départ, par famille ; ce que chacun change se lit au survol et dans Carrière.
static func _attributs(scene: Control, e: Dictionary) -> void:
	var profil := Attributs.profil(e, I.passe_joueur(str(e.passe)))
	var cadre := I._panneau("CreationSheetAttributes", .93, 2.0, 1.0)
	I._poser(scene, cadre, 30.5, 38.2, 87, 14.0)
	var r := _rangee(2.0)
	cadre.add_child(r)
	for g: Array in Attributs.reglages().groupes:
		var bloc := _pile(.35)
		bloc.size_flags_stretch_ratio = 3.0 if (g[1] as Array).size() > 5 else 2.4
		r.add_child(bloc)
		bloc.add_child(I._t(str(g[0]).to_upper(), .95, Charte.DORE, Charte.TITRE_EXTRA, .08))
		var grille := GridContainer.new()
		grille.columns = 2
		grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grille.add_theme_constant_override("h_separation", I._ri(1.4))
		grille.add_theme_constant_override("v_separation", I._ri(.2))
		bloc.add_child(grille)
		for k: String in g[1]:
			var case := _rangee(.3)
			case.name = "CreationAttribute_" + k
			case.mouse_filter = Control.MOUSE_FILTER_STOP
			case.tooltip_text = Attributs.effet(k, int(profil[k]))
			grille.add_child(case)
			var n := I._t(Attributs.nom(k), 1.05, Charte.CREME, I._police(Charte.TEXTE, 0, I._fs(1.05), 500))
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			case.add_child(n)
			case.add_child(I._t(str(profil[k]), 1.3, Attributs.couleur(int(profil[k])), Charte.TITRE_EXTRA))

static func _cellule(app: Control, e: Dictionary, l: Array, entete: bool, c: int) -> Control:
	var place: float = I._r(COLONNES[c])
	var cel: Label
	if entete: cel = I._t(str(l[c]).to_upper(), .95, [Charte.IVOIRE_3, Charte.VERT_CLAIR, Charte.DORE, Charte.IVOIRE_3][c], Charte.TITRE_EXTRA, .08)
	elif c == 0:
		cel = I._t(str(l[0]).to_upper(), 1.45, l[4], Charte.TITRE_EXTRA, .03)
		cel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cel.add_theme_constant_override("line_spacing", -I._ri(.2))
	else: cel = _phrase(l[c], 1.15 if c < 3 else 1.05, Charte.CREME if c < 3 else Charte.GRIS_VERT)
	cel.name = ["Choix", "Appui", "Poids", "Duree"][c]
	cel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if c == 0 and str(l[5]) == "coeur":
		var g := _rangee(.6)
		g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		g.custom_minimum_size.x = place
		var ecu := G.crest(I._club_choisi(app, e), I._ri(3.4))
		ecu.custom_minimum_size = Vector2(I._r(3.4), I._r(3.4))
		ecu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(ecu)
		cel.custom_minimum_size.x = place - I._r(4.0)
		g.add_child(cel)
		return g
	cel.custom_minimum_size.x = place
	return cel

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
