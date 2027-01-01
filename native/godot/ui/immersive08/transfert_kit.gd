extends RefCounted
## Briques communes des écrans de transfert « un écran par offre » (décision de Léo du 29/11/2026, maquettes
## temp/maquettes-transferts : opt-1 pour la base, opt-2 pour le fil des échanges, opt-3 pour la réaction de l'agent).
## Pages : `affaires`, `offre_club` (A1), `reponse_club` (A2), `contrat_agent` (A3), `accord` (A4), `offre_recue` (V1),
## enregistrées dans recruitment_pages.gd. Chaque page se pose dans le cadre de la sous-page (2248 × 1000 unités) :
## bandeau budget en haut, fil des échanges à gauche, bandeau joueur puis corps à droite, pied (Retour / Abandonner).
## Règles de Léo : aucune phrase d'aide (pastilles, chiffres, icônes), couleur de sens par donnée jamais seule, un clic
## choisit et envoie (aucun bouton Confirmer), aucun effet exact avant d'agir (seuls le budget, ce que dit le club ou
## l'agent et les montants des paliers sont chiffrés). Noms de nœuds stables `Transfert_<étape>_<id>`.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const G = preload("res://ui/game_skin.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const CarteClub = preload("res://ui/carte_club_survol.gd")
const Link = preload("res://ui/entity_link.gd")
const Notation = preload("res://ui/notation_staff.gd")

const LARGEUR := 2248.0
const HAUTEUR := 1000.0
## Colonne du fil des échanges (gauche) et corps de la page (droite), unités du cadre.
const FIL := Rect2(24, 96, 520, 806)
const CORPS_X := 560.0
const CORPS_L := 1664.0
## Le cadre suit la place visible sous le titre (plus de vide en bas sur les grands écrans), HAUTEUR au moins, jamais
## assez pour faire défiler la page. Hauteur du cadre de la page en cours ; le pied reste à son bas.
const H_MAX := 1500.0
const MARGE_BAS := 20.0
static var hauteur := HAUTEUR

static func pied_y() -> float:
	return hauteur - 76.0

## Pose le cadre à la hauteur mesurée pour cette taille d'écran (HAUTEUR à la première image) et renvoie le supplément.
static func poser_cadre(app: Control, cadre: Control) -> float:
	var memo: Variant = app.get_meta("transfert_hauteur", {})
	var ecran := app.get_viewport().get_visible_rect().size if app.get_viewport() != null else Vector2.ZERO
	hauteur = float(memo.h) if memo is Dictionary and (memo as Dictionary).get("ecran") == ecran else HAUTEUR
	D.place(cadre, Rect2(0, 146, LARGEUR, hauteur))
	# Page et toile du Recrutement à la hauteur du cadre (sinon le bas sortirait de la zone de la page).
	var page := cadre.get_parent() as Control
	if page != null:
		var besoin := (146.0 + hauteur) * C.density
		if page.size.y < besoin: page.size.y = besoin
		var toile := page.get_parent() as Control
		if toile != null and toile.custom_minimum_size.y < besoin: toile.custom_minimum_size.y = besoin
	_mesurer(app, cadre, hauteur)
	return hauteur - HAUTEUR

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
		var libre_sous := ((vue as Control).get_global_rect().end.y - c.get_global_rect().end.y) / echelle - MARGE_BAS
		var nouvelle := clampf(floorf(h + libre_sous), HAUTEUR, H_MAX)
		var ecran := app.get_viewport().get_visible_rect().size
		app.set_meta("transfert_hauteur", {"ecran": ecran, "h": nouvelle})
		if absf(nouvelle - h) > 4.0 and not app.waiting: app._render(), CONNECT_ONE_SHOT)

const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const ETAPES_ACHAT := ["Offre", "Réponse", "Contrat", "Accord"]
const ETAPES_VENTE := ["Offre reçue", "Réponse", "Vente conclue"]
const PAGES_ACHAT := ["offre_club", "reponse_club", "contrat_agent", "accord"]
## Joueur libre (sans club, marché des pistes) : pas d'offre au club, l'affaire commence au contrat (étape 3 du moteur).
const ETAPES_LIBRE := ["Contrat", "Accord"]
const COULEUR_INDEMNITE := {"prudent": Pieces.TURQUOISE, "equitable": Pieces.VERT, "genereux": Pieces.BLEU}
const MOT_INDEMNITE := {"prudent": "Prudent", "equitable": "Équitable", "genereux": "Généreux"}
const ICONE_INDEMNITE := {"prudent": "shield", "equitable": "rating", "genereux": "money"}
const COULEUR_ACCUEIL := {"bon": Pieces.VERT, "incertain": Pieces.ORANGE, "mal": Pieces.ROUGE}
const MOT_ACCUEIL := {"bon": "Bon accueil", "incertain": "Incertain", "mal": "Mal parti"}
const FORME_ACCUEIL := {"bon": "check", "incertain": "glyphe:~", "mal": "glyphe:×"}
const COULEUR_REACTION := {"satisfait": Pieces.VERT, "reserve": Pieces.ORANGE, "agace": Pieces.ROUGE}
const MOT_REACTION := {"satisfait": "Satisfait", "reserve": "Réservé", "agace": "Agacé"}
const FORME_REACTION := {"satisfait": "check", "reserve": "glyphe:~", "agace": "glyphe:×"}
const COULEUR_VALEUR := {"bonne_affaire": Pieces.VERT, "prix_juste": Pieces.BLEU, "chere": Pieces.ORANGE}
const MOT_VALEUR := {"bonne_affaire": "Bonne affaire", "prix_juste": "Prix juste", "chere": "Chère"}
const MOT_STATUT := {"a_traiter": "À traiter", "en_attente": "En attente", "reserve": "Réservé", "conclu": "Conclu", "perdu": "Perdu", "refuse": "Refusé", "abandonne": "Abandonné"}
## Estimation du staff face au rival (bruitée, jamais un chiffre) : bien placé (vert), incertain (orange), mal placé (perte).
const COULEUR_ESTIMATION := {"bon": Pieces.VERT, "incertain": Pieces.ORANGE, "mal": Charte.PERTE}
const MOT_ESTIMATION := {"bon": "Bien placé", "incertain": "Incertain", "mal": "Mal placé"}
const FORME_ESTIMATION := {"bon": "check", "incertain": "glyphe:~", "mal": "glyphe:×"}

# --- Lecture des données --------------------------------------------------------------------------------------------------

## État d'interface des écrans de transfert : devis gardés (le moteur les recalcule à chaque commande), filtres de la liste.
static func cache(app: Control) -> Dictionary:
	var etat: Variant = app.management_ui.get("transfert")
	if not etat is Dictionary:
		etat = {"devis": {}, "demande": {}, "dernier": {}, "avant": {}, "sens": "tous", "etat": "tous"}
		app.management_ui["transfert"] = etat
	return etat

static func oublier_devis(app: Control) -> void:
	var etat := cache(app)
	etat.devis.clear()
	etat.demande.clear()

static func vue(app: Control) -> Dictionary:
	var v: Variant = app.model.get("clubLife", {}).get("affairesTransferts")
	return v if v is Dictionary else {}

static func affaires(app: Control) -> Array:
	var liste: Variant = vue(app).get("affaires")
	return liste if liste is Array else []

static func affaire(app: Control, id: String) -> Dictionary:
	if id.is_empty(): return {}
	for a: Variant in affaires(app):
		if a is Dictionary and str(a.get("id", "")) == id: return a
	var recue: Variant = app.model.get("meta", {}).get("affaire")
	return recue if recue is Dictionary and str(recue.get("id", "")) == id else {}

## Affaire ouverte du joueur ou, pour une approche, son accord signé en attente d'arrivée.
static func affaire_du_joueur(app: Control, player_id: String, inclure_accord: bool = false) -> Dictionary:
	var ouverte: Dictionary = {}
	for a: Variant in affaires(app):
		if not a is Dictionary or str(a.get("playerId", "")) != player_id: continue
		if inclure_accord and bool(a.get("accordEnAttente", false)): return a
		if ouverte.is_empty() and str(a.get("statut", "")) in ["a_traiter", "en_attente", "reserve"]: ouverte = a
	return ouverte

static func vente(a: Dictionary) -> bool:
	return str(a.get("sens", "achat")) == "vente"

## Affaire d'un joueur libre (pas de club vendeur ni de rivaux ; « Prime » à la signature, jamais « indemnité »).
static func libre(a: Dictionary) -> bool:
	return bool(a.get("libre", false)) or (not a.is_empty() and int(float(str(a.get("clubId", 0)))) < 0 and not vente(a))

## Frise d'une affaire : 2 étapes pour un libre (étape moteur 3 → 1), 4 pour un achat entre clubs.
static func etapes_de(a: Dictionary) -> Array:
	return ETAPES_LIBRE if libre(a) else ETAPES_ACHAT

static func rang_frise(a: Dictionary, etape: int) -> int:
	return etape - 2 if libre(a) else etape

## Page de l'étape où en est l'affaire (refus à l'étape 1 : la réponse du club).
static func page_de(a: Dictionary) -> String:
	if vente(a): return "offre_recue"
	var etape := clampi(int(a.get("etape", 1)), 1, 4)
	# Perdue (un rival a pris le joueur) : l'état fermé vit sur la page de l'étape où l'affaire s'est jouée.
	if str(a.get("statut", "")) == "perdu": return "reponse_club" if etape <= 2 else "contrat_agent"
	if etape == 1 and not (a.get("echanges", []) as Array).is_empty(): etape = 2
	return PAGES_ACHAT[etape - 1]

## Ouvre la page de l'affaire (jamais de fenêtre) ; `retour` : page de retour {kind, …}.
static func ouvrir_affaire(app: Control, a: Dictionary, retour: Dictionary = {}) -> void:
	var args := {"id": str(a.get("id", "")), "player_id": str(a.get("playerId", "")), "seller_id": int(float(str(a.get("clubId", -1))))}
	if not retour.is_empty(): args["retour_page"] = retour
	ouvrir(app, page_de(a), args)

## Page de retour « d'où l'on vient » (Recrutement, fiche du joueur, courrier, contrats) : ← Retour et Échap remontent l'historique.
static func origine(app: Control) -> Dictionary:
	return {"kind": "origine", "route": str(app.route)}

## « Offres reçues → » : le flux des affaires. Une seule vente ouverte : l'écran Offre reçue (V1), dont le retour est l'écran d'origine ;
## sinon la liste filtrée sur les ventes (le retour de V1 est alors cette liste).
## `sens` : "vente" ou "tous" (« Affaires en cours »), gardé comme filtre de la liste.
static func ouvrir_liste(app: Control, sens: String = "vente") -> void:
	var etat := cache(app)
	etat["sens"] = sens
	etat["etat"] = "tous"
	if sens == "vente":
		var ouvertes: Array = affaires(app).filter(func(a: Variant) -> bool: return a is Dictionary and vente(a) and str(a.get("statut", "")) in ["a_traiter", "en_attente", "reserve"])
		if ouvertes.size() == 1:
			ouvrir_affaire(app, ouvertes[0], origine(app))
			return
	ouvrir(app, "affaires")

static func ouvrir(app: Control, page: String, args: Dictionary = {}) -> void:
	# Contrat avec l'agent (joueur libre ou achat à l'étape 3, hors joker médical) : négociation donnant-donnant (maquette B).
	if page == "contrat_agent" and _donnant(app, args): return
	oublier_devis(app)
	cache(app).erase("rallonge")
	load("res://ui/immersive08/recruitment_pages.gd").ouvrir(app, page, args)

static func _donnant(app: Control, args: Dictionary) -> bool:
	var NegoB: Script = load("res://ui/immersive08/nego_donnant.gd")
	if args.has("joker") or not NegoB.disponible(app): return false
	var id := str(args.get("id", ""))
	if not id.is_empty():
		var a := affaire(app, id)
		if a.is_empty() or bool(a.get("joker", false)) or str(a.get("statut", "")) != "a_traiter" or int(a.get("etape", 0)) != 3: return false
		if libre(a): id = ""
	return NegoB.ouvrir(app, str(args.get("player_id", "")), "recruit", id)

const DEVIS := ["affaire_devis", "affaire_devis_contrat"]

## Envoi d'une décision des écrans de transfert (case de salaire, offre, signature, abandon, rallonge…). Pendant la
## réponse d'un simple devis, la coque met la décision en file (le clic n'est pas perdu). Pendant une décision déjà
## partie (double clic rapide sur la même case, clic sur « Signer » puis « Abandonner »…), le second appui est ignoré
## sans fenêtre « Une décision est déjà en cours » : la réponse de la première reconstruit la page.
static func envoyer(app: Control, commande: String, payload: Dictionary) -> bool:
	if not is_instance_valid(app): return false
	if bool(app.get("waiting")):
		var file: Variant = app.get("queued_action")
		var en_file := file is Dictionary and not (file as Dictionary).is_empty()
		if en_file or (str(app.get("last_command")) not in DEVIS and str(app.get("last_command")) != "club_sheet"): return false
	return app._command(commande, payload)

## Devis d'une consultation du moteur (rien n'est écrit) : lu dans la réponse la plus récente, gardé pour les rendus
## suivants, demandé une seule fois sinon (la réponse reconstruit la page). `valide` reconnaît la bonne réponse.
static func devis(app: Control, cle: String, commande: String, payload: Dictionary, valide: Callable) -> Dictionary:
	var etat := cache(app)
	var recu: Variant = app.model.get("meta", {}).get("devis")
	if recu is Dictionary and valide.call(recu):
		etat.devis[cle] = recu
		etat.dernier[cle] = recu
	if etat.devis.has(cle): return etat.devis[cle]
	if not etat.demande.has(cle):
		etat.demande[cle] = true
		_demander.call_deferred(app, cle, commande, payload)
	# En attendant la réponse (rafraîchie à chaque étape) : le dernier devis reste affiché, la page ne clignote pas.
	return etat.dernier.get(cle, {})

## Consultation envoyée hors de toute réponse en cours : un clic rapide (prime puis clause) pendant le devis précédent
## ne doit pas ouvrir la fenêtre « Une décision est déjà en cours » ; la demande est oubliée et le rendu qui suit la
## réponse en cours la renvoie.
static func _demander(app: Control, cle: String, commande: String, payload: Dictionary) -> void:
	if not is_instance_valid(app): return
	if bool(app.get("waiting")):
		cache(app).demande.erase(cle)
		return
	app._command(commande, payload)

static func devis_offre(app: Control, player_id: String, seller_id: int) -> Dictionary:
	return devis(app, "offre|" + player_id, "affaire_devis", {"playerId": player_id, "sellerId": seller_id},
		func(d: Dictionary): return str(d.get("playerId", "")) == player_id and d.get("paliers") is Array and not (d.paliers as Array).is_empty() and (d.paliers[0] as Dictionary).has("indemnite"))

static func devis_contrat(app: Control, id: String) -> Dictionary:
	return devis(app, "contrat|" + id, "affaire_devis_contrat", {"id": id},
		func(d: Dictionary): return str(d.get("id", "")) == id and d.get("paliers") is Array and not (d.paliers as Array).is_empty() and (d.paliers[0] as Dictionary).has("salaire"))

## Conditions de l'offre à un joueur libre (rôle promis, cran de prime, clause), gardées par joueur le temps de l'affaire :
## {role: "" | titulaire…, cran: int, clause: "sans" | haute | moyenne | basse}.
static func conditions_libre(app: Control, player_id: String) -> Dictionary:
	var etat := cache(app)
	if not etat.has("libre"): etat["libre"] = {}
	if not (etat.libre as Dictionary).has(player_id): etat.libre[player_id] = {"role": "", "cran": 0, "clause": "sans"}
	return etat.libre[player_id]

## Le devis reçoit le cran choisi pour chiffrer chacune des durées.
static func options_libre(app: Control, player_id: String) -> Dictionary:
	var c := conditions_libre(app, player_id)
	var out := {}
	if str(c.role) != "": out["role"] = str(c.role)
	if int(c.cran) > 0: out["cran"] = int(c.cran)
	if str(c.clause) != "sans": out["clause"] = str(c.clause)
	return out

## Conditions de la proposition, avec la prime totale de sa durée.
static func charge_libre(app: Control, player_id: String, saisons: int = 3) -> Dictionary:
	var out := options_libre(app, player_id)
	var cran := int(out.get("cran", 0))
	out.erase("cran")
	var offre: Variant = personne(app, player_id).get("offre")
	if offre is Dictionary and cran > 0:
		var crans: Variant = (offre as Dictionary).get("crans", {}).get(str(clampi(saisons, 1, 3))) if (offre as Dictionary).get("crans") is Dictionary else null
		if crans is Array and cran < (crans as Array).size(): out["prime"] = int((offre as Dictionary).get("primeBase", 0)) + int(crans[cran])
	return out

## Devis d'un joueur libre : par affaire si elle existe, sinon par joueur (rien n'est écrit tant qu'aucune proposition ne part).
static func devis_libre(app: Control, id: String, player_id: String) -> Dictionary:
	_perimer_libres(app)
	var charge := options_libre(app, player_id)
	var payload := charge.duplicate()
	if id.is_empty(): payload["playerId"] = player_id
	else: payload["id"] = id
	var cle := "libre|%s|%s|%s" % [id, player_id, JSON.stringify(charge)]
	# Le temps que le devis des nouvelles conditions arrive, le dernier devis du joueur reste affiché (pas de clignotement :
	# les pastilles restent cliquables, l'accueil estimé se met à jour à la réponse).
	var recu := _devis_libre(app, cle, payload, id, player_id, charge)
	var etat := cache(app)
	if not recu.is_empty(): etat.dernier["libre_joueur|" + player_id] = recu
	return recu if not recu.is_empty() else etat.dernier.get("libre_joueur|" + player_id, {})

static func _devis_libre(app: Control, cle: String, payload: Dictionary, id: String, player_id: String, charge: Dictionary) -> Dictionary:
	return devis(app, cle, "affaire_devis_contrat", payload,
		func(d: Dictionary): return bool(d.get("libre", false)) and str(d.get("playerId", "")) == player_id and (id.is_empty() or str(d.get("id", "")) == id) 			and memes_options(d.get("options", {}), charge) and d.get("paliers") is Array and not (d.paliers as Array).is_empty())

## Les devis des joueurs libres ne valent que pour la journée (une rupture se rouvre ensuite) : oubliés quand la date change.
static func _perimer_libres(app: Control) -> void:
	var etat := cache(app)
	var meta: Dictionary = app.model.get("meta", {})
	var journee := "%s|%s|%s" % [str(meta.get("season", "")), str(meta.get("week", "")), str(meta.get("calendarToday", ""))]
	if str(etat.get("journee", journee)) != journee:
		for source: Dictionary in [etat.devis, etat.demande, etat.dernier]:
			for cle: Variant in source.keys():
				if str(cle).begins_with("libre"): source.erase(cle)
	etat["journee"] = journee

## Discussion rompue avec un joueur libre, encore fermée : le refus reste dans les affaires après la journée, seul le devis
## (consultation, rien n'est écrit, demandé une seule fois) dit s'il est toujours « ferme ».
static func rompue_libre(app: Control, player_id: String) -> bool:
	if not affaires(app).any(func(a: Variant) -> bool: return a is Dictionary and str(a.get("playerId", "")) == player_id and libre(a) and str(a.get("statut", "")) == "refuse"): return false
	if not (app.model.get("market", []) as Array).any(func(p: Variant) -> bool: return p is Dictionary and str(p.get("id", "")) == player_id): return false
	# Rendez-vous obligatoire en attente : le moteur refuserait la consultation (fenêtre d'erreur sans aucun clic).
	var reunions: Variant = app.model.get("clubLife", {}).get("clubMeetings", {})
	if reunions is Dictionary and (reunions.get("scene") is Dictionary or not (reunions.get("queue", []) as Array).is_empty()): return false
	var refus: Variant = devis_libre(app, "", player_id).get("refus")
	return refus is Array and (refus as Array).any(func(r: Variant) -> bool: return r is Dictionary and str(r.get("code", "")) == "ferme")

## Options rendues par le moteur (nombres relus en flottants) comparées à celles demandées.
static func memes_options(recues: Variant, voulues: Dictionary) -> bool:
	if not recues is Dictionary or (recues as Dictionary).size() != voulues.size(): return false
	for cle: String in voulues:
		if not (recues as Dictionary).has(cle): return false
		var v: Variant = voulues[cle]
		if (v is int or v is float) and int(float(str(recues[cle]))) != int(v): return false
		if v is String and str(recues[cle]) != v: return false
	return true

## Après une réponse du moteur (appelé par main_moteur.gd avant le rendu) : l'affaire change d'étape, la page suit ;
## un abandon revient à la liste ; les devis gardés sont oubliés (le jour, le budget et le vendeur ont pu changer).
static func apres_reponse(app: Control, commande: String, ok: bool) -> void:
	if not ok: return
	if commande not in ["affaire_devis", "affaire_devis_contrat"]: oublier_devis(app)
	var etat: Variant = app.management_ui.get("recrutement_page")
	if not etat is Dictionary or str(etat.get("kind", "")) not in load("res://ui/immersive08/recruitment_pages.gd").TRANSFERTS: return
	var recue: Variant = app.model.get("meta", {}).get("affaire")
	# Se retirer face à un rival en lice = affaire perdue : on reste sur l'état fermé (écusson du rival, « Perdu »).
	var perdue := recue is Dictionary and str((recue as Dictionary).get("statut", "")) == "perdu"
	if commande == "affaire_abandonner" and not perdue:
		# Joker médical abandonné : retour à son onglet.
		if recue is Dictionary and (recue as Dictionary).get("joker") is Dictionary: app.management_ui.erase("recrutement_page")
		else: app.management_ui.recrutement_page = {"kind": "affaires"}
	elif commande in ["affaire_devis", "affaire_offre", "affaire_accepter_demande", "affaire_contrat", "affaire_signer", "affaire_surencherir", "affaire_abandonner"] and recue is Dictionary:
		var courant: Dictionary = (etat as Dictionary)
		var suite := {"kind": page_de(recue), "id": str(recue.get("id", "")), "player_id": str(recue.get("playerId", "")), "seller_id": int(float(str(recue.get("clubId", -1))))}
		if courant.has("retour_page"): suite["retour_page"] = courant.retour_page
		if bool(courant.get("libre", false)): suite["libre"] = true
		app.management_ui.recrutement_page = suite

## Personne (notre effectif, marché, marché entre clubs) : sert au visage, à la lettre du staff et à l'ouverture de la fiche.
static func personne(app: Control, id: String) -> Dictionary:
	if id.is_empty(): return {}
	for source: String in ["squad", "market"]:
		for p: Variant in app.model.get(source, []):
			if p is Dictionary and str(p.get("id", "")) == id: return p
	var projetee: Dictionary = load("res://ui/prospect_profile.gd").projected_person(app, "interclub", id)
	if not projetee.is_empty(): return projetee
	# Candidat au joker médical : la ligne que le moteur présente pour le blessé.
	var Joker: Script = load("res://ui/immersive08/joker_medical_page.gd")
	for absent: Dictionary in Joker.absents(app.model):
		for candidat: Dictionary in absent.get("candidats", []):
			if str(candidat.get("playerId", "")) == id: return Joker._joueur(candidat)
	return {}

static func notre_joueur(app: Control, id: String) -> bool:
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return true
	return false

## Fiche complète du joueur : la nôtre ou celle du marché ; pour un joueur d'un autre club, son dossier (page du marché entre clubs).
static func ouvrir_fiche(app: Control, id: String, retour: String = "") -> void:
	if not load("res://ui/immersive08/fiche_commune.gd").trouver(app, id).is_empty():
		var cible := {"kind": "player", "id": id}
		if not retour.is_empty(): cible["retour"] = retour
		app.navigation_controller.open_entity(cible)
	else:
		load("res://ui/immersive08/recruitment_pages.gd").ouvrir_dossier(app, "interclub", id)

## Joueur sous contrat d'un autre club (marché entre clubs) : sa ligne {id, clubId, …}, ou {} (joueur libre, ou de chez nous).
static func candidat_interclub(app: Control, id: String) -> Dictionary:
	if id.is_empty() or notre_joueur(app, id): return {}
	var candidats: Variant = app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates")
	if not candidats is Array: return {}
	for c: Variant in candidats:
		if c is Dictionary and str(c.get("playerId", c.get("id", ""))) == id and c.get("clubId") != null: return c
	return {}

## « Approcher le joueur » : un joueur d'un autre club ouvre l'écran « Faire une offre » (le chemin normal), un joueur libre
## l'écran « Contrat avec l'agent » (affaire libre, créée à la première proposition). Une affaire ouverte reprend où elle en est.
static func approcher(app: Control, id: String, retour: Dictionary = {}) -> void:
	var candidat := candidat_interclub(app, id)
	var ouverte := affaire_du_joueur(app, id, true)
	if not ouverte.is_empty(): ouvrir_affaire(app, ouverte, retour)
	elif candidat.is_empty():
		var args := {"player_id": id, "libre": true}
		if not retour.is_empty(): args["retour_page"] = retour
		ouvrir(app, "contrat_agent", args)
	else:
		var args := {"player_id": id, "seller_id": int(float(str(candidat.get("clubId", -1))))}
		if not retour.is_empty(): args["retour_page"] = retour
		ouvrir(app, "offre_club", args)

static func ouvrir_club(app: Control, id: Variant) -> void:
	app.navigation_controller.open_entity({"kind": "club", "id": str(int(float(str(id))))})

# --- Formats --------------------------------------------------------------------------------------------------------------

static func date_courte(iso: Variant) -> String:
	var morceaux := str(iso).split("-")
	if morceaux.size() < 3: return "—"
	var mois := int(morceaux[1])
	var jour := int(morceaux[2].left(2))
	if mois < 1 or mois > 12: return "—"
	return "%s %s" % ["1er" if jour == 1 else str(jour), MOIS[mois - 1]]

static func jours_avant(app: Control, iso: Variant) -> int:
	var ref := str(app.model.get("meta", {}).get("calendarToday", ""))
	if ref.is_empty() or str(iso).is_empty() or iso == null: return -1
	var a := Time.get_unix_time_from_datetime_string(ref.left(10) + "T00:00:00")
	var b := Time.get_unix_time_from_datetime_string(str(iso).left(10) + "T00:00:00")
	return roundi((b - a) / 86400.0)

## Texte du moteur affiché sur les écrans de transfert (raisons, notes de période) : on écrit « transferts », jamais
## « mutations » (consigne de Léo du 08/12/2026). Remplacé à l'affichage seulement : les textes enregistrés dans la
## carrière (journal, courriers) restent ceux du moteur, pour le rejeu.
static func sans_mutations(texte: String) -> String:
	return texte.replace("mutations", "transferts").replace("Mutations", "Transferts").replace("mutation", "transfert").replace("Mutation", "Transfert")

static func argent(v: Variant) -> String:
	return G.euros(v)

## Montant d'un échange : indemnité en euros, salaire à la semaine.
static func montant(e: Dictionary) -> String:
	# Salaire d'un échange de contrat : le montant exact envoyé ou dit (jamais arrondi à la centaine).
	if str(e.get("unite", "eur")) == "eur_sem": return load("res://ui/salary_display.gd").exact(e.get("montant", 0))
	return G.euros(e.get("montant", 0))

static func initiales(nom: String) -> String:
	var lettres := ""
	for mot: String in nom.split(" ", false):
		if mot.length() > 2 and lettres.length() < 3: lettres += mot.left(1).to_upper()
	return lettres if not lettres.is_empty() else "XV"

## Club (identité de l'écusson) : ligne de classement connue, sinon nom et initiales.
static func club_vue(app: Control, id: Variant, nom: String) -> Dictionary:
	var ligne: Dictionary = CarteClub.ligne(app.model, CarteClub.cle(id))
	if not ligne.is_empty() and ligne.row is Dictionary: return ligne.row
	# Hors des classements publiés : le catalogue des clubs (mêmes couleurs, même forme et mêmes initiales que la fiche du club).
	if id != null and str(id) != "":
		var numero := int(float(str(id)))
		for club: Variant in app.catalogue:
			if club is Dictionary and int(club.get("id", -1)) == numero: return club
		var propre: Variant = app.model.get("club")
		if propre is Dictionary and int(propre.get("id", -1)) == numero: return propre
	return {"id": id, "name": nom, "abbr": initiales(nom)}

static func classement(app: Control, id: Variant) -> Dictionary:
	var ligne: Dictionary = CarteClub.ligne(app.model, CarteClub.cle(id))
	if ligne.is_empty() or not ligne.row is Dictionary: return {}
	return {"rang": int(ligne.row.get("rank", ligne.row.get("position", 0))), "points": int(ligne.row.get("points", 0))}

# --- Pièces ---------------------------------------------------------------------------------------------------------------

## Texte courant DM Sans.
static func texte(parent: Node, x: float, base: float, valeur: String, couleur: Color = Charte.IVOIRE, taille: int = 18, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, poids: int = 500) -> Label:
	return D.text(parent, x, base, valeur, taille, couleur, poids, largeur, align, true)

## Chiffre en grand (Barlow extra-gras italique) : montants, comptes.
static func chiffre(parent: Node, x: float, base: float, valeur: String, couleur: Color = Charte.IVOIRE, taille: int = 30, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var etiquette := D.text(parent, x, base, valeur, taille, couleur, 800, largeur, align)
	etiquette.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	return etiquette

## Chiffre barré (ancienne valeur) : le montant en gris et un trait à sa mesure. Renvoie la largeur posée.
static func chiffre_barre(parent: Control, x: float, base: float, valeur: String, taille: int = 28) -> Label:
	var etiquette := chiffre(parent, x, base, valeur, Charte.IVOIRE_3, taille, 260)
	var largeur := Charte.TITRE_EXTRA_ITALIQUE.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density
	etiquette.set_meta("largeur", largeur)
	D.line(parent, Vector2(x, base - taille * .34), Vector2(x + largeur, base - taille * .34), Charte.IVOIRE_3, 2)
	return etiquette

## Étiquette de colonne (petites capitales ivoire-3).
static func legende(parent: Node, x: float, base: float, valeur: String, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return D.text(parent, x, base, valeur.to_upper(), 18, Charte.IVOIRE_3, 600, largeur, align)

## Pastille d'état : pilule teintée, forme (icône ou « glyphe:x ») puis mot. Renvoie sa largeur.
static func pastille(parent: Node, x: float, y: float, mot: String, couleur: Color, forme: String = "", id: String = "", action: Callable = Callable(), bulle: String = "") -> float:
	if not forme.begins_with("glyphe:"): return Pieces.pastille(parent, x, y, mot, forme, id, bulle, couleur, Charte.PANNEAU_3, action)
	var largeur := Pieces.largeur_pastille(mot, "x")
	var pilule := D.rect(parent, Rect2(x, y, largeur, 34), Charte.PANNEAU_3.lerp(couleur, .16), Charte.RAYON_PILULE)
	pilule.name = id if not id.is_empty() else "Pastille_" + mot.validate_node_name()
	var signe := D.text(pilule, 20, 25, forme.substr(7), 24, couleur, 800, 0, HORIZONTAL_ALIGNMENT_CENTER)
	signe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texte_mot := D.text(pilule, 37, 24, mot, 18, couleur, 600, largeur - 43, HORIZONTAL_ALIGNMENT_LEFT, true)
	texte_mot.name = pilule.name + "Texte"
	if not bulle.is_empty():
		pilule.mouse_filter = Control.MOUSE_FILTER_STOP
		pilule.tooltip_text = bulle
	if action.is_valid(): Pieces.rendre_cliquable(pilule, Vector2(largeur, 34), action, pilule.name + "Lien", mot, bulle, Charte.RAYON_PILULE)
	return largeur

## Pastille du mot d'un barème : « Prudent / Équitable / Généreux » (indemnité), « Bon accueil / Incertain / Mal parti ».
static func pastille_indemnite(parent: Node, x: float, y: float, cle: String, id: String = "") -> float:
	return pastille(parent, x, y, str(MOT_INDEMNITE.get(cle, "")), COULEUR_INDEMNITE.get(cle, Charte.IVOIRE_2), str(ICONE_INDEMNITE.get(cle, "")), id)

static func pastille_accueil(parent: Node, x: float, y: float, cle: String, id: String = "") -> float:
	return pastille(parent, x, y, str(MOT_ACCUEIL.get(cle, "")), COULEUR_ACCUEIL.get(cle, Charte.IVOIRE_2), str(FORME_ACCUEIL.get(cle, "")), id)

## Réaction de l'agent en trois mots (opt-3) : Satisfait / Réservé / Agacé, couleur et forme.
static func pastille_reaction(parent: Node, x: float, y: float, cle: String, id: String = "") -> float:
	return pastille(parent, x, y, str(MOT_REACTION.get(cle, "—")), COULEUR_REACTION.get(cle, Charte.IVOIRE_3), str(FORME_REACTION.get(cle, "")), id)

## Valeur du joueur estimée par le staff : bonne affaire (vert) / prix juste (bleu) / chère (orange), jamais un prix.
static func pastille_valeur(parent: Node, x: float, y: float, cle: String, id: String = "") -> float:
	return pastille(parent, x, y, str(MOT_VALEUR.get(cle, "—")), COULEUR_VALEUR.get(cle, Charte.IVOIRE_2), "money", id)

# --- Concurrence : club rival dans l'affaire (option A du directeur, 30/11/2026) -------------------------------------------

## Le rival : {clubId, nom, etape 'club'|'contrat', statut 'en_lice'|'ecarte'|'gagne', estimation, montants, refus} ou {}.
static func rival_de(a: Dictionary) -> Dictionary:
	return a.get("rival") if a.get("rival") is Dictionary else {}

## Rival en lice : les actions de l'étape (offre, demande, contrat) attendent ; surenchérir ou se retirer.
static func rival_en_lice(a: Dictionary) -> bool:
	return str(rival_de(a).get("statut", "")) == "en_lice" and str(a.get("statut", "")) == "a_traiter"

static func pastille_estimation(parent: Node, x: float, y: float, cle: String, id: String = "") -> float:
	return pastille(parent, x, y, str(MOT_ESTIMATION.get(cle, "—")), COULEUR_ESTIMATION.get(cle, Charte.IVOIRE_3), str(FORME_ESTIMATION.get(cle, "")), id)

## Écusson cliquable vers la fiche du club (cible ≥ 48 unités : 24 px en 1280 × 720) ; `lettres` faux : sans initiales (petits écussons).
static func ecusson_lien(app: Control, parent: Control, zone: Rect2, id: Variant, nom_club: String, nom_noeud: String, lettres: bool = true) -> Button:
	var blason: Control = G.crest(club_vue(app, id, nom_club), C.px(zone.size.x), 7.5 if lettres else 999.0)
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)
	var bouton := Pieces.rendre_cliquable(blason, zone.size, func(): ouvrir_club(app, id), nom_noeud, nom_club, nom_club, Charte.RAYON_PILULE)
	bouton.set_meta("club", id)
	return bouton

## « En embuscade » + écussons des clubs gérés qui pourraient surgir (devis.embuscade) ; « Aucun » sinon. Jamais de montant.
static func embuscade(app: Control, parent: Control, x: float, y: float, d: Dictionary, prefixe: String) -> void:
	var rivaux: Array = d.get("rivaux", []) if d.get("rivaux") is Array else []
	if not bool(d.get("embuscade", not rivaux.is_empty())) or rivaux.is_empty():
		pastille(parent, x, y + 7, "Aucun", Charte.IVOIRE_3, "", "Transfert_%s_rivaux_aucun" % prefixe)
		return
	x += pastille(parent, x, y + 7, "En embuscade", Pieces.ORANGE, "target", "Transfert_%s_embuscade" % prefixe) + 18.0
	for rival: Variant in rivaux:
		if not rival is Dictionary: continue
		ecusson_lien(app, parent, Rect2(x, y - 1, 50, 50), rival.get("clubId"), str(rival.get("club", "")), "Transfert_%s_rival_%s" % [prefixe, str(rival.get("clubId", ""))], false)
		x += 62.0

## Bandeau du rival en lice : écusson et nom (fiche du club), « RIVAL », deux surenchères en clic direct (notre montant et
## l'estimation du staff ; refus = carte grisée avec infobulle). Jamais l'offre du rival. `page` : reponse | contrat.
static func bandeau_rival(app: Control, cadre: Control, zone: Rect2, a: Dictionary, page: String) -> Control:
	var r := rival_de(a)
	var id := str(a.get("id", ""))
	var fond := D.rect(cadre, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE, Pieces.ORANGE)
	fond.name = "Transfert_%s_rival" % page
	fond.set_meta("rival", r.get("clubId"))
	var nom_rival := str(r.get("nom", "—"))
	var carte_l := clampf((zone.size.x - 380.0) / 2.0 - 20.0, 300.0, 420.0)
	var gauche := zone.size.x - 24.0 - 2.0 * carte_l - 20.0
	# Colonne du rival : écusson (fiche du club) et « RIVAL » à sa droite, nom cliquable dessous.
	var cote := minf(120.0, zone.size.y - 130.0)
	ecusson_lien(app, fond, Rect2(28, 24, cote, cote), r.get("clubId"), nom_rival, "Transfert_%s_rival_ecusson" % page)
	pastille(fond, 28 + cote + 20, 24 + (cote - 34) / 2.0, "RIVAL", Pieces.ORANGE, "warning", "Transfert_%s_rival_mot" % page)
	var nom_l := minf(Kit.largeur(nom_rival, 26) + 16, gauche - 52.0)
	var lien := Kit.lien(fond, Rect2(24, 24 + cote + 16, nom_l, 52), nom_rival, func(): ouvrir_club(app, r.get("clubId")), "Transfert_%s_rival_nom" % page, 26)
	lien.add_theme_color_override("font_color", Charte.IVOIRE)
	var contrat := str(r.get("etape", "club")) == "contrat"
	var montants: Dictionary = r.get("montants", {}) if r.get("montants") is Dictionary else {}
	var estimation: Dictionary = r.get("estimation", {}) if r.get("estimation") is Dictionary else {}
	var refus: Dictionary = r.get("refus", {}) if r.get("refus") is Dictionary else {}
	for i in 2:
		var palier := "leger" if i == 0 else "fort"
		var zone_carte := Rect2(gauche + i * (carte_l + 20.0), 24, carte_l, zone.size.y - 48)
		var carte := D.rect(fond, zone_carte, Charte.PANNEAU_3, Charte.RAYON_CARTE)
		var nom_carte := "Transfert_%s_surencherir_%s" % [page, palier]
		carte.name = nom_carte + "_carte"
		var bloque: Variant = refus.get(palier)
		var actif := bloque == null or str(bloque).is_empty()
		carte.set_meta("palier", palier)
		carte.set_meta("estimation", str(estimation.get(palier, "")))
		carte.set_meta("refus", "" if actif else str(bloque))
		legende(carte, 22, 40, "Surenchérir · " + ("léger" if palier == "leger" else "fort"), carte_l - 40)
		var somme := int(montants.get(palier, 0))
		var mot_somme := G.salary(somme) if contrat else argent(somme)
		chiffre(carte, 22, 104, mot_somme, Charte.IVOIRE if actif else Charte.IVOIRE_3, 46, carte_l - 40).name = nom_carte + "_montant"
		var y_pastille := minf(124.0, zone_carte.size.y - 46.0)
		if actif:
			pastille_estimation(carte, 18, y_pastille, str(estimation.get(palier, "")), nom_carte + "_estimation")
			var bouton := Pieces.rendre_cliquable(carte, zone_carte.size, func(): envoyer(app, "affaire_surencherir", {"id": id, "palier": palier}), nom_carte, "Surenchérir · " + mot_somme, "", Charte.RAYON_CARTE)
			bouton.set_meta("palier", palier)
		else:
			carte.modulate = Color(1, 1, 1, .72)
			carte.tooltip_text = sans_mutations(str(bloque))
			carte.mouse_filter = Control.MOUSE_FILTER_STOP
			pastille(carte, 16, y_pastille, "Bloqué", Pieces.ROUGE, "lock", nom_carte + "_bloque", Callable(), sans_mutations(str(bloque)))
	return fond

## Affaire perdue (le rival a pris le joueur) : grand bandeau aux couleurs du rival, le joueur sous son nouveau maillot,
## écusson et nom du club (fiche du club), « PERDU ». `zone` basse (page Réponse du club) : mêmes pièces, plus petites.
static func ferme_perdu(app: Control, cadre: Control, zone: Rect2, a: Dictionary, page: String) -> Control:
	var r := rival_de(a)
	var club: Dictionary = club_vue(app, r.get("clubId"), str(r.get("nom", ""))) if not r.is_empty() else {}
	var fond := bandeau_club(cadre, zone, club)
	fond.name = "Transfert_%s_perdu" % page
	fond.set_meta("rival", r.get("clubId"))
	if r.is_empty():
		pastille(fond, 32, 32, "Perdu", Charte.PERTE, "glyphe:×", "Transfert_%s_perdu_etat" % page)
		return fond
	var h := zone.size.y
	var cote := minf(340.0, h - 40.0)
	var k := clampf(cote / 260.0, .8, 1.25)
	var haut := (h - cote) / 2.0
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	var x := 28.0 + maillot_et_visage(app, fond, Vector2(28, haut), cote, club, str(a.get("playerId", "")), joueur, Charte.PERTE) + 40.0
	# Écusson du club qui a pris le joueur, à droite.
	ecusson_lien(app, fond, Rect2(zone.size.x - cote - 36.0, haut, cote, cote), r.get("clubId"), str(r.get("nom", "")), "Transfert_%s_perdu_ecusson" % page)
	var place := zone.size.x - cote - 72.0 - x
	var milieu := h / 2.0
	var etat := D.rect(fond, Rect2(x, milieu - 92.0 * k, 150, 44), Charte.PERTE, Charte.RAYON_PILULE)
	etat.name = "Transfert_%s_perdu_etat" % page
	D.text(etat, 75, 32, "× PERDU", 26, Charte.ENCRE, 800, 150, HORIZONTAL_ALIGNMENT_CENTER).name = etat.name + "Texte"
	var nom_joueur := Kit.casse(str(joueur.get("nom", a.get("nom", ""))))
	texte(fond, x + 2, milieu - 2.0, "%s signe à" % nom_joueur, Charte.IVOIRE, roundi(28 * k), place, HORIZONTAL_ALIGNMENT_LEFT, 600)
	var nom_rival := str(r.get("nom", ""))
	var taille := roundi(54 * k)
	while taille > 30 and Charte.TITRE_FICHE.get_string_size(nom_rival.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density + 12.0 > place: taille -= 2
	var largeur := minf(place, Charte.TITRE_FICHE.get_string_size(nom_rival.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density + 12.0)
	var lien := Kit.lien(fond, Rect2(x, milieu + 10.0, largeur, 84), nom_rival.to_upper(), func(): ouvrir_club(app, r.get("clubId")), "Transfert_%s_perdu_nom" % page, taille)
	lien.add_theme_font_override("font", Charte.TITRE_FICHE)
	lien.add_theme_color_override("font_color", Charte.IVOIRE)
	return fond

## Sortie d'une affaire perdue : le Recrutement, sur la base des joueurs au même poste.
static func chercher_un_autre(app: Control, cadre: Control, a: Dictionary, page: String) -> void:
	var poste := str((a.get("joueur", {}) as Dictionary).get("poste", "")) if a.get("joueur") is Dictionary else ""
	doree(action(cadre, Rect2(LARGEUR - 24.0 - 480.0, pied_y(), 480, 52), "Chercher un autre joueur", "Transfert_%s_chercher" % page, func():
		app.management_ui.erase("recrutement_page")
		load("res://ui/immersive08/recruitment_pages.gd")._vider_hote(app)
		if poste.is_empty() or not app.management_ui.get("market") is Dictionary: app._navigate("Recrutement", true, true)
		else:
			app.management_ui.market["position_libre"] = true
			load("res://ui/decision_views.gd").open_market_position(app, poste)))

## Carte aux couleurs d'un club : dégradé de sa couleur vers le panneau, coins et ombre des cartes.
static func bandeau_club(parent: Control, zone: Rect2, club: Dictionary) -> Panel:
	var carte := D.rect(parent, zone, Charte.PANNEAU, Charte.RAYON_CARTE)
	var decoupe := Panel.new()
	decoupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decoupe.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	decoupe.add_theme_stylebox_override("panel", Charte.sans_ombre((carte.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat))
	carte.add_child(decoupe)
	D.place(decoupe, Rect2(Vector2.ZERO, zone.size))
	var teinte: Color = load("res://ui/tenue_club.gd").couleurs(club)[0] if not club.is_empty() else Charte.BANDEAU
	# Club clair (blanc, jaune) : moins de couleur, le texte crème doit rester lisible.
	var force := .34 if teinte.get_luminance() > .45 else .58
	var degrade := Gradient.new()
	degrade.set_color(0, Charte.PANNEAU.lerp(teinte, force))
	degrade.set_color(1, Charte.PANNEAU.lerp(teinte, force * .45))
	degrade.add_point(.55, Charte.PANNEAU.lerp(teinte, force * .3))
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decoupe.add_child(image)
	D.place(image, Rect2(Vector2.ZERO, zone.size))
	return carte

## Maillot du club et, devant, le grand visage rond du joueur. Renvoie la largeur posée.
static func maillot_et_visage(app: Control, parent: Control, origine: Vector2, cote: float, club: Dictionary, id: String, base: Dictionary, anneau: Color) -> float:
	var x := origine.x
	var tunique: TextureRect = load("res://ui/tenue_club.gd").maillot(club, Vector2.ONE * C.px(cote)) if not club.is_empty() else null
	if tunique != null:
		tunique.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(tunique)
		D.place(tunique, Rect2(x, origine.y, cote, cote))
		x += cote * .86
	var disque: Control = load("res://ui/immersive08/avant_match_delegation.gd").Disque.new()
	disque.couleur = anneau
	parent.add_child(disque)
	D.place(disque, Rect2(x, origine.y, cote, cote))
	disque._poser()
	visage(app, disque.fond, Rect2(0, 0, cote, cote), id, base)
	return x + cote - origine.x

## Bouton principal de la page : seul aplat doré avec Continuer.
static func doree(bouton: Button, taille: int = 24) -> Button:
	C.style_bouton_ivoire_plein(bouton, taille)
	var focus := C.box(Charte.OR, Charte.IVOIRE, Charte.RAYON_PILULE, 18)
	focus.set_border_width_all(3)
	focus.set_expand_margin_all(3)
	bouton.add_theme_stylebox_override("focus", Charte.sans_ombre(focus))
	return bouton

## Période des transferts : « Ouverts jusqu'au 30 juin » ou « Fermés », puis l'arrivée du joueur. Renvoie la largeur posée.
static func pastilles_periode(parent: Node, x: float, y: float, periode: Dictionary, id: String = "Transfert_commun_periode") -> float:
	var arrivee := str(periode.get("arrivee", ""))
	var immediate := bool(periode.get("immediate", arrivee == "immediate"))
	var ouverte := bool(periode.get("ouverte", immediate))
	var pose := pastille(parent, x, y, "Ouverts" if ouverte else "Fermés", Pieces.VERT if ouverte else Pieces.ROUGE, "check" if ouverte else "lock", id + "Mutations")
	var x2 := x + pose + 12
	var date: Variant = periode.get("rouvre") if not ouverte else periode.get("jusqu", periode.get("fin"))
	if date != null and not str(date).is_empty():
		var mot := ("jusqu’au " if ouverte else "rouvrent le ") + date_courte(date)
		texte(parent, x2, y + 24, mot, Charte.IVOIRE, 19)
		x2 += Kit.largeur(mot, 19) + 16
	var libelle := "Arrivée immédiate" if immediate or arrivee == "immediate" else "Arrivée au " + arrivee
	x2 += pastille(parent, x2, y, libelle, Pieces.TURQUOISE if immediate else Pieces.ORANGE, "arrow", id + "Arrivee")
	return x2 - x

## Pastille de propositions : n sur max, un rond plein par proposition faite.
static func propositions(parent: Node, x: float, y: float, n: int, maximum: int, id: String = "Transfert_commun_propositions") -> float:
	var zone := Control.new()
	zone.name = id
	zone.set_meta("n", n)
	zone.set_meta("max", maximum)
	parent.add_child(zone)
	D.place(zone, Rect2(x, y, 40.0 + maximum * 26.0 + 70.0, 34))
	var largeur := 0.0
	for i in maximum:
		var rond := D.rect(zone, Rect2(largeur, 8, 18, 18), Pieces.ORANGE if i < n else Color.TRANSPARENT, Charte.RAYON_PILULE, Pieces.ORANGE if i < n else Charte.IVOIRE_3)
		rond.name = "%s%d" % [id, i]
		largeur += 26.0
	texte(zone, largeur + 4, 24, "%d / %d" % [n, maximum], Charte.IVOIRE, 19, 70, HORIZONTAL_ALIGNMENT_LEFT, 700)
	return largeur + 74.0

# --- Frise d'étapes -------------------------------------------------------------------------------------------------------

## ① Offre ② Réponse ③ Contrat ④ Accord : étape en cours pleine, faites cochées, suivantes grisées ; 3 étapes pour la vente.
## `courante` de 1 à n ; au-delà de n (affaire conclue) tout est coché. Posée sur la page, alignée à droite du titre.
static func frise(page: Control, etapes: Array, courante: int, x_droit: float = 2248.0, y: float = 58.0) -> void:
	var largeurs: Array[float] = []
	var total := 0.0
	for i in etapes.size():
		var l := 36.0 + 12.0 + Kit.largeur(str(etapes[i]).to_upper(), 20) * 1.08
		largeurs.append(l)
		total += l + (46.0 if i < etapes.size() - 1 else 0.0)
	var x := x_droit - total
	var racine := Control.new()
	racine.name = "Transfert_commun_frise"
	racine.set_meta("etape", courante)
	page.add_child(racine)
	D.place(racine, Rect2(x - 4, y, total + 8, 44))
	var gauche := 4.0
	for i in etapes.size():
		var rang := i + 1
		var etat := "fait" if rang < courante else "courante" if rang == courante else "suivante"
		var rond := D.rect(racine, Rect2(gauche, 4, 36, 36), Charte.IVOIRE if etat == "courante" else Color.TRANSPARENT, Charte.RAYON_PILULE, Color.TRANSPARENT if etat == "courante" else (Charte.IVOIRE_2 if etat == "fait" else Charte.IVOIRE_3))
		rond.name = "Transfert_commun_frise_%d" % rang
		rond.set_meta("etat", etat)
		if etat == "fait":
			var coche := C.icon("check", 18, Charte.IVOIRE_2)
			rond.add_child(coche)
			D.place(coche, Rect2(9, 9, 18, 18))
		else:
			var numero := D.text(rond, 18, 27, str(rang), 22, Charte.ENCRE if etat == "courante" else Charte.IVOIRE_3, 800, 36, HORIZONTAL_ALIGNMENT_CENTER)
			numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var libelle := D.text(racine, gauche + 48, 31, str(etapes[i]).to_upper(), 20, Charte.IVOIRE if etat == "courante" else (Charte.IVOIRE_2 if etat == "fait" else Charte.IVOIRE_3), 700 if etat == "courante" else 600, largeurs[i] - 40.0)
		libelle.name = "Transfert_commun_frise_%d_libelle" % rang
		gauche += largeurs[i]
		if i < etapes.size() - 1:
			D.line(racine, Vector2(gauche + 8, 22), Vector2(gauche + 38, 22), Charte.IVOIRE_3 if rang >= courante else Charte.IVOIRE_2)
			gauche += 46.0

# --- Bandeau du budget de transferts --------------------------------------------------------------------------------------

## Enveloppe, disponible (exacts : c'est le budget du manager), barre, et rallonge du conseil. `rallonge` : montant à
## demander au conseil (0 : rien à demander) ; un clic envoie la commande, sans confirmation.
static func bandeau_budget(app: Control, cadre: Control, zone: Rect2, rallonge: int = 0) -> void:
	var fond := D.rect(cadre, zone, Charte.BANDEAU, Charte.RAYON_CARTE)
	fond.name = "Transfert_commun_budget"
	var budget := Budget.data(app.model)
	var icone := C.icon("money", 24, Charte.IVOIRE_2)
	fond.add_child(icone)
	D.place(icone, Rect2(24, 17, 24, 24))
	legende(fond, 56, 37, LF.libelle("budget_transferts"), 300)
	if budget.is_empty():
		var caisse: Variant = app.model.get("finance", {}).get("cash")
		legende(fond, 420, 37, LF.libelle("tresorerie"))
		chiffre(fond, 560, 40, G.euros(caisse) if caisse is int or caisse is float else "—", Charte.IVOIRE, 28, 300)
		return
	var total := Budget.season_total(budget)
	var reste := int(budget.get("disponible", 0))
	legende(fond, 420, 37, LF.libelle("transferts_alloue"))
	chiffre(fond, 540, 40, G.euros(total), Charte.IVOIRE, 28, 220).name = "Transfert_commun_budget_enveloppe"
	legende(fond, 800, 37, LF.libelle("transferts_restant"))
	chiffre(fond, 930, 40, G.euros(reste), Pieces.VERT if reste > 0 else Pieces.ROUGE, 28, 220).name = "Transfert_commun_budget_disponible"
	var barre := D.rect(fond, Rect2(1200, 24, 300, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	barre.name = "Transfert_commun_budget_barre"
	if total > 0 and reste > 0: D.rect(barre, Rect2(0, 0, maxf(10.0, 300.0 * clampf(float(reste) / float(total), 0.0, 1.0)), 10), Pieces.VERT, Charte.RAYON_PILULE)
	# Rallonge du conseil : possible (violet), fermée jusqu'à une date ou épuisée.
	var ferme := Budget.extension_closed(budget)
	var epuisee := int(budget.get("demandes", 0)) >= int(budget.get("rallongeMax", 2)) and int(budget.get("rallongeMax", 2)) > 0
	var mot := "Possible"
	var couleur := Charte.CONFIANCE
	var forme := "renew"
	if not ferme.is_empty():
		mot = "Fermé · " + ferme
		couleur = Pieces.ORANGE
		forme = "lock"
	elif epuisee:
		mot = "Épuisée"
		couleur = Charte.IVOIRE_3
		forme = "lock"
	var libelle := "Rallonge du conseil"
	var action := Callable()
	if rallonge > 0 and ferme.is_empty() and not epuisee:
		action = func(): Budget.send_extension(app, rallonge, func(): pass)
		libelle = "Demander %s au conseil" % G.euros(rallonge)
		mot = ""
	var texte_pastille := libelle if mot.is_empty() else libelle + " · " + mot
	var largeur_pastille := Pieces.largeur_pastille(texte_pastille, forme)
	pastille(fond, zone.size.x - largeur_pastille - 18, 13, texte_pastille, couleur, forme, "Transfert_commun_rallonge", action)

# --- Bandeau du joueur ----------------------------------------------------------------------------------------------------

## Nom cliquable (fiche) et (i) (mini-fiche après 0,5 s) : même geste que partout, pour un joueur de chez nous ou d'ailleurs.
static func nom(app: Control, parent: Control, zone: Rect2, valeur: String, player_id: String, id: String, taille: int = 18, couleur: Color = Charte.IVOIRE, police: Font = null) -> Button:
	var bouton := Link.styled_button(parent, zone, valeur, taille, couleur, id)
	bouton.add_theme_font_override("font", police if police != null else Charte.texte_moyen())
	var plat := C.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0)
	plat.content_margin_left = 0
	plat.content_margin_right = 0
	bouton.add_theme_stylebox_override("normal", plat)
	var souligne := plat.duplicate() as StyleBoxFlat
	souligne.border_color = Charte.IVOIRE_2
	souligne.border_width_bottom = 1
	bouton.add_theme_stylebox_override("hover", souligne)
	bouton.add_theme_stylebox_override("pressed", souligne)
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.mouse_filter = Control.MOUSE_FILTER_PASS
	bouton.accessibility_name = valeur + " · fiche joueur"
	bouton.set_meta("player_id", player_id)
	bouton.pressed.connect(func(): ouvrir_fiche(app, player_id))
	var source := "squad" if notre_joueur(app, player_id) else "market" if not load("res://ui/immersive08/fiche_commune.gd").trouver(app, player_id, "market").is_empty() else "adverse"
	Carte.lier_info(app, bouton, player_id, source)
	return bouton

static func visage(app: Control, parent: Control, zone: Rect2, id: String, base: Dictionary) -> void:
	var p := personne(app, id)
	if p.is_empty(): p = {"id": id, "name": str(base.get("nom", base.get("name", "")))}
	var portrait: Control = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(portrait)
	D.place(portrait, zone)

static func ecusson(app: Control, parent: Control, zone: Rect2, id: Variant, nom_club: String) -> void:
	# Les initiales restent lisibles à partir de 8 px : même écusson (catalogue des clubs) petit ou grand, jamais un hexagone nu.
	var blason: Control = G.crest(club_vue(app, id, nom_club), C.px(zone.size.x), 7.5)
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)

## Club nommé (écusson et nom cliquable vers sa fiche) ; renvoie la largeur posée.
static func club(app: Control, parent: Control, x: float, y: float, id: Variant, nom_club: String, cote: float = 36, taille: int = 21, nom_id: String = "") -> float:
	ecusson(app, parent, Rect2(x, y, cote, cote), id, nom_club)
	var largeur := minf(Kit.largeur(nom_club, taille) + 14, 360.0)
	var lien := Kit.lien(parent, Rect2(x + cote + 10, y + (cote - taille - 8) / 2.0, largeur, taille + 10), nom_club, func(): ouvrir_club(app, id), nom_id if not nom_id.is_empty() else "Transfert_commun_club", taille)
	lien.add_theme_color_override("font_color", Charte.IVOIRE)
	return cote + 10 + largeur

## Bandeau du joueur : visage, nom (fiche) et (i), poste, puis âge, niveau et potentiel (lettres du staff, jamais un chiffre
## du moteur), fin de contrat et club (écusson et nom). `base` : {nom, poste, age, contratFin} de l'affaire ou du devis.
static func bandeau_joueur(app: Control, cadre: Control, zone: Rect2, id: String, base: Dictionary, club_id: Variant, club_nom: String) -> void:
	var fond := D.rect(cadre, zone, Charte.BANDEAU_ENTETE, Charte.RAYON_CARTE)
	fond.name = "Transfert_commun_joueur"
	visage(app, fond, Rect2(16, 16, 92, 92), id, base)
	var nom_joueur := Kit.casse(str(base.get("nom", base.get("name", "—"))))
	var largeur_nom := minf(Charte.TITRE_FICHE.get_string_size(nom_joueur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(32))).x / C.density + 12.0, 380.0)
	nom(app, fond, Rect2(124, 12, largeur_nom, 50), nom_joueur, id, "Transfert_commun_nom", 32, Charte.IVOIRE, Charte.TITRE_FICHE)
	texte(fond, 126, 92, str(base.get("poste", base.get("pos", "—"))).to_upper(), Charte.IVOIRE_2, 18, 360, HORIZONTAL_ALIGNMENT_LEFT, 600)
	var droite := zone.size.x
	var p := personne(app, id)
	var notre := notre_joueur(app, id)
	# Après un rechargement de la sauvegarde, la fiche du club vendeur n'est plus en mémoire : sans elle le niveau resterait « ? ».
	# Elle est redemandée (une fois par instant de carrière) et la réponse redessine la page avec la lettre.
	if not p.is_empty() and not notre and p.get("clubId") != null: load("res://ui/prospect_profile.gd").demander_qualites(app, p)
	# Colonnes alignées sur la droite : club, contrat, potentiel, niveau, âge.
	var x_club := droite - 400.0
	legende(fond, x_club, 40, "Club")
	if club_id == null or int(float(str(club_id))) < 0:
		pastille(fond, x_club, 56, "Libre", Pieces.TURQUOISE, "people", "Transfert_commun_libre")
	else:
		if club_nom.is_empty(): club_nom = "—"
		club(app, fond, x_club, 48, club_id, club_nom, 44, 21, "Transfert_commun_club")
	var x_contrat := x_club - 240.0
	legende(fond, x_contrat, 40, "Contrat")
	var fin: Variant = base.get("contratFin", base.get("contractEnd"))
	texte(fond, x_contrat, 84, "jusqu’en " + G.contract_year(fin) if fin != null else "—", Charte.IVOIRE, 22, 220, HORIZONTAL_ALIGNMENT_LEFT, 600)
	var x_pot := x_contrat - 150.0
	legende(fond, x_pot, 40, "Potentiel")
	var x_niv := x_pot - 150.0
	legende(fond, x_niv, 40, "Niveau")
	if p.is_empty():
		texte(fond, x_pot, 84, "?", Charte.IVOIRE_3, 24, 100, HORIZONTAL_ALIGNMENT_LEFT, 700)
		texte(fond, x_niv, 84, "?", Charte.IVOIRE_3, 24, 100, HORIZONTAL_ALIGNMENT_LEFT, 700)
	else:
		var lettre := Notation.lettre_niveau(app.model, p, notre)
		Notation.pastille_note(fond, x_niv, 78, lettre, 40, "Transfert_commun_niveau")
		var indice := int(Notation.resume(app.model, p, notre).potentiel)
		Notation.pastille(fond, x_pot, 78, indice, 40, "Transfert_commun_potentiel")
	var x_age := x_niv - 140.0
	legende(fond, x_age, 40, "Âge")
	texte(fond, x_age, 84, "%s ans" % G.n(base.get("age", "—")), Charte.IVOIRE, 22, 130, HORIZONTAL_ALIGNMENT_LEFT, 600)

# --- Fil des échanges (opt-2) ---------------------------------------------------------------------------------------------

## Colonne de gauche : une ligne par échange (jour, qui, montant coloré, pastille de verdict, flèche ▲/▼ du delta) ; elle
## s'allonge à chaque échange (les plus récents restent visibles).
static func fil(app: Control, cadre: Control, zone: Rect2, a: Dictionary, nom_club: String, nom_agent: String = "Agent") -> void:
	var fond := D.rect(cadre, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_commun_fil"
	var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
	fond.set_meta("echanges", echanges.size())
	Kit.titre(fond, 24, 46, "Fil des échanges", 22, 340)
	var compte := D.rect(fond, Rect2(zone.size.x - 70, 18, 48, 34), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	var nombre := D.text(compte, 24, 25, str(echanges.size()), 20, Charte.IVOIRE, 800, 48, HORIZONTAL_ALIGNMENT_CENTER)
	nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.line(fond, Vector2(16, 66), Vector2(zone.size.x - 16, 66), Charte.FILET)
	var hauteur_ligne := 92.0
	var visibles := maxi(1, int((zone.size.y - 90.0) / hauteur_ligne))
	var debut := maxi(0, echanges.size() - visibles)
	if echanges.is_empty():
		pastille(fond, 24, 90, "Aucun échange", Charte.IVOIRE_3, "clock", "Transfert_commun_fil_vide")
		return
	var y := 80.0
	if debut > 0: texte(fond, 64, 80, "+ %d plus tôt" % debut, Charte.IVOIRE_3, 16, 300).name = "Transfert_commun_fil_plus"
	if debut > 0: y += 22.0
	for i in range(debut, echanges.size()):
		var e: Dictionary = echanges[i]
		var de := str(e.get("de", "nous"))
		var kind := str(e.get("kind", "offre"))
		var verdict: Variant = e.get("verdict")
		var couleur: Color = Charte.IVOIRE
		if de != "nous" and kind in ["contre", "demande"]: couleur = Pieces.ORANGE
		if kind in ["accord", "signature"]: couleur = Pieces.VERT
		if kind == "refus": couleur = Pieces.ROUGE
		# Colonne du fil : trait et point.
		var point := D.rect(fond, Rect2(24, y + 12, 14, 14), couleur, Charte.RAYON_PILULE)
		point.name = "Transfert_commun_fil_point_%d" % i
		if i < echanges.size() - 1: D.line(fond, Vector2(36, y + 28), Vector2(37.5, y + hauteur_ligne + 8), Charte.FILET, 1.5)
		var annonce_rival := kind == "rival" and de != "nous"
		var qui := "Nous" if de == "nous" else str(rival_de(a).get("nom", "—")) if annonce_rival else (nom_club if not nom_club.is_empty() else "—") if de == "club" else nom_agent
		var ligne := D.text(fond, 64, y + 20, "%s · %s" % [date_courte(e.get("jour")), qui], 17, Charte.IVOIRE_2, 600, zone.size.x - 200, HORIZONTAL_ALIGNMENT_LEFT, true)
		ligne.name = "Transfert_commun_fil_qui_%d" % i
		# Joker médical : ni indemnité ni prime, la signature et le refus de son club n'ont pas de montant.
		var sans_montant := annonce_rival or (a.get("joker") is Dictionary and str(e.get("unite", "")) == "eur")
		var somme := chiffre(fond, 64, y + 62, "—" if sans_montant else montant(e), couleur, 32, 300)
		somme.name = "Transfert_commun_fil_montant_%d" % i
		var delta := str(e.get("delta", ""))
		if delta == "up" or delta == "down":
			var fleche := D.text(fond, 64 + Charte.TITRE_EXTRA_ITALIQUE.get_string_size(montant(e), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(32))).x / C.density + 14, y + 60, "▲" if delta == "up" else "▼", 22, Charte.GAIN if delta == "up" else Charte.PERTE, 800, 40)
			fleche.name = "Transfert_commun_fil_delta_%d" % i
		var mot := ""
		var teinte: Color = Charte.IVOIRE_2
		var forme := "arrow"
		if verdict == "ok":
			mot = "Acceptée" if de == "nous" and kind in ["offre", "demande"] else "Accord"
			teinte = Pieces.VERT
			forme = "check"
		elif verdict == "contre":
			mot = "Contre"
			teinte = Pieces.ORANGE
			forme = "glyphe:~"
		elif verdict == "non":
			mot = "Refusée"
			teinte = Pieces.ROUGE
			forme = "glyphe:×"
		elif kind == "contre" or kind == "demande":
			mot = "Demande"
			teinte = Pieces.ORANGE
			forme = "arrow"
		elif kind == "accord":
			mot = "Accord"
			teinte = Pieces.VERT
			forme = "check"
		elif kind == "refus":
			mot = "Refus"
			teinte = Pieces.ROUGE
			forme = "glyphe:×"
		elif kind == "signature":
			mot = "Signé"
			teinte = Pieces.VERT
			forme = "check"
		if kind == "rival":
			# Annonce d'un rival (club ou agent) ; notre surenchère : rival écarté (▲/▼ du staff) ou perdu.
			mot = "Rival" if de != "nous" else "Rival écarté" if verdict == "ok" else "Perdu"
			teinte = Pieces.ORANGE if de != "nous" else Pieces.VERT if verdict == "ok" else Charte.PERTE
			forme = "warning" if de != "nous" else "check" if verdict == "ok" else "glyphe:×"
			point.self_modulate = teinte
			somme.add_theme_color_override("font_color", Charte.IVOIRE)
			var r := rival_de(a)
			if not r.is_empty() and (str(r.get("etape", "")) == "contrat") == (str(e.get("unite", "")) == "eur_sem"):
				var blason: Control = G.crest(club_vue(app, r.get("clubId"), str(r.get("nom", ""))), C.px(34), 7.5)
				blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
				blason.name = "Transfert_commun_fil_rival_%d" % i
				blason.tooltip_text = str(r.get("nom", ""))
				fond.add_child(blason)
				D.place(blason, Rect2(zone.size.x - Pieces.largeur_pastille(mot, "x") - 66, y + 30, 34, 34))
		elif mot.is_empty():
			mot = "Reçue" if de == "club" else "Envoyée"
		var largeur := Pieces.largeur_pastille(mot, "x")
		pastille(fond, zone.size.x - largeur - 20, y + 30, mot, teinte, forme, "Transfert_commun_fil_verdict_%d" % i)
		y += hauteur_ligne

# --- Cartes cliquables et boutons -----------------------------------------------------------------------------------------

## Carte de palier (un clic = la commande part) : montant, pastille du staff (barème d'indemnité ou de salaire) et accueil.
static func carte_palier(parent: Control, zone: Rect2, mot_montant: String, id: String, indemnite: String, accueil: String, action: Callable, hors_budget: bool = false, sous_titre: String = "") -> Panel:
	var carte := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = id + "_carte"
	carte.set_meta("indemnite", indemnite)
	carte.set_meta("accueil", accueil)
	var somme := chiffre(carte, 24, 76, mot_montant, Charte.IVOIRE if not hors_budget else Charte.IVOIRE_3, 46, zone.size.x - 40)
	somme.name = id + "_montant"
	if not sous_titre.is_empty(): texte(carte, 24, 104, sous_titre, Charte.IVOIRE_3, 17, zone.size.x - 44)
	if not indemnite.is_empty(): pastille_indemnite(carte, 18, 118, indemnite, id + "_indemnite")
	if hors_budget: pastille(carte, 18, 160, "Hors budget", Pieces.ROUGE, "lock", id + "_hors_budget")
	elif not accueil.is_empty(): pastille_accueil(carte, 18, 160, accueil, id + "_accueil")
	if hors_budget or not action.is_valid(): return carte
	Pieces.rendre_cliquable(carte, zone.size, action, id, mot_montant, "", Charte.RAYON_CARTE)
	return carte

## Pied de page : « ← Retour » à gauche, « Abandonner » (rouge, contour) à droite ; renvoie le bord gauche libre à droite.
static func pied(app: Control, cadre: Control, etape: String, retour: Callable, abandonner: Callable = Callable(), libelle_abandon: String = "Abandonner") -> float:
	var bouton := Kit.bouton_ivoire(cadre, Rect2(24, pied_y(), 260, 52), "← Retour", retour, "Transfert_%s_retour" % etape)
	bouton.accessibility_name = "Retour"
	var gauche := LARGEUR - 24.0
	if abandonner.is_valid():
		gauche -= 300.0
		var rouge := Kit.bouton_ivoire(cadre, Rect2(gauche, pied_y(), 300, 52), "× " + libelle_abandon, abandonner, "Transfert_%s_abandonner" % etape)
		rouge.accessibility_name = libelle_abandon
		for etat in ["normal", "hover", "pressed"]:
			var style := C.box(Color(Pieces.ROUGE, .10) if etat != "normal" else Color.TRANSPARENT, Pieces.ROUGE, Charte.RAYON_PILULE, 18)
			style.content_margin_top = C.px(6)
			style.content_margin_bottom = C.px(6)
			rouge.add_theme_stylebox_override(etat, Charte.sans_ombre(style))
		for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: rouge.add_theme_color_override(cle, Pieces.ROUGE)
	return gauche

## Action de page (bouton à contour) posée dans le pied, à droite de ce qui reste libre.
static func action(cadre: Control, zone: Rect2, libelle: String, id: String, appel: Callable, principale: bool = false) -> Button:
	var bouton := Kit.bouton_ivoire(cadre, zone, libelle, appel, id)
	bouton.accessibility_name = libelle
	if principale:
		for etat in ["normal", "hover", "pressed"]:
			var style := C.box(Charte.PANNEAU_3 if etat == "normal" else Charte.SELECTION, Charte.IVOIRE, Charte.RAYON_PILULE, 18)
			style.content_margin_top = C.px(6)
			style.content_margin_bottom = C.px(6)
			bouton.add_theme_stylebox_override(etat, Charte.sans_ombre(style))
	return bouton

# --- Squelette commun -----------------------------------------------------------------------------------------------------

## Pas des rangées d'un récapitulatif pour que le corps remplisse la hauteur utile : `libre` = hauteur du corps moins ce qui
## est posé au-dessus et au-dessous du récapitulatif ; jamais moins que `mini` (gabarit), jamais plus de 1,8 fois.
static func pas_rangees(libre: float, n: int, mini: float) -> float:
	return clampf((libre - 12.0) / maxf(1.0, float(n)), mini, mini * 1.8)

## Pose le cadre de la page (2248 de large, 1000 de haut au moins), la frise (sur la page), le budget, le fil et le joueur.
## Renvoie {corps: Rect2, a: Dictionary, nom_club, nom_agent}. `a` : l'affaire (peut être vide). `joueur` : {nom, poste, age,
## contratFin}. `courante` : étape en cours (1-4 achat, 1-3 vente).
static func squelette(app: Control, cadre: Control, titre: Label, libelle_titre: String, courante: int, a: Dictionary, joueur: Dictionary, player_id: String, club_id: Variant, club_nom: String, nom_agent: String = "Agent", rallonge: int = 0, etapes: Array = ETAPES_ACHAT, nom_fil: String = "") -> Dictionary:
	var plus := poser_cadre(app, cadre)
	titre.text = libelle_titre.to_upper()
	# Joueur libre : frise à 2 étapes (Contrat, Accord), rang décalé de l'étape du moteur.
	if etapes == ETAPES_ACHAT and libre(a):
		etapes = ETAPES_LIBRE
		courante = rang_frise(a, courante)
	frise(cadre.get_parent() as Control, etapes, courante)
	bandeau_budget(app, cadre, Rect2(24, 18, LARGEUR - 48, 62), rallonge)
	fil(app, cadre, Rect2(FIL.position, FIL.size + Vector2(0, plus)), a, club_nom if nom_fil.is_empty() else nom_fil, nom_agent)
	bandeau_joueur(app, cadre, Rect2(CORPS_X, 96, CORPS_L, 124), player_id, joueur, club_id, club_nom)
	return {"corps": Rect2(CORPS_X, 236, CORPS_L, pied_y() - 252.0), "a": a}

## Page sans contenu encore (étape non reprise ici) : le squelette suffit pour naviguer.
static func page_vide(app: Control, cadre: Control, titre: Label, courant: Dictionary, libelle: String, etape: int, nom_etape: String, etapes: Array = ETAPES_ACHAT) -> void:
	var a := affaire(app, str(courant.get("id", "")))
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	var club_infos: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	squelette(app, cadre, titre, libelle, etape, a, joueur, str(a.get("playerId", courant.get("player_id", ""))), a.get("clubId", courant.get("seller_id", -1)), str(club_infos.get("nom", "")), "Agent", 0, etapes)
	pied(app, cadre, nom_etape, func(): load("res://ui/immersive08/recruitment_pages.gd").retour(app), func(): envoyer(app, "affaire_abandonner", {"id": str(a.get("id", ""))}))
