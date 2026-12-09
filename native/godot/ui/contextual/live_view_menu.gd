extends "res://ui/contextual/live_view_journal.gd"
## Écran 13 « Match en direct » (live_view.gd), morceau : menu du match (Échap), pages du direct (relecture, réglages), vitesse.

const FocusLater = preload("res://ui/focus_later.gd")
const ReglagesFenetre = preload("res://ui/contextual/match_reglages.gd")
const PauseBarre = preload("res://ui/contextual/match_pause_barre.gd")

## Menu du match = barre de pause façon console (choix C de Léo, 08/12/2026) : voile sur le match (le bandeau du score
## reste lisible), « PAUSE » en grand au centre, sept gros boutons à icône en bas (Reprendre doré … Quitter en rouge).
## `mode` « deleguer » : la confirmation de « Confier la fin à l'adjoint », dans la même barre (Confirmer, Annuler).
func ouvrir_menu(mode: String = "menu") -> void:
	if _live().is_empty(): return
	_suspendre()
	_menu_mode = mode
	_menu_quitter_arme = false
	_menu_cle = ""
	if not is_instance_valid(menu): _construire_menu()
	_actualiser_menu()
	# Voile au-dessus de tout (3D, entracte 2D, bannières) ; la rangée du score passe au-dessus de lui :
	# le score et la minute restent lisibles.
	_menu_voile.show()
	menu.show()
	move_child(_menu_voile, get_child_count() - 1)
	move_child(menu, get_child_count() - 1)
	# Seul le bandeau du score passe au-dessus du voile (lisible) ; commandes et plaques restent dessous : rien
	# d'autre n'est cliquable tant que le menu est ouvert.
	_coque_score.z_index = 1
	menu.z_index = 1
	_placer_menu()
	var premier: Control = menu.find_child("MatchMenuReprendre" if mode == "menu" else "MatchMenuConfirmer", true, false)
	FocusLater.grab(premier)
	director._refresh_controls()

func _cacher_menu() -> void:
	if is_instance_valid(menu): menu.hide()
	if is_instance_valid(_menu_voile): _menu_voile.hide()
	if is_instance_valid(_coque_score): _coque_score.z_index = 0

## Ferme le menu ; `reprendre` : le match repart (Reprendre, Échap, Espace).
func fermer_menu(reprendre: bool = true) -> void:
	_cacher_menu()
	if reprendre: _relancer()

func _construire_menu() -> void:
	_menu_voile = ColorRect.new()
	_menu_voile.name = "MatchMenuVeil"
	# L'écran 2D reste deviné sous le voile ; assez sombre pour que « PAUSE » se lise sur un écran chargé.
	_menu_voile.color = Color(Charte.NUIT, 0.72)
	_menu_voile.mouse_filter = Control.MOUSE_FILTER_STOP
	# Un clic sur le voile, hors de la barre, ferme le menu comme Échap (reprise du match ; délégation annulée).
	_menu_voile.gui_input.connect(func(evenement: InputEvent):
		var clic := evenement as InputEventMouseButton
		if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT and menu.visible:
			accept_event()
			fermer_menu(true))
	S.full(_menu_voile)
	add_child(_menu_voile)
	menu = Control.new()
	menu.name = "MatchMenu"
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(menu)
	add_child(menu)
	_menu_titre = VBoxContainer.new()
	_menu_titre.name = "MatchMenuHead"
	_menu_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_titre.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_child(_menu_titre)
	_menu_panneau = PanelContainer.new()
	_menu_panneau.name = "MatchMenuPanel"
	menu.add_child(_menu_panneau)
	var rangee := HBoxContainer.new()
	rangee.name = "MatchMenuColumn"
	_menu_panneau.add_child(rangee)
	menu.hide()

## Contenu du titre et de la barre selon le mode (menu, délégation) et l'état du match ; reconstruit seulement quand
## ce qu'il dit change (le focus clavier est gardé).
func _actualiser_menu() -> void:
	if not is_instance_valid(_menu_panneau): return
	var reprise_en_match: bool = app.match_resumes_in_play()
	var minute := int(_montre().get("minute", 0))
	var cle := JSON.stringify([_menu_mode, _menu_quitter_arme, reprise_en_match, minute, score.text, periode_texte(_live()), _vitesse_libelle(), echelle, roundi(size.x), _banc_cris() != null])
	if cle == _menu_cle: return
	_menu_cle = cle
	var rangee: HBoxContainer = _menu_panneau.get_child(0)
	var focus_avant := ""
	var focalise := get_viewport().gui_get_focus_owner()
	if focalise != null and _menu_panneau.is_ancestor_of(focalise): focus_avant = focalise.name
	S.clear(rangee)
	S.clear(_menu_titre)
	var e := PauseBarre.echelle(echelle, size.x, MARGE * echelle)
	_menu_panneau.add_theme_stylebox_override("panel", PauseBarre.cadre(e))
	rangee.add_theme_constant_override("separation", roundi(PauseBarre.ECART * e))
	# Titre : « PAUSE » en grand ; dessous la minute, la période et le score montrés, puis le « ? » des raccourcis.
	var deleguer := _menu_mode == "deleguer"
	var titre := _texte("CONFIER LA FIN À L’ADJOINT" if deleguer else "PAUSE", Charte.TITRE_GRAS, Charte.IVOIRE)
	titre.name = "MatchMenuTitle"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.add_theme_font_size_override("font_size", roundi((64.0 if deleguer else 136.0) * echelle))
	titre.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	titre.add_theme_constant_override("shadow_offset_y", roundi(3 * echelle))
	titre.add_theme_constant_override("shadow_outline_size", roundi(6 * echelle))
	_menu_titre.add_child(titre)
	var sous := HBoxContainer.new()
	sous.alignment = BoxContainer.ALIGNMENT_CENTER
	sous.add_theme_constant_override("separation", roundi(12 * echelle))
	_menu_titre.add_child(sous)
	var periode := str({"1re MT": "1re mi-temps", "2e MT": "2e mi-temps", "Prol.": "Prolongation"}.get(periode_texte(_live()), ""))
	var rappel := _texte(" · ".join(PackedStringArray(["%d’" % maxi(1, minute), periode, score.text.replace("—", "–")].filter(func(t: String) -> bool: return not t.is_empty()))), Charte.TITRE_GRAS, Charte.IVOIRE)
	rappel.name = "MatchMenuMinute"
	rappel.add_theme_font_size_override("font_size", maxi(12, roundi(24 * echelle)))
	rappel.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	rappel.add_theme_constant_override("shadow_outline_size", roundi(4 * echelle))
	sous.add_child(rappel)
	# Raccourcis clavier : derrière un « ? » (jamais en ligne).
	sous.add_child(_aide_touches("← →  choisir   ·   Entrée  valider   ·   " + ("Échap  annuler" if deleguer else "Espace / Échap  reprendre   ·   T  équipe   ·   ↑ ↓  vitesse"), "MatchMenuAide"))
	if deleguer:
		rangee.add_child(PauseBarre.bouton("MatchMenuConfirmer", "Confirmer", "Entrée", "coche", "or", e, func():
			fermer_menu(false)
			director.command("delegate")))
		rangee.add_child(PauseBarre.bouton("MatchMenuAnnuler", "Annuler", "Échap", "croix", "", e, func(): fermer_menu(true)))
	else:
		rangee.add_child(PauseBarre.bouton("MatchMenuReprendre", "Reprendre", "Espace", "reprendre", "or", e, func(): fermer_menu(true)))
		rangee.add_child(PauseBarre.bouton("MatchMenuEquipe", "Équipe", "T", "equipe", "", e, func(): call("ouvrir_equipe")))
		rangee.add_child(PauseBarre.bouton("MatchMenuConsignes", "Consignes", "", "consignes", "", e, _menu_consignes))
		var cris := PauseBarre.bouton("MatchMenuCris", "Cris", "", "cris", "", e, _menu_cris)
		# Sans écran 2D (repli sans régie), pas de banc : le bouton est grisé, jamais un faux bouton.
		cris.disabled = _banc_cris() == null
		rangee.add_child(cris)
		rangee.add_child(PauseBarre.bouton("MatchMenuVitesse", "Vitesse", PauseBarre.reglage_vitesse(_vitesse_libelle(), e, _changer_vitesse), "vitesse", "", e, func(): _changer_vitesse(1)))
		rangee.add_child(PauseBarre.bouton("MatchMenuReglages", "Réglages", "", "reglages", "", e, func(): ouvrir_reglages()))
		# Quitter ferme le jeu : un premier appui arme ; dessous, où la carrière reprendra.
		var quitter_sous := "Appuie encore" if _menu_quitter_arme else ("↺ minute enregistrée" if reprise_en_match else "↺ coup d’envoi")
		var quitter := PauseBarre.bouton("MatchMenuQuitter", "Quitter", quitter_sous, "quitter", "rouge", e, _quitter)
		quitter.tooltip_text = "Ferme le jeu"
		rangee.add_child(quitter)
	# Le focus clavier reste dans la barre : ← → (et Tab) tournent d'un bouton à l'autre, ↑ ↓ ne sortent pas.
	var boutons := rangee.get_children()
	for i in boutons.size():
		var b: Control = boutons[i]
		var avant: NodePath = b.get_path_to(boutons[wrapi(i - 1, 0, boutons.size())])
		var apres: NodePath = b.get_path_to(boutons[wrapi(i + 1, 0, boutons.size())])
		b.focus_neighbor_left = avant
		b.focus_previous = avant
		b.focus_neighbor_right = apres
		b.focus_next = apres
		b.focus_neighbor_top = NodePath(".")
		b.focus_neighbor_bottom = NodePath(".")
	_menu_panneau.reset_size()
	_placer_menu()
	if not focus_avant.is_empty():
		var retrouve: Control = rangee.find_child(focus_avant, true, false)
		FocusLater.grab(retrouve)

## Banc du direct (bouton « Cris » de l'écran 2D), s'il existe.
func _banc_cris() -> Node:
	if regie == null or not is_instance_valid(regie.between): return null
	return regie.between.get_node_or_null("MatchFmBanc")

## « Cris » de la barre : le menu des cris sous le bouton « Cris » du haut ; le match reste en pause.
func _menu_cris() -> void:
	var banc := _banc_cris()
	if banc == null: return
	_cacher_menu()
	banc.ouvrir_menu()

## « Consignes » de la barre : la petite fenêtre des consignes ; le match reste en pause tant qu'elle est ouverte.
func _menu_consignes() -> void:
	_cacher_menu()
	ouvrir_fenetre_consignes(Callable(regie, "envoyer_consigne") if regie != null and regie.has_method("envoyer_consigne") else Callable())

func _changer_vitesse(sens: int) -> void:
	if regie != null:
		var i := VITESSES.find(str(regie.horloge))
		var suivante: String = VITESSES[wrapi(i + sens, 0, VITESSES.size())]
		regie.choisir_horloge(suivante)
		if regie.between != null: regie.between.horloge = suivante
	else:
		var pas := [1, 4, 12]
		var j := wrapi(pas.find(int(app.tick_steps)) + sens, 0, pas.size())
		_cadence.select(j)
		_choisir_cadence(j)
	_actualiser_menu()

## « Quitter le match » : un premier appui arme (la ligne dit ce qui va se passer), le second ferme le jeu.
## Pas de reprise en plein match (décision de Léo, 16/11/2026) : la carrière repart avant le match.
func _quitter() -> void:
	if not _menu_quitter_arme:
		_menu_quitter_arme = true
		_actualiser_menu()
		return
	app._close()

## « Relire » (et « → » d'un fait) dans le tiroir Journal : la relecture des faits filtrés dans une page du direct,
## match en pause, « ← Retour au direct » (jamais une fenêtre pendant le match).
func ouvrir_relecture(evenements: Array, equipes: Array, depart: int = -1) -> void:
	if evenements.is_empty(): return
	_suspendre()
	_relecture = [evenements, equipes, depart]
	_ouvrir_page("relecture")

## Réglages depuis le menu du match : petite fenêtre ardoise au-dessus du match flouté (match_reglages.gd) ;
## la flèche, « Menu du match », Échap ou un clic hors de la fenêtre reviennent au menu.
func ouvrir_reglages() -> void:
	_cacher_menu()
	_ouvrir_page("reglages")

func _ouvrir_page(sorte: String) -> void:
	_mini_fiche().cacher(app)
	if drawer.visible: _fermer_tiroir()
	_page_sorte = sorte
	_page_cle = ""
	if not is_instance_valid(page):
		page = Control.new()
		page.name = "MatchPage"
		page.mouse_filter = Control.MOUSE_FILTER_STOP
		S.full(page)
		add_child(page)
	page.show()
	move_child(page, get_child_count() - 1)
	_actualiser_page()
	director._refresh_controls()

## Page reconstruite quand son contenu change (onglet de la fiche, réponse du moteur, échelle).
func _actualiser_page() -> void:
	if not is_instance_valid(page) or not page.visible: return
	var etat_page: Variant = null
	if _page_sorte == "relecture": etat_page = [_relecture[2], _relecture[0].size()] if _relecture.size() == 3 else null
	var cle := JSON.stringify([_page_sorte, etat_page, size, C.density])
	if cle == _page_cle: return
	_page_cle = cle
	S.clear(page)
	if _page_sorte == "reglages":
		_monter_reglages()
		return
	var fond := ColorRect.new()
	fond.color = Charte.FOND
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	S.full(fond)
	page.add_child(fond)
	var marge := MarginContainer.new()
	S.full(marge)
	for bord in ["left", "top", "right", "bottom"]: marge.add_theme_constant_override("margin_" + bord, roundi(MARGE * echelle))
	page.add_child(marge)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", roundi(12 * echelle))
	marge.add_child(colonne)
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", roundi(18 * echelle))
	colonne.add_child(tete)
	var retour := Button.new()
	retour.name = "MatchPageBack"
	retour.text = "←  Retour au direct"
	retour.pressed.connect(fermer_page)
	retour.set_meta("contextual_enabled", true)
	C.style_bouton_lien(retour, 19, true)
	retour.add_theme_font_size_override("font_size", maxi(12, roundi(16 * echelle)))
	tete.add_child(retour)
	if _page_sorte == "relecture":
		var titre := _texte("RELIRE LES ACTIONS", Charte.TITRE_GRAS, Charte.IVOIRE)
		titre.add_theme_font_size_override("font_size", roundi(22 * echelle))
		tete.add_child(titre)
	var espace := Control.new()
	espace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(espace)
	tete.add_child(espace)
	var rappel := _pastille_hud("Pause · %d’" % maxi(1, int(_montre().get("minute", 0))), "MatchPageNote")
	tete.add_child(rappel)
	colonne.add_child(_filet())
	var defile := ScrollContainer.new()
	defile.name = "MatchPageScroll"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	defile.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	C.fill(defile, true)
	colonne.add_child(defile)
	if _page_sorte == "relecture":
		# Relecture des faits du tiroir Journal : son propre défilement, colonne de lecture de 960 px (1080p).
		defile.hide()
		var contenu: Control = load("res://match_action_review.gd").page(colonne, _relecture[0], _relecture[1], int(_relecture[2]))
		if contenu != null:
			contenu.size_flags_vertical = Control.SIZE_EXPAND_FILL
			contenu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			contenu.custom_minimum_size = Vector2(minf(size.x - 2.0 * MARGE * echelle, 960.0 * echelle), 0)
	FocusLater.grab(retour)

## Fenêtre des réglages : le bandeau du score passe au-dessus du voile, la fenêtre commence dessous.
func _monter_reglages() -> void:
	var fenetre := ReglagesFenetre.new()
	fenetre.name = "MatchReglages"
	S.full(fenetre)
	page.add_child(fenetre)
	fenetre.retour.connect(fermer_page)
	if is_instance_valid(_coque_score): _coque_score.z_index = 1
	fenetre.monter(app, echelle, maxi(1, int(_live().get("minute", 0))), _coque_score)
	FocusLater.grab(fenetre.find_child("MatchPageBack", true, false))

## Retour : au menu du match depuis les réglages, au direct depuis une fiche (le match repart s'il jouait).
func fermer_page() -> void:
	_mini_fiche().cacher(app)
	if not is_instance_valid(page): return
	var sorte := _page_sorte
	page.hide()
	S.clear(page)
	_page_sorte = ""
	_page_cle = ""
	if sorte == "reglages":
		if is_instance_valid(_coque_score): _coque_score.z_index = 0
		apply_preferences()
		var reprendre := _reprendre_apres
		ouvrir_menu()
		_reprendre_apres = reprendre
	elif _reprendre_apres:
		_relancer()
	director._refresh_controls()
