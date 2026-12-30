extends SceneTree
const J = preload("res://ui/immersive08/revue_de_presse_joueurs.gd")
const N = preload("res://ui/immersive08/revue_de_presse_donnees.gd")
func _initialize():
	var D = load(ProjectSettings.globalize_path("res://").path_join("../../tests/tmp-avant-donnees.gd").simplify_path())
	var m = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_PRESSE_MODELE")))
	var out := []
	for r in J.rencontres(N._contexte(m)):
		var o = m.duplicate(false)
		o["history"] = m.history.filter(func(x): return str(x.date) <= str(r.date))
		o["meta"] = m.meta.duplicate()
		o.meta["week"] = r.week
		o.meta["calendarToday"] = r.date
		var c = D._contexte(o)
		var ordre = D._selection(c, D._candidats(c))
		for a in ordre:
			D.journal = []
			D.A.images(o, [a])
			D._habiller(a, c)
			if a.get("resultat", {}).get("fixtureId", "") == r.fixtureId and a.theme != "supporters": out.append({"titre": a.titre, "chapo": a.chapo, "corps": a.corps, "citation": a.citation, "gab": D.journal})
	var h := FileAccess.open(OS.get_environment("CD_PRESSE_SORTIE"), FileAccess.WRITE)
	h.store_string(JSON.stringify(out))
	h.close()
	quit()
