extends "res://ui/contextual/match_equipe_cartes.gd"
## Onglet Consignes : page des cinq axes (groupes Attaque, Défense…), un cran par valeur.
## Chaîne d'héritage de la fenêtre : socle ← outils ← terrain ← composition ← cartes ← consignes ← roles ← match_equipe.gd.

func _choisir_cran(crans: Control, axe: String, valeur: String) -> void:
	if str(crans.get_meta("cran", "")) == valeur: return
	crans.set_meta("cran", valeur)
	_envoyer_consigne(axe, valeur)

# --- Onglet Consignes ------------------------------------------------------------

func _consignes() -> void:
	var p := _pilotage()
	var envois: Dictionary = view.get("_envois_consignes") if view != null and view.get("_envois_consignes") is Dictionary else {}
	# Moteur à arrêts de jeu : rempli et dosages restent au cran en place, la demande est marquée à part. Sans file, le
	# choix envoyé s'affiche tout de suite.
	var a_file := p.get("arrets") is Dictionary
	var vue := p if a_file else Pilotage.avec_envois(p, envois)
	var demandes := _demandes(p, envois) if a_file else {}
	# Colonne de droite : 360 px en 1280 (adaptation notée sur la planche), 500 px en 1920.
	var large_droite := 450.0 if k < 1.0 else 416.0
	var large_gauche := 1552.0 - 14.0 - large_droite
	var section := _panneau(_boite(C.PANEL, Color.TRANSPARENT, 15, 0, 0, true))
	section.name = "TeamConsignes"
	var style := section.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_left = px(18)
	style.content_margin_right = px(18)
	style.content_margin_top = px(12)
	style.content_margin_bottom = px(10)
	_poser(section, 24, 96, large_gauche, 708)
	var axes := Pilotage.axes(vue).filter(func(a: Variant) -> bool: return a is Dictionary)
	# Zone de sécurité : tout tient dès 1280×720, elle ne défile pas.
	var defile := ScrollContainer.new()
	defile.name = "TeamConsignesScroll"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	section.add_child(defile)
	var page := _v(4)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(page)
	if not axes.is_empty(): page.add_child(_legende())
	var deux := _h(30)
	page.add_child(deux)
	var gauche := _v(0)
	var droite := _v(0)
	for c: VBoxContainer in [gauche, droite]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deux.add_child(c)
	gauche.name = "TeamConsignesLeft"
	droite.name = "TeamConsignesRight"
	if axes.is_empty():
		var rien := _texte("Les consignes en direct ne sont pas disponibles pour cette rencontre.", 14, C.MUTED)
		rien.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gauche.add_child(rien)
	var libelles := {}
	for g: Variant in p.get("groupes", []) if p.get("groupes") is Array else []:
		if g is Dictionary: libelles[str(g.get("id", ""))] = str(g.get("label", ""))
	if axes.any(func(a: Dictionary) -> bool: return not str(a.get("groupe", "")).is_empty()):
		for n in GROUPES.size():
			var id_groupe: String = GROUPES[n][0]
			var membres := axes.filter(func(a: Dictionary) -> bool: return str(a.get("groupe", "")) == id_groupe)
			if membres.is_empty(): continue
			var cible: VBoxContainer = gauche if n < 2 else droite
			var bloc := _v(0)
			bloc.name = "TeamGroup_" + id_groupe
			cible.add_child(bloc)
			bloc.add_child(_entete_famille(id_groupe, str(libelles.get(id_groupe, GROUPES[n][1])).to_upper(), _compte_classes(vue, membres)))
			for axe: Dictionary in membres: bloc.add_child(_axe(vue, axe, demandes))
			if n % 2 == 0: cible.add_child(_espace(6))
		# Axe d'un groupe inconnu : en fin de colonne de droite, jamais perdu.
		var connus: Array = GROUPES.map(func(g: Array) -> String: return g[0])
		for axe: Dictionary in axes:
			if not str(axe.get("groupe", "")) in connus: droite.add_child(_axe(vue, axe, demandes))
	else:
		# Moteur sans groupes : les axes sous un seul titre, le plan de jeu d'avant à droite.
		gauche.add_child(_entete_groupe("EN DIRECT", "sans arrêter le match"))
		for axe: Dictionary in axes: gauche.add_child(_axe(vue, axe, demandes))
		droite.add_child(_entete_groupe("PLAN DE JEU", "match arrêté"))
		_plan_de_jeu(droite)
	droite.add_child(_espace(8))
	_carte_staff(droite, p)
	var aside := _v(12)
	aside.name = "TeamConsignesAside"
	_poser(aside, 24 + large_gauche + 14, 96, large_droite, 708)
	_carte_arbitre(aside, p)
	_carte_adversaire(aside, p, vue)
	_carte_match(aside, _compte_classes(vue, axes))
	_pied(_pied_consignes, ["← Retour à la composition", choisir_onglet.bind("composition"), "TeamToComposition"])

## Crans demandés par axe : la file du prochain arrêt, puis les envois encore sans réponse (ils passent devant).
## Redemander le cran en place annule l'attente : le moteur retire l'entrée.
func _demandes(p: Dictionary, envois: Dictionary) -> Dictionary:
	var demandes := {}
	for e: Variant in Pilotage.file_arret(p):
		if e is Dictionary and str(e.get("type", "")) == "consigne": demandes[str(e.get("axe", ""))] = str(e.get("valeur", ""))
	for axe: Variant in envois: demandes[str(axe)] = str(envois[axe])
	return demandes

## Nombre de crans choisis de chaque classe parmi ces axes.
func _compte_classes(p: Dictionary, axes: Array) -> Dictionary:
	var compte := {"p": 0, "n": 0, "r": 0}
	for axe: Dictionary in axes:
		var cran := Pilotage.cran(p, axe)
		if not cran.is_empty(): compte[Curseurs.classe(str(axe.get("id", "")), cran)] += 1
	return compte

## Pastille « match arrêté » : pause jaune dans un rond.
func _pastille_pause() -> PanelContainer:
	var rond := _panneau(Curseurs.aplat(Color(Curseurs.JAUNE, .18), px(10)))
	rond.custom_minimum_size = Vector2(px(19), px(19))
	rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(Curseurs.image("pause", px(11), Curseurs.JAUNE, 3.2))
	return rond

func _legende() -> Control:
	var rangee := _h(8)
	rangee.name = "TeamConsignesLegend"
	rangee.alignment = BoxContainer.ALIGNMENT_END
	rangee.custom_minimum_size.y = px(22)
	for entree: Array in Curseurs.LEGENDE:
		var trait_ := Panel.new()
		trait_.add_theme_stylebox_override("panel", Curseurs.aplat(Curseurs.TEINTES[entree[0]], px(4)))
		trait_.custom_minimum_size = Vector2(px(28), px(8))
		trait_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		trait_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.add_child(trait_)
		rangee.add_child(_titre(str(entree[1]).to_upper(), 13.5, C.MUTED, 700))
		rangee.add_child(_largeur(10))
	rangee.add_child(_pastille_pause())
	rangee.add_child(_titre("MATCH ARRÊTÉ", 13.5, C.MUTED, 700))
	return rangee

func _largeur(valeur: float) -> Control:
	var vide := Control.new()
	vide.custom_minimum_size.x = px(valeur)
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return vide

## Titre d'une famille : carré à sa couleur, nom, barre de dosage des crans choisis.
func _entete_famille(id: String, texte: String, compte: Dictionary) -> Control:
	var famille: Array = Curseurs.FAMILLES.get(id, ["cible", Curseurs.EQUILIBRE])
	var colonne := _v(4)
	var rangee := _h(10)
	rangee.custom_minimum_size.y = px(32)
	var carre := _panneau(Curseurs.aplat(famille[1], px(8)))
	carre.custom_minimum_size = Vector2(px(30), px(30))
	carre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	carre.add_child(Curseurs.image(famille[0], px(19), Curseurs.ENCRE, 2.2))
	rangee.add_child(carre)
	var titre := _titre(texte, 22, C.IVORY, 800)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(titre)
	var barre := Curseurs.dosage(compte, px(9), px(124))
	barre.name = "TeamDosage_" + id
	rangee.add_child(barre)
	colonne.add_child(rangee)
	var filet := ColorRect.new()
	filet.color = Color(1, 1, 1, .09)
	filet.custom_minimum_size = Vector2(0, maxf(1.0, k))
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(filet)
	return colonne

## Ligne d'un axe : icône, libellé (pause pour le plan de jeu), curseur à crans ; bilan dessous quand le cran en
## place n'est pas neutre ; cran demandé et pas encore en place marqué d'un sablier.
func _axe(p: Dictionary, axe: Dictionary, demandes: Dictionary) -> Control:
	var id := str(axe.get("id", ""))
	var options: Array = axe.get("options", []) if axe.get("options") is Array else []
	var actuel := Pilotage.cran(p, axe)
	var voulu := str(demandes.get(id, actuel))
	var modifie := not actuel.is_empty() and actuel != cran_neutre(axe)
	var en_pause_seulement := bool(axe.get("pause", false)) or id in ["planAttaque", "systemeDefense", "penalites"]
	var cadre := _panneau(StyleBoxEmpty.new())
	cadre.name = "Consigne_" + id
	cadre.set_meta("modifie", modifie)
	cadre.custom_minimum_size.y = px(63)
	var pile := _v(0)
	pile.alignment = BoxContainer.ALIGNMENT_CENTER
	cadre.add_child(pile)
	var rangee := _h(8)
	pile.add_child(rangee)
	var aide := str(axe.get("aide", ""))
	var carre := _panneau(Curseurs.aplat(Color(1, 1, 1, .06), px(10)))
	carre.custom_minimum_size = Vector2(px(34), px(34))
	carre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	carre.add_child(Curseurs.image(str(Curseurs.ICONES_AXES.get(id, "cible")), px(20), C.IVORY))
	rangee.add_child(carre)
	var nom := _h(5)
	nom.custom_minimum_size.x = px(134 if k >= 1.0 else 128)
	var libelle := _titre(str(axe.get("label", id)), 18, C.IVORY, 700)
	libelle.tooltip_text = aide
	libelle.mouse_filter = Control.MOUSE_FILTER_PASS
	nom.add_child(libelle)
	if en_pause_seulement:
		var note := _pastille_pause()
		note.name = "ConsignePause"
		note.tooltip_text = "match en pause"
		note.mouse_filter = Control.MOUSE_FILTER_PASS
		nom.add_child(note)
	cadre.tooltip_text = aide
	rangee.add_child(nom)
	var piste := _panneau(Curseurs.aplat(Color(0, 0, 0, .32), Charte.RAYON_PILULE, px(3), px(3)))
	piste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piste.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(piste)
	var crans := _h(3)
	crans.name = "Consigne_%s_Crans" % id
	# Le dernier cran demandé : recliquer le cran en place part bien (annulation), recliquer le demandé ne fait rien.
	crans.set_meta("cran", voulu)
	piste.add_child(crans)
	var fini := bool(_live().get("finished", false))
	var en_pause := bool(_live().get("paused", false))
	for option_v: Variant in options:
		if not option_v is Dictionary: continue
		var valeur := str(option_v.get("id", ""))
		var texte := str(option_v.get("label", valeur))
		# Même taille et une seule ligne pour tous les crans : libellé court, le complet en infobulle.
		var attente := valeur == voulu and voulu != actuel
		var bouton := _cran(libelle_court(texte), valeur == actuel, Curseurs.classe(id, valeur), attente)
		bouton.name = "Consigne_%s_%s" % [id, valeur]
		bouton.pressed.connect(_choisir_cran.bind(crans, id, valeur))
		bouton.set_meta("axe", id)
		bouton.set_meta("valeur", valeur)
		bouton.tooltip_text = texte + ("\n" + aide if not aide.is_empty() else "")
		bouton.disabled = fini or (en_pause_seulement and not en_pause)
		if en_pause_seulement and not en_pause: bouton.tooltip_text += "\nChangement possible match arrêté."
		if attente: bouton.tooltip_text += "\n⧗ Au prochain arrêt de jeu."
		crans.add_child(bouton)
	var bilan := bilan_court(p, id)
	if modifie and not bilan.is_empty():
		var ligne := _coupe(_texte(bilan, 12, C.MUTED))
		ligne.name = "ConsigneBilan"
		ligne.tooltip_text = bilan
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		var decale := MarginContainer.new()
		decale.add_theme_constant_override("margin_left", px(184 if k >= 1.0 else 178))
		decale.mouse_filter = Control.MOUSE_FILTER_IGNORE
		decale.add_child(ligne)
		pile.add_child(decale)
	return cadre

## Cran du curseur : rempli à la couleur de sa classe quand il est en place, sinon souligné d'un trait de cette couleur.
## En attente du prochain arrêt : contour de sa couleur et sablier ; l'anneau de focus passe alors autour.
func _cran(texte: String, choisi: bool, classe: String, attente: bool = false) -> Button:
	var teinte: Color = Curseurs.TEINTES[classe]
	var bouton := Button.new()
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bouton.custom_minimum_size = Vector2(0, px(36))
	bouton.clip_text = true
	bouton.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var fond := Color.TRANSPARENT
		if choisi: fond = teinte.lightened(.1) if etat in ["hover", "hover_pressed"] else (Color(teinte, .7) if etat == "disabled" else teinte)
		elif etat in ["hover", "pressed", "hover_pressed"]: fond = Color(1, 1, 1, .08)
		var boite := Curseurs.aplat(fond, Charte.RAYON_PILULE, px(1), 0)
		if etat == "focus":
			boite.draw_center = false
			boite.border_color = C.IVORY
			boite.set_border_width_all(maxi(1, px(2)))
			if attente: boite.set_expand_margin_all(px(3))
		elif attente:
			boite.border_color = teinte
			boite.set_border_width_all(maxi(2, px(2)))
		bouton.add_theme_stylebox_override(etat, boite)
	var encre: Color = Curseurs.ENCRE if choisi else (C.IVORY if attente else C.MUTED)
	for cle: String in ["font_color", "font_focus_color", "font_pressed_color"]: bouton.add_theme_color_override(cle, encre)
	for cle: String in ["font_hover_color", "font_hover_pressed_color"]: bouton.add_theme_color_override(cle, Curseurs.ENCRE if choisi else C.IVORY)
	bouton.add_theme_color_override("font_disabled_color", Curseurs.ENCRE if choisi else C.FAINT)
	bouton.add_theme_font_override("font", C.font(700))
	bouton.add_theme_font_size_override("font_size", fs(CRAN_TAILLE))
	bouton.set_meta("classe", classe)
	if not choisi:
		var marque := ColorRect.new()
		marque.name = "Marque"
		marque.color = Color(teinte, .6)
		marque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marque.anchor_left = .3
		marque.anchor_right = .7
		marque.anchor_top = 1.0
		marque.anchor_bottom = 1.0
		marque.offset_top = -px(6)
		marque.offset_bottom = -px(3)
		bouton.add_child(marque)
	if attente:
		bouton.set_meta("attente", true)
		bouton.add_child(_sablier(teinte))
	return bouton

## Sablier à cheval sur le bord haut du cran, à droite : il ne couvre pas le libellé.
func _sablier(teinte: Color) -> Control:
	var pastille := _panneau(Curseurs.aplat(teinte, Charte.RAYON_PILULE, px(4), 0))
	pastille.name = "Attente"
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pastille.anchor_left = 1.0
	pastille.anchor_right = 1.0
	pastille.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pastille.offset_right = -px(4)
	pastille.offset_left = -px(4)
	pastille.offset_top = -px(10)
	pastille.add_child(_texte("⧗", 12, Curseurs.ENCRE))
	return pastille
