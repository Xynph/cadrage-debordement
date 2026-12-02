extends "res://ui/immersive08/coach_bandeau.gd"
## Gabi adjoint, chez lui au Bureau : zone de Gabi en pied, carnet de la semaine, carte des premiers pas, pied du bandeau.
## Hérite du bandeau (coach_bandeau.gd) ; l'écran se lit par coach_canvas.gd.

## Le Bureau réserve une zone à Gabi quand il est activé, en carrière (sinon : mise en page classique).
func bureau_disponible() -> bool:
	return is_instance_valid(app) and is_instance_valid(_bulle) and app._has_career() and profile.data.enabled

## Appelé par office_canvas.gd : « Ta semaine, vue par Gabi » (synthèse et conseil), le bloc supplémentaire du Bureau
## (prochains matchs : `extra(zone, haut, largeur) -> hauteur`), puis le buste de Gabi et sa bulle en bas de la colonne.
func installer_bureau(zone: Control, extra: Callable = Callable()) -> void:
	_bureau = zone
	_bureau_extra = extra
	PremiersPas.observer(profile, str(app.route), app.model, str(app.last_command), bool(app.bridge.last_response_ok))
	_semaine = Semaine.synthese(app.model)
	zone.resized.connect(_disposer_bureau.bind(zone))
	if not _bulle.visibility_changed.is_connected(_maj_bulle_fixe): _bulle.visibility_changed.connect(_maj_bulle_fixe)
	_disposer_bureau(zone)
	var conseil: Dictionary = _semaine.get("conseil", {})
	if is_instance_valid(_pied) and _pied.has_method("set_moment") and not conseil.is_empty():
		_pied.set_moment({"id": "semaine:" + _career_context(app.model) + ":" + str(hash(conseil.get("texte", ""))), "categorie": str(conseil.get("categorie", "consigne")), "ton": str(conseil.get("ton", Avis.NEUTRE))})

func _couleur(nom: String) -> Color:
	return {"or": Charte.IVOIRE, "menthe": Charte.V, "ambre": Charte.IVOIRE, "rouge": Charte.D}.get(nom, Charte.IVOIRE)

func _disposer_bureau(zone: Control) -> void:
	if not is_instance_valid(zone) or zone != _bureau: return
	for child in zone.get_children():
		zone.remove_child(child); child.queue_free()
	_bureau_figure = null
	_bureau_suivre = null
	var w := zone.size.x / C.density
	var h := zone.size.y / C.density
	if w < 120 or h < 200: return
	var pad := 24.0
	var text_w := w - pad * 2
	# Carnet de la semaine : un panneau de la charte, titre Anton droit, une note par sujet (libellé en capitales, texte ivoire).
	var carnet := Carnet.new()
	carnet.name = "GabiCarnet"
	carnet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(carnet)
	var y := 40.0
	var titre := D.text(carnet, pad, y, "TA SEMAINE, VUE PAR GABI", 26, Charte.IVOIRE, 800, w - pad * 2)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "GabiCarnetTitre"
	y += 16
	D.line(carnet, Vector2(pad - 4, y), Vector2(w - pad + 4, y), Color(Charte.FILET, .9))
	y += 14
	var lignes: Array = _semaine.get("lignes", [])
	for ligne: Dictionary in lignes:
		# Seule la phrase du match reste (21/11) : le groupe et l'alerte répétaient l'État du groupe et ses pastilles.
		if str(ligne.get("cle", "")) != "match": continue
		y = _ligne_carnet(carnet, pad, y, text_w, str(ligne.get("libelle", "")), str(ligne.get("texte", "")), "", _couleur(str(ligne.get("couleur", "or"))), "GabiLigne_" + str(ligne.get("cle", "")), _ouvrir_ligne(str(ligne.get("cle", ""))))
	var conseil: Dictionary = _semaine.get("conseil", {})
	var changements: Array = conseil.get("action", {}).get("changements", []) if conseil.get("action") is Dictionary and conseil.action.get("changements") is Array else []
	if not conseil.is_empty() and not changements.is_empty():
		y = _conseil_changements(carnet, pad, y, text_w, conseil, changements)
	elif not conseil.is_empty():
		y = _ligne_carnet(carnet, pad, y, text_w, "MON CONSEIL", str(conseil.get("texte", "")), "", Charte.IVOIRE, "GabiLigne_conseil", (func(): suivre_conseil(conseil.get("action", {}))) if conseil.get("action") is Dictionary and not conseil.action.is_empty() else Callable())
	var carnet_h := y + 4
	D.place(carnet, Rect2(0, 0, w, carnet_h))
	var bas := carnet_h + 12
	# Bulle trop étroite (petite fenêtre) : Gabi s'efface, le bilan prend la zone. Décision tirée de la seule largeur, jamais
	# de la longueur de la phrase du jour (la page ne change pas de forme d'un jour à l'autre).
	var largeur_bulle := w - pad * 2 - 270.0 * .92 - 20 - Charte.decalage(260.0) - 36.0
	zone.set_meta("sans_gabi", largeur_bulle < 120.0)
	if _bureau_extra.is_valid(): bas += float(_bureau_extra.call(zone, bas, w)) + 12
	if zone.get_meta("sans_gabi", false): return
	# Buste de Gabi (160-200 px, du côté opposé au texte) et sa bulle : panneau-2, sans filet ni angle.
	var buste_h := minf(270.0, h - bas - 8)
	if buste_h < 150.0: return
	var buste_w := buste_h * .92
	var bulle_w := w - pad * 2 - buste_w - 20
	var action: Dictionary = conseil.get("action", {}) if conseil.get("action") is Dictionary else {}
	var detail := _parole_conseil(conseil)
	if detail.is_empty():
		_poser_figure_bureau(zone, w, h, pad, buste_w, buste_h)
		return
	# Textes de la bulle (parole, noms, « Suivre le conseil ») à 13 px réels au moins, même en 1280 × 720 (comme la carte Premiers pas).
	var plancher_page := C.plancher
	C.plancher = maxi(plancher_page, 14)
	# Vraie bulle de BD : une pointe vers la tête de Gabi (posée avec lui, plus bas).
	var bulle := BulleFixe.new()
	bulle.name = "GabiBureauBulle"
	bulle.add_theme_stylebox_override("panel", _plat(Charte.PANNEAU_2))
	bulle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(bulle)
	# La bulle épouse sa parole (3 lignes au plus) et son bouton : pas de grand vide sous une seule ligne.
	var inc := Charte.decalage(minf(buste_h - 30.0, 170.0))
	var corps := maxi(C.plancher, C.px(19))
	var parole_w := bulle_w - inc - 36.0
	# Autant de lignes que la hauteur du buste en laisse (bouton compris) : une parole longue allonge la bulle au lieu
	# d'effacer Gabi ; au-delà (cas extrême), points de suspension et phrase entière au survol.
	var ligne_h := C.BODY.get_height(corps) / C.density
	var remplacements := _remplacements(action)
	var noms_h := _hauteur_remplacements(remplacements.size(), buste_h, detail, parole_w, corps)
	var lignes_max := maxi(1, floori((buste_h - 10.0 - 26.0 - noms_h - (48.0 if not action.is_empty() else 0.0)) / maxf(1.0, ligne_h)))
	var lignes_parole := roundi(C.BODY.get_multiline_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, C.px(parole_w)), corps).y / maxf(1.0, C.BODY.get_height(corps)))
	var texte_h := C.BODY.get_multiline_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, C.px(parole_w)), corps, lignes_max).y / C.density
	var bulle_h := minf(buste_h - 10.0, texte_h + 26.0 + noms_h + (48.0 if not action.is_empty() else 0.0))
	D.place(bulle, Rect2(pad, h - 8 - buste_h + (buste_h - bulle_h) / 2.0, bulle_w, bulle_h))
	inc = Charte.decalage(bulle_h)
	var parole := Label.new()
	parole.name = "GabiBureauParole"
	parole.text = detail
	parole.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parole.add_theme_font_override("font", C.BODY)
	parole.add_theme_font_size_override("font_size", corps)
	# Interligne nul : la hauteur mesurée (texte_h) est celle du Label, la 3e ligne n'est jamais rognée.
	parole.add_theme_constant_override("line_spacing", 0)
	parole.add_theme_color_override("font_color", Charte.IVOIRE)
	parole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bulle.add_child(parole)
	parole.max_lines_visible = lignes_max
	if lignes_parole > lignes_max:
		parole.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		parole.tooltip_text = detail
		parole.mouse_filter = Control.MOUSE_FILTER_PASS
	# Hauteur bornée à son texte : sans clip, l'autowrap pose d'abord un minimum de 17 lignes (354 px) avant la largeur.
	parole.clip_text = true
	D.place(parole, Rect2(inc + 20, 12, parole_w, minf(texte_h + 4.0, bulle_h - 12.0)))
	if noms_h > 0.0: _poser_remplacements(bulle, Rect2(inc + 20, 12.0 + texte_h + 6.0, parole_w, noms_h), remplacements)
	if not action.is_empty():
		_bureau_suivre = Link.styled_button(bulle, Rect2(inc + 14, bulle_h - 8 - maxf(36.0, ceilf(25.5 / (C.density * .95))), bulle_w - inc - 28, maxf(36.0, ceilf(25.5 / (C.density * .95)))), str(action.get("libelle", "Suivre le conseil")), 20, Charte.IVOIRE, "GabiBureauSuivre")
		_bureau_suivre.add_theme_font_override("font", Charte.texte_moyen())
		_bureau_suivre.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(20)))
		_bureau_suivre.icon = C.icon_texture("arrow", Charte.IVOIRE)
		_bureau_suivre.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_bureau_suivre.add_theme_constant_override("icon_max_width", C.px(20))
		_bureau_suivre.pressed.connect(suivre_conseil.bind(action))
		_bureau_suivre.tooltip_text = str(action.get("detail", "Applique la proposition de Gabi (tu peux toujours la défaire)"))
		_bureau_suivre.disabled = app.waiting or not app._live().is_empty()
	C.plancher = plancher_page
	_poser_figure_bureau(zone, w, h, pad, buste_w, buste_h)
	if is_instance_valid(_bureau_figure) and _bureau_figure.visible:
		bulle.cible = _bureau_figure.position + Vector2(_bureau_figure.size.x * 0.5, _bureau_figure.size.y * 0.3) - bulle.position
		bulle.queue_redraw()
	_maj_bulle_fixe()

## Gabi parle une bulle à la fois : pendant que sa bulle ouverte (clic sur lui) parle, la bulle fixe du conseil s'efface,
## au lieu d'être recouverte ; elle revient à la fermeture.
func _maj_bulle_fixe() -> void:
	if not is_instance_valid(_bureau): return
	var fixe := _bureau.get_node_or_null("GabiBureauBulle") as Control
	if fixe != null: fixe.visible = not (is_instance_valid(_bulle) and _bulle.visible)

## Remplacements dits par la bulle du Bureau (choix de Léo, 02/12/2026) : « sortant → entrant », ceux-là mêmes que
## « Suivre le conseil » applique ; 3 lignes au plus, puis « +N » au bout de la dernière ligne montrée.
const NOMS_MAX := 3
const NOM_LIGNE := 28.0

func _remplacements(action: Dictionary) -> Array:
	if str(action.get("type", "")) != "composition" or not action.get("changements") is Array: return []
	return action.changements

## Place prise par les noms : moins de lignes (le « +N » compte le reste) si le buste n'en laisse pas la hauteur,
## la parole de Gabi et le bouton gardant la leur.
func _hauteur_remplacements(total: int, buste_h: float, detail: String, largeur: float, corps: int) -> float:
	if total == 0: return 0.0
	var parole_h := C.BODY.get_multiline_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, C.px(largeur)), corps).y / C.density
	return clampi(floori((buste_h - 10.0 - 26.0 - 48.0 - parole_h) / NOM_LIGNE), 0, mini(total, NOMS_MAX)) * NOM_LIGNE

func _poser_remplacements(bulle: Control, zone: Rect2, remplacements: Array) -> void:
	var montres := roundi(zone.size.y / NOM_LIGNE)
	var reste := remplacements.size() - montres
	for i in montres:
		var ligne := Control.new()
		ligne.name = "GabiBureauRemplacement%d" % i
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bulle.add_child(ligne)
		D.place(ligne, Rect2(zone.position.x, zone.position.y + i * NOM_LIGNE, zone.size.x, NOM_LIGNE))
		var sortant := str(Avis._nom(Avis.joueur(app.model, str(remplacements[i].get("sortant", "")))))
		var entrant := str(Avis._nom(Avis.joueur(app.model, str(remplacements[i].get("playerId", "")))))
		var plus := reste if i == montres - 1 else 0
		var dispo := zone.size.x - (R.largeur("+%d" % plus, 18) + 40.0 if plus > 0 else 0.0)
		# Noms entiers : le corps baisse pour les noms longs, jamais de coupure.
		var taille := 20
		while taille > 13 and R.largeur(sortant, taille) + R.largeur("  →  ", taille) + R.largeur(entrant, taille) + 6.0 > dispo: taille -= 1
		var x := 0.0
		for morceau: Array in [[sortant, R.ORANGE], ["  →  ", Charte.IVOIRE_2], [entrant, R.VERT]]:
			var large := R.largeur(str(morceau[0]), taille)
			D.text(ligne, x, 20.0, morceau[0], taille, morceau[1], 700, large + 2.0).mouse_filter = Control.MOUSE_FILTER_IGNORE
			x += large
		if plus > 0: R.pastille(ligne, x + 12.0, 20.0, "+%d" % plus, Charte.IVOIRE_2, "", "GabiBureauNomsPlus", 18)

## Ce que Gabi dit dans sa bulle du Bureau : le détail de l'action proposée, sinon le texte du conseil ; vide sans conseil.
func _parole_conseil(conseil: Dictionary) -> String:
	if conseil.is_empty(): return ""
	var action: Dictionary = conseil.get("action", {}) if conseil.get("action") is Dictionary else {}
	var parole := str(action.get("detail", "")).strip_edges()
	if parole.is_empty(): parole = str(conseil.get("texte", "")).strip_edges()
	return parole

## Buste de Gabi en bas à droite de sa zone du Bureau (clic : son avis).
func _poser_figure_bureau(zone: Control, w: float, h: float, pad: float, buste_w: float, buste_h: float) -> void:
	_bureau_figure = TextureRect.new()
	_bureau_figure.name = "GabiBureauFigure"
	_bureau_figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bureau_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bureau_figure.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bureau_figure.mouse_filter = Control.MOUSE_FILTER_STOP
	_bureau_figure.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bureau_figure.tooltip_text = "Gabi · clic : son avis"
	_bureau_figure.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_bureau_figure.accept_event(); _clic_bandeau())
	zone.add_child(_bureau_figure)
	D.place(_bureau_figure, Rect2(w - pad - buste_w, h - 8 - buste_h, buste_w, buste_h))
	# Un seul Gabi à la fois (choix de Léo, 02/12) : pendant les premiers pas, c'est le guide du menu (gabi_guidage.gd) ;
	# Gabi en pied revient une fois les pas faits ou le guide masqué. Sa place reste réservée : rien ne bouge.
	_bureau_figure.visible = not premiers_pas_visibles()
	var source := _source_pied()
	if source == null: return
	_bureau_figure.texture = source.texture
	_bureau_figure.material = source.material if not source is GabiPortrait else null
	if source is GabiPortrait:
		var physical := _bureau_figure.size * _bureau_figure.get_global_transform_with_canvas().get_scale().y
		if physical.x < 8: physical = _bureau_figure.size
		source.set_render_size(Vector2i(roundi(physical.x * 1.25), roundi(physical.y * 1.25)))

## Écran ouvert par une ligne du carnet de la semaine : le match → Préparation, le groupe → Effectif, l'alerte → Composition.
func _ouvrir_ligne(cle: String) -> Callable:
	var route: String = {"match": "Préparation", "groupe": "Effectif", "alerte": "Composition"}.get(cle, "")
	if route.is_empty(): return Callable()
	return func():
		if not app.waiting and app._live().is_empty(): app._navigate(route)

## Fond plat (sans dégradé, ombre portée de la charte) des blocs de la colonne de Gabi : carte rayon 12 px (16 en référence 2560) par
## défaut, panneau 18 px (24) pour une carte de page.
func _plat(couleur: Color, rayon: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(maxi(3, C.px(rayon)))
	style.anti_aliasing = true
	return Charte.ombrer(style, rayon)

## Appelé par main.gd après chaque rendu : coche les objectifs des premiers pas sur l'événement réel.
func observer_premiers_pas(route: String, model: Dictionary, command: String, response_ok: bool) -> void:
	PremiersPas.observer(profile, route, model, command, response_ok)
	# Guidage des premiers pas (option 2 choisie par Léo le 01/12) : Gabi montre le pas MAINTENANT, spot léger.
	load("res://ui/immersive08/gabi_guidage.gd").maj(self)

## « Premiers pas » : une carte à part sous la frise du Bureau (jamais dans la colonne de Gabi, dont elle
## réduirait la figure). Un objectif à la fois, avec son bouton d'action ; se coche sur l'événement réel
## (gabi_premiers_pas.gd). Masquable ; disparaît une fois fini ou à la 1re journée. Renvoie la hauteur prise (0 : rien).
func premiers_pas_visibles() -> bool:
	if not PremiersPas.visible(app.model, profile.data): return false
	if bool(Accueil.etat(profile.data).get("connu", false)) and str(Accueil.etat(profile.data).get("club", "")) == str(app.model.get("club", {}).get("id", "")): return false
	return not PremiersPas.courant(PremiersPas.objectifs(app.model, profile.data)).is_empty()

func carte_premiers_pas(page: Control, rect: Rect2) -> float:
	if not premiers_pas_visibles(): return 0.0
	var liste := PremiersPas.objectifs(app.model, profile.data)
	var objectif := PremiersPas.courant(liste)
	if objectif.is_empty(): return 0.0
	# Textes de la carte à 13 px réels au moins, même en 1280 × 720 (14 px de coque, gabarit ≥ 0,977).
	var plancher_page := C.plancher
	C.plancher = maxi(plancher_page, 14)
	var hauteur := _carte_premiers_pas(page, rect, liste, objectif)
	C.plancher = plancher_page
	return hauteur

func _carte_premiers_pas(page: Control, rect: Rect2, liste: Array, objectif: Dictionary) -> float:
	var carte := D.panel(page, rect, "", "", "", "GabiPremiersPasCarte")
	carte.add_theme_stylebox_override("panel", _plat(Charte.PANNEAU, 24))
	var pad := 22.0
	# À droite : les pas en pastilles (FAIT vert, MAINTENANT bleu, ENSUITE gris, numéro dedans), « Gabi » (la liste), l'action du pas, Masquer.
	var etats_w := liste.size() * 50.0 + 12.0
	var gabi_w := 150.0
	var boutons_w := 300.0 + 124.0 + gabi_w + 24.0 * 3 + etats_w
	var libelle := "PREMIERS PAS · %d SUR %d" % [PremiersPas.faits(liste), liste.size()]
	_ligne_carnet(carte, pad, 18.0 if rect.size.y >= 90.0 else 5.0, rect.size.x - pad * 2 - 34 - boutons_w - 16, libelle, str(objectif.titre), "check", C.MINT, "GabiPremiersPas")
	var action: Dictionary = objectif.action
	var bouton_h := minf(rect.size.y - 6.0, C.reach(42.0))  # cible d'au moins 24 px réels, même en petite fenêtre
	var x_etats := rect.size.x - pad - boutons_w
	var etats := Link.styled_button(carte, Rect2(x_etats, (rect.size.y - bouton_h) / 2, etats_w, bouton_h), "", 19, Charte.IVOIRE, "GabiPremiersPasEtats")
	etats.pressed.connect(ouvrir_fenetre_premiers_pas)
	etats.tooltip_text = libelle
	for i in liste.size():
		var etat := _etat_premier_pas(liste[i], objectif)
		var d := 42.0
		var point := D.rect(etats, Rect2(6.0 + i * 50.0, (bouton_h - d) / 2.0, d, d), etat.couleur, 999)
		point.name = "GabiPremiersPasPoint_" + str(liste[i].cle)
		point.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chiffre := D.text(etats, 6.0 + i * 50.0, bouton_h / 2.0 + 9.0, str(i + 1), 26, Charte.PANNEAU if etat.mot != "ENSUITE" else Charte.IVOIRE, 800, d)
		chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ouvrir := D.button(carte, Rect2(x_etats + etats_w + 24, (rect.size.y - bouton_h) / 2, gabi_w, bouton_h), "Gabi", ouvrir_fenetre_premiers_pas, false, "", true, ACCENT, "GabiPremiersPasOuvrir")
	ouvrir.tooltip_text = libelle
	var bouton := D.button(carte, Rect2(rect.size.x - pad - 124 - 24 - 300, (rect.size.y - bouton_h) / 2, 300, bouton_h), str(objectif.libelle), func(): _suivre_premier_pas(action), false, "arrow", true, ACCENT, "GabiPremiersPasAction")
	bouton.tooltip_text = str(objectif.titre)
	bouton.disabled = app.waiting or not app._live().is_empty()
	var masquer := D.button(carte, Rect2(rect.size.x - pad - 124, (rect.size.y - bouton_h) / 2, 124, bouton_h), "Masquer", func():
		PremiersPas.masquer(profile)
		app.call_deferred("_render"), false, "", true, ACCENT, "GabiPremiersPasMasquer")
	masquer.tooltip_text = "Ne plus afficher les premiers pas"
	# Posés hors de l'arbre, les boutons gardent un minimum trop haut (police par défaut) qui force leur taille ;
	# une fois dans l'arbre le minimum retombe : on repose la hauteur voulue pour qu'ils restent dans le bandeau.
	for pose: Button in [etats, ouvrir, bouton, masquer]:
		pose.set_deferred("size", Vector2(pose.size.x, bouton_h * C.density))
	# Points des « i » gardés en petite fenêtre (« Gabl » à 1280) : même police, sans hinting.
	for pose: Button in [ouvrir, bouton, masquer]: pose.add_theme_font_override("font", _police_nette())
	return rect.size.y

## Police des boutons sans hinting : selon la position verticale du texte, le hinting léger efface le point des « i »
## de Barlow Condensed (14-16 px). Gardée par Gabi (libérée avec lui : une variable statique fuirait à la sortie).
var _nette: Font
func _police_nette() -> Font:
	if _nette == null:
		_nette = C.BOLD
		if C.BOLD is FontFile:
			var copie := (C.BOLD as FontFile).duplicate() as FontFile
			copie.hinting = TextServer.HINTING_NONE
			_nette = copie
	return _nette

func _suivre_premier_pas(action: Dictionary) -> void:
	if app.waiting or not app._live().is_empty(): return
	if str(action.get("type", "")) == "reprise": app._open_reprise_decision()
	else: suivre_conseil(action)

## Gabi en pied : un second portrait 3D (même modèle), cadré en entier ; repli : le portrait 2D du guide.
func _source_pied() -> TextureRect:
	if not portrait is GabiPortrait: return portrait
	if not is_instance_valid(_pied):
		_pied = GabiPortrait.new()
		_pied.model = portrait.model
		_pied.framing = "buste"
		_pied.name = "GabiPortraitPied"
		_coulisse.add_child(_pied)
		_pied.size = Vector2(4, 4)
		_pied.visible = false
		var reduced: bool = is_instance_valid(app.user_preferences) and bool(app.user_preferences.data.get("reduced_motion", false))
		_pied.set_reduced_motion(reduced)
	return _pied

## Gabi en pied ne vit (et ne se rend) que pendant l'affichage du Bureau.
func _maj_pied() -> void:
	if not is_instance_valid(_pied): return
	var montrer := is_instance_valid(_bureau_figure) and _bureau_figure.is_visible_in_tree() and visible
	if _pied.visible != montrer: _pied.visible = montrer
	if montrer and is_instance_valid(_bureau_suivre): _bureau_suivre.disabled = app.waiting or not app._live().is_empty()

func _ligne_carnet(parent: Control, pad: float, y: float, text_w: float, libelle: String, texte: String, icone: String, couleur: Color, id: String, ouvrir: Callable = Callable()) -> float:
	var x0 := pad
	if not icone.is_empty():
		var icon := C.icon(icone, 20, couleur)
		parent.add_child(icon)
		D.place(icon, Rect2(pad, y + 2, 20, 20))
		x0 = pad + 34
		text_w -= 34
	var px := maxi(C.plancher, C.px(19))
	var height := C.BODY.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, C.px(text_w), px).y / C.density
	# Toute la ligne ouvre l'écran concerné (sous les noms de joueurs, qui ouvrent leur fiche).
	if ouvrir.is_valid():
		var zone := Link.styled_button(parent, Rect2(x0 - 8, y - 2, text_w + 16, height + 30), "", 19, Charte.IVOIRE, id + "_ouvrir")
		zone.pressed.connect(ouvrir)
		zone.tooltip_text = "Ouvrir · " + libelle.capitalize()
		zone.accessibility_name = zone.tooltip_text
	D.text(parent, x0, y + 17, libelle, 18, Charte.IVOIRE_2 if couleur != Charte.D else couleur, 700, text_w).name = id + "_libelle"
	var label := Label.new()
	label.name = id
	label.text = texte
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", C.BODY)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", Charte.IVOIRE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	D.place(label, Rect2(x0, y + 24, text_w, height + 2))
	if ouvrir.is_valid(): load("res://ui/immersive08/office_canvas.gd").noms_cliquables(app, parent, Rect2(x0, y + 24, text_w, height + 2), texte, 19, C.BODY)
	return y + 24 + height + 12

## « MON CONSEIL » d'un changement de feuille : un nom → un nom, puis « +5 » pour les autres changements (la phrase
## complète de Gabi reste dans l'infobulle). Toute la ligne suit le conseil.
func _conseil_changements(parent: Control, pad: float, y: float, text_w: float, conseil: Dictionary, changements: Array) -> float:
	var action: Dictionary = conseil.action
	var zone := Link.styled_button(parent, Rect2(pad - 8, y - 2, text_w + 16, 66), "", 19, Charte.IVOIRE, "GabiLigne_conseil_ouvrir")
	# La ligne ouvre la composition, où les changements proposés se voient (« Suivre le conseil » les applique).
	zone.pressed.connect(func(): if not app.waiting and app._live().is_empty(): app._navigate("Composition"))
	zone.tooltip_text = str(conseil.get("texte", ""))
	zone.accessibility_name = "Mon conseil · " + zone.tooltip_text
	D.text(parent, pad, y + 17, "MON CONSEIL", 18, Charte.IVOIRE_2, 700, text_w).name = "GabiLigne_conseil_libelle"
	var premier: Dictionary = changements[0]
	var entrant := str(Avis._nom(Avis.joueur(app.model, str(premier.get("playerId", "")))))
	var sortant := str(Avis._nom(Avis.joueur(app.model, str(premier.get("sortant", "")))))
	var texte := "%s → %s" % [entrant, sortant]
	var restants := changements.size() - 1
	var largeur_plus := 70.0 if restants > 0 else 0.0
	var ligne := D.text(parent, pad, y + 50, texte, 22, Charte.IVOIRE, 700, minf(text_w - largeur_plus, R.largeur(texte, 22) + 4))
	ligne.name = "GabiLigne_conseil"
	ligne.tooltip_text = zone.tooltip_text
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if restants > 0:
		R.pastille(parent, pad + ligne.size.x / C.density + 12, y + 50, "+%d" % restants, Charte.IVOIRE_2, "", "GabiLigne_conseil_plus").tooltip_text = zone.tooltip_text
	return y + 66 + 8

## Liste des premiers pas (choix de Léo du 01/12) : les pas en lignes riches (FAIT / MAINTENANT / ENSUITE, couleur
## franche doublée du mot) dans une petite fenêtre anthracite satiné, ouverte par « Gabi » ou les pastilles du bandeau.
## Données de gabi_premiers_pas.gd seulement ; le guidage à l'écran vit dans gabi_guidage.gd.
const MenuJoueurB = preload("res://ui/contextual/match_menu_joueur.gd")
const PetiteFenetreB = preload("res://ui/petite_fenetre.gd")

## État d'un premier pas : mot + couleur franche (la couleur n'est jamais seule).
func _etat_premier_pas(objectif: Dictionary, courant: Dictionary) -> Dictionary:
	if objectif.fait: return {"mot": "FAIT", "couleur": Charte.CONDITION}
	if str(objectif.cle) == str(courant.get("cle", "")): return {"mot": "MAINTENANT", "couleur": Charte.MORAL}
	return {"mot": "ENSUITE", "couleur": Charte.GRIS_VERT}

func fermer_fenetre_premiers_pas() -> void:
	var ancienne := app.find_child("GabiPremiersPasFenetre", true, false)
	if ancienne != null:
		ancienne.get_parent().remove_child(ancienne)
		ancienne.queue_free()

func ouvrir_fenetre_premiers_pas() -> void:
	fermer_fenetre_premiers_pas()
	var liste := PremiersPas.objectifs(app.model, profile.data)
	if liste.is_empty(): return
	var courant := PremiersPas.courant(liste)
	var calque := Control.new()
	calque.name = "GabiPremiersPasFenetre"
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	calque.mouse_filter = Control.MOUSE_FILTER_STOP
	calque.z_index = 40
	app.add_child(calque)
	var voile := Button.new()
	voile.flat = true
	voile.focus_mode = Control.FOCUS_NONE
	var fond_voile := StyleBoxFlat.new()
	fond_voile.bg_color = Color(0, 0, 0, .5)
	for etat in ["normal", "hover", "pressed", "focus"]: voile.add_theme_stylebox_override(etat, fond_voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.pressed.connect(fermer_fenetre_premiers_pas)
	calque.add_child(voile)
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", MenuJoueurB.style_satin(true))
	panneau.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panneau.custom_minimum_size = Vector2(maxf(C.px(1000.0), 560.0), 0)
	panneau.mouse_filter = Control.MOUSE_FILTER_STOP
	calque.add_child(panneau)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", maxi(8, C.px(16.0)))
	panneau.add_child(colonne)
	var haut := HBoxContainer.new()
	colonne.add_child(haut)
	var titre := Label.new()
	titre.text = "PREMIERS PAS · %d SUR %d" % [PremiersPas.faits(liste), liste.size()]
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.add_theme_font_size_override("font_size", maxi(18, C.px(40.0)))
	titre.add_theme_color_override("font_color", MenuJoueurB.PAL.encre)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	haut.add_child(titre)
	var fermer := _button(haut, "×", "GabiPremiersPasFermer", fermer_fenetre_premiers_pas)
	fermer.custom_minimum_size = Vector2(maxf(32.0, C.px(52.0)), maxf(32.0, C.px(52.0)))
	_habiller(fermer, false, MenuJoueurB.PAL.case)
	for objectif: Dictionary in liste:
		var etat := _etat_premier_pas(objectif, courant)
		var ligne := PanelContainer.new()
		ligne.name = "GabiPremiersPasLigne_" + str(objectif.cle)
		var fond := Charte.style_pilule(MenuJoueurB.PAL.case, Color.TRANSPARENT, 14, 8)
		fond.set_corner_radius_all(Charte.RAYON_CARTE)
		ligne.add_theme_stylebox_override("panel", fond)
		colonne.add_child(ligne)
		var rangee := HBoxContainer.new()
		rangee.add_theme_constant_override("separation", maxi(8, C.px(18.0)))
		ligne.add_child(rangee)
		var pastille := PanelContainer.new()
		pastille.custom_minimum_size.x = maxf(110.0, C.px(190.0))
		var fond_p := Charte.style_pilule(Color(etat.couleur, .2), Color.TRANSPARENT, 10, 3)
		fond_p.set_corner_radius_all(Charte.RAYON_PETIT)
		pastille.add_theme_stylebox_override("panel", fond_p)
		var mot := Label.new()
		mot.name = "GabiPremiersPasEtat_" + str(objectif.cle)
		mot.text = str(etat.mot)
		mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mot.add_theme_font_override("font", C.BOLD)
		mot.add_theme_font_size_override("font_size", maxi(13, C.px(22.0)))
		mot.add_theme_color_override("font_color", etat.couleur)
		pastille.add_child(mot)
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(pastille)
		var libelle := Label.new()
		libelle.text = str(objectif.titre)
		libelle.add_theme_font_override("font", C.BOLD)
		libelle.add_theme_font_size_override("font_size", maxi(14, C.px(30.0)))
		libelle.add_theme_color_override("font_color", MenuJoueurB.PAL.encre if not objectif.fait else MenuJoueurB.PAL.encre2)
		libelle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		libelle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		libelle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rangee.add_child(libelle)
		if not objectif.fait:
			var action: Dictionary = objectif.action
			var bouton := _button(rangee, str(objectif.libelle), "GabiPremiersPasAction_" + str(objectif.cle), func():
				fermer_fenetre_premiers_pas()
				_suivre_premier_pas(action))
			bouton.custom_minimum_size = Vector2(maxf(150.0, C.px(300.0)), maxf(32.0, C.px(52.0)))
			bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bouton.disabled = app.waiting or not app._live().is_empty()
			_habiller(bouton, str(objectif.cle) == str(courant.get("cle", "")), Color("2c3236"))
	PetiteFenetreB.enregistrer(calque, fermer_fenetre_premiers_pas)
	panneau.reset_size()
	var taille := panneau.get_combined_minimum_size()
	panneau.offset_left = -taille.x / 2.0
	panneau.offset_right = taille.x / 2.0
	panneau.offset_top = -taille.y / 2.0
	panneau.offset_bottom = taille.y / 2.0
