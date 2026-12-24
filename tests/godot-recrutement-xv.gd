extends "helpers/recrutement_fm.gd"
## Recrutement › Meilleur XV : quinze maillots sans doublon, un espoir de 21 ans au plus hors titulaires, clic = fiche.
func marque() -> String: return "RECRUTEMENT_XV"

func scenario() -> void:
	app._navigate("Recrutement", false)
	await wait_engine()
	await attendre_lecture()
	await click_id("MarketTabXV")
	check(node("MeilleurXVTerrain") != null and node("MeilleurXVLettre") != null, "Terrain et note du XV")
	var vus := {}
	for n in range(1, 16):
		var carte := node("XVPoste_%d" % n)
		check(carte != null, "Maillot %d" % n)
		if carte == null: continue
		var id := str(carte.get_meta("joueur"))
		check(not vus.has(id), "Titulaire une seule fois · " + id)
		vus[id] = true
	var espoirs := nodes("XVEspoir_*")
	check(not espoirs.is_empty(), "Des espoirs sous les titulaires")
	for pilule: Control in espoirs:
		var id := str(pilule.get_meta("joueur"))
		check(not vus.has(id), "Espoir hors des titulaires et sans doublon · " + id)
		vus[id] = true
		var fiches: Array = app.model.get("squad", []) + app.model.get("decisions", {}).get("development", {}).get("academy", [])
		var trouve: Array = fiches.filter(func(p: Dictionary): return str(p.id) == id)
		check(not trouve.is_empty() and int(trouve[0].age) <= 21, "21 ans au plus · " + id)
	lisible("Meilleur XV")
	sans_chevauchement(["XVPoste_*", "XVEspoir_*", "XVSansEspoir_*", "XVNumero_*"], "Meilleur XV")
	await capture("3-meilleur-xv")
	await click_id("XVPoste_10")
	check(node("MeilleurXVTerrain") == null, "Un clic sur un joueur ouvre sa fiche")
