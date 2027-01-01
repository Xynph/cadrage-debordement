extends "res://ui/contextual/apres_match_finisseurs.gd"
## Après-match « Bilan en chiffres » (choix de Léo du 08/12/2026 : « C mais avec grand bandeau du score du B » ;
## maquettes captures/revue-nuit-20261208/maquettes/apres-match/). Posé par la vue du direct (live_view.gd) une fois
## tout le match montré et avant la validation du résultat : grand bandeau du score ; à gauche sept grandes barres
## comparées (chaque statistique à levier porte son bouton) et le fil du score en escalier ; à droite les 3 meilleurs et
## les 3 moins bons, le chantier de Gabi en une puce, le classement avec ▲▼, les autres matchs et le seul aplat doré de
## l'écran, « Valider le résultat » (Espace). Tout ce qui ressemble à un lien ouvre un écran du jeu par
## `director.consulter(cible)` (« Continuer » de la coque ou Espace ramène ici). Aucune donnée inventée.
## Données : `live.direct` (statsRows, marques, notes, pourquoi, hommeDuMatch, journee, camp) et le modèle.
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← bilan ← classement ← finisseurs ← apres_match.gd.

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
	var cle := JSON.stringify([vue, detail, _live().get("score"), _live().get("finished"), _live().get("decision"), _direct().get("pourquoi"), _direct().get("recit"), _direct().get("hommeDuMatch"), _direct().get("marques"),
		_journee(), _direct().get("notes"), _direct().get("statsRows"), _live().get("statsRows"), _live().get("events", []).size(), _fixture().get("label"), _fixture().get("phase"), phrase_gabi(), bilan_touche(),
		page_finisseurs, [] if _entres().is_empty() else [_finisseurs().get("entres"), _finisseurs().get("bilan"), _live().get("lineup"), _live().get("reserves"), _live().get("numeros")]])
	if cle == _cle: return
	_cle = cle
	_indexer_clubs()
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	bouton_valider = null
	_tableau_cadre = null
	_fil_cadre = null
	_autres = null
	_cibles_posees = []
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
	fond.add_child(_lueur_issue())
	if page_finisseurs:
		_page_des_finisseurs(self)
		_finir_construction()
		return
	var marge := MarginContainer.new()
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for bord: Array in [["left", 24], ["right", 24], ["top", 16], ["bottom", 24]]: marge.add_theme_constant_override("margin_" + str(bord[0]), _d(bord[1]))
	add_child(marge)
	var colonne := _v(16)
	marge.add_child(colonne)
	colonne.add_child(_tete())
	var corps := _h(24)
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(corps)
	var gauche := _v(16)
	gauche.name = "ApresMatchGauche"
	_gauche = gauche
	C.fill(gauche, true, 1112)
	corps.add_child(gauche)
	_droite = _v(10 if _e >= 0.8 else 8)
	_droite.name = "ApresMatchDroite"
	C.fill(_droite, true, 736)
	corps.add_child(_droite)
	if detail: _sous_page(gauche)
	else:
		_bilan_chiffres(gauche)
		_fil_du_score(gauche)
		if _fil_cadre == null:
			var vide := Control.new()
			vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
			vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gauche.add_child(vide)
	_notes(_droite)
	_gabi(_droite)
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

## Hauteur disponible sous le haut d'une colonne (marge basse de l'écran déduite).
func _dispo(colonne: Control) -> float:
	return get_viewport_rect().size.y - colonne.get_global_rect().position.y - float(_d(24))

## Page sans défilement : la colonne de droite tient dans l'écran (la légende des zones s'efface, puis le classement se
## resserre autour de notre place, le classement complet restant à un clic) ; à gauche, le fil du score cède sa hauteur.
## Aucune action ne disparaît.
func _ajuster() -> void:
	if not is_inside_tree(): return
	if not await _image_suivante(): return
	if not is_instance_valid(_droite) or not _droite.is_inside_tree(): return
	var dispo := _dispo(_droite)
	if dispo <= 0: return
	var legende := find_child("ApresMatchLegende", true, false) as Control
	if legende != null and _droite.get_combined_minimum_size().y > dispo + 1.0:
		legende.visible = false
		if not await _image_suivante(): return
		if not is_instance_valid(_droite): return
	if is_instance_valid(_tableau_cadre) and not bool(_tableau_cadre.get_meta("resserre", false)) and _droite.get_combined_minimum_size().y > dispo + 1.0:
		var nouveau := _tableau(true)
		var index := _tableau_cadre.get_index()
		_droite.remove_child(_tableau_cadre)
		_tableau_cadre.queue_free()
		_droite.add_child(nouveau)
		_droite.move_child(nouveau, index)
		_tableau_cadre = nouveau
		var leg := nouveau.find_child("ApresMatchLegende", true, false) as Control
		if leg != null: leg.visible = false
		if not await _image_suivante(): return
		if not is_instance_valid(_droite): return
		# Toujours trop haut : la légende revient si la place le permet (elle était cachée par prudence).
		if leg != null and is_instance_valid(leg) and _droite.get_combined_minimum_size().y + leg.get_combined_minimum_size().y <= dispo: leg.visible = true
	if is_instance_valid(_gauche) and is_instance_valid(_fil_cadre) and _gauche.get_combined_minimum_size().y > _dispo(_gauche) + 1.0:
		var courbe := _fil_cadre.find_child("ApresMatchFilCourbe", true, false) as Control
		if courbe != null: courbe.custom_minimum_size.y = float(_d(90))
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
