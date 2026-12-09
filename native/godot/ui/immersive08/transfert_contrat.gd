extends RefCounted
## A3 · « Contrat avec l'agent » — discussion sujet par sujet (image B choisie par Léo le 07/12/2026, fond sombre).
## Gauche, la discussion : en-tête (le joueur ; son agent, humeur, relation, caractère, réaction en trois mots), rangée des
## SUJETS (Salaire, Durée, puis pour un joueur libre Rôle promis, Prime, Clause), fil des répliques (nos offres et ses
## réponses, puis ce que le jeu sait de sa demande sur le sujet choisi : salaire et saisons demandés, rôle attendu), barre
## « Ta réplique » (réglages du sujet : montants − / + ou saisie comme FM, durée et rôle en boutons). Droite : récapitulatif
## du contrat, budget de transferts, masse salariale, refus du marché, et le seul bouton d'envoi « Envoyer l'offre ».
## Le moteur évalue l'offre ENTIÈRE (3 propositions par journée) : aucun accord sujet par sujet n'est inventé ; l'estimation
## (Bon accueil / Incertain / Mal parti) n'existe que pour le salaire × la durée (devis `salaireLibre`).
## Achat d'un joueur sous contrat : salaire et durée seulement (indemnité convenue en lecture). Rival en lice, perdu,
## rupture, abandon, accord : états fermés dans la barre de réplique. Briques de dessin : discussion_contrat.gd.
## Joker médical (`joker` : le blessé remplacé, dans les arguments puis dans l'affaire) : salaire seul, fin de contrat imposée,
## ni rôle, ni prime, ni clause ; plafond et refus de l'autre club tenus par le moteur.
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
const Reglage = preload("res://ui/immersive08/reglage_montant.gd")
const Dc = preload("res://ui/immersive08/discussion_contrat.gd")
const Salary = preload("res://ui/salary_display.gd")
const Jauges = preload("res://ui/immersive08/jauges_reglement.gd")

const K := Dc.COULEURS
const ROLE_COULEUR := {"titulaire": Color("5cb0f0"), "rotation": Color("b08cff"), "espoir": Color("4fd0c8"), "appoint": Color("abb7b1")}
const ROLE_ICONE := {"titulaire": "ball", "rotation": "renew", "espoir": "school", "appoint": "people"}
const MOT_REFUS := {"match": "Match en cours", "calendrier": "Marché fermé", "ferme": "Fermé jusqu’à la journée suivante", "places": "Effectif complet",
	"caisse": "Trésorerie", "budget": "Hors budget", "retraite": "Fin de carrière", "role": "Rôle refusé",
	"joker": "Joker fermé", "indisponible": "Indisponible", "plafond": "Plafond salarial", "non_forme": "Non-JIFF complet", "refus_club": "Refus de son club", "gestion": "A2R", "ambition": "Vise plus haut"}
const ICONE_REFUS := {"match": "clock", "calendrier": "lock", "ferme": "lock", "places": "people", "caisse": "money", "budget": "shield", "retraite": "hourglass", "role": "flag",
	"joker": "lock", "indisponible": "lock", "plafond": "shield", "non_forme": "people", "refus_club": "lock", "gestion": "shield", "ambition": "star"}

## Gabarit (unités du cadre, 2248 de large) : discussion à gauche, récapitulatif à droite. La hauteur suit la place visible
## du corps de page (image B : fil et récapitulatif jusqu'en bas), 1000 au moins ; la barre « Ta réplique » garde sa hauteur,
## le fil prend le reste.
const Y_SUJETS := 166.0
const FIL_Y := 228.0
const H_BARRE := 254.0
## Marge laissée sous le cadre (unités), pour ne jamais faire défiler la page.
const MARGE_BAS := 20.0
const H_MAX := 1500.0
static var hauteur_cadre := T.HAUTEUR

static func discussion() -> Rect2:
	return Rect2(24, 8, 1640, hauteur_cadre - 100.0)

static func recap_zone() -> Rect2:
	return Rect2(1680, 8, 544, hauteur_cadre - 100.0)

static func barre_y() -> float:
	return discussion().size.y - H_BARRE

## Hauteur mesurée pour cette taille d'écran (après la première image), sinon 1000.
static func hauteur_memorisee(app: Control) -> float:
	var memo: Variant = app.get_meta("transfert_contrat_hauteur", {})
	var ecran := app.get_viewport().get_visible_rect().size if app.get_viewport() != null else Vector2.ZERO
	if memo is Dictionary and (memo as Dictionary).get("ecran") == ecran: return float(memo.h)
	return T.HAUTEUR

## Après la première image : place visible sous le cadre (bas du corps de page défilant). Une hauteur nouvelle est gardée pour
## cette taille d'écran et la page est redessinée une fois.
static func _mesurer(app: Control, cadre: Control, h: float) -> void:
	var arbre := cadre.get_tree() if cadre.is_inside_tree() else app.get_tree()
	if arbre == null: return
	var cadre_id := cadre.get_instance_id()
	arbre.process_frame.connect(func() -> void:
		var c := instance_from_id(cadre_id) as Control
		if c == null or not c.is_inside_tree() or not is_instance_valid(app): return
		var vue: Variant = app.get("body_scroll")
		if not vue is ScrollContainer or not (vue as Control).is_inside_tree() or (vue as Control).size.y <= 0: return
		var echelle := c.get_global_transform().get_scale().y * C.density
		if echelle <= 0.0: return
		var libre := ((vue as Control).get_global_rect().end.y - c.get_global_rect().end.y) / echelle - MARGE_BAS
		var nouvelle := clampf(floorf(h + libre), T.HAUTEUR, H_MAX)
		var ecran := app.get_viewport().get_visible_rect().size
		app.set_meta("transfert_contrat_hauteur", {"ecran": ecran, "h": nouvelle})
		if absf(nouvelle - h) > 4.0 and not app.waiting: app._render(), CONNECT_ONE_SHOT)

## Page et toile du Recrutement à la hauteur du cadre (sinon le bas sortirait de la zone de la page).
static func _agrandir_page(cadre: Control) -> void:
	var page := cadre.get_parent() as Control
	if page == null: return
	var besoin := (146.0 + hauteur_cadre) * C.density
	if page.size.y < besoin: page.size.y = besoin
	var toile := page.get_parent() as Control
	if toile != null and toile.custom_minimum_size.y < besoin: toile.custom_minimum_size.y = besoin

# --- Données ---------------------------------------------------------------------------------------------------------------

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

## Demande pour la durée choisie (devis `demandes` du moteur : jamais sous son minimum pour cette durée, la reprendre
## conclut) ; `voulues` garde les saisons qu'il demande. Sans `demandes` (ancien devis) : la demande telle quelle.
static func demande_duree(voulue: Dictionary, d: Dictionary, duree: int) -> Dictionary:
	if voulue.is_empty(): return voulue
	var r := voulue.duplicate()
	r["voulues"] = int(voulue.get("saisons", 0))
	var par: Variant = d.get("demandes")
	if duree <= 0 or not par is Dictionary or not ((par as Dictionary).has(str(duree)) or (par as Dictionary).has(duree)): return r
	var s := int((par as Dictionary).get(str(duree), (par as Dictionary).get(duree, 0)))
	if s <= 0: return r
	if s != int(voulue.get("salaire", 0)): r["hors"] = s > int(d.get("salaireMax", 100000))
	r["salaire"] = s
	r["saisons"] = duree
	return r

## Salaire de départ : la demande (exacte) pour la durée choisie, sinon le dernier palier ; borné.
static func salaire_depart(app: Control, d: Dictionary, voulue: Dictionary, libre: bool) -> int:
	var b := bornes_salaire(app, d, libre)
	var paliers: Array = d.get("paliers", []) if d.get("paliers") is Array else []
	var depart := int(voulue.get("salaire", 0)) if not voulue.is_empty() and not bool(voulue.get("hors", false)) else int((paliers.back() as Dictionary).get("salaire", 0)) if not paliers.is_empty() else int(b.min)
	return clampi(depart, int(b.min), int(b.max))

## Montant proposable pour reprendre la demande : son montant exact, sauf demande au-delà de la marge salariale ou du plafond
## (`hors`, devis du moteur) : le palier proposé à sa place (jamais un montant refusé au clic).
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

## Choix en cours de l'offre (salaire, durée, prime, clause, sujet ouvert ; le rôle reste dans T.conditions_libre), gardés
## par joueur le temps de l'affaire.
static func choix(app: Control, cle: String) -> Dictionary:
	var etat := T.cache(app)
	if not etat.has("fm"): etat["fm"] = {}
	if not (etat.fm as Dictionary).has(cle): etat.fm[cle] = {"salaire": -1, "duree": 0, "prime": -1, "clause": 0, "sujet": ""}
	return etat.fm[cle]

static func _offre_joueur(app: Control, player_id: String) -> Dictionary:
	var o: Variant = T.personne(app, player_id).get("offre")
	return o if o is Dictionary else {}

static func _bornes(v: Variant, repli: Dictionary) -> Dictionary:
	if v is Dictionary and (v as Dictionary).has("min") and (v as Dictionary).has("max"): return {"min": int(v.min), "max": int(v.max), "pas": maxi(1, int(v.get("pas", repli.get("pas", 1))))}
	return repli

## Bornes du moteur : salaire (`salaireLibre.bornes`, sinon plancher → `salaireMax` du devis ou 100 000), prime (`offre.primeBornes`), clause.
static func bornes_salaire(app: Control, d: Dictionary, libre: bool) -> Dictionary:
	var sl: Variant = d.get("salaireLibre")
	return _bornes(sl.get("bornes") if sl is Dictionary else null, {"min": plancher_hebdo(app, libre), "max": int(d.get("salaireMax", 100000)), "pas": 100})

static func bornes_prime(offre: Dictionary) -> Dictionary:
	return _bornes(offre.get("primeBornes"), {})

static func bornes_clause(offre: Dictionary) -> Dictionary:
	if bool(offre.get("clauseInterdite", false)): return {}
	return _bornes(offre.get("clauseBornes"), {})

## Conditions envoyées (rôle, prime au-dessus de la base, montant de clause) : même charge pour le devis et la proposition.
static func options(app: Control, player_id: String, c: Dictionary) -> Dictionary:
	var out := {}
	if c.has("joker"): return out
	var cond := T.conditions_libre(app, player_id)
	if str(cond.role) != "": out["role"] = str(cond.role)
	var offre := _offre_joueur(app, player_id)
	var bp := bornes_prime(offre)
	if not bp.is_empty() and int(c.prime) > int(bp.min): out["prime"] = int(c.prime)
	if not bornes_clause(offre).is_empty() and int(c.clause) > 0: out["clauseMontant"] = int(c.clause)
	return out

## Devis du moteur (lecture seule) pour le salaire choisi : {d, frais}. `frais` : celui des choix en cours (salaireLibre du
## salaire affiché, mêmes conditions) ; sinon le dernier devis reçu reste affiché le temps de la réponse.
static func devis_fm(app: Control, id: String, player_id: String, libre: bool, c: Dictionary) -> Dictionary:
	var payload := {}
	var opts := {}
	if libre:
		T._perimer_libres(app)
		opts = options(app, player_id, c)
		payload = opts.duplicate()
		if id.is_empty():
			payload["playerId"] = player_id
			if c.has("joker"): payload["joker"] = str(c.joker)
		else: payload["id"] = id
	else:
		payload = {"id": id}
	var salaire := int(c.salaire)
	if salaire > 0: payload["salaire"] = salaire
	var cle := "fm|%s|%s|%s" % [id, player_id, JSON.stringify(payload)]
	var valide := func(r: Dictionary) -> bool:
		if libre:
			if not bool(r.get("libre", false)) or str(r.get("playerId", "")) != player_id or (not id.is_empty() and str(r.get("id", "")) != id) or not T.memes_options(r.get("options", {}), opts): return false
			if (r.get("joker") is Dictionary) != c.has("joker") or (c.has("joker") and str(r.joker.get("blesseId", "")) != str(c.joker)): return false
		elif str(r.get("id", "")) != id: return false
		if not (r.get("paliers") is Array and not (r.paliers as Array).is_empty() and (r.paliers[0] as Dictionary).has("salaire")): return false
		var sl: Variant = r.get("salaireLibre")
		return (sl is Dictionary and int((sl as Dictionary).get("salaire", -1)) == salaire) if salaire > 0 else not r.has("salaireLibre")
	var recu: Dictionary = T.devis(app, cle, "affaire_devis_contrat", payload, valide)
	var etat := T.cache(app)
	var garde := "fm_dernier|%s|%s|%s" % [id, player_id, str(c.get("joker", ""))]
	if not recu.is_empty():
		etat.dernier[garde] = recu
		if not libre: etat.dernier["contrat|" + id] = recu
	return {"d": recu if not recu.is_empty() else etat.dernier.get(garde, {}), "frais": not recu.is_empty()}

## Rechargement en pleine négociation (joueur libre) : rôle promis, prime et clause de la dernière offre envoyée reviennent,
## gardés par le moteur dans l'affaire elle-même (offreGardee, envoyée avec la clé `memoriser`).
static func _reprendre_conditions(app: Control, a: Dictionary, c: Dictionary, player_id: String) -> void:
	c["repris"] = true
	var m: Variant = a.get("offreGardee")
	if not m is Dictionary: return
	var cond := T.conditions_libre(app, player_id)
	if str(cond.get("role", "")).is_empty() and not str(m.get("role", "")).is_empty(): cond.role = str(m.role)
	if int(c.prime) < 0 and (m.get("prime") is int or m.get("prime") is float): c.prime = int(m.prime)
	if int(c.clause) <= 0 and int(m.get("clauseMontant", 0)) > 0: c.clause = int(m.clauseMontant)

## Rôles proposables au joueur libre : {role: {refus}} et le rôle attendu (hiérarchie du club).
static func _roles(app: Control, player_id: String) -> Dictionary:
	var p := T.personne(app, player_id)
	var roles: Dictionary = {}
	var attendu := ""
	if p.get("roles") is Dictionary:
		attendu = str(p.roles.get("attendu", ""))
		if p.roles.get("liste") is Array:
			for r: Variant in p.roles.liste:
				if r is Dictionary: roles[str(r.get("role", ""))] = r
	return {"liste": roles, "attendu": attendu}

# --- Page ------------------------------------------------------------------------------------------------------------------

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var a := T.affaire(app, str(courant.get("id", "")))
	# Joueur libre sans affaire encore (D2 : elle naît à la première proposition) : la page vit du devis par joueur.
	var joker: Dictionary = a.get("joker") if a.get("joker") is Dictionary else {}
	var blesse := str(joker.get("blesseId", courant.get("joker", "")))
	var sans_affaire := a.is_empty() and not str(courant.get("player_id", "")).is_empty() and (not blesse.is_empty() or T.candidat_interclub(app, str(courant.get("player_id", ""))).is_empty())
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
	var en_lice := T.rival_en_lice(a)
	var ouvert := statut == "a_traiter" and etape == 3 and not en_lice
	var id := str(a.get("id", ""))
	var c := choix(app, "joker|%s|%s" % [blesse, player_id] if not blesse.is_empty() else player_id if libre else "achat|" + id)
	if not blesse.is_empty(): c["joker"] = blesse
	if libre and blesse.is_empty() and ouvert and not c.has("repris"): _reprendre_conditions(app, a, c, player_id)
	var lu :=devis_fm(app, id, player_id, libre, c) if ouvert else {"d": {}, "frais": false}
	var d: Dictionary = lu.d
	# Premiers réglages : la durée voulue et le salaire demandé (exact) ; la prime de base ; sans clause. Tant que le montant
	# n'a pas été touché (il vaut encore le dernier montant posé ici, `auto`), il suit la demande du rôle et de la durée.
	if ouvert and not d.is_empty():
		var voulue_base := demande(a, d)
		var saisons: Array = (d.get("saisons", [1, 2, 3]) if d.get("saisons") is Array else [1, 2, 3]).map(func(x): return int(x))
		if int(c.duree) not in saisons:
			c.duree = int(voulue_base.get("saisons", 0)) if int(voulue_base.get("saisons", 0)) in saisons else int(saisons.back()) if not saisons.is_empty() else 1
		if int(c.salaire) <= 0 or int(c.salaire) == int(c.get("auto", -1)):
			var depart := salaire_depart(app, d, demande_duree(voulue_base, d, int(c.duree)), libre)
			if depart != int(c.salaire):
				c.salaire = depart
				lu = devis_fm(app, id, player_id, libre, c)
				d = lu.d
			c["auto"] = int(c.salaire)
		var bp := bornes_prime(_offre_joueur(app, player_id))
		if libre and blesse.is_empty() and int(c.prime) < 0 and not bp.is_empty(): c.prime = int(bp.min)
	# Rupture avec l'agent ce jour (refus « ferme » du devis) : discussion close jusqu'à la journée suivante, jamais un
	# brouillon neuf aux réglages actifs ; l'affaire rompue du jour donne le fil et la dernière proposition.
	var raison_ferme := ""
	var refus_devis: Array = d.get("refus", []) if d.get("refus") is Array else []
	if ouvert and libre and refus_devis.any(func(r: Variant) -> bool: return r is Dictionary and str(r.get("code", "")) == "ferme"):
		ouvert = false
		statut = "refuse"
		for r: Variant in refus_devis:
			if r is Dictionary and str(r.get("code", "")) == "ferme": raison_ferme = str(r.get("raison", ""))
		if sans_affaire:
			for x: Variant in T.affaires(app):
				if x is Dictionary and T.libre(x) and str(x.get("playerId", "")) == player_id and str(x.get("statut", "")) == "refuse": a = x
	# Sujets : rôle promis d'abord tant qu'il manque (le moteur refuse une offre sans rôle), puis le salaire.
	# Joker : le devis (discussion ouverte) ou l'affaire donne la date de fin imposée et le club d'origine.
	if d.get("joker") is Dictionary: joker = d.joker
	if joueur.get("nom", "") == "" and d.get("joueur") is Dictionary: joueur = d.joueur
	var r_info := _roles(app, player_id) if libre and blesse.is_empty() else {"liste": {}, "attendu": ""}
	var cond := T.conditions_libre(app, player_id) if libre and blesse.is_empty() else {}
	var role_manquant := libre and str(cond.get("role", "")).is_empty() and not (r_info.liste as Dictionary).is_empty()
	var offre := _offre_joueur(app, player_id) if libre and blesse.is_empty() else {}
	var liste := _sujets(libre and blesse.is_empty(), offre)
	if not blesse.is_empty(): liste = liste.filter(func(s): return str(s.cle) == "salaire")
	var cles: Array = liste.map(func(s): return str(s.cle))
	if str(c.get("sujet", "")) not in cles: c["sujet"] = "role" if role_manquant else "salaire"
	var ag := Agent.de_joueur(app, player_id)
	var devis_nom: Dictionary = d if not d.is_empty() else T.cache(app).dernier.get("contrat|" + id, {})
	var nom_agent := str(devis_nom.get("agent", {}).get("nom", ag.get("nom", "Agent"))) if devis_nom.get("agent") is Dictionary else str(ag.get("nom", "Agent"))
	hauteur_cadre = hauteur_memorisee(app)
	D.place(cadre, Rect2(0, 146, T.LARGEUR, hauteur_cadre))
	_agrandir_page(cadre)
	_mesurer(app, cadre, hauteur_cadre)
	titre.text = "CONTRAT AVEC L’AGENT" if blesse.is_empty() else "JOKER MÉDICAL"
	T.frise(cadre.get_parent() as Control, T.ETAPES_LIBRE if libre else T.ETAPES_ACHAT, 1 if libre else 3)
	var reaction := str(a.get("reaction", "")) if a.get("reaction") != null else ""
	if statut == "perdu": reaction = ""
	var prop: Dictionary = a.get("propositions", d.get("propositions", {"n": 0, "max": 3})) if a.get("propositions") is Dictionary or d.get("propositions") is Dictionary else {"n": 0, "max": 3}
	# --- Discussion (gauche) ---
	var M := Dc.panneau(cadre, discussion(), "Transfert_contrat_discussion")
	var W := discussion().size.x
	var fiche_visage: Dictionary = ag if not ag.is_empty() else {"id": "agent-de-" + player_id, "nom": nom_agent, "age": 47}
	var vue_agent: Variant = T.personne(app, player_id).get("agent")
	var relation: Array = []
	var caractere := ""
	if vue_agent is Dictionary and not (vue_agent as Dictionary).is_empty():
		relation = load("res://ui/discussion_agent.gd").RELATIONS[clampi(int(vue_agent.get("cran", 2)), 0, 4)]
		caractere = str(vue_agent.get("caractere", ""))
	var origine: Variant = joker.get("origine")
	var club_joueur := {"libre": libre, "id": a.get("clubId", club.get("id")), "nom": str(club.get("nom", "—"))}
	if not blesse.is_empty() and origine != null: club_joueur = {"libre": false, "id": int(float(str(origine))), "nom": str(joker.get("origineNom", "—"))}
	Dc.entete(app, cadre, M, W, joueur, player_id, club_joueur,
		{"fiche": ag, "visage": fiche_visage, "nom": nom_agent, "reaction": reaction, "relation": relation, "caractere": caractere})
	# Demande de l'agent pour la durée choisie (moteur : devis `demandes`) ; ses saisons voulues restent dans `voulues`.
	var voulue := demande_duree(demande(a, d), d, int(c.duree))
	# Demande jamais sous le plancher hebdomadaire (le moteur refuserait ce montant) : le plancher à sa place.
	var plancher_v := int(bornes_salaire(app, d, libre).min)
	if int(voulue.get("salaire", 0)) > 0 and int(voulue.salaire) < plancher_v:
		voulue = voulue.duplicate()
		voulue["salaire"] = plancher_v
	var proposee := derniere_proposition(a)
	var mot_derniere := Salary.exact(proposee.get("montant", 0)) if not proposee.is_empty() else "—"
	var redessiner := func() -> void: app._render()
	var choisir := func(cle: String) -> void:
		c["sujet"] = cle
		redessiner.call()
	var discussion_ouverte := ouvert and not d.is_empty()
	Dc.sujets(M, Y_SUJETS, W, liste if discussion_ouverte else [], str(c.sujet), choisir, prop, {"cadre": cadre, "tuiles": [
		["%d / %d" % [int(prop.get("n", 0)), int(prop.get("max", 3))], "Propositions", Pieces.BLEU, "renew"],
		[mot_derniere, "Dernière proposition", Charte.IVOIRE, "mail"],
		[Salary.exact(voulue.get("salaire", 0)) if not voulue.is_empty() else "—", "Demande", Pieces.ORANGE, "money"]]})
	var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
	var ctx := {"nom_agent": nom_agent, "visage": fiche_visage, "nom_club": str(club_joueur.get("nom", "")) if not blesse.is_empty() else str(club.get("nom", "")), "club_id": a.get("clubId"), "reaction": reaction, "rival": T.rival_de(a)}
	var fin_joker := str(joker.get("fin", ""))
	Dc.fil(app, M, Rect2(24, FIL_Y, W - 48, barre_y() - FIL_Y - 14.0), echanges, ctx, _replique_agent(cadre, d, a, voulue, proposee, str(c.sujet), r_info, str(cond.get("role", "")), fin_joker) if discussion_ouverte else {})
	var barre := Rect2(24, barre_y(), W - 48, discussion().size.y - barre_y() - 16)
	var etat_page := {}
	if discussion_ouverte:
		etat_page = _replique(app, cadre, M, barre, a, d, bool(lu.frais), c, player_id, libre, prop, voulue, r_info, offre)
	elif ouvert:
		var erreur := str(app.last_error)
		if not erreur.is_empty() and not app.waiting: T.pastille(M, barre.position.x, barre.position.y + 20, erreur, Pieces.ROUGE, "warning", "Transfert_contrat_refus")
		else: T.pastille(M, barre.position.x, barre.position.y + 20, "Estimation du staff", Pieces.BLEU, "clock", "Transfert_contrat_attente")
	elif en_lice:
		T.bandeau_rival(app, M, barre, a, "contrat")
	elif statut == "perdu":
		T.ferme_perdu(app, M, Rect2(barre.position.x, barre.position.y, barre.size.x, minf(200.0, barre.size.y)), a, "contrat")
	else:
		_ferme(app, M, barre, a, statut, libre, raison_ferme, not blesse.is_empty())
	# --- Récapitulatif (droite) ---
	_recap(app, cadre, a, d, bool(lu.frais), c, player_id, libre, statut, etape, en_lice, discussion_ouverte, prop, voulue, proposee, cond, offre, choisir, etat_page, joker)
	var abandon: Callable = (func(): T.envoyer(app, "affaire_abandonner", {"id": id})) if statut == "a_traiter" and not id.is_empty() else Callable()
	var gauche := T.pied(app, cadre, "contrat", func(): Pages.retour(app), abandon, "Se retirer" if en_lice else "Abandonner")
	if (etape >= 4 or statut == "conclu") and statut not in ["perdu", "abandonne"]:
		T.action(cadre, Rect2(gauche - 340, T.PIED_Y, 320, 52), "Accord à signer →", "Transfert_contrat_suite", func(): T.ouvrir_affaire(app, a), true)
	# Pied posé par le kit sous un cadre de 1000 : il suit le bas du cadre.
	for nom: String in ["Transfert_contrat_retour", "Transfert_contrat_abandonner", "Transfert_contrat_suite"]:
		var b := cadre.get_node_or_null(nom) as Control
		if b != null: b.position.y += C.px(hauteur_cadre - T.HAUTEUR)
	var refus: Array = d.get("refus", []) if d.get("refus") is Array else []
	cadre.set_meta("page", {"etape": "contrat", "joueur": player_id, "sujet": str(c.sujet), "salaire": int(c.salaire), "duree": int(c.duree), "envoi": bool(etat_page.get("envoi", false)),
		"reaction": reaction, "statut": statut, "libre": libre, "joker": blesse, "affaire": id, "rival": str(T.rival_de(a).get("statut", "")),
		"refus": refus.map(func(r): return str((r as Dictionary).get("code", "")) if r is Dictionary else ""), "conditions": options(app, player_id, c) if libre else {}})

## Sujets de la discussion : salaire et durée ; joueur libre : rôle promis, prime, clause (absente pour un espoir en France).
static func _sujets(libre: bool, offre: Dictionary) -> Array:
	var liste: Array = []
	if libre: liste.append({"cle": "role", "mot": "Rôle promis", "icone": "flag", "couleur": K.role})
	liste.append({"cle": "salaire", "mot": "Salaire", "icone": "money", "couleur": K.salaire})
	liste.append({"cle": "duree", "mot": "Durée", "icone": "calendar", "couleur": K.duree})
	if libre:
		liste.append({"cle": "prime", "mot": "Prime", "icone": "money", "couleur": K.prime})
		if not bornes_clause(offre).is_empty(): liste.append({"cle": "clause", "mot": "Clause", "icone": "lock", "couleur": K.clause})
	return liste

## Réplique de l'agent sur le sujet choisi : seulement ce que le jeu sait de sa demande (salaire et saisons demandés, rôle
## attendu, rôles refusés) ; {} quand il n'a rien dit sur ce sujet (prime, clause).
static func _replique_agent(cadre: Control, d: Dictionary, a: Dictionary, voulue: Dictionary, proposee: Dictionary, sujet: String, r_info: Dictionary, cond_role: String = "", fin_joker: String = "") -> Dictionary:
	if sujet in ["salaire", "duree"]:
		if voulue.is_empty(): return {}
		if not fin_joker.is_empty():
			var mieux := (a.get("agent", {}) as Dictionary).get("demande") is Dictionary if a.get("agent") is Dictionary else false
			return {"titre": "Pas en dessous." if mieux else "Mon client demande", "pieces": [
				[Salary.exact(int(voulue.get("salaire", 0))), K.demande, "", "Transfert_contrat_demande_salaire", "", "chiffre"],
				["jusqu’au", K.texte_2, "", "", "", "mot"],
				[_jour(fin_joker), K.texte, "", "Transfert_contrat_demande_fin", "", "chiffre"]]}
		var saisons := int(voulue.get("saisons", 0))
		var saisons_possibles: Array = d.get("saisons", [1, 2, 3]) if d.get("saisons") is Array else [1, 2, 3]
		var salaire_demande := int(voulue.get("salaire", 0))
		var masse_actuelle: Variant = d.get("masse", {}).get("actuelle") if d.get("masse") is Dictionary else null
		var lien := func(bulle: Control) -> void:
			var h := bulle.size.y / C.density
			var l := bulle.size.x / C.density
			Dc.lien_fenetre(cadre, bulle, Rect2(0, 0, l * .55, h), "Transfert_contrat_demande_salaire", "Salaire " + G.salary_period(true), [
				[Salary.exact(salaire_demande) if salaire_demande > 0 else "—", "Demande", Pieces.ORANGE, "money"],
				[Salary.exact(proposee.get("montant", 0)) if not proposee.is_empty() else "—", "Ta proposition", Pieces.BLEU, "people"],
				[G.salary(masse_actuelle) if masse_actuelle != null else "—", "Masse salariale", Charte.IVOIRE, "rating"]], Pieces.BLEU)
			Dc.lien_fenetre(cadre, bulle, Rect2(l * .55, 0, l * .45, h), "Transfert_contrat_demande_saisons", "Durée du contrat", [
				["%d" % int(voulue.get("voulues", saisons)) if int(voulue.get("voulues", saisons)) > 0 else "—", "Saisons voulues", Pieces.VIOLET, "calendar"],
				["%d à %d" % [int(saisons_possibles.front()), int(saisons_possibles.back())] if saisons_possibles.size() > 1 else "%d" % int(saisons_possibles.front()) if not saisons_possibles.is_empty() else "—", "Possibles", Pieces.VERT, "people"],
				[str(proposee.get("saisons", "—")) if not proposee.is_empty() else "—", "Ta proposition", Pieces.BLEU, "flag"]], Pieces.BLEU)
		# Ce que dit l'agent : sa demande d'ouverture (devis), ou son minimum après une contre-demande (« Pas en dessous »).
		var contre := (a.get("agent", {}) as Dictionary).get("demande") is Dictionary if a.get("agent") is Dictionary else false
		return {"titre": "Pas en dessous." if contre else "Mon client demande", "lien": lien, "pieces": [
			[Salary.exact(salaire_demande), K.demande, "", "Transfert_contrat_demande_salaire", "", "chiffre"],
			["sur", K.texte_2, "", "", "", "mot"],
			["%d" % saisons, K.texte, "", "Transfert_contrat_demande_saisons", "", "chiffre"],
			["saison%s." % ("s" if saisons > 1 else ""), K.texte_2, "", "", "", "mot"]]}
	if sujet == "role":
		var Role: Script = load("res://ui/role_contrat.gd")
		var pieces: Array = []
		var attendu := str(r_info.get("attendu", ""))
		if not attendu.is_empty(): pieces.append([str(Role.libelle(attendu)), ROLE_COULEUR.get(attendu, K.role), str(ROLE_ICONE.get(attendu, "flag")), "Transfert_contrat_sujet_role_attendu", ""])
		for role: String in Role.ROLES:
			var info: Dictionary = (r_info.liste as Dictionary).get(role, {})
			if not str(info.get("refus", "")).is_empty(): pieces.append([str(Role.libelle(role)), Pieces.ROUGE, "glyphe:×", "Transfert_contrat_sujet_role_refus_" + role, str(info.refus)])
		# Réplique de l'agent : la question tant qu'aucun rôle n'est promis ; sinon le rôle promis face au rôle attendu.
		var promis := str(cond_role)
		var phrase := "Quel rôle pour lui ?"
		if not promis.is_empty():
			phrase = "Il espérait mieux." if not attendu.is_empty() and int(Role.rang(promis)) > int(Role.rang(attendu)) else "Ça lui va."
		return {"titre": phrase, "pieces": pieces}
	return {}

## Action d'un bouton de réglage : la valeur choisie, puis la page redessinée (le devis du moteur suit).
static func _regler(c: Dictionary, cle: String, valeur: Variant, redessiner: Callable) -> Callable:
	return func() -> void:
		c[cle] = valeur
		redessiner.call()

# --- Barre « Ta réplique » ------------------------------------------------------------------------------------------------

## Réglages du sujet choisi (salaire et durée vont ensemble : l'accueil estimé dépend des deux). Renvoie {envoi: bool, …}.
static func _replique(app: Control, cadre: Control, M: Control, zone: Rect2, a: Dictionary, d: Dictionary, frais: bool, c: Dictionary, player_id: String, libre: bool, prop: Dictionary, voulue: Dictionary, r_info: Dictionary, offre: Dictionary) -> Dictionary:
	var barre := D.rect(M, zone, Color.TRANSPARENT, 0)
	barre.name = "Transfert_contrat_grille"
	barre.set_meta("plancher", plancher_hebdo(app, libre))
	barre.set_meta("sujet", str(c.sujet))
	T.legende(barre, 4, 22, "Ta réplique", 300)
	var cartes := Rect2(0, 36, zone.size.x, zone.size.y - 36)
	var redessiner := func() -> void: app._render()
	var sl: Dictionary = d.get("salaireLibre", {}) if frais and d.get("salaireLibre") is Dictionary else {}
	var accueil: Dictionary = sl.get("accueil", {}) if sl.get("accueil") is Dictionary else {}
	var bs := bornes_salaire(app, d, libre)
	var saisons: Array = (d.get("saisons", [1, 2, 3]) if d.get("saisons") is Array else [1, 2, 3]).map(func(x): return int(x))
	# Repères du devis (paliers de salaire du staff, durées possibles) : lus par les tests et la visite filmée.
	barre.set_meta("paliers", (d.get("paliers", []) if d.get("paliers") is Array else []).map(func(p): return int((p as Dictionary).get("salaire", 0)) if p is Dictionary else 0))
	barre.set_meta("saisons", saisons)
	var devis_duree: Dictionary = (d.get("durees", {}) as Dictionary).get(str(c.duree), {}) if d.get("durees") is Dictionary else {}
	var refus_duree: Array = devis_duree.get("refus", []) if devis_duree.get("refus") is Array else []
	var financier: Array = refus_duree.filter(func(r: Variant) -> bool: return r is Dictionary and str(r.get("code", "")) in ["budget", "caisse"])
	match str(c.sujet):
		"role":
			_carte_role(app, barre, Rect2(0, cartes.position.y, minf(cartes.size.x, 1000.0), cartes.size.y), c, player_id, r_info, redessiner)
		"prime":
			_carte_prime(app, cadre, barre, Rect2(0, cartes.position.y, 860, cartes.size.y), d, c, offre, redessiner)
		"clause":
			_carte_clause(app, barre, Rect2(0, cartes.position.y, 980, cartes.size.y), c, offre, player_id, redessiner)
		_:
			var ls := 820.0
			_carte_salaire(app, barre, Rect2(0, cartes.position.y, ls, cartes.size.y), d, c, bs, sl, accueil, financier, voulue, str(c.sujet) == "salaire", redessiner)
			var droite := Rect2(ls + 16, cartes.position.y, cartes.size.x - ls - 16, cartes.size.y)
			if c.has("joker"): _carte_fin(app, barre, droite, d.joker if d.get("joker") is Dictionary else {})
			else: _carte_duree(barre, droite, c, saisons, accueil, voulue, str(c.sujet) == "duree", redessiner)
	var role_manquant := libre and str(T.conditions_libre(app, player_id).get("role", "")).is_empty() and not (r_info.liste as Dictionary).is_empty()
	var refus: Array = d.get("refus", []) if libre and d.get("refus") is Array else []
	var fermee := int(prop.get("n", 0)) >= int(prop.get("max", 3))
	var possible := frais and not role_manquant and refus.is_empty() and not fermee and financier.is_empty() and not sl.is_empty() and not bool(sl.get("a2r", false)) and int(c.salaire) >= int(bs.min) and int(c.salaire) <= int(bs.max) and int(c.duree) in saisons
	return {"envoi": possible, "refus": refus if not refus.is_empty() else refus_duree, "refus_duree": refus.is_empty(), "accueil": str(accueil.get(str(c.duree), ""))}

static func _carte_salaire(app: Control, barre: Control, zone: Rect2, d: Dictionary, c: Dictionary, bs: Dictionary, sl: Dictionary, accueil: Dictionary, financier: Array, voulue: Dictionary, choisie: bool, redessiner: Callable) -> void:
	var carte := Dc.carte(barre, zone, "Salaire " + G.salary_period(true), "money", K.salaire, choisie, "Transfert_contrat_carte_salaire")
	# Montant écrit = montant envoyé, dans l'unité choisie par le joueur (semaine, mois, an) ; − / + et saisie aussi.
	var reglage := Reglage.poser(app, carte, Rect2(20, 64, 380, 72), "Transfert_contrat_salaire", c, "salaire", bs, K.salaire, func(v: int) -> String: return Salary.exact_amount(v), false, 1, K, Salary.period)
	reglage.set_meta("accueil", str(accueil.get(str(c.duree), "")) if not accueil.is_empty() else "")
	var xa := 420.0
	var ya := 64.0 + 19.0
	# Estimation du staff (moteur) pour ce salaire × la durée choisie ; hors plafond ou hors budget à sa place.
	if bool(sl.get("a2r", false)):
		T.pastille(carte, xa, ya, "Hors plafond", Pieces.ROUGE, "lock", "Transfert_contrat_hors_plafond")
	elif not financier.is_empty():
		var f: Dictionary = financier[0]
		T.pastille(carte, xa, ya, str(MOT_REFUS.get(str(f.code), "Refus")), Pieces.ROUGE, str(ICONE_REFUS.get(str(f.code), "warning")), "Transfert_contrat_case_refus", Callable(), str(f.get("raison", "")))
	elif not accueil.is_empty() and accueil.has(str(c.duree)):
		T.pastille_accueil(carte, xa, ya, str(accueil[str(c.duree)]), "Transfert_contrat_accueil")
	else:
		T.pastille(carte, xa, ya, "…", Charte.IVOIRE_3, "clock", "Transfert_contrat_accueil_attente")
	# Raccourcis : reprendre sa demande (exacte) ; ouverture du recruteur (palier le plus proche de 88 % de sa demande, la
	# même ouverture que l'ancienne offre guidée : offre_guidee.gd). Ce n'est pas une offre que l'agent accepterait : son
	# estimation est celle du réglage (Mal parti le plus souvent), d'où le mot « Ouverture » et non plus « Conseil ».
	var paliers: Array = d.get("paliers", []) if d.get("paliers") is Array else []
	if voulue.is_empty() or paliers.is_empty(): return
	var y := 152.0
	var reprise := clampi(montant_case({"salaire": int((paliers.back() as Dictionary).get("salaire", 0))}, voulue, true), int(bs.min), int(bs.max))
	var mot_d := "Demande " + Salary.exact_amount(reprise)
	var ld := Kit.largeur(mot_d, 19) + 64.0
	var pd := Dc.choix(carte, Rect2(20, y, ld, 40), mot_d, K.demande, int(c.salaire) == reprise, "Transfert_contrat_demande_colonne", _regler(c, "salaire", reprise, redessiner), true, "", "arrow", 19)
	pd.set_meta("salaire", reprise)
	var cible := float(voulue.get("salaire", 0)) * .88
	var meilleur: Dictionary = paliers[0]
	for pal: Variant in paliers:
		if pal is Dictionary and absf(float(pal.get("salaire", 0)) - cible) < absf(float(meilleur.get("salaire", 0)) - cible): meilleur = pal
	var conseil := clampi(int(meilleur.get("salaire", 0)), int(bs.min), int(bs.max))
	var mot_c := "Ouverture " + Salary.exact_amount(conseil)
	var lc := Kit.largeur(mot_c, 19) + 64.0
	var pc := Dc.choix(carte, Rect2(20 + ld + 12, y, lc, 40), mot_c, K.conseil, int(c.salaire) == conseil, "Transfert_contrat_conseil_salaire", _regler(c, "salaire", conseil, redessiner), true, "", "target", 19)
	pc.set_meta("conseil", true)
	pc.set_meta("salaire", conseil)
	pc.set_meta("saisons", int(voulue.get("saisons", c.duree)))

static func _carte_duree(barre: Control, zone: Rect2, c: Dictionary, saisons: Array, accueil: Dictionary, voulue: Dictionary, choisie: bool, redessiner: Callable) -> void:
	var carte := Dc.carte(barre, zone, "Durée", "calendar", K.duree, choisie, "Transfert_contrat_carte_duree")
	var lx := minf(220.0, (zone.size.x - 40.0 - 12.0 * 2) / 3.0)
	for j in saisons.size():
		var s: int = saisons[j]
		var zx := 20.0 + j * (lx + 12.0)
		var pd := Dc.choix(carte, Rect2(zx, 64, lx, 64), "%d saison%s" % [s, "s" if s > 1 else ""], K.duree, int(c.duree) == s, "Transfert_contrat_duree_%d" % s, _regler(c, "duree", s, redessiner), true, "", "", 21)
		pd.set_meta("saisons", s)
		var acc := str(accueil.get(str(s), "")) if not accueil.is_empty() else ""
		pd.set_meta("accueil", acc)
		# Estimation du staff pour le salaire affiché et cette durée (moteur).
		if not acc.is_empty(): T.pastille_accueil(carte, zx, 144, acc, "Transfert_contrat_duree_%d_accueil" % s)
		if not voulue.is_empty() and int(voulue.get("voulues", voulue.get("saisons", 0))) == s:
			var lv := Kit.largeur("VOULUE", 14) + 18.0
			var v := D.rect(carte, Rect2(zx + lx - lv - 6, 52, lv, 24), K.demande, Charte.RAYON_PILULE)
			v.name = "Transfert_contrat_duree_voulue"
			D.text(v, 9, 17, "VOULUE", 14, K.encre, 800)

static func _jour(date: String) -> String:
	return date.substr(8, 2) + "/" + date.substr(5, 2) if date.length() >= 10 else "—"

## Joker médical : la date de fin ne se négocie pas.
static func _carte_fin(app: Control, barre: Control, zone: Rect2, joker: Dictionary) -> void:
	var carte := Dc.carte(barre, zone, "Fin de contrat", "lock", K.duree, false, "Transfert_contrat_carte_fin")
	var fin := str(joker.get("fin", ""))
	T.chiffre(carte, 24, 124, _jour(fin), K.texte, 52, 240).name = "Transfert_contrat_fin_date"
	var aujourdhui := str(app.model.get("meta", {}).get("calendarToday", ""))
	if fin.length() >= 10 and aujourdhui.length() >= 10:
		var semaines := ceili((Time.get_unix_time_from_datetime_string(fin) - Time.get_unix_time_from_datetime_string(aujourdhui)) / 604800.0)
		T.pastille(carte, 24, 150, "%d semaines" % semaines, Pieces.BLEU, "calendar", "Transfert_contrat_fin_semaines")

static func _carte_role(app: Control, barre: Control, zone: Rect2, c: Dictionary, player_id: String, r_info: Dictionary, redessiner: Callable) -> void:
	var Role: Script = load("res://ui/role_contrat.gd")
	var cond := T.conditions_libre(app, player_id)
	var manque := str(cond.get("role", "")).is_empty() and not (r_info.liste as Dictionary).is_empty()
	var carte := Dc.carte(barre, zone, "Rôle promis", "flag", K.conseil if manque else K.role, true, "Transfert_contrat_carte_role")
	var lr := minf(220.0, (zone.size.x - 40.0 - 12.0 * 3) / 4.0)
	for j in Role.ROLES.size():
		var role: String = Role.ROLES[j]
		var info: Dictionary = (r_info.liste as Dictionary).get(role, {})
		var refuse := not str(info.get("refus", "")).is_empty()
		var zr := Rect2(20 + j * (lr + 12.0), 70, lr, 64)
		var promettre := func() -> void:
			var premier := str(cond.get("role", "")).is_empty()
			cond.role = role
			# Première promesse : la discussion passe au salaire (le rôle reste modifiable par son sujet).
			if premier: c["sujet"] = "salaire"
			redessiner.call()
		var pr := Dc.choix(carte, zr, str(Role.libelle(role)), ROLE_COULEUR.get(role, K.role), str(cond.get("role", "")) == role, "Transfert_contrat_role_" + role, promettre, not refuse, str(info.get("refus", "")), str(ROLE_ICONE[role]), 21)
		pr.set_meta("refus", refuse)
		# Rôle que la hiérarchie du club lui donne : drapeau orange dans le coin.
		if role == str(r_info.get("attendu", "")):
			var drapeau := C.icon("flag", 18, K.conseil)
			drapeau.name = "Transfert_contrat_role_attendu"
			drapeau.tooltip_text = "Rôle attendu"
			carte.add_child(drapeau)
			D.place(drapeau, Rect2(zr.end.x - 24, zr.position.y + 6, 18, 18))

static func _carte_prime(app: Control, cadre: Control, barre: Control, zone: Rect2, d: Dictionary, c: Dictionary, offre: Dictionary, redessiner: Callable) -> void:
	var carte := Dc.carte(barre, zone, "Prime à la signature", "money", K.prime, true, "Transfert_contrat_carte_prime")
	var bp := bornes_prime(offre)
	if bp.is_empty():
		T.chiffre(carte, 24, 118, T.argent(d.get("prime", 0)), K.prime, 34, 360).name = "Transfert_contrat_prime_montant"
	else:
		if int(c.prime) < int(bp.min): c.prime = int(bp.min)
		Reglage.poser(app, carte, Rect2(20, 64, 380, 72), "Transfert_contrat_prime", c, "prime", bp, K.prime, func(v: int) -> String: return T.argent(v), false, int(bp.pas), K)
		# Conseil du recruteur : premier cran de la durée choisie si le budget de transferts le permet (offre guidée).
		var crans: Array = (offre.get("crans", {}) as Dictionary).get(str(c.duree), []) if offre.get("crans") is Dictionary else []
		var budget_t: Dictionary = d.get("budget", {}) if d.get("budget") is Dictionary else {}
		if crans.size() > 1 and (budget_t.is_empty() or int(budget_t.get("disponible", 0)) - int(bp.min) >= 2 * int(crans[1])):
			var montant := clampi(int(bp.min) + int(crans[1]), int(bp.min), int(bp.max))
			var mot := "Conseil " + T.argent(montant)
			var pc := Dc.choix(carte, Rect2(420, 80, Kit.largeur(mot, 19) + 64.0, 40), mot, K.conseil, int(c.prime) == montant, "Transfert_contrat_conseil_prime", _regler(c, "prime", montant, redessiner), true, "", "target", 19)
			pc.set_meta("conseil", true)
			pc.set_meta("montant", montant)
	var semaines := maxi(1, int(offre.get("semaines", 46)))
	var choisie := int(c.prime) if int(c.prime) >= 0 else int(d.get("prime", 0))
	var budget_p: Dictionary = d.get("budget", {}) if d.get("budget") is Dictionary else {}
	Dc.lien_fenetre(cadre, carte, Rect2(0, 0, 360, 56), "Transfert_contrat_prime", "Prime à la signature", [
		[T.argent(bp.get("min", d.get("prime", 0))), "Prime de base", Charte.IVOIRE, "money"],
		[T.argent(choisie), "Coût immédiat", Pieces.ORANGE, "money"],
		[T.argent(choisie + int(c.salaire) * semaines * int(c.duree)), "Coût total · %d saison%s" % [int(c.duree), "s" if int(c.duree) > 1 else ""], Pieces.ORANGE, "rating"],
		[T.argent(int(budget_p.get("disponible", 0)) - choisie) if budget_p.has("disponible") else "—", "Reste du budget", Pieces.VERT if int(budget_p.get("disponible", 0)) >= choisie else Pieces.ROUGE, "shield"]], Pieces.ORANGE)

static func _carte_clause(app: Control, barre: Control, zone: Rect2, c: Dictionary, offre: Dictionary, player_id: String, redessiner: Callable) -> void:
	var bc := bornes_clause(offre)
	var carte := Dc.carte(barre, zone, "Clause de départ" if bool(offre.get("clauseDepart", false)) else "Clause libératoire", "lock", K.clause, true, "Transfert_contrat_carte_clause")
	if bc.is_empty(): return
	Reglage.poser(app, carte, Rect2(20, 64, 380, 72), "Transfert_contrat_clause", c, "clause", bc, K.clause, func(v: int) -> String: return "Sans" if v <= 0 else T.argent(v), true, int(bc.pas), K)
	Dc.choix(carte, Rect2(420, 80, 110, 40), "Sans", K.salaire, int(c.clause) <= 0, "Transfert_contrat_clause_sans", _regler(c, "clause", 0, redessiner), true, "", "", 19)
	# Conseil du recruteur (offre guidée) : jeune protégé (haut), trentenaire bradé (bas), sinon entre les deux.
	var reperes: Array = offre.get("clauses", []) if offre.get("clauses") is Array else []
	var age := int(T.personne(app, player_id).get("age", 25))
	var niveau := "haute" if age <= 24 else "basse" if age >= 30 else "moyenne"
	for rep: Variant in reperes:
		if rep is Dictionary and str(rep.get("niveau", "")) == niveau and int(rep.get("montant", 0)) > 0:
			var montant := clampi(int(rep.montant), int(bc.min), int(bc.max))
			var mot := "Conseil " + T.argent(montant)
			var pc := Dc.choix(carte, Rect2(542, 80, Kit.largeur(mot, 19) + 64.0, 40), mot, K.conseil, int(c.clause) == montant, "Transfert_contrat_conseil_clause", _regler(c, "clause", montant, redessiner), true, "", "target", 19)
			pc.set_meta("conseil", true)
			pc.set_meta("montant", montant)

# --- Récapitulatif du contrat ---------------------------------------------------------------------------------------------

static func _recap(app: Control, cadre: Control, a: Dictionary, d: Dictionary, frais: bool, c: Dictionary, player_id: String, libre: bool, statut: String, etape: int, en_lice: bool, ouvert: bool, prop: Dictionary, voulue: Dictionary, proposee: Dictionary, cond: Dictionary, offre: Dictionary, choisir: Callable, etat_page: Dictionary, joker: Dictionary = {}) -> void:
	var R := Dc.panneau(cadre, recap_zone(), "Transfert_contrat_recap")
	var W := recap_zone().size.x
	var nous: Dictionary = app.model.get("club", {}) if app.model.get("club") is Dictionary else {}
	T.ecusson(app, R, Rect2(20, 22, 56, 56), nous.get("id"), str(nous.get("name", "")))
	var n := int(prop.get("n", 0))
	var mot := "Brouillon · tour 1" if n == 0 else "Tour %d" % mini(n + 1, int(prop.get("max", 3)))
	var teinte: Color = K.brouillon if n == 0 else K.reponse
	for cas: Array in [[en_lice, "Rival en lice", K.reponse], [statut == "perdu", "Perdu", K.ferme], [statut == "refuse", "Rupture", K.ferme],
			[statut == "abandonne", "Abandonnée", K.texte_3], [etape >= 4 or statut == "conclu", "Accord trouvé", K.accord]]:
		if bool(cas[0]):
			mot = str(cas[1])
			teinte = cas[2]
			break
	var l_statut := Dc.etiquette(R, W - 20, 22, mot, teinte, "Transfert_contrat_statut")
	D.text(R, 92, 44, "Offre de contrat" if joker.is_empty() else "Joker médical", 16, K.surtitre, 800, W - 120 - l_statut)
	D.text(R, 92, 78, str(nous.get("name", "")).to_upper(), 24, K.texte, 800, W - 112)
	D.line(R, Vector2(20, 100), Vector2(W - 20, 100), K.trait)
	# Lignes : choix en cours (discussion ouverte), sinon notre dernière proposition (salaire, durée).
	var lignes: Array = []
	var Role: Script = load("res://ui/role_contrat.gd")
	var sl: Dictionary = d.get("salaireLibre", {}) if frais and d.get("salaireLibre") is Dictionary else {}
	var accueil := str((sl.get("accueil", {}) as Dictionary).get(str(c.duree), "")) if sl.get("accueil") is Dictionary else ""
	var salaire := int(c.salaire) if ouvert else int(proposee.get("montant", 0))
	var duree := int(c.duree) if ouvert else int(proposee.get("saisons", 0))
	if libre and joker.is_empty():
		var role := str(cond.get("role", ""))
		lignes.append({"cle": "role", "titre": "Rôle promis", "icone": "flag", "couleur": ROLE_COULEUR.get(role, K.role), "valeur": str(Role.libelle(role)) if not role.is_empty() else "—", "actif": ouvert})
	lignes.append({"cle": "salaire", "titre": "Salaire " + G.salary_period(true), "icone": "money", "couleur": K.salaire, "valeur": Salary.exact_amount(salaire) if salaire > 0 else "—", "actif": ouvert,
		"pastille": [T.MOT_ACCUEIL.get(accueil, ""), T.COULEUR_ACCUEIL.get(accueil, Charte.IVOIRE_2), T.FORME_ACCUEIL.get(accueil, "")] if ouvert and not accueil.is_empty() else []})
	if joker.is_empty(): lignes.append({"cle": "duree", "titre": "Durée", "icone": "calendar", "couleur": K.duree, "valeur": ("%d saison%s" % [duree, "s" if duree > 1 else ""]) if duree > 0 else "—", "actif": ouvert})
	else: lignes.append({"cle": "fin", "titre": "Fin de contrat", "icone": "lock", "couleur": K.duree, "valeur": _jour(str(joker.get("fin", ""))), "actif": false})
	if libre and ouvert and joker.is_empty():
		var bp := bornes_prime(offre)
		var prime := int(c.prime) if int(c.prime) >= 0 else int(d.get("prime", bp.get("min", 0)))
		lignes.append({"cle": "prime", "titre": "Prime signature", "icone": "money", "couleur": K.prime, "valeur": T.argent(prime), "actif": true})
		if not bornes_clause(offre).is_empty():
			lignes.append({"cle": "clause", "titre": "Clause de départ" if bool(offre.get("clauseDepart", false)) else "Clause libératoire", "icone": "lock", "couleur": K.clause, "valeur": T.argent(int(c.clause)) if int(c.clause) > 0 else "Sans", "actif": true})
	elif not libre and int(a.get("indemnite", 0)) > 0:
		lignes.append({"cle": "indemnite", "titre": "Indemnité", "icone": "shield", "couleur": K.indemnite, "valeur": T.argent(a.get("indemnite", 0)), "actif": false})
	var y := Dc.recap(R, 108, W, lignes, str(c.get("sujet", "")) if ouvert else "", choisir if ouvert else Callable())
	y = maxf(y + 12.0, 430.0)
	var hors_plafond := bool(joker.get("horsPlafond", false))
	if joker.is_empty(): y = _budget(app, cadre, R, Rect2(16, y, W - 32, 92), d, c, a, libre) + 12.0
	_masse(app, cadre, R, Rect2(16, y, W - 32, 112), d, salaire if ouvert and not hors_plafond else 0)
	# La barre montre « avant › après » pour l'offre en cours (achat entre clubs : arrivée immédiate ou à la bascule ;
	# joker : la seule saison en cours, et rien à la masse s'il est hors plafond).
	var saisons := duree if joker.is_empty() else 1
	if ouvert and salaire > 0 and saisons > 0: Jauges.apres_signature(app, float(salaire), saisons, Jauges.local_de(app, player_id), str(d.get("arrivee", "immediate")) != "immediate", false, {}, hors_plafond)
	y += 124.0
	if hors_plafond:
		T.pastille(R, 16, y, "Hors plafond", Pieces.VERT, "shield", "Transfert_contrat_joker_hors_plafond")
		y += 44.0
	if not ouvert: return
	_refus(app, R, 16.0, y, W - 32.0, etat_page.get("refus", []), int(c.duree) if bool(etat_page.get("refus_duree", false)) else 0)
	var id := str(a.get("id", ""))
	var envoi := {"salaire": int(c.salaire), "saisons": int(c.duree)}
	if libre:
		envoi.merge(options(app, player_id, c))
		if id.is_empty():
			envoi["playerId"] = player_id
			if c.has("joker"): envoi["joker"] = str(c.joker)
		else: envoi["id"] = id
	else: envoi["id"] = id
	var possible := bool(etat_page.get("envoi", false))
	var resume := "%s · %d saison%s" % [Salary.exact(int(c.salaire)), int(c.duree), "s" if int(c.duree) > 1 else ""]
	if not joker.is_empty(): resume = "%s · %s" % [Salary.exact(int(c.salaire)), _jour(str(joker.get("fin", "")))]
	# Joueur libre : conditions de cette offre gardées par le moteur dans l'affaire, pour un rechargement en pleine
	# négociation (_reprendre_conditions).
	var envoyer := func() -> void: T.envoyer(app, "affaire_contrat", envoi.merged({"memoriser": true}) if libre and joker.is_empty() else envoi)
	var bouton := Dc.envoyer(R, Rect2(16, recap_zone().size.y - 92, W - 32, 76), possible, envoyer, resume)
	bouton.set_meta("envoi", envoi.duplicate())
	bouton.set_meta("salaire", int(c.salaire))
	bouton.set_meta("saisons", int(c.duree))
	bouton.set_meta("accueil", str(etat_page.get("accueil", "")))

## Budget de transferts : disponible / enveloppe (exacts : c'est le budget du manager), barre. Renvoie le bas du bloc.
static func _budget(app: Control, cadre: Control, parent: Control, zone: Rect2, d: Dictionary, c: Dictionary, a: Dictionary, libre: bool) -> float:
	var Budget: Script = load("res://ui/transfer_budget.gd")
	var budget: Dictionary = Budget.data(app.model)
	var bloc := D.rect(parent, zone, K.fond_2, Charte.RAYON_CARTE)
	bloc.name = "Transfert_commun_budget"
	var L := zone.size.x - 32.0
	T.legende(bloc, 16, 28, "Budget de transferts", L)
	if budget.is_empty():
		var caisse: Variant = app.model.get("finance", {}).get("cash")
		T.chiffre(bloc, 16, 70, G.euros(caisse) if caisse is int or caisse is float else "—", K.texte, 30, L)
	else:
		var total := int(Budget.season_total(budget))
		var reste := int(budget.get("disponible", 0))
		var dispo := T.chiffre(bloc, 16, 66, G.euros(reste), Pieces.TURQUOISE if reste > 0 else Pieces.ROUGE, 30, L)
		dispo.name = "Transfert_commun_budget_disponible"
		var l := minf(L, Charte.TITRE_EXTRA_ITALIQUE.get_string_size(dispo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(30))).x / C.density)
		T.texte(bloc, 16 + l + 8, 64, "/ " + G.euros(total), K.texte_3, 16, L - l - 8, HORIZONTAL_ALIGNMENT_LEFT, 600).name = "Transfert_commun_budget_enveloppe"
		var barre := D.rect(bloc, Rect2(16, 76, L, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		barre.name = "Transfert_commun_budget_barre"
		if total > 0 and reste > 0: D.rect(barre, Rect2(0, 0, maxf(8.0, L * clampf(float(reste) / float(total), 0.0, 1.0)), 8), Pieces.TURQUOISE, Charte.RAYON_PILULE)
	var budget_t: Dictionary = d.get("budget", {}) if d.get("budget") is Dictionary else {}
	var prime_t := int(c.prime) if libre and int(c.prime) >= 0 else int(d.get("prime", a.get("indemnite", 0)))
	Dc.lien_fenetre(cadre, bloc, Rect2(0, 0, zone.size.x, zone.size.y), "Transfert_contrat_transferts", "Budget de transferts", [
		[T.argent(budget_t.get("enveloppe", 0)) if budget_t.has("enveloppe") else "—", "Alloués par le conseil", Charte.IVOIRE, "shield"],
		[T.argent(budget_t.get("depense", 0)) if budget_t.has("depense") else "—", "Déjà engagé", Charte.IVOIRE_2, "lock"],
		[T.argent(prime_t), "Cette prime" if libre else "Indemnité", Pieces.TURQUOISE, "money"],
		[T.argent(int(budget_t.get("disponible", 0)) - prime_t) if budget_t.has("disponible") else "—", "Reste", Pieces.VERT if int(budget_t.get("disponible", 0)) >= prime_t else Pieces.ROUGE, "check"]], Pieces.TURQUOISE)
	return zone.end.y

## Masse salariale contre le plafond (montants exacts du budget du manager) : montant, barre (notre offre en jaune), marge.
static func _masse(app: Control, cadre: Control, parent: Control, zone: Rect2, d: Dictionary, offre: int) -> void:
	var fond := D.rect(parent, zone, K.fond_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_contrat_masse"
	var paie := P.payroll(app.model)
	var masse_hebdo: Variant = d.get("masse", {}).get("actuelle") if d.get("masse") is Dictionary else null
	var masse := float(masse_hebdo) if masse_hebdo is int or masse_hebdo is float else float(paie.players_weekly)
	var finance: Dictionary = app.model.get("finance", {}) if app.model.get("finance") is Dictionary else {}
	var budget: Variant = finance.get("budget")
	var plafond_annuel: Variant = (budget as Dictionary).get("plafondSalarial") if budget is Dictionary else null
	var L := zone.size.x - 32.0
	T.legende(fond, 16, 28, "Masse salariale " + G.salary_period(true), L)
	T.chiffre(fond, 16, 66, G.salary_amount(masse), Pieces.VIOLET, 30, L * .5).name = "Transfert_contrat_masse_montant"
	var barre := D.rect(fond, Rect2(16, 78, L, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	barre.name = "Transfert_contrat_masse_barre"
	# Plafond de la saison en cours (jauges réglementaires) ; sans règle de plafond, ni repère ni pastille.
	var jauges := Jauges.donnees(app)
	if Jauges.a_masse(jauges): plafond_annuel = jauges.seasons[0].cap
	var plafond := -1.0
	if plafond_annuel is int or plafond_annuel is float:
		# Base de 52 semaines, comme la masse (salaires hebdomadaires des contrats), le Budget et la jauge de la barre.
		plafond = float(plafond_annuel) / 52.0
		var total := maxf(plafond, masse + offre) * 1.06
		var marge := plafond - masse
		D.rect(barre, Rect2(0, 0, maxf(8.0, L * clampf(masse / total, 0.0, 1.0)), 8), Pieces.VIOLET, Charte.RAYON_PILULE)
		if offre > 0: D.rect(barre, Rect2(L * clampf(masse / total, 0.0, 1.0), 0, maxf(6.0, L * clampf(float(offre) / total, 0.0, 1.0)), 8), K.indemnite, Charte.RAYON_PILULE)
		D.rect(fond, Rect2(16 + L * clampf(plafond / total, 0.0, 1.0) - 2, 72, 4, 20), Charte.IVOIRE, 2).name = "Transfert_contrat_masse_plafond"
		var mot := "Marge " + G.salary_amount(marge) if marge > 0 else "Dépassé " + G.salary_amount(-marge)
		T.pastille(fond, zone.size.x - 16 - Pieces.largeur_pastille(mot, "shield"), 14, mot, Pieces.VERT if marge > 0 else Pieces.ROUGE, "shield", "Transfert_contrat_masse_marge")
	else:
		D.rect(barre, Rect2(0, 0, L * .6, 8), Pieces.VIOLET, Charte.RAYON_PILULE)
	if offre > 0:
		var ajout := "▲ " + Salary.exact_amount(offre)
		T.texte(fond, zone.size.x - 16, 104, ajout, K.indemnite, 17, L * .5, HORIZONTAL_ALIGNMENT_RIGHT, 700).name = "Transfert_contrat_masse_ajout"
	Dc.lien_fenetre(cadre, fond, Rect2(0, 0, zone.size.x, zone.size.y), "Transfert_contrat_masse", "Masse salariale " + G.salary_period(true), [
		[G.salary_amount(masse), "Actuelle", Charte.IVOIRE, "rating"],
		[G.salary_amount(masse + offre) if offre > 0 else "—", "Avec notre offre", Pieces.ORANGE, "money"],
		[G.salary_amount(plafond) if plafond > 0 else "—", "Plafond", Pieces.VERT if plafond < 0 or plafond >= masse else Pieces.ROUGE, "shield"]], Pieces.VERT)

## Refus du devis : une pastille rouge par raison (raison complète en bulle), sur deux rangées au plus ; hors budget avec
## rallonge possible : « Demander … au conseil » en clic direct, puis la réponse du conseil.
static func _refus(app: Control, fond: Control, x0: float, y0: float, limite: float, refus: Array, duree: int = 0) -> void:
	var Budget: Script = load("res://ui/transfer_budget.gd")
	if str(app.get("last_command")) == Budget.EXTENSION_COMMAND and not str(Budget.extension_answer(app)).is_empty(): T.cache(app)["rallonge"] = str(Budget.extension_answer(app))
	var pieces: Array = []
	if T.cache(app).has("rallonge"):
		var reponse := str(T.cache(app).rallonge)
		if not reponse.is_empty():
			var accorde := reponse.begins_with("Le conseil accorde")
			pieces.append(["Rallonge accordée" if accorde else "Rallonge refusée", Pieces.VERT if accorde else Pieces.ROUGE, "check" if accorde else "glyphe:×", "Transfert_contrat_rallonge_reponse", Callable(), reponse])
	for r: Variant in refus:
		if not r is Dictionary: continue
		var code := str(r.get("code", ""))
		var libelle := str(MOT_REFUS.get(code, "Refus"))
		if duree > 0 and code in ["budget", "caisse"]: libelle += " · %d saison%s" % [duree, "s" if duree > 1 else ""]
		pieces.append([libelle, Pieces.ROUGE, str(ICONE_REFUS.get(code, "warning")), "Transfert_contrat_refus_" + code, Callable(), str(r.get("raison", ""))])
		var rallonge := int(r.get("rallonge", 0)) if r.get("rallonge") is int or r.get("rallonge") is float else 0
		if code == "budget" and rallonge > 0:
			var transfert: Dictionary = Budget.data(app.model)
			var ferme: String = Budget.extension_closed(transfert)
			var appel: Callable = Callable() if not ferme.is_empty() else func(): T.envoyer(app, Budget.EXTENSION_COMMAND, {"amount": rallonge, "confirmed": true})
			pieces.append([Budget.extension_button(rallonge, transfert), Pieces.BLEU, "money", "Transfert_contrat_rallonge", appel, ""])
	var x := x0
	var y := y0
	for p: Array in pieces:
		var l := Pieces.largeur_pastille(str(p[0]), "x")
		if x > x0 and x + l > x0 + limite:
			if y > y0: break
			x = x0
			y += 44.0
		x += T.pastille(fond, x, y, str(p[0]), p[1], str(p[2]), str(p[3]), p[4], str(p[5])) + 10.0

# --- État fermé (rupture, abandon, accord) ------------------------------------------------------------------------------------

static func _ferme(app: Control, parent: Control, zone: Rect2, a: Dictionary, statut: String, libre: bool = false, raison: String = "", joker: bool = false) -> void:
	var fond := D.rect(parent, zone, K.fond_2, Charte.RAYON_CARTE, K.trait)
	fond.name = "Transfert_contrat_ferme"
	var rouge := statut == "refuse"
	var mot := "Rupture avec l’agent" if rouge else "Affaire abandonnée" if statut == "abandonne" else "Contrat trouvé"
	var teinte: Color = Pieces.ROUGE if rouge else Charte.IVOIRE_3 if statut == "abandonne" else Pieces.VERT
	var forme := "glyphe:×" if rouge or statut == "abandonne" else "check"
	var x := 24.0
	x += T.pastille(fond, x, 24, mot, teinte, forme, "Transfert_contrat_ferme_etat") + 12.0
	# Joueur libre après une rupture (D4) : plus de négociation avant la journée suivante.
	if rouge and (libre or T.libre(a)): x += T.pastille(fond, x, 24, str(MOT_REFUS.ferme), Pieces.ROUGE, "lock", "Transfert_contrat_refus_ferme", Callable(), raison) + 12.0
	if rouge: T.pastille_reaction(fond, x, 24, "agace", "Transfert_contrat_ferme_reaction")
	var derniere := derniere_proposition(a)
	if not derniere.is_empty():
		T.legende(fond, 24, 104, "Dernière proposition", 400)
		var mot_d := "%d saison%s · %s" % [int(derniere.get("saisons", 0)), "s" if int(derniere.get("saisons", 0)) > 1 else "", Salary.exact(derniere.get("montant", 0))]
		T.chiffre(fond, 24, 160, Salary.exact(derniere.get("montant", 0)) if joker else mot_d, K.texte, 44, 760)
	var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
	T.legende(fond, 860, 104, "Propositions", 300)
	T.propositions(fond, 860, 126, int(prop.get("n", 0)), int(prop.get("max", 3)), "Transfert_contrat_ferme_propositions")
