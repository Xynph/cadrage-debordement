extends "res://ui/contextual/apres_match_verdict.gd"
## Après-match (apres_match.gd), morceau : colonne de gauche de l'écran « Bilan en chiffres » (choix C de Léo du
## 08/12/2026) : sept grandes barres comparées lues dans les statistiques du moteur, chaque statistique à levier porte
## son bouton vers l'écran où l'on agit (Consignes, Composition, Atelier touche, Entraînement), la statistique faible
## (nous moins bien qu'eux) est marquée ▼ ; puis le fil du score en escalier (une marche par point marqué, chaque marche
## cliquable : auteur, nature, score). Rien n'est inventé : une statistique absente du moteur n'a pas de ligne.
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← bilan ← classement ← apres_match.gd.

## Statistiques du bilan, dans l'ordre de la maquette : libellé du moteur, sens (1 : plus c'est haut, mieux c'est ;
## -1 : l'inverse) et levier (écran où l'on agit sur cette statistique).
const STATS := [
	{"cle": "possession", "label": "Possession", "sens": 1},
	{"cle": "territoire", "label": "Territoire", "sens": 1, "levier": "consignes"},
	{"cle": "metres", "label": "Mètres gagnés", "sens": 1},
	{"cle": "plaquages", "label": "Plaquages manqués", "sens": -1, "levier": "consignes"},
	{"cle": "melees", "label": "Mêlées conservées", "sens": 1, "levier": "composition"},
	{"cle": "touches", "label": "Touches conservées", "sens": 1, "levier": "touche"},
	{"cle": "penalites", "label": "Pénalités concédées", "sens": -1, "levier": "entrainement"},
]
const COULEUR_NOUS := Charte.VERT_CLAIR
const COULEUR_EUX := Charte.MORAL

## Barre comparée : part du club de gauche (0 à 1) à sa couleur, le reste à la couleur de l'autre, en pilule.
class Barre extends Control:
	var part := 0.5
	var gauche := Color.WHITE
	var droite := Color.WHITE
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 2 or r.size.y < 2: return
		var rayon := roundi(r.size.y / 2.0)
		var coupe := clampf(part, 0.0, 1.0) * r.size.x
		for cote in 2:
			var s := StyleBoxFlat.new()
			s.bg_color = gauche if cote == 0 else droite
			s.anti_aliasing = true
			var zone := Rect2(0, 0, coupe, r.size.y) if cote == 0 else Rect2(coupe, 0, r.size.x - coupe, r.size.y)
			if zone.size.x < 0.5: continue
			if cote == 0:
				s.corner_radius_top_left = rayon
				s.corner_radius_bottom_left = rayon
				if coupe >= r.size.x - 0.5:
					s.corner_radius_top_right = rayon
					s.corner_radius_bottom_right = rayon
			else:
				s.corner_radius_top_right = rayon
				s.corner_radius_bottom_right = rayon
				if coupe <= 0.5:
					s.corner_radius_top_left = rayon
					s.corner_radius_bottom_left = rayon
			draw_style_box(s, zone)
		# Filet de séparation entre les deux parts.
		if coupe > 1.0 and coupe < r.size.x - 1.0: draw_line(Vector2(coupe, 0), Vector2(coupe, r.size.y), Color(0.043, 0.082, 0.09), maxf(1.0, r.size.y / 12.0))

## Fil du score en escalier : une courbe par club (score cumulé), axes minutes et points. Les marches sont des boutons
## posés par l'écran (`marqueurs`), placés ici sur leur point.
class Fil extends Control:
	var series: Array = [[], []]
	var couleurs: Array = [Color.WHITE, Color.WHITE]
	var fin := 80.0
	var haut := 10.0
	var e := 1.0
	var police: Font
	var taille := 14
	var marqueurs: Array = []
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_PASS
	func zone() -> Rect2:
		var gauche := 36.0 * e
		var bas := 26.0 * e
		var dessus := 26.0 * e
		var droite := 18.0 * e
		return Rect2(gauche, dessus, maxf(10.0, size.x - gauche - droite), maxf(10.0, size.y - dessus - bas))
	func point(minute: float, score: float) -> Vector2:
		var z := zone()
		return z.position + Vector2(clampf(minute / fin, 0.0, 1.0) * z.size.x, z.size.y - clampf(score / haut, 0.0, 1.0) * z.size.y)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: placer()
	func placer() -> void:
		for m: Dictionary in marqueurs:
			var b := m.get("bouton") as Control
			if not is_instance_valid(b): continue
			b.position = point(float(m.minute), float(m.score)) - b.size / 2.0
		queue_redraw()
	func _draw() -> void:
		if police == null: return
		var z := zone()
		var grille := Color(0.153, 0.184, 0.184)
		var texte := Color(0.588, 0.588, 0.553)
		# Seconde période en fond très léger (au-delà de la 40e).
		var mi := point(40.0, 0.0).x
		draw_rect(Rect2(mi, z.position.y, z.end.x - mi, z.size.y), Color(1, 1, 1, 0.025))
		for s: float in [0.0, haut / 2.0, haut]:
			var y := point(0.0, s).y
			draw_line(Vector2(z.position.x, y), Vector2(z.end.x, y), grille, 1.0)
			var t := str(roundi(s))
			var l := police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			draw_string(police, Vector2(z.position.x - l - 8.0 * e, y + taille * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, texte)
		var m := 0.0
		while m <= fin + 0.1:
			var x := point(m, 0.0).x
			draw_line(Vector2(x, z.position.y), Vector2(x, z.end.y), grille, 1.0)
			var t := "%d′" % roundi(m)
			var l := police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			draw_string(police, Vector2(clampf(x - l / 2.0, 0.0, size.x - l), z.end.y + taille + 6.0 * e), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, texte)
			m += 20.0
		for k in 2:
			var pts: Array = series[k]
			if pts.size() < 2: continue
			var ligne := PackedVector2Array()
			for p: Vector2 in pts: ligne.append(point(p.x, p.y))
			draw_polyline(ligne, couleurs[k], maxf(2.0, 3.0 * e), true)
		for mk: Dictionary in marqueurs:
			var c := point(float(mk.minute), float(mk.score))
			var couleur: Color = couleurs[int(mk.equipe)]
			draw_circle(c, 7.0 * e, Color(0.043, 0.082, 0.09))
			draw_circle(c, 5.0 * e, couleur)
			var t := str(mk.get("etiquette", ""))
			if t.is_empty(): continue
			var dessus := int(mk.equipe) == 0
			var large := police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			# Dessous : à droite du trait vertical de la marche, qui sinon barre la minute.
			draw_string(police, Vector2(c.x - large / 2.0 if dessus else minf(c.x + 5.0 * e, size.x - large), c.y + (-10.0 * e if dessus else taille + 8.0 * e)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)

## Couleur d'un camp dans le bilan : notre équipe en vert clair, l'adversaire en bleu.
func couleur_camp(cote: int) -> Color:
	return COULEUR_NOUS if cote == _camp() else COULEUR_EUX

## Valeur d'une case de statistique du moteur : nombre (« 30 »), pourcentage (« 56% », « 52 % ») ou rapport (« 4 / 5 »).
## {} si la case est vide ou « — ». `comparable` : le nombre qui sert à la barre et à la comparaison (taux pour un rapport).
static func valeur_stat(v: Variant) -> Dictionary:
	if v is int or v is float: return {"texte": str(int(v)) if float(v) == floorf(float(v)) else str(v), "comparable": float(v), "rapport": false}
	var t := str(v).strip_edges().replace(" ", "").replace(char(0xA0), "").replace(char(0x202F), "").replace(",", ".")
	if t.is_empty() or t == "—" or t == "-": return {}
	if t.contains("/"):
		var morceaux := t.split("/")
		if morceaux.size() != 2 or not morceaux[0].is_valid_float() or not morceaux[1].is_valid_float(): return {}
		var n := float(morceaux[0])
		var d := float(morceaux[1])
		return {"texte": "%d/%d" % [int(n), int(d)], "comparable": n / d if d > 0.0 else -1.0, "rapport": true}
	var pourcent := t.ends_with("%")
	var nombre := t.trim_suffix("%")
	if not nombre.is_valid_float(): return {}
	var texte := (str(int(float(nombre))) if float(nombre) == floorf(float(nombre)) else nombre.replace(".", ",")) + (" %" if pourcent else "")
	return {"texte": texte, "comparable": float(nombre), "rapport": false}

## Ligne du moteur d'une statistique du bilan, {} si absente.
func ligne_stat(label: String) -> Dictionary:
	for r: Variant in _lignes_stats():
		if r is Dictionary and str(r.get("label", "")) == label: return r
	return {}

## Statistiques du bilan lisibles dans ce match : [{regle, valeurs [g, d], part, faible}].
func stats_bilan() -> Array:
	var sortie: Array = []
	for regle: Dictionary in STATS:
		var r := ligne_stat(str(regle.label))
		if r.is_empty(): continue
		var a := valeur_stat(r.get("home"))
		var b := valeur_stat(r.get("away"))
		if a.is_empty() or b.is_empty(): continue
		var va := maxf(0.0, float(a.comparable))
		var vb := maxf(0.0, float(b.comparable))
		var part := 0.5 if va + vb <= 0.0 else va / (va + vb)
		var faible := false
		if float(a.comparable) >= 0.0 and float(b.comparable) >= 0.0:
			var nous := float(a.comparable) if _camp() == 0 else float(b.comparable)
			var eux := float(b.comparable) if _camp() == 0 else float(a.comparable)
			faible = int(regle.sens) * (nous - eux) < 0.0
		sortie.append({"regle": regle, "valeurs": [a, b], "part": part, "faible": faible})
	return sortie

## Cible et libellé du levier d'une statistique ; le bouton de touche propose le créneau d'atelier quand le staff en a un.
func levier_stat(cle: String) -> Dictionary:
	match cle:
		"consignes": return {"cible": {"kind": "menu", "route": "Plan de jeu"}, "libelle": "Consignes"}
		"composition": return {"cible": {"kind": "menu", "route": "Composition"}, "libelle": "Composition"}
		"entrainement": return {"cible": {"kind": "training", "id": "team"}, "libelle": "Entraînement"}
		"touche":
			var bilan := bilan_touche()
			var cible: Dictionary = bilan.get("cible", {}) if bilan.get("cible") is Dictionary else {}
			return {"cible": cible if not cible.is_empty() else {"kind": "training", "id": "team"}, "libelle": "Atelier touche", "atelier": not cible.is_empty(), "info": info_touche(bilan)}
	return {}

## Petites largeurs (1280) : la colonne des boutons est masquée, chaque levier passe en puce sous son libellé.
func _compact() -> bool:
	return get_viewport_rect().size.x < 1500.0

func _bilan_chiffres(parent: VBoxContainer) -> void:
	var cadre := _panneau(Charte.PANNEAU, 20, 10)
	cadre.name = "ApresMatchBilan"
	parent.add_child(cadre)
	var col := _v(0)
	cadre.add_child(col)
	var titre := _h(14)
	titre.custom_minimum_size.y = _d(40)
	col.add_child(titre)
	titre.add_child(_texte("BILAN EN CHIFFRES", 22, Charte.IVOIRE, Charte.TITRE_EXTRA))
	titre.add_child(C.fill(Control.new()))
	var equipes: Array = _live().get("teams", [])
	for cote in 2:
		var club: Dictionary = equipes[cote] if cote < equipes.size() and equipes[cote] is Dictionary else {}
		var cle := _h(5)
		var carre := ColorRect.new()
		carre.color = couleur_camp(cote)
		carre.custom_minimum_size = Vector2(_d(10), _d(10))
		carre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		carre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cle.add_child(carre)
		cle.add_child(_texte(G.club_abbr(club) if _compact() else G.club_name(club), 13, couleur_camp(cote), Charte.TITRE_GRAS))
		titre.add_child(cle)
	var plus := _lien("Toutes les statistiques →", {"kind": "detail", "ouvert": true}, 14)
	plus.name = "ApresMatchVoirPlus"
	titre.add_child(plus)
	if not _entres().is_empty():
		var banc := _lien("Les finisseurs →", {"kind": "detail", "ouvert": true, "page": "finisseurs"}, 14)
		banc.name = "ApresFinisseursLien"
		titre.add_child(banc)
	var lignes := stats_bilan()
	if lignes.is_empty():
		var vide := _texte("Statistiques indisponibles pour ce match.", 15, Charte.IVOIRE_2)
		vide.name = "ApresMatchSansStats"
		col.add_child(vide)
		return
	var compact := _compact()
	for l: Dictionary in lignes: col.add_child(_ligne_bilan(l, compact))

func _ligne_bilan(l: Dictionary, compact: bool) -> PanelContainer:
	var regle: Dictionary = l.regle
	var faible := bool(l.faible)
	var ligne := PanelContainer.new()
	ligne.name = "ApresMatchStat_" + str(regle.cle)
	ligne.set_meta("faible", faible)
	var style := _fond(Color(0, 0, 0, 0), 0, 4)
	style.border_width_top = 1
	style.border_color = MenuJoueur.teinte_bloc(Charte.FILET)
	ligne.add_theme_stylebox_override("panel", style)
	ligne.custom_minimum_size.y = _d(56)
	var r := _h(14)
	ligne.add_child(r)
	# Sélection : aucun lien vers les écrans du club (consignes, composition, atelier, entraînement).
	var levier := {} if Amicaux.selection(_fixture()) else levier_stat(str(regle.get("levier", "")))
	var bouton: Button = null
	if not levier.is_empty():
		bouton = _bouton_levier(str(levier.libelle), levier.cible, faible, 12 if compact else 14)
		bouton.name = "ApresMatchAtelierTouche" if bool(levier.get("atelier", false)) else "ApresMatchStatLevier_" + str(regle.cle)
		if not str(levier.get("info", "")).is_empty(): _aide(bouton, str(levier.info))
		_cibles_posees.append(levier.cible)
	var case_libelle := _v(2)
	case_libelle.alignment = BoxContainer.ALIGNMENT_CENTER
	case_libelle.custom_minimum_size.x = _d(220)
	r.add_child(case_libelle)
	var tete := _h(6)
	case_libelle.add_child(tete)
	if faible: tete.add_child(_triangle(false, Charte.PERTE, 12))
	var libelle := _texte(str(regle.label).to_upper(), 17, Charte.PERTE if faible else Charte.IVOIRE, Charte.TITRE_GRAS)
	libelle.name = "Libelle"
	tete.add_child(libelle)
	if compact and bouton != null:
		bouton.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		case_libelle.add_child(bouton)
	var valeurs: Array = l.valeurs
	for cote in 2:
		if cote == 1:
			var barre := Barre.new()
			barre.name = "Barre"
			barre.part = float(l.part)
			barre.gauche = Charte.PERTE if faible and _camp() == 0 else couleur_camp(0)
			barre.droite = Charte.PERTE if faible and _camp() == 1 else couleur_camp(1)
			barre.custom_minimum_size.y = _d(26)
			barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			C.fill(barre)
			r.add_child(barre)
		var nous := cote == _camp()
		var v := _texte(str(valeurs[cote].texte), 30, Charte.PERTE if faible and nous else couleur_camp(cote), Charte.TITRE_EXTRA)
		v.name = "Valeur%d" % cote
		if str(regle.cle) == "touches" and nous: v.name = "ApresMatchToucheMesure"
		v.custom_minimum_size.x = _d(92)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if cote == 0 else HORIZONTAL_ALIGNMENT_LEFT
		r.add_child(v)
	if not compact:
		var case_bouton := CenterContainer.new()
		case_bouton.custom_minimum_size.x = _d(176)
		case_bouton.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if bouton != null: case_bouton.add_child(bouton)
		r.add_child(case_bouton)
	return ligne

## Fil du score en escalier depuis `direct.marques` (minute, club, score après la marque). Sans marques cohérentes avec le
## score final, pas de fil (aucune courbe inventée).
func _fil_du_score(parent: VBoxContainer) -> void:
	var marques: Variant = _direct().get("marques")
	var score: Array = _live().get("score", [0, 0])
	if not marques is Array: return
	var liste: Array = (marques as Array).filter(func(m: Variant): return m is Dictionary and m.get("score") is Array and (m.score as Array).size() == 2 and int(m.get("equipe", -1)) in [0, 1])
	if liste.is_empty() and score.size() == 2 and int(score[0]) + int(score[1]) > 0: return
	var cadre := _panneau(Charte.PANNEAU, 20, 10)
	cadre.name = "ApresMatchFil"
	C.fill(cadre, true)
	_fil_cadre = cadre
	parent.add_child(cadre)
	var col := _v(4)
	cadre.add_child(col)
	var titre := _h(14)
	titre.custom_minimum_size.y = _d(36)
	col.add_child(titre)
	titre.add_child(_texte("FIL DU SCORE", 22, Charte.IVOIRE, Charte.TITRE_EXTRA))
	titre.add_child(C.fill(Control.new()))
	_souvenir(titre)
	titre.add_child(C.fill(Control.new()))
	var journal := _lien("Journal du match →", {"kind": "detail", "ouvert": true}, 14)
	journal.name = "ApresMatchJournalLien"
	titre.add_child(journal)
	var fil := Fil.new()
	fil.name = "ApresMatchFilCourbe"
	fil.e = _e
	fil.police = Charte.TITRE_GRAS
	fil.taille = _f(14)
	fil.couleurs = [couleur_camp(0), couleur_camp(1)]
	fil.custom_minimum_size.y = _d(150)
	C.fill(fil, true)
	col.add_child(fil)
	var derniere := 0.0
	var plafond := 0
	for m: Dictionary in liste:
		derniere = maxf(derniere, float(m.get("minute", 0)))
		plafond = maxi(plafond, maxi(int(m.score[0]), int(m.score[1])))
	for s: Variant in score: plafond = maxi(plafond, int(s))
	var decision: Variant = _live().get("decision")
	var prolongation := decision is Dictionary and bool(decision.get("extraTime", false))
	# La courbe s'arrête au coup de sifflet (arrêts de jeu compris) ; 100 minutes seulement après prolongation.
	fil.fin = maxf(100.0, ceilf(derniere / 10.0) * 10.0) if prolongation else maxf(80.0, ceilf(derniere))
	fil.haut = maxf(10.0, ceilf(plafond / 10.0) * 10.0)
	var courant := [0, 0]
	var series: Array = [[Vector2.ZERO], [Vector2.ZERO]]
	var equipes: Array = _live().get("teams", [])
	var n := 0
	for m: Dictionary in liste:
		var k := int(m.equipe)
		var minute := float(m.get("minute", 0))
		var apres := int(m.score[k])
		series[k].append(Vector2(minute, courant[k]))
		series[k].append(Vector2(minute, apres))
		courant[k] = apres
		var club: Dictionary = equipes[k] if k < equipes.size() and equipes[k] is Dictionary else {}
		var b := _marqueur(m, k, club, n)
		fil.add_child(b)
		fil.marqueurs.append({"bouton": b, "minute": minute, "score": apres, "equipe": k, "etiquette": str(m.get("horloge", "%d′" % int(minute))).trim_suffix("'")})
		n += 1
	for k in 2: series[k].append(Vector2(fil.fin, courant[k]))
	fil.series = series

## Marche du fil : bouton rond sur le point (infobulle : minute, nature, auteur, transformation, score). Notre joueur :
## sa fiche ; adversaire : sa mini-fiche (bascule, l'écran reste) ; essai de pénalité (sans auteur) : l'infobulle seule.
func _marqueur(m: Dictionary, cote: int, club: Dictionary, index: int) -> Control:
	var id := str(m.get("joueur", "")) if m.get("joueur") != null else ""
	var nom := str(m.get("nom", ""))
	var morceaux: Array[String] = [str(m.get("horloge", "%d′" % int(m.get("minute", 0)))), nature_marque(m)]
	if not nom.is_empty(): morceaux.append(nom)
	var buteur: Variant = m.get("buteur")
	if buteur is Dictionary and not str(buteur.get("nom", "")).is_empty(): morceaux.append("transf. " + str(buteur.nom))
	morceaux.append("%d–%d" % [int(m.score[0]), int(m.score[1])])
	var aide := " · ".join(PackedStringArray(morceaux))
	var cote_px := maxf(16.0, _d(22))
	var a_nous := cote == _camp() and not id.is_empty() and _dans_effectif(id)
	var b: Control
	if a_nous:
		var lien := _lien("", {"kind": "player", "id": id}, 12)
		b = lien
	elif not id.is_empty() and club.get("id") != null:
		var bouton := Button.new()
		bouton.focus_mode = Control.FOCUS_ALL
		bouton.set_meta("fiche_adverse", id)
		bouton.set_meta("carte_clic", true)
		bouton.set_meta("contextual_enabled", true)
		bouton.pressed.connect(func():
			var ouverte := get_node_or_null("MiniFicheAdverse")
			if ouverte != null and ouverte.get_meta("ancre", null) == bouton: cacher_fiche_adverse()
			else: montrer_fiche_adverse(bouton, id, nom, club, cote))
		bouton.tree_exiting.connect(cacher_fiche_adverse)
		b = bouton
	else:
		b = Control.new()
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.name = "ApresMatchMarque%d" % index
	b.set_meta("nature", nature_marque(m))
	b.set_meta("equipe", cote)
	b.set_meta("joueur", id)
	b.custom_minimum_size = Vector2(cote_px, cote_px)
	b.size = Vector2(cote_px, cote_px)
	if b is Button:
		var vide := StyleBoxEmpty.new()
		for look in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(look, vide)
		var anneau := StyleBoxFlat.new()
		anneau.draw_center = false
		anneau.border_color = Charte.IVOIRE
		anneau.set_border_width_all(2)
		anneau.set_corner_radius_all(Charte.RAYON_PILULE)
		anneau.anti_aliasing = true
		b.add_theme_stylebox_override("hover", anneau)
		var focus := anneau.duplicate() as StyleBoxFlat
		focus.border_color = Charte.OR
		b.add_theme_stylebox_override("focus", focus)
		(b as Button).text = ""
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not (b as Button).disabled else Control.CURSOR_FORBIDDEN
	if b.has_meta("indisponible"): _aide(b, aide)
	else: b.tooltip_text = aide
	return b
