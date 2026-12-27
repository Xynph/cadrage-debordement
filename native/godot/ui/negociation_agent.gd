extends RefCounted
## Négociation de la prolongation avec l'agent, sur le même écran que la recrue (image B « discussion sujet par sujet »
## choisie par Léo le 07/12/2026 ; briques de immersive08/discussion_contrat.gd et reglage_montant.gd) :
##  - à gauche, la discussion : en-tête (le joueur : portrait et nom → fiche, Niveau / Potentiel en lettres, poste · âge ;
##    son agent : portrait → la discussion, nom → sa petite fenêtre, agence, caractère s'il est découvert), sujets (Rôle,
##    Salaire, Durée ; un clic choisit) et propositions, fil des répliques de l'agent (contrat actuel en tête), puis
##    « Ta réplique » : cartes du sujet choisi (rôles et leur demande ; salaire − / + autour du champ OfferSalary et
##    raccourcis demande / contre-offre ; durées) ; un clic applique, rien n'est envoyé ;
##  - à droite, le récapitulatif : rôle, temps de jeu, salaire, durée, prime de prolongation fixe, écart avec l'agent,
##    masse salariale, trésorerie et le seul bouton doré « Signer » (bouton Valider de la fenêtre), la croix en haut.
##    Sous 1920 × 1080 la fenêtre prend tout l'écran.
## Données moteur : quote.roles {attendu, liste[{role, salary, refus}]} (native/engine/role-contrat.cjs) : demande et refus
## de chaque rôle ; ctx.role est envoyé avec l'offre (contract_negotiation.gd). Le moteur ne garde que la dernière
## contre-offre : le fil n'invente aucun historique.
## Petite fenêtre « Disponibilité » (fiche joueur) : remplace le bouton « Proposer aux autres clubs ».
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const G = preload("res://ui/game_skin.gd")
const Salary = preload("res://ui/salary_display.gd")
const Offre = preload("res://ui/offre_visuelle.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Role = preload("res://ui/role_contrat.gd")
const Guidee = preload("res://ui/offre_guidee.gd")
const AgentJoueur = preload("res://ui/agent_joueur.gd")
const Dc = preload("res://ui/immersive08/discussion_contrat.gd")
const Reglage = preload("res://ui/immersive08/reglage_montant.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Jauges = preload("res://ui/immersive08/jauges_reglement.gd")
const Ferme = preload("res://ui/ferme.gd")
const K := Dc.COULEURS
const LARGEUR := 1900.0
## Récapitulatif (droite) et barre « Ta réplique » (bas de la discussion), en unités du gabarit.
const RECAP := 560.0
const H_BARRE := 262.0
const HAUTEUR := 1160.0
## Marges de la fenêtre autour de la toile (pixels réels).
const MARGE_X := 70
const MARGE_Y := 74  # 32 en haut et en bas de la fenêtre, 10 pour les écarts : la toile reste entière
## Repères du temps de jeu promis (idée 16, native/engine/role-contrat.cjs SEUILS) : minutes par match.
const ROLE_MINUTES := {"titulaire":"50 min / match", "rotation":"20 min / match", "espoir":"1 match / 4", "appoint":"—"}
const ROLE_ICONE := {"titulaire":"ball", "rotation":"renew", "espoir":"school", "appoint":"people"}

# --- Données -----------------------------------------------------------------------------------------------------------

## Rôles de l'offre envoyés par le moteur : {role: {salary, refus}} (vide si le moteur ne les donne pas).
static func roles_offre(quote: Dictionary) -> Dictionary:
	var out := {}
	var roles: Variant = quote.get("roles")
	if roles is Dictionary and roles.get("liste") is Array:
		for r: Variant in roles.liste:
			if r is Dictionary and str(r.get("role", "")) in Role.ROLES: out[str(r.role)] = r
	return out

## Rôle que la hiérarchie du club lui donne (sans supplément de salaire).
static func role_attendu(quote: Dictionary) -> String:
	var roles: Variant = quote.get("roles")
	var attendu := str(roles.get("attendu", "")) if roles is Dictionary else ""
	return attendu if attendu in Role.ROLES else ""

## Le rôle promis est obligatoire dès que le moteur donne les rôles de l'offre.
static func role_requis(ctx: Dictionary) -> bool:
	return not roles_offre(ctx.quote).is_empty()

static func role_manquant(ctx: Dictionary) -> bool:
	return role_requis(ctx) and str(ctx.get("role", "")).is_empty()

static func _roles_memoire(app: Control) -> Dictionary:
	var valeur: Variant = app.management_ui.get("negociation_roles")
	if not valeur is Dictionary:
		valeur = {}
		app.management_ui["negociation_roles"] = valeur
	return valeur

## Rôle repris d'une discussion en cours (contre-offre reçue : l'offre se rouvre avec le rôle déjà promis).
static func _role_repris(ctx: Dictionary) -> String:
	if str(ctx.negotiation.get("status", "")) != "counter": return ""
	var id := str(ctx.player.get("id", ""))
	var r := str(ctx.negotiation.get("role", _roles_memoire(ctx.app).get(id, "")))
	# Après un rechargement : le rôle de la dernière offre, gardé par le moteur dans la discussion (offreGardee, envoyée avec
	# la clé `memoriser`).
	if r.is_empty():
		var gardee: Variant = ctx.negotiation.get("offreGardee")
		if gardee is Dictionary: r = str((gardee as Dictionary).get("role", ""))
	var roles := roles_offre(ctx.quote)
	return r if roles.has(r) and str(roles[r].get("refus", "")).is_empty() else ""

## Plus petit salaire qu'une prolongation peut porter (le plancher du champ, celui du moteur).
static func plancher(ctx: Dictionary) -> int:
	return roundi(float(ctx.salary.get_meta("salary_minimum_weekly", 0))) if ctx.get("salary") is SpinBox else 0

## Demande affichée d'un rôle pour la durée choisie : le seuil de l'agent (prolongation, role-contrat.cjs seuils[annees - 1]),
## sinon la demande du rôle ; `repli` sans rôle connu ; jamais sous le plancher (le moteur refuserait ce montant).
static func _demande_role(ctx: Dictionary, role: String, repli: int = -1) -> int:
	var s := Offre.seuil_du_role(ctx.quote, role, int(ctx.years.value))
	if s < 0: s = Offre.demande_du_role(ctx.quote, role)
	if s < 0: s = repli
	return maxi(s, plancher(ctx)) if s >= 0 else s

## Signature impossible : rôle à promettre ou prime de prolongation hors trésorerie (le moteur refuserait). Un salaire sous la
## demande reste envoyable : c'est ainsi qu'on obtient une contre-offre ou la rupture.
static func signature_bloquee(ctx: Dictionary) -> bool:
	if role_manquant(ctx): return true
	if not bool(ctx.get("prolongation", false)): return false
	var d := donnees(ctx)
	return str(d.prime) != "ok"

## Offre guidée au recrutement : prime en crans et clause libératoire négociables (devis `offre` du moteur).
static func offre_guidee(ctx: Dictionary) -> bool:
	return not ctx.get("prolongation", false) and not Guidee.offre(ctx).is_empty()

## État d'une ligne : "ok" (accord, vert), "proche" (orange), "loin" (rouge), "attente" (gris, rôle pas encore promis).
static func donnees(ctx: Dictionary) -> Dictionary:
	var val := Offre.valeurs(ctx)
	var app: Control = ctx.app
	var negociation: Dictionary = ctx.negotiation
	var signe := bool(ctx.get("signe", false))
	# Signé : la contre-offre est close (plus de pastille « CONTRE »).
	var contre := str(negociation.get("status", "")) == "counter" and not signe
	var retrait := bool(ctx.phase.get("blocked", false)) and not signe
	# Demande et contre-offre jamais sous le plancher : le moteur refuse un salaire plus bas.
	if val.prolongation: val.demande = maxi(int(val.demande), plancher(ctx))
	var cible := maxi(int(negociation.get("salary", val.demande)), plancher(ctx)) if contre else int(val.demande)
	# Offre guidée : la clause libératoire et la prime en plus abaissent ce qu'il demande (même calcul que le moteur).
	if not contre and offre_guidee(ctx):
		cible -= Guidee.baisse(ctx, int(val.demande), int(val.annees), str(Guidee.extras(ctx).clause), Guidee.prime_en_plus(ctx, int(val.annees)))
	var propose := int(val.propose)
	var etat_salaire := "ok" if propose >= cible else "proche" if float(propose) >= .9 * cible else "loin"
	var etat_duree := "ok"
	if contre and int(val.annees) != int(negociation.get("years", val.annees)): etat_duree = "proche"
	var fee := maxi(0, int(val.fee))
	var budget: Dictionary = val.budget
	var etat_prime := "ok"
	if not budget.is_empty() and int(budget.get("disponible", 0)) < fee: etat_prime = "loin"
	elif val.prolongation and (val.cash is int or val.cash is float) and int(val.cash) < fee: etat_prime = "loin"
	var choisi := str(ctx.get("role", ""))
	var accord := not bool(val.prolongation)
	var duree_hors := false
	if val.prolongation and bool(ctx.quote.get("available", false)):
		var seuils: Array = roles_offre(ctx.quote).get(choisi, {}).get("seuils", [])
		var annees := int(val.annees)
		var accord_ordinaire := annees >= 1 and annees <= seuils.size() and propose >= int(seuils[annees - 1])
		var reprend := bool(negociation.get("signable", false)) and annees == int(negociation.get("years", 0)) \
			and propose == cible and choisi == str(negociation.get("role", ""))
		accord = accord_ordinaire or reprend
		duree_hors = not seuils.is_empty() and (annees < 1 or annees > seuils.size())
		# L'agent accepte ce montant pour cette durée (seuils du moteur) : jamais « trop bas » à l'écran.
		if accord: etat_salaire = "ok"
		# Prime de prolongation hors trésorerie : le moteur refuse la signature, donc pas d'accord.
		if etat_prime != "ok": accord = false
	var attendu := role_attendu(ctx.quote)
	var etat_role := "ok" if not choisi.is_empty() or not role_requis(ctx) else "attente"
	var paie := P.payroll(app.model)
	var masse := float(paie.players_weekly)
	# Signé : la masse et la trésorerie du modèle comptent déjà ce contrat ; rompu : plus rien n'est engagé.
	var ajout := 0 if signe or retrait else propose - (int(val.actuel) if val.prolongation else 0)
	var finance: Dictionary = app.model.get("finance", {})
	var saison: Variant = finance.get("budget")
	var d := val.duplicate()
	d.merge({"id":str(ctx.player.get("id", "")), "contre":contre, "retrait":retrait, "cible":cible, "tentatives":load("res://ui/contract_negotiation.gd").tentatives(ctx.quote),
		"contre_annees":int(negociation.get("years", 0)), "salaire":etat_salaire, "duree":etat_duree, "prime":etat_prime, "accord":accord,
		"attendu":attendu, "choisi":choisi, "role":etat_role, "requis":role_requis(ctx), "masse":masse, "ajout":ajout, "apres":masse + ajout,
		"semaines":int(paie.weeks), "saison":saison if saison is Dictionary else {}, "guidee":offre_guidee(ctx),
		"plafond_jauges":Jauges.donnees(app).seasons[0].cap if Jauges.a_masse(Jauges.donnees(app)) else null,
		"base":_demande_role(ctx, attendu, int(ctx.quote.get("salary", val.demande))), "signe":signe, "duree_hors":duree_hors,
		"disponible":bool(ctx.quote.get("available", false)),
		# Rien à payer : signé (la trésorerie du modèle a déjà payé la prime) ou rompu (aucune prime ne sera payée).
		"prime_payee":signe or retrait})
	var etats: Array = [etat_role, etat_salaire, etat_duree, etat_prime]
	# Clause libératoire : l'agent l'accepte toujours (plus elle est basse, plus il baisse sa demande).
	if d.guidee: etats.append("ok")
	d["clauses"] = etats.size()
	d["accords"] = 0 if etat_role == "attente" else etats.count("ok")
	return d

static func couleur_etat(etat: String) -> Color:
	return {"ok":Pieces.VERT, "proche":Pieces.ORANGE, "loin":Pieces.ROUGE}.get(etat, Charte.IVOIRE_3)

static func icone_etat(etat: String) -> String:
	return {"ok":"check", "proche":"renew", "loin":"warning"}.get(etat, "lock")

## Fil de la conversation (choix C de Léo, 07/12/2026) : [genre, texte, couleur, tendance] ; genre « agent » (bulle de
## l'agent) ou « rangee » (texte = role / salaire / duree : tes réponses en pastilles). Seulement ce que le jeu sait : la
## demande de chaque rôle, la dernière contre-offre du moteur, l'état d'accord déjà calculé (donnees). La réaction au rôle
## est une tendance (▲ / ▼), jamais un effet chiffré.
static func fil(d: Dictionary, quote: Dictionary) -> Array:
	var liste: Array = []
	# Contrat signé dans cette fenêtre (réponse du moteur : meta.negotiation « signed » pour ce joueur).
	if bool(d.get("signe", false)):
		liste.append(["agent", "Marché conclu.", Pieces.VERT])
		return liste
	if d.retrait:
		liste.append(["agent", "On arrête là pour aujourd’hui.", Pieces.ROUGE])
		return liste
	var choisi := str(d.choisi)
	if bool(d.requis):
		liste.append(["agent", "Quel rôle pour lui ?", Pieces.BLEU])
		if not str(d.attendu).is_empty(): liste.append(["agent", _phrase("%s, il demande %s" % [Role.libelle(str(d.attendu)), Salary.exact(d.base)]), Charte.IVOIRE])
		liste.append(["rangee", "role", Charte.IVOIRE])
		if choisi.is_empty():
			# Discussion rouverte (rechargement) : sa dernière contre-offre reste dite, rôle promis ou pas.
			if d.contre: liste.append(["agent", _phrase("Pas sous %s" % Salary.exact(d.cible)), Pieces.ORANGE])
			if not bool(quote.get("available", false)) and not str(quote.get("reason", "")).is_empty(): liste.append(["agent", str(quote.reason), Pieces.ROUGE])
			return liste
		var rang := Role.rang(choisi) - Role.rang(str(d.attendu))
		if str(d.attendu).is_empty() or rang == 0: liste.append(["agent", "Ça lui va.", Pieces.VERT])
		elif rang < 0: liste.append(["agent", "Il signe des deux mains.", Pieces.VERT, "haut"])
		else: liste.append(["agent", "Il espérait mieux.", Pieces.ORANGE, "bas"])
	liste.append(["agent", _phrase("Mon client demande %s" % Salary.exact(d.demande)), Charte.IVOIRE])
	if d.contre: liste.append(["agent", _phrase("Pas sous %s" % Salary.exact(d.cible)), Pieces.ORANGE])
	liste.append(["rangee", "salaire", Charte.IVOIRE])
	liste.append(["agent", ("%d à %d saisons." % [int(d.min), int(d.max)]) if int(d.min) != int(d.max) else "%d saison%s." % [int(d.min), "s" if int(d.min) > 1 else ""], Charte.IVOIRE])
	liste.append(["rangee", "duree", Charte.IVOIRE])
	# Réplique tirée du résultat réel (seuils du moteur pour ce rôle et cette durée), jamais l'inverse.
	if not bool(quote.get("available", false)):
		if not str(quote.get("reason", "")).is_empty(): liste.append(["agent", str(quote.reason), Pieces.ROUGE])
	elif str(d.prime) != "ok": liste.append(["agent", "La prime ne passe pas.", Pieces.ROUGE])
	elif bool(d.accord): liste.append(["agent", "Marché conclu si tu signes.", Pieces.VERT])
	elif str(d.salaire) != "ok" and not bool(d.get("duree_hors", false)): liste.append(["agent", "Trop bas.", couleur_etat(str(d.salaire))])
	return liste

## Phrase de l'agent terminée par un point (sans doubler celui d'une abréviation : « /sem. »).
static func _phrase(texte: String) -> String:
	return texte if texte.ends_with(".") else texte + "."

# --- Construction ------------------------------------------------------------------------------------------------------

## Fenêtre compacte (sous 1920 × 1080) : elle prend tout l'écran et la carte du contrat passe sous le fil.
static func compacte() -> bool:
	return C.density < .75

## Toile en unités du gabarit : LARGEUR × HAUTEUR dès 1920 × 1080 ; plus petit, tout l'écran moins les marges de la fenêtre.
static func taille_toile(ecran: Vector2) -> Vector2:
	if not compacte() or ecran.x <= 0: return Vector2(LARGEUR, HAUTEUR)
	return Vector2(maxf(1200.0, (ecran.x - 28 - MARGE_X) / C.density), maxf(700.0, (ecran.y - 68 - MARGE_Y) / C.density))

static func taille_fenetre(ecran: Vector2) -> Vector2i:
	var t := taille_toile(ecran)
	return Vector2i(roundi(t.x * C.density) + MARGE_X, roundi(t.y * C.density) + MARGE_Y)

## Taille de police du gabarit qui donne au moins 13 px réels (1280 × 720 : 26 unités).
## Légende en capitales, jamais sous 13 px réels (T.legende reste à 18 unités : 9 px en 1280).
static func _legende(parent: Node, x: float, base: float, valeur: String, largeur: float = 0) -> Label:
	return D.text(parent, x, base, valeur.to_upper(), _ft(18), Charte.IVOIRE_3, 600, largeur, HORIZONTAL_ALIGNMENT_LEFT)

static func _ft(taille: float) -> int:
	return ceili(maxf(taille, 13.0 / C.density))

static func _mesure(texte: String, taille: int, police: Font = null) -> float:
	var f: Font = police if police != null else C.BODY
	return f.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Toile de la prolongation : remplace l'ancienne présentation, mêmes champs envoyés. ctx.signer / ctx.fermer : boutons
## Valider et Annuler de la fenêtre, posés sur la toile (Signer doré, croix).
static func construire(body: Control, ctx: Dictionary) -> Control:
	var toile := Control.new()
	toile.name = "OffreVisuelle"
	toile.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(toile)
	body.move_child(toile, 0)
	var dessin := Control.new()
	dessin.name = "NegoDessin"
	dessin.mouse_filter = Control.MOUSE_FILTER_PASS
	toile.add_child(dessin)
	for champ: Variant in [ctx.salary, ctx.years, ctx.get("signer"), ctx.get("fermer")]:
		if not champ is Control: continue
		if (champ as Control).get_parent() != null: (champ as Control).get_parent().remove_child(champ)
		toile.add_child(champ)
	# − / + du salaire autour du champ (créés une fois : le maintien survit aux redessins).
	ctx["salaire_crans"] = Reglage.equiper_champ(toile, ctx.salary, "NegoSalaire", 100, K)
	if not ctx.has("role"):
		var repris := _role_repris(ctx)
		if not repris.is_empty(): ctx["role"] = repris
	# Discussion rouverte sur une contre-offre (avec ou sans rechargement) : la durée de la contre-offre, puis le salaire
	# demandé pour ce rôle et cette durée (jamais le salaire du devis, demandé sans rôle).
	if str(ctx.negotiation.get("status", "")) == "counter":
		var annees := int(ctx.negotiation.get("years", 0))
		if annees >= int(ctx.years.min_value) and annees <= int(ctx.years.max_value): ctx.years.set_value_no_signal(annees)
	if ctx.has("role"): actualiser_salaire_prolongation(ctx)
	# À l'ouverture, la discussion commence par le rôle promis (repris d'une contre-offre : déjà allumé, un clic le confirme).
	if role_requis(ctx) and not ctx.has("sujet"): ctx["sujet"] = "role"
	# ctx est rangé sur la toile ; les fonctions rangées dans ctx ne capturent que des nœuds (jamais ctx lui-même : un
	# dictionnaire qui se contient par une fonction ne serait jamais libéré).
	toile.set_meta("ctx", ctx)
	var redessiner := func(): if is_instance_valid(toile): _dessiner(toile, dessin, toile.get_meta("ctx"))
	ctx["redessiner"] = redessiner
	ctx.salary.value_changed.connect(func(_x: float): redessiner.call())
	# Durée changée : tant que le salaire n'a pas été touché, il suit la demande (seuil du rôle pour cette durée).
	ctx.years.value_changed.connect(func(_x: float):
		if is_instance_valid(toile) and not actualiser_salaire_prolongation(toile.get_meta("ctx")): redessiner.call())
	# − / + : le montant est le tien (il ne suit plus la demande).
	for b: Variant in ctx.salaire_crans:
		if b is Button: (b as Button).button_down.connect(func(): if is_instance_valid(toile): toile.get_meta("ctx")["salaire_personnalise"] = true)
	var duree: SpinBox = ctx.years
	duree.get_line_edit().focus_entered.connect(func(): duree.modulate.a = 1.0)
	duree.get_line_edit().focus_exited.connect(func(): duree.modulate.a = 0.0)
	redessiner.call()
	return toile

static func _dessiner(toile: Control, dessin: Control, ctx: Dictionary) -> void:
	if not is_instance_valid(dessin): return
	Offre._vider(dessin)
	var taille := taille_toile(Vector2(ctx.get("ecran", Vector2.ZERO)))
	toile.custom_minimum_size = taille * C.density
	D.place(dessin, Rect2(Vector2.ZERO, taille))
	var d := donnees(ctx)
	var w := taille.x
	var h := taille.y
	var manque := bool(d.requis) and str(d.choisi).is_empty()
	# Sujet choisi : le rôle tant qu'il manque, sinon le salaire ; sans rôle promis, seul le rôle se discute.
	var sujets := _sujets(ctx)
	if manque or str(ctx.get("sujet", "")) not in sujets.map(func(s: Dictionary): return str(s.cle)):
		ctx["sujet"] = "role" if manque else "salaire"
	# --- Discussion (gauche) ---
	var wl := w - RECAP - 20.0
	var M := Dc.panneau(dessin, Rect2(0, 0, wl, h), "NegoDiscussion")
	var tete := Control.new()
	tete.name = "NegoEntete"
	tete.mouse_filter = Control.MOUSE_FILTER_PASS
	M.add_child(tete)
	D.place(tete, Rect2(24, 22, wl - 48, 100))
	_entete(toile, tete, ctx, d, wl - 48)
	D.line(M, Vector2(24, 140), Vector2(wl - 24, 140), K.trait)
	_rangee_sujets(toile, M, ctx, d, sujets, wl, manque)
	var barre_y := h - H_BARRE
	_fil(M, ctx, d, Rect2(24, 222, wl - 48, barre_y - 222 - 14))
	_replique(toile, M, ctx, d, Rect2(24, barre_y, wl - 48, H_BARRE - 20), manque)
	# --- Récapitulatif (droite) ---
	_recap(toile, dessin, ctx, d, Rect2(w - RECAP, 0, RECAP, h), manque)
	Offre._marquer(toile)
	var maj: Variant = ctx.get("maj_signature")
	if maj is Callable and (maj as Callable).is_valid(): (maj as Callable).call(manque or str(d.prime) != "ok")

## Clic sur un rôle : promis tout de suite ; la proposition suit la demande du rôle si elle y était.
static func choisir_role(ctx: Dictionary, role: String) -> void:
	var roles := roles_offre(ctx.quote)
	if not roles.has(role) or not str(roles[role].get("refus", "")).is_empty(): return
	var avant := _demande_role(ctx, str(ctx.get("role", "")), int(ctx.quote.get("salary", -1)))
	ctx["role"] = role
	_roles_memoire(ctx.app)[str(ctx.player.get("id", ""))] = role
	var apres := _demande_role(ctx, role)
	var actuel := Salary.input_weekly(ctx.salary)
	var attente: Dictionary = ctx.get("salaire_role_attente", {})
	# Plusieurs rôles peuvent être choisis avant le retour du moteur. Le champ garde son montant jusqu'au déverrouillage.
	if actuel != int(attente.get("champ", actuel)):
		attente = {}
		ctx.erase("salaire_role_attente")
	if not bool(ctx.get("salaire_personnalise", false)) and apres >= 0 and int(attente.get("demande", actuel)) == avant:
		if apres == actuel:
			ctx.erase("salaire_role_attente")
		else:
			ctx["salaire_role_attente"] = {"champ": actuel, "demande": apres}
	appliquer_salaire_du_role(ctx)
	(ctx.redessiner as Callable).call()

static func appliquer_salaire_du_role(ctx: Dictionary) -> void:
	var salaire: SpinBox = ctx.salary
	if not salaire.editable or not ctx.has("salaire_role_attente"): return
	var attente: Dictionary = ctx.salaire_role_attente
	ctx.erase("salaire_role_attente")
	if not bool(ctx.get("salaire_personnalise", false)) and Salary.input_weekly(salaire) == int(attente.champ):
		Salary.set_input_weekly(salaire, float(attente.demande))

static func actualiser_salaire_prolongation(ctx: Dictionary) -> bool:
	var salaire: SpinBox = ctx.salary
	if not salaire.editable: return false
	ctx.erase("salaire_role_attente")
	if bool(ctx.get("salaire_personnalise", false)): return false
	var demande := _demande_role(ctx, str(ctx.get("role", "")), maxi(int(ctx.quote.get("salary", Salary.input_weekly(salaire))), plancher(ctx)))
	var minimum := roundi(float(salaire.get_meta("salary_minimum_weekly")))
	var maximum := roundi(float(salaire.get_meta("salary_maximum_weekly")))
	demande = clampi(demande, minimum, maximum)
	if demande == Salary.input_weekly(salaire): return false
	Salary.set_input_weekly(salaire, float(demande))
	return true

static func _titre(parent: Node, x: float, y: float, texte: String, couleur: Color = Charte.IVOIRE_2, taille: int = 17, largeur: float = 500) -> Label:
	var l := D.text(parent, x, y, texte.to_upper(), taille, couleur, 700, largeur)
	l.add_theme_font_override("font", Charte.TITRE_GRAS_ITALIQUE)
	return l

static func _gros(parent: Node, x: float, y: float, texte: String, couleur: Color, taille: int = 30, largeur: float = 300, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, y, texte, taille, couleur, 800, largeur, align)
	l.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	return l

static func _icone(parent: Node, zone: Rect2, id: String, couleur: Color) -> TextureRect:
	var image := TextureRect.new()
	image.texture = C.icon_texture(id, couleur)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)
	return image

static func _avatar_agent(parent: Node, x: float, y: float, d: float) -> Panel:
	var rond := D.rect(parent, Rect2(x, y, d, d), Color(Pieces.BLEU, .18), Charte.RAYON_PILULE, Pieces.BLEU)
	rond.name = "NegoAgentAvatar"
	_icone(rond, Rect2(d * .2, d * .2, d * .6, d * .6), "people", Pieces.BLEU)
	return rond

## Ferme la fenêtre puis ouvre la fiche complète du joueur (clic sur son nom ou son portrait).
static func _ouvrir_fiche(ctx: Dictionary) -> void:
	var app: Control = ctx.app
	var fiche := {"kind":"player", "id":str(ctx.player.get("id", ""))}
	var fermer: Variant = ctx.get("fermer")
	if fermer is Button and is_instance_valid(fermer): (fermer as Button).pressed.emit()
	if "navigation_controller" in app and app.navigation_controller != null: app.navigation_controller.open_entity(fiche)

## Pastille du bandeau : fond teinté, icône, mot. Renvoie sa largeur (unités).
static func _tag(parent: Node, x: float, y: float, h: float, texte: String, couleur: Color, icone: String = "", id: String = "", taille: int = 18) -> float:
	var ft := _ft(taille)
	var gauche := 14.0 + (ft + 8.0 if not icone.is_empty() else 0.0)
	var largeur := gauche + _mesure(texte.to_upper(), ft, Charte.TITRE_GRAS_ITALIQUE) + 16.0
	var pilule := D.rect(parent, Rect2(x, y, largeur, h), Charte.PANNEAU_3.lerp(couleur, .22), Charte.RAYON_PILULE)
	if not id.is_empty(): pilule.name = id
	if not icone.is_empty(): _icone(pilule, Rect2(12, (h - ft) / 2.0, ft, ft), icone, couleur)
	var l := _titre(pilule, gauche, h / 2.0 + ft * .36, texte, couleur, ft, largeur - gauche - 6)
	l.name = (id if not id.is_empty() else "NegoTag") + "Texte"
	return largeur

# --- En-tête : le joueur et son agent -----------------------------------------------------------

static func _entete(toile: Control, parent: Control, ctx: Dictionary, d: Dictionary, w: float) -> void:
	var joueur: Dictionary = ctx.player
	var app: Control = ctx.app
	var bloc := D.rect(parent, Rect2(0, 0, w * .6, 100), Color.TRANSPARENT)
	bloc.name = "NegoIdentite"
	var cote := 88.0
	var anneau := D.rect(bloc, Rect2(0, 6, cote, cote), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	anneau.name = "OffrePortraitCadre"
	anneau.clip_contents = true
	var portrait := G.portrait(0, int(cote), joueur)
	portrait.name = "ContractPlayerPortrait"
	portrait.set_meta("player_id", str(joueur.get("id", "")))
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2.ZERO
	anneau.add_child(portrait)
	D.place(portrait, Rect2(0, 0, cote, cote))
	Pieces.rendre_cliquable(anneau, Vector2(cote, cote), func(): _ouvrir_fiche(ctx), "OffrePortraitLien", "Fiche · " + str(joueur.get("name", "")), "", Charte.RAYON_CARTE)
	var x := cote + 20
	_titre(bloc, x, 30, "Prolongation", Charte.OR, _ft(17), 300).name = "NegoSurtitre"
	var taille_nom := 46
	var nom_texte := str(joueur.get("name", "—")).to_upper()
	var largeur_nom := minf(_mesure(nom_texte, taille_nom, Charte.TITRE_EXTRA_ITALIQUE) + 8, w * .6 - x - 300)
	var nom := _gros(bloc, x, 82, nom_texte, Charte.IVOIRE, taille_nom, largeur_nom)
	nom.name = "OffreNom"
	D.fit_title(nom, largeur_nom, 56, 1, 24)
	var cadre_nom := D.rect(bloc, Rect2(x - 4, 38, largeur_nom + 8, 56), Color.TRANSPARENT, Charte.RAYON_PETIT)
	cadre_nom.name = "OffreNomCadre"
	Pieces.rendre_cliquable(cadre_nom, Vector2(largeur_nom + 8, 56), func(): _ouvrir_fiche(ctx), "OffreNomLien", "Fiche · " + str(joueur.get("name", "")), "", Charte.RAYON_PETIT)
	x += largeur_nom + 18
	var Staff: Variant = load("res://ui/notation_staff.gd")
	var model: Dictionary = app.model if app.model is Dictionary else {}
	var niveau: Dictionary = Staff.lettre_niveau(model, joueur, true)
	var potentiel: Dictionary = Staff.lettre_champ(joueur, "potential", true, model)
	Staff.pastille_note(bloc, x, 60, niveau, 46, "OffreNiveau")
	x += Staff.largeur_note(niveau, 46) + 10
	Staff.pastille_note(bloc, x, 60, potentiel, 46, "OffrePotentiel")
	x += Staff.largeur_note(potentiel, 46) + 14
	x += _tag(bloc, x, 43, 34, "%s · %s ans" % [str(joueur.get("pos", "—")), G.n(joueur.get("age", "—"))], Pieces.BLEU, "", "OffreDetail", 17)
	# L'agent du joueur : portrait (clic = la discussion), nom (clic = sa petite fenêtre), agence, caractère s'il est connu.
	var xa := maxf(x + 40, w * .5)
	D.rect(parent, Rect2(xa - 28, 14, 2, 72), Color(Charte.IVOIRE, .12))
	var agent := D.rect(parent, Rect2(xa, 0, w - xa, 100), Color.TRANSPARENT)
	agent.name = "NegoAgent"
	var pid := str(joueur.get("id", ""))
	var ag := AgentJoueur.de_joueur(app, pid)
	var largeur_agent := w - xa - 104
	if ag.is_empty():
		_avatar_agent(agent, 0, 6, cote)
		_titre(agent, 104, 46, "Agent", Pieces.VIOLET, _ft(26), largeur_agent)
		D.text(agent, 104, 80, "de " + str(joueur.get("name", "")), _ft(17), Charte.IVOIRE_2, 600, largeur_agent, HORIZONTAL_ALIGNMENT_LEFT, true).name = "NegoAgentNom"
	else:
		AgentJoueur.poser_portrait(agent, Rect2(0, 6, cote, cote), ag, "NegoAgentAvatar", Pieces.VIOLET)
		AgentJoueur.lien_nom(app, toile, agent, Rect2(104, 10, minf(largeur_agent, _mesure(str(ag.get("nom", "")), 30, Charte.TITRE_EXTRA_ITALIQUE) + 30), 46), ag, _ft(30), "NegoAgentNom", Charte.IVOIRE, pid, AgentJoueur.ligne_de(joueur, "effectif"))
		var agence := D.text(agent, 104, 84, str(ag.get("agence", "")), _ft(17), Charte.IVOIRE_2, 600, minf(largeur_agent, _mesure(str(ag.get("agence", "")), _ft(17)) + 6), HORIZONTAL_ALIGNMENT_LEFT, true)
		agence.name = "NegoAgentAgence"
		var mot := str(ag.get("caractere", ""))
		if not mot.is_empty():
			_tag(agent, 104 + agence.size.x / C.density + 12, 62, 28, mot, Pieces.ORANGE, "", "NegoAgentCaractere", 14)
	Pieces.rendre_cliquable(agent.get_node("NegoAgentAvatar"), Vector2(cote, cote), func(): Offre._fenetre_discussion(toile, ctx, d), "NegoAgentLien", str(ag.get("nom", "Agent de " + str(joueur.get("name", "")))), "", Charte.RAYON_CARTE)

# --- Sujets et propositions ------------------------------------------------------------------------------------------------

## Sujets de la prolongation : rôle promis (si le moteur donne les rôles), salaire, durée. Pas de prime libre ni de clause.
static func _sujets(ctx: Dictionary) -> Array:
	var liste: Array = []
	if role_requis(ctx): liste.append({"cle": "role", "mot": "Rôle promis", "icone": "flag", "couleur": K.role})
	liste.append({"cle": "salaire", "mot": "Salaire", "icone": "money", "couleur": K.salaire})
	liste.append({"cle": "duree", "mot": "Durée", "icone": "calendar", "couleur": K.duree})
	return liste

## Rangée des sujets (un clic choisit ; sans rôle promis, seul le rôle est ouvert) et les trois propositions de la journée
## (la discussion en petite fenêtre au clic). Nœuds NegoSujet_<cle> (meta choisi) et …Lien, OffreEtape, NegoPropo_n.
static func _rangee_sujets(toile: Control, M: Control, ctx: Dictionary, d: Dictionary, sujets: Array, wl: float, manque: bool) -> void:
	var y := 158.0
	_legende(M, 28, y + 31, "Sujets", 110)
	var x := 124.0
	for s: Dictionary in sujets:
		var cle := str(s.cle)
		var mot := str(s.mot).to_upper()
		var l := Kit.largeur(mot, _ft(19)) + 62.0
		var actif := cle == "role" or not manque
		var choisir := func() -> void:
			ctx["sujet"] = cle
			(ctx.redessiner as Callable).call()
		Dc.choix(M, Rect2(x, y, l, 46), mot, s.couleur, cle == str(ctx.sujet), "NegoSujet_" + cle, choisir, actif, "", str(s.icone), _ft(19))
		x += l + 12.0
	var etape := D.rect(M, Rect2(wl - 24 - 300, y - 3, 300, 52), Color.TRANSPARENT, Charte.RAYON_PILULE)
	etape.name = "OffreEtape"
	# Mot calé contre les pastilles, à sa largeur réelle : « Discussion close » n'est jamais coupé à 1280.
	var mot_e := "Discussion close" if d.retrait else "Propositions"
	var lm := _mesure(mot_e.to_upper(), _ft(15), Charte.TITRE_GRAS_ITALIQUE) + 12
	_titre(etape, 160 - lm, 34, mot_e, Pieces.ROUGE if d.retrait else K.texte_2, _ft(15), lm)
	for n in 3:
		var faite := n < int(d.tentatives)
		var en_cours: bool = n == int(d.tentatives) and not d.retrait
		var couleur: Color = Pieces.ROUGE if d.retrait else K.texte if en_cours else Pieces.ORANGE if faite else K.texte_3
		var rond := D.rect(etape, Rect2(170 + n * 44, 7, 38, 38), couleur if en_cours else K.fond_2.lerp(couleur, .3 if faite else 0.0), Charte.RAYON_PILULE, couleur)
		rond.name = "NegoPropo_%d" % (n + 1)
		D.text(rond, 19, 27, str(n + 1), _ft(17), K.encre if en_cours else couleur, 800, 36, HORIZONTAL_ALIGNMENT_CENTER)
	Pieces.rendre_cliquable(etape, Vector2(300, 52), func(): Offre._fenetre_discussion(toile, ctx, d), "OffreEtapeLien", "Propositions", "", Charte.RAYON_PILULE)

# --- Le fil (gauche) ---------------------------------------------------------------------------------------------------

## Fil de la discussion : contrat actuel en tête (rôle, salaire, échéance, conseil du staff : moteur conseilStaff), puis les
## répliques de l'agent (`fil`, seulement ce que le jeu sait), calées en bas comme une conversation ; les plus anciennes
## sortent s'il manque de la place.
static func _fil(M: Control, ctx: Dictionary, d: Dictionary, zone: Rect2) -> void:
	var fond := D.rect(M, zone, Color.TRANSPARENT, 0)
	fond.name = "NegoFil"
	# Contrat actuel lu dans le modèle (après une signature dans cette fenêtre : le nouveau contrat).
	var joueur: Dictionary = P.player(ctx.app.model, str(ctx.player.get("id", "")))
	if joueur.is_empty(): joueur = ctx.player
	var morceaux: Array = []
	var actuel := Role.role(joueur)
	if not actuel.is_empty(): morceaux.append([Role.libelle(actuel), Role.couleur(actuel), "star"])
	morceaux.append([Salary.exact(joueur.get("salary")), Charte.IVOIRE, ""])
	var fin: Variant = joueur.get("contractEnd")
	if fin != null: morceaux.append(["Fin " + G.contract_year(fin), Pieces.ORANGE, "hourglass"])
	var Socle: Variant = load("res://ui/contract_review_socle.gd")
	var conseil: String = Socle.conseil(joueur)
	if conseil != "aucun":
		var c: Array = Socle.CONSEILS[conseil]
		morceaux.append(["Staff : " + str(c[0]), c[2], "check"])
	var hb := 40.0
	var largeur_bandeau := 32.0 + _mesure("CONTRAT ACTUEL", _ft(15), Charte.TITRE_GRAS_ITALIQUE) + 16
	for m: Array in morceaux: largeur_bandeau += 14.0 + (_ft(17) + 8.0 if not str(m[2]).is_empty() else 0.0) + _mesure(str(m[0]).to_upper(), _ft(17), Charte.TITRE_GRAS_ITALIQUE) + 16 + 10
	largeur_bandeau = minf(largeur_bandeau, zone.size.x)
	var bandeau := D.rect(fond, Rect2(0, 0, largeur_bandeau, hb + 24), K.fond_2, Charte.RAYON_CARTE, K.trait)
	bandeau.name = "NegoContratActuel"
	var bx := 16.0
	_titre(bandeau, bx, 12 + hb / 2.0 + _ft(15) * .36, "Contrat actuel", K.texte_2, _ft(15), 200)
	bx += _mesure("CONTRAT ACTUEL", _ft(15), Charte.TITRE_GRAS_ITALIQUE) + 16
	for i in morceaux.size():
		var m: Array = morceaux[i]
		if bx > largeur_bandeau - 60: break
		bx += _tag(bandeau, bx, 12, hb, str(m[0]), m[1], str(m[2]), "NegoActuel_%d" % i, 17) + 10
	var elements: Array = fil(d, ctx.quote).filter(func(e: Array) -> bool: return str(e[0]) == "agent")
	var hb_bulle := maxf(56.0, _ft(19) + 30.0)
	var pas := 12.0
	var haut := hb + 24 + 64
	while not elements.is_empty() and elements.size() * (hb_bulle + pas) > zone.size.y - haut:
		elements.remove_at(0)
	var y := zone.size.y - elements.size() * (hb_bulle + pas) + pas
	# Séparateur « Proposition n » au-dessus des répliques.
	var etiquette := "Discussion close" if d.retrait else "Proposition %d" % (int(d.tentatives) + 1)
	var we := _mesure(etiquette.to_upper(), _ft(15), Charte.TITRE_GRAS_ITALIQUE) + 24
	var ys := y - 30
	D.line(fond, Vector2(8, ys), Vector2((zone.size.x - we) / 2.0, ys), K.trait)
	D.line(fond, Vector2((zone.size.x + we) / 2.0, ys), Vector2(zone.size.x - 8, ys), K.trait)
	_titre(fond, (zone.size.x - we) / 2.0 + 12, ys + _ft(15) * .36, etiquette, Pieces.ROUGE if d.retrait else K.texte_3, _ft(15), we).name = "NegoSeparateur"
	var ag := AgentJoueur.de_joueur(ctx.app, str(joueur.get("id", "")))
	for i in elements.size():
		var e: Array = elements[i]
		_bulle_fil(fond, 0, y, zone.size.x * .72, hb_bulle, str(e[1]), e[2], "NegoBulle_%d" % i, ag, str(e[3]) if e.size() > 3 else "")
		y += hb_bulle + pas

## Bulle de l'agent : son visage, puis le texte sur un fond teinté de la couleur du message ; `tendance` « haut » / « bas »
## ajoute un triangle.
static func _bulle_fil(parent: Node, x: float, y: float, largeur_max: float, h: float, texte: String, couleur: Color, id: String, ag: Dictionary, tendance: String = "") -> void:
	var ft := _ft(19)
	var v := h - 8
	if ag.is_empty():
		var rond := D.rect(parent, Rect2(x, y + 4, v, v), Color(Pieces.BLEU, .18), Charte.RAYON_PILULE)
		rond.name = id + "Visage"
		_icone(rond, Rect2(v * .2, v * .2, v * .6, v * .6), "people", Pieces.BLEU)
	else:
		AgentJoueur.poser_portrait(parent, Rect2(x, y + 4, v, v), ag, id + "Visage")
	var triangle := ft * .7
	var w := minf(largeur_max - v - 14, _mesure(texte, ft) + 36 + (triangle + 10 if not tendance.is_empty() else 0.0))
	var fond: Color = K.agent_bulle if couleur == Charte.IVOIRE else K.agent_bulle.lerp(couleur, .22)
	var bulle := D.rect(parent, Rect2(x + v + 14, y, w, h), fond, Charte.RAYON_CARTE)
	bulle.name = id
	var t := D.text(bulle, 16, h / 2.0 + ft * .36, texte, ft, couleur if couleur != Charte.IVOIRE else Charte.IVOIRE, 600, w - 30 if tendance.is_empty() else w - 32 - triangle, HORIZONTAL_ALIGNMENT_LEFT, true)
	t.name = id + "Texte"
	if not tendance.is_empty():
		var fleche := Polygon2D.new()
		fleche.name = id + "Tendance"
		fleche.set_meta("tendance", tendance)
		var c := Vector2(w - 18 - triangle / 2.0, h / 2.0) * C.density
		var r := triangle / 2.0 * C.density
		var sens := 1.0 if tendance == "bas" else -1.0
		fleche.polygon = PackedVector2Array([c + Vector2(-r, -r * .7 * sens), c + Vector2(r, -r * .7 * sens), c + Vector2(0, r * .8 * sens)])
		fleche.color = couleur
		fleche.antialiased = true
		bulle.add_child(fleche)

## Bulle : à gauche pour l'agent (fond panneau), à droite pour toi. Renvoie la hauteur prise (petite fenêtre Disponibilité).
static func _bulle(parent: Node, x: float, y: float, largeur_max: float, texte: String, couleur: Color, agent: bool, id: String) -> float:
	var px := maxi(C.plancher, C.px(19))
	var w := minf(largeur_max, C.BODY.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / C.density + 32)
	var bx := x if agent else x + largeur_max - w
	var fond := Charte.PANNEAU_3.lerp(couleur, .22) if couleur != Charte.IVOIRE else Charte.PANNEAU_3
	var bulle := D.rect(parent, Rect2(bx, y, w, 44), fond, 14, Color(couleur, .7) if couleur != Charte.IVOIRE else Color.TRANSPARENT)
	bulle.name = id
	D.text(bulle, 16, 29, texte, 19, couleur, 600, w - 24, HORIZONTAL_ALIGNMENT_LEFT, true).name = id + "Texte"
	return 52.0
## Champ de saisie habillé comme une pastille de la rangée : ni flèches ni cadre système.
static func _habiller_champ(champ: SpinBox, taille: int, couleur: Color, allume: bool) -> void:
	var vide := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	for icone in ["updown", "up", "up_hover", "up_pressed", "up_disabled", "down", "down_hover", "down_pressed", "down_disabled"]:
		champ.add_theme_icon_override(icone, vide)
	for style in ["up_background", "up_background_hovered", "up_background_pressed", "up_background_disabled", "down_background",
			"down_background_hovered", "down_background_pressed", "down_background_disabled", "field_and_buttons_separator", "up_down_buttons_separator"]:
		champ.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for constante in ["buttons_width", "field_and_buttons_separation", "buttons_vertical_separation", "set_min_buttons_width_from_icons"]:
		champ.add_theme_constant_override(constante, 0)
	var ligne := champ.get_line_edit()
	var fond := C.box(couleur if allume else Charte.PANNEAU_2, Color.TRANSPARENT if allume else Color(couleur, .55), Charte.RAYON_PILULE, 0)
	var focus := C.box(Color.TRANSPARENT, Charte.OR, Charte.RAYON_PILULE, 0)
	Charte.sans_ombre(fond)
	Charte.sans_ombre(focus)
	ligne.add_theme_stylebox_override("normal", fond)
	ligne.add_theme_stylebox_override("read_only", fond)
	ligne.add_theme_stylebox_override("focus", focus)
	ligne.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ligne.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	ligne.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	for nom in ["font_color", "font_uneditable_color"]:
		ligne.add_theme_color_override(nom, Charte.PANNEAU if allume else Charte.IVOIRE)
	champ.custom_minimum_size = Vector2.ZERO
	ligne.custom_minimum_size = Vector2.ZERO
	ligne.add_theme_constant_override("minimum_character_width", 0)

# --- Barre « Ta réplique » (bas de la discussion) ------------------------------------------------------------------------

## Position d'un nœud dessiné dans le repère de la toile (unités du gabarit) : les champs et − / + vivent sur la toile.
static func _dans_toile(toile: Control, noeud: Node) -> Vector2:
	var decalage := Vector2.ZERO
	var n: Node = noeud
	while n != null and n != toile:
		if n is Control: decalage += (n as Control).position / C.density
		n = n.get_parent()
	return decalage

## Cartes du sujet choisi. Rôle : les quatre rôles (demande et temps de jeu de chacun ; refusé : grisé, raison en bulle ;
## drapeau sur le rôle attendu). Salaire et durée ensemble : − / + autour du champ OfferSalary (montant affiché = montant
## envoyé, dans l'unité du joueur), raccourcis vers la demande et la contre-offre ; durées possibles et leur fin.
static func _replique(toile: Control, M: Control, ctx: Dictionary, d: Dictionary, zone: Rect2, manque: bool) -> void:
	var barre := D.rect(M, zone, Color.TRANSPARENT, 0)
	barre.name = "NegoReplique"
	barre.set_meta("sujet", str(ctx.sujet))
	_legende(barre, 4, 22, "Ta réplique", 300)
	var y := 36.0
	var hc := zone.size.y - y
	if str(ctx.sujet) == "role":
		_carte_role(barre, ctx, d, Rect2(0, y, minf(zone.size.x, 1100.0), hc))
		ctx.salary.visible = false
		Reglage.placer_champ(ctx.salaire_crans, ctx.salary, Rect2(0, 0, 200, 72), false)
	else:
		var ls := minf(720.0, zone.size.x * .56)
		_carte_salaire(toile, barre, ctx, d, Rect2(0, y, ls, hc), str(ctx.sujet) == "salaire", not manque)
		_carte_duree(barre, ctx, d, Rect2(ls + 16, y, zone.size.x - ls - 16, hc), str(ctx.sujet) == "duree")

static func _carte_role(barre: Control, ctx: Dictionary, d: Dictionary, zone: Rect2) -> void:
	var manque := bool(d.requis) and str(d.choisi).is_empty()
	var carte := Dc.carte(barre, zone, "Rôle promis", "flag", K.conseil if manque else K.role, true, "NegoCarteRole")
	var roles := roles_offre(ctx.quote)
	var lr := minf(230.0, (zone.size.x - 40.0 - 36.0) / 4.0)
	for j in Role.ROLES.size():
		var role: String = Role.ROLES[j]
		var info: Dictionary = roles.get(role, {})
		var refus := str(info.get("refus", ""))
		var zr := Rect2(20 + j * (lr + 12.0), 64, lr, 64)
		var r := role
		# Rôle promis : la discussion passe au salaire (le rôle reste modifiable par son sujet).
		var promettre := func() -> void:
			ctx["sujet"] = "salaire"
			choisir_role(ctx, r)
		var actif := refus.is_empty() and not bool(d.retrait)
		var carte_r := Dc.choix(carte, zr, Role.libelle(role), Role.couleur(role), str(d.choisi) == role, "NegoRoleCarte_" + role, promettre, actif, refus, str(ROLE_ICONE[role]), 21)
		var lien := carte_r.get_node_or_null("NegoRoleCarte_%sLien" % role)
		if lien != null: lien.name = "NegoRole_" + role
		if role == str(d.attendu): _icone(carte_r, Rect2(lr - 26, 6, 20, 20), "flag-solid", Pieces.ORANGE).name = "NegoRoleAttendu"
		if not refus.is_empty() and not bool(d.retrait):
			var ferme_r := Ferme.etiquette(carte, Rect2(zr.position.x, 142, lr, 30), "trop_age" if role == "espoir" else "refus_joueur", "NegoRoleFerme_" + role, refus)
			ferme_r.position.x += maxf(0.0, (lr * C.density - ferme_r.get_combined_minimum_size().x) / 2.0)
		if refus.is_empty() and info.has("salary"):
			T.texte(carte, zr.position.x + lr / 2.0, 160, Salary.exact_amount(_demande_role(ctx, role, int(info.salary))), K.demande, _ft(19), lr, HORIZONTAL_ALIGNMENT_CENTER, 700).name = "NegoRoleDemande_" + role
		T.texte(carte, zr.position.x + lr / 2.0, 188, str(ROLE_MINUTES.get(role, "—")), K.texte_3, _ft(15), lr, HORIZONTAL_ALIGNMENT_CENTER, 600).name = "NegoRoleTemps_" + role

static func _carte_salaire(toile: Control, barre: Control, ctx: Dictionary, d: Dictionary, zone: Rect2, choisie: bool, montre: bool) -> void:
	var carte := Dc.carte(barre, zone, "Salaire " + G.salary_period(true), "money", K.salaire, choisie, "NegoCarteSalaire")
	var salaire: SpinBox = ctx.salary
	var zr := Rect2(20, 64, minf(400.0, zone.size.x - 40.0), 72)
	_habiller_reglage(salaire, K.salaire)
	salaire.visible = montre
	Reglage.placer_champ(ctx.salaire_crans, salaire, Rect2(_dans_toile(toile, carte) + zr.position, zr.size), montre)
	if not montre:
		D.text(carte, zr.position.x + zr.size.x / 2.0, zr.position.y + 48, "—", 34, K.texte_3, 800, zr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	# Raccourcis : la demande de l'agent pour le rôle promis (exacte), puis sa dernière contre-offre (moteur).
	var yr := 152.0
	var x := 20.0
	_legende(carte, x, yr + 27, "Demande", 120)
	x += Kit.largeur("DEMANDE", _ft(15)) + 18.0
	var demande := int(d.demande)
	var mot_d := Salary.exact_amount(demande)
	var ld := Kit.largeur(mot_d, 19) + 64.0
	var reprendre_demande := func() -> void:
		ctx["salaire_personnalise"] = false
		Salary.set_input_weekly(salaire, float(demande))
	var pd := Dc.choix(carte, Rect2(x, yr, ld, 40), mot_d, K.demande, int(d.propose) == demande, "NegoSalaireDemande", reprendre_demande, salaire.editable, "", "arrow", 19)
	var texte_d := pd.get_node_or_null("NegoSalaireDemandeTexte")
	if texte_d != null and not str(d.choisi).is_empty(): texte_d.name = "NegoRoleDemande_" + str(d.choisi)
	x += ld + 12.0
	if d.contre:
		var reprendre: Button = ctx.reuse
		var reprise := func() -> void:
			if is_instance_valid(reprendre) and not reprendre.disabled: reprendre.pressed.emit()
		var mot_c := "Contre-offre " + Salary.exact_amount(d.cible)
		Dc.choix(carte, Rect2(x, yr, minf(Kit.largeur(mot_c, 19) + 64.0, zone.size.x - x - 16.0), 40), mot_c, K.reponse, int(d.propose) == int(d.cible), "OffreContreOffre", reprise, true, "", "mail", 19)

static func _carte_duree(barre: Control, ctx: Dictionary, d: Dictionary, zone: Rect2, choisie: bool) -> void:
	var carte := Dc.carte(barre, zone, "Durée", "calendar", K.duree, choisie, "NegoCarteDuree")
	var n0 := int(ctx.years.min_value)
	var nb := maxi(1, int(ctx.years.max_value) - n0 + 1)
	var lx := minf(220.0, (zone.size.x - 40.0 - 12.0 * (nb - 1)) / nb)
	for k in nb:
		var n := n0 + k
		var zx := 20.0 + k * (lx + 12.0)
		var choisir := func() -> void: ctx.years.value = n
		Dc.choix(carte, Rect2(zx, 64, lx, 64), "%d saison%s" % [n, "s" if n > 1 else ""], K.duree, int(d.annees) == n, "NegoDuree_%d" % n, choisir, ctx.years.editable, "", "", 21)
		T.texte(carte, zx + lx / 2.0, 160, "Fin " + G.contract_year(int(d.premiere) + n - 1), K.texte_2, _ft(17), lx, HORIZONTAL_ALIGNMENT_CENTER, 700).name = "NegoDureeFin_%d" % n
		# Durée de la dernière contre-offre de l'agent (moteur).
		if d.contre and int(d.contre_annees) == n:
			var lv := Kit.largeur("CONTRE", _ft(14)) + 18.0
			var hv := float(_ft(14)) + 10.0
			var v := D.rect(carte, Rect2(maxf(zx + lx - lv - 6, 80.0 + Kit.largeur("DURÉE", Dc.corps(21))), 62 - hv, lv, hv), K.reponse, Charte.RAYON_PILULE)
			v.name = "NegoDureeContre"
			D.text(v, 9, hv * .74, "CONTRE", _ft(14), K.encre, 800)

## Champ du salaire habillé comme le montant du réglage : grand chiffre de la couleur du salaire, sans flèches système.
static func _habiller_reglage(champ: SpinBox, couleur: Color) -> void:
	_habiller_champ(champ, 34, couleur, false)
	var ligne := champ.get_line_edit()
	var fond := C.box(K.fond_2, K.trait, Charte.RAYON_CARTE, 0)
	var focus := C.box(K.fond_2, couleur, Charte.RAYON_CARTE, 0)
	Charte.sans_ombre(fond)
	Charte.sans_ombre(focus)
	ligne.add_theme_stylebox_override("normal", fond)
	ligne.add_theme_stylebox_override("read_only", fond)
	ligne.add_theme_stylebox_override("focus", focus)
	for nom in ["font_color", "font_uneditable_color"]: ligne.add_theme_color_override(nom, couleur)
	_montant_ecrit(champ, couleur)

## Montant du champ écrit comme partout (« 2 715 € /sem. », espace des milliers) : une étiquette posée sur la saisie, qui
## s'efface quand le champ a le focus (la saisie au clavier reste celle du SpinBox). Nœud NegoSalaireAffiche.
static func _montant_ecrit(champ: SpinBox, couleur: Color) -> void:
	var ligne := champ.get_line_edit()
	var l := ligne.get_node_or_null("NegoSalaireAffiche") as Label
	if l == null:
		l = Label.new()
		l.name = "NegoSalaireAffiche"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		ligne.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var basculer := func() -> void:
			if not is_instance_valid(l) or not is_instance_valid(ligne): return
			var saisie := ligne.has_focus()
			l.visible = not saisie
			var teinte: Color = ligne.get_meta("nego_couleur", Charte.IVOIRE)
			for nom in ["font_color", "font_uneditable_color"]: ligne.add_theme_color_override(nom, teinte if saisie else Color.TRANSPARENT)
		ligne.focus_entered.connect(basculer)
		ligne.focus_exited.connect(basculer)
	ligne.set_meta("nego_couleur", couleur)
	l.text = Salary.exact(Salary.input_weekly(champ))
	l.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	l.add_theme_font_size_override("font_size", ligne.get_theme_font_size("font_size"))
	l.add_theme_color_override("font_color", couleur)
	var saisie := ligne.has_focus()
	l.visible = not saisie
	for nom in ["font_color", "font_uneditable_color"]: ligne.add_theme_color_override(nom, couleur if saisie else Color.TRANSPARENT)

# --- Récapitulatif (droite) ------------------------------------------------------------------------------------------------

## Ligne du récapitulatif : pictogramme, titre, liseré d'état (ok / proche / loin), valeur posée par l'appelant. Nœud `id`
## (meta etat).
static func _ligne(R: Control, y: float, W: float, id: String, titre: String, icone: String, couleur: Color, etat: String) -> Panel:
	var h := 60.0
	var fond := D.rect(R, Rect2(16, y, W - 32, h), Color.TRANSPARENT, Charte.RAYON_CARTE)
	fond.name = id
	fond.set_meta("etat", etat)
	D.line(R, Vector2(24, y), Vector2(W - 24, y), K.trait)
	if etat != "attente" and etat != "": D.rect(fond, Rect2(0, 12, 5, h - 24), couleur_etat(etat), 2).name = id + "Etat"
	var boite := D.rect(fond, Rect2(12, 12, 36, 36), Color(couleur, .16), Charte.RAYON_CARTE)
	_icone(boite, Rect2(9, 9, 18, 18), icone, couleur)
	D.text(fond, 60, 37, titre.to_upper(), _ft(17), K.texte_2 if etat != "attente" else K.texte_3, 800, maxf(220.0, W * .5)).name = id + "Libelle"
	return fond

static func _recap(toile: Control, dessin: Control, ctx: Dictionary, d: Dictionary, zone: Rect2, manque: bool) -> void:
	var R := Dc.panneau(dessin, zone, "NegoRecap")
	var W := zone.size.x
	var vide := manque or bool(d.retrait)
	_titre(R, 24, 46, "Prolongation", K.surtitre, _ft(15), 260).name = "NegoRecapSurtitre"
	var mots := str(ctx.player.get("name", "")).split(" ", false)
	var court := (mots[0].left(1) + ". " + " ".join(mots.slice(1))) if mots.size() > 1 else str(ctx.player.get("name", ""))
	# Nom entier : la taille baisse pour qu'un nom long tienne (jamais coupé).
	var nom := _gros(R, 24, 90, court.to_upper(), K.texte, _ft(28), W - 220)
	nom.name = "NegoCarteNom"
	D.fit_title(nom, W - 220, 40, 1, _ft(16))
	var statut := ["Signé", K.accord] if bool(d.signe) else ["Close", Pieces.ROUGE] if d.retrait else ["Accord", K.accord] if bool(d.accord) and not manque else ["Contre-offre", K.reponse] if d.contre else ["Brouillon", K.brouillon]
	Dc.etiquette(R, W - 24 - 58 - 14, 28, str(statut[0]), statut[1], "NegoStatut")
	var fermer: Variant = ctx.get("fermer")
	if fermer is Button:
		var b := fermer as Button
		b.text = "✕"
		C.style_bouton_contour(b, 26)
		b.tooltip_text = "Fermer"
		D.place(b, Rect2(zone.position.x + W - 24 - 58, 20, 58, 58))
	var y := 120.0
	var vf := 28
	var choisi := str(d.choisi)
	# Rôle et temps de jeu promis.
	var l_role := _ligne(R, y, W, "NegoLigneRole", "Rôle", "flag", K.role, "attente" if manque else str(d.role))
	T.chiffre(l_role, W - 40, 40, Role.libelle(choisi) if not choisi.is_empty() else "—", Role.couleur(choisi) if not choisi.is_empty() else K.texte_3, vf, 240, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoLigneRoleValeur"
	y += 60
	var l_temps := _ligne(R, y, W, "NegoLigneTemps", "Temps de jeu", "clock", K.role, "attente" if choisi.is_empty() else "")
	T.chiffre(l_temps, W - 40, 40, str(ROLE_MINUTES.get(choisi, "—")), K.texte if not choisi.is_empty() else K.texte_3, vf, 260, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 60
	# Salaire : le montant qui sera envoyé.
	var l_sal := _ligne(R, y, W, "NegoLigneSalaire", "Salaire", "money", K.salaire, "attente" if manque else str(d.salaire))
	T.chiffre(l_sal, W - 40, 40, "—" if vide else Salary.exact(d.propose), K.texte_3 if vide else couleur_etat(str(d.salaire)), vf, 300, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoLigneSalaireValeur"
	y += 60
	# Durée : « 2 saisons · 2028 » ; le champ OfferYears reste dessous pour le clavier (invisible tant qu'il n'a pas le focus).
	var l_dur := _ligne(R, y, W, "NegoLigneDuree", "Durée", "calendar", K.duree, "attente" if manque else str(d.duree))
	var wl := W - 32
	var saisons := "%d saison%s" % [int(d.annees), "s" if int(d.annees) > 1 else ""]
	var wfin := Kit.largeur(str(d.fin), vf) + 16
	var wan := Kit.largeur(saisons + " · ", vf) + 8
	var hsaisie := maxf(46.0, 25.0 / C.density)
	ctx.years.suffix = "saison%s" % ("s" if int(d.annees) > 1 else "")
	_habiller_champ(ctx.years, _ft(22), Pieces.VIOLET, false)
	D.place(ctx.years, Rect2(zone.position.x + 16 + wl - wfin - wan - 28, y + (60 - hsaisie) / 2.0, wfin + wan + 24, hsaisie))
	ctx.years.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctx.years.get_line_edit().mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctx.years.modulate.a = 1.0 if ctx.years.get_line_edit().has_focus() else 0.0
	ctx.years.visible = not manque
	y += 60
	var l_prime := _ligne(R, y, W, "NegoLignePrime", "Prime" if C.density < .6 else LF.libelle("prime_prolongation"), "money", K.prime, "attente" if manque else str(d.prime))
	y += 60
	var l_ecart := _ligne(R, y, W, "NegoTuileEcart", "Écart avec l’agent", "renew", K.demande, "attente" if manque else str(d.salaire))
	y += 60
	if vide:
		for l: Control in [l_dur, l_prime, l_ecart]: T.chiffre(l, W - 40, 40, "—", K.texte_3, vf, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		T.chiffre(l_dur, wl - wfin - 6, 40, saisons + " ·", K.duree, vf, wan, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoLigneDureeValeur"
		var fin_cadre := D.rect(l_dur, Rect2(wl - wfin - 4, 10, wfin, 40), Color.TRANSPARENT, Charte.RAYON_PILULE)
		fin_cadre.name = "NegoTuileFin"
		T.chiffre(fin_cadre, wfin - 8, 30, str(d.fin), K.duree, vf, wfin - 8, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoTuileFinValeur"
		Pieces.rendre_cliquable(fin_cadre, Vector2(wfin, 40), func(): Offre._fenetre_duree(toile, d), "NegoTuileFinLien", "Fin du contrat", "", Charte.RAYON_PILULE)
		var prime := G.euros(maxi(0, int(d.fee))) if int(d.fee) >= 0 else "—"
		var wpv := Kit.largeur(prime, vf) + 8
		T.chiffre(l_prime, W - 40, 40, prime, couleur_etat(str(d.prime)) if str(d.prime) != "ok" else K.prime, vf, wpv, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoLignePrimeValeur"
		Pieces.pastille(l_prime, W - 40 - wpv - 14 - Pieces.largeur_pastille("Fixe", "lock", _ft(18)), 13, "Fixe", "lock", "NegoLignePrimeFixe", "", K.texte_2, Charte.PANNEAU_3, Callable(), _ft(18))
		var ecart := int(d.propose) - int(d.cible)
		T.chiffre(l_ecart, W - 40, 40, ("+" if ecart > 0 else "−" if ecart < 0 else "") + Salary.exact_amount(absi(ecart)), couleur_etat(str(d.salaire)), vf, 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoTuileEcartValeur"
		Pieces.rendre_cliquable(l_sal, Vector2(wl, 60), func(): Offre._fenetre_salaire(toile, d), "NegoLigneSalaireLien", "Salaire", "", Charte.RAYON_CARTE)
		Pieces.rendre_cliquable(l_dur, Vector2(wl - wfin - 10, 60), func(): Offre._fenetre_duree(toile, d), "NegoLigneDureeLien", "Durée", "", Charte.RAYON_CARTE)
		Pieces.rendre_cliquable(l_prime, Vector2(wl, 60), func(): Offre._fenetre_budget(toile, d), "NegoLignePrimeLien", LF.libelle("prime_prolongation"), "", Charte.RAYON_CARTE)
		Pieces.rendre_cliquable(l_ecart, Vector2(wl, 60), func(): Offre._fenetre_salaire(toile, d), "NegoTuileEcartLien", "Écart avec l’agent", "", Charte.RAYON_CARTE)
	# Masse salariale et trésorerie, puis Signer : le bouton de validation de la fenêtre, seul aplat doré.
	_budgets(toile, R, d, Rect2(16, y + 16, W - 32, 300))
	_jauges(toile, ctx, d, vide)
	var signer: Variant = ctx.get("signer")
	if signer is Button:
		var b := signer as Button
		b.text = "Signer"
		C.style_bouton_ivoire_plein(b, _ft(30))
		b.icon = C.icon_texture("check", Charte.PANNEAU)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", C.px(_ft(26)))
		D.place(b, Rect2(zone.position.x + 24, zone.size.y - 24 - 92, W - 48, 92))

## Barre haute « avant › après » pour la prolongation en cours : nouveau salaire jusqu'à la nouvelle échéance, à la place de
## l'ancien sur les saisons déjà sous contrat. Fenêtre fermée, signée ou rompue : la barre revient à l'état du club.
static func _jauges(toile: Control, ctx: Dictionary, d: Dictionary, vide: bool) -> void:
	var app: Control = ctx.app
	if vide or bool(d.signe) or not bool(d.prolongation):
		Jauges.retirer(app)
		return
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var fin: Variant = d.get("fin_actuelle")
	var saisons := int(d.premiere) + int(d.annees) - saison
	var ancien := {"salaire": int(d.actuel), "saisons": int(fin) - saison + 1 if fin is int or fin is float else 0}
	Jauges.apres_signature(app, float(d.propose), saisons, Jauges.local_de(app, str(d.id)), false, false, ancien)
	if not toile.has_meta("jauges_suivies"):
		toile.set_meta("jauges_suivies", true)
		toile.tree_exiting.connect(func(): Jauges.retirer(app))

# --- Budgets (droite) ----------------------------------------------------------------------------------------------------

static func _budgets(toile: Control, parent: Control, d: Dictionary, zone: Rect2) -> void:
	var hm := minf(150.0, (zone.size.y - 16) / 2.0)
	var masse := D.rect(parent, Rect2(zone.position, Vector2(zone.size.x, hm)), K.fond_2, Charte.RAYON_PANNEAU, K.trait)
	masse.name = "NegoMasse"
	var w := zone.size.x
	var ajout := int(d.ajout)
	var plafond := float(d.saison.get("plafondSalarial", 0)) if d.saison.get("plafondSalarial") != null else 0.0
	if d.get("plafond_jauges") != null: plafond = float(d.plafond_jauges)
	var repere := plafond / 52.0 if plafond > 0 else -1.0
	# Contrat signé (déjà compté) ou discussion rompue : le total du club ; sinon le total une fois ce contrat signé.
	var clos := bool(d.get("signe", false)) or bool(d.get("retrait", false))
	# À l'an, le total est plus long : un peu plus petit pour garder le libellé entier en 1280×720.
	var corps := _ft(26 if Salary.period == "annual" else 30)
	_titre(masse, 24, 40, LF.intitule("salaires_joueurs") if clos else LF.intitule("salaires_apres"), Charte.IVOIRE_2, _ft(15), w - 50 - Kit.largeur(LF.montant_somme(d.apres), corps))
	_gros(masse, w - 24, 44, LF.montant_somme(d.apres), Charte.IVOIRE, corps, 220, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoMasseApres"
	var total := maxf(maxf(float(d.apres), float(d.masse)) * 1.08, repere * 1.04)
	_barre(masse, Rect2(24, 62, w - 48, 14), [[d.masse, Pieces.BLEU], [maxi(0, ajout), Pieces.VIOLET]], total, repere)
	# Signé ou rompu : rien à ajouter (le modèle compte déjà le contrat signé).
	if not bool(d.get("signe", false)) and not bool(d.get("retrait", false)):
		_tag(masse, 24, hm - 48, 32, "Ce contrat " + ("+" if ajout >= 0 else "−") + Salary.exact_amount(absi(ajout)), Pieces.VIOLET if ajout > 0 else Pieces.VERT, "", "NegoMasseAjout", 14)
	if plafond > 0: D.text(masse, w - 24, hm - 24, "plafond " + LF.montant_ligue(plafond) + ("" if Salary.period == "annual" else " " + LF.unite("plafond")), _ft(15), Charte.IVOIRE_2, 700, 240, HORIZONTAL_ALIGNMENT_RIGHT)
	Pieces.rendre_cliquable(masse, Vector2(w, hm), func(): _fenetre_masse(toile, d), "NegoMasseLien", LF.libelle("salaires_joueurs"), "", Charte.RAYON_PANNEAU)
	var tresor := D.rect(parent, Rect2(zone.position.x, zone.position.y + hm + 16, w, hm), K.fond_2, Charte.RAYON_PANNEAU, K.trait)
	tresor.name = "NegoTransferts"
	var fee := 0 if bool(d.get("prime_payee", false)) else maxi(0, int(d.fee))
	var cash := float(d.cash) if (d.cash is int or d.cash is float) else 0.0
	_titre(tresor, 24, 40, LF.libelle("tresorerie") if bool(d.get("prime_payee", false)) else LF.libelle("tresorerie_apres"), Charte.IVOIRE_2, _ft(15), w - 220)
	_gros(tresor, w - 24, 44, G.euros(cash - fee), Pieces.VERT if cash >= fee else Pieces.ROUGE, _ft(30), 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoTresorerieApres"
	_barre(tresor, Rect2(24, 62, w - 48, 14), [[maxf(0, cash - fee), Pieces.VERT], [fee, Offre.COULEUR_PRIME]], maxf(1.0, cash))
	# Signé : la trésorerie du modèle a déjà payé la prime ; rompu : aucune prime ne sera payée.
	if not bool(d.get("prime_payee", false)):
		_tag(tresor, 24, hm - 48, 32, "Prime −" + G.euros(fee), Offre.COULEUR_PRIME, "", "NegoTresoreriePrime", 14)
		D.text(tresor, w - 24, hm - 24, "avant " + G.euros(cash), _ft(15), Charte.IVOIRE_2, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT)
	Pieces.rendre_cliquable(tresor, Vector2(w, hm), func(): Offre._fenetre_budget(toile, d), "NegoTransfertsLien", LF.libelle("tresorerie"), "", Charte.RAYON_PANNEAU)

static func _barre(parent: Node, zone: Rect2, parts: Array, total: float, repere: float = -1.0) -> void:
	D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_PILULE)
	var x := zone.position.x
	for p: Array in parts:
		var w := zone.size.x * clampf(float(p[0]) / maxf(1.0, total), 0, 1)
		w = minf(w, zone.position.x + zone.size.x - x)
		if w > 1: D.rect(parent, Rect2(x, zone.position.y, w, zone.size.y), p[1], Charte.RAYON_PILULE if w > zone.size.y else 2)
		x += w
	if repere >= 0:
		var rx := zone.position.x + zone.size.x * clampf(repere / maxf(1.0, total), 0, 1)
		D.rect(parent, Rect2(rx - 2, zone.position.y - 8, 4, zone.size.y + 16), Pieces.ROUGE, 2).name = "NegoBarreRepere"

static func _fenetre_masse(toile: Control, d: Dictionary) -> void:
	var tuiles: Array = [[LF.somme(d.masse), "Actuels", Charte.IVOIRE, "lock"], [("+" if int(d.ajout) >= 0 else "−") + Salary.exact(absi(int(d.ajout))), "Ce contrat", Pieces.ORANGE, "people"], [LF.somme(d.apres), LF.libelle("salaires_apres"), Pieces.BLEU, "money"]]
	var marge: Variant = d.saison.get("margePlafond")
	if marge is int or marge is float:
		# Plafond et masse des jauges réglementaires quand elles existent, pour dire la même chose que la barre.
		if d.get("plafond_jauges") != null: marge = float(d.plafond_jauges) - float(d.masse) * 52.0
		var apres := float(marge) - float(d.ajout) * 52.0
		tuiles.append([LF.montant_ligue(apres), LF.intitule("marge_salariale"), Pieces.VERT if apres >= 0 else Pieces.ROUGE, "shield"])
	Offre._fenetre(toile, "NegoFenetreMasse", LF.libelle("salaires_joueurs"), tuiles, Pieces.BLEU)


# --- Petite fenêtre « Disponibilité » (fiche joueur, Marché des transferts) ------------------------------------------------
# Remplace le bouton « Proposer aux autres clubs » : phrase de l'agent, puis trois lignes cliquables (clic = appliqué) :
#  - Pas disponible : retire de la liste des transferts (commande sale_list) ;
#  - Liste des transferts : propose aux autres clubs (sale_list, native/engine/vente-joueurs.cjs) ;
#  - Prêt : un clic ouvre les clubs d'accueil, un clic sur un club prête le joueur jusqu'à l'intersaison (academy_loan,
#    parcours du centre : 23 ans et moins, hors des 23, 3 prêts par saison ; dist/espoirs-parcours-v78-v81.js).

## Phrase de l'agent selon la situation du joueur (statut, marché, approche d'un autre club).
static func phrase_disponibilite(joueur: Dictionary) -> Array:
	var sale: Dictionary = joueur.get("sale", {}) if joueur.get("sale") is Dictionary else {}
	var pre: Dictionary = joueur.get("preContract", {}) if joueur.get("preContract") is Dictionary else {}
	if not pre.is_empty(): return ["Un autre club l’a approché.", Pieces.ORANGE]
	if bool(sale.get("listed", false)): return ["Il sait qu’il est sur le marché.", Pieces.ORANGE]
	match str(joueur.get("status", "")):
		"Blessé": return ["Il pense d’abord à revenir.", Charte.IVOIRE]
		"Hors groupe": return ["Il veut jouer. Il écoute les autres clubs.", Pieces.ROUGE]
		"Remplaçant": return ["Il attend plus de temps de jeu.", Pieces.ORANGE]
	return ["Il est heureux ici.", Pieces.VERT]

## Mot court de la raison du moteur (venteRaisonListe) qui bloque la liste des transferts.
static func _cle_blocage(raison: String) -> String:
	if raison.begins_with("Match en cours"): return "match"
	if raison.begins_with("Vente conclue"): return "signe"
	if raison.contains("pré-contrat"): return "part_libre"
	if raison.contains("prêt"): return "en_pret"
	return "indisponible"

## Parcours du centre (prêts) : données du moteur, "" si le prêt est possible, sinon le motif court.
static func pret(app: Control, joueur: Dictionary) -> Dictionary:
	var data: Dictionary = app.model.get("clubLife", {}).get("academyPathways", {}) if app.model.get("clubLife") is Dictionary else {}
	var id := str(joueur.get("id", ""))
	var motif := ""
	if not bool(data.get("available", false)): motif = "Indisponible"
	elif not bool(data.get("active", false)): motif = "Parcours du centre inactifs"
	elif bool(data.get("locked", false)): motif = "Indisponible"
	elif int(joueur.get("age", 99)) > 23: motif = "23 ans et moins"
	elif (data.get("loans", []) as Array).size() >= 3: motif = "3 prêts cette saison"
	else:
		var eligible := false
		for s: Variant in data.get("seniors", []):
			if s is Dictionary and str(s.get("id", "")) == id: eligible = bool(s.get("loanEligible", false))
		if not eligible: motif = "Dans les 23" if joueur.get("shirtNumber") != null else "Sous contrat jusqu’au bout de la saison"
	return {"data":data, "motif":motif, "clubs":data.get("loanClubs", []) if data.get("loanClubs") is Array else []}

## Le bouton de la fiche ouvre-t-il quelque chose ? (sinon apparence neutre, grisé).
static func disponibilite_possible(app: Control, joueur: Dictionary) -> bool:
	var sale: Dictionary = joueur.get("sale", {}) if joueur.get("sale") is Dictionary else {}
	if sale.get("pending") is Dictionary: return false
	return bool(sale.get("listed", false)) or str(sale.get("blocked", "")).is_empty() or str(pret(app, joueur).motif).is_empty()

## Libellé du bouton de la fiche : « Disponibilité », ou « Liste des transferts » quand il y est.
static func libelle_disponibilite(joueur: Dictionary) -> String:
	var sale: Dictionary = joueur.get("sale", {}) if joueur.get("sale") is Dictionary else {}
	return "Liste des transferts" if bool(sale.get("listed", false)) else "Disponibilité"

## Fenêtre « Disponibilité » : phrase de l'agent, trois lignes ; `vue` "clubs" montre les clubs d'accueil du prêt.
static func ouvrir_disponibilite(page: Control, app: Control, joueur: Dictionary, vue: String = "") -> void:
	var sale: Dictionary = joueur.get("sale", {}) if joueur.get("sale") is Dictionary else {}
	var liste := bool(sale.get("listed", false))
	var bloque := str(sale.get("blocked", ""))
	var prets := pret(app, joueur)
	var clubs: Array = (prets.clubs as Array).duplicate()
	clubs.sort_custom(func(a: Variant, b: Variant): return str(a.get("name", "")) < str(b.get("name", "")))
	var hauteur := 600.0 if vue != "clubs" else 300.0 + ceilf(clubs.size() / 3.0) * 58.0
	var panneau := Fenetre.ouvrir(page, "NegoDispo", "DISPONIBILITÉ", "money", 900, minf(1100.0, hauteur))
	var contenu := Control.new()
	contenu.name = "NegoDispoContenu"
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.add_child(contenu)
	D.place(contenu, Rect2(0, 0, 900, hauteur))
	var phrase := phrase_disponibilite(joueur)
	var ag := AgentJoueur.de_joueur(app, str(joueur.get("id", "")))
	if ag.is_empty():
		_avatar_agent(contenu, 28, 84, 64)
		_titre(contenu, 108, 108, "Agent de " + str(joueur.get("name", "")), Pieces.BLEU, 18, 600)
	else:
		AgentJoueur.poser_portrait(contenu, Rect2(24, 84, 64, 64), ag, "NegoAgentAvatar", Pieces.BLEU)
		AgentJoueur.lien_nom(app, page, contenu, Rect2(108, 76, 600, 40), ag, 20, "NegoDispoAgentNom", Pieces.BLEU, str(joueur.get("id", "")))
	_bulle(contenu, 108, 122, 760, str(phrase[0]), phrase[1], true, "NegoDispoPhrase")
	if vue == "clubs":
		_dispo_clubs(page, app, joueur, contenu, prets, clubs)
		Offre._marquer(contenu)
		return
	# Prêt d'un professionnel : il se conclut dans Effectif › Prêts. La fenêtre le disait impossible (« Sous contrat jusqu'au bout de
	# la saison ») parce qu'elle ne connaissait que les prêts du centre ; la ligne y mène, joueur choisi.
	var page_prets: GDScript = load("res://ui/immersive08/prets_page.gd")
	var dans_les_23: bool = joueur.get("shirtNumber") != null
	var pret_pro: bool = not str(prets.motif).is_empty() and page_prets.ouverts(app) and not dans_les_23
	if not str(prets.motif).is_empty() and not pret_pro and dans_les_23: prets.motif = "Dans les 23"
	var lignes := [
		["garde", "Pas disponible", "lock", Charte.IVOIRE, not liste, ""],
		["liste", "Liste des transferts", "money", Pieces.ORANGE, liste, "" if liste or bloque.is_empty() else "Bloqué"],
		["pret", "Prêt", "bus", Offre.COULEUR_PRIME, false, "" if pret_pro else str(prets.motif)],
	]
	var y := 196.0
	for l: Array in lignes:
		var cle := str(l[0])
		var actif := bool(l[4])
		var motif := str(l[5])
		var couleur: Color = l[3] if motif.is_empty() else Charte.IVOIRE_3
		var ligne := D.rect(contenu, Rect2(24, y, 852, 74), Charte.SELECTION if actif else Charte.PANNEAU_2, Charte.RAYON_PETIT, couleur if actif else Color.TRANSPARENT)
		ligne.name = "NegoDispoChoix_" + cle
		D.rect(ligne, Rect2(0, 0, 6, 74), couleur, 3)
		_icone(ligne, Rect2(24, 20, 34, 34), str(l[2]), couleur)
		_gros(ligne, 76, 48, str(l[1]).to_upper(), couleur if l[3] != Charte.IVOIRE else Charte.IVOIRE, 28, 420)
		if cle == "liste": Pieces.pastille(ligne, 470, 20, "Valeur " + G.euros(sale.get("value", 0)), "money", "NegoDispoValeur", "", Offre.COULEUR_PRIME)
		if cle == "pret" and pret_pro: Pieces.pastille(ligne, 470, 20, "Clubs d’accueil", "bus", "NegoDispoClubs", "", Offre.COULEUR_PRIME)
		elif cle == "pret" and motif.is_empty(): Pieces.pastille(ligne, 470, 20, "%d clubs" % clubs.size(), "bus", "NegoDispoClubs", "", Offre.COULEUR_PRIME)
		if cle == "liste" and not motif.is_empty(): Ferme.etiquette(ligne, Rect2(844 - 24 - 190, 0, 190, 74), _cle_blocage(bloque), "NegoDispoBloque_liste", bloque)
		elif not motif.is_empty(): Pieces.pastille(ligne, 844 - 24 - Pieces.largeur_pastille(motif, "warning"), 20, motif, "warning", "NegoDispoBloque_" + cle, bloque if cle == "liste" else "", Pieces.ROUGE)
		elif actif: _icone(ligne, Rect2(844 - 56, 20, 34, 34), "check", Pieces.VERT).name = "NegoDispoActif"
		if motif.is_empty() and not actif:
			var action := Callable()
			match cle:
				"garde", "liste":
					action = func():
						Fenetre.fermer(page, "NegoDispo")
						load("res://ui/player_sales_view.gd").toggle(app, joueur)
				"pret":
					action = func():
						if not pret_pro:
							ouvrir_disponibilite(page, app, joueur, "clubs")
							return
						Fenetre.fermer(page, "NegoDispo")
						app.management_ui.roster.immersive_tab = load("res://ui/immersive08/squad_socle.gd").ONGLET_PRETS
						app.management_ui.roster.pret_joueur = str(joueur.get("id", ""))
						app.management_ui.profile_scroll = 0
						app.management_ui.erase("fiche_joueur")
						app.selected_player = ""
						app.set_meta("immersive08_full_player", false)
						if app.route == "Effectif": app._render()
						else: app._navigate("Effectif")
			Pieces.rendre_cliquable(ligne, Vector2(844, 74), action, "NegoDispoChoixLien_" + cle, str(l[1]), "", Charte.RAYON_PETIT)
		y += 86
	var tuiles := [[G.euros(sale.get("value", 0)), "valeur estimée", Offre.COULEUR_PRIME, "money"], [G.salary(joueur.get("salary", 0)), "salaire", Pieces.BLEU, "people"], [G.contract_year(joueur.get("contractEnd")) if joueur.get("contractEnd") != null else "—", "fin de contrat", Offre.COULEUR_DUREE, "calendar"]]
	for i in 3:
		var t: Array = tuiles[i]
		Pieces.tuile(contenu, Rect2(28 + i * 290, 470, 274, 90), t[0], t[1], t[2], "NegoDispoTuile_%d" % i, 30, "", t[3], true)
	Offre._marquer(contenu)

## Clubs d'accueil du prêt : un clic sur un club prête le joueur (appliqué tout de suite).
static func _dispo_clubs(page: Control, app: Control, joueur: Dictionary, contenu: Control, prets: Dictionary, clubs: Array) -> void:
	_titre(contenu, 28, 206, "Prêt · club d’accueil", Offre.COULEUR_PRIME, 18, 600)
	Pieces.pastille(contenu, 900 - 28 - Pieces.largeur_pastille("Retour", "arrow"), 182, "Retour", "arrow", "NegoDispoRetour", "", Charte.IVOIRE, Charte.PANNEAU_3,
		func(): ouvrir_disponibilite(page, app, joueur))
	var id := str(joueur.get("id", ""))
	var data: Dictionary = prets.data
	for i in clubs.size():
		var club: Dictionary = clubs[i]
		var zone := Rect2(28 + (i % 3) * 286, 232 + floorf(i / 3.0) * 58, 274, 48)
		var pilule := D.rect(contenu, zone, Charte.PANNEAU_2, Charte.RAYON_PILULE)
		pilule.name = "NegoDispoClub_%d" % int(club.get("id", -1))
		_icone(pilule, Rect2(14, 12, 24, 24), "bus", Offre.COULEUR_PRIME)
		D.text(pilule, 48, 31, str(club.get("name", "")), 18, Charte.IVOIRE, 700, zone.size.x - 60, HORIZONTAL_ALIGNMENT_LEFT, true)
		var to := int(club.get("id", -1))
		Pieces.rendre_cliquable(pilule, zone.size, func():
			Fenetre.fermer(page, "NegoDispo")
			load("res://ui/academy_pathways_view.gd")._send(app, data, "academy_loan", {"playerId": id, "to": to, "confirmed": true}),
			"NegoDispoClubLien_%d" % to, str(club.get("name", "")), "", Charte.RAYON_PILULE)
