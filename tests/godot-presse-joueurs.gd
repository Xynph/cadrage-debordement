extends SceneTree
# Revue de presse : articles de nos matchs relus sur une saison réelle (tests/fixtures/presse-saison-*.json.br). Pour chaque journée, le
# modèle est ramené à ce que le jeu savait ce soir-là ; les articles sont écrits en JSON, contrôlés par godot-presse-joueurs.cjs.
const D = preload("res://ui/immersive08/revue_de_presse_donnees.gd")
const J = preload("res://ui/immersive08/revue_de_presse_joueurs.gd")
const T = preload("res://ui/immersive08/revue_de_presse_textes.gd")
const Charte = preload("res://ui/charte.gd")

func _initialize() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_PRESSE_MODELE")))
	var c: Dictionary = D._contexte(m)
	var journal: Array = []
	for r: Dictionary in J.rencontres(c):
		var numero: Dictionary = D.numero(au_soir(m, r))
		journal.append(numero.ordre.map(article))
	var archives: Array = []
	for s: Dictionary in D.archives(m): archives.append(s.articles.map(article))
	var gabarits := {}
	var nos: Dictionary = D._nos_articles(c)
	for fid: String in nos: gabarits[fid] = nos[fid].gabarits
	var sortie := FileAccess.open(OS.get_environment("CD_PRESSE_SORTIE"), FileAccess.WRITE)
	sortie.store_string(JSON.stringify({"journal": journal, "archives": archives, "gabarits": gabarits, "banques": manques()}))
	sortie.close()
	quit()

## Le modèle le soir de la rencontre `r` : résultats publiés jusque-là, semaine du jour.
func au_soir(m: Dictionary, r: Dictionary) -> Dictionary:
	var out := m.duplicate(false)
	out["history"] = (m.history as Array).filter(func(x): return str(x.get("date", "")) <= str(r.date))
	out["meta"] = (m.meta as Dictionary).duplicate()
	out.meta["week"] = r.week
	out.meta["calendarToday"] = r.date
	# Le tableau relevé est celui de fin de saison : sa forme récente ne vaut pas pour les soirs d'avant.
	out["leagues"] = (m.leagues as Array).duplicate(true)
	for l: Dictionary in out.leagues:
		for ligne: Dictionary in l.rows: ligne["form"] = []
	return out

func article(a: Dictionary) -> Dictionary:
	var titre := str(a.titre)
	return {"theme": a.theme, "titre": titre, "chapo": a.chapo, "corps": a.corps, "citation": a.citation, "sujet": a.get("sujet_titre", ""), "joueurs": a.get("joueurs", []),
		"match": a.get("resultat", {}).get("fixtureId", "") if not a.has("affluence_seule") else "",
		# Lignes du titre à la une (corps 66 sur 2168) et dans la petite fenêtre (corps 50 sur 1252), dans les unités de la page.
		"lignes": [ceili(largeur(titre.to_upper(), 66) / 2168.0), ceili(largeur(titre.to_upper(), 50) / 1252.0)]}

func largeur(texte: String, taille: int) -> float:
	return (Charte.TITRE_FICHE as Font).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x

## Banques incomplètes : un sujet sans chapeau, sans citation, ou avec trop peu de tournures.
func manques() -> Array:
	var out: Array = []
	for sujet: String in T.TITRES:
		if sujet == "simple": continue
		if not T.CITATIONS.has(sujet) or not J.POIDS.has(sujet): out.append(sujet + " : citation ou poids")
		for issue: String in T.TITRES[sujet]:
			if (T.TITRES[sujet][issue] as Array).size() < 4: out.append("%s/%s : moins de 4 titres" % [sujet, issue])
		for issue: String in ["v", "d", "n"]:
			if not J.banque(T.TITRES, sujet, issue).is_empty() and J.banque(T.CHAPOS, sujet, issue).size() < 4: out.append("%s/%s : moins de 4 chapeaux" % [sujet, issue])
	return out
