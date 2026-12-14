extends RefCounted
## Page « Fiche joueur » d'une piste du marché (route Recrutement), d'un Espoir (route Formation) ou d'un convoqué
## de la sélection (route Sélections) : l'état de lecture
## `management_ui.fiche_joueur = {id, source}` (posé par navigation_controller.open_entity, gardé par l'historique)
## remplace l'écran d'origine par la fiche complète (player_canvas.gd). L'effectif garde son entrée historique
## (méta `immersive08_full_player`).
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const PlayerCanvas = preload("res://ui/immersive08/player_canvas.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const C = preload("res://ui/immersive08/components.gd")
const Prospect = preload("res://ui/prospect_profile.gd")

## Fiche demandée pour la route affichée : {joueur, source} ou {}. Source « selection » : convoqué de SA sélection,
## fiche ouverte depuis la feuille de match (route Sélections), données complètes lues à l'affichage (convoque).
static func actuelle(app: Control) -> Dictionary:
	var etat: Variant = app.management_ui.get("fiche_joueur")
	if not etat is Dictionary: return {}
	var source := str(etat.get("source", ""))
	if source not in ["market", "academy", "selection", "pret"] or str(Commune.ROUTES.get(source, "")) != app.route: return {}
	var trouve := Commune.trouver(app, str(etat.get("id", "")), source)
	# Prêté : la feuille des prêts n'est pas encore lue (ou plus à jour) ; sa réponse reconstruit la page.
	if source == "pret" and trouve.is_empty(): load("res://ui/immersive08/prets_page.gd").demander(app)
	if source == "pret" and not trouve.is_empty(): trouve.joueur = pret_complet(app, trouve.joueur)
	if source == "selection" and not trouve.is_empty(): trouve.joueur = convoque(app, trouve.joueur)
	return trouve

## Convoqué de SA sélection (knowledge.selection, posé par le moteur ; décision de Léo, 04/12/2026) : données complètes
## lues à l'affichage seulement, sous les règles de connaissance de la fiche d'un joueur d'un autre club. Joueur d'un
## autre club : sa ligne de la fiche de son club (commande de lecture seule `club_sheet`, demandée à la volée si
## `demander`, comme le dossier d'une piste) ; joueur de notre club : sa ligne de l'effectif ; renfort du vivier : rien.
## Le Niveau reste celui de la feuille. Tout autre joueur : inchangé. `app` : la coque ou le relais de la feuille.
static func convoque(app: Control, joueur: Dictionary, demander: bool = true) -> Dictionary:
	var hote: Control = app.get("reel") if app.get("reel") is Control else app
	var id := str(joueur.get("id", ""))
	var person: Dictionary = {}
	for p: Variant in Commune._personnes(hote, "selection"):
		if str(p.get("id", "")) == id: person = p
	if person.is_empty(): return joueur
	var copie := joueur.duplicate()
	var ligne: Dictionary = {}
	for p: Variant in hote.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: ligne = p
	var club := int(float(str(person.get("clubId", -1))))
	if ligne.is_empty() and club >= 0:
		var ClubSheet: Script = load("res://ui/immersive08/club_sheet_canvas.gd")
		var fiche: Dictionary = ClubSheet.cached(hote, club)
		if fiche.is_empty() and demander: ClubSheet.request(hote, club)
		# Même lecture que la mini-fiche d'un joueur adverse (Commune.adverse) : ligne du club, nom du club, origine.
		if not fiche.is_empty(): ligne = Commune.adverse(hote, id).get("joueur", {})
	for cle: String in Prospect.CLES_QUALITES + ["contractEnd", "salary", "marketValue", "playerFacts", "club"]:
		if ligne.has(cle): copie[cle] = ligne[cle]
	# Niveau : une seule source, la projection de la sélection (Niveau calculé fourni par le moteur dès l'ouverture) ; la
	# fiche du club n'apporte que qualités, contrat et salaire, jamais la lettre.
	for cle: String in ["rating", "ratingRange", "knowledge"]:
		if person.has(cle): copie[cle] = person[cle]
	if person.get("niveauCalcule") is Dictionary: copie.niveauCalcule = person.niveauCalcule
	else: copie.erase("niveauCalcule")
	return copie

## Prêté : sa ligne de la fiche du club d'accueil (commande de lecture `club_sheet`, demandée par `completer` à
## l'affichage) apporte contrat, salaire, statistiques de la saison et identité ; le prêt garde ses chiffres.
static func pret_complet(app: Control, joueur: Dictionary) -> Dictionary:
	var club := int(float(str(joueur.get("clubId", -1))))
	if club < 0: return joueur
	var fiche: Dictionary = load("res://ui/immersive08/club_sheet_canvas.gd").cached(app, club)
	var ligne: Dictionary = {}
	for candidat: Variant in fiche.get("squad", []):
		if candidat is Dictionary and str(candidat.get("id", "")) == str(joueur.get("id", "")): ligne = candidat
	if ligne.is_empty():
		load("res://ui/immersive08/club_sheet_canvas.gd").request(app, club)
		return joueur
	var copie := joueur.duplicate()
	for cle: String in ["contractEnd", "salary", "starts", "benchEntries", "matches", "average", "tries", "tackles", "metres", "playerOfMatch", "heightCm", "weightKg"]:
		if ligne.has(cle): copie[cle] = ligne[cle]
	# Visage : celui de la fiche du club (même joueur que dans l'effectif), jamais celui de la feuille des prêts.
	for cle: String in ["appearanceId", "appearanceBuild", "appearanceBankVersion", "appearanceAge", "sourcePlayerId", "portraitPath"]:
		if ligne.get(cle) != null: copie[cle] = ligne[cle]
	# Identité (pays, taille, poids, sélections) : construite comme pour un joueur d'un autre club (Commune.adverse, convoque).
	var faits := {"nationality": ligne.get("nationality"), "flagCode": ligne.get("flagCode"), "onInternationalDuty": ligne.get("onInternationalDuty", false), "seniorNationName": ligne.get("seniorNationName")}
	for cle: String in ["seniorCaps", "heightCm", "weightKg"]:
		if ligne.get(cle) is int or ligne.get(cle) is float: faits[cle] = ligne[cle]
	copie.playerFacts = faits
	return copie

static func build(app: Control, canvas: Control) -> void:
	var trouve := actuelle(app)
	if trouve.is_empty(): return
	var page := PlayerCanvas.build(app, trouve.joueur, trouve.source)
	canvas.add_child(page)
	canvas.custom_minimum_size.y = maxf(canvas.custom_minimum_size.y, PlayerCanvas.HAUTEUR * C.density)
	D.place(page, Rect2(0, 0, 2248, PlayerCanvas.HAUTEUR))
