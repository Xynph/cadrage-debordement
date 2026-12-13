extends RefCounted
## Relève (décision D7, accord de Léo via le directeur, 30/11) : plus de page à part. La relève est une source du tableau
## du Recrutement (pastille « Relève ») : mêmes lignes à colonnes, mêmes filtres en pastilles (poste, âge, disponibilité,
## observation), plus l'origine (centres / petits clubs), les besoins du club, la liste suivie (archives comprises), le
## vivier et l'activation du renouvellement d'une ancienne carrière. Données : clubLife.regenScouting (moteur
## regen-scouting.cjs, candidats du vivier adulte) ; suivi par la commande `regen_shortlist` de l'ancienne page ;
## approche par le chemin commun (SquadViews.contract → écran « Contrat avec l'agent » du joueur libre).
const U = preload("res://ui/management_state.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const G = preload("res://ui/game_skin.gd")
const ORIGINES := ["Centres", "Petits clubs"]

## Ouvre le Recrutement sur la source « Relève » (pastille de l'en-tête, carte Détection du Centre, ancien bouton).
static func ouvrir(app: Control) -> void:
	var etat: Variant = app.management_ui.get("market")
	if not etat is Dictionary:
		etat = U.defaults()
		app.management_ui.market = etat
	etat.source = "releve"
	# Le poste précis venu d'un besoin du club (onglet Besoins) ne suit pas dans la relève : tout le vivier s'affiche.
	etat.position = "Tous"
	etat.position_libre = true
	etat.immersive_tab = 1
	etat.followed = false
	etat.navigation_id = ""
	etat.page = 0
	etat.scroll = 0
	etat.focus = "OpenRegenScouting"
	Pages.fermer(app)

static func active(etat: Dictionary) -> bool:
	return str(etat.get("source", "")) == "releve"

static func donnees(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife", {})
	var valeur: Variant = vie.get("regenScouting", {}) if vie is Dictionary else {}
	return valeur if valeur is Dictionary else {}

## Origine en mot court (colonne ORIGINE) : « Centre <club> » ou « Petits clubs ».
static func origine_courte(person: Dictionary) -> String:
	var origine: Variant = person.get("origin")
	if not origine is Dictionary: return ""
	if str(origine.get("kind", "")) == "small-club": return "Petits clubs"
	var texte := str(origine.get("label", ""))
	var prefixe := "Diplômé du centre de "
	return "Centre " + texte.substr(prefixe.length()).strip_edges() if texte.begins_with(prefixe) else "Centre"

## Lignes de la relève : le candidat du vivier, complété par sa fiche du marché (niveau, attributs, connaissance) ; le
## vivier prime (prime, salaire, disponibilité et raison d'un blocage, origine, suivi). Filtres propres à la relève :
## origine, besoins du club, liste suivie (archives comprises) ; les autres filtres sont ceux du tableau.
static func lignes(app: Control, etat: Dictionary) -> Array:
	var r := donnees(app)
	var suivis := str(etat.get("releve_suivis", "Tous")) == "Suivis"
	var source: Array = r.get("shortlist", []) if suivis else r.get("candidates", [])
	var marche := {}
	for p: Variant in app.model.get("market", []):
		if p is Dictionary: marche[str(p.get("id", ""))] = p
	var origine := str(etat.get("releve_origine", "Toutes"))
	var besoins := str(etat.get("releve_besoins", "Tous")) == "Besoins"
	var resultat: Array = []
	for c: Variant in source:
		if not c is Dictionary: continue
		var id := str(c.get("playerId", c.get("id", "")))
		var genre := str(c.get("origin", {}).get("kind", "")) if c.get("origin") is Dictionary else ""
		if origine == "Centres" and genre != "academy": continue
		if origine == "Petits clubs" and genre != "small-club": continue
		if besoins and (c.get("matchingSlots", []) as Array).is_empty(): continue
		var ligne: Dictionary = (marche.get(id, {}) as Dictionary).duplicate(true)
		ligne.merge(c, true)
		ligne.id = id
		ligne.playerId = id
		ligne.releve = true
		ligne.en_marche = marche.has(id)
		var court := origine_courte(c)
		if not court.is_empty(): ligne.clubName = court
		resultat.append(ligne)
	return resultat

## « 6050 » → « 6 050 » (espace fine insécable des milliers).
static func _milliers(valeur: int) -> String:
	var texte := str(absi(valeur))
	var resultat := ""
	while texte.length() > 3:
		resultat = " " + texte.right(3) + resultat
		texte = texte.left(texte.length() - 3)
	return ("-" if valeur < 0 else "") + texte + resultat

static func suivi(ligne: Dictionary) -> bool:
	return bool(ligne.get("watched", false))

## Étoile de la relève : la commande de l'ancienne page (`regen_shortlist`, valeur voulue explicite, contexte daté du
## vivier) ; même effet que l'étoile du marché (liste suivie partagée de 30 joueurs).
static func suivre(app: Control, ligne: Dictionary) -> void:
	if app.waiting: return
	var contexte: Variant = donnees(app).get("context", {})
	app._command("regen_shortlist", {"playerId": str(ligne.get("playerId", ligne.get("id", ""))), "watched": not suivi(ligne), "context": (contexte as Dictionary).duplicate(true) if contexte is Dictionary else {}})

static func suivi_bloque(app: Control, ligne: Dictionary) -> bool:
	var r := donnees(app)
	return app.waiting or bool(r.get("locked", true)) or (not suivi(ligne) and (r.get("shortlist", []) as Array).size() >= int(r.get("shortlistLimit", 30)))

## « Approcher » : le chemin de l'ancienne page (SquadViews.contract en recrutement = transfert_kit.approcher).
static func approcher(app: Control, ligne: Dictionary) -> void:
	if app.waiting or not bool(ligne.get("available", false)): return
	app.SquadViews.contract(app, ligne, true)

## Pastilles du vivier, posées de droite à gauche à partir de `droite` (rangée des postes) ; rend la nouvelle limite.
## « Vivier » : chiffres clés (joueurs du circuit, candidats, suivis / 30), état neutre. Ancienne carrière : « Renouveler »,
## clic direct (commande population_enable), son enjeu en pastilles à côté (effectif gardé, staff qui bouge).
static func pastilles_vivier(page: Control, droite: float, y: float) -> float:
	var app: Control = page.app
	var r := donnees(app)
	var population: Variant = app.model.get("meta", {}).get("population", {})
	if not population is Dictionary: population = {}
	var candidats: int = (r.get("candidates", []) as Array).size()
	var suivis: int = (r.get("shortlist", []) as Array).size()
	var limite := int(r.get("shortlistLimit", 30))
	var morceaux: Array = []
	if bool(population.get("canEnable", false)) and not bool(population.get("active", false)):
		morceaux.append(["Staff : postes, retraites", "people", "VivierEnjeuStaff", Charte.IVOIRE_2])
		morceaux.append(["Effectif gardé", "shield", "VivierEnjeuEffectif", Charte.IVOIRE_2])
	var connus: Variant = population.get("knownAccessible")
	var vivier := "Vivier %s" % _milliers(int(connus)) if (connus is int or connus is float) else "Vivier"
	var x := droite
	if bool(population.get("canEnable", false)) and not bool(population.get("active", false)):
		var contexte := {"season": int(app.model.meta.get("season", 1)), "week": int(app.model.meta.get("week", app.model.meta.get("round", 0))), "club": int(app.model.get("club", {}).get("id", 0))}
		var activer: Button = page._pastille(page, x, y, "Renouveler", "renew", "EnablePopulation", Charte.INTENSIF, func():
			if app.waiting: return
			app._command("population_enable", {"confirmed": true, "context": contexte}), false, true)
		activer.tooltip_text = "Renouvellement durable des effectifs : centres de formation et petits clubs"
		activer.accessibility_name = "Renouveler les effectifs · effectif actuel gardé · staff : changements de poste et retraites"
		activer.disabled = app.waiting
		x -= activer.size.x / C.density + 8.0
		for m: Array in morceaux:
			var l := Pieces.largeur_pastille(str(m[0]), str(m[1]))
			Pieces.pastille(page, x - l, y, str(m[0]), str(m[1]), str(m[2]), str(m[0]), m[3], Color.TRANSPARENT)
			x -= l + 8.0
	var bulle := "%d candidats · %d / %d suivis" % [candidats, suivis, limite]
	if bool(population.get("active", false)): bulle = "Renouvellement actif · " + bulle
	var lv := Pieces.largeur_pastille(vivier, "school")
	Pieces.pastille(page, x - lv, y, vivier, "school", "PopulationOverview", bulle, Charte.REPOS if bool(population.get("active", false)) else Charte.IVOIRE_2, Color.TRANSPARENT)
	x -= lv + 8.0
	return x
