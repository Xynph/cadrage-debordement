extends RefCounted
## Fiche joueur › Développement, vue « Qualités » (choix « fleches-developpement A » de Léo, 07/12/2026) : l'entraînement
## individuel en trois cartes (poste, rôle, spécialisation), la courbe 12 mois en petit avec sa légende à gauche, et les
## 36 attributs avec leur pastille de tendance. Un clic sur un attribut l'ajoute à la courbe ou l'en retire.
## Données : celles de progression_fiche.gd (relevé mensuel) et de l'entraînement individuel du moteur ; en fourchette,
## ni pastille, ni bilan, ni chiffre sur la courbe.
const C = preload("res://ui/immersive08/components.gd")
const Echelle = preload("res://ui/echelle_attributs.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const PlayerAttributes = preload("res://ui/player_attributes.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Academy = preload("res://ui/immersive08/academy_canvas.gd")
const Tendances = preload("res://ui/fleches_progression.gd")
const Ferme = preload("res://ui/ferme.gd")

## Une couleur par carte d'entraînement (maquette) : poste, rôle, spécialisation.
const CARTES := {"poste": Color("f5913a"), "role": Color("a57bff"), "spe": Color("33cfc8")}
const HAUT_CARTES := 404.0

## Chargé à l'usage : progression_fiche.gd charge ce fichier.
static func _p() -> Script:
	return load("res://ui/immersive08/progression_fiche.gd")

static func construire(page: Control, app: Control, player: Dictionary, top: float, liste: Array, e: Dictionary) -> void:
	var plages: Dictionary = player.get("attributesV2Range") if player.get("attributesV2Range") is Dictionary else {}
	var donnees := Tendances.donnees(app, player)
	var crans: Dictionary = donnees.get("qualites", {})
	var record := Academy.professional_progress(app, str(player.get("id", "")))
	var development: Dictionary = record.get("development", {}) if record.get("development") is Dictionary else {}
	var individuel: Dictionary = development.get("individuel", {}) if development.get("individuel") is Dictionary else {}
	var valeurs := {}
	for q: Dictionary in liste: valeurs[q.cle] = q.valeur
	var gauche := D.panel(page, Rect2(0, top, 1406, HAUT_CARTES), "", "", "", "ProgressionEntrainement")
	_entete(gauche, app, player, e, donnees, crans)
	_entrainement(gauche, app, player, development, individuel, valeurs, plages, crans)
	_courbe(D.panel(page, Rect2(1422, top, 826, HAUT_CARTES), "", "", "", "ProgressionCourbeCarte"), app, player, liste, plages, crans, e)
	var bas := top + HAUT_CARTES + 14
	_grille(D.panel(page, Rect2(0, bas, 2248, 1246 - bas), "", "", "", "ProgressionGrille"), app, liste, plages, crans, individuel, e, valeurs)

static func _titre(parent: Control, x: float, texte: String, largeur: float) -> void:
	var titre := D.text(parent, x, 42, texte, 26, Charte.IVOIRE, 700, largeur)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)

## Titre, bilan des tendances, puis Niveau (lettre et tendance) vers Potentiel.
static func _entete(carte: Control, app: Control, player: Dictionary, e: Dictionary, donnees: Dictionary, crans: Dictionary) -> void:
	_titre(carte, 20, "ENTRAÎNEMENT INDIVIDUEL", 380)
	if not crans.is_empty():
		Tendances.bilan(carte, 412, 33, crans.values().map(func(q: Dictionary) -> int: return int(q.cran)))
	var ouvrir := func(): _p()._vue(app, e, "niveau")
	var zone: Button = _p()._ligne_bouton(carte, Rect2(884, 8, 250, 50), "ProgressionTuileNiveau", false, ouvrir, "Niveau")
	zone.accessibility_name = "Voir le Niveau"
	D.text(carte, 896, 40, "NIVEAU", 17, Charte.IVOIRE_2, 700, 90)
	var lettre := Notation.lettre_champ(player, "rating", K.owned(player, true))
	var w := Notation.largeur_note(lettre, 40)
	Notation.pastille_note(carte, 984, 33, lettre, 40, "ProgressionTuileNiveauLettre")
	var niveau: Dictionary = donnees.get("niveau", {})
	if not niveau.is_empty(): Tendances.poser(app, carte, Rect2(984 + w + 8, 19, 44, 28), int(niveau.cran), niveau.serie, "Niveau", "NiveauDeveloppement")
	D.text(carte, 1150, 40, "→", 22, Charte.GAIN, 800, 30)
	var vers: Button = _p()._ligne_bouton(carte, Rect2(1182, 8, 212, 50), "ProgressionTuilePotentiel", false, ouvrir, "Potentiel")
	vers.accessibility_name = "Voir le Potentiel"
	D.text(carte, 1192, 40, "POTENTIEL", 17, Charte.IVOIRE_2, 700, 120)
	Notation.pastille_note(carte, 1310, 33, Notation.lettre_champ(player, "potential", K.owned(player)), 40, "ProgressionTuilePotentielLettre")

static func _entrainement(carte: Control, app: Control, player: Dictionary, development: Dictionary, individuel: Dictionary, valeurs: Dictionary, plages: Dictionary, crans: Dictionary) -> void:
	var bloc := Control.new()
	bloc.name = "ProgressionIndividuel"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(bloc)
	D.place(bloc, Rect2(16, 68, 1374, 322))
	var largeur := (1374.0 - 28) / 3.0
	var cadre := func(i: int, famille: String) -> Panel:
		var p := D.rect(bloc, Rect2(i * (largeur + 14), 0, largeur, 322), Color(Charte.CREME, .04), 14)
		D.rect(p, Rect2(10, 0, largeur - 20, 4), CARTES[famille], 2)
		return p
	var poste: Dictionary = individuel.get("poste", {}) if individuel.get("poste") is Dictionary else {}
	if not poste.is_empty():
		var p: Panel = cadre.call(0, "poste")
		_titre_carte(p, "poste", "POSTE · " + str(poste.get("nom", "")).to_upper(), largeur).name = "ProgressionIndividuelTitrePoste"
		_lignes(p, largeur, 44, [[poste.get("qualites", []), "Poste"]], valeurs, plages, crans)
	var role: Variant = individuel.get("role")
	var designes: Array = individuel.get("designations", []) if individuel.get("designations") is Array else []
	# Sans rôle désigné (buteur, lanceur…), les qualités utiles au rôle passent sous la spécialisation (maquette).
	var utiles: Array = []
	if role is Dictionary:
		var p: Panel = cadre.call(1, "role")
		_titre_carte(p, "role", "RÔLE · " + str(role.get("nom", "")).to_upper(), largeur).name = "ProgressionIndividuelTitreRoleCle"
		var groupes: Array = [[role.get("cles", []), "RoleCle"]]
		if designes.is_empty(): utiles = role.get("utiles", [])
		else: groupes.append([role.get("utiles", []), "RoleUtile"])
		_lignes(p, largeur, 44, groupes, valeurs, plages, crans)
	var choix := {}
	for option: Variant in development.get("options", []):
		if option is Dictionary: choix[option.get("id")] = option.get("label")
	if choix.is_empty() and designes.is_empty() and utiles.is_empty(): return
	var spe: Panel = cadre.call(2, "spe")
	var y := 12.0
	if not choix.is_empty():
		var record := Academy.professional_progress(app, str(player.get("id", "")))
		var liste := Academy._option("ProgressionFocus", "Spécialisation", choix, development.get("focus"), func(value):
			app._command("set_development_focus", {"playerId": record.get("id", player.get("id")), "focus": value}))
		# Fermée (séance faite, match en cours, saison finie, profil à évolution annuelle) : la liste garde son dessin, le mot
		# est posé à sa droite, dans la même zone.
		var motif := str(development.get("reason", ""))
		var cle: String = "seance_faite" if motif.contains("Séance") or (motif.is_empty() and app.model.get("meta", {}).get("trained", false)) else "indisponible" if motif.contains("annuelle") else Ferme.periode(app)
		var ferme := Ferme.si(liste, not development.get("available", false), cle, motif, Ferme.ECRAN)
		spe.add_child(liste)
		D.place(liste, Rect2(12, y, largeur - 24 - (170.0 if ferme else 0.0), 44))
		if ferme: Ferme.etiquette(spe, Rect2(largeur - 12 - 160, y, 160, 44), cle, "DeveloppementFocusFerme", motif)
		# En petite fenêtre la liste prend sa hauteur minimale, plus haute que les 44 du gabarit.
		y += 66.0 if C.dense() else 52.0
	for d: Variant in designes:
		if not d is Dictionary or y > 322 - 62: continue
		_titre_carte(spe, "spe", str(d.get("nom", "")).to_upper(), largeur, y + 22).name = "ProgressionIndividuelTitreDesigne"
		y = _lignes(spe, largeur, y + 30, [[d.get("qualites", []), "Designe"]], valeurs, plages, crans) + 4
	if not utiles.is_empty():
		_titre_carte(spe, "role", "UTILES AU RÔLE", largeur, y + 22).name = "ProgressionIndividuelTitreRoleUtile"
		_lignes(spe, largeur, y + 30, [[utiles, "RoleUtile"]], valeurs, plages, crans)

static func _titre_carte(carte: Control, famille: String, texte: String, largeur: float, y: float = 34.0) -> Label:
	var marque := Marque.new()
	marque.genre = famille
	carte.add_child(marque)
	D.place(marque, Rect2(14, y - 17, 18, 18))
	return D.text(carte, 40, y, texte, 19, CARTES[famille], 800, largeur - 50)

## Lignes « qualité, valeur, pastille » d'une carte ; au-delà de la hauteur, deux colonnes sans la valeur.
static func _lignes(carte: Control, largeur: float, y0: float, groupes: Array, valeurs: Dictionary, plages: Dictionary, crans: Dictionary) -> float:
	var entrees: Array = []
	for groupe: Array in groupes:
		for cle: Variant in groupe[0]: entrees.append([str(cle), str(groupe[1])])
	var places := floori((318.0 - y0) / 30.0)
	var colonnes := 1 if entrees.size() <= places else 2
	var par_colonne := ceili(entrees.size() / float(colonnes))
	var pas := minf(34.0, (318.0 - y0) / maxf(1.0, par_colonne))
	var large := (largeur - 24.0 - (colonnes - 1) * 12.0) / colonnes
	for i in entrees.size():
		var cle: String = entrees[i][0]
		var x := 14.0 + (i / par_colonne) * (large + 12)
		var y := y0 + (i % par_colonne) * pas
		var droite := x + large - 4
		var retrait := 0.0 if crans.is_empty() else 50.0
		var plage: Variant = plages.get(cle)
		var avec_valeur: bool = colonnes == 1 and (valeurs.has(cle) or plage is Dictionary)
		var nom := D.text(carte, x, y + 21, _p()._libelle(cle), 19, Charte.IVOIRE_2 if entrees[i][1] == "RoleUtile" else Charte.IVOIRE, 500, large - retrait - (90.0 if plage is Dictionary and colonnes == 1 else 48.0 if avec_valeur else 4.0), HORIZONTAL_ALIGNMENT_LEFT, true)
		nom.name = "ProgressionIndividuel%s_%s" % [entrees[i][1], cle]
		nom.mouse_filter = Control.MOUSE_FILTER_PASS
		nom.tooltip_text = nom.text
		if avec_valeur:
			if plage is Dictionary: D.text(carte, droite - retrait, y + 22, Echelle.texte_plage(float(plage.min), float(plage.max)), 20, Echelle.couleur((float(plage.min) + float(plage.max)) / 2.0), 700, 84, HORIZONTAL_ALIGNMENT_RIGHT)
			else: D.text(carte, droite - retrait, y + 22, Echelle.texte(valeurs[cle]), 21, Echelle.couleur(valeurs[cle]), 700, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		if crans.has(cle): Tendances.pastille(carte, Rect2(droite - 44, y + 2, 44, minf(26.0, pas - 3)), int(crans[cle].cran), "ProgressionIndividuelPastille_" + cle)
		D.line(carte, Vector2(x, y + pas - 1), Vector2(droite, y + pas - 1), Color(Charte.FILET, .5))
	return y0 + par_colonne * pas

## Courbe 12 mois en petit : légende (qualité, valeur, pastille) à gauche, tracé à droite.
static func _courbe(carte: Control, app: Control, player: Dictionary, liste: Array, plages: Dictionary, crans: Dictionary, e: Dictionary) -> void:
	_titre(carte, 20, "PROGRESSION · 12 MOIS", 400)
	_p()._pilule(carte, Rect2(520, 14, 140, 40), "Qualités", true, "ProgressionVue_qualites", func(): _p()._vue(app, e, "qualites"))
	_p()._pilule(carte, Rect2(668, 14, 140, 40), "Niveau", false, "ProgressionVue_niveau", func(): _p()._vue(app, e, "niveau"))
	var courbe := Trace.new()
	courbe.name = "ProgressionCourbe"
	courbe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# En fourchette : la courbe part du milieu des fourchettes, jamais un chiffre écrit.
	courbe.sans_chiffres = not plages.is_empty()
	courbe.etiquettes = _p().etiquettes(_p().mois_courant(app, _p().releve(player)))
	var y := 74.0
	for q: Dictionary in liste:
		if not q.cle in e.coches: continue
		var teinte: Color = _p().teinte(e, q.cle)
		courbe.series.append({"valeurs": q.serie, "couleur": teinte, "cle": q.cle})
		var cle := str(q.cle)
		var ligne: Button = _p()._ligne_bouton(carte, Rect2(10, y, 324, 40), "ProgressionSuivie_" + cle, false, func(): _p()._basculer(app, e, cle), "%s · retirer de la courbe" % q.libelle)
		ligne.accessibility_name = str(q.libelle)
		D.rect(carte, Rect2(18, y + 13, 14, 14), teinte, 7)
		var retrait := 0.0 if crans.is_empty() else 44.0
		var large := 334.0 - 40 - retrait - (0.0 if courbe.sans_chiffres else 34.0)
		var nom := D.text(carte, 40, y + 27, str(q.libelle), 19, Charte.IVOIRE, 500, large, HORIZONTAL_ALIGNMENT_LEFT, true)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not courbe.sans_chiffres: D.text(carte, 334 - retrait, y + 28, Echelle.texte(q.valeur), 22, Echelle.couleur(q.valeur), 700, 32, HORIZONTAL_ALIGNMENT_RIGHT)
		if crans.has(cle): Tendances.pastille(carte, Rect2(294, y + 6, 40, 28), int(crans[cle].cran), "ProgressionLegendePastille_" + cle)
		y += 44
	D.text(carte, 24, 386, "%d / %d" % [courbe.series.size(), _p().MAX_COCHES], 17, Charte.IVOIRE_3, 700, 80)
	var valeurs: Array = []
	for s: Dictionary in courbe.series: valeurs.append_array(s.valeurs)
	var nombres: Array = valeurs.filter(func(x): return x != null)
	if not nombres.is_empty():
		courbe.pas = (5.0 if Echelle.sur_20() else 4.0) if nombres.max() - nombres.min() <= 12 else 10.0
		courbe.bas = maxf(0.0, floorf((nombres.min() - 1) / courbe.pas) * courbe.pas)
		courbe.haut = minf(100.0, ceilf((nombres.max() + 1) / courbe.pas) * courbe.pas)
	carte.add_child(courbe)
	D.place(courbe, Rect2(340, 68, 470, 326))

## Les 36 attributs en quatre familles : case de la courbe, nom, repère d'entraînement, chiffre, pastille.
static func _grille(grille: Control, app: Control, liste: Array, plages: Dictionary, crans: Dictionary, individuel: Dictionary, e: Dictionary, valeurs: Dictionary) -> void:
	var travail := {}
	var poste: Dictionary = individuel.get("poste", {}) if individuel.get("poste") is Dictionary else {}
	for cle: Variant in poste.get("qualites", []): travail[str(cle)] = "poste"
	var role: Variant = individuel.get("role")
	if role is Dictionary:
		for cle: Variant in role.get("cles", []): travail[str(cle)] = "role"
	for d: Variant in individuel.get("designations", []):
		if d is Dictionary:
			for cle: Variant in d.get("qualites", []): travail[str(cle)] = "spe"
	var colonne := (2248.0 - 48 - 3 * 28) / 4.0
	var haut := grille.size.y / C.density
	var pas := (haut - 56.0) / 9.0
	for f in PlayerAttributes.GROUPS.size():
		var x := 24 + f * (colonne + 28)
		var famille: Color = _p().FAMILLES[f]
		D.rect(grille, Rect2(x, 14, 6, 24), famille, 3)
		D.text(grille, x + 16, 34, str(PlayerAttributes.GROUPS[f][0]).to_upper(), 18, Charte.IVOIRE, 700, colonne - 130)
		var moyenne: Variant = Commune.moyenne_famille(valeurs, PlayerAttributes.GROUPS[f][1])
		if moyenne != null: D.text(grille, x + colonne, 34, "MOY. %s%s" % ["" if plages.is_empty() else "~", Echelle.texte(moyenne)], 16, Charte.IVOIRE_2, 700, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		D.rect(grille, Rect2(x, 45, colonne, 2), famille)
		var j := 0
		for q: Dictionary in liste:
			if int(q.famille) != f: continue
			var y := 50 + j * pas
			var coche: bool = q.cle in e.coches
			var cle := str(q.cle)
			_p()._ligne_bouton(grille, Rect2(x - 6, y, colonne + 12, pas - 2), "ProgressionCoche_" + cle, coche, func(): _p()._basculer(app, e, cle), "%s · %s" % [q.libelle, "retirer de la courbe" if coche else "voir sur la courbe"])
			var milieu := y + (pas - 2) / 2.0
			if coche: D.rect(grille, Rect2(x + 4, milieu - 9, 18, 18), _p().teinte(e, cle), 9)
			else: D.rect(grille, Rect2(x + 4, milieu - 9, 18, 18), Color.TRANSPARENT, 9, Color(Charte.CREME, .45))
			var nom := D.text(grille, x + 34, milieu + 7, str(q.libelle), 21, Charte.IVOIRE if coche else Charte.IVOIRE_2, 600 if coche else 500, colonne - 34 - 150, HORIZONTAL_ALIGNMENT_LEFT, true)
			nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if travail.has(cle):
				var marque := Marque.new()
				marque.name = "ProgressionTravail_" + cle
				marque.genre = travail[cle]
				grille.add_child(marque)
				D.place(marque, Rect2(x + colonne - 138, milieu - 9, 18, 18))
			var plage: Variant = plages.get(cle)
			if plage is Dictionary and plage.has("min") and plage.has("max"):
				var en_plage := D.text(grille, x + colonne, milieu + 8, Echelle.texte_plage(float(plage.min), float(plage.max)), 21, Echelle.couleur((float(plage.min) + float(plage.max)) / 2.0), 700, 84, HORIZONTAL_ALIGNMENT_RIGHT)
				en_plage.name = "ProgressionNote_" + cle
				en_plage.set_meta("fourchette", true)
			else:
				var note := D.text(grille, x + colonne - (0.0 if crans.is_empty() else 56.0), milieu + 8, Echelle.texte(q.valeur), 23, Echelle.couleur(q.valeur), 700, 46, HORIZONTAL_ALIGNMENT_RIGHT)
				note.name = "ProgressionNote_" + cle
				if crans.has(cle): Tendances.pastille(grille, Rect2(x + colonne - 46, milieu - 14, 44, 28), int(crans[cle].cran), "ProgressionTendance_" + cle)
			j += 1

## Repère d'un attribut travaillé : cible (poste), étoile (rôle), flèche montante (spécialisation désignée).
class Marque extends Control:
	const M = preload("res://ui/immersive08/developpement_qualites.gd")
	var genre := "poste"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Color = M.CARTES[genre]
		var centre := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 1.0
		var ep := maxf(1.0, r * 0.2)
		if genre == "poste":
			draw_arc(centre, r, 0, TAU, 24, c, ep, true)
			draw_circle(centre, r * 0.34, c, true, -1, true)
		elif genre == "role":
			var points := PackedVector2Array()
			for i in 11:
				var a := -PI / 2.0 + i * PI / 5.0
				points.append(centre + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
			draw_polyline(points, c, ep, true)
		else:
			draw_polyline(PackedVector2Array([centre + Vector2(-r, r * 0.6), centre + Vector2(-r * 0.25, -r * 0.1), centre + Vector2(r * 0.15, r * 0.25), centre + Vector2(r, -r * 0.6)]), c, ep, true)

## Tracé des qualités cochées (13 places : 12 mois et aujourd'hui) ; une place vide coupe la ligne.
class Trace extends Control:
	var series: Array = []
	var etiquettes: Array[String] = []
	var bas := 20.0
	var haut := 100.0
	var pas := 10.0
	var sans_chiffres := false

	func _draw() -> void:
		var police: Font = C.font(600)
		var px := maxi(C.plancher, C.px(17))
		var gauche := float(C.px(40))
		var droite := size.x - C.px(26)
		var sommet := float(C.px(14))
		var fond := size.y - px - C.px(18)
		var y_de := func(v: float) -> float: return lerpf(fond, sommet, inverse_lerp(bas, haut, v))
		var v := bas
		while v <= haut + .01:
			var y: float = y_de.call(v)
			draw_line(Vector2(gauche, y), Vector2(droite, y), Color(Charte.FILET, .8), 1.0)
			if not sans_chiffres: draw_string(police, Vector2(0, y + px * .35), Echelle.texte(v), HORIZONTAL_ALIGNMENT_RIGHT, gauche - C.px(8), px, Charte.IVOIRE_3)
			v += pas
		# Un mois sur deux (un sur quatre en petite fenêtre), puis « auj. » : jamais deux étiquettes qui se touchent.
		var saut := 4 if C.dense() else 2
		var fin_mot := police.get_string_size("auj.", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(police, Vector2(droite - fin_mot / 2.0, size.y - C.px(6)), "auj.", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Charte.IVOIRE)
		for k in range(0, 11, saut):
			if k >= etiquettes.size(): break
			var large := police.get_string_size(etiquettes[k], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(police, Vector2(lerpf(gauche, droite, k / 12.0) - large / 2.0, size.y - C.px(6)), etiquettes[k], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Charte.IVOIRE_3)
		var epais := maxf(2.0, C.px(4))
		for s: Dictionary in series:
			var vals: Array = s.valeurs
			var couleur: Color = s.couleur
			var ligne := PackedVector2Array()
			for k in vals.size() + 1:
				if k >= vals.size() or vals[k] == null:
					if ligne.size() >= 2: draw_polyline(ligne, couleur, epais, true)
					elif ligne.size() == 1: draw_circle(ligne[0], maxf(2.5, C.px(5)), couleur, true, -1, true)
					ligne = PackedVector2Array()
					continue
				ligne.append(Vector2(lerpf(gauche, droite, k / 12.0), y_de.call(float(vals[k]))))
			if not vals.is_empty() and vals[-1] != null: draw_circle(Vector2(droite, y_de.call(float(vals[-1]))), maxf(3.0, C.px(7)), couleur, true, -1, true)
