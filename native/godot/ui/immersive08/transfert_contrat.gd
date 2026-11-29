extends RefCounted
## A3 · « Contrat avec l'agent » : l'agent (visage, nom cliquable, sa demande exacte puisqu'il la dit lui-même), la grille
## 1 / 2 / 3 saisons × cinq salaires (un clic sur une case = la proposition part, jamais de bouton Confirmer ; chaque case porte
## l'accueil estimé par le staff), les propositions n / 3, sa réaction en trois mots (Satisfait / Réservé / Agacé : pastille,
## couleur, forme et visage), la masse salariale contre le plafond. Rupture ou refus final : état fermé lisible avec sortie.
## Maquettes opt-1 (grille) et opt-3 (réaction de l'agent).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")
const Agent = preload("res://ui/agent_joueur.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")

const GAUCHE_L := 500.0
const COLONNES := 5

## Dernière proposition de notre côté : l'échange {montant, saisons, verdict, delta} ou {}.
static func derniere_proposition(a: Dictionary) -> Dictionary:
	var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
	for i in range(echanges.size() - 1, -1, -1):
		var e: Dictionary = echanges[i]
		if str(e.get("de", "")) == "nous" and str(e.get("kind", "")) == "offre" and str(e.get("unite", "")) == "eur_sem": return e
	return {}

## Demande de l'agent : celle qu'il vient de dire (contre-demande), sinon celle du devis.
static func demande(a: Dictionary, d: Dictionary) -> Dictionary:
	var propre: Variant = (a.get("agent", {}) as Dictionary).get("demande") if a.get("agent") is Dictionary else null
	if propre is Dictionary: return propre
	var agent: Variant = d.get("agent", {}).get("demande") if d.get("agent") is Dictionary else null
	return agent if agent is Dictionary else {}

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var a := T.affaire(app, str(courant.get("id", "")))
	if a.is_empty():
		T.page_vide(app, cadre, titre, courant, "Contrat avec l’agent", 3, "contrat")
		return
	var club: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	var player_id := str(a.get("playerId", ""))
	var statut := str(a.get("statut", ""))
	var etape := int(a.get("etape", 3))
	var ouvert := statut == "a_traiter" and etape == 3
	var d := T.devis_contrat(app, str(a.get("id", ""))) if ouvert else {}
	var ag := Agent.de_joueur(app, player_id)
	# Nom de l'agent : le devis (frais ou gardé), sinon l'annuaire ; il reste lisible quand le devis n'est plus demandé (rupture).
	var devis_nom: Dictionary = d if not d.is_empty() else T.cache(app).dernier.get("contrat|" + str(a.get("id", "")), {})
	var nom_agent := str(devis_nom.get("agent", {}).get("nom", ag.get("nom", "Agent"))) if devis_nom.get("agent") is Dictionary else str(ag.get("nom", "Agent"))
	var zones := T.squelette(app, cadre, titre, "Contrat avec l’agent", 3, a, joueur, player_id, a.get("clubId", club.get("id")), str(club.get("nom", "")), nom_agent)
	var corps: Rect2 = zones.corps
	var reaction := str(a.get("reaction", "")) if a.get("reaction") != null else ""
	_agent(app, cadre, Rect2(corps.position.x, corps.position.y, GAUCHE_L, corps.size.y), a, d, ag, nom_agent, reaction, joueur)
	var droite := Rect2(corps.position.x + GAUCHE_L + 16.0, corps.position.y, corps.size.x - GAUCHE_L - 16.0, corps.size.y)
	var cases := 0
	if ouvert:
		if d.is_empty():
			var erreur := str(app.last_error)
			if not erreur.is_empty() and not app.waiting: T.pastille(cadre, droite.position.x, droite.position.y + 8, erreur, Pieces.ROUGE, "warning", "Transfert_contrat_refus")
			else: T.pastille(cadre, droite.position.x, droite.position.y + 8, "Estimation du staff", Pieces.BLEU, "clock", "Transfert_contrat_attente")
		else:
			cases = _grille(app, cadre, droite, a, d)
	else:
		_ferme(app, cadre, droite, a, statut)
	var abandon: Callable = (func(): T.envoyer(app, "affaire_abandonner", {"id": str(a.get("id", ""))})) if statut == "a_traiter" else Callable()
	var gauche := T.pied(app, cadre, "contrat", func(): Pages.retour(app), abandon)
	if etape >= 4 or statut == "conclu":
		T.action(cadre, Rect2(gauche - 340, T.PIED_Y, 320, 52), "Accord à signer →", "Transfert_contrat_suite", func(): T.ouvrir_affaire(app, a), true)
	cadre.set_meta("page", {"etape": "contrat", "joueur": player_id, "cases": cases, "reaction": reaction, "statut": statut})

# --- Colonne de l'agent ---------------------------------------------------------------------------------------------------

static func _agent(app: Control, cadre: Control, zone: Rect2, a: Dictionary, d: Dictionary, ag: Dictionary, nom_agent: String, reaction: String, joueur: Dictionary) -> void:
	var fond := D.rect(cadre, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_contrat_agent"
	var couleur_reaction: Color = T.COULEUR_REACTION.get(reaction, Color.TRANSPARENT)
	T.legende(fond, 24, 40, "Agent du joueur", 300)
	# Visage de l'agent (anneau de la couleur de sa réaction) ; sans annuaire, ses initiales.
	var visage: Panel
	# Sans fiche dans l'annuaire (joueur d'un autre club) : un visage d'adulte tiré de son nom, toujours le même.
	var fiche_visage: Dictionary = ag if not ag.is_empty() else {"id": "agent-de-" + str(a.get("playerId", "")), "nom": nom_agent, "age": 47}
	visage = Agent.poser_portrait(fond, Rect2(24, 62, 112, 112), fiche_visage, "Transfert_contrat_agent_visage", couleur_reaction)
	visage.set_meta("reaction", reaction)
	if not reaction.is_empty():
		var rond := D.rect(fond, Rect2(104, 140, 44, 44), couleur_reaction, Charte.RAYON_PILULE)
		rond.name = "Transfert_contrat_agent_humeur"
		var forme: String = T.FORME_REACTION.get(reaction, "")
		if forme.begins_with("glyphe:"):
			var signe := D.text(rond, 22, 33, forme.substr(7), 30, Charte.ENCRE, 800, 44, HORIZONTAL_ALIGNMENT_CENTER)
			signe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			var coche := C.icon("check", 24, Charte.ENCRE)
			rond.add_child(coche)
			D.place(coche, Rect2(10, 10, 24, 24))
	if ag.is_empty():
		T.texte(fond, 156, 106, nom_agent, Charte.IVOIRE, 26, 330, HORIZONTAL_ALIGNMENT_LEFT, 700).name = "Transfert_contrat_agent_nom"
	else:
		var lien := Agent.lien_nom(app, cadre.get_parent() as Control, fond, Rect2(156, 66, 330, 44), ag, 26, "Transfert_contrat_agent_nom", Charte.IVOIRE, str(a.get("playerId", "")))
		lien.accessibility_name = "Agent " + nom_agent + " · fiche"
		T.texte(fond, 158, 138, str(ag.get("agence", "")), Charte.IVOIRE_2, 18, 320, HORIZONTAL_ALIGNMENT_LEFT, 600).name = "Transfert_contrat_agent_agence"
	D.line(fond, Vector2(24, 202), Vector2(zone.size.x - 24, 202), Charte.FILET)
	# Sa demande : exacte, c'est lui qui la dit.
	var voulue := demande(a, d)
	T.legende(fond, 24, 244, "Sa demande", 200)
	if voulue.is_empty():
		T.pastille(fond, 220, 214, "—", Charte.IVOIRE_3, "", "Transfert_contrat_demande_vide")
	else:
		var salaire := T.chiffre(fond, 220, 250, G.salary(voulue.get("salaire", 0)), Pieces.ORANGE, 38, 250)
		salaire.name = "Transfert_contrat_demande_salaire"
		var saisons := int(voulue.get("saisons", 0))
		var duree := T.chiffre(fond, 24, 306, "%d" % saisons, Charte.IVOIRE, 38, 60)
		duree.name = "Transfert_contrat_demande_saisons"
		T.texte(fond, 62, 304, "saison%s" % ("s" if saisons > 1 else ""), Charte.IVOIRE_2, 20, 200, HORIZONTAL_ALIGNMENT_LEFT, 600)
	D.line(fond, Vector2(24, 328), Vector2(zone.size.x - 24, 328), Charte.FILET)
	T.legende(fond, 24, 372, "Propositions", 200)
	var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
	T.propositions(fond, 230, 342, int(prop.get("n", 0)), int(prop.get("max", 3)), "Transfert_contrat_propositions")
	D.line(fond, Vector2(24, 396), Vector2(zone.size.x - 24, 396), Charte.FILET)
	# Réaction en trois mots : la réaction courante est allumée, les autres éteintes.
	T.legende(fond, 24, 440, "Réaction de l’agent", 400)
	var x := 24.0
	for cle: String in ["satisfait", "reserve", "agace"]:
		var allumee := cle == reaction
		var mot: String = T.MOT_REACTION[cle]
		var teinte: Color = T.COULEUR_REACTION[cle] if allumee else Charte.IVOIRE_3
		var largeur := T.pastille(fond, x, 454, mot, teinte, str(T.FORME_REACTION[cle]), "Transfert_contrat_reaction_" + cle)
		var pilule := fond.get_node("Transfert_contrat_reaction_" + cle)
		pilule.set_meta("allumee", allumee)
		if allumee:
			pilule.modulate = Color.WHITE
		else:
			pilule.modulate = Color(1, 1, 1, .55)
		x += largeur + 10.0
	# Dernière proposition : saisons, salaire, mot de l'agent.
	var derniere := derniere_proposition(a)
	if not derniere.is_empty():
		D.line(fond, Vector2(24, 510), Vector2(zone.size.x - 24, 510), Charte.FILET)
		T.legende(fond, 24, 552, "Dernière proposition", 400)
		var phrase := "%d saison%s · %s" % [int(derniere.get("saisons", 0)), "s" if int(derniere.get("saisons", 0)) > 1 else "", G.salary(derniere.get("montant", 0))]
		var chiffre := T.chiffre(fond, 24, 604, phrase, Charte.IVOIRE, 34, 330)
		chiffre.name = "Transfert_contrat_derniere"
		if not reaction.is_empty():
			var largeur_pastille := Pieces.largeur_pastille(str(T.MOT_REACTION[reaction]), "x")
			T.pastille_reaction(fond, zone.size.x - largeur_pastille - 24, 574, reaction, "Transfert_contrat_derniere_reaction")

# --- Grille des salaires --------------------------------------------------------------------------------------------------

## Cases cliquables : une ligne par durée, cinq salaires. Renvoie le nombre de cases posées.
static func _grille(app: Control, cadre: Control, zone: Rect2, a: Dictionary, d: Dictionary) -> int:
	var fond := D.rect(cadre, zone, Charte.BANDEAU_ENTETE, Charte.RAYON_CARTE)
	fond.name = "Transfert_contrat_grille"
	Kit.titre(fond, 26, 46, "Salaire proposé", 24, 420)
	T.texte(fond, 330, 44, G.salary_period(), Charte.IVOIRE_2, 20, 200, HORIZONTAL_ALIGNMENT_LEFT, 600)
	var paliers: Array = d.get("paliers", []) if d.get("paliers") is Array else []
	var saisons: Array = d.get("saisons", [1, 2, 3]) if d.get("saisons") is Array else [1, 2, 3]
	var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
	var fermee := int(prop.get("n", 0)) >= int(prop.get("max", 3))
	var voulue := demande(a, d)
	# Colonne la plus proche de sa demande, signalée « Demande ▼ ».
	var colonne_demande := -1
	if not voulue.is_empty():
		var meilleur := INF
		for i in paliers.size():
			var ecart := absf(float((paliers[i] as Dictionary).get("salaire", 0)) - float(voulue.get("salaire", 0)))
			if ecart < meilleur:
				meilleur = ecart
				colonne_demande = i
	var x0 := 172.0
	var largeur := (zone.size.x - x0 - 26.0 - 12.0 * float(COLONNES - 1)) / float(COLONNES)
	var hauteur := 134.0
	var y0 := 112.0
	if colonne_demande >= 0:
		var marque := T.texte(fond, x0 + colonne_demande * (largeur + 12.0) + largeur / 2.0, 96, "DEMANDE ▼", Pieces.ORANGE, 18, largeur, HORIZONTAL_ALIGNMENT_CENTER, 700)
		marque.name = "Transfert_contrat_demande_colonne"
	var posees := 0
	for r in saisons.size():
		var duree := int(saisons[r])
		var y := y0 + r * (hauteur + 14.0)
		var etiquette := T.chiffre(fond, 26, y + 66, "%d" % duree, Charte.IVOIRE, 56, 52)
		etiquette.name = "Transfert_contrat_duree_%d" % duree
		T.texte(fond, 70, y + 62, "SAISON%s" % ("S" if duree > 1 else ""), Charte.IVOIRE, 22, 110, HORIZONTAL_ALIGNMENT_LEFT, 700)
		if not voulue.is_empty() and int(voulue.get("saisons", 0)) == duree:
			T.texte(fond, 70, y + 92, "Voulues", Pieces.ORANGE, 17, 110, HORIZONTAL_ALIGNMENT_LEFT, 700)
		for i in paliers.size():
			var palier: Dictionary = paliers[i]
			var accueil: Variant = (palier.get("accueil", {}) as Dictionary).get(str(duree)) if palier.get("accueil") is Dictionary else null
			var salaire := int(palier.get("salaire", 0))
			var hors := bool(palier.get("a2r", false))
			var identifiant := "Transfert_contrat_case_%d_%d" % [duree, i]
			var carte := D.rect(fond, Rect2(x0 + i * (largeur + 12.0), y, largeur, hauteur), Charte.PANNEAU_2, Charte.RAYON_CARTE)
			carte.name = identifiant + "_carte"
			carte.set_meta("salaire", salaire)
			carte.set_meta("saisons", duree)
			carte.set_meta("accueil", str(accueil) if accueil != null else "")
			var somme := T.chiffre(carte, 20, 62, G.salary_amount(salaire), Charte.IVOIRE_3 if hors or fermee else Charte.IVOIRE, 44, largeur - 30)
			somme.name = identifiant + "_montant"
			if hors:
				T.pastille(carte, 8, 80, "Hors plafond", Pieces.ROUGE, "lock", identifiant + "_hors_plafond")
				continue
			if accueil != null and not str(accueil).is_empty(): T.pastille_accueil(carte, 8, 80, str(accueil), identifiant + "_accueil")
			if fermee: continue
			var action := func(): T.envoyer(app, "affaire_contrat", {"id": str(a.get("id", "")), "salaire": salaire, "saisons": duree})
			Pieces.rendre_cliquable(carte, carte.size, action, identifiant, "%s · %d saison%s" % [G.salary(salaire), duree, "s" if duree > 1 else ""], "", Charte.RAYON_CARTE)
			posees += 1
	_masse(app, fond, Rect2(26, zone.size.y - 108, zone.size.x - 52, 90), d)
	return posees

## Masse salariale contre le plafond : montants exacts (c'est le budget du manager), barre, marge.
static func _masse(app: Control, parent: Control, zone: Rect2, d: Dictionary) -> void:
	var fond := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_contrat_masse"
	var paie := P.payroll(app.model)
	var masse_hebdo: Variant = d.get("masse", {}).get("actuelle") if d.get("masse") is Dictionary else null
	var masse := float(masse_hebdo) if masse_hebdo is int or masse_hebdo is float else float(paie.players_weekly)
	var finance: Dictionary = app.model.get("finance", {}) if app.model.get("finance") is Dictionary else {}
	var budget: Variant = finance.get("budget")
	var plafond_annuel: Variant = (budget as Dictionary).get("plafondSalarial") if budget is Dictionary else null
	var semaines := int(paie.weeks) if int(paie.weeks) > 0 else 52
	T.legende(fond, 22, 36, "Masse salariale " + G.salary_period(true), 360)
	T.chiffre(fond, 22, 78, G.salary_amount(masse), Charte.IVOIRE, 38, 260).name = "Transfert_contrat_masse_montant"
	var barre := D.rect(fond, Rect2(330, 38, 420, 14), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	barre.name = "Transfert_contrat_masse_barre"
	if plafond_annuel is int or plafond_annuel is float:
		var plafond := float(plafond_annuel) / float(semaines)
		var total := maxf(plafond, masse) * 1.06
		var marge := plafond - masse
		D.rect(barre, Rect2(0, 0, maxf(14.0, 420.0 * clampf(masse / total, 0.0, 1.0)), 14), Pieces.VERT if marge > 0 else Pieces.ROUGE, Charte.RAYON_PILULE)
		D.rect(fond, Rect2(330 + 420.0 * clampf(plafond / total, 0.0, 1.0) - 2, 30, 4, 30), Charte.IVOIRE, 2).name = "Transfert_contrat_masse_plafond"
		T.legende(fond, 786, 36, "Plafond", 140)
		T.chiffre(fond, 786, 78, G.salary_amount(plafond), Charte.IVOIRE, 32, 200)
		var mot := "Marge " + G.salary_amount(marge) if marge > 0 else "Dépassé " + G.salary_amount(-marge)
		var largeur_mot := Pieces.largeur_pastille(mot, "shield")
		T.pastille(fond, zone.size.x - largeur_mot - 22, 28, mot, Pieces.VERT if marge > 0 else Pieces.ROUGE, "shield", "Transfert_contrat_masse_marge")
	else:
		barre.visible = false
		T.pastille(fond, 330, 28, "Pas de plafond", Charte.IVOIRE_2, "shield", "Transfert_contrat_masse_marge")

# --- État fermé (rupture, refus final) ------------------------------------------------------------------------------------

static func _ferme(app: Control, cadre: Control, zone: Rect2, a: Dictionary, statut: String) -> void:
	var fond := D.rect(cadre, zone, Charte.BANDEAU_ENTETE, Charte.RAYON_CARTE)
	fond.name = "Transfert_contrat_ferme"
	var rouge := statut == "refuse"
	var mot := "Rupture avec l’agent" if rouge else "Affaire abandonnée" if statut == "abandonne" else "Contrat trouvé"
	var teinte: Color = Pieces.ROUGE if rouge else Charte.IVOIRE_3 if statut == "abandonne" else Pieces.VERT
	var forme := "glyphe:×" if rouge else "glyphe:×" if statut == "abandonne" else "check"
	T.pastille(fond, 32, 40, mot, teinte, forme, "Transfert_contrat_ferme_etat")
	var derniere := derniere_proposition(a)
	if not derniere.is_empty():
		T.legende(fond, 32, 150, "Dernière proposition", 400)
		T.chiffre(fond, 32, 210, "%d saison%s · %s" % [int(derniere.get("saisons", 0)), "s" if int(derniere.get("saisons", 0)) > 1 else "", G.salary(derniere.get("montant", 0))], Charte.IVOIRE, 56, 700)
	var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
	T.legende(fond, 32, 290, "Propositions", 300)
	T.propositions(fond, 260, 260, int(prop.get("n", 0)), int(prop.get("max", 3)), "Transfert_contrat_ferme_propositions")
	if rouge: T.pastille_reaction(fond, 32, 320, "agace", "Transfert_contrat_ferme_reaction")
