extends "res://ui/contextual/apres_match_bandeau.gd"
## Après-match (apres_match.gd), morceau : colonne de droite, haut : notes (3 meilleurs, 3 moins bons, lien vers les 23
## notes), chantier de Gabi en une puce et leviers du « pourquoi » du moteur sans statistique ; sous-page « le match en
## détail » (statistiques, notes de ton XV, journal) ; relevé de touche et créneau d'atelier.
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← bilan ← classement ← apres_match.gd.

const AgendaTouche = preload("res://ui/immersive08/calendar_agenda.gd")

## Cibles déjà posées par un bouton de l'écran (un levier du « pourquoi » n'est pas répété chez Gabi).
var _cibles_posees: Array = []

## Écran et libellé du lien d'un levier : la section où l'on agit (composition, consignes du plan de jeu, entraînement
## de la discipline, condition dans l'effectif, préparation), sinon la route du moteur. {} sans destination.
static func cible_levier(raison: Dictionary) -> Dictionary:
	match str(raison.get("levier", "")):
		"composition": return {"cible": {"kind": "menu", "route": "Composition"}, "libelle": "Composition"}
		"tactique": return {"cible": {"kind": "menu", "route": "Plan de jeu"}, "libelle": "Consignes"}
		"discipline": return {"cible": {"kind": "training", "id": "team"}, "libelle": "Entraînement"}
		"condition": return {"cible": {"kind": "menu", "route": "Effectif"}, "libelle": "Condition"}
		"preparation": return {"cible": {"kind": "menu", "route": "Préparation"}, "libelle": "Préparer la semaine"}
	var route := str(raison.get("route", ""))
	if route.is_empty(): return {}
	return {"cible": {"kind": "menu", "route": route}, "libelle": str(raison.get("action", route))}

func _raisons() -> Array:
	var bloc: Variant = _direct().get("pourquoi")
	return bloc.get("raisons", []) if bloc is Dictionary and bloc.get("raisons") is Array else []

## Lignes de statistiques comparées : celles du direct montré (feuille du match comprise), sinon celles du moteur.
func _lignes_stats() -> Array:
	var montrees: Variant = _direct().get("statsRows")
	if montrees is Array and not (montrees as Array).is_empty(): return montrees
	var brutes: Variant = _live().get("statsRows")
	return brutes if brutes is Array else []

## Le relevé strict existe seulement sur les rencontres du manager enregistrées avec le compteur de lancers.
static func releve_touche(stats: Variant) -> Dictionary:
	if not stats is Dictionary: return {}
	var lancers: Variant = stats.get("lineoutThrows")
	var gardes: Variant = stats.get("lineoutsWon")
	if not (lancers is float or lancers is int) or not (gardes is float or gardes is int): return {}
	if lancers < gardes or gardes < 0 or int(lancers) != lancers or int(gardes) != gardes: return {}
	return {"lancers": int(lancers), "gardes": int(gardes)}

func bilan_touche() -> Dictionary:
	if str(model.get("meta", {}).get("mode", "")) != "world" or not bool(_live().get("finished", false)): return {}
	var resultats: Variant = _live().get("stats")
	var paire: Variant = _live().get("pair")
	if not resultats is Array or resultats.size() != 2 or not paire is Array or paire.size() != 2: return {}
	var camp: int = paire.find(model.club.get("id")) if model.get("club") is Dictionary else -1
	if camp < 0: return {}
	var actuel := releve_touche(resultats[camp])
	var date := str(_fixture().get("date", ""))
	var planning: Dictionary = model.get("calendarPlanning", {})
	var seances: Array = planning.get("sessions", [])
	var historique: Array = model.get("clubLife", {}).get("performanceAnalysis", {}).get("matches", [])
	var bilan := {"actuel": actuel}
	var atelier := ""
	var a_venir := false
	for s: Dictionary in seances:
		if str(s.get("label", "")) != "Atelier touche": continue
		var jour := str(s.get("date", ""))
		if date.length() != 10 or jour.length() != 10: continue
		if jour >= date:
			if not a_venir or jour < atelier: atelier = jour
			a_venir = true
		elif not a_venir and jour > atelier:
			atelier = jour
	var matchs := 0
	var mesures := 0
	var lancers := 0
	var gardes := 0
	if not atelier.is_empty() and not a_venir:
		for r: Dictionary in historique:
			var jour := str(r.get("date", ""))
			if jour.length() != 10 or jour <= atelier or jour >= date: continue
			matchs += 1
			var compte := releve_touche(r.get("stats"))
			if compte.is_empty(): continue
			mesures += 1
			lancers += int(compte.lancers)
			gardes += int(compte.gardes)
		if matchs < 3:
			bilan.merge({"atelier": atelier, "matchs": matchs + 1, "mesures": mesures + (0 if actuel.is_empty() else 1),
				"lancers": lancers + int(actuel.get("lancers", 0)), "gardes": gardes + int(actuel.get("gardes", 0))})
	elif a_venir:
		bilan.merge({"atelier": atelier, "prevu": true})
	if bilan.has("atelier") or int(actuel.get("lancers", 0)) == 0: return bilan
	var taux := float(actuel.gardes) / int(actuel.lancers)
	if taux >= 0.7: return bilan
	# Même seuil ponctuel que le compte rendu. À faible volume, demander le recul des analyses (3 matchs, 10 lancers, 55 %).
	if int(actuel.lancers) < 5:
		var recul := {"matchs": 1, "lancers": int(actuel.lancers), "gardes": int(actuel.gardes)}
		for r: Dictionary in historique:
			if str(r.get("date", "")) >= date or recul.matchs >= 3: continue
			var compte := releve_touche(r.get("stats"))
			if compte.is_empty() or int(compte.lancers) == 0: continue
			recul.matchs += 1
			recul.lancers += int(compte.lancers)
			recul.gardes += int(compte.gardes)
		if recul.matchs < 3 or recul.lancers < 10 or float(recul.gardes) / recul.lancers > 0.55: return bilan
	var cible := _creneau_touche(planning, date)
	if not cible.is_empty(): bilan["cible"] = cible
	return bilan

func _creneau_touche(planning: Dictionary, date: String) -> Dictionary:
	var prochain: Dictionary = {}
	for f: Dictionary in planning.get("fixtures", model.get("calendar", [])):
		var jour := str(f.get("date", ""))
		if bool(f.get("played", false)) or jour.length() != 10 or jour <= date: continue
		if prochain.is_empty() or jour < str(prochain.date): prochain = f
	if prochain.is_empty(): return {}
	var aujourd_hui := str(planning.get("today", ""))
	var limite: String = date if date > aujourd_hui else aujourd_hui
	var semaine: Array = AgendaTouche.week(aujourd_hui)
	var entraine := bool(model.get("meta", {}).get("trained", false))
	var secours: Dictionary = {}
	for s: Dictionary in planning.get("sessions", []):
		var jour := str(s.get("date", ""))
		var kind := str(s.get("kind", ""))
		if s.get("fixtureId") != prochain.get("id") or not kind in ["team", "skills", "tactics"] or jour <= limite or jour >= str(prochain.date): continue
		if bool(s.get("swapped", false)) or (entraine and jour in semaine): continue
		var cible := {"kind": "training", "id": "team", "atelier_touche": {"date": jour, "id": str(s.get("id", ""))}}
		if kind == "team": return cible
		if secours.is_empty(): secours = cible
	return secours

## Infobulle du bouton « Atelier touche » : le relevé de nos lancers et le suivi de l'atelier, en chiffres.
func info_touche(bilan: Dictionary) -> String:
	if bilan.is_empty(): return ""
	var compte: Dictionary = bilan.get("actuel", {})
	var lignes: Array[String] = []
	if compte.is_empty(): lignes.append("Touche · données de lancer indisponibles")
	elif int(compte.lancers) == 0: lignes.append("Touche · aucun lancer joué par notre équipe")
	else: lignes.append("Touche · %d/%d ballons conservés sur nos lancers" % [compte.gardes, compte.lancers])
	if bilan.has("atelier"):
		var date := str(bilan.atelier)
		var ligne := "Atelier touche · %s/%s/%s" % [date.substr(8), date.substr(5, 2), date.substr(0, 4)]
		if not bool(bilan.get("prevu", false)):
			ligne += " · depuis : %d/%d matchs renseignés" % [bilan.mesures, bilan.matchs]
			if bilan.lancers > 0: ligne += ", %d/%d ballons conservés" % [bilan.gardes, bilan.lancers]
		lignes.append(ligne)
	return "\n".join(PackedStringArray(lignes))

## Mot écrit d'une marque : « ESSAI », « ESSAI TRANSFORMÉ », « ESSAI DE PÉNALITÉ », « PÉNALITÉ », « DROP » (moteur : `nature`).
## `court` (petites hauteurs) : « ESSAI TR. », « ESSAI PÉN. », « PÉN. ».
static func nature_marque(m: Dictionary, court: bool = false) -> String:
	match str(m.get("nature", "")):
		"essai": return "ESSAI"
		"essai-transforme": return "ESSAI TR." if court else "ESSAI TRANSFORMÉ"
		"essai-penalite": return "ESSAI PÉN." if court else "ESSAI DE PÉNALITÉ"
		"penalite": return "PÉN." if court else "PÉNALITÉ"
		"drop": return "DROP"
	return "ESSAI" if str(m.get("kind", "")) == "try" else "PÉNALITÉ OU DROP"

func _phrase_barrage(maintien: bool, gagne: bool) -> String:
	if maintien:
		return "On a tenu. On reste dans la division." if gagne else "On perd le barrage. On descend."
	return "On monte. Le groupe l’a mérité !" if gagne else "La montée nous échappe."

func _phrase_gabi_phase() -> String:
	var rencontre := _fixture()
	var gagne := issue() == "victoire"
	match str(rencontre.get("phase", "")):
		"barrage", "r16", "quarter", "elimination", "semi":
			return "On passe au tour suivant." if gagne else "On sort de la course au titre."
		"final":
			return "On l’a fait. Le titre est à nous !" if gagne else "Le titre nous échappe. Ça fait mal."
		"third-place":
			return "On finit troisièmes." if gagne else "La troisième place nous échappe."
		"access":
			var ligue := str(model.get("meta", {}).get("leagueId", ""))
			var competition := str(rencontre.get("competitionId", ""))
			return _phrase_barrage(ligue == ("elite" if competition == "access" else "accession"), gagne)
		"promotion":
			if int(rencontre.get("round", 0)) == 0: return "On a encore le retour à jouer."
			var vainqueur: Variant = _live().get("promotionWinner")
			var paire: Array = _live().get("pair", [])
			if paire.size() == 2 and vainqueur in paire:
				return _phrase_barrage(str(model.get("meta", {}).get("leagueId", "")) == "jlo-d1", vainqueur == paire[_camp()])
			return "Le barrage est terminé."
	return ""

## Gabi tire le verdict de la phase, ou les enseignements d'un match de championnat (phrase entière, en infobulle).
func phrase_gabi() -> String:
	var verdict := _phrase_gabi_phase()
	if not verdict.is_empty(): return verdict
	var negatif := {}
	var positif := {}
	for r: Variant in _raisons():
		if not r is Dictionary or str(r.get("levier", "")) == "rapport": continue
		if str(r.get("sens", "")) == "negatif" and negatif.is_empty(): negatif = r
		if str(r.get("sens", "")) != "negatif" and positif.is_empty(): positif = r
	var morceaux: Array[String] = []
	var homme: Variant = _direct().get("hommeDuMatch")
	if homme is Dictionary and int(homme.get("camp", -1)) == _camp() and not str(homme.get("nom", "")).is_empty():
		var chiffres: Array[String] = []
		if int(homme.get("essais", 0)) > 0: chiffres.append("%d essai%s" % [int(homme.essais), "s" if int(homme.essais) > 1 else ""])
		var plaquages := int(homme.get("plaquages", 0))
		if plaquages > 0: chiffres.append("%d plaquage%s" % [plaquages, "s" if plaquages > 1 else ""])
		if int(homme.get("metres", 0)) > 0: chiffres.append("%d m gagnés" % int(homme.metres))
		morceaux.append("%s a fait le match%s." % [str(homme.nom), (" : " + ", ".join(PackedStringArray(chiffres))) if not chiffres.is_empty() else ""])
	var levier_neg := str(negatif.get("levierLabel", "")).to_lower()
	var levier_pos := str(positif.get("levierLabel", "")).to_lower()
	match issue():
		"victoire":
			if not levier_neg.is_empty(): morceaux.append("On a gagné malgré la %s : c’est le chantier de la semaine." % levier_neg)
			elif not levier_pos.is_empty(): morceaux.append("Garde ce qui a marché : la %s." % levier_pos)
		"defaite":
			if not levier_neg.is_empty(): morceaux.append("Pas de panique : le chantier de la semaine, c’est la %s." % levier_neg)
			elif not levier_pos.is_empty(): morceaux.append("On a perdu, mais la %s a tenu : on repart de là." % levier_pos)
		_:
			if not levier_neg.is_empty(): morceaux.append("Un nul qui se joue à la %s : on la travaille cette semaine." % levier_neg)
			elif not levier_pos.is_empty(): morceaux.append("Un nul, mais la %s a tenu : on garde cette base." % levier_pos)
	if morceaux.is_empty(): morceaux.append("Rien d’alarmant dans les chiffres : on garde cette base pour la semaine.")
	return " ".join(PackedStringArray(morceaux))

## Chantier de Gabi en une puce : le verdict d'une phase finale, sinon le levier à corriger, sinon celui à garder.
func puce_gabi() -> String:
	var verdict := _phrase_gabi_phase()
	if not verdict.is_empty(): return verdict
	var garder := ""
	for r: Variant in _raisons():
		if not r is Dictionary or str(r.get("levierLabel", "")).is_empty() or str(r.get("levier", "")) == "rapport": continue
		if str(r.get("sens", "")) == "negatif": return "Chantier : " + str(r.levierLabel).to_lower()
		if garder.is_empty(): garder = str(r.levierLabel).to_lower()
	return ("À garder : " + garder) if not garder.is_empty() else "Rien d’alarmant"

## Notes de notre camp (joueurs de l'effectif), de la meilleure à la moins bonne : [[id, note], …].
func notes_xv() -> Array:
	var lignes: Array = []
	var donnees: Variant = _direct().get("notes")
	if donnees is Dictionary:
		for id: Variant in donnees:
			var n: Variant = donnees[id]
			if n is Dictionary and int(n.get("cote", _camp())) == _camp() and _dans_effectif(str(id)) and (n.get("note") is float or n.get("note") is int):
				lignes.append([str(id), float(n.note)])
	lignes.sort_custom(func(a: Array, b: Array): return a[1] > b[1] or (a[1] == b[1] and a[0] < b[0]))
	return lignes

func _joueur(id: String) -> Dictionary:
	for p: Variant in model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

## Nom de famille en capitales (« Finn BUSH » → « BUSH », « T. Harlow » → « HARLOW »).
static func famille(nom: String) -> String:
	var mots := nom.strip_edges().split(" ", false)
	if mots.is_empty(): return ""
	var majuscules: Array[String] = []
	for m: String in mots:
		if m == m.to_upper() and m.to_lower() != m and not m.ends_with("."): majuscules.append(m)
	return (" ".join(PackedStringArray(majuscules)) if not majuscules.is_empty() else str(load("res://ui/person_name.gd").surname(nom.strip_edges()))).to_upper()

## Notes : les trois meilleurs et les trois moins bons de notre XV (visage, note dans sa pastille, nom ; clic : sa fiche),
## et le lien vers toutes les notes (sous-page du détail).
func _notes(parent: VBoxContainer) -> void:
	var lignes := notes_xv()
	var cadre := _panneau(Charte.PANNEAU, 16, 10)
	cadre.name = "ApresMatchNotes"
	parent.add_child(cadre)
	var col := _v(8)
	cadre.add_child(col)
	var titre := _h(8)
	col.add_child(titre)
	titre.add_child(_texte("NOTES", 18, Charte.IVOIRE, Charte.TITRE_GRAS))
	titre.add_child(C.fill(Control.new()))
	var tout := _lien("Les %d notes →" % lignes.size() if not lignes.is_empty() else "Notes, statistiques, journal →", {"kind": "detail", "ouvert": true}, 13)
	tout.name = "ApresMatchToutesNotes"
	# Détail déjà ouvert : les notes sont à gauche, le lien n'aurait plus rien à ouvrir.
	tout.visible = not detail
	titre.add_child(tout)
	if lignes.is_empty():
		col.add_child(_texte("Notes indisponibles pour ce match.", 13, Charte.IVOIRE_2))
		return
	var choisis: Array = lignes.slice(0, mini(3, lignes.size()))
	var bas: Array = lignes.slice(maxi(choisis.size(), lignes.size() - 3))
	var rang := _h(6)
	rang.name = "ApresMatchNotesRang"
	col.add_child(rang)
	for l: Array in choisis: rang.add_child(_carte_note(l[0], l[1], "meilleur"))
	if not bas.is_empty():
		var filet := ColorRect.new()
		filet.color = MenuJoueur.teinte_bloc(Charte.FILET)
		filet.custom_minimum_size = Vector2(maxi(1, _d(1)), _d(56))
		filet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rang.add_child(filet)
		for l: Array in bas: rang.add_child(_carte_note(l[0], l[1], "moins"))

func _carte_note(id: String, note: float, groupe: String) -> Button:
	var joueur := _joueur(id)
	var nom := str(joueur.get("name", ""))
	var b := _lien("", {"kind": "player", "id": id}, 13)
	b.name = "ApresMatchNote_" + id.validate_node_name()
	b.set_meta("groupe", groupe)
	b.set_meta("note", note)
	b.tooltip_text = "%s · %s" % [nom, note_texte(note)] if b.tooltip_text.is_empty() else b.tooltip_text
	C.fill(b)
	for look in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	var survol := _fond(Charte.PANNEAU_2, 4, 4, -1, -1, Charte.RAYON_CARTE)
	b.add_theme_stylebox_override("hover", survol)
	var focus := survol.duplicate() as StyleBoxFlat
	focus.border_color = Charte.OR
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)
	var col := _v(2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cote := float(_d(54))
	var visage := Control.new()
	visage.custom_minimum_size = Vector2(cote + _d(14), cote + _d(4))
	visage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var disque := Panel.new()
	disque.name = "PortraitDisque"
	var forme := StyleBoxFlat.new()
	forme.bg_color = Charte.PANNEAU_3
	forme.set_corner_radius_all(int(ceilf(cote / 2.0)))
	forme.anti_aliasing = true
	disque.add_theme_stylebox_override("panel", forme)
	disque.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	disque.position = Vector2(_d(4), 0)
	disque.size = Vector2(cote, cote)
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.add_child(disque)
	if not joueur.is_empty():
		var agrandi := cote * 1.12
		var image := G.portrait(int(joueur.get("portraitIndex", 0)), int(agrandi), joueur)
		image.tooltip_text = ""
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.position = Vector2((cote - agrandi) / 2.0, (cote - agrandi) / 2.0 + cote * 0.04)
		image.size = Vector2(agrandi, agrandi)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disque.add_child(image)
	var pastille := _pastille_note(note, 15)
	visage.add_child(pastille)
	pastille.position = Vector2(cote * 0.62, cote * 0.58)
	col.add_child(visage)
	var etiquette := _texte(famille(nom), 13, Charte.IVOIRE, Charte.TITRE_GRAS)
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(etiquette)
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.custom_minimum_size = Vector2(col.get_combined_minimum_size().x + _d(4), col.get_combined_minimum_size().y + _d(4))
	return b

## Souvenir du match quand il existe (débuts ou premier essai d'un jeune, cap de matchs, record) : une ligne dans le titre du
## fil du score, donc sans hauteur en plus ; le joueur mène à sa fiche. Rien sinon.
func _souvenir(parent: HBoxContainer) -> void:
	var s := _recit("souvenir")
	if s.is_empty(): return
	var rang := _h(8)
	rang.name = "ApresMatchSouvenir"
	parent.add_child(rang)
	var nom := str(s.get("nom", ""))
	if not nom.is_empty(): rang.add_child(_lien_joueur(str(s.get("joueur", "")), nom, _camp(), 16, texte_gras()))
	var texte := _texte(str(s.texte), 16, Charte.OR, Charte.TITRE_GRAS)
	texte.name = "ApresMatchSouvenirTexte"
	rang.add_child(texte)

## Gabi : portrait, chantier en une puce (phrase entière en infobulle), puis « Préparer la semaine » et les leviers du
## « pourquoi » qu'aucune statistique de l'écran ne porte (condition, route du moteur).
func _gabi(parent: VBoxContainer) -> void:
	var carte := _panneau(Charte.PANNEAU, 12, 8)
	carte.name = "ApresMatchGabi"
	parent.add_child(carte)
	var rang := _h(12)
	carte.add_child(rang)
	var cadre_portrait := PanelContainer.new()
	var rond := StyleBoxFlat.new()
	rond.bg_color = Charte.PANNEAU_2
	rond.set_corner_radius_all(Charte.RAYON_PILULE)
	rond.anti_aliasing = true
	cadre_portrait.add_theme_stylebox_override("panel", rond)
	cadre_portrait.custom_minimum_size = Vector2(_d(46), _d(46))
	cadre_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre_portrait.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(cadre_portrait)
	var portrait := PORTRAIT.new()
	portrait.framing = "visage"
	cadre_portrait.add_child(portrait)
	var col := _v(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(col)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.tooltip_text = phrase_gabi()
	rang.add_child(col)
	col.add_child(_texte("GABI", 12, Charte.OR, Charte.TITRE_GRAS))
	var puce := _texte(puce_gabi(), 18, Charte.IVOIRE, Charte.TITRE_GRAS, true)
	puce.name = "ApresMatchGabiPhrase"
	col.add_child(puce)
	var actions := HFlowContainer.new()
	actions.name = "ApresMatchGabiLeviers"
	actions.alignment = FlowContainer.ALIGNMENT_END
	actions.add_theme_constant_override("h_separation", _d(8))
	actions.add_theme_constant_override("v_separation", _d(4))
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(actions)
	# Sélection : les leviers mènent tous à des écrans du club.
	if Amicaux.selection(_fixture()): return
	var leviers: Array = []
	for r: Variant in _raisons():
		if r is Dictionary and not str(r.get("levier", "")) in leviers: leviers.append(r)
	if not leviers.any(func(r: Dictionary): return str(r.get("levier", "")) == "preparation"): leviers.append({"levier": "preparation"})
	for r: Dictionary in leviers:
		var lc := cible_levier(r)
		if lc.is_empty() or _cibles_posees.has(lc.cible): continue
		var b := _bouton_levier(str(lc.libelle), lc.cible, false)
		b.name = "ApresMatchLevier_" + str(r.get("levier", "route")).validate_node_name()
		actions.add_child(b)
		_cibles_posees.append(lc.cible)

## Bouton d'un levier : pilule à contour (secondaire), libellé et flèche ; `appuye` : statistique faible (fond PANNEAU_3).
func _bouton_levier(libelle: String, cible: Dictionary, appuye: bool, taille: float = 14) -> Button:
	var b := _lien(libelle + " →", cible, taille)
	C.style_bouton_contour(b, int(taille))
	for look in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := b.get_theme_stylebox(look) as StyleBoxFlat
		if s == null: continue
		s = s.duplicate() as StyleBoxFlat
		s.content_margin_left = _d(12)
		s.content_margin_right = _d(12)
		s.content_margin_top = _d(4)
		s.content_margin_bottom = _d(4)
		if appuye and look in ["normal", "disabled"]:
			s.bg_color = Charte.PANNEAU_3
			s.border_color = Charte.PERTE
		b.add_theme_stylebox_override(look, s)
	b.add_theme_font_override("font", Charte.TITRE_GRAS)
	b.add_theme_font_size_override("font_size", _f(taille))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not b.disabled else Control.CURSOR_FORBIDDEN
	return b

func _sous_page(parent: VBoxContainer) -> void:
	var titre := _h(16)
	parent.add_child(titre)
	var t := _texte("LE MATCH EN DÉTAIL", 28, Charte.IVOIRE, Charte.TITRE_EXTRA)
	t.name = "ApresMatchDetailTitre"
	titre.add_child(t)
	var retour := _lien("← Retour au bilan", {"kind": "detail", "ouvert": false}, 15, true)
	retour.name = "ApresMatchRetour"
	retour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titre.add_child(retour)
	var rang := _h(12)
	rang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(rang)
	# Statistiques comparées du moteur (toutes les lignes).
	var stats := _panneau(Charte.PANNEAU, 16, 10)
	C.fill(stats, true)
	rang.add_child(stats)
	var defile_stats := ScrollContainer.new()
	defile_stats.name = "ApresMatchStatsDefile"
	defile_stats.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stats.add_child(defile_stats)
	var col_stats := _v(2)
	C.fill(col_stats)
	defile_stats.add_child(col_stats)
	col_stats.add_child(_texte("STATISTIQUES", 12, Charte.IVOIRE_2, Charte.TITRE))
	var equipes: Array = _live().get("teams", [])
	var entete := _h(6)
	entete.add_child(C.fill(_texte("", 12)))
	for cote in 2: entete.add_child(_cellule_stat(G.club_abbr(equipes[cote]) if cote < equipes.size() and equipes[cote] is Dictionary else "", Charte.IVOIRE_2))
	col_stats.add_child(entete)
	for s: Variant in _lignes_stats():
		if not s is Dictionary: continue
		var ligne := _h(6)
		var libelle := _texte(str(s.get("label", "")), 13, Charte.IVOIRE_2)
		C.fill(libelle)
		ligne.add_child(libelle)
		ligne.add_child(_cellule_stat(texte_nombre(s.get("home", ""))))
		ligne.add_child(_cellule_stat(texte_nombre(s.get("away", ""))))
		col_stats.add_child(ligne)
	# Notes de ton XV.
	var notes := _panneau(Charte.PANNEAU, 16, 10)
	C.fill(notes, true)
	rang.add_child(notes)
	var defile_notes := ScrollContainer.new()
	defile_notes.name = "ApresMatchNotesDefile"
	defile_notes.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notes.add_child(defile_notes)
	var col_notes := _v(2)
	C.fill(col_notes)
	defile_notes.add_child(col_notes)
	col_notes.add_child(_texte("NOTES DE TON XV", 12, Charte.IVOIRE_2, Charte.TITRE))
	var lignes := notes_xv()
	for l: Array in lignes:
		var ligne := _h(6)
		var nom := str(_joueur(l[0]).get("name", ""))
		var lien := _lien_joueur(l[0], nom, _camp(), 13)
		C.fill(lien)
		if lien is Button: _lien_adaptatif(lien as Button, nom, _nom_initiale(nom))
		ligne.add_child(lien)
		ligne.add_child(_cellule_stat(note_texte(l[1])))
		col_notes.add_child(ligne)
	if lignes.is_empty(): col_notes.add_child(_texte("Notes indisponibles pour ce match.", 13, Charte.IVOIRE_2))
	# Journal complet.
	var journal := _panneau(Charte.PANNEAU, 16, 10)
	C.fill(journal, true, 1.4)
	rang.add_child(journal)
	var col_journal := _v(4)
	journal.add_child(col_journal)
	col_journal.add_child(_texte("JOURNAL DU MATCH", 12, Charte.IVOIRE_2, Charte.TITRE))
	var defile := ScrollContainer.new()
	defile.name = "ApresMatchJournal"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_journal.add_child(defile)
	var lignes_journal := _v(2)
	C.fill(lignes_journal)
	defile.add_child(lignes_journal)
	for ev: Variant in _live().get("events", []):
		var texte := ("%s′  %s" % [texte_nombre(ev.get("min", "")), str(ev.get("text", ""))]) if ev is Dictionary else str(ev)
		lignes_journal.add_child(_texte(texte, 13, Charte.IVOIRE, Charte.TEXTE, true))

## Les nombres du moteur arrivent en décimaux : « 7 », jamais « 7.0 ».
static func texte_nombre(v: Variant) -> String:
	return str(int(v)) if v is float and v == floorf(v) else str(v)

func _cellule_stat(texte: String, couleur: Color = Charte.IVOIRE) -> Label:
	var l := _texte(texte, 13, couleur, Charte.TITRE_GRAS)
	l.custom_minimum_size.x = _d(56)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l
