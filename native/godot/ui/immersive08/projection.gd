extends RefCounted
## Présentation calculée depuis le modèle reçu ; aucune commande ou état global.
const Club = preload("res://ui/club_views.gd")
const G = preload("res://ui/game_skin.gd")
const U = preload("res://ui/management_state.gd")
const SeasonPreparation = preload("res://ui/immersive08/season_preparation.gd")

## Classement ouvert = au moins un match joué dans la division. Avant la 1re journée, tous les clubs sont à 0 point
## et leur « rang » n'est qu'un ordre d'identifiant : l'interface n'en fait pas un classement.
static func standings_open(club: Dictionary) -> bool:
	if club.has("standingsOpen"): return bool(club.get("standingsOpen"))
	if club.has("played"): return int(club.get("played", 0)) > 0
	return true

static func rank_ordinal(club: Dictionary) -> String:
	var rank: Variant = club.get("rank")
	if not standings_open(club) or not (rank is int or rank is float) or rank < 1: return "—"
	return "1er" if int(rank) == 1 else "%de" % int(rank)

static func fixture_date(fixture: Dictionary, show_timezone: bool = false) -> String:
	var date: Variant = fixture.get("date")
	if not date is String or date.is_empty(): return ""
	var caption := Club._calendar_date(date)
	var local_time: Variant = fixture.get("kickoffLocal")
	if local_time is String and not local_time.is_empty():
		caption += " · " + local_time
		if show_timezone and fixture.get("timezone") == "Europe/London": caption += " (heure locale)"
	return caption

static func fixture_ground(meta: Dictionary, fallback: String) -> String:
	if meta.get("leagueId") == "nationale": return "nationale-ground"
	return SeasonPreparation.ground(meta, fallback)

static func next_nationale_fixture(model: Dictionary) -> Dictionary:
	if model.get("meta", {}).get("leagueId") != "nationale": return {}
	return next_scheduled_fixture(model)

static func next_scheduled_fixture(model: Dictionary) -> Dictionary:
	var week := int(model.get("meta", {}).get("week", 0))
	for fixture: Dictionary in model.get("calendar", []):
		if not fixture.get("played", false) and int(fixture.get("week", 0)) > week: return fixture
	return {}

## Prochaine rencontre du club, avant-saison comprise : une seule définition pour le Bureau, la Tactique,
## l'Entraînement, la Préparation et les Compétitions. Le moteur désigne la rencontre (figures.nextFixtureId) ;
## à défaut, la rencontre à préparer (model.next), puis la première rencontre non jouée du calendrier.
static func next_fixture(model: Dictionary) -> Dictionary:
	var next: Variant = model.get("next")
	if next is Dictionary and not next.is_empty(): return next
	var figures: Variant = model.get("figures")
	var wanted := str(figures.get("nextFixtureId","")) if figures is Dictionary and figures.get("nextFixtureId") != null else ""
	if not wanted.is_empty():
		for fixture: Dictionary in model.get("calendar", []):
			if str(fixture.get("id","")) == wanted and not fixture.get("played", false): return fixture
	return next_scheduled_fixture(model)

## Intitulé court de la rencontre pour les bandeaux (adversaire, lieu, journée), jamais « aucune » si le calendrier en publie une.
static func next_fixture_caption(model: Dictionary, empty_text: String) -> String:
	var fixture := next_fixture(model)
	if fixture.is_empty(): return empty_text
	return G.club_name(fixture.get("home",{})) + " – " + G.club_name(fixture.get("away",{})) + " · " + str(fixture.get("label",""))

## Derby : tension de la rivalité avec l'adversaire de la prochaine rencontre (moteur : next.derby), 0 pour un match ordinaire.
static func derby_tension(model: Dictionary) -> int:
	var derby: Variant = next_fixture(model).get("derby")
	return int(derby.get("tension", 0)) if derby is Dictionary else 0

static func is_derby(model: Dictionary) -> bool:
	return derby_tension(model) > 0

static func plural(count: int, one: String, many: String) -> String:
	return "%d %s" % [count, one if absi(count) <= 1 else many]

## Masses salariales (engine : figures.payroll), toutes sur la même semaine : le total de la saison ÷ 52 (décision de Léo,
## 22/12/2026 : « tout en base 52 semaines », pour que semaine × 52 = an et mois × 12 = an partout).
##   players_weekly : somme des salaires des contrats ; paid_weekly : la même, à la centaine (« Salaires joueurs ») ;
##   *_annual : totaux exacts de la saison (contrats × 52, cotisations au taux), base du mois et de l'an à l'écran ;
##   contributions_weekly : cotisations sur ces salaires (« Cotisations ») ; charge_weekly = paid + contributions (« Masse
##   totale »). debit_weekly : ce que le moteur débite à chaque semaine de la saison (paie versée sur `weeks` semaines),
##   pour les totaux restant à payer, jamais affiché comme un montant « /sem. ».
static func payroll(model: Dictionary) -> Dictionary:
	var figures: Variant = model.get("figures")
	var source: Variant = figures.get("payroll") if figures is Dictionary else null
	var total := 0.0
	if source is Dictionary and source.has("joueursHebdo"):
		total = float(source.joueursHebdo)
		var taux := float(source.get("tauxCotisations", 0.0))
		var paid := roundf(total / 100.0) * 100.0
		var cotisations := roundf(paid * taux / 100.0) * 100.0
		var annuel := total * 52.0
		return {"players_weekly": total, "paid_weekly": paid, "contributions_weekly": cotisations, "charge_weekly": paid + cotisations,
			"paid_annual": annuel, "contributions_annual": annuel * taux, "charge_annual": annuel * (1.0 + taux),
			"debit_weekly": float(source.get("chargeHebdo", total)), "weeks": int(source.get("semainesDePaie", 0)), "contributions": taux}
	for player: Dictionary in model.get("squad", []): total += float(player.get("salary", 0))
	return {"players_weekly": total, "paid_weekly": total, "contributions_weekly": 0.0, "charge_weekly": total, "debit_weekly": total,
		"paid_annual": total * 52.0, "contributions_annual": 0.0, "charge_annual": total * 52.0, "weeks": 0, "contributions": 0.0}

## Flux d'une semaine sur la même base que la paie : le moteur compte ses flux par semaine de jeu (`weeks` semaines
## par saison) ; à l'écran, une semaine = le total de la saison ÷ 52 (décision de Léo, 22/12/2026). Rend une copie de
## `finance` (clubStrategy.finance) dont les flux hebdomadaires (recettes, charges, masse, formation) sont rapportés à
## cette semaine ; « _facteur » = semaines de la saison ÷ 52 (1 sans budget de saison : sans cotisations, les salaires
## y sont versés chaque semaine de jeu). La masse est celle de payroll() : Masse totale = Salaires joueurs + Cotisations,
## et les charges = masse + formation + fonctionnement. Les totaux de saison (prévisions, budget) restent ceux du moteur ;
## un total sur les semaines restantes se calcule avec le flux du moteur : valeur ÷ « _facteur ».
static func finance_affichee(model: Dictionary, finance: Dictionary) -> Dictionary:
	if finance.has("_facteur"): return finance
	var sortie := finance.duplicate(true)
	var paie := payroll(model)
	var budget: Variant = finance.get("budget")
	var k := 1.0
	if budget is Dictionary and float(paie.contributions) > 0.0 and int(paie.weeks) > 0: k = float(paie.weeks) / 52.0
	sortie["_facteur"] = k
	if is_equal_approx(k, 1.0): return sortie
	var cent := func(x: float) -> float: return roundf(x / 100.0) * 100.0
	var verse: Variant = finance.get("weeklyWages")
	var masse := float(paie.charge_weekly)
	sortie["weeklyWages"] = masse
	if finance.get("weeklyIncome") is int or finance.get("weeklyIncome") is float: sortie["weeklyIncome"] = cent.call(float(finance.weeklyIncome) * k)
	if finance.get("academyInvestment") is int or finance.get("academyInvestment") is float: sortie["academyInvestment"] = cent.call(float(finance.academyInvestment) * k)
	if budget.get("centreFormationHebdo") is int or budget.get("centreFormationHebdo") is float: sortie.budget["centreFormationHebdo"] = cent.call(float(budget.centreFormationHebdo) * k)
	var couts: Variant = finance.get("weeklyCosts")
	if (couts is int or couts is float) and (verse is int or verse is float):
		sortie["weeklyCosts"] = masse + cent.call(maxf(0.0, float(couts) - float(verse)) * k)
	return sortie

## Joueurs aptes : sous contrat et sans blessure, suspension ni départ en sélection (une seule définition : Effectif « Aptes »,
## Direction « Joueurs disponibles »).
## Semaine affichée au joueur (la semaine du moteur commence à 0) : une seule règle pour tous les écrans.
static func semaine_affichee(semaine_moteur: Variant) -> int:
	return int(semaine_moteur) + 1

static func aptes(model: Dictionary) -> int:
	var total := 0
	for player: Variant in model.get("squad", []):
		if player is Dictionary and U.indisponibilite(player).is_empty(): total += 1
	return total

## Échéances de contrat : fin de saison (contractEnd <= saison) et horizon (jusqu'à la fin de la saison suivante).
static func contract_counts(model: Dictionary) -> Dictionary:
	var season := int(model.get("meta", {}).get("season", 1))
	var ending := contracts_ending(model)
	return {"end_of_season": ending.size(), "by_horizon": contracts(model).size(), "horizon_season": season + 1}

static func contracts_ending(model: Dictionary) -> Array:
	var result: Array = []
	var season := int(model.get("meta", {}).get("season", 1))
	for player: Dictionary in model.get("squad", []):
		if player.get("contractEnd") != null and int(player.contractEnd) <= season: result.append(player)
	return result

static func fixture_venue(fixture: Dictionary, neutral_fallback: bool = true, home_fallback: bool = true) -> String:
	var venue: Variant = fixture.get("venue")
	if venue is Dictionary: venue = venue.get("name")
	if venue is String and not venue.is_empty() and venue.to_lower() not in ["home","away","neutral"]: return venue
	if fixture.get("neutral",false): return "Terrain neutre" if neutral_fallback else ""
	if not home_fallback: return ""
	var home: Dictionary = fixture.get("home",{})
	var stadium: Variant = G.identity(home).get("stadium",home.get("stadium"))
	return stadium if stadium is String else ""

static func fixture_location_kind(fixture: Dictionary, club_id: Variant) -> String:
	if fixture.get("neutral", false): return "neutral"
	var venue: Variant = fixture.get("venue")
	if venue is Dictionary:
		if venue.get("neutral", false): return "neutral"
		venue = venue.get("kind", "")
	if venue is String and venue.to_lower() in ["home", "away", "neutral"]: return venue.to_lower()
	if club_id != null and fixture.get("home", {}).get("id") == club_id: return "home"
	if club_id != null and fixture.get("away", {}).get("id") == club_id: return "away"
	return ""

static func fixture_position(fixture: Dictionary, club_id: Variant) -> String:
	if fixture.get("neutral",false): return "TERRAIN NEUTRE"
	return "À DOMICILE" if fixture.get("home",{}).get("id")==club_id else "À L’EXTÉRIEUR"

static func reduced_bench_number(model: Dictionary) -> int:
	var selection: Variant = model.get("selection")
	if model.get("live") is Dictionary and not model.live.is_empty(): return 0
	if not model.get("next") is Dictionary or model.next.is_empty(): return 0
	if not selection is Dictionary or selection.get("valid",false): return 0
	var offer: Variant = selection.get("reducedBench")
	if not offer is Dictionary or not is_nomination_at_22(offer.get("size")): return 0
	var vacant: Variant = offer.get("vacantNumber")
	if not (vacant is int or vacant is float): return 0
	return int(vacant) if vacant == 17 or vacant == 18 else 0

static func is_nomination_at_22(value: Variant) -> bool:
	return (value is int or value is float) and value == 22

static func reduced_bench_vacancy(vacant: int) -> String:
	return "Pilier %s de remplacement manquant (n° %d)." % ["gauche" if vacant == 17 else "droit",vacant]

static func group(model: Dictionary) -> Dictionary:
	var squad: Array = model.get("squad", [])
	var injured := 0
	var condition := 0.0
	var rating := 0.0
	var rated := 0
	var watched := 0
	for player: Dictionary in squad:
		if float(player.get("injury", 0)) > 0: injured += 1
		condition += float(player.get("condition", 0))
		var level := G.knowledge_bounds(player,"rating",true)
		if not level.is_empty() and level.min == level.max:
			rating += float(level.min)
			rated += 1
		if not U.watch_reason(player).is_empty(): watched += 1
	return {"total":squad.size(), "available":aptes(model), "injured":injured, "condition":roundi(condition/maxi(1,squad.size())), "rating":roundi(rating/squad.size()) if not squad.is_empty() and rated == squad.size() else "—", "watched":watched}

static func contracts(model: Dictionary) -> Array:
	var result: Array = []
	for player: Dictionary in model.get("squad", []):
		if player.get("contractEnd") != null and int(player.contractEnd) <= int(model.get("meta", {}).get("season", 1)) + 1: result.append(player)
	return result

static func standings(model: Dictionary) -> Array:
	var rows: Array = model.get("league", [])
	for league: Dictionary in model.get("leagues", []):
		if league.get("id") == model.get("meta", {}).get("leagueId"): rows = league.get("rows", [])
	var own := 0
	for index in rows.size():
		if rows[index].get("id") == model.get("club", {}).get("id"): own = index; break
	return rows.slice(clampi(own-2,0,maxi(0,rows.size()-6)), clampi(own-2,0,maxi(0,rows.size()-6))+6)

static func league_name(model: Dictionary) -> String:
	for league: Dictionary in model.get("leagues", []):
		if league.get("id") == model.get("meta", {}).get("leagueId"): return str(league.get("name", "Championnat"))
	return "Championnat"

static func upcoming(model: Dictionary, limit: int = 7) -> Array:
	var result: Array = []
	for fixture: Dictionary in model.get("calendar", []):
		if not fixture.get("played", false) and int(fixture.get("week", 0)) >= int(model.get("meta", {}).get("week", 0)): result.append(fixture)
	result.sort_custom(func(first: Dictionary, second: Dictionary): return int(first.get("week", 0)) < int(second.get("week", 0)))
	return result.slice(0, limit)

static func player(model: Dictionary, id: String) -> Dictionary:
	for person: Dictionary in model.get("squad", []):
		if str(person.get("id", "")) == id: return person
	return {}

static func lineup_condition(model: Dictionary) -> String:
	var total := 0.0
	var starters := 0
	for assignment: Dictionary in model.get("selection", {}).get("slots", []):
		var slot := int(assignment.get("slot", -1))
		if slot < 0 or slot >= 15: continue
		var person := player(model, str(assignment.get("playerId", "")))
		var condition: Variant = person.get("condition")
		if condition is not float and condition is not int: continue
		total += float(condition)
		starters += 1
	if starters == 0: return "—"
	var caption := "%d %%" % roundi(total / starters)
	if starters < 15: caption += " (%d/15)" % starters
	return caption

static func player_in_recovery(model: Dictionary, id: String) -> bool:
	var medical: Array = model.get("clubLife", {}).get("clubSupport", {}).get("medical", {}).get("players", [])
	return medical.any(func(record: Dictionary): return record.get("id") == id and record.get("stage") == "reprise")

static func safe_accent(color: Color) -> Color:
	var result := color
	while result.get_luminance() < .20: result = result.lightened(.10)
	return result
