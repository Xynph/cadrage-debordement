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

## Pièce cliquable (« tout est cliquable ») : un clic ouvre une petite fenêtre visuelle de tuiles (offre_visuelle.gd,
## calque « OffrePetiteFenetre »), fermée par ✕, Échap ou un clic à côté. `tuiles` : [valeur, libellé, couleur, icône].
static func _lien_fenetre(cadre: Control, parent: Control, zone: Rect2, id: String, titre: String, tuiles: Array, couleur: Color) -> void:
	var porteur := Control.new()
	porteur.name = id + "Zone"
	parent.add_child(porteur)
	D.place(porteur, zone)
	Pieces.rendre_cliquable(porteur, zone.size, func(): load("res://ui/offre_visuelle.gd")._fenetre(cadre, id + "Fenetre", titre, tuiles, couleur), id + "Lien", titre, "", Charte.RAYON_CARTE)

## Anneau orange du conseil du recruteur autour d'une pièce (prime, clause, salaire) : il conseille, le clic reste au manager.
static func _conseil(parent: Control, zone: Rect2, id: String) -> void:
	var anneau := D.rect(parent, zone.grow(4), Color.TRANSPARENT, Charte.RAYON_PILULE if zone.size.y < 60 else Charte.RAYON_CARTE, Pieces.ORANGE)
	anneau.name = id
	anneau.set_meta("conseil", true)
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE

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
	var agent: Variant = d.get("agent", {}).get("demande") if d.get("agent") is Dictionary else null
	if propre is Dictionary:
		# Même demande que le devis : elle en garde l'indication « hors » (au-delà de la marge ou du plafond).
		if agent is Dictionary and int((agent as Dictionary).get("salaire", -1)) == int((propre as Dictionary).get("salaire", -2)) and (agent as Dictionary).has("hors"):
			var avec := (propre as Dictionary).duplicate()
			avec["hors"] = (agent as Dictionary).hors
			return avec
		return propre
	return agent if agent is Dictionary else {}

## Montant d'une case de la grille : le palier ; colonne « DEMANDE » : son montant exact (reprendre sa contre-demande = un
## clic sur la case de sa durée), sauf demande au-delà de la marge salariale ou du plafond (`hors`, devis du moteur) : la
## case garde alors le palier, avec son propre contrôle de marge (jamais un montant refusé au clic).
static func montant_case(palier: Dictionary, voulue: Dictionary, colonne_demande: bool) -> int:
	var salaire := int(palier.get("salaire", 0))
	if colonne_demande and not voulue.is_empty() and not bool(voulue.get("hors", false)): salaire = int(voulue.get("salaire", salaire))
	return salaire

## Plancher hebdomadaire d'une proposition, le même que celui du moteur : joueur libre = salaire plancher du budget
## (finance.salaryFloor, présent quand le budget est actif), sinon 1 000 € ; contrat entre clubs = 1 000 €.
static func plancher_hebdo(app: Control, libre: bool) -> int:
	if not libre: return 1000
	var finance: Variant = app.model.get("finance")
	var p: Variant = (finance as Dictionary).get("salaryFloor") if finance is Dictionary else null
	return int(p) if p is int or p is float else 1000

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var a := T.affaire(app, str(courant.get("id", "")))
	# Joueur libre sans affaire encore (D2 : elle naît à la première proposition) : la page vit du devis par joueur.
	var sans_affaire := a.is_empty() and not str(courant.get("player_id", "")).is_empty() and T.candidat_interclub(app, str(courant.get("player_id", ""))).is_empty()
	if a.is_empty() and not sans_affaire:
		T.page_vide(app, cadre, titre, courant, "Contrat avec l’agent", 3, "contrat")
		return
	var libre := sans_affaire or T.libre(a)
	var club: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	var player_id := str(a.get("playerId", courant.get("player_id", "")))
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	if joueur.is_empty():
		var p := T.personne(app, player_id)
		joueur = {"nom": p.get("name", ""), "poste": p.get("pos", ""), "age": p.get("age"), "contratFin": null}
	var statut := str(a.get("statut", "a_traiter"))
	var etape := int(a.get("etape", 3))
	# Rival en lice (l'agent a reçu une autre offre) : la grille attend, surenchérir ou se retirer.
	var en_lice := T.rival_en_lice(a)
	var ouvert := statut == "a_traiter" and etape == 3 and not en_lice
	var id := str(a.get("id", ""))
	var d := (T.devis_libre(app, id, player_id) if libre else T.devis_contrat(app, id)) if ouvert else {}
	var ag := Agent.de_joueur(app, player_id)
	# Nom de l'agent : le devis (frais ou gardé), sinon l'annuaire ; il reste lisible quand le devis n'est plus demandé (rupture).
	var devis_nom: Dictionary = d if not d.is_empty() else T.cache(app).dernier.get("contrat|" + id, {})
	var nom_agent := str(devis_nom.get("agent", {}).get("nom", ag.get("nom", "Agent"))) if devis_nom.get("agent") is Dictionary else str(ag.get("nom", "Agent"))
	var zones := T.squelette(app, cadre, titre, "Contrat avec l’agent", 1 if libre else 3, a, joueur, player_id, -1 if libre else a.get("clubId", club.get("id")), "" if libre else str(club.get("nom", "")), nom_agent, 0, T.ETAPES_LIBRE if libre else T.ETAPES_ACHAT)
	var corps: Rect2 = zones.corps
	# Budget de transferts en petite fenêtre : alloué, engagé, disponible, après la prime (chiffres du budget du manager).
	var budget_t: Dictionary = d.get("budget", {}) if d.get("budget") is Dictionary else {}
	var prime_t := int(d.get("prime", a.get("indemnite", 0)))
	_lien_fenetre(cadre, cadre, Rect2(24, 18, 1000, 62), "Transfert_contrat_transferts", "Budget de transferts", [
		[T.argent(budget_t.get("enveloppe", 0)) if budget_t.has("enveloppe") else "—", "Alloués par le conseil", Charte.IVOIRE, "shield"],
		[T.argent(budget_t.get("depense", 0)) if budget_t.has("depense") else "—", "Déjà engagé", Charte.IVOIRE_2, "lock"],
		[T.argent(prime_t), "Cette prime", Pieces.TURQUOISE, "money"],
		[T.argent(int(budget_t.get("disponible", 0)) - prime_t) if budget_t.has("disponible") else "—", "Reste", Pieces.VERT if int(budget_t.get("disponible", 0)) >= prime_t else Pieces.ROUGE, "check"]], Pieces.TURQUOISE)
	var reaction := str(a.get("reaction", "")) if a.get("reaction") != null else ""
	if str(a.get("statut", "")) == "perdu": reaction = ""
	# Sans affaire : la colonne de l'agent lit le joueur et les propositions du devis (0 / 3).
	var vue_agent: Dictionary = a if not a.is_empty() else {"playerId": player_id, "propositions": d.get("propositions", {"n": 0, "max": 3})}
	_agent(app, cadre, Rect2(corps.position.x, corps.position.y, GAUCHE_L, corps.size.y), vue_agent, d, ag, nom_agent, reaction, joueur)
	var droite := Rect2(corps.position.x + GAUCHE_L + 16.0, corps.position.y, corps.size.x - GAUCHE_L - 16.0, corps.size.y)
	var cases := 0
	if ouvert:
		if d.is_empty():
			var erreur := str(app.last_error)
			if not erreur.is_empty() and not app.waiting: T.pastille(cadre, droite.position.x, droite.position.y + 8, erreur, Pieces.ROUGE, "warning", "Transfert_contrat_refus")
			else: T.pastille(cadre, droite.position.x, droite.position.y + 8, "Estimation du staff", Pieces.BLEU, "clock", "Transfert_contrat_attente")
		else:
			cases = _grille(app, cadre, droite, a, d, libre, player_id)
	elif en_lice:
		T.bandeau_rival(app, cadre, Rect2(droite.position.x, droite.position.y, droite.size.x, 240), a, "contrat")
	elif statut == "perdu":
		T.ferme_perdu(app, cadre, Rect2(droite.position.x, droite.position.y, droite.size.x, 200), a, "contrat")
	else:
		_ferme(app, cadre, droite, a, statut)
	var abandon: Callable = (func(): T.envoyer(app, "affaire_abandonner", {"id": id})) if statut == "a_traiter" and not id.is_empty() else Callable()
	var gauche := T.pied(app, cadre, "contrat", func(): Pages.retour(app), abandon, "Se retirer" if en_lice else "Abandonner")
	if (etape >= 4 or statut == "conclu") and statut not in ["perdu", "abandonne"]:
		T.action(cadre, Rect2(gauche - 340, T.PIED_Y, 320, 52), "Accord à signer →", "Transfert_contrat_suite", func(): T.ouvrir_affaire(app, a), true)
	var refus: Array = d.get("refus", []) if d.get("refus") is Array else []
	cadre.set_meta("page", {"etape": "contrat", "joueur": player_id, "cases": cases, "reaction": reaction, "statut": statut, "libre": libre, "affaire": id, "rival": str(T.rival_de(a).get("statut", "")),
		"refus": refus.map(func(r): return str((r as Dictionary).get("code", "")) if r is Dictionary else ""), "conditions": T.charge_libre(app, player_id) if libre else {}})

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
	# Agent d'une piste du marché (ton de l'agent) : relation (mot du cran) et caractère découvert, sans chiffre.
	var vue_agent: Variant = T.personne(app, str(a.get("playerId", ""))).get("agent")
	if vue_agent is Dictionary and not (vue_agent as Dictionary).is_empty():
		var Discussion: Variant = load("res://ui/discussion_agent.gd")
		var Pastilles: Variant = load("res://ui/immersive08/pastilles_club.gd")
		var cran: Array = Discussion.RELATIONS[clampi(int(vue_agent.get("cran", 2)), 0, 4)]
		D.line(fond, Vector2(24, 616), Vector2(zone.size.x - 24, 616), Charte.FILET)
		var relation: Control = Pastilles.pastille(str(cran[0]), cran[1], "heart", "Relation avec l’agent", 26, "TransfertContratRelationAgent")
		Pastilles.poser(fond, relation, 24, 628)
		Pastilles.poser(fond, Discussion.caractere(str(vue_agent.get("caractere", "")), "TransfertContrat", 26), 250, 628)
	# Petites fenêtres de la colonne : l'agent, sa demande (salaire, durée), la discussion (propositions).
	var mot_relation := ""
	var mot_caractere := ""
	if vue_agent is Dictionary:
		mot_relation = str(load("res://ui/discussion_agent.gd").RELATIONS[clampi(int(vue_agent.get("cran", 2)), 0, 4)][0])
		mot_caractere = str(vue_agent.get("caractere", ""))
	_lien_fenetre(cadre, fond, Rect2(24, 62, 112, 112), "Transfert_contrat_agent", "Agent · " + nom_agent, [
		[mot_relation if not mot_relation.is_empty() else "—", "Relation", Pieces.VIOLET, "heart"],
		[mot_caractere if not mot_caractere.is_empty() else "?", "Caractère", Charte.IVOIRE, "people"],
		[str(T.MOT_REACTION.get(reaction, "—")), "Réaction", T.COULEUR_REACTION.get(reaction, Charte.IVOIRE_2), "mail"]], Pieces.VIOLET)
	var salaire_demande := int(voulue.get("salaire", 0)) if not voulue.is_empty() else 0
	var saisons_voulues := int(voulue.get("saisons", 0)) if not voulue.is_empty() else 0
	var proposee := derniere_proposition(a)
	var mot_derniere := G.salary(proposee.get("montant", 0)) if not proposee.is_empty() else "—"
	var masse_actuelle: Variant = d.get("masse", {}).get("actuelle") if d.get("masse") is Dictionary else null
	_lien_fenetre(cadre, fond, Rect2(220, 214, 250, 44), "Transfert_contrat_demande_salaire", "Salaire " + G.salary_period(true), [
		[G.salary(salaire_demande) if salaire_demande > 0 else "—", "Demande", Pieces.ORANGE, "money"],
		[mot_derniere, "Ta proposition", Pieces.BLEU, "people"],
		[G.salary(masse_actuelle) if masse_actuelle != null else "—", "Masse salariale", Charte.IVOIRE, "rating"]], Pieces.BLEU)
	var saisons_possibles: Array = d.get("saisons", [1, 2, 3]) if d.get("saisons") is Array else [1, 2, 3]
	_lien_fenetre(cadre, fond, Rect2(24, 270, 180, 44), "Transfert_contrat_demande_saisons", "Durée du contrat", [
		["%d" % saisons_voulues if saisons_voulues > 0 else "—", "Saisons voulues", Pieces.VIOLET, "calendar"],
		["%d à %d" % [int(saisons_possibles.front()), int(saisons_possibles.back())] if saisons_possibles.size() > 1 else "%d" % int(saisons_possibles.front()) if not saisons_possibles.is_empty() else "—", "Possibles", Pieces.VERT, "people"],
		[str(proposee.get("saisons", "—")) if not proposee.is_empty() else "—", "Ta proposition", Pieces.BLEU, "flag"]], Pieces.VIOLET)
	_lien_fenetre(cadre, fond, Rect2(230, 342, 180, 34), "Transfert_contrat_etape", "La discussion", [
		["%d / %d" % [int(prop.get("n", 0)), int(prop.get("max", 3))], "Propositions", Pieces.BLEU, "renew"],
		[mot_derniere, "Dernière proposition", Charte.IVOIRE, "mail"],
		[G.salary(salaire_demande) if salaire_demande > 0 else "—", "Demande", Pieces.ORANGE, "money"]], Pieces.BLEU)

# --- Grille des salaires --------------------------------------------------------------------------------------------------

## Cases cliquables : une ligne par durée, cinq salaires. Renvoie le nombre de cases posées.
static func _grille(app: Control, cadre: Control, zone: Rect2, a: Dictionary, d: Dictionary, libre: bool = false, player_id: String = "") -> int:
	var fond := D.rect(cadre, zone, Charte.BANDEAU_ENTETE, Charte.RAYON_CARTE)
	fond.name = "Transfert_contrat_grille"
	fond.set_meta("plancher", plancher_hebdo(app, libre))
	Kit.titre(fond, 26, 46, "Salaire proposé", 24, 420)
	T.texte(fond, 330, 44, G.salary_period(), Charte.IVOIRE_2, 20, 200, HORIZONTAL_ALIGNMENT_LEFT, 600)
	var paliers: Array = d.get("paliers", []) if d.get("paliers") is Array else []
	var saisons: Array = d.get("saisons", [1, 2, 3]) if d.get("saisons") is Array else [1, 2, 3]
	var prop: Dictionary = a.get("propositions", d.get("propositions", {"n": 0, "max": 3})) if a.get("propositions") is Dictionary or d.get("propositions") is Dictionary else {"n": 0, "max": 3}
	var fermee := int(prop.get("n", 0)) >= int(prop.get("max", 3))
	# Joueur libre : refus du marché en pastilles (titre de la grille), conditions en trois lignes de pastilles sous la grille ;
	# un refus ou un rôle pas encore promis gardent la grille lisible mais sans clic (le moteur refuserait la proposition).
	var refus: Array = d.get("refus", []) if libre and d.get("refus") is Array else []
	var devis_durees: Dictionary = d.get("durees", {})
	var conditions := _conditions(app, fond, zone, d, player_id) if libre else {}
	var bloquee := not refus.is_empty() or bool(conditions.get("role_manquant", false))
	# Devis encore celui des anciennes conditions (rôle, prime ou clause qui vient de changer, réponse en route) : ses
	# montants (dont « DEMANDE ») ne sont plus ceux de l'agent ; la grille reste lisible, sans clic, jusqu'au nouveau devis.
	if libre and not T.memes_options(d.get("options", {}), T.options_libre(app, player_id)): bloquee = true
	if libre:
		var duree_max := int(saisons.back()) if not saisons.is_empty() else 0
		var refus_long: Array = devis_durees.get(str(duree_max), {}).get("refus", [])
		if refus.is_empty() and not refus_long.is_empty(): _refus(app, fond, zone, refus_long, duree_max)
		else: _refus(app, fond, zone, refus)
	# Petite fenêtre (densité < 0,75) : cases un peu moins hautes, pour que les trois rangées de conditions (cibles de 24 px)
	# tiennent sans toucher la grille ni la masse salariale (montants inchangés, 22 px).
	var serre := libre and C.dense()
	var hauteur := (92.0 if serre else 100.0) if libre else 134.0
	var y0 := 104.0 if libre else 112.0
	var pas := (8.0 if serre else 10.0) if libre else 14.0
	# Joueur libre : montant lisible en 1440p dans la borne des anciens champs de saisie (18 à 22 px).
	var base_montant := 44.0 if libre else 62.0
	var taille_montant := 22 if libre else 44
	var y_pastille := (54.0 if serre else 58.0) if libre else 80.0
	var voulue := demande(a, d).duplicate()
	# Une case ne propose jamais moins que le plancher hebdomadaire accepté par le moteur (devis.plancher) :
	# une demande sous ce plancher se lit et part au plancher, une demande au-dessus reste exacte.
	if not voulue.is_empty(): voulue["salaire"] = maxi(int(voulue.get("salaire", 0)), plancher_hebdo(app, libre))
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
	if colonne_demande >= 0:
		var marque := T.texte(fond, x0 + colonne_demande * (largeur + 12.0) + largeur / 2.0, y0 - 16.0, "DEMANDE ▼", Pieces.ORANGE, 18, largeur, HORIZONTAL_ALIGNMENT_CENTER, 700)
		marque.name = "Transfert_contrat_demande_colonne"
	var posees := 0
	for r in saisons.size():
		var duree := int(saisons[r])
		var devis_ligne: Dictionary = devis_durees.get(str(duree), {})
		var prime := int(devis_ligne.get("prime", 0))
		var bulle_prime := "Prime à la signature · " + T.argent(prime) if libre and not devis_ligne.is_empty() else ""
		var refus_ligne: Array = devis_ligne.get("refus", [])
		var financier: Dictionary = {}
		for refus_case: Dictionary in refus_ligne:
			if str(refus_case.get("code", "")) in ["budget", "caisse"]:
				financier = refus_case
				break
		var y := y0 + r * (hauteur + pas)
		var etiquette := T.chiffre(fond, 26, y + hauteur / 2.0 - 1.0, "%d" % duree, Charte.IVOIRE, 56, 52)
		etiquette.name = "Transfert_contrat_duree_%d" % duree
		T.texte(fond, 70, y + hauteur / 2.0 - 5.0, "SAISON%s" % ("S" if duree > 1 else ""), Charte.IVOIRE, 22, 110, HORIZONTAL_ALIGNMENT_LEFT, 700)
		if not voulue.is_empty() and int(voulue.get("saisons", 0)) == duree:
			T.texte(fond, 70, y + hauteur / 2.0 + 25.0, "Voulue" if duree == 1 else "Voulues", Pieces.ORANGE, 17, 110, HORIZONTAL_ALIGNMENT_LEFT, 700)
		for i in paliers.size():
			var palier: Dictionary = paliers[i]
			var accueil: Variant = (palier.get("accueil", {}) as Dictionary).get(str(duree)) if palier.get("accueil") is Dictionary else null
			var salaire := montant_case(palier, voulue, i == colonne_demande)
			var hors := bool(palier.get("a2r", false))
			var identifiant := "Transfert_contrat_case_%d_%d" % [duree, i]
			var carte := D.rect(fond, Rect2(x0 + i * (largeur + 12.0), y, largeur, hauteur), Charte.PANNEAU_2, Charte.RAYON_CARTE)
			carte.name = identifiant + "_carte"
			carte.set_meta("salaire", salaire)
			carte.set_meta("saisons", duree)
			carte.set_meta("accueil", str(accueil) if accueil != null else "")
			var somme := T.chiffre(carte, 20, base_montant, G.salary_amount(salaire), Charte.IVOIRE_3 if hors or fermee or not financier.is_empty() else Charte.IVOIRE, taille_montant, largeur - 30)
			somme.name = identifiant + "_montant"
			if hors:
				T.pastille(carte, 8, y_pastille, "Hors plafond", Pieces.ROUGE, "lock", identifiant + "_hors_plafond")
				continue
			if not financier.is_empty():
				var code := str(financier.code)
				T.pastille(carte, 8, y_pastille, str(MOT_REFUS[code]), Pieces.ROUGE, str(ICONE_REFUS[code]), identifiant + "_refus", Callable(), bulle_prime + "\n" + str(financier.raison))
				continue
			if accueil != null and not str(accueil).is_empty(): T.pastille_accueil(carte, 8, y_pastille, str(accueil), identifiant + "_accueil")
			if fermee: continue
			if bloquee:
				carte.modulate = Color(1, 1, 1, .55)
				continue
			# Affaire libre pas encore née : la première proposition la crée (playerId), avec les conditions choisies.
			var envoi := {"salaire": salaire, "saisons": duree}
			if libre:
				# Même montant que le devis de la ligne.
				envoi.merge(T.charge_libre(app, player_id, duree))
				if not devis_ligne.is_empty() and envoi.has("prime"): envoi["prime"] = prime
				if str(a.get("id", "")).is_empty(): envoi["playerId"] = player_id
				else: envoi["id"] = str(a.get("id", ""))
			else: envoi["id"] = str(a.get("id", ""))
			carte.set_meta("envoi", envoi.duplicate())
			var action := func(): T.envoyer(app, "affaire_contrat", envoi)
			Pieces.rendre_cliquable(carte, carte.size, action, identifiant, "%s · %d saison%s" % [G.salary(salaire), duree, "s" if duree > 1 else ""], bulle_prime, Charte.RAYON_CARTE)
			posees += 1
	var zone_masse := Rect2(26, zone.size.y - (100.0 if libre else 108.0), zone.size.x - 52, 88.0 if libre else 90.0)
	_masse(app, fond, zone_masse, d)
	# Masse salariale en petite fenêtre : actuelle, après sa demande, plafond (montants du budget du manager).
	var paie := P.payroll(app.model)
	var masse_hebdo: Variant = d.get("masse", {}).get("actuelle") if d.get("masse") is Dictionary else null
	var masse := float(masse_hebdo) if masse_hebdo is int or masse_hebdo is float else float(paie.players_weekly)
	var budget_saison: Variant = (app.model.get("finance", {}) as Dictionary).get("budget") if app.model.get("finance") is Dictionary else null
	var plafond_annuel: Variant = (budget_saison as Dictionary).get("plafondSalarial") if budget_saison is Dictionary else null
	var plafond := float(plafond_annuel) / float(int(paie.weeks) if int(paie.weeks) > 0 else 52) if plafond_annuel is int or plafond_annuel is float else -1.0
	_lien_fenetre(cadre, fond, Rect2(zone_masse.position.x, zone_masse.position.y, 300, zone_masse.size.y), "Transfert_contrat_masse", "Masse salariale " + G.salary_period(true), [
		[G.salary_amount(masse), "Actuelle", Charte.IVOIRE, "rating"],
		[G.salary_amount(masse + float(voulue.get("salaire", 0))) if not voulue.is_empty() else "—", "Avec sa demande", Pieces.ORANGE, "money"],
		[G.salary_amount(plafond) if plafond > 0 else "—", "Plafond", Pieces.VERT if plafond < 0 or plafond >= masse else Pieces.ROUGE, "shield"]], Pieces.VERT)
	# Conseil du recruteur sur le salaire : la case d'ouverture conseillée (sous sa demande), sur la durée qu'il veut.
	if not voulue.is_empty() and not paliers.is_empty():
		var cible_conseil := float(voulue.get("salaire", 0)) * .88
		var colonne_conseil := 0
		for i in paliers.size():
			if absf(float((paliers[i] as Dictionary).get("salaire", 0)) - cible_conseil) < absf(float((paliers[colonne_conseil] as Dictionary).get("salaire", 0)) - cible_conseil): colonne_conseil = i
		var rang_conseil := maxi(0, saisons.find(int(voulue.get("saisons", saisons.back()))))
		var zone_case := Rect2(x0 + colonne_conseil * (largeur + 12.0), y0 + rang_conseil * (hauteur + pas), largeur, hauteur)
		_conseil(fond, zone_case, "Transfert_contrat_conseil_salaire")
		fond.get_node("Transfert_contrat_conseil_salaire").set_meta("salaire", int((paliers[colonne_conseil] as Dictionary).get("salaire", 0)))
		fond.get_node("Transfert_contrat_conseil_salaire").set_meta("case", "Transfert_contrat_case_%d_%d" % [int(saisons[rang_conseil]), colonne_conseil])
	return posees

# --- Joueur libre : refus du marché et conditions de l'offre ----------------------------------------------------------------

const MOT_REFUS := {"match": "Match en cours", "calendrier": "Marché fermé", "ferme": "Fermé jusqu’à demain", "places": "Effectif complet",
	"caisse": "Trésorerie", "budget": "Hors budget", "retraite": "Fin de carrière", "role": "Rôle refusé", "ambition": "Vise plus haut"}
const ICONE_REFUS := {"match": "clock", "calendrier": "lock", "ferme": "lock", "places": "people", "caisse": "money", "budget": "shield", "retraite": "hourglass", "role": "flag", "ambition": "star"}
const ROLE_ICONE := {"titulaire": "ball", "rotation": "renew", "espoir": "school", "appoint": "people"}

## Refus du devis libre : une pastille rouge par raison (la raison complète en bulle) ; hors budget avec rallonge possible :
## « Demander … au conseil » en pastille cliquable (clic direct), puis la réponse du conseil en pastille.
static func _refus(app: Control, fond: Control, zone: Rect2, refus: Array, duree: int = 0) -> void:
	var x := 560.0
	var Budget: Script = load("res://ui/transfer_budget.gd")
	# Réponse du conseil gardée jusqu'à la prochaine page de transfert (le devis redemandé après elle remplace la réponse du moteur).
	if str(app.get("last_command")) == Budget.EXTENSION_COMMAND and not str(Budget.extension_answer(app)).is_empty(): T.cache(app)["rallonge"] = str(Budget.extension_answer(app))
	if T.cache(app).has("rallonge"):
		var reponse := str(T.cache(app).rallonge)
		if not reponse.is_empty():
			var accorde := reponse.begins_with("Le conseil accorde")
			x += T.pastille(fond, x, 20, "Rallonge accordée" if accorde else "Rallonge refusée", Pieces.VERT if accorde else Pieces.ROUGE, "check" if accorde else "glyphe:×", "Transfert_contrat_rallonge_reponse", Callable(), reponse) + 10.0
	for r: Variant in refus:
		if not r is Dictionary or x > zone.size.x - 140.0: continue
		var code := str(r.get("code", ""))
		var libelle := str(MOT_REFUS.get(code, "Refus"))
		if duree > 0 and code in ["budget", "caisse"]: libelle += " · %d saison%s" % [duree, "s" if duree > 1 else ""]
		x += T.pastille(fond, x, 20, libelle, Pieces.ROUGE, str(ICONE_REFUS.get(code, "warning")), "Transfert_contrat_refus_" + code, Callable(), str(r.get("raison", ""))) + 10.0
		var rallonge := int(r.get("rallonge", 0)) if r.get("rallonge") is int or r.get("rallonge") is float else 0
		if code == "budget" and rallonge > 0:
			var transfert: Dictionary = Budget.data(app.model)
			var ferme: String = Budget.extension_closed(transfert)
			var mot: String = Budget.extension_button(rallonge, transfert)
			# Clic direct : la demande part (mise en file par la coque si le moteur répond encore à un devis).
			var appel: Callable = Callable() if not ferme.is_empty() else func(): T.envoyer(app, Budget.EXTENSION_COMMAND, {"amount": rallonge, "confirmed": true})
			x += T.pastille(fond, x, 20, mot, Pieces.BLEU, "money", "Transfert_contrat_rallonge", appel) + 10.0

## Trois lignes de pastilles sous la grille, alignées sur ses colonnes : rôle promis (obligatoire), prime à la signature
## (crans), clause libératoire. Un clic applique le choix (la grille et l'accueil estimé se recalculent) ; l'enjeu se lit
## avant le clic par l'icône et la couleur, jamais par l'effet chiffré. Renvoie {role_manquant}.
static func _conditions(app: Control, fond: Control, zone: Rect2, d: Dictionary, player_id: String) -> Dictionary:
	var Role: Script = load("res://ui/role_contrat.gd")
	var Guidee: Script = load("res://ui/offre_guidee.gd")
	var c := T.conditions_libre(app, player_id)
	var p := T.personne(app, player_id)
	var x0 := 172.0
	var largeur := (zone.size.x - x0 - 26.0 - 12.0 * float(COLONNES - 1)) / float(COLONNES)
	# Petite fenêtre : rangées Rôle / Prime / Clause espacées pour que les cibles de 24 px ne se touchent pas (44 à 1920/2560) ;
	# le bloc remonte d'une partie de l'écart pour que la clause reste au-dessus de la masse salariale.
	var pas := maxf(44.0, C.reach(34.0) + 2.0)
	# Grille (cases de 92 px en petite fenêtre) finie à 396 ; trois rangées espacées de `pas` finies avant la masse (558).
	var y := 412.0 if C.dense() else 434.0
	var redessiner := func(): app._render()
	# Rôle promis : rôles que le club peut tenir (les autres barrés, raison en bulle) ; le rôle attendu porte un drapeau.
	var roles: Dictionary = {}
	var attendu := ""
	if p.get("roles") is Dictionary:
		attendu = str(p.roles.get("attendu", ""))
		if p.roles.get("liste") is Array:
			for r: Variant in p.roles.liste:
				if r is Dictionary: roles[str(r.get("role", ""))] = r
	var manque := str(c.role).is_empty() and not roles.is_empty()
	T.legende(fond, 26, y + 24, "Rôle promis", 140).add_theme_color_override("font_color", Pieces.ORANGE if manque else Charte.IVOIRE_2)
	for i in Role.ROLES.size():
		var role: String = Role.ROLES[i]
		var info: Dictionary = roles.get(role, {})
		var refuse := not str(info.get("refus", "")).is_empty()
		var choisi := str(c.role) == role
		var appel: Callable = Callable() if refuse else func():
			c.role = role
			redessiner.call()
		var mot: String = Role.libelle(role)
		var pose := T.pastille(fond, x0 + i * (largeur + 12.0), y, mot, Charte.IVOIRE_3 if refuse else Role.couleur(role), "glyphe:×" if refuse else ROLE_ICONE[role], "Transfert_contrat_role_" + role, appel, str(info.get("refus", "")))
		var pilule := fond.get_node_or_null("Transfert_contrat_role_" + role) as Control
		# Rôle que la hiérarchie du club lui donne : petit drapeau orange à droite de la pastille.
		if role == attendu and pose + 30.0 < largeur + 12.0:
			var drapeau := C.icon("flag", 20, Pieces.ORANGE)
			drapeau.name = "Transfert_contrat_role_attendu"
			fond.add_child(drapeau)
			D.place(drapeau, Rect2(x0 + i * (largeur + 12.0) + pose + 6.0, y + 7, 20, 20))
		if pilule != null:
			pilule.set_meta("choisi", choisi)
			pilule.modulate = Color.WHITE if choisi or (manque and not refuse) else Color(1, 1, 1, .5)
	# Prime à la signature : la prime de base puis les crans en plus (montant de notre engagement, exact).
	y += pas
	T.legende(fond, 26, y + 24, "Prime", 140)
	var offre: Dictionary = p.get("offre", {}) if p.get("offre") is Dictionary else {}
	var voulue: Dictionary = demande({}, d)
	var duree_voulue := maxi(1, int(voulue.get("saisons", 1)))
	var crans_par_duree: Dictionary = offre.get("crans", {})
	var crans: Array = crans_par_duree.get(str(duree_voulue), [0])
	var nombre_crans: int = crans_par_duree.get("3", [0]).size()
	var base := int(offre.get("primeBase", d.get("prime", 0)))
	# Prime en petite fenêtre : base, choisie, coût immédiat et sur la durée voulue (notre engagement, exact).
	var choisie := base + int(crans[int(c.cran)]) if int(c.cran) < crans.size() else base
	var semaines := maxi(1, int(offre.get("semaines", 46)))
	var budget_t: Dictionary = d.get("budget", {}) if d.get("budget") is Dictionary else {}
	_lien_fenetre(fond.get_parent() as Control, fond, Rect2(26, y, 140, 34), "Transfert_contrat_prime", "Prime à la signature", [
		[T.argent(base), "Prime de base", Charte.IVOIRE, "money"],
		[T.argent(choisie), "Coût immédiat", Pieces.ORANGE, "money"],
		[T.argent(choisie + int(voulue.get("salaire", 0)) * semaines * duree_voulue), "Coût total · %d saison%s" % [duree_voulue, "s" if duree_voulue > 1 else ""], Pieces.ORANGE, "rating"],
		[T.argent(int(budget_t.get("disponible", 0)) - choisie) if budget_t.has("disponible") else "—", "Reste du budget", Pieces.VERT if int(budget_t.get("disponible", 0)) >= choisie else Pieces.ROUGE, "shield"]], Pieces.ORANGE)
	# Conseil du recruteur : premier cran si le budget de transferts le permet (comme l'offre guidée).
	var cran_conseil := 1 if crans.size() > 1 and (budget_t.is_empty() or int(budget_t.get("disponible", 0)) - base >= 2 * int(crans[1])) else 0
	for i in mini(nombre_crans, COLONNES):
		var montant := base + int(crans[i]) if i < crans.size() else base
		var appel := func():
			c.cran = i
			redessiner.call()
		var pose_prime := T.pastille(fond, x0 + i * (largeur + 12.0), y, T.argent(montant), Pieces.ORANGE, "money", "Transfert_contrat_prime_%d" % i, appel)
		if i == cran_conseil and crans.size() > 1: _conseil(fond, Rect2(x0 + i * (largeur + 12.0), y, pose_prime, 34), "Transfert_contrat_conseil_prime")
		var pilule := fond.get_node_or_null("Transfert_contrat_prime_%d" % i) as Control
		if pilule != null:
			pilule.set_meta("choisi", int(c.cran) == i)
			pilule.set_meta("montant", montant)
			pilule.modulate = Color.WHITE if int(c.cran) == i else Color(1, 1, 1, .5)
	# Clause libératoire : sans, haute, moyenne, basse (montant en bulle).
	y += pas
	T.legende(fond, 26, y + 24, "Clause", 140)
	var niveaux: Array = []
	for cl: Variant in offre.get("clauses", []) if offre.get("clauses") is Array else []:
		if cl is Dictionary: niveaux.append(cl)
	if niveaux.is_empty(): niveaux = [{"niveau": "sans", "montant": 0}]
	for i in mini(niveaux.size(), COLONNES):
		var niveau := str(niveaux[i].get("niveau", "sans"))
		var appel := func():
			c.clause = niveau
			redessiner.call()
		var bulle := "" if niveau == "sans" else G.euros(int(niveaux[i].get("montant", 0)))
		var pose_clause := T.pastille(fond, x0 + i * (largeur + 12.0), y, str(Guidee.NOMS.get(niveau, niveau)), Guidee.COULEURS_CLAUSE.get(niveau, Charte.IVOIRE_2), "lock" if niveau != "sans" else "glyphe:–", "Transfert_contrat_clause_" + niveau, appel, bulle)
		# Conseil du recruteur (offre guidée) : jeune protégé (haute), trentenaire bradé (basse), sinon moyenne.
		var age := int(p.get("age", 25))
		if niveaux.size() > 1 and niveau == ("haute" if age <= 24 else "basse" if age >= 30 else "moyenne"): _conseil(fond, Rect2(x0 + i * (largeur + 12.0), y, pose_clause, 34), "Transfert_contrat_conseil_clause")
		var pilule := fond.get_node_or_null("Transfert_contrat_clause_" + niveau) as Control
		if pilule != null:
			pilule.set_meta("choisi", str(c.clause) == niveau)
			pilule.modulate = Color.WHITE if str(c.clause) == niveau else Color(1, 1, 1, .5)
	return {"role_manquant": manque}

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
	var pose := T.pastille(fond, 32, 40, mot, teinte, forme, "Transfert_contrat_ferme_etat")
	# Joueur libre après une rupture (D4) : plus de négociation avant la journée suivante.
	if rouge and T.libre(a): T.pastille(fond, 32 + pose + 12, 40, str(MOT_REFUS.ferme), Pieces.ROUGE, "lock", "Transfert_contrat_refus_ferme")
	var derniere := derniere_proposition(a)
	if not derniere.is_empty():
		T.legende(fond, 32, 150, "Dernière proposition", 400)
		T.chiffre(fond, 32, 210, "%d saison%s · %s" % [int(derniere.get("saisons", 0)), "s" if int(derniere.get("saisons", 0)) > 1 else "", G.salary(derniere.get("montant", 0))], Charte.IVOIRE, 56, 700)
	var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
	T.legende(fond, 32, 290, "Propositions", 300)
	T.propositions(fond, 260, 260, int(prop.get("n", 0)), int(prop.get("max", 3)), "Transfert_contrat_ferme_propositions")
	if rouge: T.pastille_reaction(fond, 32, 320, "agace", "Transfert_contrat_ferme_reaction")
