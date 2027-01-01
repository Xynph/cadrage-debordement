extends RefCounted
## Note du conseil en lettre (revue FM27, idée n° 8 ; option B « carnet de notes » choisie par Léo le 22/11/2026).
## Panneau « Le conseil » de Club › Vue d'ensemble : grande lettre de la confiance (clic = petite fenêtre de la note et de
## ses bilans en lignes), courbe de la confiance, une ligne par domaine (poids, aujourd'hui, tendance ▲ / ▼, écran).
## Installations : pastille d'état et pictogramme coloré par ligne.
## Données du moteur : confiance (meta.trust) et bilans (finance.boardHistory : results, finances, youth, supporters sur
## 100 ; supporters = humeur des supporters, absente des bilans d'avant le 23/11/2026).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Visuel = preload("res://ui/strategy_visuals.gd")
const P = preload("res://ui/immersive08/projection.gd")

## Barème validé par Léo (22/11/2026) : lettre de la confiance sur 100, alignée sur les paliers Solide (70+), Fragile
## (40-69) et Menacé (0-39).
const BAREME := [[92, "A+"], [85, "A"], [78, "A−"], [74, "B+"], [70, "B"], [65, "B−"], [60, "C+"], [50, "C"], [40, "C−"], [30, "D+"], [20, "D"], [10, "D−"], [0, "E"]]
## Avis d'un domaine : ▲ à partir de 65, ▼ sous 45 (notes du bilan sur 100).
const ELOGE := 65
const CRITIQUE := 45
## Domaines et poids du bilan du moteur (dist/career-integration.js, CAREER_BOARD_WEIGHTS_FANS : l'humeur des
## supporters compte pour 10 %, choix de Léo du 23/11/2026).
## Notre jeu (avis du conseil sur notre style, revue FM27 n° 31, choix de Léo du 23/11/2026) : 15 %, résultats 50 %,
## finances 15 % (CAREER_BOARD_WEIGHTS_FANS_JEU) ; absent des bilans d'avant.
const DOMAINES := [["results", "Résultats", 50], ["finances", "Finances", 15], ["youth", "Formation", 10], ["supporters", "Supporters", 10], ["jeu", "Notre jeu", 15]]
const COURTS := {"results": "Résultats", "finances": "Finances", "youth": "Jeunes", "supporters": "Public", "jeu": "Jeu"}
## Hauteur d'une ligne de domaine (cinq lignes dans le panneau « Le conseil » de la Vue d'ensemble).
const LIGNE_DOMAINE := 54.0

static func journee_bilan(bilan: Dictionary) -> int:
	return int(bilan.competitionRound) + 1

## `saison` : saison affichée ; le bilan d'une autre saison est précédé de la sienne (« 2026-2027 J3 »), sauf en court.
static func periode_bilan(bilan: Dictionary, court: bool = false, saison: int = 0) -> String:
	var periode := ""
	if not str(bilan.get("fixtureId", "")).is_empty(): periode = "J%s" % G.n(journee_bilan(bilan))
	elif court: periode = "sem. %s" % G.n(int(bilan.round) + 1)
	else: periode = "Semaine %s" % G.n(int(bilan.round) + 1)
	if not court and saison_passee(bilan, saison): return "%s %s" % [G.season_label(bilan.get("season")), periode]
	return periode

static func saison_passee(bilan: Dictionary, saison: int) -> bool:
	return saison > 0 and int(bilan.get("season", saison)) != saison

static func lettre(valeur: Variant) -> String:
	if not (valeur is int or valeur is float): return "—"
	for palier: Array in BAREME:
		if float(valeur) >= float(palier[0]): return str(palier[1])
	return "E"

## Couleur de la lettre : vert foncé (A), vert (B+, B), citron (B−, C+), orange (C, C−), rouge (D, E).
static func couleur(valeur: Variant) -> Color:
	if not (valeur is int or valeur is float): return Charte.GRIS_VERT
	var v := float(valeur)
	if v >= 78: return Charte.NOTE_EXCELLENTE
	if v >= 70: return Charte.CONDITION
	if v >= 60: return Charte.ATTRIBUT_55
	if v >= 40: return Charte.INTENSIF
	return Charte.PERTE

static func encre(valeur: Variant) -> Color:
	return Color.WHITE if (valeur is int or valeur is float) and float(valeur) >= 78 else Charte.ENCRE

static func palier(valeur: Variant) -> String:
	if not (valeur is int or valeur is float): return ""
	return "Solide" if float(valeur) >= 70 else ("Fragile" if float(valeur) >= 40 else "Menacé")

## Mot du palier à la soirée de fin de saison : quand tous les objectifs du conseil sont tenus, une confiance de 40 à 69 ne
## se lit plus « Fragile » (recette du 15/12 : 64/100 avec tous les objectifs tenus) mais « Satisfait ».
static func palier_saison(valeur: Variant, tenus: int, total: int) -> String:
	var mot := palier(valeur)
	return "Satisfait" if mot == "Fragile" and total > 0 and tenus >= total and float(valeur) >= 50 else mot

static func avis(note: Variant) -> String:
	if not (note is int or note is float): return "neutre"
	return "up" if float(note) >= ELOGE else ("down" if float(note) < CRITIQUE else "neutre")

static func _signe(valeur: int) -> String:
	return "+%d" % valeur if valeur > 0 else ("−%d" % absi(valeur) if valeur < 0 else "0")

static func _vers_jalons(app: Control) -> void:
	app.management_ui.immersive08_strategy_tab = 1
	app._navigate("Stratégie")

## Domaine Supporters : Club › Direction › Supporters (les tribunes et l'humeur).
static func _vers_supporters(app: Control) -> void:
	app.management_ui.immersive08_strategy_tab = 2
	app._navigate("Stratégie")

## Domaine Notre jeu : Club › Notre jeu.
static func _vers_jeu(app: Control) -> void:
	app.management_ui.erase("club_page")
	app.management_ui["immersive08_club_tab"] = "jeu"
	app._navigate("Club")

# --- Formes ------------------------------------------------------------------------------------------------------------

## Flèche ▲ verte (éloge), ▼ rouge (critique) ou tiret gris (neutre) : la forme porte le sens, jamais la couleur seule.
class Fleche extends Control:
	var genre := "up"
	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) / 2.0
		match genre:
			"up": draw_colored_polygon(PackedVector2Array([o + Vector2(s * .5, s * .14), o + Vector2(s * .9, s * .82), o + Vector2(s * .1, s * .82)]), Charte.GAIN)
			"down": draw_colored_polygon(PackedVector2Array([o + Vector2(s * .1, s * .18), o + Vector2(s * .9, s * .18), o + Vector2(s * .5, s * .86)]), Charte.PERTE)
			_: draw_line(o + Vector2(s * .22, s * .5), o + Vector2(s * .78, s * .5), Charte.GRIS_VERT, maxf(1.5, s * .12))

static func fleche(parent: Control, zone: Rect2, genre: String) -> Fleche:
	var f := Fleche.new()
	f.genre = genre
	f.name = "Fleche_" + genre
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	D.place(f, zone)
	return f

## Pastille arrondie de la lettre (fond à la couleur, lettre en Anton, encre lisible).
static func disque(parent: Control, zone: Rect2, valeur: Variant, taille: int) -> Panel:
	var fond := D.rect(parent, zone, couleur(valeur), int(zone.size.y / 2.0))
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := D.text(fond, zone.size.x / 2.0, zone.size.y * .5 + taille * .36, lettre(valeur), taille, encre(valeur), 700, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", Charte.TITRE_FICHE)
	l.name = "Lettre"
	return fond

static func _ligne(parent: Control, zone: Rect2, id: String, nom: String, action: Callable) -> Button:
	var rangee := Button.new()
	rangee.name = id
	Kit.styler_ligne(rangee, Color.TRANSPARENT)
	rangee.accessibility_name = nom
	rangee.pressed.connect(action)
	parent.add_child(rangee)
	D.place(rangee, zone)
	return rangee

## Courbe de la confiance, bilan après bilan (du plus ancien au plus récent).
class Courbe extends Control:
	var valeurs: Array = []
	var teinte := Charte.IVOIRE_2
	func _draw() -> void:
		var n := valeurs.size()
		if n < 2: return
		var pts := PackedVector2Array()
		for i in n:
			pts.append(Vector2((size.x - 6.0) * float(i) / float(n - 1) + 3.0, size.y - 4.0 - (size.y - 8.0) * clampf(float(valeurs[i]) / 100.0, 0.0, 1.0)))
		draw_polyline(pts, teinte, maxf(1.5, size.y * .08), true)
		draw_circle(pts[n - 1], maxf(2.5, size.y * .1), teinte)

# --- Petite fenêtre : la lettre et ses bilans ---------------------------------------------------------------------------

const FAMILLES := [["A", 78, "78 et plus"], ["B", 65, "65 à 77"], ["C", 40, "40 à 64"], ["D", 10, "10 à 39"], ["E", 0, "moins de 10"]]

static func fenetre_lettre(app: Control, confiance: Variant, historique: Array, lier: Callable = Callable()) -> Control:
	# Aucun bilan rendu : le président, l'échelle, la date du premier bilan et les domaines jugés (conseil_attente.gd).
	if historique.is_empty(): return Visuel.petite_fenetre(app, "ConseilFenetreLettre", "Note du conseil · %s" % lettre(confiance), [load("res://ui/immersive08/conseil_attente.gd").bloc(app, confiance, FAMILLES, DOMAINES)])
	var tuiles: Array = []
	for famille: Array in FAMILLES:
		var actuelle := lettre(confiance).begins_with(str(famille[0]))
		var t := Pastilles.tuile(str(famille[0]), str(famille[2]), couleur(int(famille[1]) + 1) if actuelle else Charte.IVOIRE_2, Charte.PANNEAU_2, 44 if actuelle else 30, "ConseilFamille_" + str(famille[0]))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tuiles.append(t)
	var blocs: Array = [Visuel.rangee(tuiles)]
	if not historique.is_empty():
		var barres: Array = []
		for i in range(mini(8, historique.size()) - 1, -1, -1):
			var b: Dictionary = historique[i]
			barres.append({"valeur": b.after, "maximum": 100, "montant": "%s · %s" % [lettre(b.after), G.n(b.after)], "critere": periode_bilan(b, false, int(app.model.get("meta", {}).get("season", 0))), "couleur": couleur(b.after)})
		var histo := Visuel.Histogramme.new(barres, 180)
		histo.name = "ConseilHistogramme"
		blocs.append(histo)
		# Les bilans en lignes : le résultat du match de la journée ouvre sa fiche ; la fenêtre se ferme au clic.
		var table := Control.new()
		table.custom_minimum_size = Vector2(1100, 260) * C.density
		var fermer := func():
			var fenetre := app.get_node_or_null("ConseilFenetreLettre")
			if fenetre != null:
				fenetre.remove_from_group(&"petite_fenetre")
				fenetre.queue_free()
		bilans(table, app, historique, 0, 0, 1100, lier, fermer)
		blocs.append(table)
	return Visuel.petite_fenetre(app, "ConseilFenetreLettre", "Note du conseil · %s" % lettre(confiance), blocs)

# --- Le conseil : lettre et domaines -----------------------------------------------------------------------------------

## Dernier mouvement d'un domaine entre les deux derniers bilans.
static func tendance(historique: Array, cle: String) -> String:
	if historique.size() < 2 or historique[0].get(cle) == null or historique[1].get(cle) == null: return "neutre"
	var ecart := float(historique[0][cle]) - float(historique[1][cle])
	return "up" if ecart > 0.0 else ("down" if ecart < 0.0 else "neutre")

## Situation actuelle d'un domaine, lue dans le jeu (« — » quand il n'a rien à dire).
static func situation(cle: String, app: Control, strategie: Dictionary) -> String:
	var finance: Dictionary = strategie.get("finance", {})
	match cle:
		"results": return P.rank_ordinal(app.model.get("club", {}))
		"finances":
			var verdict: Dictionary = load("res://ui/immersive08/finance_canvas.gd").verdict(app, app.model.get("finance", {}), finance)
			return str(verdict.mot) if int(verdict.palier) >= 0 else "—"
		"youth": return str(etat_installation("ClubFacilityAcademy", app, finance, strategie).get("mot", "—"))
		"supporters": return str(etat_installation("ClubFacilityStadium", app, finance, strategie).get("mot", "—"))
		"jeu":
			var jeu: Variant = app.model.get("clubLife", {}).get("conseilJeu")
			return lettre(jeu.get("note")) if jeu is Dictionary and bool(jeu.get("available", false)) else "—"
	return "—"

## Zone du panneau : grande lettre, mot et courbe de la confiance, puis un domaine par ligne
## (poids, aujourd'hui, tendance, écran).
static func conseil(panneau: Control, app: Control, strategie: Dictionary, largeur: float, lier: Callable = Callable()) -> void:
	var finance: Dictionary = strategie.get("finance", {})
	var confiance: Variant = app.model.meta.get("trust")
	var historique: Array = finance.get("boardHistory", [])
	var bouton := Button.new()
	bouton.name = "ConseilLettre"
	bouton.flat = false
	for etat in ["normal", "hover", "pressed"]:
		bouton.add_theme_stylebox_override(etat, C.box(couleur(confiance).lightened(.08 if etat != "normal" else 0.0), Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = "Note du conseil %s · confiance %s sur 100" % [lettre(confiance), G.n(confiance) if confiance != null else "—"]
	bouton.pressed.connect(func(): fenetre_lettre(app, confiance, historique, lier))
	panneau.add_child(bouton)
	D.place(bouton, Rect2(24, 64, 100, 100))
	var grande := D.text(bouton, 50, 74, lettre(confiance), 62, encre(confiance), 700, 100, HORIZONTAL_ALIGNMENT_CENTER)
	grande.add_theme_font_override("font", Charte.TITRE_FICHE)
	grande.name = "Lettre"
	var mot := D.text(panneau, 144, 102, ("Confiance %s" % palier(confiance).to_lower()).to_upper() if confiance != null else "—", 30, couleur(confiance), 800, 420)
	mot.add_theme_font_override("font", Charte.TITRE_GRAS)
	mot.name = "ClubTrustWord"
	Kit.texte(panneau, 144, 142, "%s / 100" % G.n(confiance) if confiance != null else "—", Charte.IVOIRE_2, 110, 19).name = "ClubTrustValue"
	var apres: Array = []
	for j in range(mini(8, historique.size()) - 1, -1, -1):
		if historique[j].get("after") != null: apres.append(historique[j].after)
	if apres.size() >= 2:
		var courbe := Courbe.new()
		courbe.name = "ClubTrustCurve"
		courbe.valeurs = apres
		courbe.teinte = couleur(confiance)
		courbe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(courbe)
		D.place(courbe, Rect2(264, 120, 220, 34))
	for colonne: Array in [["Domaine", 50.0, 180.0], ["Poids", 228.0, 130.0], ["Aujourd’hui", 448.0, 190.0], ["Tendance", 652.0, 120.0]]:
		Kit.etiquette(panneau, float(colonne[1]), 198, str(colonne[0]), float(colonne[2]))
	D.line(panneau, Vector2(24, 208), Vector2(largeur - 24, 208), Charte.FILET)
	var actions := {"results": func(): app._navigate("Classements"), "finances": func(): app._navigate("Finances"), "youth": func(): app._navigate("Centre"), "supporters": func(): _vers_supporters(app), "jeu": func(): _vers_jeu(app)}
	var liens := {"results": "Classement", "finances": "Finances", "youth": "Centre", "supporters": "Supporters", "jeu": "Notre jeu"}
	var teintes := {"results": Pastilles.BLEU, "finances": Pastilles.VERT, "youth": Pastilles.TURQUOISE, "supporters": Pastilles.ORANGE, "jeu": Pastilles.VIOLET}
	for i in DOMAINES.size():
		var dom: Array = DOMAINES[i]
		var cle := str(dom[0])
		var haut := 212.0 + i * LIGNE_DOMAINE
		if i > 0: D.line(panneau, Vector2(24, haut), Vector2(largeur - 24, haut), Charte.FILET)
		var rangee := _ligne(panneau, Rect2(16, haut + 2, largeur - 32, LIGNE_DOMAINE - 4), "ConseilDomaine_" + cle, str(dom[1]), actions[cle])
		D.rect(rangee, Rect2(10, 20, 12, 12), teintes[cle], 6)
		var nom := Kit.texte(rangee, 34, 33, str(dom[1]), Charte.IVOIRE, 172, 20)
		nom.add_theme_font_override("font", Kit.texte_gras())
		D.rect(rangee, Rect2(212, 22, 130, 9), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		D.rect(rangee, Rect2(212, 22, 130 * float(dom[2]) / 50.0, 9), teintes[cle], Charte.RAYON_PILULE)
		Kit.texte(rangee, 420, 33, "%d %%" % int(dom[2]), Charte.IVOIRE_2, 72, 18, HORIZONTAL_ALIGNMENT_RIGHT)
		Kit.texte(rangee, 432, 33, situation(cle, app, strategie), Charte.IVOIRE, 200, 19).name = "ConseilSituation_" + cle
		fleche(rangee, Rect2(660, 15, 22, 22), tendance(historique, cle))
		Kit.texte(rangee, largeur - 44, 33, "%s →" % liens[cle], Charte.IVOIRE_2, 200, 18, HORIZONTAL_ALIGNMENT_RIGHT)

## Bilans en lignes : journée, lettre, évolution, résultat du match (`lier` : ovale et lien vers la fiche du match), puis
## flèche et lettre par domaine. Une ligne sans match ouvre le suivi des objectifs.
static func bilans(panneau: Control, app: Control, historique: Array, x: float, y: float, largeur: float, lier: Callable = Callable(), fermer: Callable = Callable()) -> void:
	var bloc := Control.new()
	bloc.name = "ClubTrustTable"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(bloc)
	D.place(bloc, Rect2(x, y, largeur, 260))
	Kit.etiquette(bloc, 0, 22, "Bilans du conseil", largeur)
	if historique.is_empty():
		Kit.texte(bloc, 0, 96, "—", Charte.IVOIRE_2, largeur, 34).name = "ClubTrustTableEmpty"
		return
	var depart := 300.0
	var part := (largeur - depart) / float(DOMAINES.size())
	var cols := [["Date", 8.0], ["Note", 70.0], ["Évol.", 150.0], ["Rés.", 226.0]]
	# Intitulés courts : cinq domaines tiennent dans la colonne des bilans.
	for k in DOMAINES.size(): cols.append([str(COURTS.get(DOMAINES[k][0], DOMAINES[k][1])), depart + k * part])
	for c: Array in cols: Kit.etiquette(bloc, float(c[1]), 60, str(c[0]), minf(160.0, part - 4.0))
	D.line(bloc, Vector2(0, 70), Vector2(largeur, 70), Charte.FILET)
	for i in mini(5, historique.size()):
		var b: Dictionary = historique[i]
		var haut := 74.0 + i * 36.0
		if i > 0: D.line(bloc, Vector2(0, haut), Vector2(largeur, haut), Charte.FILET)
		var saison := int(app.model.get("meta", {}).get("season", 0))
		var periode := periode_bilan(b, false, saison)
		var rangee := _ligne(bloc, Rect2(0, haut, largeur, 36), "ClubTrustRow%d" % i, "Bilan du conseil, %s" % periode, _vers_jalons.bind(app))
		if saison_passee(b, saison):
			# Bilan d'une saison passée : sa saison au-dessus de la journée.
			Kit.texte(rangee, 8, 14, G.season_label(b.get("season")), Charte.IVOIRE_3, 58, 11)
			Kit.texte(rangee, 8, 31, periode_bilan(b, true), Charte.IVOIRE_2, 50, 16)
		else:
			Kit.texte(rangee, 8, 25, periode_bilan(b, true), Charte.IVOIRE_2, 50, 18)
		disque(rangee, Rect2(66, 5, 54, 26), b.after, 19)
		var delta := int(b.after) - int(b.previous)
		fleche(rangee, Rect2(148, 10, 16, 16), "up" if delta > 0 else ("down" if delta < 0 else "neutre"))
		Kit.texte(rangee, 170, 25, _signe(delta), Charte.GAIN if delta > 0 else (Charte.PERTE if delta < 0 else Charte.IVOIRE_2), 50, 18)
		if lier.is_valid(): lier.call(rangee, b)
		if fermer.is_valid(): rangee.pressed.connect(fermer)
		for k in DOMAINES.size():
			var cx := depart + k * part
			var note: Variant = b.get(DOMAINES[k][0])
			fleche(rangee, Rect2(cx, 9, 18, 18), avis(note))
			var l := Kit.texte(rangee, cx + 28, 25, lettre(note), couleur(note), 50, 19)
			l.add_theme_font_override("font", Charte.TITRE_FICHE)

# --- Installations : pictogramme et pastille d'état --------------------------------------------------------------------

const PICTOS_INSTALLATIONS := {"ClubFacilityTraining": "settings", "ClubFacilityMedical": "croix", "ClubFacilityAcademy": "star", "ClubFacilityStadium": "home"}

## État d'une installation (mot + icône + couleur), d'après les données déjà affichées sur la ligne.
static func etat_installation(id: String, app: Control, finance: Dictionary, strategie: Dictionary) -> Dictionary:
	match id:
		"ClubFacilityTraining":
			var devis: Variant = finance.get("facility")
			if not devis is Dictionary: return {}
			var n := int(devis.level)
			if n >= 9: return {"mot": "Excellent", "couleur": Charte.NOTE_EXCELLENTE, "icone": "check"}
			if n >= 7: return {"mot": "Très bon", "couleur": Charte.CONDITION, "icone": "check"}
			if n >= 5: return {"mot": "Correct", "couleur": Charte.ATTRIBUT_55, "icone": "check"}
			if n >= 3: return {"mot": "Vieillissant", "couleur": Charte.INTENSIF, "icone": "warning"}
			return {"mot": "Insuffisant", "couleur": Charte.PERTE, "icone": "warning"}
		"ClubFacilityMedical":
			var soutien: Dictionary = app.model.get("clubLife", {}).get("clubSupport", {})
			if soutien.is_empty(): return {}
			var n: int = soutien.get("medical", {}).get("players", []).size()
			if n == 0: return {"mot": "Infirmerie vide", "couleur": Charte.CONDITION, "icone": "check"}
			if n <= 2: return {"mot": "%d en soins" % n, "couleur": Charte.ATTRIBUT_55, "icone": "warning"}
			return {"mot": "%d en soins" % n, "couleur": Charte.PERTE, "icone": "warning"}
		"ClubFacilityAcademy":
			var niveau: Variant = app.model.get("clubLife", {}).get("academyPathways", {}).get("facilities")
			if niveau == null:
				var suivi: Dictionary = app.model.get("clubLife", {}).get("academyFollowUp", {})
				if suivi.get("available", false) != true: return {}
				var remplissage := float(suivi.get("total", 0)) / maxf(1.0, float(suivi.get("capacity", 75)))
				if remplissage >= .9: return {"mot": "Complète", "couleur": Charte.INTENSIF, "icone": "warning"}
				return {"mot": "Places libres", "couleur": Charte.CONDITION, "icone": "check"}
			if int(niveau) >= 3: return {"mot": "Excellente", "couleur": Charte.NOTE_EXCELLENTE, "icone": "check"}
			if int(niveau) == 2: return {"mot": "Correcte", "couleur": Charte.ATTRIBUT_55, "icone": "check"}
			return {"mot": "Basique", "couleur": Charte.INTENSIF, "icone": "warning"}
		"ClubFacilityStadium":
			var fans: Dictionary = strategie.get("fans", {})
			if not fans.has("capacity") or not fans.has("expectedAttendance"): return {}
			var taux := float(fans.expectedAttendance) / maxf(1.0, float(fans.capacity))
			if taux >= .9: return {"mot": "Plein", "couleur": Charte.CONDITION, "icone": "people"}
			if taux >= .6: return {"mot": "Bien rempli", "couleur": Charte.ATTRIBUT_55, "icone": "people"}
			return {"mot": "Clairsemé", "couleur": Charte.INTENSIF, "icone": "people"}
	return {}

## Pastille d'état posée dans la colonne « État » de la ligne.
static func pastille_ligne(rangee: Control, etat: Dictionary, x: float, id: String) -> void:
	if etat.is_empty():
		Kit.texte(rangee, x, 27, "—", Charte.IVOIRE_3, 40, 18)
		return
	var p := Pastilles.pastille(str(etat.mot), etat.couleur, str(etat.icone), "", 16, id)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Pastilles.poser(rangee, p, x, 7)

## Pictogramme de l'installation en tête de ligne (ivoire-2, comme les icônes au repos).
static func picto_ligne(rangee: Control, id: String, zone: Rect2) -> void:
	var picto := Visuel.picto(PICTOS_INSTALLATIONS.get(id, "settings"), int(zone.size.x), Charte.IVOIRE_2)
	rangee.add_child(picto)
	D.place(picto, zone)
