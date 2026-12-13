extends SceneTree
# Pré-contrat (#1570) : la carte « Demande » garde le chiffre exact du moteur (celui de la liste « Entre clubs »),
# les crans suivants restent au-dessus, distincts et croissants, au plus 100 000 €/semaine.
var failures: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message); printerr("FAIL: ", message)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var Marche = load("res://ui/immersive08/marche_entre_clubs.gd")
	var crans := [[1.0, 0], [1.05, 1], [1.10, 2]]
	for demande in [1000, 5310, 5345, 99950, 100000]:
		var pre := {"salary": demande}
		var s: Array[int] = []
		for c in crans: s.append(int(Marche.salaire_cran(pre, float(c[0]), int(c[1]))))
		check(s[0] == demande, "carte Demande exacte : %d → %d" % [demande, s[0]])
		if demande < 99000: check(s[0] < s[1] and s[1] < s[2], "crans croissants pour %d : %s" % [demande, str(s)])
		check(s.all(func(v: int) -> bool: return v <= 100000), "plafond 100 000 : %s" % str(s))
	# Contrat avec l'agent (#1570, périmètre réduit) : une demande au-delà de la marge ou du plafond (`hors`) ne devient
	# jamais le montant d'une case ; la case garde le palier de la grille (celui de main, avec son contrôle de marge).
	var Contrat = load("res://ui/immersive08/transfert_contrat.gd")
	var palier := {"salaire": 4200, "a2r": false}
	check(int(Contrat.montant_case(palier, {"salaire": 4210, "saisons": 2, "hors": true}, true)) == 4200, "demande hors marge : la case garde le palier")
	check(int(Contrat.montant_case(palier, {"salaire": 4210, "saisons": 2, "hors": false}, true)) == 4210, "demande proposable : montant exact")
	check(int(Contrat.montant_case(palier, {"salaire": 4210, "saisons": 2}, true)) == 4210, "sans indication : montant exact (comme main)")
	check(int(Contrat.montant_case(palier, {"salaire": 4210, "saisons": 2, "hors": false}, false)) == 4200, "autre colonne : palier")
	check(int(Contrat.montant_case({"salaire": 99000}, {"salaire": 102000, "saisons": 1, "hors": true}, true)) == 99000, "demande au-delà de 100 000 : palier")
	# Contre-demande gardée dans l'affaire : elle reprend l'indication « hors » du devis quand c'est la même demande.
	var d := {"agent": {"demande": {"salaire": 4210, "saisons": 2, "hors": true}}}
	check(bool(Contrat.demande({"agent": {"demande": {"salaire": 4210, "saisons": 2}}}, d).get("hors", false)), "contre-demande : indication hors reprise du devis")
	check(not bool(Contrat.demande({"agent": {"demande": {"salaire": 3900, "saisons": 2}}}, d).get("hors", false)), "autre demande : pas d'indication reprise")
	check(bool(Contrat.demande({}, d).get("hors", false)), "sans contre-demande : demande du devis")
	print("precontrat-demande.gd : %d échec(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
