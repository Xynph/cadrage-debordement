extends RefCounted
## Petites fenêtres du point avec la direction (board_room_view.gd) : confiance, organisation et moyens en visuels
## (anneaux, tuiles chiffre, barres). Échap, ✕ ou clic à côté les ferment. La frise et les cartes de décision de
## l'ancienne salle (21/11/2026) sont parties avec elle le 07/12/2026 : la discussion les remplace.
## Les données viennent toutes de la projection du moteur (clubStrategy) : rien n'est calculé ici hors mise en forme.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const P = preload("res://ui/immersive08/pastilles_club.gd")
const TV = preload("res://ui/contextual/training_visuels.gd")
const JaugeAnneau = preload("res://ui/jauge_anneau.gd")
const BarreEmpilee = preload("res://ui/barre_empilee.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")

const ICONES_PRIORITE := {"performance": "trophy", "stabilite": "shield", "finances": "money", "effectif": "people"}
## Statut d'un jalon : mot, icône (forme) et couleur ; la couleur n'est jamais seule.
const STATUTS := {
	"pending": ["À suivre", "clock", Charte.MORAL],
	"met": ["Atteint", "check", Charte.GAIN],
	"missed": ["Manqué", "warning", Charte.PERTE],
	"unverified": ["Non vérifiable", "info", Charte.GRIS_VERT],
}

static func nombre(valeur: Variant) -> bool:
	return (valeur is int or valeur is float) and is_finite(float(valeur))

static func euros(valeur: Variant) -> String:
	return P.euros_courts(valeur) if nombre(valeur) else "—"

static func entier(valeur: Variant) -> String:
	return str(roundi(float(valeur))) if nombre(valeur) else "—"

static func statut(goal: Dictionary) -> Array:
	return STATUTS.get(str(goal.get("status", "")), ["Non renseigné", "info", Charte.GRIS_VERT])

## Valeur affichée d'une mesure de jalon (euros courts pour la trésorerie, « 3e » pour un rang).
static func mesure(type: String, valeur: Variant) -> String:
	if not nombre(valeur): return "—"
	if type == "cash": return euros(valeur)
	if type == "rank": return "%de" % roundi(float(valeur)) if roundi(float(valeur)) != 1 else "1er"
	return entier(valeur)

## Part atteinte d'un jalon, 0..1 (le rang se lit à l'envers : plus petit = mieux).
static func avancement(type: String, actuel: Variant, cible: Variant) -> float:
	if not nombre(actuel) or not nombre(cible): return 0.0
	var a := float(actuel)
	var c := float(cible)
	if type == "rank": return 1.0 if a > 0.0 and a <= c else (clampf(c / a, 0.0, 1.0) if a > 0.0 else 0.0)
	if c <= 0.0: return 1.0
	return clampf(a / c, 0.0, 1.0)

# --- Petites pièces --------------------------------------------------------------------------------

## Titre de section : icône + capitales, gris-vert (le doré reste à Continuer).
static func titre(texte: String, icone: String = "") -> HBoxContainer:
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not icone.is_empty(): rangee.add_child(TV.icone(icone, 18, Charte.IVOIRE_2))
	rangee.add_child(TV.texte(texte.to_upper(), 16, Charte.IVOIRE_2, C.BOLD))
	return rangee

## Bouton plat qui porte une carte (contenu) : survol, focus clavier, curseur main ; sans action, la carte reste neutre.
static func cliquable(contenu: Control, id: String, action: Callable, libelle: String, actif: bool = true) -> Control:
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not action.is_valid():
		contenu.name = id
		return contenu
	var bouton := Button.new()
	bouton.name = id
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.disabled = not actif
	bouton.set_meta("contextual_enabled", actif)
	bouton.set_meta("immersive_style_applied", true)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if actif else Control.CURSOR_ARROW
	bouton.tooltip_text = libelle
	bouton.accessibility_name = libelle
	var vide := StyleBoxFlat.new()
	vide.bg_color = Color.TRANSPARENT
	vide.set_corner_radius_all(Charte.RAYON_CARTE)
	var survol := vide.duplicate() as StyleBoxFlat
	survol.bg_color = Color(Charte.IVOIRE, .08)
	var focus := vide.duplicate() as StyleBoxFlat
	focus.set_border_width_all(2)
	focus.border_color = Charte.IVOIRE
	for etat in ["normal", "disabled"]: bouton.add_theme_stylebox_override(etat, vide)
	for etat in ["hover", "pressed"]: bouton.add_theme_stylebox_override(etat, survol)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.pressed.connect(action)
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bouton.add_child(marge)
	marge.add_child(contenu)
	var suivre := func() -> void: bouton.custom_minimum_size = marge.get_combined_minimum_size()
	marge.minimum_size_changed.connect(suivre)
	suivre.call()
	bouton.size_flags_horizontal = contenu.size_flags_horizontal
	bouton.size_flags_vertical = contenu.size_flags_vertical
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not actif: contenu.modulate = Color(1, 1, 1, .5)
	return bouton

## Anneau chiffré (JaugeAnneau) cliquable ; sans valeur connue, une tuile « — ».
static func anneau(valeur: Variant, legende: String, couleur: Color, id: String, action: Callable, diametre: float = 132.0, icone: String = "") -> Control:
	if not nombre(valeur): return P.tuile("—", legende, Charte.IVOIRE, Charte.PANNEAU_2, 34, id, false, action)
	var jauge := JaugeAnneau.new(float(valeur), legende, couleur, 100.0, icone)
	jauge.diametre = diametre
	jauge.custom_minimum_size = Vector2(C.px(diametre + 60.0), C.px(diametre + 46.0))
	return cliquable(jauge, id, action, "%s %s / 100" % [legende, entier(valeur)])

## Tuile chiffre (pastilles_club) avec pictogramme à gauche du chiffre.
static func tuile(valeur: String, legende: String, couleur: Color, icone: String, id: String, action: Callable, taille: int = 30) -> Control:
	var carte := TV.carte(Charte.PANNEAU_2.lerp(couleur, .12) if couleur != Charte.IVOIRE else Charte.PANNEAU_2, Charte.RAYON_CARTE, 12)
	carte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 2)
	carte.add_child(colonne)
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", 8)
	if not icone.is_empty(): haut.add_child(TV.icone(icone, roundi(taille * .7), couleur if couleur != Charte.IVOIRE else Charte.IVOIRE_2))
	var chiffre := TV.texte(valeur, taille, couleur, Charte.TITRE_EXTRA)
	chiffre.name = "Valeur"
	haut.add_child(chiffre)
	colonne.add_child(haut)
	var mot := TV.texte(legende.to_upper(), 14, Charte.IVOIRE_2, C.BOLD)
	mot.name = "Legende"
	colonne.add_child(mot)
	return cliquable(carte, id, action, "%s %s" % [valeur, legende])

## Barre d'avancement d'un jalon : rail, part atteinte en couleur, cran de la cible au bout.
class Barre extends Control:
	var part := 0.0
	var couleur := Charte.MORAL
	func _draw() -> void:
		var h := size.y
		draw_rect(Rect2(0, 0, size.x, h), Charte.PANNEAU_3)
		if part > 0.0: draw_rect(Rect2(0, 0, size.x * part, h), couleur)
		draw_rect(Rect2(size.x - 3, -3, 3, h + 6), Charte.IVOIRE)

static func barre(part: float, couleur: Color, hauteur: float = 10.0) -> Barre:
	var b := Barre.new()
	b.part = part
	b.couleur = couleur
	b.custom_minimum_size = Vector2(80, hauteur)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

# --- Petite fenêtre ------------------------------------------------------------------------------

static func fermer(vue: Control) -> void:
	var ancienne := vue.find_child("BoardRoomWindow", true, false)
	if ancienne != null:
		ancienne.get_parent().remove_child(ancienne)
		ancienne.queue_free()

## Petite fenêtre visuelle au centre : voile (clic à côté ferme), panneau, pictogramme + titre, ✕ ; Échap la ferme.
static func fenetre(vue: Control, titre_texte: String, icone: String, couleur: Color, contenu: Control, largeur: float = 620.0) -> void:
	fermer(vue)
	var calque := Control.new()
	calque.name = "BoardRoomWindow"
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	calque.mouse_filter = Control.MOUSE_FILTER_STOP
	vue.add_child(calque)
	var voile := Button.new()
	voile.name = "BoardRoomWindowVeil"
	voile.flat = false
	voile.focus_mode = Control.FOCUS_NONE
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(0, 0, 0, .5)
	for etat in ["normal", "hover", "pressed", "focus"]: voile.add_theme_stylebox_override(etat, fond)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.pressed.connect(func(): fermer(vue))
	calque.add_child(voile)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.add_child(centre)
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", Charte.ombrer(Charte.style_panneau(Charte.PANNEAU, Charte.RAYON_PANNEAU, 24), Charte.RAYON_PANNEAU))
	panneau.custom_minimum_size = Vector2(largeur, 0)
	panneau.mouse_filter = Control.MOUSE_FILTER_STOP
	centre.add_child(panneau)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 16)
	panneau.add_child(colonne)
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", 8)
	haut.add_child(TV.icone(icone, 28, couleur))
	var t := TV.texte(titre_texte.to_upper(), 24, Charte.IVOIRE, C.EXTRA_BOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	haut.add_child(t)
	var croix := Button.new()
	croix.name = "BoardRoomWindowClose"
	croix.text = "✕"
	croix.flat = true
	croix.tooltip_text = "Fermer"
	croix.add_theme_font_size_override("font_size", 22)
	croix.add_theme_color_override("font_color", Charte.IVOIRE_2)
	croix.pressed.connect(func(): fermer(vue))
	haut.add_child(croix)
	colonne.add_child(haut)
	colonne.add_child(contenu)
	PetiteFenetre.enregistrer(calque, func(): fermer(vue))

static func rangee(espace: int = 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", espace)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func colonne(espace: int = 12) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", espace)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Contenu : confiance de la direction (anneau) + bilan des jalons en tuiles + priorité en place.
static func contenu_confiance(confiance: Variant, board: Dictionary, priorites: Dictionary) -> Control:
	var c := colonne(14)
	var r := rangee(18)
	r.add_child(anneau(confiance, "Conseil", Charte.CONFIANCE, "BoardWindowTrust", Callable(), 190.0))
	var tuiles := GridContainer.new()
	tuiles.columns = 2
	tuiles.add_theme_constant_override("h_separation", 8)
	tuiles.add_theme_constant_override("v_separation", 8)
	tuiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var compte := {"met": 0, "pending": 0, "missed": 0, "unverified": 0}
	for goal: Dictionary in board.get("objectives", []): compte[str(goal.get("status", "pending"))] = int(compte.get(str(goal.get("status", "pending")), 0)) + 1
	for cle in ["met", "pending", "missed", "unverified"]:
		var e: Array = STATUTS[cle]
		tuiles.add_child(tuile(str(compte[cle]), e[0], e[2], e[1], "BoardWindowGoals_" + cle, Callable(), 28))
	r.add_child(tuiles)
	c.add_child(r)
	var p := str(board.get("priority", ""))
	if priorites.has(p):
		var ligne := rangee(8)
		ligne.add_child(TV.icone(ICONES_PRIORITE.get(p, "target"), 22, Charte.CONFIANCE))
		ligne.add_child(TV.texte("PRIORITÉ · " + str(priorites[p]).to_upper(), 18, Charte.IVOIRE, C.BOLD))
		c.add_child(ligne)
	return c

## Contenu : organisation (anneau), projets engagés, bilans archivés en barres par saison ; la règle derrière « i ».
static func contenu_organisation(board: Dictionary, saison: Callable) -> Control:
	var c := colonne(14)
	var r := rangee(18)
	r.add_child(anneau(board.get("organizationScore"), "Organisation", Charte.REPOS, "BoardWindowOrganization", Callable(), 190.0))
	var droite := colonne(10)
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var engages := 0
	for projet: Dictionary in board.get("projectOptions", []): if projet.get("used", false): engages += 1
	droite.add_child(tuile("%d / %d" % [engages, (board.get("projectOptions", []) as Array).size()], "Projets engagés", Charte.GAIN if engages > 0 else Charte.IVOIRE, "check", "BoardWindowProjects", Callable(), 28))
	var history: Array = board.get("history", [])
	var barres := rangee(10)
	if history.is_empty(): barres.add_child(TV.pastille("hourglass", "Premier bilan en fin de saison", Charte.IVOIRE_2, 14))
	for report: Dictionary in history.slice(maxi(0, history.size() - 5)):
		var col := colonne(4)
		var score := float(report.get("score", 0)) if nombre(report.get("score")) else 0.0
		var b := barre(score / 100.0, Charte.REPOS, 10)
		b.custom_minimum_size = Vector2(70, 10)
		col.add_child(TV.texte(entier(report.get("score")), 22, Charte.IVOIRE, Charte.TITRE_EXTRA))
		col.add_child(b)
		col.add_child(TV.texte(str(saison.call(report.get("season"))), 13, Charte.IVOIRE_2, C.BOLD))
		barres.add_child(col)
	droite.add_child(barres)
	r.add_child(droite)
	c.add_child(r)
	if not str(board.get("notice", "")).is_empty():
		var ligne := rangee(8)
		ligne.add_child(P.info(str(board.notice), "i", "BoardWindowOrganizationInfo"))
		c.add_child(ligne)
	return c

## Contenu : semaine type (revenus contre salaires + autres coûts), marge, semaines restantes, projection ; règle derrière « i ».
static func contenu_moyens(finance: Dictionary) -> Control:
	var c := colonne(14)
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 8)
	grille.add_theme_constant_override("v_separation", 8)
	var marge: Variant = null
	if nombre(finance.get("weeklyIncome")) and nombre(finance.get("weeklyCosts")): marge = float(finance.weeklyIncome) - float(finance.weeklyCosts)
	var signe := ("▲ " if float(marge) >= 0.0 else "▼ ") if nombre(marge) else ""
	grille.add_child(tuile(euros(finance.get("cash")), LF.libelle("tresorerie"), Charte.IVOIRE, "money", "BoardWindowCash", Callable(), 28))
	grille.add_child(tuile(signe + euros(marge), LF.intitule("marge"), (Charte.GAIN if float(marge) >= 0.0 else Charte.PERTE) if nombre(marge) else Charte.IVOIRE, "", "BoardWindowMargin", Callable(), 28))
	grille.add_child(tuile(entier(finance.get("remainingWeeks")), "Semaines restantes", Charte.IVOIRE, "calendar", "BoardWindowWeeks", Callable(), 28))
	c.add_child(grille)
	if nombre(finance.get("weeklyIncome")) and nombre(finance.get("weeklyCosts")):
		var salaires := float(finance.get("weeklyWages", 0)) if nombre(finance.get("weeklyWages")) else 0.0
		var k := func(x: float) -> int: return roundi(x / 1000.0)
		var revenus: int = k.call(float(finance.weeklyIncome))
		var autres: int = k.call(maxf(0.0, float(finance.weeklyCosts) - salaires))
		c.add_child(titre("Parts d’une semaine type", "money"))
		c.add_child(BarreEmpilee.new([{"valeur": revenus, "affichage": "%d k€ /sem." % revenus, "libelle": "revenus", "couleur": Charte.GAIN}]))
		c.add_child(BarreEmpilee.new([{"valeur": k.call(salaires), "affichage": "%d k€ /sem." % k.call(salaires), "libelle": "salaires", "couleur": Charte.INTENSIF}, {"valeur": autres, "affichage": "%d k€ /sem." % autres, "libelle": "autres coûts", "couleur": Charte.PERTE}]))
	var bas := rangee(8)
	var autres_apports: Variant = finance.projection.get("otherInflows") if finance.get("projection") is Dictionary else null
	if finance.has("budget") and nombre(autres_apports): bas.add_child(tuile(euros(autres_apports), LF.intitule("guichet"), Charte.GAIN if float(autres_apports) >= 0.0 else Charte.PERTE, "home", "BoardWindowOtherInflows", Callable(), 28))
	bas.add_child(tuile(euros(finance.get("finPrevue", finance.get("baseForecast"))), LF.libelle("fin_de_saison"), Charte.MORAL, "flag", "BoardWindowForecast", Callable(), 28))
	var notice := str(finance.get("notice", "")).replace("Montants de jeu fictifs.", "").strip_edges()
	if not notice.is_empty():
		var i := P.info(notice, "i", "BoardWindowFinanceInfo")
		i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bas.add_child(i)
	c.add_child(bas)
	return c
