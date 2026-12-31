extends RefCounted
## PROTOTYPE JETABLE (étude du manager, 31/12/2026) : jamais en PR. Composants de creation_identite.gd et de charte.gd.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Visage = preload("res://ui/visage_manager.gd")
const I = preload("res://ui/immersive08/creation_identite.gd")
const JOURNAL := Color("efe7d3")

const ACCROCHES := {"international": "Attendu partout", "pro": "Un ami sur un autre banc", "amateur": "Tout à prouver",
	"formateur": "Tes jeunes ont grandi", "preparateur": "L’œil sur les corps", "analyste": "L’adversaire à la loupe"}

static func _p(texte: String, unites: float, couleur: Color, graisse := 500) -> Label:
	var l := I._t(texte, unites, couleur, I._police(Charte.TEXTE, 0, I._fs(unites), graisse))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func _pile(sep: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", I._ri(sep))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v

static func _rang(sep: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", I._ri(sep))
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h

static func _tuile(app: Control, e: Dictionary, p: Array) -> Button:
	var valeur: String = p[0]
	var actif := str(e.passe) == valeur
	var b := Button.new()
	b.name = "ProtoPasse_" + valeur
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = I._r(6.6)
	for look in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(look, I._boite(Charte.CREME if actif else (Charte.PANNEAU_3 if look == "hover" else Charte.PANNEAU_2), .75, Charte.CREME if actif else Charte.FILET, 1))
	b.pressed.connect(func(): I._changer(app, "passe", valeur))
	var col := _pile(.1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = I._r(1.1); col.offset_right = -I._r(.6)
	col.add_child(I._t(I._accord(e, p[1], p[2]).to_upper(), 1.6, Charte.ENCRE if actif else Charte.CREME, Charte.TITRE_EXTRA, .03))
	var a := I._t(ACCROCHES[valeur], 1.05, Charte.ENCRE_2 if actif else Charte.GRIS_VERT, I._police(Charte.TEXTE, 0, I._fs(1.05), 500))
	col.add_child(a)
	return b

static func _pilules(app: Control, e: Dictionary, titre: String, cle: String, table: Array) -> VBoxContainer:
	var v := _pile(.7)
	v.add_child(I._sur(titre))
	var flux := GridContainer.new()
	flux.columns = 2
	flux.add_theme_constant_override("h_separation", I._ri(.5))
	flux.add_theme_constant_override("v_separation", I._ri(.55))
	v.add_child(flux)
	for d: Array in table:
		var valeur: String = d[0]
		flux.add_child(I._pil(I._accord(e, d[1], d[2]) if d.size() > 3 else d[1], str(e[cle]) == valeur, d[d.size() - 1], func(): I._changer(app, cle, valeur), "Proto_" + cle + "_" + valeur))
	return v

static func passe(app: Control, scene: Control, e: Dictionary) -> void:
	for cle in ["passe", "poste", "rugby", "caractere"]: I._marquer(e, cle)
	var cadre := I._panneau("CreationSheetFields", .93, 2.2, 1.8)
	I._poser(scene, cadre, 2.5, 7, 62, 45.2)
	var col := _pile(0)
	cadre.add_child(col)
	var haut := _pile(.7)
	col.add_child(haut)
	haut.add_child(I._sur("Ton passé"))
	for rang in 2:
		var r := _rang(.7)
		haut.add_child(r)
		for k in 3: r.add_child(_tuile(app, e, I.PASSES[rang * 3 + k]))
	I._ressort(col)
	var bas := _rang(2.4)
	col.add_child(bas)
	var gauche := _pile(.7)
	gauche.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bas.add_child(gauche)
	var tete := _rang(.5)
	gauche.add_child(tete)
	tete.add_child(I._sur("Ton poste"))
	tete.add_child(C.fill(Control.new()))
	tete.add_child(I._t(I.nom_poste(e, int(e.poste)).to_upper(), .95, Charte.CREME, Charte.TITRE_EXTRA, .06))
	var terrain := I._terrain(app, e)
	terrain.custom_minimum_size = Vector2(I._r(28), I._r(20))
	gauche.add_child(terrain)
	var droite := _pile(1.6)
	droite.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_child(droite)
	droite.add_child(_pilules(app, e, "Le rugby que tu défends", "rugby", I.RUGBY))
	droite.add_child(_pilules(app, e, "Ton caractère", "caractere", I.CARACTERES))
	_effets(scene)

static func _marque(texte: String, teinte: Color) -> PanelContainer:
	var t := PanelContainer.new()
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.add_theme_stylebox_override("panel", I._boite(Charte.PANNEAU.lerp(teinte, .18), .375, Color.TRANSPARENT, 1, .7, .12))
	t.add_child(I._t(texte.to_upper(), .98, teinte, Charte.TITRE_EXTRA, .05))
	return t

static func _carte(titre: String, teinte: Color, texte: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", I._boite(Charte.PANNEAU_2, .75, Color.TRANSPARENT, 1, 1.2, 1.0))
	var v := _pile(.6)
	p.add_child(v)
	v.add_child(_marque(titre, teinte))
	v.add_child(_p(texte, 1.15, Charte.CREME))
	return p

static func _effets(scene: Control) -> void:
	var cadre := I._panneau("CreationProtoEffets", .93, 2.0, 1.8)
	I._poser(scene, cadre, 66.5, 7, 51, 45.2)
	var col := _pile(0)
	cadre.add_child(col)
	var tete := _pile(-.2)
	col.add_child(tete)
	tete.add_child(I._sur("Ce que ça change"))
	tete.add_child(I._t("ANCIEN PRO", 3.4, Charte.CREME, Charte.TITRE_FICHE, .01))
	I._ressort(col)
	var duo := _rang(.8)
	col.add_child(duo)
	duo.add_child(_carte("Un appui", Charte.VERT_CLAIR, "Un ancien coéquipier entraîne un club de ton championnat. Tu connais ses habitudes."))
	duo.add_child(_carte("Un poids", Charte.DORE, "Il connaît les tiennes : son équipe se prépare à ton rugby."))
	I._ressort(col)
	var temps := _pile(0)
	col.add_child(temps)
	var lignes := [["À l’arrivée", "Il t’écrit le premier jour."], ["En saison", "Deux retrouvailles, et le vestiaire le sait."], ["Plus tard", "Remercié par son club, il te demande une place."]]
	for k in lignes.size():
		var ligne := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.content_margin_top = I._r(.55); s.content_margin_bottom = I._r(.55)
		if k < 2:
			s.border_color = Charte.FILET
			s.border_width_bottom = 1
		ligne.add_theme_stylebox_override("panel", s)
		temps.add_child(ligne)
		var r := _rang(.6)
		ligne.add_child(r)
		var t := I._t(str(lignes[k][0]).to_upper(), .95, Charte.IVOIRE_3, Charte.TITRE_GRAS, .07)
		t.custom_minimum_size.x = I._r(9.5)
		r.add_child(t)
		r.add_child(_p(lignes[k][1], 1.15, Charte.CREME))
	I._ressort(col)
	var papier := PanelContainer.new()
	papier.add_theme_stylebox_override("panel", I._boite(JOURNAL, .75, Color.TRANSPARENT, 1, 1.4, .9))
	col.add_child(papier)
	var v := _pile(.35)
	papier.add_child(v)
	v.add_child(I._t("TA PREMIÈRE LETTRE", .95, Charte.CLUB, Charte.TITRE_EXTRA, .1))
	v.add_child(_p("« Alors ça y est, tu prends un banc ? Huit ans dans le même vestiaire, je sais déjà ce que tu diras à la pause. On se voit en championnat. »", 1.15, Charte.ENCRE))
	v.add_child(I._t("Ton ancien coéquipier", 1.05, Charte.ENCRE_2, I._police(Charte.TEXTE, 0, I._fs(1.05), 700)))

static func fiche(app: Control, scene: Control, e: Dictionary) -> void:
	# Portrait et nom.
	var portrait := Panel.new()
	portrait.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	portrait.add_theme_stylebox_override("panel", I._boite(Charte.PANNEAU_3, .75))
	I._poser(scene, portrait, 2.5, 7, 26, 31)
	var face := Visage.vue(I.texture(e), "Face")
	portrait.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var noms := _pile(-.5)
	I._poser(scene, noms, 2.5, 38.8, 26, 13.4)
	noms.add_child(I._t(str(e.prenom), 2.2, Charte.GRIS_VERT, Charte.TITRE_GRAS, .02))
	var nom := I._t(str(e.nom).to_upper(), 6.0, Charte.CREME, Charte.TITRE_FICHE, .01)
	nom.set_meta("largeur", 25.5)
	noms.add_child(nom)
	I._ajuster_nom(nom)
	var ligne := _rang(.8)
	noms.add_child(ligne)
	var nation := I._nation(str(e.nation))
	ligne.add_child(I._drapeau(nation[1], I._r(1.2)))
	ligne.add_child(I._t(("%s  ·  %d ans" % [nation[2], I.age(e)]).to_upper(), 1.25, Charte.GRIS_VERT, Charte.TITRE_GRAS, .04))
	# Ce que ton passé change.
	var cadre := I._panneau("CreationProtoFiche", .93, 2.0, 1.5)
	I._poser(scene, cadre, 30.5, 7, 87, 36.2)
	var col := _pile(0)
	cadre.add_child(col)
	var club := I._club_choisi(app, e)
	var lignes := [["TON CHOIX", "UN APPUI", "UN POIDS", "DURÉE"],
		["Ancien pro", "Tu connais les habitudes d’un entraîneur adverse", "Son équipe se prépare à ton rugby", "Tant qu’il entraîne"],
		["Demi de mêlée", "Tu juges un demi de mêlée adverse dès le premier rapport", "Tes remplaçants au poste réclament plus vite", "Toute la carrière"],
		["Jeu large", "Les trois-quarts et les tribunes te suivent d’emblée", "Trop de jeu au pied, et la presse te le rappelle", "Jusqu’à la trêve"],
		["Franc", "Un refus dit en face blesse moins", "Une parole non tenue coûte plus cher", "Selon tes actes"],
		[G.club_name(club) if not club.is_empty() else "Club de cœur", "Il pense à toi quand son banc se libère", "Perdre contre lui fait parler tes supporters", "Toute la carrière"]]
	var teintes := [Charte.CREME, Charte.MORAL, Charte.CREME, Charte.MORAL, Charte.INTENSIF, Charte.CREME]
	for k in lignes.size():
		var rangee := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.draw_center = false
		if k < lignes.size() - 1:
			s.border_color = Charte.FILET
			s.border_width_bottom = 1
		rangee.add_theme_stylebox_override("panel", s)
		rangee.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rangee.size_flags_stretch_ratio = .45 if k == 0 else 1.0
		col.add_child(rangee)
		var r := _rang(1.4)
		rangee.add_child(r)
		var tailles := [17.5, 25.5, 24.0, 11.6]
		for c in 4:
			var cel: Label
			if k == 0: cel = I._t(lignes[0][c], .95, [Charte.IVOIRE_3, Charte.VERT_CLAIR, Charte.DORE, Charte.IVOIRE_3][c], Charte.TITRE_EXTRA, .08)
			elif c == 0:
				cel = I._t(str(lignes[k][0]).to_upper(), 1.45, teintes[k], Charte.TITRE_EXTRA, .03)
				cel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cel.add_theme_constant_override("line_spacing", -I._ri(.2))
			else: cel = _p(lignes[k][c], 1.15 if c < 3 else 1.05, Charte.CREME if c < 3 else Charte.GRIS_VERT)
			cel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			if c == 0 and k == 5 and not club.is_empty():
				var g := _rang(.6)
				g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				g.custom_minimum_size.x = I._r(tailles[0])
				var ecu := G.crest(club, I._ri(3.4))
				ecu.custom_minimum_size = Vector2(I._r(3.4), I._r(3.4))
				ecu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				g.add_child(ecu)
				cel.custom_minimum_size.x = I._r(tailles[0] - 4.0)
				g.add_child(cel)
				r.add_child(g)
				continue
			cel.custom_minimum_size.x = I._r(tailles[c])
			r.add_child(cel)
	# Ensuite.
	var suite := I._panneau("CreationProtoSuite", .93, 2.0, .9)
	I._poser(scene, suite, 30.5, 44.6, 87, 7.6)
	var rs := _rang(2)
	suite.add_child(rs)
	var texte := _pile(.2)
	texte.alignment = BoxContainer.ALIGNMENT_CENTER
	rs.add_child(texte)
	texte.add_child(I._t("ET ENSUITE ?", .95, Charte.DORE, Charte.TITRE_EXTRA, .08))
	texte.add_child(_p("Chaque été, cette fiche se réécrit d’après ce que tu fais.", 1.15, Charte.CREME))
	for mot in ["Lance les jeunes", "Tient parole", "Homme des derbys"]:
		var tag := PanelContainer.new()
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.add_theme_stylebox_override("panel", I._boite(Color.TRANSPARENT, .375, I.POINTILLE, 1, .9, .3))
		tag.add_child(I._t(mot.to_upper(), 1.0, Charte.IVOIRE_3, Charte.TITRE_EXTRA, .04))
		rs.add_child(tag)
	I._poser(scene, I._retour("Surnom et tenue", func(): pass, "ProtoTenue"), 2.5, 54.8, 26, 2.8, "gauche")
