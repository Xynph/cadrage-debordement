extends RefCounted
## Vestiaire › Cette semaine, « Le tableau du groupe » (choix A de Léo, 08/12/2026, maquette
## captures/revue-nuit-20261208/maquettes/vestiaire/A.png). En haut : moral, confiance, tensions, promesses, relais.
## À gauche tout le groupe en lignes filtrables (rôle, humeur, statut, rôle au contrat, lien avec toi, sujet, Discuter,
## menu ⋯) ; à droite la décision de la semaine, l'humeur du groupe et « À faire au vestiaire ». Page fixe : seule la
## liste défile. En 1280 × 720, « Au contrat » et « Sujet » sont repliés.
## Différence voulue avec la maquette : aucune flèche d'effet sur les réponses ; à la place l'avis de l'adjoint en deux ou
## trois mots (`avis`, lecture seule des données du joueur, jamais l'effet exact).
## Affichage seul : tout vient de la projection du moteur et passe par les commandes existantes.
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const V = preload("res://ui/relationships_visuals.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Fenetre = preload("res://ui/strategy_visuals.gd")
const Liens = preload("res://ui/immersive08/locker_liens.gd")
const Courbe = preload("res://ui/mini_courbe_survol.gd")
const Role = preload("res://ui/role_contrat.gd")

const FILTRE := "locker_semaine_filtre"
const DEFILE := "locker_semaine_defile"
const FILTRES := [["tous", "Tous"], ["voir", "Veulent te voir"], ["mecontents", "Mécontents"], ["inquiets", "Inquiets"],
	["cadres", "Cadres"], ["jeunes", "Jeunes"], ["blesses", "Blessés"]]
## Humeurs (satisfaction du moteur) : [seuil bas, mot, couleur]. Mécontent = sous 45 (seuil des tensions du moteur).
const HUMEURS := [[80, "Heureux", Pastilles.VERT], [65, "Content", Pastilles.TURQUOISE], [55, "Neutre", Charte.IVOIRE_2],
	[45, "Inquiet", Pastilles.ORANGE], [0, "Agacé", Pastilles.ROUGE]]
const CHOIX := {"ecouter": "L'écouter", "cadrer": "Rappeler les exigences", "responsabiliser": "Lui donner un rôle"}
const LIGNE := 62.0
const GAUCHE := 1484.0
const DROITE_X := 1500.0
const DROITE := 748.0
const HAUT := 194.0
const BAS := 1244.0

static func build(app: Control, canvas: Control, data: Dictionary, onglets: Callable) -> Control:
	var racine := Control.new()
	racine.name = "VestiaireSemaine"
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(racine)
	D.place(racine, Rect2(0, 0, 2248, BAS))
	var demandes := a_voir(app, data)
	_tete(app, racine, data)
	onglets.call()
	_chiffres(app, canvas, racine, data)
	_groupe(app, racine, data, demandes)
	_decision(app, racine, data)
	_vie(app, racine, data)
	for label: Label in racine.find_children("*", "Label", true, false): Liens._tenir(label)
	return racine

# ---- Données --------------------------------------------------------------------------------------------------------

static func humeur(score: Variant) -> Array:
	if not (score is int or score is float): return [-1, "—", Charte.IVOIRE_2]
	for h: Array in HUMEURS:
		if float(score) >= float(h[0]): return h
	return HUMEURS[-1]

static func _identite(app: Control, id: String) -> Dictionary:
	return Liens._identite(app, id)

static func _nom(app: Control, id: String) -> String:
	return Liens._nom(app, id)

static func _suivi(data: Dictionary, id: String) -> Dictionary:
	return Liens._suivi(data, id)

static func rang(p: Dictionary) -> String:
	var d: Variant = p.get("discussion")
	return str(d.get("hierarchie", "groupe")) if d is Dictionary else "groupe"

## « Veulent te voir » : la liste « À voir » de l'autre onglet, plus les joueurs dont un courrier attend (après la
## décision de la semaine).
static func a_voir(app: Control, data: Dictionary) -> Array:
	var liste := Liens.liste_a_voir(app, data)
	var place := 1 if not liste.is_empty() and bool(liste[0].get("evenement", false)) else 0
	for c: Variant in load("res://ui/conversation_panneau.gd").donnees(app.model).get("courriers", []):
		if not c is Dictionary or str(c.get("mailId", "")).is_empty(): continue
		var id := str(c.get("playerId", ""))
		if _suivi(data, id).is_empty() or liste.any(func(e): return str(e.id) == id): continue
		liste.insert(place, {"id": id, "raison": str(c.get("sujet", "")), "evenement": false})
		place += 1
	# Entretiens demandés par la Réception (le fil, 10/12/2026) : eux aussi veulent te voir.
	for d: Dictionary in invitations(app.model):
		var id := str(d.get("playerId", ""))
		if _suivi(data, id).is_empty() or liste.any(func(e): return str(e.id) == id): continue
		liste.insert(place, {"id": id, "raison": str(d.get("sujet", "")), "evenement": false})
		place += 1
	return liste

## Entretiens individuels de joueurs demandés par la Réception (lecture seule) ; l'invitation d'un joueur, {} sinon.
static func invitations(model: Dictionary) -> Array:
	var rendu: Array = []
	for d: Variant in load("res://ui/conversation_panneau.gd").donnees(model).get("invitations", []):
		if d is Dictionary and not str(d.get("invitation", "")).is_empty() and not str(d.get("playerId", "")).is_empty(): rendu.append(d)
	return rendu

static func invitation_du_joueur(model: Dictionary, id: String) -> Dictionary:
	for d: Dictionary in invitations(model):
		if str(d.get("playerId", "")) == id: return d
	return {}

## « Discuter » ou le sujet d'un joueur : l'entretien demandé par la Réception s'il y en a un, sinon la discussion habituelle.
static func recevoir(app: Control, id: String) -> void:
	var Panneau = load("res://ui/conversation_panneau.gd")
	var d := invitation_du_joueur(app.model, id)
	if not d.is_empty() and Panneau.parler_invitation(app, str(d.invitation)): return
	Panneau.discuter(app, id)

## Joueurs d'un filtre, ceux qui veulent te voir en tête, puis l'ordre de l'effectif.
static func joueurs(app: Control, data: Dictionary, demandes: Array, filtre: String) -> Array:
	var tous: Array = data.get("players", [])
	var rangs := {}
	for i in demandes.size(): rangs[str(demandes[i].id)] = i
	var ordre := {}
	var squad: Array = app.model.get("squad", [])
	for i in squad.size(): ordre[str(squad[i].get("id", ""))] = i
	var gardes := tous.filter(func(p: Dictionary) -> bool:
		var id := str(p.get("id", ""))
		var score: Variant = p.get("score")
		match filtre:
			"voir": return rangs.has(id)
			"mecontents": return score != null and float(score) < 45.0
			"inquiets": return score != null and float(score) >= 45.0 and float(score) < 55.0
			"cadres": return rang(p) in ["relais", "cadre"]
			"jeunes": return rang(p) == "jeune"
			"blesses": return int(p.get("injury", 0)) > 0
		return true)
	var place := func(p: Dictionary) -> int:
		var id := str(p.get("id", ""))
		return int(rangs[id]) if rangs.has(id) else 1000 + int(ordre.get(id, 999))
	gardes.sort_custom(func(x, y): return place.call(x) < place.call(y))
	return gardes

## Sujet d'un joueur : [mot, couleur, genre ("parler" | "contrat")], [] sinon. Un même mot ouvre toujours la même chose.
static func sujet(app: Control, data: Dictionary, p: Dictionary) -> Array:
	var id := str(p.get("id", ""))
	var Panneau = load("res://ui/conversation_panneau.gd")
	var demande := str(Panneau.courrier_du_joueur(app.model, id).get("sujet", ""))
	if demande.is_empty():
		var s := str(Panneau.sujet_de(app.model, id))
		if s in Panneau.SUJETS_DEMANDES: demande = s
	if demande.is_empty(): demande = str(invitation_du_joueur(app.model, id).get("sujet", ""))
	if not demande.is_empty():
		return [str(Panneau.TITRES.get(demande, "À voir")), Pastilles.VIOLET if demande == "cadre" else Pastilles.ROUGE, "parler"]
	var event: Variant = data.get("event")
	if event is Dictionary and str(event.get("playerId", "")) == id:
		var kind := str(event.get("kind", ""))
		var raison: Array = Liens.RAISONS.get(kind, ["À voir", Pastilles.ORANGE])
		return [str(raison[0]), raison[1], "contrat" if kind == "contrat" else "parler"]
	var tensions: Variant = data.get("tensions")
	if tensions is Dictionary:
		for t: Variant in tensions.get("players", []):
			if t is Dictionary and str(t.get("id", "")) == id and not (t.get("raisons", []) as Array).is_empty():
				var raison: Array = Liens.RAISONS.get(str(t.raisons[0]), ["À voir", Pastilles.ORANGE])
				return [str(raison[0]), raison[1], "contrat" if str(t.raisons[0]) == "contrat" else "parler"]
	if _fin_de_contrat(app, id): return ["Contrat", Charte.OR, "contrat"]
	return []

static func _fin_de_contrat(app: Control, id: String) -> bool:
	var fin: Variant = _identite(app, id).get("contractEnd")
	return (fin is int or fin is float) and int(fin) <= int(app.model.get("meta", {}).get("season", 0))

## Avis du staff sur une réponse : [deux ou trois mots, couleur]. Lecture seule (caractère, humeur, place dans l'équipe) :
## une estimation, jamais l'effet.
static func avis(app: Control, data: Dictionary, event: Dictionary, choix: String) -> Array:
	var id := str(event.get("playerId", ""))
	var p := _suivi(data, id)
	var score: Variant = p.get("score")
	var fragile: bool = str(event.get("kind", "")) == "tension" or (score != null and float(score) < 52.0)
	var trait_ := str(event.get("trait", ""))
	match choix:
		"ecouter": return ["le plus sûr", Pastilles.VERT]
		"cadrer":
			if fragile or trait_ in ["Sensible", "Ambitieux"]: return ["très risqué", Pastilles.ROUGE]
			if trait_ in ["Exigeant", "Competiteur"] and score != null and float(score) >= 70.0: return ["il peut encaisser", Pastilles.ORANGE]
			return ["risqué", Pastilles.ORANGE]
		"responsabiliser":
			var statut := str(_identite(app, id).get("status", ""))
			if int(p.get("injury", 0)) <= 0 and statut not in ["Titulaire", "Remplaçant"]: return ["dur à tenir", Pastilles.ROUGE]
			return ["engage le club", Pastilles.BLEU]
		"contrat":
			return ["à préparer", Pastilles.BLEU] if score == null or float(score) >= 55.0 else ["pas gagné", Pastilles.ORANGE]
	return ["à voir", Charte.IVOIRE_2]

## Adjoint du staff du club ; {} si le club n'en a pas.
static func adjoint(model: Dictionary) -> Dictionary:
	var club: Variant = model.get("club", {}).get("id")
	for equipe: Variant in model.get("staff", {}).get("teams", []):
		if not equipe is Dictionary or equipe.get("id") != club: continue
		for membre: Variant in equipe.get("members", []):
			if not membre is Dictionary: continue
			var fonction := (str(membre.get("roleLabel", "")) + " " + str(membre.get("role", ""))).to_lower()
			if fonction.contains("adjoint") or fonction.contains("coordinateur") or str(membre.get("role", "")) == "assistant": return membre
	return {}

## Promesses en cours : rôles confiés ouverts et promesses de temps de jeu.
static func promesses_en_cours(data: Dictionary) -> int:
	var n := 0
	for c: Variant in data.get("commitments", []):
		if c is Dictionary and str(c.get("status", "")) == "open": n += 1
	for p: Variant in data.get("players", []):
		if p is Dictionary and p.get("promise") is Dictionary: n += 1
	return n

# ---- Tête et chiffres -----------------------------------------------------------------------------------------------

## Pourquoi le vestiaire est fermé (clé ou mot de ui/ferme.gd) : match en cours, saison finie, sinon négociation ouverte.
static func _motif_ferme(app: Control) -> String:
	var cle: String = Ferme.periode(app)
	return "nego_ouverte" if cle == "ferme" else cle

static func _tete(app: Control, racine: Control, data: Dictionary) -> void:
	var titre := D.text(racine, 0, 52, "LE VESTIAIRE", 54, C.IVORY, 700)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.size.x = Charte.TITRE_FICHE.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x
	var x := titre.size.x / C.density + 22
	var journee := str(app.model.get("meta", {}).get("roundLabel", "La semaine du groupe"))
	var largeur := minf(1290.0 - x - 330.0, _largeur(journee, 24) + 6)
	D.text(racine, x, 46, journee, 24, C.MUTED, 600, largeur)
	x += largeur + 16
	if not data.get("active", false):
		var activer := _bouton(racine, Rect2(x, 12, 310, 50), "Activer le suivi", func(): app._command("relationship_activate", {"context": data.get("context", {})}), "ActivateRelationships")
		Ferme.si(activer, not data.get("available", false), _motif_ferme(app), str(data.get("reason", "")))
		Ferme.occupe(activer, app.waiting)
		return
	var ouvert: bool = data.get("available", false)
	if not ouvert:
		# Vestiaire fermé : le motif en un mot, dit une fois ici pour toutes les lignes.
		Ferme.entete(racine, Rect2(x, 22, 0, 32), _motif_ferme(app), "LockerStage", str(data.get("reason", "")))
		return
	var etat := "DÉCISIONS INDISPONIBLES"
	var teinte := Pastilles.ORANGE
	if ouvert:
		var event: Variant = data.get("event")
		if event is Dictionary:
			etat = "DÉCISIONS OUVERTES" if event.get("available", false) else "DÉCISION FERMÉE"
			if event.get("available", false): teinte = Pastilles.VERT
		else:
			etat = "DÉCISION PRISE" if decision_prise(data) else "RIEN À DÉCIDER"
			teinte = Pastilles.VERT if decision_prise(data) else Charte.IVOIRE_2
	var puce := D.chip(racine, Rect2(x, 22, minf(300.0, _largeur(etat, 19) + 30), 32), etat, teinte)
	puce.name = "LockerStage"

## La décision de cette semaine a déjà été prise (dernière entrée du journal).
static func decision_prise(data: Dictionary) -> bool:
	var journal: Array = data.get("history") if data.get("history") is Array else []
	var context: Dictionary = data.get("context") if data.get("context") is Dictionary else {}
	return data.get("event") == null and not journal.is_empty() and journal[0] is Dictionary and int(journal[0].get("week", -1)) == int(context.get("week", -2)) 		and int(journal[0].get("season", -1)) == int(context.get("season", -2))

static func _largeur(texte: String, taille: int, gras: int = 700) -> float:
	return C.font(gras).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / maxf(C.density, .01)

static func _chiffre(canvas: Control, i: int, largeur_x: Array, icone: String, couleur: Color) -> Panel:
	var carte := D.panel(canvas, Rect2(largeur_x[0], 80, largeur_x[1], 100), "", "", "", "LockerMetric" + str(i))
	var symbole := C.icon(icone, 28, couleur)
	symbole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(symbole)
	D.place(symbole, Rect2(16, 36, 28, 28))
	return carte

static func _legende(carte: Panel, texte: String, largeur: float) -> void:
	D.text(carte, 60, 84, texte.to_upper(), 18, C.MUTED, 700, largeur)

static func _courbe(app: Control, carte: Panel, cle: String, couleur: Color, nom: String) -> void:
	var s := Courbe.serie(app.model, cle)
	if s.size() < 2: return
	var valeurs: Array[float] = []
	for r: Dictionary in s: valeurs.append(float(r.valeur))
	var trace := Courbe.Trace.new()
	trace.name = nom
	trace.teinte = couleur
	trace.valeurs = valeurs
	trace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(trace)
	D.place(trace, Rect2(230, 26, 110, 46))
	var ecart := roundi(valeurs[-1] - valeurs[-2])
	var teinte := Pastilles.VERT if ecart > 0 else (Pastilles.ROUGE if ecart < 0 else Charte.IVOIRE_2)
	D.chip(carte, Rect2(354, 34, 72, 32), ("▲ %d" % ecart) if ecart > 0 else ("▼ %d" % -ecart if ecart < 0 else "="), teinte)

static func _chiffres(app: Control, canvas: Control, racine: Control, data: Dictionary) -> void:
	var tensions: Dictionary = data.get("tensions", {}) if data.get("tensions") is Dictionary else {}
	var niveau := int(tensions.get("level", 0))
	var Panneaux = load("res://ui/immersive08/panneaux_effectif.gd")
	var moral := _chiffre(racine, 0, [0, 442], "heart", Charte.MORAL)
	D.text(moral, 60, 58, G.n(data.get("morale")) if data.get("morale") != null else "—", 46, Charte.MORAL, 800, 130)
	_legende(moral, "Moral du groupe", 170)
	_courbe(app, moral, "morale", Charte.MORAL, "LockerCourbeMoral")
	Courbe.lier(app, moral, "morale", "Moral du vestiaire")
	var confiance := _chiffre(racine, 1, [454, 442], "shield", Charte.CONFIANCE)
	D.text(confiance, 60, 58, G.n(data.get("playerTrust")) if data.get("playerTrust") != null else "—", 46, Charte.CONFIANCE, 800, 130)
	_legende(confiance, "Confiance en toi", 170)
	_courbe(app, confiance, "confiance", Charte.CONFIANCE, "LockerCourbeConfiance")
	Courbe.lier(app, confiance, "confiance", "Confiance des joueurs")
	var couleur: Color = Panneaux._couleur_niveau(niveau) if niveau > 0 else Pastilles.VERT
	var carte := _chiffre(racine, 2, [908, 400], "warning", couleur)
	D.text(carte, 60, 58, str(Panneaux.NIVEAUX[clampi(niveau, 0, 3)]), 44, couleur, 800, 200)
	_legende(carte, "Tensions · %d" % tensions.get("players", []).size(), 220)
	D.text(carte, 384, 60, "Voir ›", 24, Charte.OR, 700, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	_zone(carte, Rect2(0, 0, 400, 100), "LockerTensionsOuvrir", "Tensions", func(): Panneaux.fenetre_tensions(canvas, app))
	var promis := _chiffre(racine, 3, [1320, 400], "calendar", Charte.OR)
	D.text(promis, 60, 58, str(promesses_en_cours(data)), 46, Charte.OR, 800, 90)
	_legende(promis, "Promesses en cours", 200)
	D.text(promis, 384, 60, "Historique ›", 24, Charte.OR, 700, 170, HORIZONTAL_ALIGNMENT_RIGHT)
	_zone(promis, Rect2(0, 0, 400, 100), "LockerHistoryAction", "Engagements et historique", func(): U.select(app, "immersive08_locker_tab", "history", "LockerTab_history"))
	var relais := D.panel(racine, Rect2(1732, 80, 516, 100), "", "", "", "LockerMetric4")
	var leader := str(data.get("leaderId", ""))
	if P.player(app.model, leader).is_empty():
		D.text(relais, 24, 58, "—", 40, C.MUTED, 700, 300)
		D.text(relais, 24, 84, "RELAIS PRESSENTI ★", 18, C.MUTED, 700, 300)
		return
	_visage(relais, app, leader, Vector2(54, 50), 68, Charte.OR)
	var large := minf(360.0, _largeur(_nom(app, leader), 32) + 4)
	D.text(relais, 104, 52, _nom(app, leader), 32, C.IVORY, 700, large)
	D.text(relais, 104, 82, "RELAIS PRESSENTI ★", 18, C.MUTED, 700, 390)
	_lien_simple(app, relais, Rect2(0, 0, 516, 100), leader, "LockerLeaderLink")
	var lien := relais.get_node_or_null("LockerLeaderLink") as Control
	if lien != null:
		# Zone du nom, enfant du lien (le clic la traverse vers la fiche) ; le (i) se pose à droite du nom, sans le couvrir.
		var zone_nom := Control.new()
		zone_nom.name = "LockerLeaderInfo"
		zone_nom.mouse_filter = Control.MOUSE_FILTER_PASS
		lien.add_child(zone_nom)
		D.place(zone_nom, Rect2(104, 23, large, 34))
		CarteSurvol.lier_info(app, zone_nom, leader, "squad")

# ---- Le groupe ------------------------------------------------------------------------------------------------------

## Pourquoi le moral du groupe bouge (moteur, moral-vestiaire.cjs) : une phrase, à côté du titre « Le groupe ».
static func _raison_moral(carte: Control, data: Dictionary, fin: float) -> void:
	var cause: Variant = data.get("moraleCause")
	if not cause is Dictionary or str(cause.get("texte", "")).is_empty(): return
	var x := 232.0
	var coeur := C.icon("heart", 22, Charte.MORAL)
	coeur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(coeur)
	D.place(coeur, Rect2(x, 19, 22, 22))
	var phrase := D.text(carte, x + 32, 38, str(cause.texte), 22, Courbe.teinte_cause(cause), 600, fin - x - 32)
	phrase.name = "LockerMoralRaison"

## Colonnes de la liste (x, largeur) ; en 1280 × 720, « Au contrat » et « Sujet » sont repliés.
static func colonnes() -> Dictionary:
	if C.density < .6:
		return {"joueur": [16, 392], "role": [424, 140], "humeur": [580, 168], "statut": [764, 200], "lien": [980, 170], "discuter": [1176, 220], "plus": [1406, 52]}
	return {"joueur": [16, 322], "role": [348, 104], "humeur": [462, 136], "statut": [606, 152], "contrat": [766, 124], "lien": [898, 112],
		"sujet": [1022, 196], "discuter": [1226, 176], "plus": [1410, 52]}

static func _groupe(app: Control, racine: Control, data: Dictionary, demandes: Array) -> void:
	var carte := D.panel(racine, Rect2(0, HAUT, GAUCHE, BAS - HAUT), "Le groupe", "people", "", "LockerGroup")
	var total: int = data.get("players", []).size()
	var compte := "%d joueurs · %d à voir" % [total, demandes.size()]
	D.text(carte, GAUCHE - 24, 38, compte, 22, C.MUTED, 600, 500, HORIZONTAL_ALIGNMENT_RIGHT)
	_raison_moral(carte, data, GAUCHE - 24 - _largeur(compte, 22, 600) - 24)
	var filtre := str(app.management_ui.get(FILTRE, "tous"))
	var serre := C.density < .6
	var x := 16.0
	for f: Array in FILTRES:
		var cle: String = f[0]
		var libelle := "%s %d" % [f[1], joueurs(app, data, demandes, cle).size()]
		var largeur := _largeur(libelle, 22) + (26.0 if serre else 34.0)
		var filtrer := func():
			app.management_ui[FILTRE] = cle
			app.management_ui[DEFILE] = 0
			app._render()
			U.focus(app, "LockerFiltre_" + cle)
		var onglet := U.tab(carte, Rect2(x, 62, largeur, 50), libelle, filtre == cle, filtrer, "LockerFiltre_" + cle)
		_serrer(onglet, 22, 6)
		x += largeur + (6.0 if serre else 8.0)
	var effectif := _bouton(carte, Rect2(GAUCHE - 16 - (150.0 if serre else 220.0), 62, 150.0 if serre else 220.0, 50), "Effectif ›" if serre else "Ouvrir l'effectif ›", func(): app._navigate("Effectif"), "LockerOpenSquad")
	effectif.add_theme_color_override("font_color", Charte.OR)
	var cols := colonnes()
	var titres := {"joueur": "Joueur", "role": "Rôle", "humeur": "Humeur", "statut": "Statut", "contrat": "Au contrat", "lien": "Lien avec toi", "sujet": "Sujet"}
	for cle: String in titres:
		if cols.has(cle): D.text(carte, cols[cle][0], 138, str(titres[cle]).to_upper(), 18, C.MUTED, 700, cols[cle][1])
	D.text(carte, cols.plus[0] + cols.plus[1], 138, "ACTIONS", 18, C.MUTED, 700, 170, HORIZONTAL_ALIGNMENT_RIGHT)
	D.line(carte, Vector2(14, 148), Vector2(GAUCHE - 14, 148), Color(C.LINE, .8))
	var lignes := joueurs(app, data, demandes, filtre)
	if lignes.is_empty():
		var vide := C.icon("people", 80, Color(Charte.IVOIRE_2, .5))
		vide.name = "LockerGroupeVide"
		carte.add_child(vide)
		D.place(vide, Rect2(GAUCHE / 2 - 40, 380, 80, 80))
		return
	var defile := ScrollContainer.new()
	defile.name = "LockerGroupeDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	carte.add_child(defile)
	# Hauteur d'un nombre entier de lignes : aucune ligne coupée à l'ouverture.
	D.place(defile, Rect2(0, 150, GAUCHE, floorf((BAS - HAUT - 158) / LIGNE) * LIGNE))
	var liste := Control.new()
	liste.name = "LockerGroupeListe"
	liste.mouse_filter = Control.MOUSE_FILTER_PASS
	liste.custom_minimum_size = Vector2(C.px(GAUCHE - 18), lignes.size() * C.px(LIGNE))
	defile.add_child(liste)
	var event: Variant = data.get("event")
	var vedette := str(event.get("playerId", "")) if event is Dictionary else ""
	for i in lignes.size():
		_ligne(app, liste, data, lignes[i], i, cols, str(lignes[i].get("id", "")) == vedette)
	for label: Label in liste.find_children("*", "Label", true, false): Liens._tenir(label)
	var garde := int(app.management_ui.get(DEFILE, 0))
	var retrouver := func():
		if not is_instance_valid(defile): return
		defile.scroll_vertical = garde
		defile.get_v_scroll_bar().value_changed.connect(func(v: float): app.management_ui[DEFILE] = int(v))
	retrouver.call_deferred()

static func _ligne(app: Control, liste: Control, data: Dictionary, p: Dictionary, i: int, cols: Dictionary, vedette: bool) -> void:
	var id := str(p.get("id", ""))
	var identite := _identite(app, id)
	var y := i * LIGNE
	var ligne := Control.new()
	ligne.name = "LockerLigne_" + id.validate_node_name()
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	liste.add_child(ligne)
	D.place(ligne, Rect2(0, y, GAUCHE - 18, LIGNE))
	SurvolLigne.rayer_ligne(ligne, i)
	if vedette: D.rect(ligne, Rect2(10, 2, GAUCHE - 34, LIGNE - 4), Color(Charte.OR, .09), 12)
	D.line(ligne, Vector2(14, LIGNE - 1), Vector2(GAUCHE - 22, LIGNE - 1), Color(C.LINE, .55))
	# Toute la ligne (hors boutons) ouvre la fiche ; le (i) à droite du nom montre la carte.
	var fin_zone: float = cols.discuter[0] - 8
	if Link.available(app, "player", id):
		var zone := _zone(ligne, Rect2(10, 2, fin_zone - 10, LIGNE - 4), "LockerJoueur_" + id.validate_node_name(), _nom(app, id), func(): pass)
		Link.bind(zone, app, {"kind": "player", "id": id}, _nom(app, id))
		zone.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := humeur(p.get("score"))
	_visage(ligne, app, id, Vector2(cols.joueur[0] + 26, LIGNE / 2), 46, h[2])
	var x_nom: float = cols.joueur[0] + 62
	var nom := D.text(ligne, x_nom, 28, _nom(app, id), 24, C.IVORY, 700, cols.joueur[1] - 96)
	nom.name = "LockerNom_" + id.validate_node_name()
	var detail := str(p.get("pos", identite.get("pos", "")))
	if identite.get("age") != null: detail += " · %d ans" % int(identite.age)
	D.text(ligne, x_nom, 53, detail, 18, C.MUTED, 600, cols.joueur[1] - 96)
	if Link.available(app, "player", id):
		var place_nom := Control.new()
		place_nom.name = "LockerInfo_" + id.validate_node_name()
		place_nom.mouse_filter = Control.MOUSE_FILTER_PASS
		ligne.add_child(place_nom)
		D.place(place_nom, Rect2(x_nom + minf(_largeur(_nom(app, id), 24), cols.joueur[1] - 96) + 4, 6, 30, 28))
		CarteSurvol.lier_info(app, place_nom, id, "squad", Callable(), true)
	var hierarchie := rang(p)
	var roles := {"relais": ["RELAIS", Charte.OR], "cadre": ["CADRE", Charte.OR], "jeune": ["JEUNE", Pastilles.TURQUOISE]}
	if roles.has(hierarchie):
		var r: Array = roles[hierarchie]
		D.chip(ligne, Rect2(cols.role[0], 16, minf(104.0, cols.role[1]), 30), r[0], r[1])
	D.rect(ligne, Rect2(cols.humeur[0], LIGNE / 2 - 7, 14, 14), h[2], Charte.RAYON_PILULE)
	D.text(ligne, cols.humeur[0] + 24, 39, h[1], 22, C.IVORY, 700, cols.humeur[1] - 24).name = "LockerHumeur_" + id.validate_node_name()
	var statut := str(identite.get("status", "—"))
	var contrat := Role.role(identite)
	var teinte := C.IVORY
	if int(p.get("injury", 0)) > 0:
		statut = "Blessé"
		teinte = Pastilles.ROUGE
	elif (contrat == "titulaire" and statut != "Titulaire") or (contrat == "rotation" and statut == "Hors groupe"): teinte = Pastilles.ORANGE
	D.text(ligne, cols.statut[0], 39, statut, 22, teinte, 700, cols.statut[1]).name = "LockerStatut_" + id.validate_node_name()
	if cols.has("contrat"):
		D.text(ligne, cols.contrat[0], 39, Role.libelle(contrat), 22, C.MUTED, 700, cols.contrat[1]).name = "LockerContrat_" + id.validate_node_name()
	var lien: Variant = p.get("trust")
	if lien != null:
		D.bar(ligne, Rect2(cols.lien[0], LIGNE / 2 - 5, cols.lien[1], 10), float(lien), Pastilles.VERT if float(lien) >= 70 else (Charte.OR if float(lien) >= 55 else Pastilles.ROUGE))
	if cols.has("sujet"):
		var s := sujet(app, data, p)
		if not s.is_empty():
			var largeur := minf(cols.sujet[1], _largeur(str(s[0]).to_upper(), 19) + 28)
			var puce := D.chip(ligne, Rect2(cols.sujet[0], 16, largeur, 30), str(s[0]).to_upper(), s[1])
			puce.name = "LockerSujet_" + id.validate_node_name()
			var ouvrir: Callable
			match str(s[2]):
				"contrat": ouvrir = func(): _contrat(app, id)
				_: ouvrir = func(): recevoir(app, id)
			_zone(ligne, Rect2(cols.sujet[0], 10, largeur, 42), "LockerSujetOuvrir_" + id.validate_node_name(), str(s[0]), ouvrir)
	_discuter(app, ligne, data, p, Rect2(cols.discuter[0], 6, cols.discuter[1], 50))
	var plus := _bouton(ligne, Rect2(cols.plus[0], 6, cols.plus[1], 50), "", func(): menu(app, id), "LockerMenu_" + id.validate_node_name())
	_serrer(plus, 24, 4)
	# Posé une fois le bouton habillé : « ⋯ » n'est pas dans nos polices, chaque mise en forme va le chercher dans celles du
	# système (≈ 1,5 ms) et il y en a un par joueur.
	plus.text = "⋯"
	plus.tooltip_text = "Actions"

## « Discuter » (« Reprendre » si l'entretien attend, « Vu cette sem. » une fois fait : le fil reste consultable).
static func _discuter(app: Control, ligne: Control, data: Dictionary, p: Dictionary, zone: Rect2) -> void:
	var id := str(p.get("id", ""))
	var Panneau = load("res://ui/conversation_panneau.gd")
	var courante: Dictionary = Panneau.courante(app.model)
	var reprise: bool = not courante.is_empty() and not bool(courante.get("fini", false)) and str(courante.get("playerId", "")) == id
	var d: Dictionary = p.get("discussion", {}) if p.get("discussion") is Dictionary else {}
	var vu: bool = not reprise and (bool(d.get("faite", false)) or (d.is_empty() and not p.get("conversationAvailable", false))) and Panneau.courrier_du_joueur(app.model, id).is_empty() and invitation_du_joueur(app.model, id).is_empty()
	var libelle := "Reprendre" if reprise else ("Vu cette sem." if vu else "Discuter")
	var bouton := _bouton(ligne, zone, libelle, func(): recevoir(app, id), "LockerDiscuter_" + id.validate_node_name())
	_serrer(bouton, 22, 8)
	Ferme.si(bouton, not data.get("active", false) or not data.get("available", false), _motif_ferme(app) if data.get("active", false) else "a_activer", str(data.get("reason", "")), Ferme.ECRAN)
	Ferme.occupe(bouton, app.waiting)
	if vu: bouton.add_theme_color_override("font_color", Charte.IVOIRE_3)
	elif reprise: bouton.add_theme_color_override("font_color", Pastilles.ORANGE)

static func _contrat(app: Control, id: String) -> void:
	app.selected_player = id
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": "contract"})

## Menu ⋯ d'un joueur : fiche, contrat, duo, et la promesse de temps de jeu (un clic la fait).
static func menu(app: Control, id: String) -> void:
	var data: Dictionary = app.model.get("clubLife", {}).get("relationships", {})
	var p := _suivi(data, id)
	if p.is_empty(): return
	var nom := "LockerMenuFenetre"
	var fermer := func():
		var fenetre := app.get_node_or_null(nom)
		if fenetre != null:
			fenetre.remove_from_group(Fenetre.PetiteFenetre.GROUPE)
			app.remove_child(fenetre)
			fenetre.queue_free()
	var actions: Array = []
	var disponible := Link.available(app, "player", id)
	actions.append(_tuile("people", Pastilles.BLEU, "Fiche", "LockerMenuFiche", func():
		fermer.call()
		app.navigation_controller.open_entity({"kind": "player", "id": id}), disponible))
	actions.append(_tuile("calendar", Charte.OR, "Contrat", "LockerMenuContrat", func():
		fermer.call()
		_contrat(app, id), disponible))
	actions.append(_tuile("star", Pastilles.VIOLET, "Duo", "LockerMenuDuo", func():
		fermer.call()
		app.management_ui["relationships"] = {"playerId": id}
		U.select(app, "immersive08_locker_tab", "people", "LockerTab_people"), true))
	var promesses: Array = []
	if p.get("promise") is Dictionary:
		promesses.append(_tuile("clock", Pastilles.ORANGE, "En cours · %d / 3" % int(p.promise.get("completed", 0)), "LockerMenuPromesseEnCours", func():
			fermer.call()
			U.select(app, "immersive08_locker_tab", "history", "LockerTab_history"), true))
	else:
		var context: Dictionary = data.get("context", {})
		for option: Dictionary in data.get("promiseOptions", []):
			var cible := str(option.get("id", ""))
			promesses.append(_tuile("clock", Pastilles.TURQUOISE, "%d min · 3 matchs" % int(option.get("minutes", 0)), "Promise_" + cible, func():
				fermer.call()
				app._command("relationship_promise", {"context": context, "playerId": id, "target": cible}), bool(p.get("promiseAvailable", false)) and not app.waiting))
	var titre_promesse := C.label("TEMPS DE JEU PROMIS", 20, Charte.IVOIRE_2, true, 700)
	Fenetre.petite_fenetre(app, nom, _nom(app, id), [V.rangee(actions), titre_promesse, V.rangee(promesses)])

static func _tuile(icone: String, couleur: Color, libelle: String, id: String, action: Callable, actif: bool) -> Control:
	var rangee := C.h(10)
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	var symbole := C.icon(icone, 28, couleur)
	symbole.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(symbole)
	rangee.add_child(C.label(libelle, 26, Charte.IVOIRE, true, 700))
	return V.carte(rangee, action, id, libelle, couleur, actif)

# ---- La décision de la semaine --------------------------------------------------------------------------------------

static func _decision(app: Control, racine: Control, data: Dictionary) -> void:
	var carte := D.panel(racine, Rect2(DROITE_X, HAUT, DROITE, 528), "La décision de la semaine", "mail", "", "LockerWeeklyEvent")
	var event: Variant = data.get("event")
	if not event is Dictionary:
		_sans_decision(app, carte, data)
		return
	var id := str(event.get("playerId", ""))
	var fermee: bool = not event.get("available", false)
	var mention := raison_fermee(app).to_upper() if fermee else "CETTE SEMAINE"
	var large := _largeur(mention, 19) + 30
	var puce := D.chip(carte, Rect2(DROITE - 24 - large, 14, large, 30), mention, Pastilles.ROUGE if fermee else Pastilles.ORANGE)
	puce.name = "LockerUnavailable" if fermee else "LockerEventWeek"
	if fermee:
		puce.mouse_filter = Control.MOUSE_FILTER_PASS
		puce.tooltip_text = str(data.get("reason", ""))
	var present := not P.player(app.model, id).is_empty()
	if present:
		_visage(carte, app, id, Vector2(80, 128), 112, Pastilles.ORANGE)
		_lien_simple(app, carte, Rect2(22, 70, 116, 116), id, "LockerEventPortraitLink")
	var titre := D.text(carte, 154, 96, str(event.get("title", "Point de vestiaire")), 30, C.IVORY, 700, DROITE - 174)
	titre.name = "LockerEventTitle"
	D.fit_title(titre, DROITE - 174, 70, 2, 18)
	var largeur_nom := minf(300.0, _largeur(_nom(app, id), 26) + 8)
	D.text(carte, 154, 136, _nom(app, id), 26, Charte.OR, 700, largeur_nom)
	_lien_fiche(app, carte, Rect2(150, 106, largeur_nom + 34, 40), id, "LockerEventNameLink")
	var suite: Array = []
	if not str(_suivi(data, id).get("pos", "")).is_empty(): suite.append(str(_suivi(data, id).pos))
	suite.append(preload("res://ui/caractere.gd").texte(str(event.get("trait", ""))))
	D.text(carte, 154, 164, " · ".join(suite), 20, C.MUTED, 600, 380)
	D.text(carte, DROITE - 24, 164, "Leadership %s" % G.n(event.get("leadership", "—")), 20, C.MUTED, 700, 190, HORIZONTAL_ALIGNMENT_RIGHT)
	var pastilles := C.h(8)
	pastilles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pastilles.add_child(load("res://ui/relationships_view.gd").contexte(app, event))
	var hierarchie := rang(_suivi(data, id))
	if hierarchie in ["relais", "cadre", "jeune"]:
		pastilles.add_child(Pastilles.pastille(hierarchie.to_upper(), Pastilles.TURQUOISE if hierarchie == "jeune" else Charte.OR, "", "", 18))
	for enfant: Control in pastilles.get_children(): enfant.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	carte.add_child(pastilles)
	D.place(pastilles, Rect2(154, 174, 480, 32))
	var staff := adjoint(app.model)
	var context: Dictionary = data.get("context", {})
	var choices: Array = event.get("choices", [])
	var actif: bool = bool(event.get("available", false)) and not app.waiting
	var y := 222.0
	for i in mini(3, choices.size()):
		var cle := str(choices[i].get("id", ""))
		var libelle := str(CHOIX.get(cle, choices[i].get("label", "")))
		var action := func(): app._command("locker_room_decision", {"context": context, "eventKey": event.get("key", ""), "choice": cle})
		_reponse(app, carte, y, cle, libelle, action, "LockerDecision_" + cle, actif, staff, avis(app, data, event, cle))
		y += 74
	if present and _fin_de_contrat(app, id):
		_reponse(app, carte, y, "contrat", "Parler contrat", func(): _contrat(app, id), "LockerDecision_contrat", true, staff, avis(app, data, event, "contrat"))

## Pourquoi la décision est fermée, en deux ou trois mots.
static func raison_fermee(app: Control) -> String:
	if bool(app.model.get("meta", {}).get("trained", false)): return "Séance déjà faite"
	var live: Variant = app.model.get("live")
	if live is Dictionary and not live.is_empty() and not bool(live.get("finished", false)): return "Match en cours"
	return "Négociation ou intersaison"

## Une réponse : bouton à gauche, avis de l'adjoint à droite (visage et deux ou trois mots).
static func _reponse(app: Control, carte: Panel, y: float, cle: String, libelle: String, action: Callable, id: String, actif: bool, staff: Dictionary, mot: Array) -> void:
	D.line(carte, Vector2(16, y - 6), Vector2(DROITE - 16, y - 6), Color(C.LINE, .7))
	var style: Array = V.REPONSES.get(cle, ["calendar", Charte.OR])
	var bouton := _bouton(carte, Rect2(24, y + 6, 412, 52), libelle, action, id)
	bouton.icon = C.icon_texture(str(style[0]), style[1])
	bouton.expand_icon = true
	bouton.add_theme_constant_override("icon_max_width", C.px(26))
	bouton.add_theme_constant_override("h_separation", C.px(8))
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_serrer(bouton, 24, 16)
	bouton.disabled = not actif
	var bloc := Control.new()
	bloc.name = "LockerAvis_" + cle
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	bloc.tooltip_text = "Avis de %s" % str(staff.get("name", "ton staff"))
	carte.add_child(bloc)
	D.place(bloc, Rect2(456, y + 6, DROITE - 476, 52))
	if staff.is_empty():
		var symbole := C.icon("people", 30, Charte.IVOIRE_2)
		symbole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bloc.add_child(symbole)
		D.place(symbole, Rect2(8, 11, 30, 30))
	else:
		var visage := staff.duplicate(true)
		visage["portraitRole"] = "staff"
		_rond(bloc, visage, 0, Vector2(24, 26), 44, Charte.IVOIRE_2)
	var texte := D.text(bloc, 58, 35, str(mot[0]), 24, mot[1], 700, DROITE - 476 - 58)
	texte.name = "LockerAvisMot_" + cle
	var nav: Variant = app.get("navigation_controller")
	var cible := {"kind": "staff", "id": str(staff.get("id", ""))}
	if not staff.is_empty() and is_instance_valid(nav) and nav.has_method("entity_available") and nav.entity_available(cible):
		_zone(bloc, Rect2(0, 0, 52, 52), "LockerAvisStaff_" + cle, str(staff.get("name", "")), func(): nav.open_entity(cible))

static func _sans_decision(app: Control, carte: Panel, data: Dictionary) -> void:
	if decision_prise(data):
		var e: Dictionary = data.history[0]
		var id := str(e.get("playerId", ""))
		_visage(carte, app, id, Vector2(80, 136), 112, Pastilles.VERT)
		_lien_simple(app, carte, Rect2(22, 78, 116, 116), id, "LockerEventPortraitLink")
		var titre := D.text(carte, 154, 112, str(e.get("title", "Point de vestiaire")), 30, C.IVORY, 700, DROITE - 174)
		D.fit_title(titre, DROITE - 174, 70, 2, 18)
		var largeur_nom := minf(380.0, _largeur(_nom(app, id), 26) + 8)
		D.text(carte, 154, 152, _nom(app, id), 26, Charte.OR, 700, largeur_nom)
		_lien_fiche(app, carte, Rect2(150, 122, largeur_nom + 34, 40), id, "LockerEventNameLink")
		var choix := V.pastille_choix(str(e.get("choice", "")), str(CHOIX.get(e.get("choice"), "Décision prise")))
		choix.name = "LockerDecisionTaken"
		carte.add_child(choix)
		choix.position = Vector2(154, 170) * C.density
	else:
		var icone := C.icon("check", 90, Color(Charte.IVOIRE_2, .6))
		carte.add_child(icone)
		D.place(icone, Rect2(DROITE / 2 - 45, 130, 90, 90))
		D.text(carte, DROITE / 2, 276, "Aucune décision en attente", 28, C.MUTED, 600, DROITE - 40, HORIZONTAL_ALIGNMENT_CENTER)
	_bouton(carte, Rect2(24, 448, DROITE - 48, 58), "Entretiens et duos ›", func(): U.select(app, "immersive08_locker_tab", "people", "LockerTab_people"), "LockerOpenPeople")

# ---- Humeur du groupe et à faire ------------------------------------------------------------------------------------

static func _vie(app: Control, racine: Control, data: Dictionary) -> void:
	var y0 := HAUT + 544
	var carte := D.panel(racine, Rect2(DROITE_X, y0, DROITE, BAS - y0), "Humeur du groupe", "heart", "", "LockerMood")
	var total: int = data.get("players", []).size()
	D.text(carte, DROITE - 24, 38, str(total), 22, C.MUTED, 700, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	var comptes := [0, 0, 0, 0, 0]
	for p: Dictionary in data.get("players", []):
		var h := humeur(p.get("score"))
		var k := HUMEURS.find(h)
		if k >= 0: comptes[k] += 1
	var suivis := 0
	for n: int in comptes: suivis += n
	var x := 24.0
	var presentes := comptes.filter(func(n): return n > 0).size()
	var libre := DROITE - 48.0 - 36.0 * presentes
	for k in comptes.size():
		if comptes[k] == 0 or suivis == 0: continue
		var largeur: float = 36.0 + libre * comptes[k] / suivis
		var bloc := D.rect(carte, Rect2(x, 68, largeur - 2, 34), HUMEURS[k][2], 6)
		bloc.name = "LockerMoodPart%d" % k
		D.text(bloc, (largeur - 2) / 2, 25, str(comptes[k]), 22, Charte.PANNEAU, 800, largeur - 2, HORIZONTAL_ALIGNMENT_CENTER)
		x += largeur
	var lx := 24.0
	for h: Array in HUMEURS:
		D.rect(carte, Rect2(lx, 118, 14, 14), h[2], Charte.RAYON_PILULE)
		D.text(carte, lx + 20, 132, str(h[1]), 18, C.MUTED, 700, 110)
		lx += 20 + _largeur(str(h[1]), 18) + 20
	var icone := C.icon("flag", 24, Charte.OR)
	carte.add_child(icone)
	D.place(icone, Rect2(24, 158, 24, 24))
	D.text(carte, 60, 180, "À FAIRE AU VESTIAIRE", 26, C.IVORY, 700, 600)
	_a_faire(app, carte, data, 194.0)

static func _a_faire(app: Control, carte: Panel, data: Dictionary, y0: float) -> void:
	var lignes: Array = []
	var Panneau = load("res://ui/conversation_panneau.gd")
	var reunion := _reunion(app.model)
	if not reunion.is_empty():
		lignes.append(["people", Pastilles.TURQUOISE, "Réunion du groupe", "", "proposée", "Reprendre" if reunion.get("reprise", false) else "Réunir", "LockerMeeting",
			func(): Panneau.parler_groupe(app, str(reunion.invitation))])
	var duos: int = data.get("pairs", []).size()
	lignes.append(["star", Pastilles.VIOLET, "Duos", "%d suivi%s" % [duos, "s" if duos > 1 else ""], "", "Former un duo", "LockerPeopleDetail",
		func(): U.select(app, "immersive08_locker_tab", "people", "LockerTab_people")])
	var n := promesses_en_cours(data)
	lignes.append(["flag", Charte.OR, "Promesses", "%d en cours" % n if n > 0 else "aucune", "", "Promettre…", "LockerPromise", func(): _promettre(app)])
	var historique: Array = data.get("history") if data.get("history") is Array else []
	var derniere := "—"
	if not historique.is_empty(): derniere = "%s · %s" % [anciennete(data, historique[0]), str(CHOIX.get(historique[0].get("choice"), "Décision"))]
	lignes.append(["clock", Charte.IVOIRE_2, "Dernière décision", derniere, "", "Journal ›", "LockerJournal",
		func(): U.select(app, "immersive08_locker_tab", "history", "LockerTab_history")])
	var courriers: int = Panneau.donnees(app.model).get("courriers", []).size()
	lignes.append(["mail", Pastilles.ORANGE, "Courriers de joueurs", "" if courriers > 0 else "aucun", str(courriers) if courriers > 0 else "", "Réception ›", "LockerMails",
		func(): app._navigate("Réception")])
	var pas := minf(66.0, (BAS - HAUT - 544 - y0 - 6) / lignes.size())
	for i in lignes.size():
		var l: Array = lignes[i]
		var y := y0 + i * pas
		D.line(carte, Vector2(16, y), Vector2(DROITE - 16, y), Color(C.LINE, .7))
		var symbole := C.icon(l[0], 26, l[1])
		symbole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(symbole)
		D.place(symbole, Rect2(24, y + pas / 2 - 13, 26, 26))
		var largeur := _largeur(str(l[2]), 24) + 14
		D.text(carte, 62, y + pas / 2 + 9, str(l[2]), 24, C.IVORY, 700, largeur)
		if not str(l[3]).is_empty(): D.text(carte, 62 + largeur, y + pas / 2 + 9, str(l[3]), 20, C.MUTED, 600, DROITE - 62 - largeur - 220)
		if not str(l[4]).is_empty(): D.chip(carte, Rect2(62 + largeur, y + pas / 2 - 15, _largeur(str(l[4]).to_upper(), 19) + 24, 30), str(l[4]).to_upper(), Pastilles.VERT if l[6] == "LockerMeeting" else Pastilles.ORANGE)
		var bouton := _bouton(carte, Rect2(DROITE - 222, y + pas / 2 - 25, 204, 50), str(l[5]), l[7], str(l[6]))
		_serrer(bouton, 22, 10)
		bouton.disabled = app.waiting

static func anciennete(data: Dictionary, entree: Dictionary) -> String:
	var context: Dictionary = data.get("context", {})
	if int(entree.get("season", -1)) != int(context.get("season", -2)): return "saison passée"
	var ecart := int(context.get("week", 0)) - int(entree.get("week", 0))
	if ecart <= 0: return "cette semaine"
	return "semaine passée" if ecart == 1 else "il y a %d sem." % ecart

## Réunion du groupe tenable : {invitation, reprise} ; {} sinon.
static func _reunion(model: Dictionary) -> Dictionary:
	var Panneau = load("res://ui/conversation_panneau.gd")
	var c: Dictionary = Panneau.courante_groupe(model)
	if not c.is_empty() and not bool(c.get("fini", false)): return {"invitation": str(c.get("invitation", "")), "reprise": true}
	for d: Variant in Panneau.donnees_groupe(model).get("reunions", []):
		if d is Dictionary and not str(d.get("invitation", "")).is_empty(): return d
	return {}

## « Promettre… » : tout l'effectif (ceux à qui c'est possible d'abord), puis le menu du joueur choisi.
static func _promettre(app: Control) -> void:
	var data: Dictionary = app.model.get("clubLife", {}).get("relationships", {})
	var tous: Array = data.get("players", []).duplicate()
	var cle := func(p: Dictionary) -> float:
		return (0.0 if p.get("promiseAvailable", false) else 1000.0) + float(p.get("score") if p.get("score") != null else 100)
	tous.sort_custom(func(x, y): return cle.call(x) < cle.call(y))
	var identites := {}
	for p: Dictionary in tous: identites[str(p.id)] = _identite(app, str(p.id))
	V.fenetre_portraits(app, tous, identites, "", str(data.get("leaderId", "")), func(id: String): menu(app, id), "Promettre à")
	# Gros effectif : plus de colonnes, pour que la fenêtre reste dans l'écran.
	var fenetre := app.find_child("RelationshipPortraitsWindow", true, false)
	if fenetre != null:
		for grille: GridContainer in fenetre.find_children("*", "GridContainer", true, false):
			grille.columns = clampi(ceili(tous.size() / 5.0), 8, 12)

# ---- Outils ---------------------------------------------------------------------------------------------------------

static func _bouton(parent: Control, zone: Rect2, libelle: String, action: Callable, id: String) -> Button:
	var bouton := D.button(parent, zone, libelle, action, false, "", true, U.GREEN, id)
	C.style_bouton_contour(bouton, 22)
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bouton

## Corps du texte et marges intérieures d'un bouton serré dans une liste.
static func _serrer(bouton: Button, taille: int, marge: int) -> void:
	bouton.begin_bulk_theme_override()
	bouton.add_theme_font_size_override("font_size", C.font_px(taille))
	for etat in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var style := bouton.get_theme_stylebox(etat) as StyleBoxFlat
		if style == null: continue
		style = style.duplicate() as StyleBoxFlat
		style.content_margin_left = C.px(marge)
		style.content_margin_right = C.px(marge)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		bouton.add_theme_stylebox_override(etat, style)
	bouton.end_bulk_theme_override()

static func _zone(parent: Control, rectangle: Rect2, id: String, bulle: String, action: Callable) -> Button:
	return Liens._zone(parent, rectangle, id, bulle, action)

static func _lien_fiche(app: Control, parent: Control, zone: Rect2, id: String, nom: String) -> void:
	Liens._lien_fiche(app, parent, zone, id, nom)

## Zone qui ouvre la fiche, sans (i) (le joueur en a déjà un à côté de son nom).
static func _lien_simple(app: Control, parent: Control, zone: Rect2, id: String, nom: String) -> void:
	if id.is_empty() or not Link.available(app, "player", id): return
	var bouton := Link.styled_button(parent, zone, "", 18, C.IVORY, nom)
	Link.bind(bouton, app, {"kind": "player", "id": id}, _nom(app, id))

static func _visage(parent: Control, app: Control, id: String, centre: Vector2, taille: float, anneau: Color) -> void:
	_rond(parent, _identite(app, id), posmod(id.hash(), 32), centre, taille, anneau)

## Visage rond cerclé d'une couleur (portrait chargé à la demande : la liste en montre beaucoup).
static func _rond(parent: Control, identite: Dictionary, defaut: int, centre: Vector2, taille: float, anneau: Color) -> void:
	var cadre := Rect2(centre - Vector2(taille / 2, taille / 2), Vector2(taille, taille))
	D.rect(parent, cadre.grow(maxf(3.0, taille * .05)), anneau, Charte.RAYON_PILULE)
	var disque := Panel.new()
	var forme := StyleBoxFlat.new()
	forme.bg_color = Charte.PANNEAU_2
	forme.set_corner_radius_all(int(ceilf(C.px(taille) / 2.0)))
	forme.anti_aliasing = true
	disque.add_theme_stylebox_override("panel", forme)
	disque.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(disque)
	D.place(disque, cadre)
	var agrandi := taille * 1.16
	var portrait := G.portrait_lazy(int(identite.get("portraitIndex", defaut)), C.px(agrandi), identite)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.tooltip_text = ""
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = Vector2.ZERO
	disque.add_child(portrait)
	D.place(portrait, Rect2((taille - agrandi) / 2.0, (taille - agrandi) / 2.0 + taille * .08, agrandi, agrandi))
