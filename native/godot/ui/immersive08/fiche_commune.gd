extends RefCounted
## Lecture commune de la fiche joueur complète (player_canvas.gd) et de la mini-fiche au survol (mini_fiche.gd) :
## retrouver un joueur projeté, sa liste d'origine, sa disponibilité, et dessiner la grille des 36 attributs au
## barème de la charte. Aucune donnée de carrière n'est écrite ici ; une donnée absente est omise, jamais inventée.
## Exemple : `FicheCommune.grille_attributs(carte, Vector2(24,64), Vector2(1372,340), joueur, true, "PlayerDetailedAttribute_")`.
const C = preload("res://ui/immersive08/components.gd")
const Echelle = preload("res://ui/echelle_attributs.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Charte = preload("res://ui/charte.gd")
const Fleches = preload("res://ui/fleches_progression.gd")
const PlayerAttributes = preload("res://ui/player_attributes.gd")
const Knowledge = preload("res://ui/player_knowledge_text.gd")
const NotesMatch = preload("res://ui/notes_match.gd")

## Sources d'une fiche : effectif professionnel, marché des joueurs, Espoirs du centre de formation.
const SOURCES := ["squad", "market", "academy"]
## Route de l'écran d'origine de chaque source (retour, fil d'Ariane).
## « selection » : convoqué de SA sélection, fiche ouverte depuis la feuille de match (hors SOURCES : jamais cherché seul).
## « pret » : un des nôtres prêté (prets_page.gd), lu dans la feuille des prêts ; la fiche reste dans l'Effectif.
const ROUTES := {"squad":"Effectif", "market":"Recrutement", "academy":"Formation", "selection":"Sélections", "pret":"Effectif"}
const RETOURS := {"squad":"Retour à l’effectif", "market":"Retour au recrutement", "academy":"Retour à la formation", "selection":"Retour à la feuille de match", "pret":"Retour aux prêts"}

static func _personnes(app: Control, source: String) -> Array:
	match source:
		"squad": return app.model.get("squad", [])
		"market": return app.model.get("market", [])
		"academy": return app.model.get("decisions", {}).get("development", {}).get("academy", [])
		"pret": return load("res://ui/immersive08/prets_page.gd").joueurs_prets(app)
		"selection":
			# Convoqués de la sélection dirigée (knowledge.selection, posé par le moteur) ; jamais un autre joueur.
			var inter: Variant = app.model.get("international")
			return (inter.get("squad", []) if inter is Dictionary else []).filter(func(p: Variant): return p is Dictionary and p.get("knowledge") is Dictionary and p.knowledge.get("selection", false) == true)
	return []

## Fiche d'un convoqué : le retour mène à l'écran de Sélections resté ouvert dessous, le libellé le nomme.
static func retour_selection(app: Control) -> String:
	if load("res://ui/immersive08/tactics_nation.gd").active(app): return str(RETOURS.selection)
	var vue: Variant = app.management_ui.get("international")
	return "Retour à la sélection" if vue is Dictionary and not str(vue.get("navigation_id", "")).is_empty() else "Retour aux Sélections"

## Joueur projeté et sa source ; `source` vide : effectif d'abord, puis marché, puis Espoirs.
static func trouver(app: Control, id: String, source: String = "") -> Dictionary:
	if id.is_empty(): return {}
	if source == "adverse": return adverse(app, id)
	for candidate: String in ([source] if source in SOURCES or source in ["selection", "pret"] else SOURCES):
		for person: Variant in _personnes(app, candidate):
			if person is Dictionary and str(person.get("id", "")) == id: return {"joueur":person, "source":candidate}
	return {}

## Joueur d'un club adverse lu dans la fiche du club déjà chargée (commande de lecture seule « club_sheet ») : seulement
## ce que le jeu en connaît (poste, âge, attributs, club ; niveau selon le brouillard). Fiche du club pas chargée : adversaires
## du match fini (`live.fichesAdverses`).
static func adverse(app: Control, id: String) -> Dictionary:
	var cache: Variant = app.get_meta("club_sheet_cache", {})
	var fiches: Array = cache.sheets.values() if cache is Dictionary and cache.get("sheets") is Dictionary else []
	var live: Variant = app.model.get("live")
	if live is Dictionary and live.get("fichesAdverses") is Array:
		var equipes: Array = live.get("teams", [])
		var nous := int(app.model.get("club", {}).get("id", -1))
		var eux: Array = equipes.filter(func(t: Variant) -> bool: return t is Dictionary and int(t.get("id", -1)) != nous)
		fiches = fiches + [{"name": str(eux[0].get("name", "")) if not eux.is_empty() else "", "squad": live.fichesAdverses}]
	for fiche: Variant in fiches:
		if not fiche is Dictionary: continue
		for person: Variant in fiche.get("squad", []):
			if not person is Dictionary or str(person.get("id", "")) != id: continue
			var joueur: Dictionary = person.duplicate()
			joueur.club = str(fiche.get("name", ""))
			joueur.playerFacts = {"nationality":person.get("nationality"), "flagCode":person.get("flagCode"), "onInternationalDuty":person.get("onInternationalDuty", false), "seniorNationName":person.get("seniorNationName")}
			# Sélections, taille et poids : ceux de la ligne de la fiche du club (club-sheet.cjs), seulement s'ils y figurent.
			for cle: String in ["seniorCaps", "heightCm", "weightKg"]:
				if person.get(cle) is int or person.get(cle) is float: joueur.playerFacts[cle] = person[cle]
			return {"joueur":joueur, "source":"adverse"}
	return {}

## Fiche d'un joueur d'un autre club (décision de Léo du 25/11/2026 : toutes les qualités visibles, Niveau et Potentiel en lettre du
## staff) : quand la ligne passée n'a pas les qualités, on lit celle de la fiche de son club (commande `club_sheet`, demandée une fois,
## la réponse reconstruit la page) comme le dossier de transfert (prospect_profile.gd). Notre joueur ou joueur déjà complet : inchangé.
static func completer(app: Control, player: Dictionary, source: String) -> Dictionary:
	if notre_joueur(source) or not PlayerAttributes.detail(player, false).is_empty() or int(float(str(player.get("clubId", -1)))) < 0: return player
	var savoir: Variant = player.get("knowledge")
	if savoir is Dictionary and savoir.get("stage", "") == "unobserved" and savoir.get("exact", false) != true and float(savoir.get("qualitesLargeur", 0)) <= 0.0: return player
	var Prospect: Script = load("res://ui/prospect_profile.gd")
	if not Prospect.qualites_chargees(app, player):
		Prospect.demander_qualites(app, player)
		return player
	var complet: Dictionary = player.duplicate()
	Prospect.enrichir_interclub(app, complet)
	return complet

## Contexte du club : les joueurs de l'effectif et les Espoirs sont connus en détail ; une piste du marché suit le
## brouillard de connaissance (ui/player_knowledge_text.gd).
static func notre_joueur(source: String) -> bool:
	return source in ["squad", "academy"]

## Identifiants de la liste d'origine, dans l'ordre affiché par l'écran (précédent / suivant de la fiche).
static func liste(app: Control, source: String) -> Array[String]:
	var ids: Array[String] = []
	if source == "squad":
		var copies: Array = []
		for player: Variant in app.model.get("squad", []):
			if not player is Dictionary: continue
			var copie: Dictionary = player.duplicate()
			copie.matchNotes = NotesMatch.joueur(app.model, str(player.get("id", "")))
			copies.append(copie)
		var lecture: Dictionary = app.management_ui.get("roster", {}) if app.management_ui.get("roster") is Dictionary else {}
		# Chargé à l'usage : squad_canvas.gd charge lui-même la mini-fiche (pas de préchargement circulaire).
		for player: Dictionary in load("res://ui/immersive08/squad_canvas.gd").ordered_players(copies, lecture, int(app.model.get("meta", {}).get("season", 1))):
			ids.append(str(player.get("id", "")))
		return ids
	for player: Variant in _personnes(app, source):
		if player is Dictionary: ids.append(str(player.get("id", "")))
	return ids

## « tri : poste » (effectif) ou le nom de la liste d'origine.
static func libelle_liste(app: Control, source: String) -> String:
	if source == "squad":
		var lecture: Variant = app.management_ui.get("roster")
		var tri := str(lecture.get("sort", "Poste")) if lecture is Dictionary else "Poste"
		return "tri : " + tri.to_lower()
	if source == "selection": return "convoqués"
	if source == "pret": return "joueurs prêtés"
	return "pistes du marché" if source == "market" else "Espoirs du centre"

## Statut de feuille lisible : « titulaire n° 2 », « remplaçant n° 18 », « hors groupe » ; vide hors effectif.
static func statut_feuille(player: Dictionary, source: String) -> String:
	if source == "adverse": return str(player.get("club", ""))
	if source == "pret": return "Prêté · " + str(player.get("club", ""))
	if source == "academy": return "Espoir · " + ("U18" if int(player.get("age", 99)) <= 17 else "U21")  # coupure du moteur : 17 ans et moins
	if source != "squad": return ""
	var numero: Variant = player.get("shirtNumber")
	if not (numero is int or numero is float): return "hors groupe"
	return ("titulaire n° %d" if int(numero) <= 15 else "remplaçant n° %d") % int(numero)

## Disponibilité : {etat, texte, couleur}. Blessé, suspendu, en sélection ou en reprise remplacent la forme ;
## le retour n'est donné que s'il est connu (semaines restantes), jamais une date inventée.
static func disponibilite(app: Control, player: Dictionary, source: String) -> Dictionary:
	var injury := float(player.get("injury", 0)) if player.get("injury") is int or player.get("injury") is float else 0.0
	if injury > 0:
		var label := preload("res://ui/club_mail.gd").injury_label(app.model, player)
		var semaines := ceili(injury)
		return {"etat":"blesse", "texte":"%s · %s" % [label, preload("res://ui/club_mail.gd").duree_blessure(player, "retour dans %d sem." % semaines)], "couleur":Charte.D}
	var suspension: Variant = player.get("suspension")
	if (suspension is int or suspension is float) and float(suspension) > 0:
		return {"etat":"suspendu", "texte":"Suspendu · %d match%s" % [int(suspension), "s" if int(suspension) > 1 else ""], "couleur":Charte.D}
	var facts: Variant = player.get("playerFacts")
	if facts is Dictionary and facts.get("onInternationalDuty", false):
		var nation := str(facts.get("seniorNationName", "")) if facts.get("seniorNationName") is String else ""
		return {"etat":"selection", "texte":"En sélection" + (" · " + nation if not nation.is_empty() else ""), "couleur":Charte.N}
	if source == "squad" and P.player_in_recovery(app.model, str(player.get("id", ""))):
		return {"etat":"reprise", "texte":"En reprise", "couleur":Charte.N}
	return {"etat":"apte", "texte":"apte", "couleur":Charte.V}

## Condition connue (0-100) ou null.
static func condition(player: Dictionary) -> Variant:
	var value: Variant = player.get("condition")
	return clampf(float(value), 0, 100) if value is int or value is float else null

## « 2027 · fin de saison » quand le contrat s'achève cette saison ; « — » inconnu.
static func echeance(app: Control, player: Dictionary) -> String:
	var fin: Variant = player.get("contractEnd")
	var texte := G.contract_year(fin)
	if texte != "—" and int(fin) <= int(app.model.get("meta", {}).get("season", 1)): texte += " · fin de saison"
	return texte

## Valeurs des 36 attributs si elles sont connues, sinon {} (afficher « — »).
static func valeurs(player: Dictionary, source: String) -> Dictionary:
	return PlayerAttributes.detail(player, notre_joueur(source))

## Qualités encore en fourchette (option de carrière, player-knowledge.cjs) : {clé: {min, max}}, vide sinon.
static func fourchettes(player: Dictionary) -> Dictionary:
	var plages: Variant = player.get("attributesV2Range")
	return plages if plages is Dictionary else {}

static func moyenne_famille(values: Dictionary, entries: Array) -> Variant:
	if values.is_empty(): return null
	var total := 0.0
	var count := 0
	for pair: Array in entries:
		var value: Variant = values.get(pair[0])
		if value is int or value is float:
			total += float(value)
			count += 1
	return roundi(total / count) if count > 0 else null

## Trois meilleurs et trois plus faibles attributs : [[clé, libellé, valeur], …] ; vides si inconnus.
static func points(values: Dictionary) -> Array:
	var all: Array = []
	for group: Array in PlayerAttributes.GROUPS:
		for pair: Array in group[1]:
			var value: Variant = values.get(pair[0])
			if value is int or value is float: all.append([pair[0], pair[1], value])
	if all.is_empty(): return [[], []]
	all.sort_custom(func(a: Array, b: Array): return float(a[2]) > float(b[2]) or (float(a[2]) == float(b[2]) and str(a[0]) < str(b[0])))
	var faibles := all.slice(maxi(3, all.size() - 3))
	faibles.reverse()
	return [all.slice(0, 3), faibles]

## Grille 4 familles × 9 attributs, en unités du gabarit (2560 × 1440) relatives à `parent`.
## Chaque valeur est un Label nommé `prefixe + clé` : chiffre coloré au barème, « — » en ivoire-3 si inconnu.
## `tailles` : {titre, libelle, valeur, pas} (unités) ; `fourchettes` (facultatif) : {clé: {min, max}} des qualités encore
## en fourchette (option de carrière « En fourchette tant que pas observé ») : « 58-66 » et moyenne de famille « ~62 ».
static func grille_attributs(parent: Control, origine: Vector2, dimension: Vector2, values: Dictionary, prefixe: String, tailles: Dictionary = {}) -> void:
	var fourchettes: Dictionary = tailles.get("fourchettes", {}) if tailles.get("fourchettes") is Dictionary else {}
	var titre := int(tailles.get("titre", 20))
	var libelle := int(tailles.get("libelle", 21))
	var valeur := int(tailles.get("valeur", 25))
	var pas := float(tailles.get("pas", 33))
	var ecart := float(tailles.get("ecart", 28))
	var colonne := (dimension.x - ecart * 3.0) / 4.0
	var fleches: Dictionary = {}
	if tailles.has("app") and tailles.has("joueur"): fleches = Fleches.donnees(tailles.app, tailles.joueur).get("qualites", {})
	# Colonne des pastilles de tendance, à droite des chiffres, seulement quand le joueur en a.
	var retrait := 0.0 if fleches.is_empty() else 44.0
	for i in PlayerAttributes.GROUPS.size():
		var group: Array = PlayerAttributes.GROUPS[i]
		var x := origine.x + i * (colonne + ecart)
		var mot_moy := bool(tailles.get("mot_moyenne", true))
		var entete := D.text(parent, x, origine.y + titre, str(group[0]).to_upper(), titre, Charte.IVOIRE, 700, colonne - (100.0 if mot_moy else 40.0))
		entete.name = prefixe.trim_suffix("_") + "Famille" + str(i)
		entete.tooltip_text = str(group[0])
		# Colonne trop étroite (mini-fiche en 1280 × 720) : le mot clé de la famille, jamais un titre coupé.
		if C.dense() and PlayerAttributes.TITRES_COURTS.has(group[0]) and entete.get_theme_font("font").get_string_size(entete.text, HORIZONTAL_ALIGNMENT_LEFT, -1, entete.get_theme_font_size("font_size")).x > entete.size.x:
			entete.text = str(PlayerAttributes.TITRES_COURTS[group[0]]).to_upper()
		var moyenne: Variant = moyenne_famille(values, group[1])
		if moyenne != null:
			if mot_moy: D.text(parent, x + colonne - 38, origine.y + titre, "moy.", titre - 3, Charte.IVOIRE_2, 500, 56, HORIZONTAL_ALIGNMENT_RIGHT)
			var texte_moy := ("~" if not fourchettes.is_empty() else "") + Echelle.texte(moyenne)
			var chiffre := D.text(parent, x + colonne, origine.y + titre, texte_moy, titre + 2, Echelle.couleur(moyenne), 700, 50 if not fourchettes.is_empty() else 34, HORIZONTAL_ALIGNMENT_RIGHT)
			chiffre.name = prefixe.trim_suffix("_") + "Moyenne" + str(i)
		D.line(parent, Vector2(x, origine.y + titre + 10), Vector2(x + colonne, origine.y + titre + 10), Color(Charte.FILET, .9))
		var entries: Array = group[1]
		for j in entries.size():
			var pair: Array = entries[j]
			var y := origine.y + titre + 10 + pas * (j + 1) - pas * .28
			var place_nom := colonne - (80.0 if fourchettes.has(pair[0]) else 46.0 if fleches.is_empty() else 34.0 + retrait)
			var nom := D.text(parent, x, y, pair[1], libelle, Charte.IVOIRE, 500, place_nom, HORIZONTAL_ALIGNMENT_LEFT, bool(tailles.get("corps", true)))
			# Plancher de 12 px (1280 × 720) : « Chasse au coup de … » prend sa forme courte, sans bulle au survol.
			if C.dense() and PlayerAttributes.COURTS.has(pair[0]):
				var police: Font = nom.get_theme_font("font")
				if police.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x > C.px(place_nom + 10.0):
					nom.text = str(PlayerAttributes.COURTS[pair[0]])
					nom.size.x = C.px(place_nom)
					nom.tooltip_text = ""
					nom.set_meta("libelle_raccourci", true)
			var value: Variant = values.get(pair[0])
			var plage: Variant = fourchettes.get(pair[0])
			if plage is Dictionary and plage.has("min") and plage.has("max"):
				var texte_plage := Echelle.texte_plage(float(plage.min), float(plage.max))
				var milieu := (float(plage.min) + float(plage.max)) / 2.0
				var en_plage := D.text(parent, x + colonne, y, texte_plage, valeur - 4, Echelle.couleur(milieu), 700, 84, HORIZONTAL_ALIGNMENT_RIGHT)
				en_plage.name = prefixe + str(pair[0])
				en_plage.set_meta("fourchette", true)
				en_plage.tooltip_text = "%s · %s / %s" % [pair[1], texte_plage, Echelle.unite()]
				continue
			var number := D.text(parent, x + colonne - retrait, y, PlayerAttributes.caption_qualite(value), valeur, Echelle.couleur(value), 700, 46, HORIZONTAL_ALIGNMENT_RIGHT)
			number.name = prefixe + str(pair[0])
			number.tooltip_text = "%s · %s / %s" % [pair[1], PlayerAttributes.caption_qualite(value), Echelle.unite()] if value != null else "%s · inconnu" % pair[1]
			# Pastille de tendance sur 12 mois à droite du chiffre, petite carte au survol (choix du 07/12/2026).
			if fleches.has(pair[0]):
				var f: Dictionary = fleches[pair[0]]
				var p := Fleches.pastille(parent, Rect2(x + colonne - 40, y - 19, 40, 24), int(f.cran), "Fleche_Qualite_" + str(pair[0]))
				Fleches._survol(tailles.app, parent, Rect2(number.position, Vector2(p.position.x + p.size.x - number.position.x, number.size.y)), f.serie, str(pair[1]), int(f.cran), "Qualite_" + str(pair[0]))

## Légende du barème : six libellés colorés, alignés à droite sur `droite` (unités). Renvoie la largeur occupée.
static func legende(parent: Control, droite: float, ligne: float, taille: int = 18) -> Control:
	var groupe := Control.new()
	groupe.name = "LegendeBaremeAttributs"
	groupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(groupe)
	var police: Font = C.font(700)
	var pixels := maxi(C.plancher, C.px(taille))
	var x := 0.0
	var largeurs: Array[float] = []
	for palier: Array in Charte.BAREME_ATTRIBUTS:
		largeurs.append(police.get_string_size(Echelle.legende_palier(largeurs.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x / C.density + 4)
	var total := 0.0
	for largeur: float in largeurs: total += largeur + 16
	for k in Charte.BAREME_ATTRIBUTS.size():
		var palier: Array = Charte.BAREME_ATTRIBUTS[k]
		var mot := D.text(groupe, x, taille, Echelle.legende_palier(k), taille, palier[1], 700, largeurs[k])
		mot.name = "Palier" + str(k)
		x += largeurs[k] + 16
	D.place(groupe, Rect2(droite - total, ligne - taille, total, taille + 8))
	groupe.tooltip_text = "Barème des attributs, notes de 1 à " + Echelle.unite()
	return groupe
