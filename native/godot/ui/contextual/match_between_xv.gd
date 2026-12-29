extends "res://ui/contextual/match_between_journee.gd"
const Pastilles = preload("res://ui/contextual/match_banc_pastilles.gd")
## Mon XV, banc et changements de l'écran intermédiaire du match.

## Colonne de gauche (Gabi, événements, enjeu, bonus, banc), option B choisie par Léo le 02/12/2026 : le banc garde
## TOUJOURS la hauteur de ses 8 lignes, sans défiler. Disposition F (Léo, 29/12/2026) : un XV sur terrain gris de chaque côté,
## sous l'un Gabi et le bonus, sous l'autre le banc ; Gabi cède d'abord quand la place manque. Mesuré sur le cadre de la page : la barre de Mon XV reste dans l'écran (relevés du 26/11 et du 02/12).
var _manque_place := 0
var _recalages := 0
## Page restée à une ancienne hauteur alors que son contenu tient de nouveau (fenêtre réduite pendant que Gabi parlait) : elle est
## reposée à l'image suivante. Deux essais au plus tant qu'elle ne tient pas : jamais de reconstruction en boucle.
func _reprendre_page(h_page: float) -> void:
	if _page_fm.size.y <= h_page + 1.0:
		_recalages = 0
		return
	if _recalages >= 2 or _page_fm.get_combined_minimum_size().y > h_page + 1.0: return
	_recalages += 1
	call("_demander_recalage")

func _tenir_gauche() -> void:
	if not is_instance_valid(_colonne_gauche) or not is_instance_valid(_page_fm) or not is_instance_valid(_defile_ev): return
	var avec_banc := is_instance_valid(_defile_banc) and is_instance_valid(zone_banc)
	var h_banc := ceilf(zone_banc.get_combined_minimum_size().y) if avec_banc else 0.0
	# Hauteur offerte par le cadre, pas celle de la page : une page trop pleine grandit au-delà de son cadre, et sa
	# propre taille ne disait plus qu'il fallait céder.
	var cadre := _page_fm.get_parent() as Control
	var h_page := cadre.size.y - _page_fm.offset_top + _page_fm.offset_bottom if cadre != null else _page_fm.size.y
	if h_page <= 0.0:
		if avec_banc and not is_equal_approx(_defile_banc.custom_minimum_size.y, h_banc): _defile_banc.custom_minimum_size.y = h_banc
		return
	var grille := _colonne_gauche.get_parent() as Control
	var ecart := float(_page_fm.get_theme_constant("separation"))
	var autres := 0.0
	var rangs := 0
	for e: Node in _page_fm.get_children():
		var c := e as Control
		if c == null or not c.visible or c.top_level: continue
		rangs += 1
		if c != grille: autres += c.get_combined_minimum_size().y
	var dispo_grille := h_page - autres - ecart * maxf(0.0, rangs - 1)
	var tuile_xv := _xv_de_gauche()
	if is_instance_valid(arret) and not _arret.is_empty() and arret.visible:
		if avec_banc:
			_defile_banc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
			if not is_equal_approx(_defile_banc.custom_minimum_size.y, h_banc): _defile_banc.custom_minimum_size.y = h_banc
		_tenir_arret(dispo_grille, cadre.size.x if cadre != null else _page_fm.size.x)
		# Le XV reste au-dessus de l'arrêt tant qu'il se lit ; sinon (petite fenêtre) il revient après la décision.
		if tuile_xv != null:
			var tient := dispo_grille - _hauteur_gauche() - float(_colonne_gauche.get_theme_constant("separation")) >= _xv_lisible(tuile_xv) - 0.5
			if tuile_xv.visible != tient: tuile_xv.visible = tient
		return
	if tuile_xv != null and not tuile_xv.visible: tuile_xv.visible = true
	_reprendre_page(h_page)
	_arret_mesure = ""
	if _arret_resserre: _resserrer_arret(false)
	# Hors arrêt, la colonne n'a plus de panneau de chiffres (le récap est au centre) ; réglages et délégation y reviennent.
	if is_instance_valid(colonne_droite) and colonne_droite.get_parent() == _colonne_gauche: colonne_droite.visible = not (is_instance_valid(panneau_chiffres) and panneau_chiffres.visible)
	_partager_colonne(dispo_grille, tuile_xv)
	_tenir_banc(dispo_grille, h_banc, avec_banc)
	_tenir_classement(dispo_grille)

## Le XV de la colonne de Gabi (l'adversaire).
func _xv_de_gauche() -> Control:
	var tuile := _colonne_gauche.get_child(0) as Control
	return tuile if tuile != null and str(tuile.name).begins_with("MatchBetweenLineup") else null

## Hauteur sous laquelle les noms et les notes d'un XV se toucheraient.
func _xv_lisible(tuile_xv: Control) -> float: return 6.0 * RANGEE_XV_MIN + 2.0 + tuile_xv.get_combined_minimum_size().y

## Un XV sur terrain gris, Gabi et le bonus dans la même colonne : quand la place manque, les bulles de Gabi cèdent (une ligne
## par conseil, puis un seul conseil), puis sa carte ; le XV reste lisible, noms et notes séparés. Calculé sur la carte de
## Gabi telle qu'elle serait montrée : aucune oscillation.
func _partager_colonne(dispo: float, tuile_xv: Control) -> void:
	if tuile_xv == null: return
	var ecart := float(_colonne_gauche.get_theme_constant("separation"))
	var sous := 0.0
	for e: Node in _colonne_gauche.get_children():
		var c := e as Control
		if c == null or c == tuile_xv or c == adjoint_cadre or not c.visible: continue
		sous += c.get_combined_minimum_size().y + ecart
	var gabi := adjoint_cadre.get_combined_minimum_size().y + ecart if _gabi_voulu else 0.0
	var reste := dispo - sous - gabi
	var lisible := minf(dispo * PART_XV, _xv_lisible(tuile_xv))
	var bulles := get_node_or_null(BullesAdjoint.NOM)
	# Deux images de suite : une bulle tout juste posée annonce d'abord une hauteur trop grande.
	# D'abord une ligne par conseil dès que le XV perd sa hauteur visée ; un seul conseil quand il ne se lirait plus.
	if _gabi_voulu and reste < (dispo * PART_XV if bulles != null and bulles.niveau < 1 else lisible) - 0.5:
		_manque_place += 1
		if _manque_place < 3:
			_demander_tenue()
			return
		_manque_place = 0
		if bulles != null and bulles.serrer():
			_demander_tenue()
			return
	else: _manque_place = 0
	_gabi_cede = _gabi_voulu and reste < lisible - 0.5
	var montrer := _gabi_voulu and not _gabi_cede
	if adjoint_cadre.visible != montrer: adjoint_cadre.visible = montrer
	if _gabi_cede and _relances_gabi > 0:
		_relances_gabi -= 1
		_demander_tenue()

## Le banc garde la hauteur de ses 8 lignes, sans défiler ; au-dessus, le second XV a la hauteur du premier.
func _tenir_banc(dispo: float, h_banc: float, avec_banc: bool) -> void:
	if not avec_banc: return
	_defile_banc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	if not is_equal_approx(_defile_banc.custom_minimum_size.y, h_banc): _defile_banc.custom_minimum_size.y = h_banc
	if not is_instance_valid(_colonne_banc) or not _colonne_banc.is_ancestor_of(_defile_banc): return
	var tuile := _colonne_banc.get_child(0) as Control
	if tuile == null or not str(tuile.name).begins_with("MatchBetweenLineup"): return
	var h := 0.0
	var ecart := float(_colonne_gauche.get_theme_constant("separation"))
	h = dispo
	for e: Node in _colonne_gauche.get_children():
		var c := e as Control
		if c != null and c.visible and not str(c.name).begins_with("MatchBetweenLineup"): h -= c.get_combined_minimum_size().y + ecart
	h = floorf(minf(h, dispo - float(_colonne_banc.get_theme_constant("separation")) - banc_cadre.get_combined_minimum_size().y))
	tuile.size_flags_vertical = Control.SIZE_FILL
	if h > 0.0 and not is_equal_approx(tuile.custom_minimum_size.y, h): tuile.custom_minimum_size.y = h

## Le classement passe sur deux colonnes quand une seule ne tient plus sous le récap (jamais de défilement).
func _tenir_classement(dispo: float) -> void:
	if _compact() or not is_instance_valid(coque_onglets) or vue_c != null or not classement_lignes.is_visible_in_tree() or classement_lignes.get_child_count() == 0: return
	var centre := find_child("MatchBetweenCentre", true, false) as Control
	var place := dispo
	for e: Node in centre.get_children():
		var c := e as Control
		if c == null or not c.visible or c.is_ancestor_of(coque_onglets): continue
		place -= c.get_combined_minimum_size().y + float(centre.get_theme_constant("separation"))
	var sep := float(classement_lignes.get_theme_constant("v_separation"))
	var ligne := (classement_lignes.get_child(0) as Control).get_combined_minimum_size().y
	# Mesuré pour UNE colonne quelle que soit la forme montrée (légende comprise) : le choix ne dépend pas de lui-même.
	var autour := coque_onglets.get_combined_minimum_size().y - classement_lignes.get_combined_minimum_size().y - classement_legende.get_combined_minimum_size().y + _hauteur_legende(px(520 - 40))
	var n := _classement_montre.size()
	var double := autour + n * ligne > place + 0.5
	# Une colonne : les lignes se resserrent avant de passer à deux.
	var voulu := float(px(2)) if double else clampf(floorf((place - autour - n * ligne) / maxf(1.0, n - 1.0)), 0.0, px(2))
	if not is_equal_approx(sep, voulu): classement_lignes.add_theme_constant_override("v_separation", int(voulu))
	if double == _classement_double: return
	if Engine.get_process_frames() < _classement_image + 2:
		_demander_tenue()
		return
	_classement_image = Engine.get_process_frames()
	# Après la mise en page en cours (cette mesure part aussi d'un changement de taille) : jamais de reconstruction dedans.
	_refaire_classement.call_deferred(double)

## Hauteur de la légende des zones dans cette largeur (elle passe à la ligne).
func _hauteur_legende(largeur: float) -> float:
	var ecart := float(classement_legende.get_theme_constant("h_separation"))
	var x := 0.0
	var h := 0.0
	var rangs := 1
	for e: Node in classement_legende.get_children():
		var taille := (e as Control).get_combined_minimum_size()
		h = maxf(h, taille.y)
		if x > 0.0 and x + taille.x > largeur:
			rangs += 1
			x = 0.0
		x += taille.x + ecart
	return rangs * h + (rangs - 1) * float(classement_legende.get_theme_constant("v_separation"))

func _refaire_classement(double: bool) -> void:
	if double == _classement_double or _classement_montre.is_empty() or not is_instance_valid(classement_lignes): return
	_regler_colonnes_classement(double)
	_remplir_classement(_classement_montre, _classement_teintes)
	_demander_tenue()

## Panneau d'arrêt ordinaire ou resserré (marges, titre, lignes de choix, phrases d'accompagnement) : la forme resserrée
## ne garde que l'événement, les joueurs proposés (puis le seul retenu, le choix fait) et les deux actions, sur une ligne.
func _resserrer_arret(serre: bool) -> void:
	if not is_instance_valid(arret) or not is_instance_valid(arret_titre): return
	_arret_resserre = serre
	var colonne := arret_titre.get_parent().get_parent() as VBoxContainer
	var bord := colonne.get_parent() as MarginContainer
	for cote: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]: bord.add_theme_constant_override(cote, px(10 if serre else 20))
	colonne.add_theme_constant_override("separation", px(4 if serre else 12))
	arret_titre.add_theme_font_size_override("font_size", fpx(22 if serre else 30))
	arret_sous_titre.visible = not serre and arret_options.visible
	var attente := _choix_en_attente()
	arret_aide.visible = not serre and attente
	# Choix à faire : la coche et « Valider le choix » disent déjà qui le staff propose ; l'événement seul reste écrit.
	arret_texte.max_lines_visible = -1
	if serre and attente and _largeur_arret() > 0.0:
		arret_texte.max_lines_visible = _lignes_texte(arret_texte, str(_arret.get("texte", "")), _largeur_arret())
	var actions := colonne.find_child("MatchBetweenStopActions", true, false) as HBoxContainer
	(actions.find_child("MatchBetweenStopKey", true, false) as Control).visible = not serre
	actions.add_theme_constant_override("separation", px(8 if serre else 16))
	var vers_equipe := arret.find_child("MatchBetweenStopTeam", true, false) as Control
	var place: Node = actions if serre else colonne
	if vers_equipe.get_parent() != place:
		var avait_focus := vers_equipe.has_focus()
		vers_equipe.reparent(place, false)
		if avait_focus: vers_equipe.grab_focus()
	for bouton: Node in arret_options.get_children():
		var option := bouton as Button
		if option == null: continue
		option.custom_minimum_size.y = maxi(24, px(34)) if serre else maxi(26, px(46))
		option.visible = not serre or attente or option.has_meta("retenue")
		for etat_bouton: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := option.get_theme_stylebox(etat_bouton) as StyleBoxFlat
			if style != null:
				style.content_margin_top = px(1 if serre else 6)
				style.content_margin_bottom = style.content_margin_top

## Largeur des phrases du panneau d'arrêt, d'après la colonne (celle du panneau tout juste montré n'est pas à jour).
func _largeur_arret() -> float:
	var bord := arret_titre.get_parent().get_parent().get_parent() as MarginContainer
	var style := (bord.get_parent() as PanelContainer).get_theme_stylebox("panel")
	return _colonne_gauche.size.x - style.get_minimum_size().x - bord.get_theme_constant("margin_left") - bord.get_theme_constant("margin_right")

func _lignes_texte(etiquette: Label, texte: String, largeur: float) -> int:
	var police := etiquette.get_theme_font("font")
	var corps := etiquette.get_theme_font_size("font_size")
	return maxi(1, roundi(police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, largeur, corps).y / police.get_height(corps)))

func _hauteur_phrase(etiquette: Label, largeur: float) -> float:
	var lignes := _lignes_texte(etiquette, etiquette.text, largeur)
	if etiquette.max_lines_visible > 0: lignes = mini(lignes, etiquette.max_lines_visible)
	return ceilf(lignes * etiquette.get_theme_font("font").get_height(etiquette.get_theme_font_size("font_size")) + (lignes - 1) * etiquette.get_theme_constant("line_spacing"))

## Hauteur de la colonne de gauche. Une phrase qui vient d'apparaître garde sa largeur d'avant et annonce une hauteur
## démesurée (le panneau se resserrait alors même avec de la place) : l'excédent est retiré, sans toucher à la mise en page.
func _hauteur_gauche() -> float:
	var hauteur := _colonne_gauche.get_combined_minimum_size().y
	# Le XV au-dessus se compte à part : il ne reste que si la décision lui laisse la place.
	var tuile_xv := _xv_de_gauche()
	if tuile_xv != null and tuile_xv.visible: hauteur -= tuile_xv.get_combined_minimum_size().y + float(_colonne_gauche.get_theme_constant("separation"))
	var largeur := _largeur_arret()
	if largeur < 1.0: return hauteur
	hauteur -= maxf(0.0, arret_texte.get_combined_minimum_size().y - _hauteur_phrase(arret_texte, largeur))
	if not arret_aide.visible: return hauteur
	var actions := arret_aide.get_parent() as HBoxContainer
	var voisins := 0.0
	for voisin: Node in actions.get_children():
		var c := voisin as Control
		if c == null or c == arret_aide or not c.visible: continue
		largeur -= c.get_combined_minimum_size().x + actions.get_theme_constant("separation")
		voisins = maxf(voisins, c.get_combined_minimum_size().y)
	return hauteur - maxf(0.0, actions.get_combined_minimum_size().y - maxf(voisins, _hauteur_phrase(arret_aide, maxf(1.0, largeur))))

## Arrêt sur incident (blessure, carton ; Léo, 10/12/2026) : la décision, le bonus et le banc passent avant Gabi. Sa
## carte cède dès que la colonne manque de hauteur ou la page de largeur ; le banc et la tuile du bonus restent entiers.
## Si la place manque encore (petite fenêtre), le panneau de l'arrêt se resserre. Aucune oscillation.
func _tenir_arret(dispo_grille: float, largeur_cadre: float) -> void:
	if not is_instance_valid(adjoint_cadre): return
	colonne_droite.visible = true
	# Déjà réglé pour cette place et ce contenu : ne pas déplacer les boutons à chaque image.
	if _arret_mesure == _cle_arret(dispo_grille, largeur_cadre): return
	_resserrer_arret(false)
	# Mesuré avec lui, puis masqué s'il le faut : le résultat ne dépend pas de l'état d'avant.
	adjoint_cadre.visible = _gabi_voulu
	var tuile_xv := _xv_de_gauche()
	var h_xv := _xv_lisible(tuile_xv) + float(_colonne_gauche.get_theme_constant("separation")) if tuile_xv != null else 0.0
	_gabi_cede = _gabi_voulu and (_hauteur_gauche() + h_xv > dispo_grille + 0.5 or _page_fm.get_combined_minimum_size().x > largeur_cadre + 0.5)
	adjoint_cadre.visible = _gabi_voulu and not _gabi_cede
	if _hauteur_gauche() > dispo_grille + 0.5: _resserrer_arret(true)
	_arret_mesure = _cle_arret(dispo_grille, largeur_cadre)

func _cle_arret(dispo_grille: float, largeur_cadre: float) -> String:
	return str([roundi(dispo_grille), roundi(largeur_cadre), _colonne_gauche.get_instance_id(), roundi(_colonne_gauche.size.x), roundi(_hauteur_gauche()), str(_arret), _choix_en_attente(), _gabi_voulu, adjoint_cadre.visible])

## Mise en page tardive : la tenue de la colonne se refait à l'image suivante, au plus une fois par image.
func _demander_tenue() -> void:
	if is_inside_tree() and not get_tree().process_frame.is_connected(_tenir_gauche): get_tree().process_frame.connect(_tenir_gauche, CONNECT_ONE_SHOT)

## D3 : carte haute d'un joueur (barre basse de Mon XV) : visage et numéro, nom, énergie (jauge et valeur ou alerte),
## note du match en pastille et plaquages.
func _remplir_carte_haute(case: Button, poste: int, joueur: Dictionary, info: Dictionary) -> Control:
	var condition := float(info.energie)
	var alerte := str(info.alerte)
	var grave := alerte in ["épuisé", "blessé"]
	var colonne := S.G.v(px(3))
	colonne.name = "MatchBetweenCardBody"
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	S.full(colonne)
	colonne.offset_left = px(8)
	colonne.offset_right = -px(8)
	colonne.offset_top = px(6)
	colonne.offset_bottom = -px(6)
	case.add_child(colonne)
	var haut := S.G.h(0)
	haut.alignment = BoxContainer.ALIGNMENT_CENTER
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(haut)
	# Anneau d'énergie autour du visage (couleur de la jauge : vert en forme, orange, rouge).
	haut.add_child(_visage(joueur, px(56), _numero(str(info.id), poste + 1), condition))
	var nom := _nom_joueur(abreger_prenom(str(joueur.get("name", ""))), str(info.id), "", {})
	nom.set_meta("nom_carte", str(joueur.get("name", "")) + "|" + str(info.id))
	nom.custom_minimum_size.y = px(28)
	# Prénom en initiale sur la carte ; le nom complet reste celui du joueur (infobulle, fenêtre, tests).
	for lien_nom: Node in nom.find_children("MatchBetweenPlayerName_*", "Button", true, false): lien_nom.set_meta("nom_complet", str(joueur.get("name", "")))
	colonne.add_child(nom)
	var energie := S.G.h(px(6))
	energie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	energie.custom_minimum_size.y = px(22)
	colonne.add_child(energie)
	if not alerte.is_empty():
		var mot := _texte(alerte.get_slice(",", 0), 17, Charte.PERTE if grave or alerte.begins_with("carton") or alerte == "exclu" else Charte.INTENSIF, false, true)
		mot.name = "MatchBetweenPlayerAlert"
		mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		S.G.fill(mot)
		energie.add_child(mot)
	else:
		var jauge := Jauge.new()
		jauge.valeur = condition
		jauge.vive = true
		jauge.densite = _densite
		jauge.custom_minimum_size = Vector2(px(40), px(16))
		jauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		S.G.fill(jauge)
		energie.add_child(jauge)
	var valeur := _texte(("! " if condition < EPUISE else "") + "%d %%" % roundi(condition), 18, Jauge.teinte_vive(condition), false, true)
	valeur.add_theme_font_override("font", TITRES_EXTRA)
	valeur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	valeur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Petite fenêtre : « carton jaune » prend toute la ligne, l’énergie reste au survol.
	valeur.visible = not (_densite < 0.6 and alerte.begins_with("carton"))
	energie.add_child(valeur)
	var bas := S.G.h(px(6))
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(bas)
	# Petite fenêtre (720p) : textes au plancher de 12 px réels, donc moins d'infos par tuile (nom, énergie, note).
	var serre: bool = _densite < 0.6
	var mot_plaq := _texte("PLAQ.", 17, DOUX, false, true)
	mot_plaq.visible = not serre
	mot_plaq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mot_plaq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bas.add_child(mot_plaq)
	var plaq := _texte(str(int(info.get("plaquages", 0))), 18, IVOIRE, false, true)
	plaq.add_theme_font_override("font", TITRES_EXTRA)
	plaq.visible = not serre
	plaq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.G.fill(plaq)
	bas.add_child(plaq)
	bas.add_child(_pastille_note(float(info.note)))
	if serre: bas.alignment = BoxContainer.ALIGNMENT_CENTER
	# Moral du joueur en direct (moteur : départ = réaction à la causerie, puis les faits du match) : pastille + mot,
	# flèche quand il bouge nettement depuis 5 minutes.
	var moral := moral_joueur(_pilotage, str(info.id))
	var ligne_moral := S.G.h(px(5))
	ligne_moral.name = "MatchBetweenPlayerMorale"
	ligne_moral.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne_moral.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.add_child(ligne_moral)
	var teinte_moral := teinte_moral(str(moral.get("cle", "")))
	var rond := PanelContainer.new()
	rond.add_theme_stylebox_override("panel", _case(teinte_moral, Charte.RAYON_PILULE))
	rond.custom_minimum_size = Vector2(px(12), px(12))
	rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne_moral.add_child(rond)
	var tendance := int(moral.get("tendance", 0))
	var mot_moral := _texte(str(moral.get("label", "")) + (" ▲" if tendance > 0 else (" ▼" if tendance < 0 else "")), 16, teinte_moral, false, true)
	mot_moral.name = "MatchBetweenPlayerMoraleWord"
	mot_moral.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne_moral.add_child(mot_moral)
	ligne_moral.visible = not moral.is_empty() and not serre
	# Ce qui change de minute en minute : mis à jour en place (_maj_valeurs_carte).
	case.set_meta("maj_carte", {"jauge": energie.get_child(0) if alerte.is_empty() else null, "valeur": valeur, "anneau": haut.find_child("MatchBetweenFaceRing", true, false),
		"plaq": plaq, "note": bas.get_child(bas.get_child_count() - 1), "rond": rond, "mot": mot_moral})
	case.set_meta("forme_carte", _forme_carte(poste, joueur, info, moral))
	case.custom_minimum_size = Vector2(px(130), px(172))
	return colonne

## Ce qui oblige à refaire le contenu d'une carte : un autre joueur, numéro, alerte, taille, ou le moral qui apparaît.
func _forme_carte(poste: int, joueur: Dictionary, info: Dictionary, moral: Dictionary) -> String:
	return JSON.stringify([joueur.get("name", ""), str(info.id), _numero(str(info.id), poste + 1), str(info.alerte), _densite, moral.is_empty()])

## Énergie, note, plaquages et moral d'une carte déjà posée (retour testeur du 16/12/2026 : les quinze cartes refaites
## à chaque minute faisaient un à-coup du chrono).
func _maj_valeurs_carte(case: Button, info: Dictionary, moral: Dictionary) -> void:
	var noeuds: Dictionary = case.get_meta("maj_carte")
	var condition := float(info.energie)
	var teinte: Color = Jauge.teinte_vive(condition)
	if noeuds.jauge != null:
		noeuds.jauge.valeur = condition
		noeuds.jauge.queue_redraw()
	var valeur: Label = noeuds.valeur
	valeur.text = ("! " if condition < EPUISE else "") + "%d %%" % roundi(condition)
	valeur.add_theme_color_override("font_color", teinte)
	if noeuds.anneau != null:
		noeuds.anneau.valeur = condition
		noeuds.anneau.couleur = teinte
		noeuds.anneau.queue_redraw()
	(noeuds.plaq as Label).text = str(int(info.get("plaquages", 0)))
	_poser_note(noeuds.note, float(info.note))
	var humeur := teinte_moral(str(moral.get("cle", "")))
	var tendance := int(moral.get("tendance", 0))
	var mot: Label = noeuds.mot
	mot.text = str(moral.get("label", "")) + (" ▲" if tendance > 0 else (" ▼" if tendance < 0 else ""))
	mot.add_theme_color_override("font_color", humeur)
	(noeuds.rond as PanelContainer).add_theme_stylebox_override("panel", _case(humeur, Charte.RAYON_PILULE))

## La zone des tuiles de Mon XV garde la hauteur de ses tuiles (elle ne défile pas) : jamais écrasée par la page.
func _tenir_xv() -> void:
	if is_instance_valid(defile_xv) and is_instance_valid(xv): defile_xv.custom_minimum_size.y = xv.get_combined_minimum_size().y

## Tuile d'un joueur de Mon XV (carte rayon 12) : son visage découpé en rond (D2 : cerclé de l'anneau de son énergie)
## avec son numéro en médaillon ; son nom ; l'énergie (jauge et valeur, ou l'alerte écrite) ; plaquages et note du match
## en pastille. La tuile ouvre l'écran Équipe sur lui, son nom sa petite fenêtre.
func _tuile_joueur(poste: int, joueur: Dictionary, info: Dictionary) -> Button:
	var case := Button.new()
	case.name = "MatchBetweenPlayer%d" % (poste + 1)
	case.flat = false
	case.focus_mode = Control.FOCUS_ALL
	case.set_meta("contextual_enabled", true)
	var id_joueur := str(info.id)
	case.pressed.connect(func(): menu_vers.call(id_joueur, case) if menu_vers.is_valid() else ouvrir_fiche(id_joueur))
	var condition := float(info.energie)
	var alerte := str(info.alerte)
	var grave := alerte in ["épuisé", "blessé"]
	var fond := _case(Charte.VOILE_DORE if grave else RELIEF, Charte.RAYON_CARTE)
	var survol := _case(SURVOL, Charte.RAYON_CARTE)
	var focus := _case(SURVOL, Charte.RAYON_CARTE)
	_anneau(focus)
	for style: StyleBox in [fond, survol, focus]: style.set_content_margin_all(0)
	case.add_theme_stylebox_override("normal", fond)
	case.add_theme_stylebox_override("hover", survol)
	case.add_theme_stylebox_override("pressed", survol)
	case.add_theme_stylebox_override("focus", focus)
	case.add_theme_stylebox_override("disabled", fond)
	case.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	S.G.fill(case)
	case.set_meta("player_id", str(info.id))
	if grave: case.set_meta("signale", true)
	case.tooltip_text = str(info.detail)
	var app_carte: Object = _app()
	if app_carte is Control: CarteSurvol.lier(app_carte, case, str(info.id), "squad", func(): return _direct_carte(str(info.id)))
	_remplir_carte_haute(case, poste, joueur, info)
	# Changement en attente du prochain arrêt de jeu (rôle, consignes, sortie) : pastille dorée discrète.
	var badge: Array = MenuJoueur.texte_badge(_live_courant(), id_joueur)
	# Carte réutilisée tant que le joueur du poste ne change pas (_maj_tuiles_xv).
	case.set_meta("tuile_xv", true)
	case.set_meta("badge", str(badge[0]))
	case.set_meta("cle_carte", JSON.stringify([joueur.get("name", ""), info, _numero(id_joueur, poste + 1), badge, moral_joueur(_pilotage, id_joueur), _densite]))
	if not str(badge[0]).is_empty(): MenuJoueur.badge_attente(case, str(badge[0]), str(badge[1]))
	return case

## Remplacement du prochain arrêt de jeu tout juste fait : carte sortant (rouge) / entrant (vert) sur la phrase de jeu,
## jamais sur le terrain 2D, quand le direct montré (`montre` : composition d'avant la borne) l'a rejoint.
func _montrer_changement(live: Dictionary, direct: Dictionary, montre: Array) -> void:
	var faits: Array = MenuJoueur.arrets(live).get("appliques", []) if MenuJoueur.arrets(live).get("appliques") is Array else []
	var dernier: Dictionary = {}
	for f: Variant in faits:
		if f is Dictionary and str(f.get("type", "")) == "remplacement" and bool(f.get("ok", false)): dernier = f
	if dernier.is_empty():
		_changement_amorce = true
		return
	var n := int(dernier.get("n", -1))
	if _changement_vu < 0 and not _changement_amorce and n >= 0 and int(live.get("minute", 0)) - int(dernier.get("minute", 0)) > 2:
		_changement_vu = n
		return
	if n <= _changement_vu: return
	var slot := int(dernier.get("slot", -1))
	var entre: Variant = montre[slot] if slot >= 0 and slot < montre.size() else null
	if not (entre is Dictionary and str(entre.get("id", "")) == str(dernier.get("inId", ""))): return
	_changement_vu = n
	# Sur la bande de la phrase de jeu (même cachée pendant un temps fort 3D : la carte y reste quelques secondes).
	if not is_instance_valid(phrase_fm): return
	var zone: Control = phrase_fm
	var notes: Dictionary = direct.get("notes", {}) if direct.get("notes") is Dictionary else {}
	var sortant := {"numero": _numero(str(dernier.get("outId", "")), int(dernier.get("slot", 0)) + 1), "nom": "", "note": -1.0, "energie": 100.0}
	var entrant := {"numero": _numero(str(dernier.get("inId", "")), 0), "nom": "", "lettre_poste": {}, "energie": 100.0}
	for j: Variant in (live.get("lineup", []) if live.get("lineup") is Array else []) + (live.get("reserves", []) if live.get("reserves") is Array else []):
		if not j is Dictionary: continue
		if str(j.get("id", "")) == str(dernier.get("outId", "")):
			sortant.nom = str(j.get("name", ""))
			sortant.energie = float(j.get("condition", 100))
			sortant.note = float(W.donnees_joueur(j, notes, {}, {}).note) if notes.has(str(j.id)) else -1.0
		if str(j.get("id", "")) == str(dernier.get("inId", "")):
			entrant.nom = str(j.get("name", ""))
			entrant.energie = float(j.get("condition", 100))
			var complet: Dictionary = Commune.trouver(_app(), str(j.id), "squad").get("joueur", {}) if _app() is Control else {}
			if not complet.is_empty(): entrant.lettre_poste = Notation.lettre_poste(_app().get("model"), complet, int(dernier.get("slot", 0)) + 1, true)
			# Entrant hors de son poste ou qui dépanne : marqueur icône + mot sur la carte (rien s'il est au poste).
			var niveau := Pastilles.niveau_au_poste(_joueur_banc_complet(j), int(dernier.get("slot", 0)) + 1)
			if Pastilles.classe_poste(niveau) in ["depanne", "hors"]: entrant.marqueur = Pastilles.marqueur_poste(niveau, 1.6, true)
	MenuJoueur.carte_changement(zone, sortant, entrant)

## Vues de la colonne Mon XV : « tableau » (Mon XV et le banc) ou « adverse » (le XV adverse).
func choisir_vue_xv(vue: String) -> void:
	vue_xv = "adverse" if vue == "adverse" else "tableau"
	_montrer_vue_xv()
	if not _xv_donnees.is_empty(): _remplir_xv(_xv_donnees[0], _xv_donnees[1])
	_appliquer_blocage()

func _montrer_vue_xv() -> void:
	if not is_instance_valid(titre_xv): return
	titre_xv.text = ("XV adverse" if vue_xv == "adverse" else "Mon XV").to_upper()
	lien_adverse.text = "← Mon XV" if vue_xv == "adverse" else "XV adverse →"
	# Le XV adverse est toujours à l’écran (Léo, 29/12) : le lien ne sert plus qu’à revenir à Mon XV.
	lien_adverse.visible = vue_xv == "adverse"
	# Le tri ne range que Mon XV : grisé (et dit) sur le XV adverse.
	for bouton: Button in entetes_tri:
		bouton.disabled = vue_xv == "adverse"
		if not bouton.has_meta("aide"): bouton.set_meta("aide", bouton.tooltip_text)
		bouton.tooltip_text = "Le tri range Mon XV." if vue_xv == "adverse" else str(bouton.get_meta("aide"))
	if is_instance_valid(zone_banc): zone_banc.visible = vue_xv != "adverse"
	if is_instance_valid(legende_notes): legende_notes.visible = vue_xv != "adverse"

## Joueur d'une pastille du terrain (« camp:poste ») : {nous, poste, id, nom, poste_nom} ; {} s'il est inconnu.
func joueur_de_pastille(cle: String) -> Dictionary:
	if cle.is_empty(): return {}
	var cote := int(cle.get_slice(":", 0))
	var poste := int(cle.get_slice(":", 1))
	var camp := int(_dernier[2].get("camp", -1)) if _dernier.size() > 2 and _dernier[2] is Dictionary else -1
	var nous := cote == (camp if camp in [0, 1] else 0)
	if nous:
		var lineup: Array = _xv_donnees[0] if not _xv_donnees.is_empty() else []
		if poste < lineup.size() and lineup[poste] is Dictionary:
			return {"nous": true, "poste": poste, "id": str(lineup[poste].get("id", "")), "nom": str(lineup[poste].get("name", "")), "poste_nom": str(lineup[poste].get("pos", ""))}
	else:
		var adverse: Array = _dernier[2].get("adversaire", []) if _dernier.size() > 2 and _dernier[2].get("adversaire") is Array else []
		if poste < adverse.size() and adverse[poste] is Dictionary:
			return {"nous": false, "poste": poste, "id": "", "nom": str(adverse[poste].get("nom", "")), "poste_nom": str(adverse[poste].get("poste", ""))}
	return {}

func _survol_pastille(cle: String) -> void:
	var j := joueur_de_pastille(cle)
	terrain.tooltip_text = "" if j.is_empty() or j.nous else "%d · %s · %s" % [int(j.poste) + 1, str(j.poste_nom), str(j.nom)]

## Clic sur une pastille d'un de nos joueurs : sa fiche complète (règle de Léo sur les noms ; « ← Retour au direct »
## la referme), sa ligne de Mon XV gardant le focus derrière (Entrée ouvre Équipe sur lui). Pour un adversaire (pas
## de fiche), le tableau passe au XV adverse.
func _choix_pastille(cle: String) -> void:
	var j := joueur_de_pastille(cle)
	if j.is_empty(): return
	if not j.nous:
		if vue_xv != "adverse": choisir_vue_xv("adverse")
		return
	if vue_xv != "tableau": choisir_vue_xv("tableau")
	selectionner_joueur(int(j.poste))
	ouvrir_fiche(str(j.id))

## Met le focus sur la ligne du poste dans Mon XV et la fait défiler dans la vue.
func selectionner_joueur(poste: int) -> void:
	if vue_c != null:
		vue_c.selectionner(poste)
		return
	var ligne := xv.find_child("MatchBetweenPlayer%d" % (poste + 1), false, false) as Control
	if ligne == null: return
	ligne.grab_focus()
	var defile := find_child("MatchBetweenSquadScroll", true, false) as ScrollContainer
	if defile != null: defile.ensure_control_visible(ligne)

## Mon XV (maquette, colonne Plaquages empruntée à la variante 2) : numéro, nom, énergie (jauge et valeur),
## plaquages réussis, note du match ; une ligne sur deux zébrée. La ligne (clic, ou ↑ ↓ puis Entrée) ouvre la
## fenêtre Équipe sur ce joueur ; le nom ouvre sa fiche (survol : mini-fiche). Alertes écrites (« épuisé »).
func _remplir_xv(joueurs: Array, direct: Dictionary) -> void:
	_xv_donnees = [joueurs, direct]
	_montrer_journee_direct()
	# Cartes de Mon XV mises à jour EN PLACE (vérificateur du 24/11 : recréées à chaque minute, survol perdu).
	if vue_xv != "adverse" and not joueurs.is_empty() and _maj_tuiles_xv(joueurs, direct): return
	S.clear(xv)
	# D : Mon XV en tuiles, trois par rangée ; le XV adverse reste un tableau.
	xv.columns = 5 if vue_xv == "adverse" else 15
	xv.add_theme_constant_override("h_separation", 0 if vue_xv == "adverse" else px(12))
	xv.add_theme_constant_override("v_separation", 0 if vue_xv == "adverse" else px(12))
	if is_instance_valid(pied_xv): S.clear(pied_xv)
	var infos := _infos_xv(joueurs, direct)
	_remplir_changement(infos)
	# Vue adverse : les alertes de Mon XV restent calculées pour Gabi.
	if vue_xv == "adverse":
		_alertes_seules(joueurs, direct)
		_remplir_xv_adverse(direct)
		return
	alertes_xv.clear()
	if joueurs.is_empty():
		var vide_xv := _texte("Composition indisponible.", 19, DOUX, true)
		vide_xv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xv.add_child(vide_xv)
		return
	var ordre := ordre_xv(joueurs, infos, tri_xv, tri_inverse)
	for rang_ligne in ordre.size():
		var poste: int = ordre[rang_ligne]
		var joueur: Variant = joueurs[poste]
		var info: Dictionary = infos[poste]
		if joueur is Dictionary:
			var tuile := _tuile_joueur(poste, joueur, info)
			if not str(info.alerte).is_empty(): alertes_xv.append({"poste": poste, "id": str(info.id), "nom": str(joueur.get("name", "")), "alerte": str(info.alerte), "condition": float(info.energie)})
			xv.add_child(tuile)
			continue
		var case := _ligne_joueur("MatchBetweenPlayer%d" % (poste + 1), rang_ligne, func(): joueur_choisi.emit(poste))
		var ligne: HBoxContainer = case.get_child(0)
		ligne.add_child(_cellule(str(poste + 1), int(COLONNES_XV[0][1]), DOUX, 19, true))
		if not joueur is Dictionary:
			ligne.add_child(_cellule("Poste vacant", 0, FAIBLE))
			case.tooltip_text = "%d · poste vacant" % (poste + 1)
			xv.add_child(case)
			continue
		var id := str(info.id)
		var condition: float = info.energie
		var alerte: String = info.alerte
		ligne.add_child(_nom_joueur(str(joueur.get("name", "")), id, alerte, Pilotage.etat_joueur(_pilotage, id)))
		var energie := S.G.h(px(6))
		energie.custom_minimum_size.x = px(int(COLONNES_XV[2][1]))
		energie.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var jauge := Jauge.new()
		jauge.valeur = condition
		jauge.vive = true
		jauge.densite = _densite
		jauge.custom_minimum_size = Vector2(px(80), px(20))
		jauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		S.G.fill(jauge)
		energie.add_child(jauge)
		var critique := condition < EPUISE
		var teinte_valeur: Color = Jauge.teinte_vive(condition)
		var valeur := _cellule(("! " if critique else "") + "%d %%" % roundi(condition), 74, teinte_valeur, 19, true)
		energie.add_child(valeur)
		ligne.add_child(energie)
		ligne.add_child(_cellule(str(int(info.get("plaquages", 0))), int(COLONNES_XV[3][1]), IVOIRE, 19, true))
		ligne.add_child(_cellule(("%.1f" % float(info.note)).replace(".", ","), int(COLONNES_XV[4][1]), _teinte_note(float(info.note)), 19, true))
		if not alerte.is_empty(): alertes_xv.append({"poste": poste, "id": id, "nom": str(joueur.get("name", "")), "alerte": alerte, "condition": condition})
		if alerte in ["épuisé", "blessé"]: _marquer_ligne(case)
		case.set_meta("player_id", id)
		case.tooltip_text = str(info.detail)
		xv.add_child(case)
	_ligne_equipe(direct.get("feuille", {}) if direct.get("feuille") is Dictionary else {}, int(direct.get("camp", -1)), joueurs.map(func(j: Variant) -> String: return str(j.get("id", "")) if j is Dictionary else ""))
	# Les tuiles gardent toujours leur hauteur (la zone ne défile pas) : jamais écrasées par le reste de la page.
	_tenir_xv.call_deferred()

## Mon XV en tuiles déjà posées pour les mêmes joueurs : chaque carte garde son nœud (survol, focus), seul son contenu
## change, et seulement quand ses chiffres changent ; le nom (lien survolable) reste tant qu'il ne change pas. Renvoie
## false s'il faut tout reposer (changement de joueur, poste vacant, autre vue).
func _maj_tuiles_xv(joueurs: Array, direct: Dictionary) -> bool:
	if xv.columns != 15 or xv.get_child_count() != joueurs.size(): return false
	var infos := _infos_xv(joueurs, direct)
	var cases := {}
	for poste in joueurs.size():
		var joueur: Variant = joueurs[poste]
		var case := xv.get_node_or_null("MatchBetweenPlayer%d" % (poste + 1)) as Button
		if not joueur is Dictionary or case == null or case.is_queued_for_deletion() or not case.has_meta("tuile_xv") or str(case.get_meta("player_id", "")) != str(infos[poste].id): return false
		cases[poste] = case
	if is_instance_valid(pied_xv): S.clear(pied_xv)
	_remplir_changement(infos)
	alertes_xv.clear()
	var ordre := ordre_xv(joueurs, infos, tri_xv, tri_inverse)
	for rang_ligne in ordre.size():
		var poste: int = ordre[rang_ligne]
		var joueur: Dictionary = joueurs[poste]
		var info: Dictionary = infos[poste]
		var case: Button = cases[poste]
		if not str(info.alerte).is_empty(): alertes_xv.append({"poste": poste, "id": str(info.id), "nom": str(joueur.get("name", "")), "alerte": str(info.alerte), "condition": float(info.energie)})
		xv.move_child(case, rang_ligne)
		var badge: Array = MenuJoueur.texte_badge(_live_courant(), str(info.id))
		var cle := JSON.stringify([joueur.get("name", ""), info, _numero(str(info.id), poste + 1), badge, moral_joueur(_pilotage, str(info.id)), _densite])
		if str(case.get_meta("cle_carte", "")) == cle: continue
		case.set_meta("cle_carte", cle)
		var moral := moral_joueur(_pilotage, str(info.id))
		if str(case.get_meta("forme_carte", "")) == _forme_carte(poste, joueur, info, moral) and str(case.get_meta("badge", "")) == str(badge[0]):
			_maj_valeurs_carte(case, info, moral)
			continue
		var grave := str(info.alerte) in ["épuisé", "blessé"]
		var fond := _case(Charte.VOILE_DORE if grave else RELIEF, Charte.RAYON_CARTE)
		fond.set_content_margin_all(0)
		case.add_theme_stylebox_override("normal", fond)
		case.add_theme_stylebox_override("disabled", fond)
		if grave: case.set_meta("signale", true)
		elif case.has_meta("signale"): case.remove_meta("signale")
		var ancien := case.get_node_or_null("MatchBetweenCardBody") as Control
		if ancien != null: ancien.name = "MatchBetweenCardBodyOld"
		var neuf := _remplir_carte_haute(case, poste, joueur, info)
		if ancien != null:
			# Le contenu neuf prend la place de l'ancien, morceau par morceau ; le nom (lien survolable) reste s'il est le même.
			var k := 0
			while neuf.get_child_count() > 0:
				var morceau := neuf.get_child(0)
				var vieux := ancien.get_child(k) if k < ancien.get_child_count() else null
				neuf.remove_child(morceau)
				if vieux != null and k == 1 and str(vieux.get_meta("nom_carte", "")) == str(morceau.get_meta("nom_carte", "-")):
					morceau.queue_free()
				else:
					if vieux != null:
						ancien.remove_child(vieux)
						vieux.queue_free()
					ancien.add_child(morceau)
					ancien.move_child(morceau, k)
				k += 1
			case.remove_child(neuf)
			neuf.queue_free()
			ancien.name = "MatchBetweenCardBody"
		var vieux_badge := case.find_child("MatchMenuJoueurAttenteBadge", false, false)
		if vieux_badge != null and str(case.get_meta("badge", "")) != str(badge[0]):
			case.remove_child(vieux_badge)
			vieux_badge.queue_free()
		case.set_meta("badge", str(badge[0]))
		if not str(badge[0]).is_empty(): MenuJoueur.badge_attente(case, str(badge[0]), str(badge[1]))
	_ligne_equipe(direct.get("feuille", {}) if direct.get("feuille") is Dictionary else {}, int(direct.get("camp", -1)), joueurs.map(func(j: Variant) -> String: return str(j.get("id", "")) if j is Dictionary else ""))
	_tenir_xv.call_deferred()
	return true

## Tri de Mon XV choisi par l'en-tête : la même colonne deux fois retourne le sens ; « N° » revient à l'ordre des postes.
func trier_xv(cle: String) -> void:
	if cle == "numero" and tri_xv.is_empty():
		tri_inverse = not tri_inverse
	elif cle == tri_xv: tri_inverse = not tri_inverse
	else:
		tri_xv = "" if cle == "numero" else cle
		tri_inverse = false
	_poser_entete_tri()
	if not _xv_donnees.is_empty(): _remplir_xv(_xv_donnees[0], _xv_donnees[1])
	_appliquer_blocage()

## Joueur du XV le plus en difficulté (blessé, sinon l'énergie la plus basse, les joueurs sanctionnés mis à
## part) s'il est blessé ou sous le seuil de fatigue : Gabi propose de le remplacer.
func _remplir_changement(infos: Array) -> void:
	var choisi := -1
	for poste in infos.size():
		var info: Dictionary = infos[poste]
		if info.get("vacant", false) or info.get("carton", false): continue
		if choisi < 0: choisi = poste
		else:
			var actuel: Dictionary = infos[choisi]
			if bool(info.blesse) != bool(actuel.blesse):
				if info.blesse: choisi = poste
			elif float(info.energie) < float(actuel.energie): choisi = poste
	var urgent := choisi >= 0 and (bool(infos[choisi].blesse) or float(infos[choisi].energie) < FATIGUE)
	changement_poste = choisi if urgent else -1

## Titulaire désigné comme sortant (le plus usé ou blessé, `changement_poste`) : {id, numero} ; {} s'il n'y en a pas.
func _sortant_designe() -> Dictionary:
	if changement_poste < 0 or _xv_donnees.is_empty() or not _xv_donnees[0] is Array: return {}
	var titulaires: Array = _xv_donnees[0]
	if changement_poste >= titulaires.size() or not titulaires[changement_poste] is Dictionary: return {}
	return {"id": str(titulaires[changement_poste].get("id", "")), "numero": changement_poste + 1}

## Joueur du banc fusionné avec sa fiche d'effectif (familiarité aux postes), comme dans la fenêtre Équipe.
func _joueur_banc_complet(joueur: Dictionary) -> Dictionary:
	var complet: Dictionary = Commune.trouver(_app(), str(joueur.get("id", "")), "squad").get("joueur", {}).duplicate() if _app() is Control else {}
	complet.merge(joueur, true)
	return complet

## Cellule de largeur fixe (colonnes alignées d'une ligne à l'autre) qui porte une pièce du banc, calée à gauche.
func _cellule_banc(piece: Control, largeur: int) -> Control:
	var cadre := HBoxContainer.new()
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.custom_minimum_size.x = largeur
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	piece.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cadre.add_child(piece)
	return cadre

func _remplir_banc(live: Dictionary) -> void:
	if not is_instance_valid(banc): return
	var reserves: Array = live.get("reserves", []) if live.get("reserves") is Array else []
	var restants: Variant = live.get("remplacementsRestants", live.get("substitutionsLeft"))
	var sortant := _sortant_designe()
	var cle := JSON.stringify([reserves.map(func(j: Variant): return [j.get("id"), j.get("name"), j.get("pos"), j.get("dispo"), j.get("minutes"), roundi(float(j.get("condition", 100))), j.get("injury")] if j is Dictionary else null), restants, live.get("retoursTactiquesRestants"), live.get("substitutions"), changement_poste, sortant, _densite, _fenetre_compacte, live.get("numeros")])
	if cle == _banc_cle: return
	_banc_cle = cle
	S.clear(banc)
	var nombre := "%d joueur%s" % [reserves.size(), "s" if reserves.size() > 1 else ""]
	precision_banc.text = nombre + ((" · %d changement%s possible%s" % [int(restants), "s" if int(restants) > 1 else "", "s" if int(restants) > 1 else ""]) if restants is int or restants is float else "")
	if reserves.is_empty():
		var vide_banc := _texte("Aucun remplaçant sur la feuille.", 18, DOUX, true)
		vide_banc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		banc.add_child(vide_banc)
		return
	var k := maxf(1.0, _densite * 1.35)
	var colonnes_fin: Array = [[], []]
	for n in reserves.size():
		var joueur: Variant = reserves[n]
		if not joueur is Dictionary: continue
		var id_banc := str(joueur.get("id", ""))
		var case := _ligne_joueur("MatchBetweenBench%d" % (16 + n), floori(n / 2.0), func(): ouvrir_fiche(id_banc))
		case.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var ligne: HBoxContainer = case.get_child(0)
		case.custom_minimum_size.y = maxi(20, px(22))
		var etat := Pastilles.etat_dispo(joueur, live, changement_poste)
		var numero := _numero(id_banc, 16 + n)
		ligne.add_child(_cellule(str(numero), 30, DOUX, 19, true))
		# Visage de 26 (pas 32) : la ligne tient à la hauteur de sa pastille, la colonne garde la place des événements.
		var visage := _visage(joueur, px(26), 0, clampf(float(joueur.get("condition", 100)), 0.0, 100.0))
		visage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(visage)
		ligne.add_child(_nom_joueur(str(joueur.get("name", "")), str(joueur.get("id", ""))))
		var poste := _cellule(poste_court(str(joueur.get("pos", ""))), 28, DOUX, 17)
		poste.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		# Code toujours entier (à 1280, « PG » et « PD » devenaient « P ») : c'est le nom qui s'abrège.
		var police_poste := poste.get_theme_font("font")
		for code: String in ["DM", poste.text]:
			poste.custom_minimum_size.x = maxf(poste.custom_minimum_size.x, ceilf(police_poste.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, poste.get_theme_font_size("font_size")).x))
		poste.clip_text = false
		poste.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		ligne.add_child(poste)
		# Un titulaire est désigné comme sortant : « au poste / dépanne / hors poste » de chaque remplaçant à sa place.
		# Un seul pictogramme par ligne : ce marqueur REMPLACE « Prêt » d'un disponible ; les autres états (Blessé, Choc,
		# Carton, Exclu, Déjà sorti) restent écrits, sans marqueur de poste.
		var marque: Control = null
		var marque_poste := ""
		if not sortant.is_empty() and str(etat.id) == "dispo" and bool(etat.peut_entrer) and str(joueur.get("id", "")) != str(sortant.id):
			var niveau := Pastilles.niveau_au_poste(_joueur_banc_complet(joueur), int(sortant.numero))
			marque = Pastilles.marqueur_poste(niveau, k, not _fenetre_compacte)
			if marque.get_child_count() > 0: marque_poste = Pastilles.mot_poste(niveau)
		var dispo: Control = Pastilles.pastille_dispo(joueur, live, k, changement_poste, _fenetre_compacte)
		var piece: Control = marque if not marque_poste.is_empty() else dispo
		for inutile: Control in [dispo, marque]:
			if inutile != null and inutile != piece: inutile.free()
		colonnes_fin[0].append(_cellule_banc(piece, 0))
		ligne.add_child(colonnes_fin[0].back())
		colonnes_fin[1].append(_cellule_banc(Pastilles.fraicheur(joueur, k, 20.0, _fenetre_compacte), 0))
		ligne.add_child(colonnes_fin[1].back())
		# La ligne est au moins aussi haute que ce qu'elle porte (visage, pastille, minutes) : la zone du banc annonce sa vraie
		# hauteur à la colonne, qui la lui garde (relevé à 2560 × 1440 : lignes de 22 px sous un visage de 32, 8e ligne rognée).
		# La pastille est mesurée par sa police, pas par son minimum avant d'entrer dans l'arbre (23 px au lieu de 18).
		case.custom_minimum_size.y = maxi(case.custom_minimum_size.y, ceili(maxf(visage.get_combined_minimum_size().y, float(Pastilles.hauteur_pilule(k)))))
		# Indisponible (blessé, choc, carton, exclu, déjà sorti sans retour, plus aucun changement) : la ligne s'estompe,
		# sauf la pastille qui dit pourquoi. Le clic ne change pas.
		if not bool(etat.peut_entrer):
			for cellule: Node in ligne.get_children():
				if cellule is CanvasItem and cellule != piece.get_parent(): (cellule as CanvasItem).modulate.a = 0.5
			case.set_meta("indisponible", true)
		case.tooltip_text = "%d · %s · %s\n%s%s" % [numero, str(joueur.get("pos", "")), str(joueur.get("name", "")), str(etat.aide), (" " + marque_poste + " au n° %d." % int(sortant.numero)) if not marque_poste.is_empty() else ""]
		case.set_meta("player_id", str(joueur.get("id", "")))
		case.set_meta("etat_dispo", str(etat.id))
		banc.add_child(case)
	# Chaque colonne de fin ne réserve que ce que ce banc montre : à 1280, la place gardée pour « Hors poste » et pour
	# des minutes absentes coupait les noms (« É. BI… », 10/12/2026). Fenêtre étroite : un sorti ou un marqueur de poste
	# élargit ces colonnes pour les huit lignes, d'où « Sorti », le marqueur sans son mot et les minutes sans la jauge
	# (« M. BO… » dès le premier changement, 10/12/2026).
	for colonne: Array in colonnes_fin:
		var large := 0.0
		for cellule: Control in colonne: large = maxf(large, (cellule.get_child(0) as Control).get_combined_minimum_size().x)
		for cellule: Control in colonne: cellule.custom_minimum_size.x = ceilf(large)

## Ligne « Équipe » sous un XV : plaquages de toute l'équipe (feuille de statistiques), remplaçants sortis
## compris ; l'écart avec la somme des quinze lignes est le travail des joueurs déjà remplacés (infobulle).
func _ligne_equipe(feuille: Dictionary, camp: int, visibles: Array) -> void:
	var joueurs: Dictionary = feuille.get("joueurs", {}) if feuille.get("joueurs") is Dictionary else {}
	if joueurs.is_empty() or not camp in [0, 1]: return
	var total := {"plaquages": 0, "metres": 0, "essais": 0}
	var sortis := {"plaquages": 0, "metres": 0, "essais": 0}
	for id: String in joueurs:
		var f: Dictionary = joueurs[id]
		if int(f.get("camp", -1)) != camp: continue
		for cle: String in total:
			total[cle] += int(f.get(cle, 0))
			if not visibles.has(id): sortis[cle] += int(f.get(cle, 0))
	var ligne := S.G.h(px(8))
	ligne.custom_minimum_size.y = maxi(16, px(30))
	ligne.name = "MatchBetweenTeamTotal"
	ligne.tooltip_text = "Total de l'équipe, remplaçants sortis compris : %d plaquage%s, %d m, %d essai%s (%d plaquage%s, %d m, %d essai%s déjà aux joueurs remplacés)." % [total.plaquages, "s" if total.plaquages > 1 else "", total.metres, total.essais, "s" if total.essais > 1 else "", sortis.plaquages, "s" if sortis.plaquages > 1 else "", sortis.metres, sortis.essais, "s" if sortis.essais > 1 else ""]
	ligne.mouse_filter = Control.MOUSE_FILTER_STOP
	# Total de l'équipe en pastilles chiffre + mot, sous les tuiles.
	var titre := _texte("ÉQUIPE", 16, DOUX, false, true)
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(titre)
	for morceau: Array in [[str(total.metres), "m"], [str(total.essais), "essai" + ("s" if total.essais > 1 else "")], [str(total.plaquages), "plaq."]]:
		var pastille := PanelContainer.new()
		var style := _case(RELIEF, Charte.RAYON_PILULE)
		style.content_margin_left = px(12)
		style.content_margin_right = px(12)
		style.content_margin_top = px(1)
		style.content_margin_bottom = px(1)
		pastille.add_theme_stylebox_override("panel", style)
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dedans := S.G.h(px(5))
		dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pastille.add_child(dedans)
		var chiffre := _texte(str(morceau[0]), 18, IVOIRE, false, true)
		chiffre.add_theme_font_override("font", TITRES_EXTRA)
		chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dedans.add_child(chiffre)
		var mot := _texte(str(morceau[1]), 16, DOUX, false, true)
		mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dedans.add_child(mot)
		ligne.add_child(pastille)
	var marge := MarginContainer.new()
	marge.name = "MatchBetweenTeamTotalMargin"
	marge.mouse_filter = Control.MOUSE_FILTER_PASS
	marge.add_theme_constant_override("margin_left", px(6))
	marge.add_theme_constant_override("margin_right", px(6))
	marge.add_child(ligne)
	pied_xv.add_child(marge)
	_aligner_pied_xv.call_deferred()

## Le pied suit les marges des lignes (6 px) et la place de l'ascenseur quand il est visible : mêmes colonnes.
func _aligner_pied_xv() -> void:
	if not is_instance_valid(pied_xv) or not is_instance_valid(defile_xv): return
	var barre := defile_xv.get_v_scroll_bar()
	var droite := px(6) + (int(barre.size.x) if barre.visible else 0)
	for enfant: Node in pied_xv.get_children():
		if enfant is MarginContainer: (enfant as MarginContainer).add_theme_constant_override("margin_right", droite)

## XV adverse (`direct.adversaire`) : le même tableau ; notes bornées aux faits montrés. Les joueurs adverses
## ne sont pas à nous : leurs noms ne sont pas des liens (aucune fiche du club pour eux).
func _remplir_xv_adverse(direct: Dictionary) -> void:
	var liste: Array = direct.get("adversaire", []) if direct.get("adversaire") is Array else []
	var camp := int(direct.get("camp", -1))
	if liste.is_empty():
		var vide_xv := _texte("Composition adverse pas encore vue.", 19, DOUX, true)
		vide_xv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xv.add_child(vide_xv)
		return
	for poste in liste.size():
		var j: Variant = liste[poste]
		var ligne := S.G.h(px(8))
		ligne.name = "MatchBetweenOpponent%d" % (poste + 1)
		ligne.custom_minimum_size.y = maxi(18, px(32))
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		ligne.add_child(_cellule(str(poste + 1), int(COLONNES_XV[0][1]), DOUX, 19, true))
		if not j is Dictionary:
			ligne.add_child(_cellule("Poste vacant", 0, FAIBLE))
			xv.add_child(ligne)
			continue
		var note := float(j.get("note", NOTE_DEPART))
		ligne.add_child(_cellule(str(j.get("nom", "")), 0, DOUX, 19))
		if j.get("energie") != null:
			var energie := S.G.h(px(6))
			energie.custom_minimum_size.x = px(int(COLONNES_XV[2][1]))
			energie.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var jauge := Jauge.new()
			jauge.valeur = float(j.energie)
			jauge.densite = _densite
			jauge.custom_minimum_size = Vector2(px(80), px(20))
			jauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			S.G.fill(jauge)
			energie.add_child(jauge)
			energie.add_child(_cellule("%d %%" % roundi(float(j.energie)), 74, IVOIRE, 19, true))
			ligne.add_child(energie)
		else: ligne.add_child(_cellule("—", int(COLONNES_XV[2][1]), FAIBLE, 19, true))
		ligne.add_child(_cellule(str(int(j.get("plaquages", 0))), int(COLONNES_XV[3][1]), IVOIRE, 19, true))
		ligne.add_child(_cellule(("%.1f" % note).replace(".", ","), int(COLONNES_XV[4][1]), _teinte_note(note), 19, true))
		ligne.tooltip_text = "%d · %s · %s\nNote %.1f (%d action%s montrée%s), %d m, %d essai%s" % [poste + 1, str(j.get("poste", "")), str(j.get("nom", "")), note, int(j.get("faits", 0)), "s" if int(j.get("faits", 0)) > 1 else "", "s" if int(j.get("faits", 0)) > 1 else "", int(j.get("metres", 0)), int(j.get("essais", 0)), "s" if int(j.get("essais", 0)) > 1 else ""]
		xv.add_child(ligne)
	var feuille: Dictionary = direct.get("feuille", {}) if direct.get("feuille") is Dictionary else {}
	_ligne_equipe(feuille, 1 - camp, liste.map(func(j: Variant) -> String: return str(j.get("joueur", "")) if j is Dictionary else ""))

## Alertes de Mon XV sans le tableau (onglet adverse ouvert) : Gabi les garde.
func _alertes_seules(joueurs: Array, direct: Dictionary) -> void:
	alertes_xv.clear()
	var cartons := {}
	for carton: Variant in direct.get("cartons", []):
		if carton is Dictionary: cartons[str(carton.get("id", ""))] = carton
	for poste in joueurs.size():
		var joueur: Variant = joueurs[poste]
		if not joueur is Dictionary: continue
		var id := str(joueur.get("id", ""))
		var condition := float(joueur.get("condition", 100))
		var alerte := ""
		if int(joueur.get("injury", 0)) > 0: alerte = "blessé"
		elif cartons.has(id): alerte = "carton jaune, retour %s′" % _minute(cartons[id].get("retour")) if cartons[id].get("retour") != null else "exclu"
		elif condition < EPUISE: alerte = "épuisé"
		elif condition < FATIGUE: alerte = "fatigué"
		if not alerte.is_empty(): alertes_xv.append({"poste": poste, "id": id, "nom": str(joueur.get("name", "")), "alerte": alerte, "condition": condition})
