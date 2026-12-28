extends "helpers/tri_effectif.gd"
## Règles de tri de l'Effectif sur des joueurs fabriqués : ni moteur, ni carrière, ni écran (suite courte, jouée sur chaque PR).

func person(id: String) -> Dictionary:
	return {"id":id,"name":id,"pos":"Pilier gauche","fam":0,"age":25,"shirtNumber":1,"rating":70,"potential":null,"potentialRange":{"min":70,"max":80},"condition":95,"physicalLoad":10,"note":70,"salary":1000,"contractEnd":2,"minutes":0,"status":"Titulaire","injury":0}
func names(players: Array) -> Array:
	return players.map(func(player: Dictionary):return player.id)
func projections() -> void:
	check(Squad.G.contract_year(1)=="2027" and Squad.G.contract_year(3)=="2029","Fin de contrat exprimée en année civile réelle")
	check(Squad.G.contract_year(null)=="—" and Squad.G.contract_year(1.5)=="—","Année inconnue non inventée")
	# Niveau et Potentiel trient sur la lettre MONTRÉE du staff (notation façon FM, Notation.tri_champ), plus sur le chiffre.
	var numeric := {"Numéro":"shirtNumber","Âge":"age","Condition":"condition","Fatigue":"physicalLoad","Salaire":"salary","Échéance":"contractEnd","Minutes":"minutes"}
	for key: String in numeric:
		var source: Array = []
		for pair in [["h",10],["u",null],["b",2],["a",2],["z",0]]:
			var player := person(pair[0])
			if key == "Potentiel":
				# The published potential is an interval; a legacy exact value must not
				# override its lower bound, and a missing interval remains unknown.
				player.potential = 99
				player.potentialRange = null if pair[1] == null else {"min":pair[1],"max":pair[1]+5}
			else: player[numeric[key]] = pair[1]
			source.append(player)
		var before := JSON.stringify(source)
		var reading := U.defaults(); reading.sort = key
		check(names(Squad.ordered_players(source,reading,1)) == ["z","a","b","h","u"],"Numérique croissant, zéro connu, nul dernier et égalités ID : "+key)
		reading.descending = true
		check(names(Squad.ordered_players(source,reading,1)) == ["h","a","b","z","u"],"Numérique décroissant, inconnu toujours dernier : "+key)
		check(JSON.stringify(source) == before,"Source numérique intacte : "+key)
	var source: Array = []
	for pair in [["z","Zoé"],["u",null],["b","émile"],["a","Émile"]]:
		var player := person(pair[0]);player.name = pair[1];source.append(player)
	var reading := U.defaults();reading.sort = "Nom"
	check(names(Squad.ordered_players(source,reading,1)) == ["a","b","z","u"],"Texte accentué plié et égalités ID stables")
	reading.descending = true
	check(names(Squad.ordered_players(source,reading,1)) == ["z","a","b","u"],"Texte décroissant et inconnu dernier")
	source = [person("b"),person("a"),person("u")]
	source[0].status = "Titulaire";source[1].status = "Hors groupe";source[2].status = null
	reading.sort = "Statut";reading.descending = false
	check(names(Squad.ordered_players(source,reading,1)) == ["a","b","u"],"Statut trié comme texte affiché")
	reading.descending = true
	check(names(Squad.ordered_players(source,reading,1)) == ["b","a","u"],"Statut décroissant conserve les inconnus derniers")
	source[1].injury = 2
	check(Squad.sort_value(source[1],"Statut") == "blesse","Blessure utilise le statut effectivement affiché")
	source = [person("c"),person("a"),person("b"),person("u")]
	source[0].condition = 70;source[1].physicalLoad = 80;source[2].physicalLoad = 80
	reading.sort = "Motif";reading.descending = false
	check(names(Squad.ordered_players(source,reading,1)) == ["a","b","c","u"],"Motif de surveillance textuel, vide dernier")
	reading.descending = true
	check(names(Squad.ordered_players(source,reading,1)) == ["c","a","b","u"],"Motif décroissant et égalités stables")
func run() -> void:
	projections()
	write_report()
	quit(0 if failures.is_empty() else 1)
