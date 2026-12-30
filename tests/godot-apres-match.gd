extends SceneTree
## Après-match « Bilan en chiffres » (ui/contextual/apres_match.gd ; choix de Léo du 08/12/2026 : C avec le grand bandeau
## du score de B), sans moteur : projection de fin de match construite comme celle du moteur (`live.direct` : statsRows,
## pourquoi, hommeDuMatch, marques, notes, journee.classement complet et journee.matchs ; zones dans `leagues`).
## Vérifie : grand bandeau (verdict en mots, pastille V/N/D, score géant, essais, classement ▲▼, homme du match, bonus,
## forme), sept barres lues dans les statistiques du moteur avec leur bouton de levier et la statistique faible marquée,
## fil du score en escalier (une marche par marque, nature et auteur), 3 meilleurs et 3 moins bons, chantier de Gabi en une
## puce et leviers du « pourquoi » sans statistique, classement complet avec ▲▼ (zones, légende), autres matchs ; tout ce qui
## a l'air cliquable ouvre un écran ou valide le résultat, aucune fenêtre, charte finale (un seul aplat doré, panneaux
## arrondis sans bordure, pastilles lisibles sans couleur, pas de bandes alternées), sous-page du détail avec retour,
## défaite sans raison, page sans défilement et rien hors de l'écran en 2560, 1920 et 1280 (leviers en puces à 1280),
## sous-page « Les finisseurs » (colonnes par tranche et tableau des remplaçants entrés, à 1280×720 et 1920×1080, absente sans entrée).
## CD_APRES_MATCH_PNG=<fichier.png> : capture 1920×1080 (rendu fenêtré requis), puis <fichier>-finisseurs-<hauteur>.png.
const ApresMatch = preload("res://ui/contextual/apres_match.gd")
const Charte = preload("res://ui/charte.gd")
var checks := 0
var failures: Array[String] = []

class FauxDirecteur extends Node:
	var cibles: Array = []
	var commandes: Array = []
	func consulter(cible: Dictionary) -> bool:
		cibles.append(cible)
		return true
	func command(nom: String, _charge: Dictionary = {}) -> void: commandes.append(nom)
	func _refresh_controls() -> void: pass

## Navigation du jeu : la fiche du club 111 est indisponible (lien grisé et raison écrite).
class FauxNavigation extends Node:
	func entity_available(cible: Dictionary) -> bool:
		return not (str(cible.get("kind", "")) == "club" and str(cible.get("id", "")) == "111")

class FauxApp extends Control:
	var model: Dictionary = {}
	var navigation_controller: Node

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

const NOMS := ["Alder Test", "Brook Test", "Cobalt Test", "Dune Test", "Elm Test", "Fern Test", "Glen Test", "Heath Test", "Iris Test", "Juniper Test", "Kestrel Test", "Larch Test"]

## Statistiques montrées par le moteur (direct.statsRows : moteur + feuille du match). Nous (domicile) : plaquages
## manqués 30 contre 11 et mêlées 4/5 contre 2/2 sont nos statistiques faibles ; pénalités à égalité.
const STATS_LIGNES := [{"label": "Possession", "home": "52%", "away": "48%"}, {"label": "Territoire", "home": "55%", "away": "45%"},
	{"label": "Mêlées conservées", "home": "4 / 5", "away": "2 / 2"}, {"label": "Touches conservées", "home": "5 / 6", "away": "6 / 8"},
	{"label": "Pénalités concédées", "home": 10, "away": 10}, {"label": "Plaquages manqués", "home": "30", "away": "11"},
	{"label": "Mètres gagnés", "home": "449", "away": "196"}, {"label": "Passes", "home": "120", "away": "98"}]

## `nb_marques` : marques du fil du score (2 par défaut ; 16 pour un match chargé).
func modele(issue: String, raisons: bool, nb_marques: int = 2) -> Dictionary:
	var lignes: Array = []
	var classement: Array = []
	for k in 12:
		var id := 100 + k
		lignes.append({"id": id, "name": NOMS[k], "abbr": NOMS[k].substr(0, 2).to_upper(), "color": "#%02x4a6b" % (40 + k * 12), "rank": k + 1, "played": 9})
		classement.append({"rang": k + 1, "clubId": id, "abbr": NOMS[k].substr(0, 2).to_upper(), "nom": NOMS[k], "joues": 9, "points": 30 if k == 3 else 34 - k * 2, "diff": 60 - k * 11,
			"gagnes": 7 - floori(k / 2.0), "nuls": k % 2, "perdus": 2 + floori(k / 2.0), "forme": ["V", "D", "N", "V", "V"] if k != 5 else ["W", "D", "L"], "bonusOff": 1 if k == 0 else 0, "bonusDef": 1 if k == 2 else 0,
			"rangOfficiel": k + 2 if k == 2 else k + 1, "delta": 1 if k == 2 else 0, "nous": k == 2})
	var matchs: Array = []
	for m in 5:
		matchs.append({"id": "f%d" % m, "home": {"id": 100 + (m * 2 + 3) % 12, "abbr": "XX", "nom": "", "score": 20 + m, "essais": 2}, "away": {"id": 100 + (m * 2 + 4) % 12, "abbr": "YY", "nom": "", "score": 13, "essais": 1}, "minute": 80, "fini": true})
	var pourquoi := {"issue": issue, "raisons": []}
	if raisons:
		pourquoi.raisons = [
			{"rang": 1, "levier": "condition", "levierLabel": "Condition", "sens": "positif", "texte": "Notre XV a fini à 71 % d’énergie contre 52 % en face.", "action": "Voir la condition", "route": "Effectif"},
			{"rang": 2, "levier": "tactique", "levierLabel": "Tactique", "sens": "positif", "texte": "Deux essais sur trois attaques au large.", "action": "Ajuster la tactique", "route": "Composition"},
			{"rang": 3, "levier": "discipline", "levierLabel": "Discipline", "sens": "negatif", "texte": "Onze pénalités concédées, dont six dans nos 22 mètres.", "action": "Travailler la discipline", "route": "Composition"}]
	var score := [24, 21] if issue == "victoire" else [17, 24]
	var marques: Array = [{"horloge": "12′", "minute": 12, "kind": "goal", "nature": "penalite", "equipe": 0, "joueur": "p9", "nom": "T. Harlow", "buteur": null, "score": [3, 0], "texte": "Pénalité réussie."},
		{"horloge": "19′", "minute": 19, "kind": "try", "nature": "essai-transforme", "equipe": 1, "joueur": "x4", "nom": "J. Pell", "buteur": {"joueur": "x10", "nom": "R. Howell"}, "score": [3, 7], "texte": "Essai."}]
	for k in range(2, nb_marques):
		var notre := k % 2 == 0
		marques.append({"horloge": "%d′" % (20 + k * 3), "minute": 20 + k * 3, "kind": "try", "nature": "essai-transforme", "equipe": 0 if notre else 1, "joueur": "p9" if notre else "x4",
			"nom": "Thomas Harlow-Bellamy" if notre else "Jonathan Pell-Whitcombe", "buteur": {"joueur": "p10" if notre else "x10", "nom": "Benjamin Amos" if notre else "Raymond Howell"},
			"score": [3 + 7 * k, 7 + 3 * k], "texte": "Essai."})
	# Récit du moteur (match-recit.cjs) : phrase-titre, et souvenir du match pour la victoire seulement. Match chargé : la plus
	# longue tournure du bandeau.
	var recit := {"titre": {"cle": "court", "issue": issue, "texte": "Menés à la pause, devant à la fin" if nb_marques < 10 else "Les pronostics étaient pour eux, la victoire est pour nous"},
		"souvenir": {"cle": "premierEssai", "joueur": "p4", "nom": "Leo SUTTON", "texte": "Il a marqué pour la première fois, et on a gagné"} if issue == "victoire" or nb_marques >= 10 else null}
	var direct := {"camp": 0, "score": score, "pourquoi": pourquoi, "recit": recit,
		"hommeDuMatch": {"joueur": "p9", "camp": 0, "nom": "T. Harlow", "note": 8.1, "essais": 1, "plaquages": 9, "metres": 64},
		"marques": marques,
		"adversaire": [{"joueur": "x4", "nom": "J. Pell", "poste": "Ailier", "note": 7.0, "essais": 1, "plaquages": 4, "metres": 58}],
		"notes": {"p9": {"cote": 0, "note": 8.1}, "p10": {"cote": 0, "note": 6.4}, "p1": {"cote": 0, "note": 7.2}, "p2": {"cote": 0, "note": 5.5},
			"p3": {"cote": 0, "note": 6.9}, "p4": {"cote": 0, "note": 5.9}, "p5": {"cote": 0, "note": 7.0}, "x4": {"cote": 1, "note": 7.0}},
		"statsRows": STATS_LIGNES,
		"journee": {"minute": 80, "matchs": matchs, "classement": classement}}
	# Banc de finisseurs : huit remplaçants entrés (sept par vagues, un sur blessure) et quatre tranches de durées inégales.
	var effectif: Array = [{"id": "p9", "name": "T. Harlow", "pos": "Demi d’ouverture"}, {"id": "p10", "name": "B. Amos", "pos": "Pilier"},
		{"id": "p1", "name": "Finn OLLER", "pos": "Talonneur"}, {"id": "p2", "name": "Ross GANNON", "pos": "Pilier"}, {"id": "p3", "name": "Ian NORTH", "pos": "Centre"},
		{"id": "p4", "name": "Leo SUTTON", "pos": "Ailier"}, {"id": "p5", "name": "Max ABBOT", "pos": "Arrière"}]
	var banc: Array = []
	var numeros := {}
	var entres: Array = []
	var vagues_banc := [[50, 0, "Mêlée"], [50, 0, "Mêlée"], [50, 0, "Mêlée"], [59, 1, "Puissance"], [59, 1, "Puissance"], [66, 2, "Vitesse"], [66, 2, "Vitesse"], [72, null, ""]]
	for k in 8:
		var id := "f%d" % (16 + k)
		var joueur := {"id": id, "name": "Alexander FINISSEUR-%d" % (16 + k), "pos": "Pilier", "condition": 55 + k * 5}
		effectif.append(joueur)
		banc.append(joueur.merged({"minutes": 80 - int(vagues_banc[k][0]), "dispo": "dispo"}))
		numeros[id] = 16 + k
		entres.append({"id": id, "minute": vagues_banc[k][0], "vague": vagues_banc[k][1], "nom": vagues_banc[k][2]})
		direct.notes[id] = {"cote": 0, "note": 5.8 + k * 0.25, "metres": 10 + k, "plaquages": 3 + k}
	var tranches: Array = [
		{"de": 0, "a": 50, "vague": null, "nom": "", "score": [10, 19], "essais": 2, "melees": [4, 7], "penalites": 6, "occupation": 44},
		{"de": 50, "a": 59, "vague": 0, "nom": "Mêlée", "score": [7, 0], "essais": 1, "melees": [3, 3], "penalites": 0, "occupation": 68},
		{"de": 59, "a": 66, "vague": 1, "nom": "Puissance", "score": [0, 0], "essais": 0, "melees": [1, 2], "penalites": 1, "occupation": 50},
		{"de": 66, "a": 80, "vague": 2, "nom": "Vitesse", "score": [13, 0], "essais": 2, "melees": [2, 2], "penalites": 1, "occupation": 61}]
	return {"club": {"id": 102, "name": NOMS[2], "color": "#6b2a2a"},
		"squad": effectif,
		"next": {"id": "fx", "competitionId": "div-test", "label": "Division test · Journée 9", "date": "2026-11-21", "home": lignes[2], "away": lignes[0]},
		"leagues": [{"id": "div-test", "name": "Division test", "rows": lignes, "zoneShortNote": "Pas de relégation automatique",
			"zones": [{"from": 1, "to": 4, "kind": "playoff", "label": "Phases finales", "symbol": "●"}, {"from": 12, "to": 12, "kind": "relegation", "label": "Relégation", "symbol": "▼"}]}],
		"live": {"finished": true, "paused": false, "score": score, "tries": [2, 3], "teams": [lignes[2], lignes[0]],
			"minute": 80, "lineup": banc, "reserves": [], "numeros": numeros, "finisseurs": {"bilan": tranches, "entres": entres},
			"events": [{"min": 12, "text": "Pénalité réussie."}, {"min": 19, "text": "Essai."}], "statsRows": [{"label": "Possession", "home": "52 %", "away": "48 %"}], "direct": direct}}

func boutons(ecran: Control) -> Array:
	return ecran.find_children("*", "BaseButton", true, false).filter(func(b: BaseButton): return b.is_visible_in_tree())

## Aplats dorés (charte finale : un seul par écran, l'action principale). Le doré reste permis en texte, contour,
## pictogramme (triangle ▲ ▼ accompagné d'un mot) et anneau de focus.
func aplats_dores(ecran: Control) -> Array[String]:
	var trouves: Array[String] = []
	var ors := [Charte.OR, Charte.OR_VIF]
	for n: Node in ecran.find_children("*", "", true, false):
		if n.get("couleur") is Color and n.get("couleur") in ors and str(n.get("forme")) == "pave": trouves.append(str(n.name))
		# Un liseré (zone du classement, 3 px) ou un filet n'est pas un aplat.
		if n is ColorRect and (n as ColorRect).color in ors and minf((n as ColorRect).size.x, (n as ColorRect).size.y) > 6.0: trouves.append(str(n.name))
		if n is Control:
			for cle in ["panel", "normal", "hover", "pressed"]:
				if not (n as Control).has_theme_stylebox_override(cle): continue
				var s := (n as Control).get_theme_stylebox(cle) as StyleBoxFlat
				if s != null and s.draw_center and s.bg_color in ors:
					trouves.append(str(n.name))
					break
	return trouves

## Styles à cadre complet hors anneau de focus (charte : panneaux sans bordure ; contour 1 px seulement pour un bouton
## secondaire, en pilule).
func cadres_complets(ecran: Control) -> Array[String]:
	var trouves: Array[String] = []
	for n: Node in ecran.find_children("*", "Control", true, false):
		# Le menu déroulant « Plus » (exception permise) a son propre habillage de thème.
		if (n as Control).get_window() != ecran.get_window(): continue
		for cle in ["panel", "normal", "hover", "pressed"]:
			if not (n as Control).has_theme_stylebox_override(cle): continue
			var s := (n as Control).get_theme_stylebox(cle) as StyleBoxFlat
			if s == null or s.border_color.a <= 0.0 or s.border_width_left <= 0 or s.border_width_right <= 0 or s.border_width_top <= 0 or s.border_width_bottom <= 0: continue
			if s.corner_radius_top_left >= Charte.RAYON_PILULE: continue
			trouves.append("%s.%s" % [ecran.get_path_to(n), cle])
	return trouves

## Page sans défilement, rien hors de l'écran : aucun ScrollContainer hors de la sous-page du détail, et chaque bouton,
## libellé ou panneau visible tient dans la vue (`marge` px de bas d'écran). Renvoie les défauts.
func hors_ecran(ecran: Control, taille: Vector2i, marge: float) -> Array[String]:
	var defauts: Array[String] = []
	var vue := Rect2(Vector2.ZERO, Vector2(taille.x, taille.y - marge)).grow(1.0)
	for n: Node in ecran.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.name == "FondSatin" or c is ColorRect and c.get_parent() == ecran: continue
		if c is ScrollContainer and not bool(ecran.get("detail")): defauts.append("défilement : " + str(ecran.get_path_to(c)))
		if not (c is BaseButton or c is Label or c is PanelContainer): continue
		var r := c.get_global_rect()
		if r.size.x < 1.0 or r.size.y < 1.0: continue
		if not vue.encloses(r): defauts.append("%s hors de l'écran %s" % [ecran.get_path_to(c), str(r)])
	return defauts

## Sous-page « Les finisseurs » : accès (lien et menu Plus), colonnes par tranche, tableau, tenue sans défilement, retour.
func verifier_finisseurs(ecran: Control, directeur: FauxDirecteur) -> void:
	var capture := OS.get_environment("CD_APRES_MATCH_PNG")
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		var etiquette := "%d×%d finisseurs" % [taille.x, taille.y]
		root.size = taille
		ecran.update_frame(modele("victoire", true))
		for i in 12: await process_frame
		var lien := ecran.find_child("ApresFinisseursLien", true, false) as Button
		check(lien != null and lien.is_visible_in_tree(), etiquette + " : lien « Les finisseurs » dans le bilan")
		var plus := ecran.find_child("ApresMatchPlus", true, false) as MenuButton
		check(plus != null and (plus.get_meta("cibles", []) as Array).any(func(c: Dictionary): return c.get("page") == "finisseurs"), etiquette + " : entrée du menu Plus")
		if lien == null: continue
		lien.pressed.emit()
		for i in 8: await process_frame
		var page := ecran.find_child("ApresFinisseursPage", true, false) as Control
		check(page != null and ecran.find_child("ApresMatchClassement", true, false) == null, etiquette + " : page plein écran")
		check(ecran.find_children("*", "ScrollContainer", true, false).is_empty(), etiquette + " : aucun défilement")
		var largeurs: Array[float] = []
		for k in 4:
			var carte := ecran.find_child("ApresFinisseursTranche%d" % k, true, false) as Control
			check(carte != null and Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0).encloses(carte.get_global_rect()), "%s : tranche %d dans l'écran" % [etiquette, k])
			if carte == null: continue
			largeurs.append(carte.size.x)
			var titre := carte.find_child("Titre", true, false) as Label
			check(titre != null and titre.get_minimum_size().x <= carte.size.x, "%s : titre de la tranche %d entier" % [etiquette, k])
		check(largeurs.size() == 4 and largeurs[0] > largeurs[1] and largeurs[3] >= largeurs[2] and largeurs[2] >= floorf(270.0 * taille.y / 1080.0), "%s : largeur selon la durée, minimum lisible : %s" % [etiquette, str(largeurs)])
		var premiere := ecran.find_child("ApresFinisseursTranche0", true, false)
		check(premiere != null and (premiere.find_child("Titre", true, false) as Label).text == "LES TITULAIRES" and (premiere.find_child("Essais", true, false) as Label).text == "2 essais" and (premiere.find_child("Melees", true, false) as Label).text == "Mêlée 4 / 7", etiquette + " : tranche des titulaires (essais, mêlées)")
		for k in 8:
			var ligne := ecran.find_child("ApresFinisseursLigne_f%d" % (16 + k), true, false) as Control
			check(ligne != null and ligne.get_global_rect().end.y <= taille.y + 1.0 and ligne.get_global_rect().end.x <= taille.x + 1.0, "%s : ligne du n° %d dans l'écran (%s)" % [etiquette, 16 + k, str(ligne.get_global_rect()) if ligne != null else "absente"])
		var seizieme := ecran.find_child("ApresFinisseursLigne_f16", true, false)
		if seizieme != null:
			var valeurs: Array = ["Entre", "Minutes", "Metres", "Plaquages"].map(func(n: String): return (seizieme.find_child(n, true, false) as Label).text)
			check(valeurs == ["50′", "30′", "10", "3"], "%s : entré, minutes, mètres, plaquages : %s" % [etiquette, str(valeurs)])
		var joueur := ecran.find_child("ApresMatchJoueur_f16", true, false) as Button
		directeur.cibles.clear()
		if joueur != null: joueur.pressed.emit()
		check(directeur.cibles == [{"kind": "player", "id": "f16"}], "%s : nom du joueur → sa fiche : %s" % [etiquette, str(directeur.cibles)])
		var petits := ecran.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and l.get_theme_font_size("font_size") < 12)
		check(petits.is_empty(), "%s : aucun texte sous 12 px (%d)" % [etiquette, petits.size()])
		if not capture.is_empty() and DisplayServer.get_name() != "headless":
			for i in 12: await process_frame
			await RenderingServer.frame_post_draw
			var fichier := "%s-finisseurs-%d.png" % [capture.get_basename(), taille.y]
			check(root.get_texture().get_image().save_png(fichier) == OK, "Capture : " + fichier)
		var retour := ecran.find_child("ApresFinisseursRetour", true, false) as Button
		check(retour != null, etiquette + " : retour")
		if retour != null: retour.pressed.emit()
		for i in 8: await process_frame
		check(ecran.find_child("ApresMatchBilan", true, false) != null and ecran.find_child("ApresFinisseursPage", true, false) == null, etiquette + " : retour au verdict")
	var sans := modele("victoire", true)
	sans.live.finisseurs = {"bilan": [], "entres": []}
	ecran.update_frame(sans)
	for i in 8: await process_frame
	var menu := ecran.find_child("ApresMatchPlus", true, false) as MenuButton
	check(ecran.find_child("ApresFinisseursLien", true, false) == null and menu != null and not (menu.get_meta("cibles", []) as Array).any(func(c: Dictionary): return c.get("page") == "finisseurs"), "Aucun remplaçant entré : pas d'accès aux finisseurs")

func bouton(ecran: Control, nom: String) -> Button:
	return ecran.find_child(nom, true, false) as Button

func run() -> void:
	# Comme la coque du jeu (shell.gd) : pas d'étirement, un pixel de l'écran = un pixel réel.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	var app := FauxApp.new()
	app.navigation_controller = FauxNavigation.new()
	app.add_child(app.navigation_controller)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	var directeur := FauxDirecteur.new()
	root.add_child(directeur)
	var ecran: Control = ApresMatch.new()
	ecran.app = app
	ecran.director = directeur
	app.add_child(ecran)
	ecran.update_frame(modele("victoire", true))
	for i in 8: await process_frame
	# Grand bandeau : verdict, score géant, informations.
	var verdict := ecran.find_child("ApresMatchVerdict", true, false) as Label
	check(verdict != null and verdict.text == "VICTOIRE", "Verdict en mots : " + (verdict.text if verdict != null else "absent"))
	check(ecran.find_child("ApresMatchPastilleV", true, false) != null, "Pastille V")
	var score := ecran.find_child("ApresMatchScoreChiffres", true, false) as Label
	check(score != null and score.text == "24 – 21" and score.get_theme_font_size("font_size") >= 80, "Score géant au centre du bandeau : " + (score.text if score != null else "absent"))
	# Récit : phrase-titre sous le score, souvenir du match dans le titre du fil avec le lien vers la fiche du joueur.
	var titre_recit := ecran.find_child("ApresMatchTitre", true, false) as Label
	check(titre_recit != null and titre_recit.text == "Menés à la pause, devant à la fin" and titre_recit.get_index() == score.get_parent().get_index() + 1, "Phrase-titre du moteur juste sous le score : " + (titre_recit.text if titre_recit != null else "absente"))
	var souvenir := ecran.find_child("ApresMatchSouvenir", true, false)
	check(souvenir != null and (souvenir.find_child("ApresMatchSouvenirTexte", true, false) as Label).text.begins_with("Il a marqué"), "Souvenir du match affiché")
	check(souvenir != null and souvenir.find_child("ApresMatchJoueur_p4", true, false) is Button and (souvenir.find_child("ApresMatchJoueur_p4", true, false) as Button).get_meta("cible", {}) == {"kind": "player", "id": "p4"}, "Souvenir : le joueur mène à sa fiche")
	var contexte := ecran.find_child("ApresMatchContexte", true, false) as Label
	check(contexte != null and contexte.text.begins_with("Division test · J9"), "Compétition et journée lues dans les données : " + (contexte.text if contexte != null else ""))
	check(ecran.find_child("ApresMatchRang", true, false) != null, "Classement avant → après dans le bandeau")
	var delta_bandeau := ecran.find_child("ApresMatchRangDelta", true, false) as Label
	check(delta_bandeau != null and delta_bandeau.text == "1", "Bandeau : ▲ 1 place (delta du moteur)")
	var essais := ecran.find_child("ApresMatchEssais", true, false)
	check(essais != null and essais.find_children("*", "Label", true, false).any(func(l: Label): return l.text == "2 – 3"), "Bandeau : essais 2 – 3")
	var bonus := ecran.find_child("ApresMatchBonus", true, false)
	check(bonus != null and bonus.find_children("*", "Label", true, false).any(func(l: Label): return l.text == "1 – 1"), "Bandeau : bonus de la journée des deux clubs (1 – 1)")
	var forme_nous := ecran.find_child("ApresMatchForme", true, false)
	check(forme_nous != null and forme_nous.get_children().filter(func(n: Node): return n is PanelContainer and n.find_child("FondPastille", true, false) != null).size() == 5, "Bandeau : forme de notre club, cinq pastilles")
	check(ecran.find_child("ApresMatchHomme", true, false) != null and ecran.find_child("ApresMatchHomme", true, false).find_child("PastilleNote", true, false) != null, "Bandeau : homme du match et sa note")
	check(ecran.find_child("ApresMatchDepartage", true, false) == null, "Match de championnat gagné au score : aucun mot de départage")
	var bandeau := ecran.find_child("ApresMatchBandeau", true, false) as Control
	check(bandeau != null and bandeau.size.y >= 120.0 and bandeau.size.y <= 230.0, "Grand bandeau du score : %s px de haut" % (str(bandeau.size.y) if bandeau != null else "absent"))
	# Bilan en chiffres : sept barres, valeurs du moteur, statistiques faibles marquées.
	var attendues := {"possession": ["52 %", "48 %"], "territoire": ["55 %", "45 %"], "metres": ["449", "196"], "plaquages": ["30", "11"], "melees": ["4/5", "2/2"], "touches": ["5/6", "6/8"], "penalites": ["10", "10"]}
	var ordre: Array = []
	for n: Node in ecran.find_children("ApresMatchStat_*", "PanelContainer", true, false): ordre.append(str(n.name).trim_prefix("ApresMatchStat_"))
	check(ordre == ["possession", "territoire", "metres", "plaquages", "melees", "touches", "penalites"], "Sept barres dans l'ordre de la maquette : " + str(ordre))
	for cle: String in attendues:
		var ligne := ecran.find_child("ApresMatchStat_" + cle, true, false)
		var textes: Array = ligne.find_children("*", "Label", true, false).filter(func(l: Label): return l.name in ["Valeur0", "Valeur1", "ApresMatchToucheMesure"]).map(func(l: Label): return l.text) if ligne != null else []
		check(textes == attendues[cle], "Barre %s : valeurs du moteur %s (lu %s)" % [cle, str(attendues[cle]), str(textes)])
	var barre_plaquages := ecran.find_child("ApresMatchStat_plaquages", true, false)
	var barre := barre_plaquages.find_child("Barre", true, false) if barre_plaquages != null else null
	check(barre != null and absf(float(barre.get("part")) - 30.0 / 41.0) < 0.001, "Barre des plaquages manqués : part 30 / 41")
	for cle: String in attendues:
		var faible := bool(ecran.find_child("ApresMatchStat_" + cle, true, false).get_meta("faible", false))
		check(faible == (cle in ["plaquages", "melees"]), "Statistique %s %s" % [cle, "faible (▼)" if cle in ["plaquages", "melees"] else "sans ▼"])
	check(ecran.find_child("ApresMatchStat_plaquages", true, false).find_child("Libelle", true, false).get_theme_color("font_color") == Charte.PERTE, "Statistique faible : libellé en rouge")
	# Chaque statistique à levier porte son bouton vers son écran.
	var leviers := {"territoire": {"kind": "menu", "route": "Plan de jeu"}, "plaquages": {"kind": "menu", "route": "Plan de jeu"}, "melees": {"kind": "menu", "route": "Composition"},
		"touches": {"kind": "training", "id": "team"}, "penalites": {"kind": "training", "id": "team"}}
	for cle: String in leviers:
		var b := bouton(ecran, "ApresMatchStatLevier_" + cle)
		check(b != null and b.get_meta("cible", {}) == leviers[cle], "Levier de %s : %s" % [cle, str(b.get_meta("cible", {}) if b != null else "absent")])
	for cle: String in ["possession", "metres"]: check(bouton(ecran, "ApresMatchStatLevier_" + cle) == null, "Pas de bouton sans levier : " + cle)
	# Leviers du « pourquoi » : ceux qu'une statistique porte ne sont pas répétés ; condition et préparation chez Gabi.
	check(bouton(ecran, "ApresMatchLevier_condition") != null and bouton(ecran, "ApresMatchLevier_condition").get_meta("cible", {}) == {"kind": "menu", "route": "Effectif"}, "Levier condition → Effectif (chez Gabi)")
	check(bouton(ecran, "ApresMatchLevier_preparation") != null and bouton(ecran, "ApresMatchLevier_preparation").get_meta("cible", {}) == {"kind": "menu", "route": "Préparation"}, "Préparer la semaine → Préparation")
	check(bouton(ecran, "ApresMatchLevier_tactique") == null and bouton(ecran, "ApresMatchLevier_discipline") == null, "Consignes et entraînement pas répétés chez Gabi")
	check(ApresMatch.cible_levier({"levier": "composition"}).cible == {"kind": "menu", "route": "Composition"}, "Levier composition : Composition")
	var gabi := ecran.find_child("ApresMatchGabiPhrase", true, false) as Label
	check(gabi != null and gabi.text == "Chantier : discipline", "Chantier de Gabi en une puce : " + (gabi.text if gabi != null else ""))
	# Notes : trois meilleurs, trois moins bons, lien vers toutes les notes.
	var meilleurs: Array = ecran.find_children("ApresMatchNote_*", "Button", true, false).filter(func(b: Button): return b.get_meta("groupe") == "meilleur").map(func(b: Button): return str(b.name).trim_prefix("ApresMatchNote_"))
	var moins: Array = ecran.find_children("ApresMatchNote_*", "Button", true, false).filter(func(b: Button): return b.get_meta("groupe") == "moins").map(func(b: Button): return str(b.name).trim_prefix("ApresMatchNote_"))
	# Le banc de finisseurs (f16 à f23, notes 5,8 à 7,55) joue aussi : 7 titulaires notés + 8 remplaçants = 15 notes.
	check(meilleurs == ["p9", "f23", "f22"] and moins == ["p4", "f16", "p2"], "Trois meilleurs %s, trois moins bons %s" % [str(meilleurs), str(moins)])
	var toutes := bouton(ecran, "ApresMatchToutesNotes")
	check(toutes != null and toutes.text == "Les 15 notes →" and toutes.get_meta("cible", {}).get("kind") == "detail", "Lien vers les 15 notes")
	# Fil du score en escalier.
	check(ecran.find_child("ApresMatchFilCourbe", true, false) != null, "Fil du score en escalier")
	var natures: Array = ecran.find_children("ApresMatchMarque*", "Control", true, false).map(func(m: Control): return m.get_meta("nature"))
	check(natures == ["PÉNALITÉ", "ESSAI TRANSFORMÉ"], "Fil du score : nature de chaque marque : " + str(natures))
	var marque_adverse := ecran.find_child("ApresMatchMarque1", true, false) as Control
	check(marque_adverse != null and marque_adverse.tooltip_text.contains("J. Pell") and marque_adverse.tooltip_text.contains("transf. R. Howell") and marque_adverse.tooltip_text.contains("3–7"), "Marche adverse : auteur, transformation, score : " + (marque_adverse.tooltip_text if marque_adverse != null else ""))
	var marque_nous := bouton(ecran, "ApresMatchMarque0")
	check(marque_nous != null and marque_nous.get_meta("cible", {}) == {"kind": "player", "id": "p9"}, "Marche de notre joueur : sa fiche")
	# Classement complet, zones des données, légende, variation ▲▼.
	for rang in range(1, 13): check(ecran.find_child("ApresMatchLigne%d" % rang, true, false) != null, "Ligne du classement n° %d" % rang)
	var premiere := ecran.find_child("ApresMatchLigne1", true, false)
	var derniere := ecran.find_child("ApresMatchLigne12", true, false)
	check(premiere != null and premiere.get_meta("zone") == "playoff" and derniere != null and derniere.get_meta("zone") == "relegation", "Zones réelles du championnat sur les lignes")
	check(ecran.find_child("ApresMatchLegende", true, false) != null, "Légende des zones")
	check(premiere != null and premiere.find_child("StandingsZoneMark", true, false) != null, "Symbole de zone dessiné")
	var delta3 := ecran.find_child("ApresMatchLigne3", true, false).find_child("Delta", true, false)
	var delta1 := premiere.find_child("Delta", true, false) if premiere != null else null
	check(delta3 != null and int(delta3.get_meta("delta", 0)) == 1 and delta3.find_children("*", "Control", true, false).any(func(n: Node): return n.get("forme") == "haut"), "Classement : ▲ pour notre club (+1)")
	check(delta1 != null and delta1.find_children("*", "Label", true, false).any(func(l: Label): return l.text == "="), "Classement : « = » sans changement")
	var lien_classement := bouton(ecran, "ApresMatchClassementLien")
	check(lien_classement != null and lien_classement.get_meta("cible", {}) == {"kind": "competition", "id": "div-test"}, "Classement complet de la compétition à un clic")
	var forme := premiere.find_child("Forme", true, false) if premiere != null else null
	check(forme != null and forme.get_child_count() == 5, "Forme : cinq pastilles")
	check(forme != null and forme.get_child(2).name.begins_with("ApresMatchPastilleN") and forme.get_child(1).name.begins_with("ApresMatchPastilleD"), "Forme : un nul s'affiche N, une défaite D")
	check(ApresMatch.forme_vnd(["W", "D", "L"]) == ["V", "N", "D"] and ApresMatch.forme_vnd(["V", "N", "D"]) == ["V", "N", "D"], "Forme brute W/D/L : le nul (D) devient N")
	var sixieme := ecran.find_child("ApresMatchLigne6", true, false)
	var forme6 := sixieme.find_child("Forme", true, false) if sixieme != null else null
	check(forme6 != null and forme6.get_child_count() == 3 and forme6.get_child(1).name.begins_with("ApresMatchPastilleN"), "Forme W/D/L affichée V N D")
	for m in 5: check(ecran.find_child("ApresMatchAutreMatch%d" % m, true, false) != null, "Autre match de la journée n° %d" % m)
	# Charte finale : un seul aplat doré, « Valider le résultat », en pilule.
	var dores := aplats_dores(ecran)
	check(dores == ["ApresMatchValiderFond"], "Un seul aplat doré, Valider le résultat : " + str(dores))
	var fond_valider := ecran.find_child("ApresMatchValiderFond", true, false)
	check(fond_valider != null and float(fond_valider.get("rayon")) < 0.0, "Valider le résultat : pilule dorée")
	var texte_valider := ecran.find_child("ApresMatchValiderTexte", true, false) as Label
	check(texte_valider != null and texte_valider.get_theme_color("font_color") == Charte.PANNEAU, "Valider le résultat : texte PANNEAU sur le doré")
	for nom in ["ApresMatchBandeau", "ApresMatchBilan", "ApresMatchFil", "ApresMatchNotes", "ApresMatchGabi", "ApresMatchClassement", "ApresMatchAutresMatchs"]:
		var panneau := ecran.find_child(nom, true, false) as PanelContainer
		var sp := panneau.get_theme_stylebox("panel") as StyleBoxFlat if panneau != null else null
		check(sp != null and sp.corner_radius_top_left == Charte.RAYON_PANNEAU and sp.border_width_left + sp.border_width_top + sp.border_width_right + sp.border_width_bottom == 0, "Panneau %s : rayon 18, sans bordure" % nom)
	check(cadres_complets(ecran).is_empty(), "Aucun cadre complet : " + str(cadres_complets(ecran)))
	for cote in 2:
		var plaque := ecran.find_child("ApresMatchPlaque%d" % cote, true, false)
		var traces: Array = plaque.find_children("*", "Control", true, false).filter(func(n: Node): return n.get("forme") == "pave" and n.name != "Ecusson") if plaque != null else [null]
		check(plaque != null and traces.is_empty() and plaque.find_child("Ecusson", true, false) != null, "Plaque %d : écusson du club, sans fond à sa couleur" % cote)
	var fond_v := ecran.find_child("ApresMatchPastilleV", true, false).find_child("FondPastille", true, false)
	check(fond_v != null and float(fond_v.get("rayon")) < 0.0 and fond_v.get("couleur") == Charte.V, "Pastille V : pilule pleine vert clair")
	var forme_d: Node = forme.get_child(1).find_child("FondPastille", true, false) if forme != null else null
	check(forme_d != null and (forme_d.get("couleur") as Color).a == 0.0 and forme_d.get("bord") == Charte.D, "Pastille D : contour doré, sans aplat")
	var forme_n: Node = forme.get_child(2).find_child("FondPastille", true, false) if forme != null else null
	check(forme_n != null and (forme_n.get("couleur") as Color).a > 0.0 and (forme_n.get("couleur") as Color).a < 1.0, "Pastille N : demi-pleine")
	var fonds_lignes: Array = []
	for rang in range(1, 13):
		var ligne_c := ecran.find_child("ApresMatchLigne%d" % rang, true, false) as PanelContainer
		var sl := ligne_c.get_theme_stylebox("panel") as StyleBoxFlat if ligne_c != null else null
		if sl != null and rang != 3: fonds_lignes.append(sl.bg_color.a)
	check(fonds_lignes.size() == 11 and fonds_lignes.all(func(a: float): return a == 0.0), "Classement sans bandes alternées : " + str(fonds_lignes))
	var notre_ligne := ecran.find_child("ApresMatchLigne3", true, false) as PanelContainer
	var style_nous := notre_ligne.get_theme_stylebox("panel") as StyleBoxFlat if notre_ligne != null else null
	check(style_nous != null and style_nous.bg_color == Charte.SELECTION and style_nous.corner_radius_top_left > 0, "Notre club : ligne sélectionnée (SELECTION, coins arrondis)")
	var defauts_1080 := hors_ecran(ecran, Vector2i(1920, 1080), 16.0)
	check(defauts_1080.is_empty(), "1920×1080 : page sans défilement, rien hors de l'écran : " + str(defauts_1080))
	var capture := OS.get_environment("CD_APRES_MATCH_PNG")
	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(capture) == OK, "Capture : " + capture)
	# Tout ce qui a l'air cliquable ouvre quelque chose.
	var connus := ["club", "player", "menu", "date", "competition", "training"]
	for b: BaseButton in boutons(ecran):
		if b is MenuButton:
			var cibles: Array = b.get_meta("cibles", [])
			check(cibles.size() >= 2, "Menu Plus : au moins deux entrées")
			for k in range(1, cibles.size()):
				# Les sous-pages de l'écran (détail, finisseurs) sont vérifiées plus bas.
				if str(cibles[k].get("kind", "")) == "detail": continue
				directeur.cibles.clear()
				(b as MenuButton).get_popup().id_pressed.emit(k)
				check(directeur.cibles.size() == 1, "Entrée %d du menu Plus ouvre un écran" % k)
			continue
		if b.name == "ApresMatchValider":
			b.pressed.emit()
			check(directeur.commandes == ["finish_round"], "Valider le résultat envoie finish_round")
			continue
		if b.has_meta("carte_clic"): continue
		var cible: Dictionary = b.get_meta("cible", {})
		if str(cible.get("kind", "")) == "detail" or b.disabled: continue
		directeur.cibles.clear()
		b.pressed.emit()
		var ok: bool = directeur.cibles.size() == 1 and str(directeur.cibles[0].get("kind", "")) in connus and (not str(directeur.cibles[0].get("id", "")).is_empty() or not str(directeur.cibles[0].get("route", "")).is_empty())
		check(ok, "Clic sur %s ouvre un écran : %s" % [b.name, str(directeur.cibles)])
	# Joueur adverse (marche du fil) : clic = mini-fiche (pas une fenêtre, pas la fiche du club), re-clic la range.
	var adverse := ecran.find_child("ApresMatchMarque1", true, false) as Button
	check(adverse != null and adverse.has_meta("fiche_adverse") and not adverse.has_meta("cible"), "Marche adverse : mini-fiche, aucun écran visé")
	if adverse != null:
		directeur.cibles.clear()
		adverse.pressed.emit()
		await process_frame
		check(ecran.get_node_or_null("MiniFicheAdverse") != null and directeur.cibles.is_empty(), "Joueur adverse : le clic ouvre la mini-fiche (aucun écran)")
		adverse.pressed.emit()
		await process_frame
		check(ecran.get_node_or_null("MiniFicheAdverse") == null, "Joueur adverse : re-clic range la mini-fiche")
		var fiche: Control = ecran.montrer_fiche_adverse(adverse, "x4", "J. Pell", {"id": 100, "name": NOMS[0]}, 1)
		var textes: Array = fiche.find_children("*", "Label", true, false).map(func(l: Label): return l.text) if fiche != null else []
		check(fiche != null and not fiche.is_class("Window") and ("Ailier · " + NOMS[0]) in textes and "—" in textes, "Mini-fiche adverse : poste, club, niveau inconnu : " + str(textes))
		ecran.cacher_fiche_adverse()
	var indispo := ecran.find_child("ApresMatchClubLigne12", true, false) as Button
	check(indispo != null and indispo.disabled and indispo.tooltip_text.begins_with("Fiche du club indisponible"), "Club indisponible : lien grisé et raison écrite")
	var autres := ecran.find_child("ApresMatchAutresMatchs", true, false)
	var coupes: Array = autres.find_children("*", "Label", true, false).filter(func(l: Label): return l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) if autres != null else [null]
	check(coupes.is_empty(), "Autres matchs sans troncature")
	# Anneau de focus du bouton doré : jamais au repos ni à la souris, seulement au clavier ; doré, en pilule.
	var cadre_focus := ecran.find_child("ApresMatchValiderFocus", true, false) as Control
	check(cadre_focus != null and not cadre_focus.visible, "Bouton or : pas de cadre de focus au repos")
	var anneau := cadre_focus.get_theme_stylebox("panel") as StyleBoxFlat if cadre_focus != null else null
	check(anneau != null and anneau.border_color == Charte.OR and anneau.border_width_left == 2 and anneau.corner_radius_top_left >= Charte.RAYON_PILULE, "Anneau de focus : doré, 2 px, en pilule")
	var touche := InputEventKey.new()
	touche.keycode = KEY_TAB
	touche.pressed = true
	ecran._input(touche)
	(ecran.find_child("ApresMatchValider", true, false) as Control).grab_focus()
	await process_frame
	check(cadre_focus != null and cadre_focus.visible, "Bouton or : cadre de focus en navigation au clavier")
	var souris := InputEventMouseButton.new()
	souris.pressed = true
	ecran._input(souris)
	check(cadre_focus != null and not cadre_focus.visible, "Bouton or : cadre retiré dès la souris")
	check(ecran.find_child("ApresMatchJoueur_p9", true, false) != null and ecran.find_child("ApresMatchJoueur_p9", true, false).has_meta("carte_joueur") and not ecran.find_child("ApresMatchJoueur_p9", true, false).find_children("CarteJoueurInfo_*", "Control", true, false).is_empty(), "Homme du match : fiche au clic, carte au survol du bouton (i)")
	var club_ligne := ecran.find_child("ApresMatchClubLigne5", true, false) as Button
	directeur.cibles.clear()
	if club_ligne != null: club_ligne.pressed.emit()
	check(directeur.cibles == [{"kind": "club", "id": "104"}], "Club du classement → sa fiche : " + str(directeur.cibles))
	var fenetres := root.find_children("*", "Window", true, false).filter(func(w: Window): return w.visible)
	check(fenetres.is_empty(), "Aucune fenêtre ouverte : " + str(fenetres))
	# Sous-page du détail (statistiques complètes, notes du XV, journal) et retour.
	(ecran.find_child("ApresMatchVoirPlus", true, false) as Button).pressed.emit()
	for i in 4: await process_frame
	check(ecran.find_child("ApresMatchDetailTitre", true, false) != null and ecran.find_child("ApresMatchJournal", true, false) != null, "Toutes les statistiques : statistiques, notes, journal")
	var notes_detail: Array = ecran.find_child("ApresMatchNotesDefile", true, false).find_children("ApresMatchJoueur_*", "Button", true, false) if ecran.find_child("ApresMatchNotesDefile", true, false) != null else []
	check(notes_detail.size() == 15, "Détail : les 15 notes de notre groupe, remplaçants compris (%d)" % notes_detail.size())
	var lignes_stats: Array = ecran.find_child("ApresMatchStatsDefile", true, false).find_children("*", "Label", true, false).filter(func(l: Label): return l.text == "Passes") if ecran.find_child("ApresMatchStatsDefile", true, false) != null else []
	check(lignes_stats.size() == 1, "Détail : toutes les statistiques du moteur (Passes comprise)")
	check(ecran.find_child("ApresMatchClassement", true, false) != null, "Le classement reste à droite pendant le détail")
	var retour := ecran.find_child("ApresMatchRetour", true, false) as Button
	check(retour != null, "Retour au bilan")
	if retour != null: retour.pressed.emit()
	for i in 4: await process_frame
	check(ecran.find_child("ApresMatchBilan", true, false) != null, "Retour au bilan en chiffres")
	# Défaite sans raison : verdict, puce de Gabi sans chantier inventé.
	ecran.update_frame(modele("defaite", false))
	for i in 4: await process_frame
	verdict = ecran.find_child("ApresMatchVerdict", true, false) as Label
	check(verdict != null and verdict.text == "DÉFAITE", "Défaite en mots")
	check(ecran.find_child("ApresMatchSouvenir", true, false) == null, "Pas de souvenir : aucun panneau vide")
	check(ecran.find_child("ApresMatchPastilleD", true, false) != null, "Pastille D")
	gabi = ecran.find_child("ApresMatchGabiPhrase", true, false) as Label
	check(gabi != null and gabi.text == "Rien d’alarmant", "Aucune raison : puce de Gabi sans chantier : " + (gabi.text if gabi != null else ""))
	check(bouton(ecran, "ApresMatchLevier_preparation") != null, "Aucune raison : Préparer la semaine reste")
	# Match amical / sélection : ni classement, ni bonus, ni forme ; le reste de l'écran tient.
	var amical := modele("nul", true)
	amical.live.direct.journee = {}
	amical.live.score = [17, 17]
	amical.live.direct.recit = null
	amical.live.direct.score = [17, 17]
	ecran.update_frame(amical)
	for i in 6: await process_frame
	check(ecran.find_child("ApresMatchClassement", true, false) == null and ecran.find_child("ApresMatchRang", true, false) == null and ecran.find_child("ApresMatchBonus", true, false) == null, "Sans classement : ni tableau, ni classement, ni bonus au bandeau")
	verdict = ecran.find_child("ApresMatchVerdict", true, false) as Label
	check(verdict != null and verdict.text == "MATCH NUL" and ecran.find_child("ApresMatchPastilleN", true, false) != null, "Match nul : mot et pastille N")
	check(ecran.find_child("ApresMatchValider", true, false) != null, "Sans classement : Valider le résultat reste")
	check(ecran.find_child("ApresMatchTitre", true, false) == null and ecran.find_child("ApresMatchSouvenir", true, false) == null, "Sans récit du moteur : ni phrase ni souvenir inventés")
	# Prolongation et tirs au but : mot du départage, fil jusqu'à la 100e.
	var tab := modele("victoire", true)
	tab.next.phase = "quarter"
	tab.live.decision = {"kind": "shootout", "winner": 102, "motif": "aux tirs au but", "extraTime": true}
	tab.live.pair = [102, 100]
	ecran.update_frame(tab)
	for i in 6: await process_frame
	var departage := ecran.find_child("ApresMatchDepartage", true, false) as Label
	check(departage != null and departage.text == "QUALIFICATION APRÈS PROLONGATION · AUX TIRS AU BUT", "Départage écrit : " + (departage.text if departage != null else "absent"))
	var courbe := ecran.find_child("ApresMatchFilCourbe", true, false)
	check(courbe != null and float(courbe.get("fin")) == 100.0, "Prolongation : fil du score jusqu'à la 100e")
	# Match chargé (16 marques) et toutes les tailles : Valider, Gabi, fil et boutons dans l'écran, aucune barre de défilement.
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(2560, 1440)]:
		for marques_n in [2, 16]:
			root.size = taille
			ecran.update_frame(modele("victoire" if marques_n == 2 else "defaite", true, marques_n))
			for i in 20: await process_frame
			var marge := 16.0 if taille.y >= 1080 else 12.0
			var etiquette := "%d×%d (%d marques)" % [taille.x, taille.y, marques_n]
			var v := ecran.find_child("ApresMatchValider", true, false) as Control
			check(v != null and v.get_global_rect().end.y <= taille.y - marge and v.get_global_rect().end.x <= taille.x, "%s : Valider le résultat dans l'écran (%s)" % [etiquette, str(v.get_global_rect()) if v != null else "absent"])
			check(ecran.find_children("ApresMatchMarque*", "Control", true, false).size() == marques_n, "%s : chaque marque a sa marche" % etiquette)
			var defauts := hors_ecran(ecran, taille, marge)
			check(defauts.is_empty(), "%s : page sans défilement, rien hors de l'écran : %s" % [etiquette, str(defauts)])
			var petits := ecran.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and l.get_theme_font_size("font_size") < 12)
			check(petits.is_empty(), "%s : aucun texte sous 12 px (%d)" % [etiquette, petits.size()])
			var phrase := ecran.find_child("ApresMatchTitre", true, false) as Label
			check(phrase != null and phrase.get_minimum_size().x <= phrase.size.x + 0.5 and phrase.get_global_rect().end.y <= (ecran.find_child("ApresMatchBandeau", true, false) as Control).get_global_rect().end.y, "%s : phrase-titre entière dans le bandeau" % etiquette)
			var memoire := ecran.find_child("ApresMatchSouvenir", true, false) as Control
			var lien_journal := ecran.find_child("ApresMatchJournalLien", true, false) as Control
			check(memoire != null and memoire.get_global_rect().end.x <= lien_journal.get_global_rect().position.x and lien_journal.get_global_rect().end.x <= (ecran.find_child("ApresMatchFil", true, false) as Control).get_global_rect().end.x, "%s : souvenir entier entre le titre et le journal" % etiquette)
			if not capture.is_empty() and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png("%s-%d-%d.png" % [capture.get_basename(), taille.y, marques_n]) == OK, "Capture " + etiquette)
			var levier := bouton(ecran, "ApresMatchStatLevier_territoire")
			var en_puce := levier != null and levier.get_parent() is VBoxContainer
			check(levier != null and levier.is_visible_in_tree() and en_puce == (taille.x < 1500), "%s : levier Consignes %s" % [etiquette, "en puce sous son libellé" if taille.x < 1500 else "dans la colonne des boutons"])
			var notre := ecran.find_child("ApresMatchLigne3", true, false) as Control
			check(notre != null and notre.is_visible_in_tree(), "%s : notre ligne du classement visible" % etiquette)
	await verifier_finisseurs(ecran, directeur)
	if failures.is_empty(): print("Après-match Godot · %d contrôles réussis" % checks)
	else: printerr("Après-match Godot · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
