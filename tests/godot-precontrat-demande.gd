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
	print("precontrat-demande.gd : %d échec(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
