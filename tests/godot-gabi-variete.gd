extends SceneTree
# Ce que Gabi dit côté écran sur une demi-saison Monde relevée du moteur (tests/fixtures/gabi-demi-saison.json.br) : son conseil du
# Bureau, ses avis par écran et son mot d'après-match, un modèle par jour. Textes écrits en JSON, contrôlés par godot-gabi-variete.cjs.
const ECRANS := ["Bureau", "Réception", "Effectif", "Entraînement", "Recrutement", "Club", "Finances", "Classements", "Formation"]

func _initialize() -> void:
	var dossier := OS.get_environment("CD_GABI_GUIDE") if not OS.get_environment("CD_GABI_GUIDE").is_empty() else "res://guide/"
	var Avis: GDScript = load(dossier + "gabi_avis.gd")
	var Semaine: GDScript = load(dossier + "gabi_semaine.gd")
	var jours: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_GABI_JOURS")))
	var sortie: Array = []
	for m: Dictionary in jours:
		var avant := JSON.stringify(m)
		var match_: Dictionary = Semaine.prochain_match(m)
		var ligne := {"jour": m.meta.calendarToday, "conseil": str(Semaine.conseil(m, match_, Semaine.jours_avant(m, match_)).get("texte", "")), "apres": ""}
		for ecran: String in ECRANS: ligne[ecran] = str(Avis.avis(ecran, m).get("texte", ""))
		var dernier: Dictionary = Avis.dernier_resultat(m)
		if not dernier.is_empty() and Avis.new().has_method("mot_apres_match"): ligne.apres = str(Avis.mot_apres_match(m, dernier))
		ligne["issue"] = str(dernier.get("issue", ""))
		ligne["score"] = "%d-%d" % [dernier.pour, dernier.contre] if not dernier.is_empty() else ""
		ligne["stable"] = str(Semaine.conseil(m, match_, Semaine.jours_avant(m, match_)).get("texte", "")) == ligne.conseil and JSON.stringify(m) == avant
		sortie.append(ligne)
	var f := FileAccess.open(OS.get_environment("CD_GABI_SORTIE"), FileAccess.WRITE)
	f.store_string(JSON.stringify(sortie))
	f.close()
	print("GABI_VARIETE %d jours" % sortie.size())
	quit()
