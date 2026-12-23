extends "res://ui/contextual/match_equipe_composition.gd"
## Onglet Consignes, cartes : point sur le match, avis du staff, plan de jeu (moteurs sans groupes), arbitre, adversaire.
## Chaîne d'héritage de la fenêtre : socle ← outils ← terrain ← composition ← cartes ← consignes ← roles ← match_equipe.gd.

func _espace(hauteur: float) -> Control:
	var vide := Control.new()
	vide.custom_minimum_size.y = px(hauteur)
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return vide

func _entete_groupe(texte: String, sous: String) -> Control:
	var colonne := _v(4)
	var rangee := _h(10)
	var t := _titre_section(texte, 22)
	rangee.add_child(t)
	var precision := _texte(sous, 12, C.MUTED)
	precision.size_flags_vertical = Control.SIZE_SHRINK_END
	rangee.add_child(precision)
	colonne.add_child(rangee)
	var filet := ColorRect.new()
	filet.color = C.LINE
	filet.custom_minimum_size = Vector2(0, maxf(1.0, k))
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(filet)
	return colonne

## Carte arrondie de la maquette, avec l'ombre de la charte.
func _carte(nom: String, marge: float = 14) -> PanelContainer:
	var cadre := _panneau(_boite(C.PANEL, Color.TRANSPARENT, 15, 0, 0, true))
	cadre.name = nom
	var style := cadre.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_left = px(marge + 3)
	style.content_margin_right = px(marge + 3)
	style.content_margin_top = px(marge - 4)
	style.content_margin_bottom = px(marge - 4)
	return cadre

## « Où en est le match » : score et horloge, condition moyenne du XV, prise de risque des crans choisis, puis
## possession, occupation (chiffres de l'écran du match) et domination des dix dernières minutes.
func _carte_match(parent: Control, compte: Dictionary) -> void:
	var cadre := _carte("TeamMatchSummary")
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(cadre)
	var colonne := _v(6)
	cadre.add_child(colonne)
	colonne.add_child(_titre("OÙ EN EST LE MATCH", 19, C.IVORY, 800))
	var rangee := _h(12)
	colonne.add_child(rangee)
	var score := _titre(_score(), 46, C.IVORY, 800)
	score.name = "TeamMatchScore"
	rangee.add_child(score)
	var horloge := _titre(_horloge(), 22, C.MUTED, 700)
	horloge.name = "TeamMatchClock"
	horloge.size_flags_vertical = Control.SIZE_SHRINK_END
	rangee.add_child(horloge)
	var total := 0.0
	var nombre := 0
	for joueur: Variant in _lineup():
		if joueur is Dictionary and joueur.get("condition") != null:
			total += float(joueur.condition)
			nombre += 1
	if nombre > 0:
		var moyenne := roundi(total / nombre)
		var teinte: Color = Curseurs.VERT if moyenne >= 75 else (Curseurs.JAUNE if moyenne >= 60 else Curseurs.ROUGE)
		var ligne := _h(8)
		var libelle := _coupe(_titre("CONDITION DU XV", 14, C.MUTED, 700))
		libelle.size_flags_vertical = Control.SIZE_SHRINK_END
		ligne.add_child(libelle)
		var valeur := _titre("%d %%" % moyenne, 20, teinte, 800)
		valeur.name = "TeamMatchFatigue"
		ligne.add_child(valeur)
		colonne.add_child(ligne)
		colonne.add_child(Curseurs.barre([["condition", moyenne, teinte], ["reste", 100 - moyenne, Color.TRANSPARENT]], px(11)))
	if int(compte.p) + int(compte.n) + int(compte.r) > 0:
		colonne.add_child(_titre("PRISE DE RISQUE", 14, C.MUTED, 700))
		var risque := Curseurs.dosage(compte, px(11))
		risque.name = "TeamRiskBar"
		colonne.add_child(risque)
	var teintes := _teintes_clubs()
	var direct := _direct()
	for paire: Array in [["possession", "POSSESSION"], ["occupation", "OCCUPATION"]]:
		for rang: Variant in direct.get("tableau", []) if direct.get("tableau") is Array else []:
			if not rang is Dictionary or str(rang.get("cle", "")) != str(paire[0]) or bool(rang.get("vide", false)): continue
			var v: Array = rang.get("valeurs", []) if rang.get("valeurs") is Array else []
			if v.size() == 2: colonne.add_child(_duel(str(paire[0]), str(paire[1]), roundi(float(v[0])), roundi(float(v[1])), teintes))
	var dom: Variant = direct.get("domination")
	var minutes: Array = dom.get("minutes", []) if dom is Dictionary and dom.get("minutes") is Array else []
	if int(_live().get("minute", 0)) > 0 and not minutes.is_empty():
		var recentes := minutes.slice(maxi(0, minutes.size() - 10))
		var somme := 0.0
		for m: Variant in recentes: somme += float(m)
		# Même lecture que la jauge « Momentum » de l'écran du match : -100 (eux) à +100 (le club qui reçoit).
		var recoit := roundi(50.0 + clampf(somme / recentes.size(), -100.0, 100.0) / 2.0)
		colonne.add_child(_duel("domination", "DOMINATION 10 MIN", recoit, 100 - recoit, teintes))

## Couleurs des deux clubs, lisibles sur le panneau ; trop proches, le visiteur passe en clair.
func _teintes_clubs() -> Array[Color]:
	var equipes: Array = _live().get("teams", [])
	var teintes: Array[Color] = [Curseurs.ROUGE, Curseurs.PRUDENT]
	for n in mini(equipes.size(), 2):
		var club: Dictionary = equipes[n] if equipes[n] is Dictionary else {}
		var code := str(S.G.identity(club).get("color", club.get("color", "")))
		if not code.is_empty(): teintes[n] = Charte.club_trait(Color.from_string(code, teintes[n]))
	if Vector3(teintes[0].r - teintes[1].r, teintes[0].g - teintes[1].g, teintes[0].b - teintes[1].b).length() < 0.25: teintes[1] = C.MUTED
	return teintes

## Un chiffre des deux camps : valeurs aux couleurs des clubs, titre au milieu, barre en deux parts.
func _duel(cle: String, titre: String, recoit: int, visite: int, teintes: Array[Color]) -> Control:
	var bloc := _v(2)
	bloc.name = "TeamDuel_" + cle
	var ligne := _h(8)
	ligne.add_child(_titre("%d %%" % recoit, 14, teintes[0].lightened(.15), 800))
	var milieu := _coupe(_titre(titre, 14, C.MUTED, 700))
	milieu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ligne.add_child(milieu)
	ligne.add_child(_titre("%d %%" % visite, 14, teintes[1].lightened(.15), 800))
	bloc.add_child(ligne)
	bloc.add_child(Curseurs.barre([["recoit", recoit, teintes[0]], ["visite", visite, teintes[1]]], px(8)))
	return bloc

## Avis du staff sous la colonne Conquête : ses propositions en attente (avant → après, et pourquoi) et le bouton
## « Appliquer » ; sans avis, sa dernière décision du journal.
func _carte_staff(parent: Control, p: Dictionary) -> void:
	var staff: Dictionary = p.get("staff") if p.get("staff") is Dictionary else {}
	var propositions: Array = (staff.get("propositions") if staff.get("propositions") is Array else []).filter(func(x: Variant) -> bool: return x is Dictionary)
	var journal: Array = p.get("journal") if p.get("journal") is Array else []
	var faits: Array = journal.filter(func(e: Variant) -> bool: return e is Dictionary and str(e.get("auteur", "")) == "staff")
	if propositions.is_empty() and faits.is_empty(): return
	var cadre := _panneau(_boite(C.RAISED, Color.TRANSPARENT, 12, 0, 0, true))
	cadre.name = "TeamStaffNote"
	var style := cadre.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_left = px(10)
	style.content_margin_right = px(10)
	style.content_margin_top = px(6)
	style.content_margin_bottom = px(6)
	parent.add_child(cadre)
	var colonne := _v(3)
	cadre.add_child(colonne)
	var tete := _h(10)
	var carre := _panneau(Curseurs.aplat(Color(1, 1, 1, .06), px(8)))
	carre.custom_minimum_size = Vector2(px(28), px(28))
	carre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	carre.add_child(Curseurs.image("staff", px(18), C.OR))
	tete.add_child(carre)
	var titre := _coupe(_titre("LE STAFF" if propositions.is_empty() else "LE STAFF CONSEILLE · %d′" % int(staff.get("minute", 0)), 19, C.IVORY, 800))
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(titre)
	colonne.add_child(tete)
	if propositions.is_empty():
		var corps := _texte("%d′ · %s" % [int(faits[-1].get("minute", 0)), str(faits[-1].get("texte", ""))], 13, C.IVORY)
		corps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		corps.max_lines_visible = 3
		colonne.add_child(corps)
		return
	var raisons: Array[String] = []
	for x: Dictionary in propositions.slice(0, 3):
		var puce := _panneau(Curseurs.aplat(Color(0, 0, 0, .28), px(8), px(10), px(1)))
		var ligne := _h(8)
		puce.add_child(ligne)
		ligne.add_child(_titre(str(x.get("label", "")), 16, C.IVORY, 700))
		var classe := Curseurs.classe(str(x.get("axe", "")), str(x.get("valeur", "")))
		var change := _coupe(_titre("%s → %s" % [libelle_court(str(x.get("actuelLabel", ""))), libelle_court(str(x.get("valeurLabel", "")))], 16, Curseurs.TEINTES[classe], 700))
		change.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ligne.add_child(change)
		var raison := str(x.get("raison", ""))
		puce.tooltip_text = raison
		colonne.add_child(puce)
		if not raison.is_empty() and not raison in raisons: raisons.append(raison)
	if not raisons.is_empty():
		var pourquoi := _sur_deux_lignes(_texte(" ".join(raisons), 12, C.MUTED), 2)
		pourquoi.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pourquoi.tooltip_text = " ".join(raisons)
		pourquoi.mouse_filter = Control.MOUSE_FILTER_PASS
		colonne.add_child(pourquoi)
	var bouton := _bouton("Appliquer ces consignes →", appliquer_staff, "lien", 15, "TeamStaffApply")
	bouton.disabled = bool(app.waiting) or _attente == "staff"
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(bouton)

func _pied_consignes(infos: HBoxContainer) -> void:
	var file := Pilotage.file_arret(_pilotage())
	if _message in ["", STAFF_TRANSMIS] and file.any(func(e: Variant) -> bool:
		return e is Dictionary and e.get("type") == "consigne" and e.get("auteur") == "adjoint"):
		infos.add_child(_coupe(_texte("⧗ Consignes du staff au prochain arrêt de jeu.", 13, C.MUTED)))
		return
	if not _message.is_empty(): infos.add_child(_coupe(_texte(_message, 13, _message_teinte)))

## Plan de jeu (tiroir Tactique d'avant) : avec le ballon, sans le ballon, sur pénalité, en une rangée.
func _plan_de_jeu(colonne: VBoxContainer) -> void:
	var tactiques: Dictionary = _model.get("tactics", {}) if _model.get("tactics") is Dictionary else {}
	if tactiques.is_empty(): return
	var cadre := _panneau(_plat(C.RAISED, Color.TRANSPARENT, 0, "left", 3, true))
	cadre.name = "TeamGamePlan"
	var style := cadre.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_left = px(14)
	style.content_margin_right = px(14)
	style.content_margin_top = px(10)
	style.content_margin_bottom = px(10)
	colonne.add_child(cadre)
	var rangee := _h(10)
	cadre.add_child(rangee)
	var titre := _titre_section("Plan de jeu", 15)
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(titre)
	var autorise: bool = bool(_live().get("paused", false)) and not bool(_live().get("finished", false))
	for trio: Array in [["attack", "attacks", "Avec le ballon", "TeamPlanAttack"], ["defense", "defenses", "Sans le ballon", "TeamPlanDefense"], ["penalty", "penalties", "Sur pénalité", "TeamPlanPenalty"]]:
		var options: Array = tactiques.get(trio[1], []) if tactiques.get(trio[1]) is Array else []
		if options.is_empty(): continue
		var bloc := _v(2)
		bloc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bloc.add_child(_texte(trio[2], 12, C.MUTED))
		var choix := OptionButton.new()
		choix.name = trio[3]
		choix.fit_to_longest_item = false
		choix.clip_text = true
		choix.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		choix.add_theme_font_override("font", C.font(700))
		choix.add_theme_font_size_override("font_size", fs(16))
		# Un seul filet bas (charte §3) ; survol : filet ivoire ; focus : filet bas épais.
		var normal := _boite(C.PANEL, C.LINE, Charte.RAYON_PETIT, 1, 0, true)
		normal.content_margin_left = px(10)
		normal.content_margin_right = px(10)
		normal.content_margin_top = px(5)
		normal.content_margin_bottom = px(5)
		var survol := normal.duplicate() as StyleBoxFlat
		survol.border_color = C.IVORY
		var focus := _boite(Color.TRANSPARENT, C.IVORY, Charte.RAYON_PETIT, 2, 0, true)
		for paire: Array in [["normal", normal], ["hover", survol], ["pressed", survol], ["disabled", normal], ["focus", focus]]: choix.add_theme_stylebox_override(paire[0], paire[1])
		for cle: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: choix.add_theme_color_override(cle, C.IVORY)
		_habiller_menu(choix.get_popup())
		var ids: Array = []
		for option: Variant in options:
			if not option is Dictionary: continue
			choix.add_item(str(option.get("label", "")))
			choix.set_item_tooltip(choix.item_count - 1, str(option.get("description", "")))
			ids.append(option.get("id"))
		var cle_plan: String = trio[0]
		var courant: Variant = tactiques.get(cle_plan)
		choix.select(maxi(0, ids.find(courant)))
		choix.disabled = not autorise
		choix.tooltip_text = "Mets le match en pause pour changer le plan de jeu." if not autorise else str(trio[2])
		choix.item_selected.connect(_choisir_plan.bind(cle_plan, ids))
		bloc.add_child(choix)
		rangee.add_child(bloc)

## Menu déroulant d'un choix (exception permise) en ardoise claire (teinte D) des fenêtres du direct, sans ombre ;
## ligne survolée en case plus claire marquée d'un filet gauche ivoire ; textes ivoire.
func _habiller_menu(menu: PopupMenu) -> void:
	menu.add_theme_stylebox_override("panel", MenuJoueur.style_ardoise(px(6), false))
	var survol := StyleBoxFlat.new()
	survol.bg_color = MenuJoueur.PAL.case
	survol.set_corner_radius_all(0)
	survol.shadow_size = 0
	survol.border_color = Charte.IVOIRE
	survol.border_width_left = maxi(1, px(3))
	menu.add_theme_stylebox_override("hover", survol)
	for cle: String in ["font_color", "font_hover_color", "font_accelerator_color"]: menu.add_theme_color_override(cle, Charte.IVOIRE)
	menu.add_theme_color_override("font_disabled_color", MenuJoueur.PAL.encre3)
	menu.add_theme_color_override("font_separator_color", MenuJoueur.PAL.encre2)
	menu.add_theme_font_override("font", C.font(700))
	menu.add_theme_font_size_override("font_size", fs(16))
	menu.set_meta("habille", true)

func _choisir_plan(index: int, cle_plan: String, ids: Array) -> void:
	if index < 0 or index >= ids.size(): return
	if cle_plan == "penalty": app._command("set_penalty_policy", {"policy": ids[index]})
	else: _plan(cle_plan, ids[index])

## Carte de l'arbitre : photo à gauche, nom, quatre jauges de sévérité (1 à 5) ; son profil au survol du nom.
func _carte_arbitre(parent: Control, p: Dictionary) -> void:
	var arbitre: Dictionary = p.get("arbitre") if p.get("arbitre") is Dictionary else {}
	var cadre := _carte("TeamReferee")
	var style := cadre.get_theme_stylebox("panel") as StyleBoxFlat
	style.set_content_margin_all(0)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(cadre)
	var rangee := _h(0)
	cadre.add_child(rangee)
	var nom := str(arbitre.get("nom", ""))
	var cadre_photo := Control.new()
	cadre_photo.custom_minimum_size = Vector2(px(125 if k >= 1.0 else 100), px(188))
	cadre_photo.clip_contents = true
	cadre_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(cadre_photo)
	if BanqueImages.texture("arbitre") != null:
		var photo := C.photo("arbitre", Vector2.ZERO, true, 0.2)
		photo.name = "TeamRefereePhoto"
		photo.tooltip_text = ""
		S.full(photo)
		cadre_photo.add_child(photo)
	else:
		var lettres := PackedStringArray()
		for mot in nom.split(" ", false): lettres.append(mot.substr(0, 1))
		var initiales := _titre("".join(lettres), 48, C.IVORY)
		initiales.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		cadre_photo.add_child(initiales)
	var marge := MarginContainer.new()
	for cote: String in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, px(14))
	for cote: String in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, px(10))
	marge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(marge)
	var corps := _v(5)
	corps.alignment = BoxContainer.ALIGNMENT_CENTER
	marge.add_child(corps)
	corps.add_child(_titre("L'ARBITRE", 13, C.OR, 700))
	var ligne_nom := _coupe(_titre(nom if not nom.is_empty() else "Non désigné", 25, C.IVORY))
	ligne_nom.name = "TeamRefereeName"
	ligne_nom.tooltip_text = (str(arbitre.get("civilite", "")) + " " + nom).strip_edges() + ("\n" + str(arbitre.get("resume", "")) if arbitre.has("resume") else "")
	ligne_nom.mouse_filter = Control.MOUSE_FILTER_PASS
	corps.add_child(ligne_nom)
	var icones := {"rucks": "melee", "melee": "melee", "horsJeu": "drapeau", "cartons": "carton"}
	for paire: Array in ARBITRE_AXES:
		var niveau := clampi(int(arbitre.get(paire[0], 3)), 1, 5)
		var teinte: Color = Curseurs.ROUGE if niveau >= 4 else (Curseurs.PRUDENT if niveau <= 2 else Curseurs.EQUILIBRE)
		var jauge := _h(7)
		jauge.name = "TeamRefereeGauge_" + str(paire[0])
		jauge.set_meta("niveau", niveau)
		jauge.add_child(Curseurs.image(icones[paire[0]], px(16), C.MUTED))
		var axe := _texte(paire[1], 12.5, C.MUTED)
		axe.custom_minimum_size.x = px(60)
		jauge.add_child(axe)
		var crans := _h(3)
		crans.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for n in 5:
			var cran := Panel.new()
			cran.custom_minimum_size = Vector2(px(11), px(8))
			cran.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cran.add_theme_stylebox_override("panel", Curseurs.aplat(teinte if n < niveau else Color(1, 1, 1, .1), px(2)))
			crans.add_child(cran)
		jauge.add_child(crans)
		jauge.add_child(_coupe(_titre(ARBITRE_MOTS[niveau], 14, teinte, 700)))
		corps.add_child(jauge)

## Puce arrondie de l'adversaire.
func _puce_ronde(texte: String, couleur: Color) -> PanelContainer:
	var puce := _panneau(Curseurs.aplat(Color(couleur, .12), Charte.RAYON_PILULE, px(10), px(2)))
	puce.add_child(_titre(texte, 14.5, couleur, 700))
	return puce

func _carte_adversaire(parent: Control, p: Dictionary, vue: Dictionary) -> void:
	var equipes: Array = _live().get("teams", [])
	# L'équipe d'en face d'après notre côté dans le match : en sélection, l'id du club n'est celui d'aucune des deux.
	var camp := int(_direct().get("camp", -1))
	var club_id := str(_model.get("club", {}).get("id", "")) if _model.get("club") is Dictionary else ""
	var adverse := {}
	for n in equipes.size():
		var equipe: Variant = equipes[n]
		if equipe is Dictionary and (n != camp if camp in [0, 1] else str(equipe.get("id", "")) != club_id): adverse = equipe
	var nom := S.G.club_name(adverse).to_upper() if not adverse.is_empty() else "L'ADVERSAIRE"
	var cadre := _carte("TeamOpponent")
	parent.add_child(cadre)
	var colonne := _v(6)
	cadre.add_child(colonne)
	var tete := _h(8)
	if not adverse.is_empty():
		var blason: Control = S.G.crest(adverse, px(26))
		blason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tete.add_child(blason)
	var titre := _coupe(_titre("CE QUE FAIT " + nom, 19, C.IVORY, 800))
	titre.tooltip_text = titre.text
	titre.mouse_filter = Control.MOUSE_FILTER_PASS
	tete.add_child(titre)
	colonne.add_child(tete)
	var source: Dictionary = p.get("adversaire") if p.get("adversaire") is Dictionary else {}
	var textes: Array = []
	var consignes: Variant = source.get("consignes")
	if consignes is Dictionary:
		for axe_v: Variant in Pilotage.axes(vue):
			if not axe_v is Dictionary or not (consignes as Dictionary).has(str(axe_v.get("id", ""))): continue
			var valeur := str(consignes[str(axe_v.id)])
			if valeur == cran_neutre(axe_v): continue
			for option: Variant in axe_v.get("options", []):
				if option is Dictionary and str(option.get("id", "")) == valeur:
					var dur := str(axe_v.id) in ["rucks", "discipline", "melee"]
					textes.append(["%s · %s" % [str(axe_v.label), str(option.label)], Curseurs.ROUGE if dur else C.IVORY])
	elif consignes is Array:
		for c: Variant in consignes:
			var texte := str(c.get("label", c.get("texte", ""))) if c is Dictionary else str(c)
			if not texte.is_empty(): textes.append([texte, C.IVORY])
	var causeries: Variant = source.get("causeries")
	if causeries is Dictionary:
		for paire: Array in [["pre", "Avant-match"], ["half", "Pause"]]:
			var c: Variant = (causeries as Dictionary).get(paire[0])
			if c is Dictionary and not str(c.get("label", "")).is_empty(): textes.append(["%s : discours %s" % [paire[1], str(c.label).to_lower()], Curseurs.VERT])
	var puces := HFlowContainer.new()
	puces.name = "TeamOpponentChips"
	puces.add_theme_constant_override("h_separation", px(6))
	puces.add_theme_constant_override("v_separation", px(4))
	puces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Au-delà de ce que la carte contient, les autres au survol de « + n ».
	var place := 4 if k < 1.0 else 6
	if textes.size() > place:
		place -= 1
		var reste := PackedStringArray()
		for t: Array in textes.slice(place): reste.append(str(t[0]))
		textes = textes.slice(0, place) + [["+ %d" % reste.size(), C.MUTED, "\n".join(reste)]]
	for t: Array in textes:
		var puce := _puce_ronde(str(t[0]), t[1])
		if t.size() > 2: puce.tooltip_text = str(t[2])
		puces.add_child(puce)
	if puces.get_child_count() > 0: colonne.add_child(puces)
	var lignes: Array = []
	for cle: String in ["derniers", "journal", "lignes"]:
		if source.get(cle) is Array:
			var liste: Array = source[cle]
			for k_ in range(liste.size() - 1, -1, -1):
				var ligne: Variant = liste[k_]
				if ligne is Dictionary and not str(ligne.get("texte", "")).is_empty(): lignes.append(("%d′ " % int(ligne.minute) if ligne.get("minute") != null else "") + str(ligne.texte).trim_suffix("."))
				elif ligne is String and not ligne.is_empty(): lignes.append(ligne)
			break
	var suite: Array = []
	if not lignes.is_empty(): suite.append([" · ".join(PackedStringArray(lignes.slice(0, 3))), C.MUTED])
	if puces.get_child_count() == 0 and lignes.is_empty(): suite.append(["Rien de marquant pour l'instant.", C.MUTED])
	var lecture := str(source.get("lecture", ""))
	if not lecture.is_empty(): suite.append([lecture, Curseurs.VERT])
	for t: Array in suite:
		var l := _sur_deux_lignes(_texte(str(t[0]), 12, t[1]), 1 if k < 1.0 else 2)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = str(t[0])
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		colonne.add_child(l)
