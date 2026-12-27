extends RefCounted
## V1 · « Offre reçue » (vente d'un de nos joueurs ; 3 étapes : ① Offre reçue ② Réponse ③ Vente conclue). Le club acheteur, le
## montant, ce que la vente rend au budget, l'effectif après (pastilles de postes), le vestiaire, les supporters et le président
## en pastilles colorées, la période et l'échéance se lisent AVANT le clic. Actions : Accepter, « Demander plus » en trois paliers
## (+5 / +10 / +15 %, accueil estimé par le staff, un clic = la demande part), Refuser. Après l'action : « Il relève à X »,
## « Il se retire », « Vente conclue » avec les ▲/▼ réels. Mêmes données et mêmes commandes (`sale_answer`) que l'ancienne fenêtre
## « Offres reçues » (player_sales_view.gd). Maquette opt-1 écran 5.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Accord = preload("res://ui/immersive08/transfert_accord.gd")
const Ferme = preload("res://ui/ferme.gd")

const LIGNE := 66.0
## Arrondi des relances (vente-joueurs.json « relances.arrondi ») : le montant demandé est arrondi au millier supérieur.
const ARRONDI_RELANCE := 1000.0

static func offres(app: Control) -> Array:
	var ventes: Variant = app.model.get("sales")
	var liste: Variant = ventes.get("offers") if ventes is Dictionary else null
	return liste if liste is Array else []

## Offre encore ouverte de cette affaire (l'id de l'affaire est « v:<offre> »), ou {}.
static func offre_de(app: Control, a: Dictionary) -> Dictionary:
	var id := str(a.get("offerId", str(a.get("id", "")).trim_prefix("v:")))
	for o: Variant in offres(app):
		if o is Dictionary and str(o.get("id", "")) == id: return o
	return {}

## État de l'écran : recue, relevee, conclue, retiree, refusee, expiree.
static func etat_de(a: Dictionary, offre: Dictionary) -> String:
	var statut := str(a.get("statut", ""))
	if statut == "conclu": return "conclue"
	if statut == "refuse":
		var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
		var dernier: Dictionary = echanges.back() if not echanges.is_empty() else {}
		return "retiree" if str(dernier.get("de", "")) == "club" and str(dernier.get("kind", "")) == "refus" else "refusee"
	if statut == "a_traiter" and not offre.is_empty(): return "relevee" if offre.get("countered") != null else "recue"
	return "expiree"

## Budget disponible, masse salariale et effectif avant l'action (pour les ▲/▼ réels après coup).
static func instantane(app: Control) -> Dictionary:
	var budget := Budget.data(app.model)
	var finance: Dictionary = app.model.get("finance", {}) if app.model.get("finance") is Dictionary else {}
	return {"disponible": int(budget.get("disponible", 0)) if not budget.is_empty() else int(finance.get("cash", 0)),
		"masse": float(P.payroll(app.model).players_weekly), "effectif": (app.model.get("squad", []) as Array).size()}

static func garder_avant(app: Control, id: String) -> void:
	var instant := instantane(app)
	var offre := offre_de(app, T.affaire(app, id))
	if not offre.is_empty(): instant["climat"] = climat(offre)
	T.cache(app).avant[id] = instant

## Staff : l'offre comparée à la valeur du joueur (jamais un prix) ; { mot, couleur, forme }.
static func jugement_offre(montant: float, valeur: float) -> Array:
	if valeur <= 0: return ["Offre correcte", Pieces.BLEU, "rating"]
	var rapport := montant / valeur
	if rapport >= 1.10: return ["Offre généreuse", Pieces.VERT, "check"]
	if rapport >= 0.92: return ["Offre correcte", Pieces.BLEU, "rating"]
	return ["Offre basse", Pieces.ORANGE, "warning"]

## Accueil estimé d'une relance : le montant demandé face à la valeur du joueur (estimation, jamais la décision de l'acheteur).
static func accueil_relance(pourcent: int, offre: float, valeur: float) -> String:
	# Plus l'offre est déjà généreuse face à la valeur du joueur, moins l'acheteur a de marge.
	var rapport := offre / valeur if valeur > 0 else 1.0
	var marge := 10.0 - maxf(0.0, (rapport - 1.0) * 40.0)
	return "bon" if float(pourcent) <= marge * .6 else "incertain" if float(pourcent) <= marge * 1.3 else "mal"

static func relance(frais: int, pourcent: int) -> int:
	return int(ceilf(float(frais) * (1.0 + float(pourcent) / 100.0) / ARRONDI_RELANCE) * ARRONDI_RELANCE)

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var a := T.affaire(app, str(courant.get("id", "")))
	if a.is_empty():
		T.page_vide(app, cadre, titre, courant, "Offre reçue", 1, "vente", T.ETAPES_VENTE)
		return
	var id := str(a.get("id", ""))
	var club: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	var player_id := str(a.get("playerId", ""))
	var offre := offre_de(app, a)
	var etat := etat_de(a, offre)
	var nom_acheteur := str(club.get("nom", ""))
	var notre_club: Variant = app.model.get("club")
	var notre_id: Variant = (notre_club as Dictionary).get("id") if notre_club is Dictionary else null
	var ouvert := etat in ["recue", "relevee"]
	if ouvert and not T.cache(app).avant.has(id): garder_avant(app, id)
	var courante := {"recue": 1, "relevee": 2, "refusee": 2, "retiree": 2, "expiree": 2, "conclue": 4}[etat] as int
	var libelle := {"recue": "Offre reçue", "relevee": "Offre reçue", "conclue": "Vente conclue", "retiree": "Offre retirée", "refusee": "Offre refusée", "expiree": "Offre expirée"}[etat] as String
	var zones := T.squelette(app, cadre, titre, libelle, courante, a, joueur, player_id, notre_id, Accord.club_nom(app), "Agent", 0, T.ETAPES_VENTE, nom_acheteur)
	var corps: Rect2 = zones.corps
	var avec_bandeau := etat != "recue"
	var dy := 100.0 if avec_bandeau else 0.0
	if avec_bandeau: _bandeau(app, cadre, Rect2(corps.position.x, corps.position.y, corps.size.x, 84), a, offre, etat, joueur, nom_acheteur)
	# Rangées écartées sur un grand écran (contenu centré dans chacune).
	var sous_recap := (28.0 + (150.0 if avec_bandeau else 170.0)) if ouvert else 0.0
	var pas := T.pas_rangees(corps.size.y - dy - sous_recap, 6, LIGNE)
	var centre := (pas - LIGNE) / 2.0
	var fond := D.rect(cadre, Rect2(corps.position.x, corps.position.y + dy, corps.size.x, 6.0 * pas + 12.0), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_vente_recap"
	fond.set_meta("etat", etat)
	var rangees := [["shield", "Club acheteur"], ["money", "Offre"], ["rating", "Reviendra au budget"], ["people", "Effectif après"], ["heart", "Climat"], ["calendar", "Transferts"]]
	for i in rangees.size():
		var y := 6.0 + i * pas + centre
		if i > 0: D.line(fond, Vector2(24, y - centre), Vector2(corps.size.x - 24, y - centre), Charte.FILET)
		var icone := C.icon(str(rangees[i][0]), 22, Charte.IVOIRE_3)
		fond.add_child(icone)
		D.place(icone, Rect2(24, y + 22, 22, 22))
		T.legende(fond, 60, y + 41, str(rangees[i][1]), 300)
	var fee := montant_de(a, offre)
	_acheteur(app, fond, 6.0 + centre, club, nom_acheteur, offre, etat)
	_offre(fond, 6.0 + pas + centre, fee, offre, a, etat)
	var avant: Dictionary = T.cache(app).avant.get(id, {})
	_budget(app, fond, 6.0 + 2.0 * pas + centre, offre, a, etat, fee)
	_effectif(app, fond, 6.0 + 3.0 * pas + centre, etat, joueur, player_id, avant)
	_climat(fond, 6.0 + 4.0 * pas + centre, offre, avant)
	_mutations(app, fond, 6.0 + 5.0 * pas + centre, offre, a)
	var pied_gauche := T.pied(app, cadre, "vente", func(): Pages.retour(app))
	if ouvert:
		_actions(app, cadre, Rect2(corps.position.x, corps.position.y + dy + 6.0 * pas + 28.0, corps.size.x, 150.0 if avec_bandeau else 170.0), offre, id)
	elif etat == "conclue":
		T.action(cadre, Rect2(T.LARGEUR - 24.0 - 400.0, T.pied_y(), 400, 52), "Retour au recrutement →", "Transfert_vente_recrutement", func(): Pages.fermer(app), true)
	else:
		T.action(cadre, Rect2(pied_gauche - 360, T.pied_y(), 340, 52), "Voir les affaires →", "Transfert_vente_affaires", func(): Pages.ouvrir(app, "affaires"), true)
	cadre.set_meta("page", {"etape": "vente", "etat": etat, "joueur": player_id})

## Montant de l'offre : celle en cours, sinon celle de l'accord, sinon la dernière du club.
static func montant_de(a: Dictionary, offre: Dictionary) -> float:
	if not offre.is_empty(): return float(offre.get("fee", 0))
	var accord: Variant = a.get("accord")
	if accord is Dictionary and (accord as Dictionary).has("indemnite"): return float(accord.indemnite)
	return _dernier_montant(a)

static func _dernier_montant(a: Dictionary) -> float:
	var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
	for i in range(echanges.size() - 1, -1, -1):
		var e: Dictionary = echanges[i]
		if str(e.get("de", "")) == "club" and str(e.get("kind", "")) == "offre": return float(e.get("montant", 0))
	return float(echanges[0].get("montant", 0)) if not echanges.is_empty() else 0.0

## Bandeau d'état après l'action : conclue (vert), relevée (orange), retirée ou refusée (rouge).
static func _bandeau(app: Control, cadre: Control, zone: Rect2, a: Dictionary, offre: Dictionary, etat: String, joueur: Dictionary, acheteur: String) -> void:
	var teinte: Color = {"conclue": Pieces.VERT, "relevee": Pieces.ORANGE, "retiree": Pieces.ROUGE, "refusee": Pieces.ROUGE, "expiree": Charte.IVOIRE_3}[etat]
	var fond := D.rect(cadre, zone, Charte.PANNEAU_3.lerp(teinte, .16), Charte.RAYON_CARTE)
	fond.name = "Transfert_vente_bandeau"
	fond.set_meta("etat", etat)
	var rond := D.rect(fond, Rect2(24, 20, 44, 44), teinte, Charte.RAYON_PILULE)
	if etat == "conclue" or etat == "relevee":
		var signe := C.icon("check" if etat == "conclue" else "renew", 24, Charte.ENCRE)
		rond.add_child(signe)
		D.place(signe, Rect2(10, 10, 24, 24))
	else:
		var croix := D.text(rond, 22, 34, "×", 34, Charte.ENCRE, 800, 44, HORIZONTAL_ALIGNMENT_CENTER)
		croix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nom := Accord.nom_casse(str(joueur.get("nom", a.get("nom", ""))))
	var montant := T.argent(montant_de(a, offre))
	var phrase := {"conclue": "%s rejoint %s · %s" % [nom, acheteur, montant], "relevee": "%s relève à %s" % [acheteur, montant], "retiree": "%s se retire" % acheteur,
		"refusee": "Offre de %s refusée" % acheteur, "expiree": "Offre de %s expirée" % acheteur}[etat] as String
	T.chiffre(fond, 90, 56, phrase.to_upper(), teinte if etat == "conclue" else Charte.IVOIRE, 40, zone.size.x - 420).name = "Transfert_vente_phrase"
	var mot := {"conclue": "Vente conclue", "relevee": "À confirmer", "retiree": "Il se retire", "refusee": "Refusée", "expiree": "Expirée"}[etat] as String
	var forme := {"conclue": "check", "relevee": "renew", "retiree": "glyphe:×", "refusee": "glyphe:×", "expiree": "clock"}[etat] as String
	var largeur := Pieces.largeur_pastille(mot, "check")
	T.pastille(fond, zone.size.x - largeur - 26, 25, mot, teinte, forme, "Transfert_vente_etat")

static func _acheteur(app: Control, fond: Control, y: float, club: Dictionary, nom: String, offre: Dictionary, etat: String) -> void:
	var x := 380.0
	x += T.club(app, fond, x, y + 9, club.get("id"), nom if not nom.is_empty() else "—", 48, 26, "Transfert_vente_acheteur") + 18
	var rang: Dictionary = T.classement(app, club.get("id"))
	if not rang.is_empty():
		x += T.pastille(fond, x, y + 16, "%de" % int(rang.rang) if int(rang.rang) > 1 else "1er", Pieces.BLEU, "trophy", "Transfert_vente_classement") + 10.0
	if not offre.is_empty():
		x += T.pastille(fond, x, y + 16, "Offre spontanée" if bool(offre.get("spontaneous", false)) else "Proposé par toi", Charte.IVOIRE_2, "mail", "Transfert_vente_origine") + 10.0
		var semaines := int(offre.get("weeksLeft", 0))
		var mot := "Dernière semaine" if semaines <= 0 else "Valable %d sem." % (semaines + 1)
		T.pastille(fond, x, y + 16, mot, Pieces.ORANGE if semaines <= 0 else Charte.IVOIRE_2, "clock", "Transfert_vente_echeance")

static func _offre(fond: Control, y: float, fee: float, offre: Dictionary, a: Dictionary, etat: String) -> void:
	var x := 380.0
	var initiale := 0.0
	var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
	if not echanges.is_empty(): initiale = float((echanges[0] as Dictionary).get("montant", 0))
	if etat == "relevee" and initiale > 0 and initiale != fee:
		T.chiffre_barre(fond, x, y + 48, T.argent(initiale), 30).name = "Transfert_vente_offre_avant"
		x += 230.0
	T.chiffre(fond, x, y + 52, T.argent(fee), Charte.IVOIRE, 38, 240).name = "Transfert_vente_offre"
	x += 250.0
	if etat == "relevee" and initiale > 0 and fee > initiale: T.chiffre(fond, x, y + 50, "▲ " + T.argent(fee - initiale), Charte.GAIN, 28, 220).name = "Transfert_vente_offre_delta"; x += 230.0
	var valeur := float(offre.get("value", 0)) if not offre.is_empty() else 0.0
	if not offre.is_empty():
		T.texte(fond, x, y + 41, "Staff", Charte.IVOIRE_2, 19, 70)
		var jugement := jugement_offre(fee, valeur)
		T.pastille(fond, x + 74, y + 16, str(jugement[0]), jugement[1], str(jugement[2]), "Transfert_vente_jugement")

static func _budget(app: Control, fond: Control, y: float, offre: Dictionary, a: Dictionary, etat: String, fee: float) -> void:
	var instant := instantane(app)
	var maintenant := int(instant.disponible)
	var ancien: Variant = maintenant
	# Disponible après la vente calculé par le moteur : la caisse et sa réserve comptent, pas seulement la part rendue.
	var nouveau: Variant = int(offre.get("budgetAfter", maintenant))
	var delta: Variant = int(nouveau) - maintenant
	if etat == "conclue":
		var accord: Dictionary = a.get("accord", {}) if a.get("accord") is Dictionary else {}
		ancien = accord.get("budgetAvant")
		nouveau = accord.get("budgetApres")
		delta = accord.get("budgetRendu")
		if ancien != null and nouveau != null: delta = int(nouveau) - int(ancien)
	elif not ["recue", "relevee"].has(etat):
		delta = 0
		nouveau = maintenant
	if delta != null and int(delta) > 0:
		T.chiffre(fond, 380, y + 52, "▲ " + T.argent(delta), Charte.GAIN, 38, 260).name = "Transfert_vente_budget_delta"
	elif delta != null and etat in ["recue", "relevee", "conclue"]:
		T.pastille(fond, 380, y + 16, "Budget inchangé", Charte.IVOIRE_2, "shield", "Transfert_vente_budget_plafond")
	else:
		T.chiffre(fond, 380, y + 52, "—", Charte.IVOIRE_3, 38, 120).name = "Transfert_vente_budget_aucun"
	if nouveau != null and etat in ["recue", "relevee", "conclue"]:
		T.texte(fond, 680, y + 41, LF.libelle("transferts_restant"), Charte.IVOIRE_2, 19, 130)
		if ancien != null: T.chiffre_barre(fond, 840, y + 48, T.argent(ancien), 28).name = "Transfert_vente_budget_avant"
		T.chiffre(fond, 1070, y + 50, T.argent(nouveau), Charte.IVOIRE, 34, 240).name = "Transfert_vente_budget_apres"
	if etat in ["recue", "relevee"]: T.pastille(fond, 1330, y + 16, LF.libelle("tresorerie") + " +" + T.argent(fee), Pieces.VERT, "money", "Transfert_vente_caisse")

static func _effectif(app: Control, fond: Control, y: float, etat: String, joueur: Dictionary, player_id: String, avant: Dictionary) -> void:
	var taille: int = (app.model.get("squad", []) as Array).size()
	var inclus := T.notre_joueur(app, player_id)
	var parti := etat == "conclue" and not inclus
	var apres := taille - (1 if inclus and etat in ["recue", "relevee", "conclue"] else 0)
	if etat in ["refusee", "retiree", "expiree"]: apres = taille
	T.chiffre(fond, 380, y + 52, str(apres), Charte.IVOIRE, 38, 90).name = "Transfert_vente_effectif_apres"
	var retire := apres < taille or parti
	if parti and not avant.is_empty() and int(avant.get("effectif", taille)) > taille:
		T.chiffre(fond, 470, y + 50, "▼ %d" % (int(avant.effectif) - taille), Charte.PERTE, 28, 100).name = "Transfert_vente_effectif_delta"
	elif apres < taille:
		T.chiffre(fond, 470, y + 50, "▼ 1", Charte.PERTE, 28, 100).name = "Transfert_vente_effectif_delta"
	var famille := Accord.famille(str(joueur.get("poste", "")))
	var comptes := Accord.effectif_par_poste(app)
	if inclus and etat in ["recue", "relevee", "conclue"] and comptes.has(famille): comptes[famille] = int(comptes[famille]) - 1
	var x := 640.0
	for nom: String in comptes:
		var concerne := nom == famille and (retire or etat in ["recue", "relevee"])
		if not concerne and comptes.size() > 5: continue
		var mot := "%s %d" % [nom, int(comptes[nom])]
		x += T.pastille(fond, x, y + 16, mot, Pieces.ORANGE if concerne else Charte.IVOIRE_2, "", "Transfert_vente_poste_%s" % nom.validate_node_name()) + 8.0
		if concerne:
			T.texte(fond, x, y + 40, "▼ 1", Charte.PERTE, 20, 60, HORIZONTAL_ALIGNMENT_LEFT, 700)
			x += 70.0

## Vestiaire, supporters, président : lus dans les conséquences annoncées par le moteur (mêmes sources que l'ancienne fenêtre).
static func climat(offre: Dictionary) -> Dictionary:
	var textes: Array = offre.get("consequences", []) if offre.get("consequences") is Array else []
	var ensemble := " ".join(PackedStringArray(textes)).to_lower()
	return {"vestiaire": ensemble.contains("vestiaire"), "supporters": ensemble.contains("supporters"), "president": ensemble.contains("président") or ensemble.contains("president")}

static func _climat(fond: Control, y: float, offre: Dictionary, avant: Dictionary) -> void:
	# Une fois l'offre réglée, le climat annoncé avant la décision reste affiché.
	var lecture: Dictionary = climat(offre) if not offre.is_empty() else avant.get("climat", {})
	if lecture.is_empty(): return
	var x := 380.0
	x += T.pastille(fond, x, y + 16, "Vestiaire · Tendu" if lecture.vestiaire else "Vestiaire · Calme", Pieces.BLEU, "warning" if lecture.vestiaire else "check", "Transfert_vente_vestiaire") + 12.0
	x += T.pastille(fond, x, y + 16, "Supporters · Déçus" if lecture.supporters else "Supporters · Calmes", Pieces.ORANGE, "warning" if lecture.supporters else "check", "Transfert_vente_supporters") + 12.0
	T.pastille(fond, x, y + 16, "Président · Satisfait" if lecture.president else "Président · Neutre", Pieces.VIOLET, "check" if lecture.president else "shield", "Transfert_vente_president")

static func _mutations(app: Control, fond: Control, y: float, offre: Dictionary, a: Dictionary) -> void:
	var ventes: Variant = app.model.get("sales")
	var fenetre: Dictionary = ventes.get("window", {}) if ventes is Dictionary and ventes.get("window") is Dictionary else {}
	var accord: Dictionary = a.get("accord", {}) if a.get("accord") is Dictionary else {}
	var differe: Variant = offre.get("deferred") if not offre.is_empty() else null
	var arrivee := "immediate"
	if differe is Dictionary: arrivee = T.date_courte(differe.get("date", "")) if not str(differe.get("date", "")).is_empty() else "plus tard"
	elif not accord.is_empty(): arrivee = str(accord.get("arrivee", "immediate"))
	var ouverte := bool(fenetre.get("open", true))
	var x := 380.0
	x += T.pastille(fond, x, y + 16, "Ouverts" if ouverte else "Fermés", Pieces.VERT if ouverte else Pieces.ROUGE, "check" if ouverte else "lock", "Transfert_vente_mutations") + 12.0
	var immediat := arrivee == "immediate"
	T.pastille(fond, x, y + 16, "Départ immédiat" if immediat else "Accord effectif au " + arrivee, Pieces.TURQUOISE if immediat else Pieces.ORANGE, "arrow", "Transfert_vente_depart")

## Mot court du refus d'accepter une offre reçue, d'après la phrase du moteur (vente-joueurs.cjs, venteRaisonAccepter).
static func motif_accepter(raison: String) -> String:
	if raison.contains("Match en cours"): return "match"
	if raison.contains("déjà conclu") or raison.contains("Vente conclue") or raison.contains("pré-contrat"): return "signe"
	if raison.contains("prêt"): return "en_pret"
	if raison.contains("plafond"): return "plafond"
	if raison.contains("lus disponible"): return "caduque"
	return "indisponible"

## Accepter, « Demander plus » (trois paliers à un clic), Refuser. Chaque action part dès le clic.
static func _actions(app: Control, cadre: Control, zone: Rect2, offre: Dictionary, id: String) -> void:
	var fond := D.rect(cadre, zone, Charte.BANDEAU_ENTETE, Charte.RAYON_CARTE)
	fond.name = "Transfert_vente_actions"
	var offre_id := str(offre.get("id", ""))
	var fee := int(offre.get("fee", 0))
	var valeur := float(offre.get("value", 0))
	var accepter_ok: bool = bool((offre.get("accept", {}) as Dictionary).get("available", false)) if offre.get("accept") is Dictionary else false
	var haut := zone.position.y + (zone.size.y - 64.0) / 2.0
	# Accepter : le bouton principal (contour marqué ; l'aplat doré reste à « Continuer »).
	var accepter := T.action(cadre, Rect2(zone.position.x + 24, haut, 360, 64), "✓ Accepter · " + T.argent(fee), "Transfert_vente_accepter", func():
		garder_avant(app, id)
		T.envoyer(app, "sale_answer", {"offerId": offre_id, "action": "accept", "confirmed": true}), true)
	var raison := str((offre.get("accept", {}) as Dictionary).get("reason", "")) if offre.get("accept") is Dictionary else ""
	Ferme.si(accepter, not accepter_ok, motif_accepter(raison), T.sans_mutations(raison))
	if not accepter_ok:
		T.pastille(fond, 24, zone.size.y - 38, "Acceptation bloquée", Pieces.ROUGE, "lock", "Transfert_vente_bloque", Callable(), T.sans_mutations(raison))
	# Demander plus : trois paliers.
	var contre: Dictionary = offre.get("counter", {}) if offre.get("counter") is Dictionary else {}
	var disponible := bool(contre.get("available", false))
	var pourcents: Array = contre.get("percents", [5, 10, 15]) if contre.get("percents") is Array else [5, 10, 15]
	# Paliers comparés en entiers : le JSON du moteur rend des flottants (5.0), et 5 in [5.0] est faux.
	var autorises: Array = []
	for v: Variant in (contre.get("availablePercents") if contre.get("availablePercents") is Array else pourcents): autorises.append(int(v))
	var x := 420.0
	T.legende(fond, x, 40, "Demander plus", 300)
	if not disponible and offre.get("countered") != null:
		T.pastille(fond, x + 250, 12, "Déjà relancé · +%d %%" % int(offre.countered), Charte.IVOIRE_3, "lock", "Transfert_vente_relance_faite")
	var largeur := 272.0
	for i in pourcents.size():
		var pourcent := int(pourcents[i])
		var possible := disponible and pourcent in autorises
		var montant := relance(fee, pourcent)
		var identifiant := "Transfert_vente_plus_%d" % pourcent
		var carte := D.rect(fond, Rect2(x + i * (largeur + 14.0), 58, largeur, 84.0 if zone.size.y < 160 else 92.0), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = identifiant + "_carte"
		carte.set_meta("pourcent", pourcent)
		carte.set_meta("montant", montant)
		T.chiffre(carte, 16, 40, "+%d %%" % pourcent, Charte.IVOIRE if possible else Charte.IVOIRE_3, 34, 104)
		T.texte(carte, 260, 38, T.argent(montant), Charte.IVOIRE_2, 18, 146, HORIZONTAL_ALIGNMENT_RIGHT)
		var accueil := accueil_relance(pourcent, float(fee), valeur)
		if possible: T.pastille_accueil(carte, 12, 48, accueil, identifiant + "_accueil")
		elif disponible: T.pastille(carte, 12, 48, "Plafond", Pieces.ORANGE, "", identifiant + "_plafond")
		carte.set_meta("accueil", accueil)
		if possible:
			Pieces.rendre_cliquable(carte, carte.size, func():
				garder_avant(app, id)
				T.envoyer(app, "sale_answer", {"offerId": offre_id, "action": "counter", "percent": pourcent}), identifiant, "+%d %%" % pourcent, "", Charte.RAYON_CARTE)
	# Refuser : rouge, à contour.
	var refuser := T.action(cadre, Rect2(zone.position.x + zone.size.x - 24 - 240, haut, 240, 64), "× Refuser", "Transfert_vente_refuser", func():
		garder_avant(app, id)
		T.envoyer(app, "sale_answer", {"offerId": offre_id, "action": "decline"}))
	for style_etat in ["normal", "hover", "pressed"]:
		var style := C.box(Color(Pieces.ROUGE, .10) if style_etat != "normal" else Color.TRANSPARENT, Pieces.ROUGE, Charte.RAYON_PILULE, 18)
		style.content_margin_top = C.px(6)
		style.content_margin_bottom = C.px(6)
		refuser.add_theme_stylebox_override(style_etat, Charte.sans_ombre(style))
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: refuser.add_theme_color_override(cle, Pieces.ROUGE)
