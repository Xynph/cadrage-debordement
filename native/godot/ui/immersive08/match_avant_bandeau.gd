extends "res://ui/immersive08/match_avant_outils.gd"
## Écran « Avant-match » (voir match_avant.gd) — Bandeau haut : Menu, statut de la feuille, date et bouton « COUP D'ENVOI »
## (« SIMULER » quand le match est confié au staff ; verrou d'ouverture).

## PROPOSITIONS VISUELLES (À RETIRER APRÈS LE CHOIX DE LÉO) : « Enjeu du match » ; variante A, B ou C (CD_ENJEU_VARIANTE).
static func _enjeu_variante() -> String:
	return OS.get_environment("CD_ENJEU_VARIANTE")

## `model.enjeu` (moteur, lecture seule) ; vide = aucun bloc, jamais un bloc vide.
func _enjeu() -> Dictionary:
	var enjeu = _model.get("enjeu")
	if enjeu is Dictionary and enjeu.get("etiquettes") is Array and not enjeu.etiquettes.is_empty(): return enjeu
	return {}

## Symbole, texte et couleurs d'une étiquette : l'état se lit par le mot ET la forme, jamais la couleur seule.
func _enjeu_style(e: Dictionary) -> Dictionary:
	var texte_e := str(e.get("texte", ""))
	var cle := str(e.get("cle", ""))
	match cle:
		"derby": return {"sym": "◆", "fond": Charte.VOILE_DORE, "encre": Charte.DORE, "texte": texte_e}
		"revanche": return {"sym": "◇", "fond": Charte.VOILE_DORE, "encre": Charte.DORE, "texte": texte_e}
		"phase": return {"sym": "★", "fond": Charte.VOILE_DORE, "encre": Charte.DORE, "texte": texte_e}
		"qualification": return {"sym": "●", "fond": Charte.VOILE_DORE, "encre": Charte.DORE, "texte": texte_e}
		"maintien": return {"sym": "▼", "fond": Color("2f2523"), "encre": Charte.PERTE, "texte": texte_e}
		"tete": return {"sym": "▲", "fond": Charte.VOILE_VERT, "encre": Charte.VERT_CLAIR, "texte": texte_e}
		"serie":
			var bonne := texte_e.contains("victoire")
			return {"sym": "▲" if bonne else "▼", "fond": Charte.VOILE_VERT if bonne else Color("2f2523"), "encre": Charte.VERT_CLAIR if bonne else Charte.PERTE, "texte": texte_e}
		_: return {"sym": "✦", "fond": Charte.VOILE_VERT, "encre": Charte.REPOS, "texte": texte_e}

## Pastille d'enjeu (style pastille de la charte, jamais un aplat doré plein).
func _enjeu_pastille(e: Dictionary, taille: float) -> Control:
	var st := _enjeu_style(e)
	var p := PanelContainer.new()
	p.name = "MatchEnjeuPastille"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Charte.style_pilule(st.fond, Color.TRANSPARENT, M(14), M(5)))
	var t := texte("%s  %s" % [st.sym, str(st.texte).to_upper()], taille, st.encre, false, 700)
	t.add_theme_font_override("font", C.BODY)
	p.add_child(t)
	return p

func _enjeu_pastilles(nom: String, taille: float) -> Control:
	var enjeu := _enjeu()
	if enjeu.is_empty(): return null
	var rangee := HBoxContainer.new()
	rangee.name = nom
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", M(8))
	for e in enjeu.etiquettes: rangee.add_child(_enjeu_pastille(e, taille))
	return rangee

## Variante B : duel de chiffres, deux clubs face à face (écusson, rang, points), écart au milieu avec les pastilles.
func _enjeu_duel(next: Dictionary, nous: int) -> Control:
	var enjeu := _enjeu()
	if enjeu.is_empty(): return null
	var duel = enjeu.get("duel")
	var bloc := PanelContainer.new()
	bloc.name = "MatchEnjeuDuel"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	bloc.add_theme_stylebox_override("panel", Charte.ombrer(Charte.style_panneau(Charte.NOIR_PANNEAU, Charte.RAYON_PANNEAU, M(12))))
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", M(20))
	bloc.add_child(ligne)
	var clubs := [next.get("home", {}), next.get("away", {})]
	var cotes := [duel.moi if nous == 0 else duel.lui, duel.lui if nous == 0 else duel.moi] if duel is Dictionary else [{}, {}]
	for side in 2:
		var cote_club := HBoxContainer.new()
		cote_club.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cote_club.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cote_club.add_theme_constant_override("separation", M(12))
		cote_club.alignment = BoxContainer.ALIGNMENT_BEGIN if side == 0 else BoxContainer.ALIGNMENT_END
		var crest := G.crest(clubs[side], M(40))
		crest.custom_minimum_size = Vector2(M(40), M(44))
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c: Dictionary = cotes[side] if cotes[side] is Dictionary else {}
		var chiffres: Array[Control] = []
		if not c.is_empty():
			var rang := texte(Present.rank_ordinal({"rank": c.rang}), 30, Charte.IVOIRE, true, 800)
			var pts := texte("%d pts" % int(c.points), 15, Charte.IVOIRE_2, false, 600)
			pts.add_theme_font_override("font", C.BODY)
			chiffres = [rang, pts]
			if side == nous and duel is Dictionary:
				var ecart := int(duel.ecart)
				var mot_e := "= 0" if ecart == 0 else ("▲ +%d" % ecart if ecart > 0 else "▼ −%d" % -ecart)
				var e_l := texte(mot_e, 17, Charte.GAIN if ecart > 0 else Charte.PERTE if ecart < 0 else Charte.IVOIRE, false, 700)
				e_l.name = "MatchEnjeuEcart"
				e_l.add_theme_font_override("font", C.BODY)
				chiffres.append(e_l)
		var nom := texte(G.club_name(clubs[side]), 16, Charte.IVOIRE, false, 700)
		nom.add_theme_font_override("font", C.BODY)
		var elements: Array[Control] = [crest, nom]
		elements.append_array(chiffres)
		if side == 1: elements.reverse()
		for el in elements:
			el.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cote_club.add_child(el)
		ligne.add_child(cote_club)
		if side == 0:
			var milieu := VBoxContainer.new()
			milieu.mouse_filter = Control.MOUSE_FILTER_IGNORE
			milieu.alignment = BoxContainer.ALIGNMENT_CENTER
			milieu.add_theme_constant_override("separation", M(4))
			milieu.add_child(_enjeu_pastilles("MatchEnjeu", 14))
			ligne.add_child(milieu)
	var lien := Button.new()
	lien.flat = true
	lien.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lien.focus_mode = Control.FOCUS_NONE
	for look in ["normal", "hover", "pressed", "disabled", "focus"]: lien.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	lien.tooltip_text = ""
	lien.pressed.connect(func(): _aller("Classements"))
	lien.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bloc.add_child(lien)
	var zone := MarginContainer.new()
	zone.name = "MatchEnjeuZone"
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_theme_constant_override("margin_left", M(32)); zone.add_theme_constant_override("margin_right", M(32))
	zone.add_theme_constant_override("margin_top", M(8))
	zone.add_child(bloc)
	return zone

## Variante C : jauge de tension en trois crans (mots : Enjeu, Important, Décisif), repère sur le cran du match.
func _enjeu_jauge() -> Control:
	var enjeu := _enjeu()
	if enjeu.is_empty(): return null
	var niveau := clampi(int(enjeu.get("niveau", 1)), 1, 3)
	var colonne := VBoxContainer.new()
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_theme_constant_override("separation", M(4))
	var barre := HBoxContainer.new()
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barre.add_theme_constant_override("separation", M(4))
	barre.alignment = BoxContainer.ALIGNMENT_CENTER
	var mots := ["ENJEU", "IMPORTANT", "DÉCISIF"]
	for i in 3:
		var cran := VBoxContainer.new()
		cran.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cran.add_theme_constant_override("separation", M(2))
		var seg := Panel.new()
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg.custom_minimum_size = Vector2(M(96), M(10))
		var sb := StyleBoxFlat.new()
		sb.bg_color = [Charte.REPOS, Charte.INTENSIF, Charte.PERTE][niveau - 1] if i < niveau else Charte.PANNEAU_3
		sb.set_corner_radius_all(M(4))
		seg.add_theme_stylebox_override("panel", sb)
		cran.add_child(seg)
		var m := texte(mots[i], 17, Charte.IVOIRE if i == niveau - 1 else Charte.IVOIRE_2, false, 700 if i == niveau - 1 else 500)
		m.add_theme_font_override("font", C.BODY)
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cran.add_child(m)
		barre.add_child(cran)
	colonne.add_child(barre)
	colonne.add_child(_enjeu_pastilles("MatchEnjeuPastilles", 16))
	var fond := PanelContainer.new()
	fond.name = "MatchEnjeu"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_theme_stylebox_override("panel", Charte.ombrer(Charte.style_panneau(Charte.NOIR_PANNEAU, 12, M(10))))
	fond.add_child(colonne)
	return fond

func _bandeau(next: Dictionary, play: Button, etat: Dictionary, en_page: bool) -> Control:
	var barre := MarginContainer.new()
	barre.name = "MatchPrematchHeader"
	barre.mouse_filter = Control.MOUSE_FILTER_PASS
	for edge in ["left", "right"]: barre.add_theme_constant_override("margin_" + edge, M(32))
	barre.add_theme_constant_override("margin_top", M(14))
	barre.add_theme_constant_override("margin_bottom", M(8))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", M(18))
	barre.add_child(ligne)
	# Menu : menu de la carrière (Échap), seule fenêtre de l'écran avec la mini-fiche.
	# Lien texte ivoire (style commun, sans cadre) avec le pictogramme ☰ dessiné à gauche.
	var menu := Button.new()
	menu.name = "MatchMenu"
	menu.text = "Menu"
	menu.set_meta("immersive_style_applied", true)
	C.style_bouton_lien(menu, roundi(15 / .75))
	menu.add_theme_font_override("font", C.BODY)
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		(menu.get_theme_stylebox(look) as StyleBoxFlat).content_margin_left = M(28)
	var burger := Burger.new()
	burger.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	burger.offset_left = M(6)
	burger.offset_right = M(22)
	burger.offset_top = -M(7)
	burger.offset_bottom = M(7)
	menu.add_child(burger)
	menu.tooltip_text = "Menu : sauvegardes, réglages, quitter · Échap"
	menu.accessibility_name = "Menu · Échap"
	menu.pressed.connect(app.pause_menu)
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(menu)
	var jour := italique(texte("JOUR DE MATCH", 14, Charte.IVOIRE, true, 700), false, true)
	jour.name = "MatchDayTitle"
	jour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(jour)
	status = texte("", 15, Charte.IVOIRE, false, 700)
	status.name = "MatchPrematchStatus"
	status.visible = false
	ligne.add_child(status)
	var nav: Node = app.get("navigation_controller")
	if en_page:
		var retour := _bouton_lien("← Retour à l'avant-match", fermer_page, "MatchPageBack", 15)
		retour.tooltip_text = "Retour à l'avant-match · Alt+←"
		retour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(retour)
	else:
		# Sans barre haute, un lien visible vers l'écran d'où l'on vient (Précédent de l'historique, Alt+←).
		var precedent := _bouton_lien("← Retour", _retour_precedent, "MatchBack", 15)
		precedent.tooltip_text = "Écran précédent · Alt+←"
		precedent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(precedent)
		if not next.is_empty():
			var statut := _statut_feuille(etat)
			ligne.add_child(statut)
			# 1280 × 720 avec une feuille incomplète (erreur et raison du verrou) : le statut cède sa place, coupé « … »,
			# pour que le coup d'envoi reste à l'écran.
			ligne.pre_sort_children.connect(_statut_souple.bind(barre, ligne, statut.get_child(0)))
		# Pastille du dernier match (choix de Léo du 21/11) : ouvre la petite fenêtre du bilan ; absente sans match joué.
		# Jamais pour la sélection : le dernier match du moteur est celui du club (même jour officiel), pas celui de la nation.
		var dernier: Control = Bilan.pastille_bandeau(self, _model) if not next.is_empty() and not Amicaux.selection(next) else null
		if dernier != null: ligne.add_child(dernier)
	var espace := Control.new()
	espace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(espace)
	ligne.add_child(espace)
	# Icône du ciel, date et heure du coup d'envoi (données du prochain match).
	if next.get("meteo") is Dictionary:
		var ciel := TextureRect.new()
		ciel.name = "MatchPrematchSky"
		ciel.texture = icone_meteo(next.meteo, Charte.IVOIRE)
		ciel.custom_minimum_size = Vector2(M(20), M(20))
		ciel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ciel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ciel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ciel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(ciel)
		ligne.move_child(ciel, ligne.get_child_count() - 1)
	var heure_match := " · " + str(next.get("kickoffLocal")) if next.get("kickoffLocal") is String and not str(next.get("kickoffLocal")).is_empty() else ""
	match_date = texte((date_courte(str(next.get("date", ""))) + heure_match) if not next.is_empty() else "", 15, Charte.IVOIRE, false, 500)
	match_date.name = "MatchPrematchDate"
	match_date.add_theme_font_override("font", C.BODY)
	match_date.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(match_date)
	# La délégation se choisit sur la barre du bas (_qui_mene), qui garde le lien vers sa page détaillée.
	delegate = null
	_raison = null
	if not next.is_empty() and not en_page:
		var manque := FeuilleMatch.incomplete(_model.get("meta", {}))
		if play.disabled and not play.tooltip_text.is_empty() and (not manque or play.tooltip_text != FeuilleMatch.infobulle(_model.meta)):
			_raison = lignes(play.tooltip_text, 13, Charte.IVOIRE_2, 2, false, 500)
			_raison.name = "MatchKickoffReason"
			_raison.custom_minimum_size.x = M(260)
			_raison.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_raison.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ligne.add_child(_raison)
		ligne.add_child(_bouton_coup_d_envoi(play))
	else:
		kickoff = null
	return barre

## « ✓ Feuille validée · 23 / 23 · condition moyenne 95 % » : mot cliquable (Composition), symbole et mot, jamais la couleur seule.
func _statut_feuille(etat: Dictionary) -> Control:
	var ligne := HBoxContainer.new()
	ligne.name = "MatchSheetStatus"
	ligne.add_theme_constant_override("separation", M(6))
	ligne.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var alerte: bool = etat.incomplete or etat.avertissements > 0
	var suite: Array[String] = []
	if etat.incomplete and not etat.erreurs.is_empty(): suite.append(str(etat.erreurs[0]))
	elif etat.avertissements > 0: suite.append("(%d avertissement%s)" % [etat.avertissements, "s" if etat.avertissements > 1 else ""])
	suite.append("%d / %d" % [etat.remplis, etat.total])
	if etat.moyenne >= 0: suite.append("condition moyenne %d %%" % roundi(etat.moyenne))
	# Toute la ligne est un seul lien (symbole, mot et détail) vers la Composition.
	var lien := _bouton_lien("%s  %s" % [etat.mot, " · ".join(suite)], func(): _aller_composition(), "MatchOpenSheetStatus", 15)
	_icone_dans_lien(lien, C.icon_texture("warning" if alerte else "check", Charte.D if etat.incomplete else Charte.N if alerte else Charte.V), 16)
	lien.tooltip_text = "Ouvrir la composition"
	lien.accessibility_name = "%s, %s. Ouvrir la composition" % [etat.mot, " · ".join(suite)]
	lien.clip_text = true
	lien.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ligne.add_child(lien)
	return ligne

## Largeur du statut de la feuille : sa largeur naturelle tant que le bandeau tient, sinon la place restante.
func _statut_souple(barre: MarginContainer, ligne: HBoxContainer, lien: Button) -> void:
	if not is_instance_valid(lien) or not lien.is_inside_tree(): return
	var style := lien.get_theme_stylebox("normal")
	var marges := style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT) if style != null else 0.0
	var naturel := ceilf(lien.get_theme_font("font").get_string_size(lien.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lien.get_theme_font_size("font_size")).x + marges) + 1.0
	var dispo := barre.size.x - barre.get_theme_constant("margin_left") - barre.get_theme_constant("margin_right")
	var autres := 0.0
	var visibles := 0
	for enfant: Node in ligne.get_children():
		if not enfant is Control or not (enfant as Control).visible: continue
		visibles += 1
		if enfant != lien.get_parent(): autres += (enfant as Control).get_combined_minimum_size().x
	autres += ligne.get_theme_constant("separation") * maxi(0, visibles - 1)
	lien.custom_minimum_size.x = clampf(dispo - autres, minf(M(80), naturel), naturel)

## Pictogramme ☰ du lien « Menu » : trois traits ivoire.
class Burger extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		for i in 3:
			var y := size.y * (0.18 + 0.32 * i)
			draw_line(Vector2(0, y), Vector2(size.x, y), Charte.IVOIRE, maxf(1.0, size.y * 0.11))
## Le bouton or : aplat or, bord droit incliné de 10° (charte §7), texte nuit, « Entrée » à droite. Le seul or de l'écran.
class PlaqueOr extends Control:
	var couleur := Color.WHITE
	var anneau := Color.TRANSPARENT
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		# Charte finale : pilule dorée.
		var forme := StyleBoxFlat.new()
		forme.bg_color = couleur
		forme.set_corner_radius_all(Charte.RAYON_PILULE)
		forme.anti_aliasing = true
		if anneau.a > 0.0:
			forme.border_color = anneau
			forme.set_border_width_all(2)
		draw_style_box(forme, Rect2(Vector2.ZERO, size))

func _bouton_coup_d_envoi(play: Button) -> Control:
	var au_staff := Choix.qui(app) == "staff"
	var mot := "Simuler" if au_staff else play.text
	kickoff = Button.new()
	kickoff.name = "MatchKickoff"
	kickoff.text = mot.to_upper() if au_staff else play.text
	kickoff.set_meta("immersive_style_applied", true)
	kickoff.disabled = play.disabled
	kickoff.tooltip_text = play.tooltip_text if play.disabled or not au_staff else ""
	kickoff.accessibility_name = "%s · Entrée" % mot.capitalize()
	var large_mot := Charte.TITRE_EXTRA_ITALIQUE.get_string_size(mot.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(roundi(24 / .75))).x
	kickoff.custom_minimum_size = Vector2(maxf(M(250), large_mot + M(22 + 96 + 12)), M(48))
	for look in ["normal", "hover", "pressed", "disabled"]: kickoff.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Charte.IVOIRE
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(Charte.RAYON_PILULE)
	focus.set_expand_margin_all(M(3))
	kickoff.add_theme_stylebox_override("focus", focus)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]: kickoff.add_theme_color_override(key, Color.TRANSPARENT)
	kickoff.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plaque := PlaqueOr.new()
	plaque.name = "MatchKickoffPlate"
	plaque.couleur = Charte.OR if not play.disabled else Charte.PANNEAU_3
	plaque.show_behind_parent = true
	plaque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kickoff.add_child(plaque)
	var encre := Charte.NUIT if not play.disabled else Charte.IVOIRE_3
	var libelle := italique(texte(mot.to_upper(), 24, encre, true, 800), true)
	libelle.name = "MatchKickoffLabel"
	libelle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	libelle.offset_left = M(22)
	libelle.offset_right = -M(96)
	libelle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	libelle.autowrap_mode = TextServer.AUTOWRAP_OFF
	libelle.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	kickoff.add_child(libelle)
	var filet := ColorRect.new()
	filet.color = Color(encre, .35)
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	filet.anchor_left = 1.0
	filet.anchor_right = 1.0
	filet.anchor_top = .26
	filet.anchor_bottom = .74
	filet.offset_left = -M(96)
	filet.offset_right = -M(96) + 1
	kickoff.add_child(filet)
	_indice = texte("Entrée", 14, encre, false, 500)
	_indice.name = "MatchKickoffHint"
	_indice.add_theme_font_override("font", C.BODY)
	_indice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_indice.anchor_left = 1.0
	_indice.offset_left = -M(88)
	_indice.offset_right = -M(26)
	_indice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_indice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kickoff.add_child(_indice)
	kickoff.pressed.connect(_lancer)
	# Verrou d'ouverture : Entrée, Espace et touche maintenue sont ignorés pendant 0,5 s (fiche UX 12 §7) ; la souris non.
	kickoff.gui_input.connect(_garde_ouverture)
	if not play.disabled and verrou_actif():
		_indice.text = "…"
		get_tree().create_timer(VERROU_SECONDES).timeout.connect(_fin_verrou.bind(kickoff))
	return kickoff

func _on_kickoff() -> void:
	if _on_kickoff_cb.is_valid(): _on_kickoff_cb.call()

## Le grand bouton lance ce qui est choisi : le coup d'envoi d'un clic, ou, pour le staff, la confirmation
## (confirmation_staff.gd). Feuille à 22 ou espoir à appeler : la page de délégation, où ce choix-là se fait.
func _lancer() -> void:
	if Choix.qui(app) != "staff":
		_on_kickoff()
		return
	if app.waiting or (_play != null and _play.disabled): return
	# Feuille à 22 et espoirs : choix du club seulement (jamais pour le match de la sélection).
	if not Amicaux.selection(app.model.get("next")) and (Present.reduced_bench_number(app.model) != 0 or not Espoir.offer(app.model).is_empty()):
		ouvrir_page("delegation")
		return
	Confirmation.ouvrir(app)

func verrou_actif() -> bool:
	return float(Time.get_ticks_msec() - _ouvert_a) / 1000.0 < VERROU_SECONDES

func _garde_ouverture(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed: return
	if touche.keycode not in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: return
	if verrou_actif() or touche.echo: kickoff.accept_event()

func _fin_verrou(bouton: Variant) -> void:
	if is_instance_valid(_indice) and is_instance_valid(bouton) and bouton == kickoff: _indice.text = "Entrée"

# ---- Affiche ----------------------------------------------------------------------------------------------------
