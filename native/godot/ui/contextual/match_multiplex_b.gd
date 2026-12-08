extends Control
## Multiplex de la journée en plein écran, maquette B « les courses » (choix de Léo du 08/12/2026,
## captures/nuit-20261207/multiplex/B.png) : en-tête (journée, compétition, notre score au centre, notre place si ça
## finit ainsi, « Retour au terrain »), à gauche le classement découpé par enjeu (une course par limite de zone du
## règlement : `world-standings-zones.json` projeté dans le modèle), à droite « Ça tombe », le fil daté des autres matchs.
## Ouvert par le menu « Plus » de l'écran 2D du direct ; le match continue derrière. Retour au terrain : bouton, Échap,
## un temps fort 3D ou un arrêt de jeu qui attend le manager. Affiche seulement `direct.journee` (match-multiplex.cjs,
## multiplex-fil.cjs) : aucun calcul sportif, rien d'écrit. Marqueurs et cartons des autres matchs : le moteur ne les
## garde pas, rien n'est montré. Fenêtres du match : anthracite satiné (choix B de Léo du 23/11).
const Charte = preload("res://ui/charte.gd")
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")
const Widgets = preload("res://ui/contextual/match_between_widgets.gd")
const CHIFFRES = preload("res://ui/immersive08/fonts/BarlowCondensed-ExtraBold.ttf")
const NOMS = preload("res://ui/immersive08/fonts/BarlowCondensed-Bold.ttf")
const S = preload("res://ui/contextual/skin.gd")

const NOM := "MatchMultiplexB"
## Couleurs franches de la maquette (une par sens) ; fonds en anthracite des fenêtres du match.
const VERT := Color("5fdc8c")
const ROUGE := Color("ff6a5c")
const JAUNE := Color("ffd21e")
const BLEU := Color("5fb2ff")
const VIOLET := Color("6f63d9")
const BLEU_FOND := Color("27405f")
const GRIS := Color("3a4146")
const SOMBRE := Color("0b1517")
const PANNEAU := Color("181b1e")
const LIGNE_A := Color("121517")
const LIGNE_B := Color("1d2124")
const ENTETE := Color("23282b")
const ENCRE := Color("f2ecdc")
const ENCRE_2 := Color("b9c0c4")
const ENCRE_3 := Color("9aa2a7")
const NOUS := Color("2f5a46")
const BONNES := ["bye", "playoff", "promotion-playoff", "repechage"]
const TEINTES_ZONES := {"bye": JAUNE, "playoff": BLEU, "promotion-playoff": VERT, "repechage": BLEU, "relegation-playoff": ROUGE, "relegation": ROUGE}
## Colonnes d'une course (largeurs de la maquette en 1920 ; 0 : le club prend le reste).
const COLONNES := [["Rang", 96], ["Club", 0], ["Son match", 300], ["Bonus", 110], ["Dernier fait", 230], ["Pts", 70], ["Écart", 84]]
const FAITS_COLONNE := ["essai", "trois-points", "points", "transformation", "zone"]

var hote: Control
var vue: Node
var _cle := ""
var _densite := 0.75
var fermer_bouton: Button
var courses: VBoxContainer
var colonne_faits: VBoxContainer

## Ouvre (ou retrouve) l'écran par-dessus la vue du match, sous ses petites fenêtres.
static func ouvrir(between: Control) -> Control:
	var vue: Node = between
	while vue != null and not vue.has_method("fenetre_ouverte"): vue = vue.get_parent()
	var parent: Node = vue if vue != null else between
	var deja := parent.get_node_or_null(NOM) as Control
	if deja != null: return deja
	var ecran: Control = load("res://ui/contextual/match_multiplex_b.gd").new()
	ecran.hote = between
	ecran.vue = vue
	parent.add_child(ecran)
	ecran.rafraichir()
	return ecran

func _ready() -> void:
	name = NOM
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 4
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func(): rafraichir(true))
	if is_instance_valid(hote): hote.visibility_changed.connect(_hote_visible)

func _hote_visible() -> void:
	if is_instance_valid(hote) and not hote.is_visible_in_tree(): fermer()

func fermer() -> void:
	if is_queued_for_deletion(): return
	visible = false
	queue_free()

func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo or not is_visible_in_tree(): return
	if touche.keycode == KEY_ESCAPE:
		# Une petite fenêtre ouverte par-dessus (fiche d'un club) se ferme d'abord.
		if is_instance_valid(vue) and vue.has_method("fenetre_ouverte") and vue.fenetre_ouverte(): return
		fermer()
		get_viewport().set_input_as_handled()

## Clé d'un club (identifiant entier ou texte), comme le classement en direct.
static func cle(id: Variant) -> String:
	return str(int(id)) if id is float or id is int else str(id)

func u(v: float) -> int: return roundi(v * 4.0 / 3.0 * _densite)
func f(v: float) -> int: return maxi(12, u(v))

## Données du direct relues à chaque image du match ; reconstruit seulement quand la journée ou la taille changent.
func rafraichir(force: bool = false) -> void:
	if not is_instance_valid(hote) or is_queued_for_deletion(): return
	var j: Variant = hote.journee_vue
	if not j is Dictionary or not hote.is_visible_in_tree() or not hote._arret.is_empty():
		fermer()
		return
	var taille := get_viewport_rect().size
	_densite = clampf(minf(taille.y / 1440.0, taille.x / 2560.0), 0.5, 1.0)
	var empreinte := JSON.stringify([j, get_viewport_rect().size])
	if empreinte == _cle and not force: return
	_cle = empreinte
	_construire(j)

# --- construction -------------------------------------------------------------

func _construire(j: Dictionary) -> void:
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	MenuJoueur.fond_plein(self)
	var marges := MarginContainer.new()
	marges.name = "MatchMultiplexBMarges"
	marges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for cote in ["left", "right"]: marges.add_theme_constant_override("margin_" + cote, u(24))
	marges.add_theme_constant_override("margin_top", u(14))
	marges.add_theme_constant_override("margin_bottom", u(20))
	add_child(marges)
	marges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", u(16))
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marges.add_child(pile)
	pile.add_child(_entete(j))
	var corps := HBoxContainer.new()
	corps.name = "MatchMultiplexBCorps"
	corps.add_theme_constant_override("separation", u(16))
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(corps)
	# Hauteur utile du corps, avec une réserve pour les arrondis des tailles (rien ne dépasse de l'écran).
	var hauteur := get_viewport_rect().size.y - u(14) - u(20) - u(68) - u(16) - u(12)
	courses = VBoxContainer.new()
	courses.name = "MatchMultiplexBCourses"
	courses.add_theme_constant_override("separation", u(12))
	courses.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	courses.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(courses)
	_poser_courses(j, hauteur)
	corps.add_child(_ca_tombe(j, hauteur))

## Pilule de texte : aplat `fond`, encre `encre`.
func _pilule(texte: String, fond: Color, encre: Color, taille: float, largeur: float = 0.0, hauteur: float = 30.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = fond
	st.set_corner_radius_all(u(6))
	st.content_margin_left = u(10)
	st.content_margin_right = u(10)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(u(largeur), u(hauteur))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := _texte(texte, taille, encre)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

func _texte(texte: String, taille: float, couleur: Color, police: Font = CHIFFRES) -> Label:
	var l := Label.new()
	l.text = texte
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", f(taille))
	l.add_theme_color_override("font_color", couleur)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _nom(texte: String, taille: float, couleur: Color = ENCRE) -> Label:
	var l := _texte(texte, taille, couleur, NOMS)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _case(largeur: float) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_constant_override("separation", u(8))
	c.custom_minimum_size.x = u(largeur)
	if largeur <= 0.0: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

func _club(id: Variant) -> Dictionary:
	var club: Variant = hote._clubs_journee.get(cle(id), {}) if id != null else {}
	return club if club is Dictionary else {}

## Logo du club s'il en a un (pack), sinon un écu plein à sa couleur, comme la maquette : les initiales de l'écusson
## dessiné débordaient à 1280 × 720.
func _ecusson(id: Variant, cote: float) -> Control:
	var club := _club(id)
	var logo: Control = hote._ecusson(club, u(cote))
	if logo is TextureRect: return logo
	logo.free()
	var ecu := Ecu.new()
	var teinte := str(S.G.identity(club).get("color", club.get("color", ""))) if not club.is_empty() else ""
	ecu.teinte = Color(teinte) if teinte.begins_with("#") and (teinte.length() == 7 or teinte.length() == 9) else ENCRE_3
	ecu.custom_minimum_size = Vector2(u(cote) * 0.86, u(cote))
	ecu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ecu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ecu

class Ecu extends Control:
	var teinte := Color.GRAY
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var points := PackedVector2Array([Vector2(0, h * 0.08), Vector2(w * 0.5, 0), Vector2(w, h * 0.08), Vector2(w, h * 0.55),
			Vector2(w * 0.5, h), Vector2(0, h * 0.55)])
		draw_colored_polygon(points, teinte)
		draw_polyline(points + PackedVector2Array([points[0]]), Color(0, 0, 0, 0.35), maxf(1.0, w * 0.06), true)

func _fond(c: Color, rayon: float = 0.0) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = c
	st.set_corner_radius_all(u(rayon))
	return st

# --- en-tête ------------------------------------------------------------------

func _entete(j: Dictionary) -> Control:
	var barre := HBoxContainer.new()
	barre.name = "MatchMultiplexBEntete"
	barre.custom_minimum_size.y = u(68)
	barre.add_theme_constant_override("separation", u(14))
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gauche := _case(0)
	gauche.size_flags_stretch_ratio = 1.0
	barre.add_child(gauche)
	var journee := "J%d" % int(j.get("numero", 0)) if int(j.get("numero", 0)) > 0 else ""
	if bool(j.get("derniere", false)):
		gauche.add_child(_pilule((journee + " · " if not journee.is_empty() else "") + "DERNIÈRE JOURNÉE", JAUNE, SOMBRE, 18, 0, 40))
	elif not journee.is_empty():
		gauche.add_child(_pilule(journee, GRIS, ENCRE, 18, 0, 40))
	var competition := _nom_competition(str(j.get("competitionId", "")))
	if not competition.is_empty(): gauche.add_child(_pilule(competition.to_upper(), GRIS, ENCRE_2, 18, 0, 40))
	# Notre score au centre (écussons, sigles, minute montrée).
	var centre := HBoxContainer.new()
	centre.name = "MatchMultiplexBScore"
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", u(14))
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barre.add_child(centre)
	var notre: Dictionary = j.get("notre", {}) if j.get("notre") is Dictionary else {}
	if not notre.is_empty():
		var dom: Dictionary = notre.get("home", {})
		var ext: Dictionary = notre.get("away", {})
		centre.add_child(_ecusson(dom.get("id"), 40))
		centre.add_child(_texte(str(dom.get("abbr", "")), 34, ENCRE))
		var score := _texte("%d - %d" % [int(dom.get("score", 0)), int(ext.get("score", 0))], 54, ENCRE)
		score.name = "MatchMultiplexBNotreScore"
		centre.add_child(score)
		centre.add_child(_texte(str(ext.get("abbr", "")), 34, ENCRE))
		centre.add_child(_ecusson(ext.get("id"), 40))
	centre.add_child(_pilule("FIN" if bool(notre.get("fini", false)) else "%d'" % int(j.get("minute", 0)), VERT, SOMBRE, 20, 0, 36))
	var droite := _case(0)
	droite.alignment = BoxContainer.ALIGNMENT_END
	barre.add_child(droite)
	for r: Variant in j.get("classement", []):
		if r is Dictionary and bool(r.get("nous", false)):
			var rang := int(r.get("rang", 0))
			var officiel: int = int(r.rangOfficiel) if r.get("rangOfficiel") != null else rang
			var place := _pilule("%dE" % rang, Color(VERT, 0.18) if rang <= officiel else Color(ROUGE, 0.18), VERT if rang <= officiel else ROUGE, 20, 0, 40)
			place.name = "MatchMultiplexBNotrePlace"
			if rang != officiel:
				var ligne := place.get_child(0) as Label
				place.remove_child(ligne)
				var h := HBoxContainer.new()
				h.add_theme_constant_override("separation", u(4))
				h.mouse_filter = Control.MOUSE_FILTER_IGNORE
				h.add_child(ligne)
				var fleche := Widgets.Fleche.new()
				fleche.delta = officiel - rang
				fleche.custom_minimum_size = Vector2(u(22), u(22))
				fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				h.add_child(fleche)
				place.add_child(h)
			droite.add_child(place)
	fermer_bouton = Button.new()
	fermer_bouton.name = "MatchMultiplexBRetour"
	fermer_bouton.text = "RETOUR AU TERRAIN"
	fermer_bouton.focus_mode = Control.FOCUS_ALL
	fermer_bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fermer_bouton.add_theme_font_override("font", CHIFFRES)
	fermer_bouton.add_theme_font_size_override("font_size", f(18))
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var st := _fond(Color(1, 1, 1, 0.10) if etat in ["hover", "pressed"] else Color(0, 0, 0, 0), 999)
		st.set_border_width_all(maxi(1, u(2)))
		st.border_color = ENCRE if etat != "normal" else ENCRE_2
		st.content_margin_left = u(18)
		st.content_margin_right = u(18)
		fermer_bouton.add_theme_stylebox_override(etat, st)
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: fermer_bouton.add_theme_color_override(etat, ENCRE)
	fermer_bouton.custom_minimum_size.y = u(40)
	fermer_bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fermer_bouton.pressed.connect(fermer)
	droite.add_child(fermer_bouton)
	return barre

func _nom_competition(id: String) -> String:
	var model: Variant = hote._dernier[0] if hote._dernier.size() > 0 else null
	if not model is Dictionary: return ""
	for division: Variant in model.get("leagues", []):
		if division is Dictionary and str(division.get("id", "")) == id:
			return str(division.get("name", division.get("label", "")))
	return ""

# --- courses --------------------------------------------------------------------

## Courses montrées : une par limite de zone (dernière place dedans, première dehors), deux places de part et d'autre ;
## courses qui se chevauchent fusionnées ; notre club hors de toutes : sa course (une place de part et d'autre).
## `zones` : [{from, to, kind, label}] du règlement. Sans zone : notre voisinage seulement.
static func decouper(n: int, zones: Array, nous: int) -> Array:
	var limites: Array = []
	for z: Variant in zones:
		if not z is Dictionary: continue
		var kind := str(z.get("kind", ""))
		var bonne := kind in BONNES
		var b := int(z.get("to", 0)) if bonne else int(z.get("from", 0)) - 1
		if b < 1 or b >= n: continue
		if limites.any(func(l: Dictionary): return int(l.apres) == b): continue
		limites.append({"apres": b, "kind": kind, "bonne": bonne, "label": str(z.get("label", ""))})
	limites.sort_custom(func(a: Dictionary, c: Dictionary): return int(a.apres) < int(c.apres))
	var blocs: Array = []
	for l: Dictionary in limites:
		var de := maxi(1, int(l.apres) - 1)
		var a := mini(n, int(l.apres) + 2)
		var dernier: Dictionary = blocs.back() if not blocs.is_empty() else {}
		if not dernier.is_empty() and de <= int(dernier.a):
			dernier.a = maxi(int(dernier.a), a)
			dernier.lignes.append(l)
			continue
		blocs.append({"de": de, "a": a, "lignes": [l], "titre": l.label if l.bonne else "Maintien", "kind": l.kind, "pivot": int(l.apres)})
	if nous > 0 and not blocs.any(func(bl: Dictionary): return nous >= int(bl.de) and nous <= int(bl.a)):
		var de_n := maxi(1, nous - 1)
		var a_n := mini(n, nous + 1)
		var bloc_n := {"de": de_n, "a": a_n, "lignes": [], "titre": "Milieu de tableau" if not blocs.is_empty() else "Classement", "kind": "", "pivot": nous}
		if blocs.is_empty():
			bloc_n.de = maxi(1, nous - 2)
			bloc_n.a = mini(n, nous + 2)
		# Rangs déjà montrés par une course voisine : retirés de la nôtre.
		for bl: Dictionary in blocs:
			if int(bl.a) >= int(bloc_n.de) and int(bl.a) < nous: bloc_n.de = int(bl.a) + 1
			if int(bl.de) <= int(bloc_n.a) and int(bl.de) > nous: bloc_n.a = int(bl.de) - 1
		blocs.append(bloc_n)
		blocs.sort_custom(func(x: Dictionary, y: Dictionary): return int(x.de) < int(y.de))
	return blocs

func _zone_du_rang(rang: int) -> String:
	for z: Variant in hote._zones_journee:
		if z is Dictionary and rang >= int(z.get("from", 0)) and rang <= int(z.get("to", 0)): return str(z.get("kind", ""))
	return ""

func _poser_courses(j: Dictionary, hauteur: float) -> void:
	var classement: Array = (j.get("classement", []) as Array).filter(func(r: Variant): return r is Dictionary) if j.get("classement") is Array else []
	if classement.is_empty():
		_poser_matchs(j, hauteur)
		return
	var nous := 0
	for r: Dictionary in classement:
		if bool(r.get("nous", false)): nous = int(r.get("rang", 0))
	var blocs := decouper(classement.size(), hote._zones_journee if hote._zones_journee is Array else [], nous)
	var lignes := 0
	for bl: Dictionary in blocs: lignes += int(bl.a) - int(bl.de) + 1
	var nb_traits := 0
	for bl: Dictionary in blocs: nb_traits += (bl.lignes as Array).size()
	var fixe := blocs.size() * (u(46) + u(30) + u(8)) + maxi(0, blocs.size() - 1) * u(12) + nb_traits * maxi(2, u(3))
	var haut_ligne := clampf((hauteur - fixe) / maxf(1.0, lignes), float(u(30)), float(u(58)))
	var matchs := _matchs_par_club(j)
	var faits: Array = j.get("faits", []) if j.get("faits") is Array else []
	for bl: Dictionary in blocs:
		var couleur: Color = TEINTES_ZONES.get(str(bl.kind), ENCRE)
		var panneau := PanelContainer.new()
		panneau.name = "MatchMultiplexBCourse%d" % courses.get_child_count()
		panneau.add_theme_stylebox_override("panel", _fond(PANNEAU, 10))
		panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		courses.add_child(panneau)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(v)
		var titre := _texte(str(bl.titre).to_upper(), 24, couleur)
		titre.name = "MatchMultiplexBCourseTitre"
		titre.custom_minimum_size.y = u(46)
		var marge_titre := MarginContainer.new()
		marge_titre.add_theme_constant_override("margin_left", u(16))
		marge_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marge_titre.add_child(titre)
		v.add_child(marge_titre)
		v.add_child(_entete_colonnes())
		var pivot := int(bl.pivot)
		var points_pivot := 0
		for r: Dictionary in classement:
			if int(r.get("rang", 0)) == pivot: points_pivot = int(r.get("points", 0))
		for rang in range(int(bl.de), int(bl.a) + 1):
			var r: Dictionary = classement[rang - 1]
			v.add_child(_ligne(r, rang - int(bl.de), haut_ligne, matchs, faits, int(r.get("points", 0)) - points_pivot))
			for l: Dictionary in bl.lignes:
				if int(l.apres) == rang and rang < int(bl.a): v.add_child(_pointilles(TEINTES_ZONES.get(str(l.kind), ENCRE)))
		var pied := Control.new()
		pied.custom_minimum_size.y = u(8)
		pied.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pied)

func _entete_colonnes() -> Control:
	var bande := PanelContainer.new()
	bande.add_theme_stylebox_override("panel", _fond(ENTETE))
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.custom_minimum_size.y = u(30)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for cote in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, u(16))
	marge.add_child(h)
	bande.add_child(marge)
	for i in COLONNES.size():
		var c := _case(COLONNES[i][1])
		var l := _texte(str(COLONNES[i][0]).to_upper(), 13, ENCRE_3)
		if i >= 5:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(l)
		h.add_child(c)
	return bande

## Match de chaque club (le nôtre compris) : score de son point de vue, adversaire.
func _matchs_par_club(j: Dictionary) -> Dictionary:
	var par_club := {}
	var tous: Array = (j.get("matchs", []) as Array).duplicate() if j.get("matchs") is Array else []
	if j.get("notre") is Dictionary: tous.append(j.notre)
	for m: Variant in tous:
		if not m is Dictionary or not m.get("home") is Dictionary or not m.get("away") is Dictionary: continue
		for cote in 2:
			var moi: Dictionary = m.home if cote == 0 else m.away
			var lui: Dictionary = m.away if cote == 0 else m.home
			par_club[cle(moi.get("id"))] = {"pour": int(moi.get("score", 0)), "contre": int(lui.get("score", 0)), "adversaire": lui, "match": m}
	return par_club

func _ligne(r: Dictionary, index: int, hauteur: float, matchs: Dictionary, faits: Array, ecart: int) -> Control:
	var cle_club := cle(r.get("clubId"))
	var ligne := PanelContainer.new()
	ligne.name = "MatchMultiplexBLigne_" + cle_club
	ligne.custom_minimum_size.y = roundi(hauteur)
	var nous := bool(r.get("nous", false))
	ligne.add_theme_stylebox_override("panel", _fond(NOUS if nous else (LIGNE_B if index % 2 else LIGNE_A)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for cote in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, u(16))
	marge.add_child(h)
	ligne.add_child(marge)
	var rang := int(r.get("rang", 0))
	# Rang (couleur de sa zone) et places gagnées ou perdues depuis le classement officiel.
	var c_rang := _case(COLONNES[0][1])
	var l_rang := _texte(str(rang), 24, TEINTES_ZONES.get(_zone_du_rang(rang), ENCRE))
	l_rang.custom_minimum_size.x = u(34)
	c_rang.add_child(l_rang)
	var delta := int(r.get("delta", 0))
	var fleche := Widgets.Fleche.new()
	fleche.delta = delta
	fleche.custom_minimum_size = Vector2(u(20), u(20))
	fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c_rang.add_child(fleche)
	if delta != 0: c_rang.add_child(_texte(str(absi(delta)), 16, VERT if delta > 0 else ROUGE))
	h.add_child(c_rang)
	var c_club := _case(COLONNES[1][1])
	c_club.add_child(_ecusson(r.get("clubId"), 30))
	c_club.add_child(_nom(str(r.get("nom", r.get("abbr", ""))), 22))
	h.add_child(c_club)
	# Son match : score de son point de vue (vert devant, rouge derrière, gris à égalité), puis l'adversaire.
	var c_match := _case(COLONNES[2][1])
	var m: Dictionary = matchs.get(cle_club, {})
	if not m.is_empty():
		var pour := int(m.pour)
		var contre := int(m.contre)
		c_match.add_child(_pilule("%d - %d" % [pour, contre], VERT if pour > contre else (ROUGE if pour < contre else GRIS), SOMBRE if pour != contre else ENCRE, 21, 92))
		var adv: Dictionary = m.adversaire
		c_match.add_child(_ecusson(adv.get("id"), 24))
		c_match.add_child(_texte(str(adv.get("abbr", "")), 20, ENCRE))
	h.add_child(c_match)
	var c_bonus := _case(COLONNES[3][1])
	if int(r.get("bonusOff", 0)) > 0: c_bonus.add_child(_pilule("BO", Color(JAUNE, 0.18), JAUNE, 14, 0, 24))
	if int(r.get("bonusDef", 0)) > 0: c_bonus.add_child(_pilule("BD", Color(VIOLET, 0.35), Color("b9b2ff"), 14, 0, 24))
	h.add_child(c_bonus)
	# Dernier fait du club (essai, points, bonus pris ou perdu), daté.
	var c_fait := _case(COLONNES[4][1])
	var dernier: Dictionary = {}
	for fait: Variant in faits:
		if fait is Dictionary and fait.get("type") != "zone" and cle(fait.get("clubId")) == cle_club: dernier = fait
	if not dernier.is_empty():
		var minute := _texte("%d'" % int(dernier.get("minute", 0)), 18, ENCRE_3)
		minute.custom_minimum_size.x = u(40)
		c_fait.add_child(minute)
		c_fait.add_child(_pilule_fait(dernier, 120))
	h.add_child(c_fait)
	var c_pts := _case(COLONNES[5][1])
	var l_pts := _texte(str(int(r.get("points", 0))), 28, ENCRE)
	l_pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l_pts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_pts.add_child(l_pts)
	h.add_child(c_pts)
	var c_ecart := _case(COLONNES[6][1])
	var l_ecart := _texte(("+" if ecart > 0 else "") + str(ecart), 22, VERT if ecart >= 0 else ROUGE)
	l_ecart.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l_ecart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_ecart.add_child(l_ecart)
	h.add_child(c_ecart)
	# Clic : la petite fenêtre du club, par-dessus.
	hote._cliquable_club(ligne, r.get("clubId"), _fond(Color(1, 1, 1, 0.08)))
	ligne.tooltip_text = ""
	return ligne

## Trait pointillé de la limite d'une zone, à sa couleur.
func _pointilles(couleur: Color) -> Control:
	var limite := Pointilles.new()
	limite.name = "MatchMultiplexBLimite"
	limite.couleur = couleur
	limite.epaisseur = maxf(2.0, u(3))
	limite.custom_minimum_size.y = maxi(2, u(3))
	limite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return limite

class Pointilles extends Control:
	var couleur := Color.WHITE
	var epaisseur := 3.0
	func _draw() -> void:
		var pas := epaisseur * 3.0
		var x := 0.0
		while x < size.x:
			draw_line(Vector2(x, size.y * 0.5), Vector2(minf(size.x, x + pas), size.y * 0.5), couleur, epaisseur)
			x += pas * 2.0

## Pilule d'un fait : essai (vert), points (bleu), bonus pris (jaune) ou perdu (gris), place gagnée ou perdue.
func _pilule_fait(fait: Dictionary, largeur: float) -> Control:
	var type := str(fait.get("type", ""))
	match type:
		"essai": return _pilule("ESSAI +%d" % int(fait.get("points", 5)), VERT, SOMBRE, 16, largeur, 28)
		"bonus":
			var mot := "BONUS OFF." if str(fait.get("bonus", "")) == "offensif" else "BONUS DÉF."
			return _pilule(mot, JAUNE, SOMBRE, 16, largeur, 28) if bool(fait.get("acquis", false)) else _pilule("– " + mot, GRIS, ENCRE_2, 16, largeur, 28)
		"zone":
			var monte := _monte(fait)
			return _pilule("%dE" % int(fait.get("rang", 0)), VERT if monte else ROUGE, SOMBRE, 16, largeur, 28)
		_: return _pilule("+%d" % int(fait.get("points", 0)), BLEU_FOND, BLEU, 16, largeur, 28)

## Un club qui entre dans une zone de tête ou sort d'une zone du bas monte ; l'inverse descend.
func _monte(fait: Dictionary) -> bool:
	var vers := str(fait.get("vers", "")) if fait.get("vers") != null else ""
	var de := str(fait.get("de", "")) if fait.get("de") != null else ""
	return _hauteur_zone(vers) < _hauteur_zone(de)

## Place d'une zone dans le classement (son premier rang) ; hors zone : juste sous la dernière zone de tête.
func _hauteur_zone(kind: String) -> float:
	var sous_la_tete := 0.0
	for z: Variant in hote._zones_journee:
		if not z is Dictionary: continue
		if str(z.get("kind", "")) == kind and not kind.is_empty(): return float(z.get("from", 0))
		if str(z.get("kind", "")) in BONNES: sous_la_tete = maxf(sous_la_tete, float(z.get("to", 0)) + 0.5)
	return sous_la_tete

func _libelle_zone(kind: String) -> String:
	for z: Variant in hote._zones_journee:
		if z is Dictionary and str(z.get("kind", "")) == kind: return str(z.get("label", ""))
	return ""

# --- sans classement (coupes, phases finales) : les autres matchs ---------------

func _poser_matchs(j: Dictionary, hauteur: float) -> void:
	var tous: Array = (j.get("matchs", []) as Array).filter(func(m: Variant): return m is Dictionary) if j.get("matchs") is Array else []
	var panneau := PanelContainer.new()
	panneau.name = "MatchMultiplexBCourse0"
	panneau.add_theme_stylebox_override("panel", _fond(PANNEAU, 10))
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	courses.add_child(panneau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(v)
	var titre := _texte("AUTRES MATCHS", 24, ENCRE)
	titre.name = "MatchMultiplexBCourseTitre"
	titre.custom_minimum_size.y = u(46)
	var marge_titre := MarginContainer.new()
	marge_titre.add_theme_constant_override("margin_left", u(16))
	marge_titre.add_child(titre)
	v.add_child(marge_titre)
	var haut_ligne := clampf((hauteur - u(46) - u(8)) / maxf(1.0, tous.size()), float(u(30)), float(u(58)))
	var faits: Array = j.get("faits", []) if j.get("faits") is Array else []
	for i in tous.size():
		var m: Dictionary = tous[i]
		var ligne := PanelContainer.new()
		ligne.name = "MatchMultiplexBMatch_%s" % str(m.get("id", i))
		ligne.custom_minimum_size.y = roundi(haut_ligne)
		ligne.add_theme_stylebox_override("panel", _fond(LIGNE_B if i % 2 else LIGNE_A))
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var marge := MarginContainer.new()
		for cote in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, u(16))
		marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(marge)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", u(12))
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marge.add_child(h)
		var dom: Dictionary = m.get("home", {})
		var ext: Dictionary = m.get("away", {})
		var minute := _texte("FIN" if bool(m.get("fini", false)) else "%d'" % int(m.get("minute", 0)), 18, ENCRE_3)
		minute.custom_minimum_size.x = u(48)
		h.add_child(minute)
		h.add_child(_ecusson(dom.get("id"), 30))
		var n_dom := _nom(str(dom.get("nom", dom.get("abbr", ""))), 22)
		n_dom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(n_dom)
		h.add_child(_pilule("%d - %d" % [int(dom.get("score", 0)), int(ext.get("score", 0))], GRIS, ENCRE, 21, 92))
		h.add_child(_nom(str(ext.get("nom", ext.get("abbr", ""))), 22))
		h.add_child(_ecusson(ext.get("id"), 30))
		var dernier: Dictionary = {}
		for fait: Variant in faits:
			if fait is Dictionary and fait.get("type") != "zone" and str(fait.get("matchId")) == str(m.get("id")): dernier = fait
		var c_fait := _case(COLONNES[4][1])
		if not dernier.is_empty():
			c_fait.add_child(_texte("%d'" % int(dernier.get("minute", 0)), 18, ENCRE_3))
			c_fait.add_child(_pilule_fait(dernier, 120))
		h.add_child(c_fait)
		v.add_child(ligne)

# --- Ça tombe ---------------------------------------------------------------------

## Fil des autres matchs, le plus récent en haut : essais, points, bonus offensif pris, places qui changent ; autant
## que la hauteur en tient (jamais de défilement). Bonus défensifs : seulement en « Dernier fait » (ils vont et viennent).
func _ca_tombe(j: Dictionary, hauteur: float) -> Control:
	var panneau := PanelContainer.new()
	panneau.name = "MatchMultiplexBCaTombe"
	panneau.add_theme_stylebox_override("panel", _fond(PANNEAU, 10))
	panneau.custom_minimum_size.x = u(436)
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(v)
	var tete := HBoxContainer.new()
	tete.custom_minimum_size.y = u(46)
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marge_tete := MarginContainer.new()
	for cote in ["left", "right"]: marge_tete.add_theme_constant_override("margin_" + cote, u(16))
	marge_tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge_tete.add_child(tete)
	v.add_child(marge_tete)
	var titre := _texte("ÇA TOMBE", 24, ENCRE)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(titre)
	tete.add_child(_pilule("%d'" % int(j.get("minute", 0)), Color(VERT, 0.2), VERT, 16, 0, 28))
	var notre_id := str((j.get("notre", {}) as Dictionary).get("id", "")) if j.get("notre") is Dictionary else ""
	var matchs := {}
	for m: Variant in j.get("matchs", []):
		if m is Dictionary: matchs[str(m.get("id"))] = m
	var liste: Array = []
	for fait: Variant in j.get("faits", []):
		if not fait is Dictionary or str(fait.get("matchId", "")) == notre_id and fait.get("type") != "zone": continue
		var type := str(fait.get("type", ""))
		if type in FAITS_COLONNE or type == "bonus" and str(fait.get("bonus", "")) == "offensif" and bool(fait.get("acquis", false)): liste.append(fait)
	liste.reverse()
	var place := int(floor((hauteur - u(46)) / float(u(75))))
	for i in mini(place, liste.size()):
		v.add_child(_fait(liste[i], i, matchs))
	return panneau

func _fait(fait: Dictionary, i: int, matchs: Dictionary) -> Control:
	var carte := PanelContainer.new()
	carte.name = "MatchMultiplexBFait%d" % i
	var st := _fond(LIGNE_B if i % 2 else LIGNE_A)
	st.border_width_left = u(4)
	st.border_color = VERT if i < 2 else Color(0, 0, 0, 0)
	st.content_margin_left = u(14)
	st.content_margin_right = u(14)
	carte.add_theme_stylebox_override("panel", st)
	carte.custom_minimum_size.y = u(75)
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", u(6))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(v)
	var haut := _case(0)
	var minute := _texte("%d'" % int(fait.get("minute", 0)), 20, ENCRE_3)
	minute.custom_minimum_size.x = u(36)
	haut.add_child(minute)
	haut.add_child(_ecusson(fait.get("clubId"), 24))
	var nom_club := _nom_classement(fait.get("clubId"))
	haut.add_child(_nom(nom_club if not nom_club.is_empty() else str(_club(fait.get("clubId")).get("name", "")), 20))
	v.add_child(haut)
	var bas := _case(0)
	var retrait := Control.new()
	retrait.custom_minimum_size.x = u(36)
	retrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bas.add_child(retrait)
	bas.add_child(_pilule_fait(fait, 104))
	var detail := ""
	if str(fait.get("type", "")) == "zone":
		var vers := str(fait.get("vers", "")) if fait.get("vers") != null else ""
		var de := str(fait.get("de", "")) if fait.get("de") != null else ""
		detail = _libelle_zone(vers) if not vers.is_empty() else "– " + _libelle_zone(de)
	else:
		var m: Dictionary = matchs.get(str(fait.get("matchId")), {})
		var score: Array = fait.get("score", []) if fait.get("score") is Array else []
		if not m.is_empty() and score.size() == 2:
			detail = "%s %d-%d %s" % [str(m.home.get("abbr", "")), int(score[0]), int(score[1]), str(m.away.get("abbr", ""))]
	bas.add_child(_nom(detail, 19, ENCRE_2))
	v.add_child(bas)
	return carte

## Nom d'un club lu dans le classement en direct (club absent des tableaux du modèle).
func _nom_classement(id: Variant) -> String:
	var j: Variant = hote.journee_vue
	if j is Dictionary:
		for r: Variant in j.get("classement", []):
			if r is Dictionary and cle(r.get("clubId")) == cle(id): return str(r.get("nom", ""))
		for m: Variant in j.get("matchs", []):
			if m is Dictionary:
				for cote: String in ["home", "away"]:
					if m.get(cote) is Dictionary and cle(m[cote].get("id")) == cle(id): return str(m[cote].get("nom", ""))
	return ""
