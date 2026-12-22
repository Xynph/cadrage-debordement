extends SceneTree
# Pré-contrat : le bandeau de la vue montre la vérité du moteur. Le moteur ne facture aucune indemnité de transfert pour
# un pré-contrat (calendrier : « Sans indemnité ») : seule la prime à la signature est débitée (`premium`, `signed.premium`).
# L'ancien bandeau lisait `fee`, la valeur de transfert du joueur (10 000 € pour 2 000 € de prime réellement débités).
var failures: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message); printerr("FAIL: ", message)

func _initialize() -> void: call_deferred("run")

func _case(cases: Array, nom: String) -> Array:
	for c: Array in cases:
		if str(c[3]) == nom: return c
	return []

func run() -> void:
	var Marche = load("res://ui/immersive08/marche_entre_clubs.gd")
	var G = load("res://ui/carnet_skin.gd")
	var joueur := {"id": "p1", "fee": 10000, "salary": 1000, "contractEnd": 2027, "clauseRequise": false}
	var prime: String = G.euros(2000)
	var valeur: String = G.euros(10000)
	# Pré-contrat ouvert : la prime que la demande coûterait, jamais la valeur de transfert.
	var ouvert := {"available": true, "salary": 1000, "premium": 2000}
	var c: Array = _case(Marche.chiffres_cible(joueur, ouvert, false, true), "PreContractPrimeCase")
	check(not c.is_empty(), "ouvert : la case de la prime existe")
	if not c.is_empty():
		check(str(c[1]) == prime, "ouvert : prime %s, pas %s (lu : %s)" % [prime, valeur, c[1]])
		check(str(c[0]) == "Prime à la signature", "ouvert : légende « Prime à la signature » (lu : %s)" % c[0])
	# Signé : la prime réellement débitée.
	var signe := {"available": false, "signed": {"premium": 2000, "salary": 1000, "years": 1}}
	c = _case(Marche.chiffres_cible(joueur, signe, true, false), "PreContractPrimeCase")
	check(not c.is_empty() and str(c[1]) == prime, "signé : prime débitée %s (lu : %s)" % [prime, str(c[1]) if not c.is_empty() else "absent"])
	# Fermé : aucune prime annoncée, jamais la valeur de transfert.
	var ferme := {"available": false, "reason": "Il vise un club plus ambitieux."}
	c = _case(Marche.chiffres_cible(joueur, ferme, false, false), "PreContractPrimeCase")
	check(not c.is_empty() and str(c[1]) == "—", "fermé : « — » (lu : %s)" % (str(c[1]) if not c.is_empty() else "absent"))
	# Ni valeur de transfert ni clause dans un pré-contrat, avec ou sans clause requise pour un achat.
	var clause := joueur.duplicate()
	clause["clauseRequise"] = true
	clause["clause"] = 25000
	for fiche: Dictionary in [joueur, clause]:
		for cas: Array in [[ouvert, false, true], [signe, true, false], [ferme, false, false]]:
			for ligne: Array in Marche.chiffres_cible(fiche, cas[0], cas[1], cas[2]):
				check(str(ligne[0]) != "Clause" and str(ligne[0]) != "Indemnité", "aucune case Clause/Indemnité dans un pré-contrat (lu : %s %s)" % [ligne[0], ligne[1]])
				check(str(ligne[1]) != valeur and str(ligne[1]) != G.euros(25000), "la valeur de transfert n'apparaît pas (case %s : %s)" % [ligne[0], ligne[1]])
	# Liste « Entre clubs » : la colonne d'argent d'une ligne de pré-contrat est la prime (ou « — »), la valeur de tri aussi ;
	# une ligne d'achat garde l'indemnité (ou la clause requise).
	var ligne_ouvert := {"fee": 10000, "preContract": ouvert}
	var ligne_signe := {"fee": 10000, "preContract": signe}
	var ligne_ferme := {"fee": 10000, "preContract": ferme}
	check(int(Marche._valeur_tri(ligne_ouvert, "fee")) == 2000, "liste : tri d'un pré-contrat ouvert sur la prime 2000 (lu : %s)" % str(Marche._valeur_tri(ligne_ouvert, "fee")))
	check(Marche.texte_indemnite(ligne_ouvert) == prime, "liste : pré-contrat ouvert « %s » (lu : %s)" % [prime, Marche.texte_indemnite(ligne_ouvert)])
	check(Marche.texte_indemnite(ligne_signe) == prime, "liste : pré-contrat signé « %s » (lu : %s)" % [prime, Marche.texte_indemnite(ligne_signe)])
	check(Marche.texte_indemnite(ligne_ferme) == "—", "liste : pré-contrat fermé « — » (lu : %s)" % Marche.texte_indemnite(ligne_ferme))
	check(Marche.texte_indemnite({"fee": 10000}) == valeur, "liste : un achat garde l'indemnité (lu : %s)" % Marche.texte_indemnite({"fee": 10000}))
	check(Marche.texte_indemnite({"fee": 10000, "clause": 25000, "clauseRequise": true}) == G.euros(25000), "liste : un achat à clause garde la clause")
	# Crans de salaire de la fiche (piste A, 21/12/2026) : la prime ne descend jamais sous premiumMin, le plancher lié à la valeur
	# du joueur envoyé par le devis ; sans plancher, salaire × premiumWeeks arrondi au premiumStep comme avant.
	var devis := {"premiumWeeks": 2, "premiumStep": 1000}
	check(Marche.prime(devis, 1200) == 3000, "crans : sans plancher, 1 200 × 2 arrondi à 3 000 (lu : %d)" % Marche.prime(devis, 1200))
	devis["premiumMin"] = 26000
	check(Marche.prime(devis, 1200) == 26000, "crans : plancher de valeur 26 000 (lu : %d)" % Marche.prime(devis, 1200))
	check(Marche.prime(devis, 20000) == 40000, "crans : au-dessus du plancher, 20 000 × 2 (lu : %d)" % Marche.prime(devis, 20000))
	print("precontrat-prime-affichee.gd : %d échec(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
