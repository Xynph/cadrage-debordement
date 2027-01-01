extends SceneTree
## Tris, comparateurs et filtres sur la LETTRE AFFICHÉE du staff (décision du directeur, 04/12/2026) : jamais une valeur
## cachée (rating, potential, note de poste), et à lettre égale le NOM (donnée affichée), jamais l'identifiant ni un chiffre.
## Carrière Monde réelle en qualités « En fourchette » (la lettre affichée y diffère de la valeur cachée) et mission de
## recruteurs, préparée par tests/godot-tris-lettre.cjs, vrai moteur, vrai Godot.
const C = preload("res://ui/immersive08/components.gd")
const Notation = preload("res://ui/notation_staff.gd")
var Carte: Script = load("res://ui/carte_joueur_survol.gd")
var Roles: Script = load("res://ui/immersive08/fiche_roles.gd")
var Rapport: Script = load("res://ui/immersive08/rapport_recruteur.gd")
var Marche: Script = load("res://ui/immersive08/marche_entre_clubs.gd")
var Office: Script = load("res://ui/immersive08/office.gd")
var Recherche: Script = load("res://ui/immersive08/recherche_ciblee.gd")
var Comparaison: Script = load("res://ui/immersive08/recruitment_comparison.gd")
var AvantTerrain: Script = load("res://ui/immersive08/avant_match_terrain.gd")
var Socle: Script = load("res://ui/immersive08/academy_socle.gd")
var Onglets: Script = load("res://ui/immersive08/centre_onglets.gd")
var Visuel: Script = load("res://ui/immersive08/centre_visuel.gd")
var Youth: Script = load("res://ui/youth_development_view.gd")
var Plan: Script = load("res://ui/immersive08/planificateur.gd")
var app: Control
var echecs: Array[String] = []
var controles := 0
var sortie := OS.get_environment("CD_TRIS_OUTPUT")

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre(commande: String) -> void:
	await poser(2)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, commande + " : réponse du vrai moteur " + str(app.last_error))
	if app.timer: app.timer.stop()
	await poser(10)

func rang(p: Dictionary, champ: String, notre: bool) -> float:
	return Notation.rang_tri(p, champ, notre, app.model)

## Une liste est « sur la lettre affichée » quand chaque voisin respecte : rang décroissant, puis nom de famille (puis nom complet) croissant.
## `rangs` : rang de chaque ligne ; `noms` : nom affiché. Renvoie les premiers écarts.
func ecarts_ordre(rangs: Array, noms: Array) -> Array[String]:
	var ecarts: Array[String] = []
	for i in range(1, rangs.size()):
		if float(rangs[i]) > float(rangs[i - 1]): ecarts.append("%s (%s) après %s (%s)" % [noms[i], str(rangs[i]), noms[i - 1], str(rangs[i - 1])])
		elif float(rangs[i]) == float(rangs[i - 1]) and Notation.cle_nom(str(noms[i])) < Notation.cle_nom(str(noms[i - 1])): ecarts.append("à lettre égale %s avant %s" % [noms[i - 1], noms[i]])
	return ecarts

func verifier_ordre(titre: String, rangs: Array, noms: Array, minimum := 5) -> void:
	var e := ecarts_ordre(rangs, noms)
	verifier(rangs.size() >= minimum, "%s : au moins %d lignes à comparer (%d)" % [titre, minimum, rangs.size()])
	verifier(e.is_empty(), "%s : ordre = lettre affichée puis nom (%d écarts) : %s" % [titre, e.size(), " ; ".join(e.slice(0, 4))])
	print("TRIS_LETTRE %s : %d lignes, %d écarts" % [titre, rangs.size(), e.size()])

func page_effectif() -> Node:
	for n: Node in app.find_children("*", "", true, false):
		if n.has_method("_joueurs_ordonnes"): return n
	return null

# --- 1. Effectif : ordre par défaut et colonne Niveau -----------------------------------------------------------------
func effectif() -> void:
	# Écran « socle » de l'Effectif (derrière le réglage socle_effectif ; l'Effectif de série est squad_canvas.gd).
	app.set_meta("socle_effectif", true)
	app._navigate("Effectif")
	await poser(16)
	var page := page_effectif()
	verifier(page != null, "Effectif : page trouvée")
	if page == null: return
	var ordonnes: Array = page._joueurs_ordonnes()
	# Statut d'abord (titulaires, remplaçants, reste, blessés), puis lettre de Niveau, puis nom.
	var groupes: Dictionary = {}
	for j: Dictionary in ordonnes:
		var g := 3 if float(j.get("injury", 0)) > 0 else {"Titulaire": 0, "Remplaçant": 1}.get(str(j.get("status", "")), 2) as int
		if not groupes.has(g): groupes[g] = {"r": [], "n": []}
		groupes[g].r.append(rang(j, "rating", true))
		groupes[g].n.append(str(j.get("name", "")))
	for g: Variant in groupes.keys():
		verifier_ordre("Effectif, ordre par défaut (groupe %s)" % str(g), groupes[g].r, groupes[g].n, 2)
	# Colonne « Niveau et potentiel » triée par le tableau (décroissant).
	var tableau: Variant = page.get("tableau")
	verifier(tableau != null, "Effectif : tableau trouvé")
	if tableau == null: return
	tableau.tri_colonne = "niveau"
	tableau.tri_decroissant = true
	var tri: Array = tableau._ordonner((app.model.squad as Array).duplicate())
	var rangs: Array = []
	var noms: Array = []
	for j: Dictionary in tri:
		rangs.append(rang(j, "rating", true))
		noms.append(str(j.get("name", "")))
	verifier_ordre("Effectif, colonne Niveau décroissante", rangs, noms)
	tableau.tri_decroissant = false
	tri = tableau._ordonner((app.model.squad as Array).duplicate())
	rangs.clear()
	noms.clear()
	for j: Dictionary in tri:
		rangs.append(-rang(j, "rating", true))
		noms.append(str(j.get("name", "")))
	# Croissant : lettre croissante, nom croissant à lettre égale.
	verifier_ordre("Effectif, colonne Niveau croissante", rangs, noms)

# --- 2. Recherche ciblée : classement des pistes -----------------------------------------------------------------------
func recherche() -> void:
	# Plusieurs recherches (tous postes, un poste, un rôle) pour avoir beaucoup de pistes ; filtres les plus larges.
	var total := 0
	var ties_caches := 0
	var differe := 0
	var jeux: Array = [[-1, ""]]
	for poste in range(0, Recherche.Plan.POSTES.size()): jeux.append([poste, ""])
	# Un rôle précis au poste Centre (indice du Planificateur, jamais un numéro de maillot).
	for i in Recherche.Plan.POSTES.size():
		if 12 in (Recherche.Plan.POSTES[i].n as Array): jeux.append([i, "centre-perceur"])
	for jeu: Array in jeux:
		var e := {"poste": int(jeu[0]), "role": str(jeu[1]), "note_l": -1, "pot_l": -1, "age": 0, "indemnite": 4, "priorite": "standard", "recruteurs": []}
		var pistes: Array = Recherche.pistes(app, e)
		if pistes.size() < 2: continue
		total += pistes.size()
		var rangs: Array = []
		var noms: Array = []
		for q: Dictionary in pistes:
			var r_poste := Notation.rang_lettre(q.lettre)
			var r_role := Notation.rang_lettre(q.lettre_role)
			rangs.append(r_role * .6 + r_poste * .4 if r_role >= 0.0 else r_poste)
			noms.append(str(q.x.get("name", q.x.get("nom", ""))))
		var ecarts := ecarts_ordre(rangs, noms)
		verifier(ecarts.is_empty(), "Recherche ciblée (poste %d, rôle « %s »), %d pistes : ordre = lettre affichée puis nom (%d écarts) : %s" % [int(jeu[0]), str(jeu[1]), pistes.size(), ecarts.size(), " ; ".join(ecarts.slice(0, 3))])
		# Cas réel : l'ordre par lettre diffère de l'ordre par valeur cachée (même lettre, valeurs cachées différentes).
		var par_cache: Array = pistes.duplicate()
		par_cache.sort_custom(func(p: Dictionary, q: Dictionary): return (float(p.role) * .6 + float(p.note) * .4 if float(p.role) >= 0.0 else float(p.note)) > (float(q.role) * .6 + float(q.note) * .4 if float(q.role) >= 0.0 else float(q.note)))
		for k in pistes.size():
			if str(pistes[k].x.get("id", "")) != str(par_cache[k].x.get("id", "")): differe += 1; break
		for k in range(1, pistes.size()):
			if absf(float(rangs[k]) - float(rangs[k - 1])) < 0.0001 and absf(float(pistes[k].note) - float(pistes[k - 1].note)) > 0.0001: ties_caches += 1
	verifier(total >= 30, "Recherche ciblée : au moins 30 pistes comparées (%d)" % total)
	verifier(ties_caches >= 3, "Recherche ciblée : des pistes de même lettre aux valeurs cachées différentes (%d)" % ties_caches)
	verifier(differe >= 1, "Recherche ciblée : un cas où l'ordre par lettre diffère de l'ordre par valeur cachée (%d recherches)" % differe)
	print("TRIS_LETTRE Recherche ciblée : %d pistes, %d voisins de même lettre à valeurs cachées différentes, %d recherches à ordre différent" % [total, ties_caches, differe])

# --- 3. Fiche joueur : rôles classés sur la lettre du rôle ------------------------------------------------------------
func roles() -> void:
	var vus := 0
	var ecarts: Array[String] = []
	for p: Dictionary in app.model.squad:
		var liste: Array = Roles.roles_joueur(p, {}, app.model)
		if liste.size() < 2: continue
		vus += 1
		for i in range(1, liste.size()):
			var a: Dictionary = liste[i - 1]
			var b: Dictionary = liste[i]
			if float(b.note) > float(a.note): ecarts.append("%s : rôle %s avant %s" % [p.name, str(a.role[0]), str(b.role[0])])
			elif float(b.note) == float(a.note) and bool(b.get("sien", false)) and not bool(a.get("sien", false)): ecarts.append("%s : son rôle après un autre à lettre égale" % p.name)
			elif float(b.note) == float(a.note) and bool(a.get("sien", false)) == bool(b.get("sien", false)) and int(b.get("rang", 0)) < int(a.get("rang", 0)): ecarts.append("%s : ordre des postes cassé à lettre égale" % p.name)
			# La note de la liste est la lettre MONTRÉE du rôle.
			var l := Notation.lettre_role(app.model, p, str(a.role[0]), int(a.numero), true)
			if absf(float(a.note) - Notation.rang_lettre(l)) > 0.001: ecarts.append("%s : rôle %s classé sur %s au lieu de la lettre %s" % [p.name, str(a.role[0]), str(a.note), Notation.texte_note(l)])
	verifier(vus >= 10, "Rôles : au moins 10 joueurs à plusieurs rôles (%d)" % vus)
	verifier(ecarts.is_empty(), "Rôles : classés sur la lettre du rôle, son rôle puis l'ordre des postes à égalité (%d écarts) : %s" % [ecarts.size(), " ; ".join(ecarts.slice(0, 4))])

# --- 4. Rapport recruteur : piste proposée par défaut -----------------------------------------------------------------
func rapport() -> void:
	var marche: Array = app.model.get("market", [])
	var besoins: Array = app.model.get("decisions", {}).get("recruitment", {}).get("needs", [])
	var poste_besoin := str(besoins[0].get("pos", "")) if not besoins.is_empty() and besoins[0] is Dictionary else ""
	var liste: Array = marche.filter(func(p: Variant): return p is Dictionary and not poste_besoin.is_empty() and str(p.get("pos", "")).begins_with(poste_besoin.substr(0, 5)))
	if liste.is_empty(): liste = marche
	var meilleur: Dictionary = {}
	var m_stade := -1
	var m_rang := -1.0
	for p: Dictionary in liste:
		var stade := {"deep": 2, "observed": 1}.get(str(p.get("knowledge", {}).get("stage", "")) if p.get("knowledge") is Dictionary else "", 0) as int
		var numero: int = Rapport._poste(p)
		var r := Notation.rang_lettre(Notation.lettre_poste(app.model, p, numero, false))
		if stade > m_stade or (stade == m_stade and Notation.avant_lettre(r, m_rang, p, meilleur)):
			meilleur = p
			m_stade = stade
			m_rang = r
	var obtenu: Dictionary = Rapport.piste(app, "")
	verifier(liste.size() >= 5, "Rapport : au moins 5 pistes sur le marché (%d)" % liste.size())
	verifier(str(obtenu.get("id", "")) == str(meilleur.get("id", "?")), "Rapport : piste par défaut = meilleur stade, puis lettre au poste, puis nom (attendu %s, obtenu %s)" % [str(meilleur.get("name", "")), str(obtenu.get("name", ""))])

# --- 5. Marché entre clubs : tri sur la colonne Niv. -------------------------------------------------------------------
func marche_clubs() -> void:
	var e: Dictionary = Marche.etat(app)
	e.tri = "niveau"
	e.desc = true
	e.limite = 100000
	var liste: Array = Marche.liste(app)
	var rangs: Array = []
	var noms: Array = []
	for p: Dictionary in liste:
		var texte: String = Marche._niveau(app, p)
		rangs.append(float(Notation.LETTRES.find(texte)))
		noms.append(str(p.get("name", "")))
	verifier_ordre("Marché entre clubs, colonne Niv. décroissante", rangs, noms, 20)
	e.desc = false
	liste = Marche.liste(app)
	rangs.clear()
	noms.clear()
	for p: Dictionary in liste:
		rangs.append(-float(Notation.LETTRES.find(Marche._niveau(app, p))))
		noms.append(str(p.get("name", "")))
	verifier_ordre("Marché entre clubs, colonne Niv. croissante", rangs, noms, 20)

# --- 6. Bureau : piste mise en avant -----------------------------------------------------------------------------------
func bureau() -> void:
	var market: Array = app.model.get("market", [])
	var besoins: Array = app.model.get("decisions", {}).get("recruitment", {}).get("needs", [])
	var besoin: Dictionary = besoins[0] if not besoins.is_empty() else {}
	var position := str(besoin.get("pos", "")).strip_edges()
	var candidats: Array = market.filter(func(p: Dictionary): return not str(p.get("id", "")).is_empty() and (position.is_empty() or p.get("pos") == position))
	var attendu: Dictionary = {}
	var a_rang := -2.0
	var a_dispo := false
	for p: Dictionary in candidats:
		var dispo: bool = p.get("available", false)
		var r := rang(p, "rating", false)
		var avant := attendu.is_empty() or (dispo and not a_dispo) or (dispo == a_dispo and Notation.avant_lettre(r, a_rang, p, attendu))
		if avant:
			attendu = p
			a_rang = r
			a_dispo = dispo
	var obtenu: Dictionary = Office.recruitment_spotlight(app.model).player
	verifier(candidats.size() >= 3, "Bureau : au moins 3 pistes au poste suivi (%d)" % candidats.size())
	verifier(str(obtenu.get("id", "")) == str(attendu.get("id", "?")), "Bureau : piste mise en avant = disponible, meilleure lettre, puis nom (attendu %s, obtenu %s)" % [str(attendu.get("name", "")), str(obtenu.get("name", ""))])

# --- 7. Carte joueur : postes ----------------------------------------------------------------
func postes_et_fleche(joueur: String) -> void:
	var vus := 0
	var ecarts: Array[String] = []
	for p: Dictionary in app.model.squad:
		var groupes: Array = Carte.postes_tries(p, app.model)
		if groupes.is_empty(): continue
		vus += 1
		var cles := {}
		for i in groupes.size():
			var g: Dictionary = groupes[i]
			var l: Dictionary = Notation.lettre_poste(app.model, p, int(g.numeros[0]), true)
			if absf(float(g.note) - Notation.rang_lettre(l)) > 0.001: ecarts.append("%s : postes %s classés sur %s, lettre montrée %s" % [p.name, str(g.numeros), str(g.note), Notation.texte_note(l)])
			var cle := "%s|%d|%s" % [g.poste, int(g.niveau), str(g.note)]
			if cles.has(cle): ecarts.append("%s : le groupe %s existe deux fois (même poste, familiarité et lettre)" % [p.name, cle])
			cles[cle] = true
			if i > 0:
				var h: Dictionary = groupes[i - 1]
				if int(g.niveau) > int(h.niveau) or (int(g.niveau) == int(h.niveau) and float(g.note) > float(h.note)): ecarts.append("%s : ordre des postes cassé" % p.name)
	verifier(vus >= 10, "Postes : au moins 10 joueurs à classer (%d)" % vus)
	verifier(ecarts.is_empty(), "Postes de la carte joueur : familiarité puis LETTRE du poste (%d écarts) : %s" % [ecarts.size(), " ; ".join(ecarts.slice(0, 4))])
	# Flèche de progression de la saison : d'après les lettres. Un joueur dont la lettre ne bouge pas avec -1 de valeur
	# cachée n'a aucune flèche ; avec -30, une flèche ▲.
	var cible: Dictionary = {}
	for p: Dictionary in app.model.squad:
		if Notation.sens_depuis(app.model, p, float(p.rating) - 1.0, true) == "=": cible = p; break
	verifier(not cible.is_empty(), "Flèche : un joueur dont la lettre reste la même à -1 de valeur cachée")
	if cible.is_empty(): return
	var pros: Array = app.model.decisions.development.professionals
	var entree := {"id": str(cible.id), "development": {"seasonStart": float(cible.rating) - 1.0}}
	pros.append(entree)
	var ancre := app.root_content.find_child("TacticsPitch", true, false) as Control
	if ancre == null: ancre = app.root_content
	for essai: Array in [[1.0, false], [30.0, true]]:
		entree.development.seasonStart = float(cible.rating) - float(essai[0])
		var carte: Control = Carte.montrer(app, str(cible.id), "squad", ancre)
		await poser(4)
		var fleche: Node = carte.find_child("CarteJoueurProgression", true, false) if carte != null else null
		verifier((fleche != null) == bool(essai[1]), "Flèche ▲▼ de la carte joueur : %s pour un départ à -%d de valeur cachée (lettre %s)" % ["présente" if fleche != null else "absente", int(essai[0]), Notation.texte_note(Notation.lettre_niveau(app.model, cible, true))])
		Carte.cacher(app)
		await poser(2)
	pros.erase(entree)

# --- 8. Comparaison de recrutement, avant-match, Formation, Centre ----------------------------------------------------
func divers() -> void:
	var squad: Array = app.model.squad
	var ids: Array = squad.map(func(p: Dictionary): return str(p.id))
	var parpos: Dictionary = {}
	for p: Dictionary in squad: parpos[str(p.get("pos", ""))] = parpos.get(str(p.get("pos", "")), []) + [p]
	var essais := 0
	for pos: String in parpos:
		var groupe: Array = parpos[pos]
		if groupe.size() < 3: continue
		var gauche: Dictionary = groupe[0]
		var attendu: Dictionary = {}
		var a_rang := -2.0
		for p: Dictionary in groupe:
			if p.id == gauche.id: continue
			var r := rang(p, "rating", true)
			if attendu.is_empty() or Notation.avant_lettre(r, a_rang, p, attendu):
				attendu = p
				a_rang = r
		var choix: Dictionary = Comparaison.second_choice(squad, str(gauche.id), ids)
		essais += 1
		verifier(int(choix.tier) == 0 and str(choix.id) == str(attendu.id), "Comparaison : second choix au poste %s = meilleure lettre puis nom (attendu %s, obtenu %s)" % [pos, str(attendu.name), choix.id])
	verifier(essais >= 3, "Comparaison : au moins 3 postes testés (%d)" % essais)
	# Avant-match : meilleur remplaçant d'après la lettre montrée de l'adversaire.
	var ecarts_av: Array[String] = []
	for p: Dictionary in squad.slice(0, 20):
		if absf(float(AvantTerrain._niveau(p)) - rang(p, "rating", false)) > 0.001: ecarts_av.append(str(p.name))
	verifier(ecarts_av.is_empty(), "Avant-match : le niveau comparé est la lettre montrée (%d écarts) : %s" % [ecarts_av.size(), ", ".join(ecarts_av.slice(0, 4))])
	# Formation : « pépite » = lettre de potentiel montrée au seuil d'un potentiel de 85 sur l'échelle de l'effectif.
	var vue: Control = Socle.new()
	vue.app = app
	var seuil := float(Notation.indice(85.0, Notation.reference_effectif(app.model)))
	var differents := 0
	var par_lettre_vrai := 0
	var verdicts_vrais := 0
	var echantillon: Array = []
	var faux: Array[String] = []
	for k in 120:
		var clone: Dictionary = (squad[k % squad.size()] as Dictionary).duplicate(true)
		clone["id"] = "tris-pepite-%d" % k
		clone["potential"] = 70.0 + float(k % 30)
		clone["potentialRange"] = {"min": float(clone.potential) - 2.0, "max": float(clone.potential) + 2.0}
		var par_lettre: bool = rang(clone, "potential", true) >= seuil
		var cache: bool = float(clone.potential) >= 85.0
		if par_lettre != cache: differents += 1
		if par_lettre: par_lettre_vrai += 1
		if k % 10 == 0: echantillon.append("%s:%s" % [str(clone.potential), str(rang(clone, "potential", true))])
		if bool(vue._pepite(clone)): verdicts_vrais += 1
		if vue._pepite(clone) != par_lettre: faux.append("%s (potentiel caché %s)" % [clone.id, str(clone.potential)])
	verifier(differents > 0, "Pépite : des cas où la lettre montrée et la valeur cachée ne donnent pas le même verdict (%d)" % differents)
	verifier(par_lettre_vrai >= 10 and par_lettre_vrai <= 110, "Pépite : des pépites et des non-pépites parmi les 120 clones (%d pépites par la lettre, %d verdicts de la vue ; seuil %s, rangs %s)" % [par_lettre_vrai, verdicts_vrais, str(seuil), str(echantillon)])
	verifier(faux.is_empty(), "Pépite : décidée par la lettre de potentiel montrée (%d écarts) : %s" % [faux.size(), ", ".join(faux.slice(0, 4))])
	vue.free()
	# Centre : tri sur le potentiel montré, déterministe quel que soit l'ordre d'entrée.
	var generateur := RandomNumberGenerator.new()
	generateur.seed = 4
	var reference: Array = []
	var instable := 0
	for essai in 6:
		var copie: Array = squad.duplicate()
		for i in range(copie.size() - 1, 0, -1):
			var j := generateur.randi_range(0, i)
			var t: Variant = copie[i]; copie[i] = copie[j]; copie[j] = t
		copie.sort_custom(Onglets._par_potentiel)
		var noms: Array = copie.map(func(p: Dictionary): return str(p.id))
		if reference.is_empty(): reference = noms
		elif noms != reference: instable += 1
	verifier(instable == 0, "Centre : liste triée sur le potentiel identique quel que soit l'ordre d'entrée (%d ordres différents)" % instable)
	var rangs: Array = []
	var noms_c: Array = []
	var triee: Array = squad.duplicate()
	triee.sort_custom(Onglets._par_potentiel)
	for p: Dictionary in triee:
		rangs.append(Visuel.valeur(p, "potential"))
		noms_c.append(str(p.get("name", "")))
	verifier_ordre("Centre, potentiel montré puis nom", rangs, noms_c)
	# Formation, plan d'un jeune : ▲▼ d'après les lettres (départ de référence).
	var jeunes: Variant = Youth.new()
	jeunes.app = app
	verifier(jeunes.has_method("_sens_niveau"), "Formation : le sens ▲▼ du plan d'un jeune se lit sur les lettres")
	if jeunes.has_method("_sens_niveau"):
		var p: Dictionary = squad[0]
		verifier(jeunes._sens_niveau(p, {"rating": float(p.rating) - 30.0}) == "▲" and jeunes._sens_niveau(p, {"rating": float(p.rating) + 30.0}) == "▼", "Formation : ▲ pour une lettre qui monte, ▼ pour une qui descend")
		var meme: Dictionary = {}
		for q: Dictionary in squad:
			if Notation.sens_depuis(app.model, q, float(q.rating) - 1.0, true) == "=": meme = q; break
		verifier(not meme.is_empty() and jeunes._sens_niveau(meme, {"rating": float(meme.rating) - 1.0}) == "=", "Formation : « = » quand la lettre n'a pas bougé malgré une valeur cachée plus haute")
	jeunes.free()

# --- 9. Recrutement : couleur de la cellule Niveau = couleur de la lettre affichée -------------------------------------
## Formation (liste par potentiel montré) et Planificateur (ordre par poste) : à lettre égale, le NOM, jamais l'identifiant.
func departages_formation_plan() -> void:
	var liste: Array = (app.model.squad as Array).duplicate()
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Socle._potential_before(a, b))
	var rangs: Array = liste.map(func(p: Dictionary) -> float: return rang(p, "potential", true))
	var noms: Array = liste.map(func(p: Dictionary) -> String: return str(p.name))
	var egalites := 0
	for i in range(1, rangs.size()): if float(rangs[i]) == float(rangs[i - 1]): egalites += 1
	verifier(egalites >= 3, "Formation : au moins 3 égalités de lettre de potentiel à départager (%d)" % egalites)
	verifier_ordre("Formation, potentiel montré puis nom", rangs, noms)
	var proj: Dictionary = Plan.projection(app.model, 0)
	var comparees := 0
	var ecarts: Array[String] = []
	for o: Dictionary in Plan.ordres(proj):
		var items: Array = o.liste
		for i in range(1, items.size()):
			var a: Dictionary = items[i - 1]
			var b: Dictionary = items[i]
			if float(a.rang) != float(b.rang) or int(a.niveau) != int(b.niveau): continue
			comparees += 1
			if Notation.cle_nom(a.e.p) > Notation.cle_nom(b.e.p): ecarts.append("%s avant %s" % [str(a.e.p.get("name", "")), str(b.e.p.get("name", ""))])
	verifier(comparees >= 3, "Planificateur : au moins 3 égalités (lettre et familiarité) à départager (%d)" % comparees)
	verifier(ecarts.is_empty(), "Planificateur : à lettre et familiarité égales, ordre du nom (%d écarts) : %s" % [ecarts.size(), " ; ".join(ecarts.slice(0, 4))])
	print("TRIS_LETTRE Planificateur : %d égalités comparées, %d écarts" % [comparees, ecarts.size()])

func recrutement_couleur() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement")
	await poser(24)
	# L'écran arrive filtré sur le premier besoin (des jeunes inconnus, « ? ») : « Tout le marché », comme le bouton du même nom.
	var etat: Dictionary = app.management_ui.market
	etat.immersive_tab = 1
	etat.position = "Tous"
	etat.position_libre = true
	etat.observation = "Toutes"
	# Jamais observées, les pistes ont un Niveau « ? » : le staff en observe 16 (fourchette de 9) et leur en donne un, de E à S+.
	var marche: Array = app.model.get("market", [])
	for i in mini(16, marche.size()):
		if marche[i] is Dictionary:
			(marche[i] as Dictionary)["knowledge"] = {"owned": false, "stage": "observed", "qualitesLargeur": 9}
			(marche[i] as Dictionary)["niveauCalcule"] = {"niveau": 40.0 + i * 3.6}
	app._render(false)
	await poser(30)
	var lignes: Array = app.root_content.find_children("MarketPlayer_*", "Button", true, false)
	var vus := 0
	var trouves := 0
	var textes: Array[String] = []
	var faux: Array[String] = []
	for ligne: Node in lignes:
		var id := str(ligne.get_meta("player_id", ""))
		var joueur: Dictionary = {}
		for p: Variant in app.model.get("market", []):
			if p is Dictionary and str(p.get("id", "")) == id: joueur = p
		if textes.size() < 6: textes.append("%s|%s|%s" % [id, str(ligne.name), ",".join(ligne.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Node) -> String: return (n as Label).text).slice(0, 6))])
		if joueur.is_empty(): continue
		trouves += 1
		var l: Dictionary = Notation.lettre_champ(joueur, "rating", load("res://ui/player_knowledge_text.gd").owned(joueur))
		if int(l.bas) < 0: continue
		for enfant: Node in ligne.get_children():
			if enfant is Label and (enfant as Label).text in Notation.LETTRES:
				vus += 1
				var attendu: Color = Notation.couleur(int(l.bas)).lightened(.15)
				var obtenu: Color = (enfant as Label).get_theme_color("font_color")
				if not attendu.is_equal_approx(obtenu): faux.append("%s : lettre %s en %s au lieu de %s" % [str(joueur.get("name", "")), (enfant as Label).text, obtenu.to_html(false), attendu.to_html(false)])
				break
	verifier(vus >= 8, "Recrutement : au moins 8 cellules Niveau lues (%d ; %d lignes, %d joueurs trouvés ; %s)" % [vus, lignes.size(), trouves, str(textes)])
	verifier(faux.is_empty(), "Recrutement : la cellule Niveau a la couleur de sa lettre (%d écarts) : %s" % [faux.size(), " ; ".join(faux.slice(0, 3))])
	print("TRIS_LETTRE Recrutement, couleur du Niveau : %d cellules, %d écarts" % [vus, faux.size()])

# --- 10. Effectif de série : colonnes Niveau et Potentiel, départage par le nom -----------------------------------------
func effectif_serie() -> void:
	var Squad: Script = load("res://ui/immersive08/squad_canvas.gd")
	var U: Script = load("res://ui/management_state.gd")
	for cle: String in ["Niveau", "Potentiel"]:
		var champ := "rating" if cle == "Niveau" else "potential"
		for desc in [true, false]:
			var lecture: Dictionary = U.defaults()
			lecture.sort = cle
			lecture.descending = desc
			var liste: Array = Squad.ordered_players((app.model.squad as Array).duplicate(), lecture, int(app.model.get("meta", {}).get("season", 1)))
			var rangs: Array = []
			var noms: Array = []
			for j: Dictionary in liste:
				rangs.append(rang(j, champ, true) * (1.0 if desc else -1.0))
				noms.append(str(j.get("name", "")))
			verifier_ordre("Effectif de série, colonne %s %s" % [cle, "décroissante" if desc else "croissante"], rangs, noms)

func capture(nom: String, v: Vector2i) -> void:
	await poser(12)
	await RenderingServer.frame_post_draw
	var chemin := sortie.path_join("%s-%dx%d.png" % [nom, v.x, v.y])
	root.get_texture().get_image().save_png(chemin)
	print("TRIS_LETTRE_CAPTURE ", chemin)

func captures(joueur: String) -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = v
		DisplayServer.window_set_size(v)
		await poser(12)
		app._navigate("Effectif")
		var page := page_effectif()
		if page != null and page.get("tableau") != null:
			page.tableau.tri_colonne = "niveau"
			page.tableau.tri_decroissant = true
			page.tableau.definir_lignes(page._joueurs_ordonnes())
		await capture("effectif-tri-niveau", v)
		app.navigation_controller.open_entity({"kind": "player", "id": joueur})
		await capture("fiche-joueur-roles-postes", v)
		load("res://ui/immersive08/recherche_ciblee.gd").demander(app, "Centre")
		# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
		app.management_ui.market.immersive_tab = 0
		app._navigate("Recrutement")
		await poser(24)
		await capture("recrutement-recherche-ciblee", v)
		app._navigate("Formation", false)
		await poser(16)
		await capture("formation", v)
		# Carte joueur au survol, avec sa flèche ▲ de progression de la saison (lettres).
		app._navigate("Tactique", false)
		await poser(16)
		var ancre := app.root_content.find_child("TacticsPitch", true, false) as Control
		var pros: Array = app.model.decisions.development.professionals
		var entree := {"id": joueur, "development": {"seasonStart": float(app.model.squad[0].rating) - 30.0}}
		pros.append(entree)
		Carte.montrer(app, joueur, "squad", ancre if ancre != null else app.root_content)
		await capture("carte-joueur-fleche", v)
		Carte.cacher(app)
		pros.erase(entree)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre("ouverture")
	if is_instance_valid(app.coach): app.coach.close()
	var joueur := str((app.model.squad as Array)[0].id)
	# La lettre affichée doit différer de la valeur cachée (sinon ce test ne prouverait rien).
	var rangs_cache := {}
	for p: Dictionary in app.model.squad: rangs_cache[int(float(p.rating))] = rang(p, "rating", true)
	await effectif()
	recherche()
	roles()
	rapport()
	marche_clubs()
	bureau()
	await postes_et_fleche(joueur)
	divers()
	departages_formation_plan()
	await recrutement_couleur()
	effectif_serie()
	if sortie != "" and DisplayServer.get_name() != "headless": await captures(joueur)
	print("TRIS_LETTRE_RAPPORT ", JSON.stringify({"controles": controles, "echecs": echecs}))
	quit(0 if echecs.is_empty() else 1)
