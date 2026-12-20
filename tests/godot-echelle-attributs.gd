extends SceneTree
## Échelle d'affichage des qualités (Sur 100 / Sur 20) : conversion, bornes, fourchettes, couleurs, légende, préférence.
const Echelle = preload("res://ui/echelle_attributs.gd")
const Charte = preload("res://ui/charte.gd")
const Attributs = preload("res://ui/player_attributes.gd")
const Prefs = preload("res://ui/user_preferences.gd")
var echecs := 0
func check(ok: bool, msg: String) -> void:
	if not ok:
		echecs += 1
		printerr("FAIL: " + msg)
func _initialize() -> void:
	# Défaut : sur 100, texte identique à l'existant.
	check(Echelle.echelle == "100" and Echelle.texte(73.6) == "74" and Echelle.texte(null) == "—", "défaut sur 100")
	check(Echelle.texte_plage(45.2, 49.0) == "45-49", "plage sur 100 inchangée")
	check(Echelle.legende_palier(1) == "40-54" and Echelle.legende_palier(5) == "85+", "légende sur 100 = barème de la charte")
	check(not Echelle.configure("15") and Echelle.echelle == "100", "valeur inconnue refusée")
	check(Echelle.configure("20"), "configure 20")
	# Conversion et bornes : arrondi de v / 5, 1..20.
	var attendu := {0.0: 1, 2.4: 1, 7.5: 2, 20.0: 4, 37.4: 7, 37.5: 8, 40.0: 8, 54.0: 11, 55.0: 11, 64.0: 13, 65.0: 13, 74.0: 15, 75.0: 15, 84.0: 17, 85.0: 17, 97.0: 19, 100.0: 20, 130.0: 20}
	for v: float in attendu: check(Echelle.vers_20(v) == attendu[v], "%s -> %d (obtenu %d)" % [v, attendu[v], Echelle.vers_20(v)])
	check(Echelle.texte(73.6) == "15" and Echelle.texte(null) == "—" and Echelle.texte("x") == "—", "texte sur 20")
	# Fourchettes : bornes converties ; resserrée sur un même chiffre => « ~N », jamais un chiffre nu ; exacte => chiffre.
	check(Echelle.texte_plage(45.0, 49.0) == "9-10", "plage 45-49 -> 9-10 (%s)" % Echelle.texte_plage(45.0, 49.0))
	check(Echelle.texte_plage(48.0, 49.0) == "~10", "plage resserrée -> ~N (%s)" % Echelle.texte_plage(48.0, 49.0))
	check(Echelle.texte_plage(47.0, 47.0) == "9", "plage exacte -> chiffre")
	check(Echelle.texte_plage(30.0, 70.0) == "6-14", "plage large")
	# Couleur : suit le chiffre affiché (×5 retombe sur les seuils), jamais de contradiction avec la légende.
	for n in range(1, 21):
		var depuis_chiffre: Color = Charte.couleur_attribut(float(n * 5))
		check(Echelle.couleur(float(n * 5 - 2)) == depuis_chiffre or Echelle.vers_20(float(n * 5 - 2)) != n, "couleur du chiffre %d" % n)
	check(Echelle.couleur(37.0) == Charte.ATTRIBUT_0 and Echelle.couleur(38.0) == Charte.ATTRIBUT_40, "bascule rouge/orange sur 20 à 37,5")
	check(Echelle.couleur(null) == Charte.IVOIRE_3, "inconnu : ivoire-3")
	var libelles: Array = []
	for k in Charte.BAREME_ATTRIBUTS.size(): libelles.append(Echelle.legende_palier(k))
	check(libelles == ["1-7", "8-10", "11-12", "13-14", "15-16", "17+"], "légende sur 20 : %s" % str(libelles))
	# Écart signé.
	check(Echelle.ecart(70.0, 80.0) == "+2" and Echelle.ecart(80.0, 70.0) == "−2" and Echelle.ecart(70.0, 71.0) == "0" and Echelle.ecart(null, 5.0) == "", "écart sur 20")
	# Les chiffres du joueur (caption_joueur) : fourchette du staff préservée dans les deux échelles.
	var joueur := {"attributesV2Range": {"passing": {"min": 45, "max": 49}}}
	check(Attributs.caption_joueur(joueur, "passing", 47.0) == "9-10", "caption_joueur fourchette sur 20")
	check(Attributs.caption_joueur(joueur, "tackling", 47.0) == "9", "caption_joueur exacte sur 20")
	Echelle.configure("100")
	check(Attributs.caption_joueur(joueur, "passing", 47.0) == "45-49" and Attributs.caption_joueur(joueur, "tackling", 47.0) == "47", "caption_joueur sur 100")
	check(Attributs.caption(47.4) == "47", "caption générique inchangée")
	# Préférence : clé facultative, validée, écrite seulement une fois réglée.
	var dossier := OS.get_environment("CD_ECHELLE_TEST_DIR")
	var p := Prefs.new()
	check(p.load_profile(dossier), "profil chargé : " + p.last_error)
	check(not p.data.has("attributs_echelle") and not Prefs.DEFAULTS.has("attributs_echelle"), "clé absente par défaut")
	check(not p.set_value("attributs_echelle", "15"), "échelle invalide refusée")
	var ecrit := p.set_value("attributs_echelle", "20")
	check(ecrit, "réglage 20 : écriture refusée (%s)" % p.last_error)
	check(Echelle.echelle == "20" and str(p.data.get("attributs_echelle", "")) == "20", "réglage 20 : relu %s / %s" % [Echelle.echelle, str(p.data.get("attributs_echelle", ""))])
	var relu := Prefs.new()
	check(relu.load_profile(dossier) and Echelle.echelle == "20", "relu après redémarrage")
	check(relu.set_value("attributs_echelle", "100") and Echelle.echelle == "100", "retour à 100")
	check(relu.reset_defaults() and Echelle.echelle == "100", "réinitialisation")
	Echelle.configure("100")
	print("echelle-attributs: %s" % ("OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(0 if echecs == 0 else 1)
