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
	# Buste de Gabi (160-200 px, du côté opposé au texte). Règle de Léo (02/12/2026) : plus de bulle fixe du conseil,
	# seul Gabi reste à l'écran ; son conseil s'ouvre au clic sur lui (`_clic_bandeau`, `_conseil_bureau`).
	var buste_h := minf(270.0, h - bas - 8)
	if buste_h < 150.0: return
	var buste_w := buste_h * .92
	_poser_figure_bureau(zone, w, h, pad, buste_w, buste_h)

## Clic sur Gabi au Bureau : un mot daté en attente (alerte, moment clé, après-match) d'abord ; sinon son conseil de la
## semaine, celui de l'ancienne bulle fixe (parole, noms « sortant → entrant », « Suivre le conseil », même action). La
## réplique de première visite du Bureau cède la place au conseil (elle est comptée comme dite).
func _clic_bandeau() -> void:
	if _blocked_adjoint(): return
	var conseil := _conseil_bureau()
	if _bulle.visible or conseil.is_empty():
		super._clic_bandeau()
		return
	var attente_ici: bool = not _attente.is_empty() and _attente.get("route") == str(app.route)
	if attente_ici and (not str(_attente.get("event", "")).is_empty() or _attente.get("genre") != "contexte"):
		super._clic_bandeau()
		return
	if attente_ici: _consommer(_attente.duplicate(true))
	_montrer(conseil)

## Conseil de la semaine au Bureau, en message de bulle ({} ailleurs ou sans conseil).
func _conseil_bureau() -> Dictionary:
	if not is_instance_valid(app) or str(app.route) != "Bureau": return {}
	var conseil: Dictionary = _semaine.get("conseil", {}) if _semaine.get("conseil") is Dictionary else {}
	var parole := _parole_conseil(conseil)
	if parole.is_empty(): return {}
	var action: Dictionary = (conseil.action as Dictionary).duplicate(true) if conseil.get("action") is Dictionary else {}
	return {"genre": "avis", "titre": "GABI · MON CONSEIL", "texte": parole, "action": action, "categorie": str(conseil.get("categorie", "consigne")), "ton": str(conseil.get("ton", Avis.NEUTRE)), "route": "Bureau"}

## Remplacements dits par la bulle du Bureau (choix de Léo, 02/12/2026) : « sortant → entrant », ceux-là mêmes que
## « Suivre le conseil » applique ; 3 lignes au plus, puis « +N » au bout de la dernière ligne montrée.
const NOMS_MAX := 3

func _remplacements(action: Dictionary) -> Array:
	if str(action.get("type", "")) != "composition" or not action.get("changements") is Array: return []
	return action.changements

## Lignes des noms dans la bulle ouverte, au Bureau seulement. Sur la bulle crème, orange et vert de la charte n'atteignent
## que 1,9:1 : les noms gardent leurs teintes sur une case encre (rayon 6) : sortant 8,2:1, flèche 8,9:1, entrant 8,5:1 ;
## « +N » encre sur pilule papier soutenu. Le corps est ajusté à la largeur de la bulle (`_ajuster_noms`).
func _garnir_noms(action: Dictionary) -> void:
	if str(app.route) != "Bureau": return
	var remplacements := _remplacements(action)
	var montres := mini(remplacements.size(), NOMS_MAX)
	var reste := remplacements.size() - montres
	for i in montres:
		var ligne := HBoxContainer.new()
		ligne.name = "GabiBureauRemplacement%d" % i
		ligne.add_theme_constant_override("separation", 8)
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bulle_noms.add_child(ligne)
		var case_noms := PanelContainer.new()
		case_noms.name = "GabiBureauNomsCase%d" % i
		case_noms.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fond_case := StyleBoxFlat.new()
		fond_case.bg_color = Charte.ENCRE
		fond_case.set_corner_radius_all(6)
		fond_case.anti_aliasing = true
		fond_case.set_content_margin_all(2)
		fond_case.set_content_margin(SIDE_LEFT, 8)
		fond_case.set_content_margin(SIDE_RIGHT, 8)
		case_noms.add_theme_stylebox_override("panel", fond_case)
		ligne.add_child(case_noms)
		var noms := HBoxContainer.new()
		noms.add_theme_constant_override("separation", 0)
		noms.mouse_filter = Control.MOUSE_FILTER_IGNORE
		case_noms.add_child(noms)
		var sortant := str(Avis._nom(Avis.joueur(app.model, str(remplacements[i].get("sortant", "")))))
		var entrant := str(Avis._nom(Avis.joueur(app.model, str(remplacements[i].get("playerId", "")))))
		for morceau: Array in [[sortant, R.ORANGE], ["  →  ", Charte.IVOIRE_2], [entrant, R.VERT]]:
			var label := Label.new()
			label.text = str(morceau[0])
			label.add_theme_font_override("font", C.BOLD)
			label.add_theme_color_override("font_color", morceau[1])
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			noms.add_child(label)
		if reste > 0 and i == montres - 1:
			var plus := Label.new()
			plus.name = "GabiBureauNomsPlus"
			plus.text = "+%d" % reste
			plus.add_theme_font_override("font", C.BOLD)
			plus.add_theme_color_override("font_color", Charte.ENCRE)
			var pilule := _pilule(Charte.PAPIER_SURVOL)
			pilule.set_content_margin(SIDE_LEFT, 6); pilule.set_content_margin(SIDE_RIGHT, 6)
			plus.add_theme_stylebox_override("normal", pilule)
			plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ligne.add_child(plus)

## Ce que Gabi dit dans sa bulle du Bureau : le détail de l'action proposée, sinon le texte du conseil ; vide sans conseil.
## Un conseil qui ouvre un écran dit sa phrase (son détail, « Ouvrir l'effectif », n'est que l'étiquette du bouton).
func _parole_conseil(conseil: Dictionary) -> String:
	if conseil.is_empty(): return ""
	var action: Dictionary = conseil.get("action", {}) if conseil.get("action") is Dictionary else {}
	var parole := str(action.get("detail", "")).strip_edges() if str(action.get("type", "")) != "ecran" else ""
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
	var boutons_w := 300.0 + 124.0 + 24.0
	var libelle := "PREMIERS PAS · %d SUR %d" % [PremiersPas.faits(liste), liste.size()]
	_ligne_carnet(carte, pad, 18.0 if rect.size.y >= 90.0 else 5.0, rect.size.x - pad * 2 - 34 - boutons_w - 16, libelle, str(objectif.titre), "check", C.MINT, "GabiPremiersPas")
	var action: Dictionary = objectif.action
	var bouton_h := minf(rect.size.y - 6.0, C.reach(42.0))  # cible d'au moins 24 px réels, même en petite fenêtre
	var bouton := D.button(carte, Rect2(rect.size.x - pad - 124 - 24 - 300, (rect.size.y - bouton_h) / 2, 300, bouton_h), str(objectif.libelle), func(): _suivre_premier_pas(action), false, "arrow", true, ACCENT, "GabiPremiersPasAction")
	bouton.tooltip_text = str(objectif.titre)
	bouton.disabled = app.waiting or not app._live().is_empty()
	var masquer := D.button(carte, Rect2(rect.size.x - pad - 124, (rect.size.y - bouton_h) / 2, 124, bouton_h), "Masquer", func():
		PremiersPas.masquer(profile)
		app.call_deferred("_render"), false, "", true, ACCENT, "GabiPremiersPasMasquer")
	masquer.tooltip_text = "Ne plus afficher les premiers pas"
	# Posés hors de l'arbre, les boutons gardent un minimum trop haut (police par défaut) qui force leur taille ;
	# une fois dans l'arbre le minimum retombe : on repose la hauteur voulue pour qu'ils restent dans le bandeau.
	for pose: Button in [bouton, masquer]:
		pose.set_deferred("size", Vector2(pose.size.x, bouton_h * C.density))
	return rect.size.y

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
