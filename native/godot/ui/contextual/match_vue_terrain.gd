extends Node
## Vue « grand terrain » du direct (choix du manager : au vestiaire de Gabi, dans les réglages ou les réglages du
## match ; aucun contrôle de bascule sur cet écran). Elle reprend les panneaux de l'écran ordinaire (mêmes nœuds,
## mêmes signaux, mêmes mises à jour) et les range autrement : le terrain, les deux XV sur les côtés, Gabi en bas,
## et le reste dans des volets. Affichage seulement : rien ne part vers le moteur.

const NOM := "MatchVueTerrain"
const VOLETS := [["chiffres", "Chiffres"], ["domination", "Domination"], ["banc", "Banc"],
	["classement", "Classement"], ["matchs", "Matchs"], ["evenements", "Événements"], ["bonus", "Bonus"]]

## Nom de chaque joueur près de sa pastille, sans chevauchement : dans un regroupement, le nom s'écarte et un trait le relie.
class Noms extends Control:
	var terrain: Control
	var meteo: Control
	var noms: Dictionary = {}
	var corps := 17
	var police: Font
	## Étiquettes posées à la dernière image (clé de pastille → cadre).
	var cadres: Dictionary = {}
	## Place tenue d'une image à l'autre : un nom ne saute pas tant que la sienne reste libre.
	var _places: Dictionary = {}
	func _process(_delta: float) -> void:
		if is_visible_in_tree(): queue_redraw()
	func _draw() -> void:
		if terrain == null or police == null: return
		var r: float = terrain.rayon_dessin
		var pris: Array[Rect2] = []
		var centres: Dictionary = terrain.centres_dessin
		cadres = {}
		for cle: String in centres:
			pris.append(Rect2(centres[cle] - Vector2(r, r), Vector2(r, r) * 2.0))
		if is_instance_valid(meteo) and meteo.is_visible_in_tree():
			pris.append(get_global_transform().affine_inverse() * meteo.get_global_rect())
		var voisins := {}
		for cle: String in centres:
			var n := 0
			for autre: String in centres:
				if (centres[cle] as Vector2).distance_to(centres[autre]) < r * 4.0: n += 1
			voisins[cle] = n
		var ordre: Array = centres.keys()
		# Les isolés d'abord : leur nom reste contre eux, ceux d'un regroupement s'écartent ensuite.
		ordre.sort_custom(func(a: String, z: String): return voisins[a] < voisins[z] if voisins[a] != voisins[z] else a < z)
		var traits: Array = []
		var poses: Array = []
		for cle: String in ordre:
			var nom: String = noms.get(cle, "")
			if nom.is_empty(): continue
			var c: Vector2 = centres[cle]
			var taille := police.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, corps) + Vector2(8, 0)
			var cadre := _placer(cle, c, taille, r, pris)
			if not cadre.has_area(): continue
			pris.append(cadre)
			cadres[cle] = cadre
			var proche := Vector2(clampf(c.x, cadre.position.x, cadre.end.x), clampf(c.y, cadre.position.y, cadre.end.y))
			if proche.distance_to(c) > r + 7: traits.append([c + (proche - c).normalized() * r, proche])
			poses.append([cle, nom, cadre])
		# Les traits sous les étiquettes : aucun ne barre un nom.
		for t: Array in traits: draw_line(t[0], t[1], Color(1, 1, 1, 0.55), 1.0)
		for pose: Array in poses:
			var cadre: Rect2 = pose[2]
			draw_rect(cadre, Color(0.04, 0.07, 0.06, 0.82))
			draw_string(police, cadre.position + Vector2(4, police.get_ascent(corps)), pose[1], HORIZONTAL_ALIGNMENT_LEFT, -1, corps,
				Color("f3eedd") if str(pose[0]).begins_with(str(terrain.camp)) else Color("f2cd5c"))

	func _placer(cle: String, c: Vector2, taille: Vector2, r: float, pris: Array[Rect2]) -> Rect2:
		var dedans := Rect2(Vector2.ZERO, size)
		var libre := func(essai: Rect2) -> bool: return dedans.encloses(essai) and not pris.any(func(p: Rect2): return p.intersects(essai))
		if _places.has(cle):
			var garde := Rect2(c + _places[cle], taille)
			var proche := Vector2(clampf(c.x, garde.position.x, garde.end.x), clampf(c.y, garde.position.y, garde.end.y))
			# Seule une place au contact se garde : une place écartée se rapproche dès que le regroupement se défait.
			if proche.distance_to(c) <= r + 8 and libre.call(garde): return garde
		# Anneaux de plus en plus larges autour de la pastille : sous elle d'abord, puis dessus et sur les côtés.
		for anneau in 24:
			var ecart := r + 1.0 + anneau * taille.y * 0.55
			for angle: float in [90.0, 270.0, 0.0, 180.0, 45.0, 135.0, 315.0, 225.0, 67.5, 112.5, 292.5, 247.5, 22.5, 157.5, 337.5, 202.5]:
				var sens := Vector2.from_angle(deg_to_rad(angle))
				var milieu := c + Vector2(sens.x * (ecart + taille.x * 0.5 * absf(sens.x)), sens.y * (ecart + taille.y * 0.5 * absf(sens.y)))
				var essai := Rect2(milieu - taille * 0.5, taille)
				if libre.call(essai):
					_places[cle] = essai.position - c
					return essai
		return Rect2()

var b: Control
var zone: Control
var tiroir: PanelContainer
var titre: Label
var contenus: Dictionary = {}
var boutons: Dictionary = {}
var ouvert := ""
var listes: Array = [null, null]
var noms: Noms
var _ids: Array = []
var _arret_vu := ""

static func poser(between: Control) -> Node:
	var vue: Node = load("res://ui/contextual/match_vue_terrain.gd").new()
	vue.name = NOM
	vue.b = between
	between.add_child(vue)
	vue._monter()
	return vue

static func nom_court(nom: String) -> String:
	var mots := nom.split(" ", false)
	var famille: Array = []
	for i in range(1, mots.size()):
		if mots[i] == mots[i].to_upper(): famille.append(mots[i])
	if famille.is_empty() and not mots.is_empty(): famille.append(mots[-1])
	return " ".join(famille)

func _deplacer(noeud: Control, parent: Control) -> void:
	if noeud == null: return
	noeud.get_parent().remove_child(noeud)
	parent.add_child(noeud)

func _monter() -> void:
	var px: Callable = b.px
	var page := b.get_node("MatchBetweenPage") as Control
	var grille := b.find_child("MatchBetweenTiles", true, false) as Control
	var barre_xv := b.find_child("MatchBetweenSquadBar", true, false) as Control
	var tuile_terrain := b.find_child("MatchBetweenPitchTile", true, false) as Control
	var chiffres := b.find_child("MatchBetweenMirrorBars", true, false) as Control
	var cumul := b.find_child("MatchBetweenCumulTile", true, false) as Control
	var momentum := b.find_child("MatchBetweenMomentumBar", true, false) as Control
	# Les panneaux non repris restent dans la grille masquée : ils continuent d'être remplis.
	grille.visible = false
	barre_xv.visible = false
	b._page_fm = null

	var vue := b._boite(false, b.GOUTTIERE) as BoxContainer
	vue.name = "MatchTerrainView"
	# Peu de vide entre les blocs et en bas : la hauteur va au terrain.
	vue.add_theme_constant_override("separation", px.call(8))
	page.offset_bottom = 0
	b.S.G.fill(vue, true, 1.0)
	page.add_child(vue)
	zone = Control.new()
	zone.name = "MatchTerrainZone"
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	b.S.G.fill(zone, true, 1.0)
	vue.add_child(zone)
	var corps := b._boite(true, b.GOUTTIERE) as BoxContainer
	b.S.full(corps)
	zone.add_child(corps)
	listes[0] = _liste(corps, 0)
	var centre := b._boite(false, b.GOUTTIERE) as BoxContainer
	b.S.G.fill(centre, true, 1.0)
	centre.add_theme_constant_override("separation", px.call(6))
	corps.add_child(centre)
	listes[1] = _liste(corps, 1)
	_deplacer(tuile_terrain, centre)
	_terrain_seul(tuile_terrain)
	_ligne_du_jeu(centre)

	var bas := b._boite(true, b.GOUTTIERE) as BoxContainer
	bas.name = "MatchTerrainBottom"
	vue.add_child(bas)
	_deplacer(b.adjoint_cadre, bas)
	b.adjoint_cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.adjoint_cadre.size_flags_vertical = Control.SIZE_FILL
	var grille_boutons := GridContainer.new()
	grille_boutons.name = "MatchTerrainButtons"
	grille_boutons.columns = VOLETS.size()
	grille_boutons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grille_boutons.add_theme_constant_override("h_separation", px.call(8))
	grille_boutons.add_theme_constant_override("v_separation", px.call(8))
	bas.add_child(grille_boutons)
	for entree: Array in VOLETS:
		var cle: String = entree[0]
		var bouton: Button = b._bouton(str(entree[1]).to_upper(), basculer.bind(cle), true)
		bouton.name = "MatchTerrainButton_" + cle
		bouton.custom_minimum_size = Vector2(0, maxi(26, px.call(44)))
		bouton.set_meta("contextual_enabled", true)
		bouton.toggle_mode = false
		b._style_segment(bouton)
		grille_boutons.add_child(bouton)
		boutons[cle] = bouton

	tiroir = PanelContainer.new()
	tiroir.name = "MatchTerrainDrawer"
	var fond: StyleBoxFlat = b.liserer(b._case(b.PANNEAU, b.Charte.RAYON_PANNEAU))
	fond.set_content_margin_all(px.call(8))
	tiroir.add_theme_stylebox_override("panel", fond)
	tiroir.mouse_filter = Control.MOUSE_FILTER_STOP
	zone.add_child(tiroir)
	tiroir.anchor_left = 1.0
	tiroir.anchor_right = 1.0
	tiroir.anchor_bottom = 1.0
	tiroir.offset_left = -px.call(660)
	tiroir.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var colonne := b._boite(false, b.GOUTTIERE) as BoxContainer
	tiroir.add_child(colonne)
	var tete := b.S.G.h(px.call(8)) as HBoxContainer
	colonne.add_child(tete)
	titre = b._titre_bloc("", 24)
	b.S.G.fill(titre)
	tete.add_child(titre)
	var fermer_bouton: Button = b._bouton("FERMER", fermer, true)
	fermer_bouton.name = "MatchTerrainClose"
	fermer_bouton.set_meta("contextual_enabled", true)
	tete.add_child(fermer_bouton)
	for entree: Array in VOLETS:
		var contenu := b._boite(false, b.GOUTTIERE) as BoxContainer
		contenu.name = "MatchTerrainDrawer_" + str(entree[0])
		contenu.visible = false
		b.S.G.fill(contenu, true, 1.0)
		colonne.add_child(contenu)
		contenus[entree[0]] = contenu
	_deplacer(chiffres, contenus.chiffres)
	_deplacer(b.titre_domination, contenus.domination)
	_deplacer(momentum, contenus.domination)
	_deplacer(b.domination, contenus.domination)
	_deplacer(cumul, contenus.domination)
	b.titre_domination.visible = true
	b.domination.visible = true
	b.domination.custom_minimum_size.y = px.call(220)
	momentum.visible = false
	_deplacer(b.banc_cadre, contenus.banc)
	_deplacer(b.enjeu_pastille, contenus.classement)
	_deplacer(b.panneaux_direct[0], contenus.classement)
	_deplacer(b.panneaux_direct[1], contenus.matchs)
	_deplacer(b.colonne_droite, contenus.evenements)
	_deplacer(b.fil_droite_panneau, contenus.evenements)
	_deplacer(b.bonus_tuile, contenus.bonus)
	b.colonne_droite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.panneau_chiffres.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(b.chiffres.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	for cadre: Control in [chiffres, cumul, b.banc_cadre, b.panneaux_direct[0], b.panneaux_direct[1]]:
		cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for defile: ScrollContainer in [b._defile_ev, b._defile_banc]:
		if defile == null: continue
		defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		defile.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tiroir.visible = false

	# Le pied (raccourcis, vitesse) reste à portée, à droite des boutons.
	_deplacer(b.pied, bas)
	b.pied.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var terrain: Control = b.terrain
	terrain.remplir = false
	terrain.plancher_pastilles = -1.0
	terrain.taille_pastilles = 1.05
	terrain.marge_fixe = float(px.call(4))
	noms = Noms.new()
	noms.name = "MatchTerrainNames"
	noms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	noms.terrain = terrain
	noms.meteo = b.meteo_pastille
	noms.corps = b.fpx(18)
	noms.police = b.TITRES
	terrain.add_child(noms)
	noms.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tree_exiting.connect(func(): if is_instance_valid(noms): noms.free())

## Sous le terrain, le bandeau de commentaire (une seule phrase : le dernier fait ou la phrase forte).
func _ligne_du_jeu(parent: Control) -> void:
	var ligne := b.S.G.h(b.px(8)) as HBoxContainer
	ligne.name = "MatchTerrainLine"
	parent.add_child(ligne)
	_deplacer(b.phrase_fm, ligne)
	b.S.G.fill(b.phrase_fm)
	var style := (b.phrase_fm.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.set_content_margin_all(b.px(4))
	style.content_margin_left = b.px(12)
	b.phrase_fm.add_theme_stylebox_override("panel", style)
	b.phrase_fm.custom_minimum_size.y = b.px(56)
	b.etat.add_theme_font_size_override("font_size", b.fpx(24))
	b.etat.set_meta("taille_base", b.fpx(24))

## La tuile ne garde que le terrain : en-tête et momentum (repris dans le volet Domination) s'effacent.
func _terrain_seul(tuile: Control) -> void:
	var tete := tuile.find_child("MatchBetweenPitchHeader", true, false) as Control
	if tete != null: tete.visible = false
	var marge := tuile.get_child(0) as MarginContainer
	if marge != null:
		for cote in ["margin_left", "margin_right", "margin_top", "margin_bottom"]: marge.add_theme_constant_override(cote, b.px(4))
	var scene := tuile.find_child("MatchBetweenScene", true, false) as Control
	scene.custom_minimum_size = Vector2(b.px(420), b.px(210))

## Gabi sur une ligne ou deux : portrait entier plus petit, sa phrase, puis ses boutons à droite quand il en propose.
## Appelé après chaque reconstruction de sa carte.
func gabi() -> void:
	if b.adjoint.get_child_count() < 1: return
	var carte := b.adjoint.get_child(0) as HBoxContainer
	if carte == null: return
	var marge := b.adjoint_cadre.get_child(0) as MarginContainer
	if marge != null:
		for cote in ["margin_left", "margin_right", "margin_top", "margin_bottom"]: marge.add_theme_constant_override(cote, b.px(6))
	for enfant: Node in carte.get_children():
		if enfant is Control and (enfant as Control).custom_minimum_size.y > b.px(56):
			var c := enfant as Control
			c.custom_minimum_size = Vector2(minf(c.custom_minimum_size.x, b.px(56)), b.px(56))
	var signature := carte.find_child("MatchBetweenAdviceName", true, false) as Control
	if signature != null:
		signature.visible = false
		var colonne := signature.get_parent()
		var phrases := colonne.get_children().filter(func(n: Node): return n is Label and n != signature)
		for etiquette: Label in phrases:
			etiquette.max_lines_visible = 2
			etiquette.set_meta("lignes_origine", 2)
			etiquette.custom_minimum_size.y = b.hauteur_lignes(etiquette, 2 if phrases.size() == 1 else 1)
	# La rangée d'actions suit la carte dans l'adjoint ; elle passe au bout de la ligne.
	if b.adjoint.get_child_count() > 1 and b.adjoint.get_child(1) is HBoxContainer:
		_deplacer(b.adjoint.get_child(1) as Control, carte)

func _liste(parent: Control, k: int) -> Dictionary:
	var cadre: VBoxContainer = b._panneau(parent, b.px(10))
	var panneau: Control = cadre.get_parent().get_parent()
	panneau.name = "MatchTerrainXV%d" % k
	panneau.custom_minimum_size.x = b.px(300)
	panneau.size_flags_horizontal = Control.SIZE_FILL
	panneau.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.S.G.fill(cadre, true)
	cadre.add_theme_constant_override("separation", 0)
	var bande := ColorRect.new()
	bande.custom_minimum_size.y = maxi(2, b.px(4))
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(bande)
	var tete: Label = b._titre_bloc("", 22)
	tete.name = "MatchTerrainTitle%d" % k
	cadre.add_child(tete)
	var lignes: Array = []
	for poste in 15:
		var ligne := Button.new()
		ligne.name = "MatchTerrainRow%d_%d" % [k, poste + 1]
		ligne.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for etat_bouton in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style: StyleBoxFlat = b._case(b.RELIEF if etat_bouton in ["hover", "pressed"] else Color(0, 0, 0, 0))
			if etat_bouton == "focus": b._anneau(style)
			ligne.add_theme_stylebox_override(etat_bouton, style)
		ligne.pressed.connect(_choisir.bind(k, poste))
		cadre.add_child(ligne)
		var rang: HBoxContainer = b.S.G.h(b.px(6))
		rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.S.full(rang)
		ligne.add_child(rang)
		var numero: Label = b._texte("", 17, b.DOUX, false, true)
		numero.custom_minimum_size.x = b.px(30)
		var nom: Label = b._texte("", 19, b.IVOIRE, false, true)
		nom.name = "Nom"
		nom.clip_text = true
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.S.G.fill(nom)
		var energie: Label = b._texte("", 16, b.DOUX, false, true)
		var note := HBoxContainer.new()
		note.custom_minimum_size.x = b.px(52)
		note.alignment = BoxContainer.ALIGNMENT_END
		for enfant: Control in [numero, nom, energie, note]:
			enfant.mouse_filter = Control.MOUSE_FILTER_IGNORE
			enfant.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rang.add_child(enfant)
		lignes.append({"bouton": ligne, "numero": numero, "nom": nom, "energie": energie, "note": note})
	return {"bande": bande, "titre": tete, "lignes": lignes}

## Les deux XV (`nous` puis `eux`) ; notre XV est du côté de notre camp, comme au bandeau du score.
func remplir(nous: Array, eux: Array, camp: int) -> void:
	var cote := camp if camp in [0, 1] else 0
	_ids = []
	var noms_pastilles := {}
	for k in 2:
		var mien := k == cote
		var donnees: Array = nous if mien else eux
		var liste: Dictionary = listes[k]
		liste.titre.text = "MON XV" if mien else "ADVERSAIRE"
		liste.bande.color = b.terrain.trait_maillot(k)
		var ids: Array = []
		for poste in 15:
			var ligne: Dictionary = liste.lignes[poste]
			var j: Dictionary = donnees[poste] if poste < donnees.size() else {}
			ids.append(str(j.get("id", "")) if mien else "")
			# Le XV adverse se lit, il ne se commande pas : sa ligne ne prend ni la souris ni le clavier.
			var cliquable := mien and not j.is_empty()
			ligne.bouton.mouse_filter = Control.MOUSE_FILTER_STOP if cliquable else Control.MOUSE_FILTER_IGNORE
			ligne.bouton.focus_mode = Control.FOCUS_ALL if cliquable else Control.FOCUS_NONE
			ligne.bouton.set_meta("contextual_enabled", cliquable)
			ligne.bouton.set_meta("player_id", str(j.get("id", "")))
			ligne.numero.text = str(j.get("num", poste + 1))
			ligne.nom.text = nom_court(str(j.get("nom", "")))
			var alerte := str(j.get("alerte", ""))
			var condition := float(j.get("energie", -1.0))
			if not alerte.is_empty():
				ligne.energie.text = alerte.get_slice(",", 0).trim_prefix("carton ")
				ligne.energie.add_theme_color_override("font_color", b.Charte.INTENSIF if alerte == "fatigué" else b.Charte.PERTE)
			else:
				ligne.energie.text = "%d %%" % roundi(condition) if condition >= 0.0 else ""
				ligne.energie.add_theme_color_override("font_color", b.Jauge.teinte_vive(condition))
			b.S.clear(ligne.note)
			if j.has("note"): ligne.note.add_child(b._pastille_note(float(j.note)))
			noms_pastilles["%d:%d" % [k, poste]] = ligne.nom.text
		_ids.append(ids)
	noms.noms = noms_pastilles

func _choisir(k: int, poste: int) -> void:
	var id: String = _ids[k][poste] if k < _ids.size() else ""
	if id.is_empty(): return
	var bouton: Button = listes[k].lignes[poste].bouton
	if b.menu_vers.is_valid(): b.menu_vers.call(id, bouton)
	else: b.ouvrir_fiche(id)

## Ligne de notre joueur mise au focus (pastille du terrain choisie).
func selectionner(poste: int) -> void:
	for k in _ids.size():
		if not str(_ids[k][poste]).is_empty(): listes[k].lignes[poste].bouton.grab_focus()

func basculer(cle: String) -> void:
	if ouvert == cle: fermer()
	else: ouvrir(cle)

func ouvrir(cle: String) -> void:
	if ouvert == "evenements" and cle != ouvert and b.vue_droite != "chiffres": b.montrer_droite("chiffres")
	ouvert = cle
	for autre: String in contenus: contenus[autre].visible = autre == cle
	for entree: Array in VOLETS:
		if entree[0] == cle: titre.text = str(entree[1]).to_upper()
	tiroir.visible = true
	if cle == "matchs": b._largeur_multiplex.call_deferred()

## Ferme le volet ouvert ; faux s'il n'y en avait pas.
func fermer() -> bool:
	if ouvert.is_empty(): return false
	var etait := ouvert
	ouvert = ""
	tiroir.visible = false
	if etait == "evenements" and b.vue_droite != "chiffres": b.montrer_droite("chiffres")
	return true

## La colonne de droite change (arrêt de jeu, réglages du match, délégation) : son volet s'ouvre et se referme seul.
func suivre() -> void:
	var arret: String = "" if b._arret.is_empty() else str(b._arret.get("cle", "arret"))
	var nouvel := arret != _arret_vu
	var avant := _arret_vu
	_arret_vu = arret
	if nouvel and not arret.is_empty(): ouvrir("evenements")
	elif nouvel and not avant.is_empty() and ouvert == "evenements":
		ouvert = ""
		tiroir.visible = false
	elif b.vue_droite != "chiffres" and ouvert != "evenements" and arret.is_empty(): ouvrir("evenements")

func _process(_delta: float) -> void:
	# Volet Événements : le récap seul ; la place revient au panneau d’arrêt, aux réglages ou à la délégation quand ils s’ouvrent.
	var autre: bool = b.vue_droite != "chiffres" or not b._arret.is_empty()
	if b.colonne_droite.visible != autre: b.colonne_droite.visible = autre
	if b.fil_droite_panneau.visible == autre: b.fil_droite_panneau.visible = not autre
	var bonus: bool = is_instance_valid(b.bonus_tuile) and b.bonus_tuile.visible
	if boutons.bonus.visible != bonus:
		boutons.bonus.visible = bonus
		if not bonus and ouvert == "bonus": fermer()
