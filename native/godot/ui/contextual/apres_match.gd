extends "res://ui/contextual/apres_match_finisseurs.gd"
## Après-match (design/ux/15-apres-match.md ; choix de Léo du 19/11/2026 : « verdict en tête » avec le classement
## complet de la division). Posé par la vue du direct (live_view.gd) une fois tout le match montré et avant la
## validation du résultat : bandeau vestiaire, pastille V/N/D en pilule et score, les trois raisons du « Pourquoi » avec
## leur levier, fil du score, Gabi ; à droite le classement complet après la journée (zones réelles du championnat),
## ta place, les autres matchs de la journée et le seul aplat doré de l’écran, « Valider le résultat ».
## Tout ce qui ressemble à un lien ouvre un écran du jeu par `director.consulter(cible)` (match_immersed laisse alors
## naviguer ; « Continuer » de la coque ou Espace ramène ici). Aucune donnée inventée : une donnée absente est omise.
## Données : `live.direct` (pourquoi, hommeDuMatch, marques, notes, journee, statsRows, camp) et le modèle.
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← classement ← finisseurs ← apres_match.gd.

func _ready() -> void:
	name = "ApresMatch"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(func(): _cle = ""; _reconstruire())

func update_frame(value: Dictionary) -> void:
	model = value
	_reconstruire()

func _reconstruire() -> void:
	if not is_inside_tree(): return
	var vue := get_viewport_rect().size
	_e = clampf(minf(vue.x / 1920.0, vue.y / 1080.0), 0.5, 2.0)
	var cle := JSON.stringify([vue, detail, _live().get("score"), _live().get("finished"), _direct().get("pourquoi"), _direct().get("hommeDuMatch"), _direct().get("marques"),
		_journee(), _direct().get("notes"), _direct().get("statsRows"), _live().get("events", []).size(), _fixture().get("label"), phrase_gabi(), bilan_touche(),
		page_finisseurs, [] if _entres().is_empty() else [_finisseurs().get("entres"), _finisseurs().get("bilan"), _live().get("lineup"), _live().get("reserves"), _live().get("numeros")]])
	if cle == _cle: return
	_cle = cle
	_indexer_clubs()
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	bouton_valider = null
	_ta_place = null
	_fil_cadre = null
	_fil_flux = null
	_fil_court = false
	_autres = null
	_droite = null
	_gauche = null
	if _entres().is_empty(): page_finisseurs = false
	# Anthracite satiné, comme toutes les fenêtres du match 2D (accord de Léo via le directeur, 30/11).
	var fond := ColorRect.new()
	fond.color = MenuJoueur.PAL.fond
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	MenuJoueur.fond_plein(fond)
	if page_finisseurs:
		_page_des_finisseurs(self)
		_finir_construction()
		return
	var colonne := _v(16)
	colonne.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(colonne)
	colonne.add_child(_bandeau())
	var marge := MarginContainer.new()
	for bord: String in ["left", "right"]: marge.add_theme_constant_override("margin_" + bord, _d(24))
	marge.add_theme_constant_override("margin_bottom", _d(40))
	marge.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(marge)
	var corps := _h(24)
	marge.add_child(corps)
	var gauche := _v(12)
	gauche.name = "ApresMatchGauche"
	_gauche = gauche
	C.fill(gauche, true, 1116)
	corps.add_child(gauche)
	_droite = _v(10 if _e >= 0.8 else 5)
	_droite.name = "ApresMatchDroite"
	C.fill(_droite, true, 732)
	corps.add_child(_droite)
	if detail: _sous_page(gauche)
	else:
		_pourquoi(gauche)
		var vide := Control.new()
		vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gauche.add_child(vide)
		_fil_du_score(gauche)
		var vide_bas := Control.new()
		vide_bas.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vide_bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gauche.add_child(vide_bas)
		_gabi(gauche)
	_colonne_classement(_droite)
	_finir_construction()
	_ajuster.call_deferred()
	_focus_valider.call_deferred()

## Raisons d'indisponibilité sur les liens et état des commandes, quelle que soit la page construite.
func _finir_construction() -> void:
	for b: Node in find_children("*", "BaseButton", true, false):
		if b.has_meta("indisponible") and not (b as Control).tooltip_text.begins_with(str(b.get_meta("indisponible"))): _aide(b, (b as Control).tooltip_text)
	if is_instance_valid(director) and director.has_method("_refresh_controls"): director._refresh_controls()

func _focus_valider() -> void:
	if is_instance_valid(bouton_valider) and bouton_valider.is_inside_tree() and bouton_valider.is_visible_in_tree(): bouton_valider.grab_focus()

## Attend l'image suivante ; faux si l'écran a quitté l'arbre entre-temps (validé très vite, ou fermé par un test) :
## `get_tree()` est alors nul et l'ajustement doit s'arrêter là.
func _image_suivante() -> bool:
	if not is_inside_tree(): return false
	await get_tree().process_frame
	return is_inside_tree()

## La colonne de droite tient dans l'écran : « Ta place » passe sur une ligne, puis les autres matchs en sigles.
## Rien n'est retiré.
func _ajuster() -> void:
	if not is_inside_tree(): return
	if not await _image_suivante(): return
	if not is_instance_valid(_droite) or not _droite.is_inside_tree(): return
	var dispo := get_viewport_rect().size.y - _droite.get_global_rect().position.y - float(_d(40))
	if dispo <= 0: return
	if is_instance_valid(_ta_place) and not bool(_ta_place.get_meta("condense", false)) and _droite.get_combined_minimum_size().y > dispo + 1.0:
		_remplacer(_ta_place, _place(_classement(), true))
		if not await _image_suivante(): return
		if not is_instance_valid(_droite): return
	if is_instance_valid(_autres) and not bool(_autres.get_meta("sigles", false)) and _droite.get_combined_minimum_size().y > dispo + 1.0:
		_remplacer(_autres, _autres_matchs(true))
		if not await _image_suivante(): return
	# Dernier recours (petites hauteurs) : la colonne de gauche a de la place libre, les autres matchs y passent ; le bouton doré
	# garde ainsi sa marge basse. Rien n'est retiré.
	if not detail and is_instance_valid(_droite) and is_instance_valid(_gauche) and is_instance_valid(_autres) and _autres.get_parent() == _droite and _droite.get_combined_minimum_size().y > dispo + 1.0:
		var besoin := _autres.get_combined_minimum_size().y + float(_d(12))
		if _gauche.get_combined_minimum_size().y + besoin <= dispo:
			_droite.remove_child(_autres)
			_gauche.add_child(_autres)
			_gauche.move_child(_autres, maxi(0, _gauche.get_child_count() - 3))
			if is_instance_valid(director) and director.has_method("_refresh_controls"): director._refresh_controls()
	# Toujours trop haut : la légende des zones s'efface (chaque ligne garde son symbole, le nom de la zone reste en infobulle).
	if not await _image_suivante(): return
	var legende := find_child("ApresMatchLegende", true, false) as Control
	if legende != null and is_instance_valid(_droite) and _droite.get_combined_minimum_size().y > dispo + 1.0: legende.visible = false
	await _ajuster_gauche(dispo)

## Colonne de gauche trop haute (match chargé : trois raisons, fil du score de seize lignes) : le fil écrit ses natures en
## court, puis, si cela ne suffit pas, défile dans la place qui reste. Le bouton doré et Gabi restent entiers dans l'écran.
func _ajuster_gauche(dispo: float) -> void:
	if detail or not is_instance_valid(_gauche) or not is_instance_valid(_fil_cadre): return
	var exces := _gauche.get_combined_minimum_size().y - dispo
	if exces > 1.0 and not _fil_court:
		_fil_court = true
		var index := _fil_cadre.get_index()
		_gauche.remove_child(_fil_cadre)
		_fil_cadre.queue_free()
		_fil_du_score(_gauche)
		_gauche.move_child(_fil_cadre, index)
		if not await _image_suivante(): return
		if not is_instance_valid(_gauche) or not is_instance_valid(_fil_flux): return
		exces = _gauche.get_combined_minimum_size().y - dispo
	if exces <= 1.0 or not is_instance_valid(_fil_flux) or _fil_flux.get_parent() is ScrollContainer: return
	var haut := _fil_flux.get_combined_minimum_size().y
	var defile := ScrollContainer.new()
	defile.name = "ApresMatchFilDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cible := maxf(float(_d(56)), haut - exces - 2.0)
	defile.custom_minimum_size.y = cible
	var parent := _fil_flux.get_parent()
	var place := _fil_flux.get_index()
	parent.remove_child(_fil_flux)
	_fil_flux.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(_fil_flux)
	parent.add_child(defile)
	parent.move_child(defile, place)
	# La zone se cale sur un nombre entier de rangées (jamais une rangée coupée à mi-hauteur en bas) : on mesure les rangées
	# une fois la largeur définitive (la barre de défilement la réduit un peu).
	if not await _image_suivante(): return
	if not await _image_suivante(): return
	_caler_defile(defile, cible)
	if is_instance_valid(director) and director.has_method("_refresh_controls"): director._refresh_controls()

## Hauteur de la zone de défilement du fil : le bas de la dernière rangée entière qui tient dans `cible` (au moins la première).
func _caler_defile(defile: ScrollContainer, cible: float) -> void:
	if not is_instance_valid(defile) or not is_instance_valid(_fil_flux): return
	var bas := {}
	for enfant: Node in _fil_flux.get_children():
		var c := enfant as Control
		if c == null or not c.visible: continue
		var cle := roundi(c.position.y)
		bas[cle] = maxf(float(bas.get(cle, 0.0)), c.position.y + c.size.y)
	var tops: Array = bas.keys()
	tops.sort()
	var choisi := -1.0
	for t: Variant in tops:
		if float(bas[t]) <= cible + 0.5: choisi = float(bas[t])
	if choisi < 0.0 and not tops.is_empty(): choisi = float(bas[tops[0]])
	if choisi > 0.0: defile.custom_minimum_size.y = choisi

func _remplacer(ancien: Control, nouveau: Control) -> void:
	if not is_instance_valid(ancien) or nouveau == null: return
	var parent := ancien.get_parent()
	var index := ancien.get_index()
	parent.remove_child(ancien)
	ancien.queue_free()
	parent.add_child(nouveau)
	parent.move_child(nouveau, index)
	if ancien == _ta_place: _ta_place = nouveau
	elif ancien == _autres: _autres = nouveau
	if is_instance_valid(director) and director.has_method("_refresh_controls"): director._refresh_controls()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	var avant := clavier
	if event is InputEventKey and event.pressed: clavier = true
	elif event is InputEventMouseButton and event.pressed: clavier = false
	if avant != clavier: _maj_focus_clavier()
	# Mini-fiche d'un adversaire inconnu du jeu : Échap ou un clic ailleurs que sur son nom la range.
	var fiche := get_node_or_null("MiniFicheAdverse") as Control
	if fiche == null: return
	var ancre := fiche.get_meta("ancre", null) as Control
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		cacher_fiche_adverse()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not (is_instance_valid(ancre) and ancre.get_global_rect().has_point((event as InputEventMouseButton).global_position)):
		cacher_fiche_adverse()
