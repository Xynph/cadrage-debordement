extends RefCounted
## Négociation de la prolongation avec l'agent (choix C « La conversation » de Léo, 07/12/2026) :
##  - en-tête : le joueur (portrait et nom → fiche, Niveau / Potentiel en lettres, poste · âge), son agent (portrait →
##    la discussion, nom → sa petite fenêtre, agence, caractère s'il est découvert), les trois propositions, la croix ;
##  - à gauche, le fil : contrat actuel et conseil du staff, bulles de l'agent, tes réponses en rangées de pastilles
##    (rôle promis, crans de salaire autour de sa demande, durée) ; un clic applique, rien n'est envoyé ;
##  - à droite : masse salariale, trésorerie, et la carte du contrat qui se remplit (pointillés tant qu'aucun rôle n'est
##    promis) avec le seul bouton doré « Signer » (bouton Valider de la fenêtre). Sous 1920 × 1080 la fenêtre prend
##    tout l'écran et la carte passe sous le fil.
## Données moteur : quote.roles {attendu, liste[{role, salary, refus}]} (native/engine/role-contrat.cjs) : demande et refus
## de chaque rôle ; ctx.role est envoyé avec l'offre (contract_negotiation.gd). Le moteur ne garde que la dernière
## contre-offre : le fil n'invente aucun historique.
## Petite fenêtre « Disponibilité » (fiche joueur) : remplace le bouton « Proposer aux autres clubs ».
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
const LARGEUR := 1900.0
const HAUTEUR := 1160.0
## Marges de la fenêtre autour de la toile (pixels réels).
const MARGE_X := 70
const MARGE_Y := 70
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
	var r := str(ctx.negotiation.get("role", _roles_memoire(ctx.app).get(str(ctx.player.get("id", "")), "")))
	var roles := roles_offre(ctx.quote)
	return r if roles.has(r) and str(roles[r].get("refus", "")).is_empty() else ""

## Offre guidée au recrutement : prime en crans et clause libératoire négociables (devis `offre` du moteur).
static func offre_guidee(ctx: Dictionary) -> bool:
	return not ctx.get("prolongation", false) and not Guidee.offre(ctx).is_empty()

## État d'une ligne : "ok" (accord, vert), "proche" (orange), "loin" (rouge), "attente" (gris, rôle pas encore promis).
static func donnees(ctx: Dictionary) -> Dictionary:
	var val := Offre.valeurs(ctx)
	var app: Control = ctx.app
	var negociation: Dictionary = ctx.negotiation
	var contre := str(negociation.get("status", "")) == "counter"
	var retrait := bool(ctx.phase.get("blocked", false))
	var cible := int(negociation.get("salary", val.demande)) if contre else int(val.demande)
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
	if val.prolongation and bool(ctx.quote.get("available", false)):
		var seuils: Array = roles_offre(ctx.quote).get(choisi, {}).get("seuils", [])
		var annees := int(val.annees)
		var accord_ordinaire := annees >= 1 and annees <= seuils.size() and propose >= int(seuils[annees - 1])
		var reprend := bool(negociation.get("signable", false)) and annees == int(negociation.get("years", 0)) \
			and propose == cible and choisi == str(negociation.get("role", ""))
		accord = accord_ordinaire or reprend
	var attendu := role_attendu(ctx.quote)
	var etat_role := "ok" if not choisi.is_empty() or not role_requis(ctx) else "attente"
	var paie := P.payroll(app.model)
	var masse := float(paie.players_weekly)
	var ajout := propose - (int(val.actuel) if val.prolongation else 0)
	var finance: Dictionary = app.model.get("finance", {})
	var saison: Variant = finance.get("budget")
	var d := val.duplicate()
	d.merge({"id":str(ctx.player.get("id", "")), "contre":contre, "retrait":retrait, "cible":cible, "tentatives":load("res://ui/contract_negotiation.gd").tentatives(ctx.quote),
		"contre_annees":int(negociation.get("years", 0)), "salaire":etat_salaire, "duree":etat_duree, "prime":etat_prime, "accord":accord,
		"attendu":attendu, "choisi":choisi, "role":etat_role, "requis":role_requis(ctx), "masse":masse, "ajout":ajout, "apres":masse + ajout,
		"semaines":int(paie.weeks), "saison":saison if saison is Dictionary else {}, "guidee":offre_guidee(ctx),
		"base":int(ctx.quote.get("salary", val.demande))})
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
	if d.retrait:
		liste.append(["agent", "On arrête là pour aujourd’hui.", Pieces.ROUGE])
		return liste
	var choisi := str(d.choisi)
	if bool(d.requis):
		liste.append(["agent", "Quel rôle pour lui ?", Pieces.BLEU])
		if not str(d.attendu).is_empty(): liste.append(["agent", _phrase("%s, il demande %s" % [Role.libelle(str(d.attendu)), Salary.exact(d.base)]), Charte.IVOIRE])
		liste.append(["rangee", "role", Charte.IVOIRE])
		if choisi.is_empty():
			if not bool(quote.get("available", false)) and not str(quote.get("reason", "")).is_empty(): liste.append(["agent", str(quote.reason), Pieces.ROUGE])
			return liste
		var rang := Role.rang(choisi) - Role.rang(str(d.attendu))
		if str(d.attendu).is_empty() or rang == 0: liste.append(["agent", "Ça lui va.", Pieces.VERT])
		elif rang < 0: liste.append(["agent", "Il signe des deux mains", Pieces.VERT, "haut"])
		else: liste.append(["agent", "Il espérait mieux", Pieces.ORANGE, "bas"])
	liste.append(["agent", _phrase("Mon client demande %s" % Salary.exact(d.demande)), Charte.IVOIRE])
	if d.contre: liste.append(["agent", _phrase("Pas sous %s" % Salary.exact(d.cible)), Pieces.ORANGE])
	liste.append(["rangee", "salaire", Charte.IVOIRE])
	liste.append(["agent", ("%d à %d saisons." % [int(d.min), int(d.max)]) if int(d.min) != int(d.max) else "%d saison." % int(d.min), Charte.IVOIRE])
	liste.append(["rangee", "duree", Charte.IVOIRE])
	if not bool(quote.get("available", false)):
		if not str(quote.get("reason", "")).is_empty(): liste.append(["agent", str(quote.reason), Pieces.ROUGE])
	elif str(d.salaire) != "ok": liste.append(["agent", "Trop bas.", couleur_etat(str(d.salaire))])
	elif str(d.prime) != "ok": liste.append(["agent", "La prime ne passe pas.", Pieces.ROUGE])
	elif bool(d.accord): liste.append(["agent", "Marché conclu si tu signes.", Pieces.VERT])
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
	if not ctx.has("role"):
		var repris := _role_repris(ctx)
		if not repris.is_empty(): ctx["role"] = repris
	# ctx est rangé sur la toile ; les fonctions rangées dans ctx ne capturent que des nœuds (jamais ctx lui-même : un
	# dictionnaire qui se contient par une fonction ne serait jamais libéré).
	toile.set_meta("ctx", ctx)
	var redessiner := func(): if is_instance_valid(toile): _dessiner(toile, dessin, toile.get_meta("ctx"))
	ctx["redessiner"] = redessiner
	ctx.salary.value_changed.connect(func(_x: float): redessiner.call())
	ctx.years.value_changed.connect(func(_x: float): redessiner.call())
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
	_entete(toile, dessin, ctx, d, w)
	var y0 := 118.0
	if compacte():
		var bas := 300.0
		var droite := 600.0
		_fil(toile, dessin, ctx, d, Rect2(0, y0, w - droite - 24, h - y0 - bas - 20))
		_budgets(toile, dessin, d, Rect2(w - droite, y0, droite, h - y0 - bas - 20))
		_carte(toile, dessin, ctx, d, Rect2(0, h - bas, w, bas), true)
	else:
		var droite := 560.0
		_fil(toile, dessin, ctx, d, Rect2(0, y0, w - droite - 32, h - y0))
		_budgets(toile, dessin, d, Rect2(w - droite, y0, droite, 300))
		_carte(toile, dessin, ctx, d, Rect2(w - droite, y0 + 320, droite, h - y0 - 320), false)
	Offre._marquer(toile)
	var maj: Variant = ctx.get("maj_signature")
	if maj is Callable and (maj as Callable).is_valid(): (maj as Callable).call(role_manquant(ctx))

## Clic sur un rôle : promis tout de suite ; la proposition suit la demande du rôle si elle y était.
static func choisir_role(ctx: Dictionary, role: String) -> void:
	var roles := roles_offre(ctx.quote)
	if not roles.has(role) or not str(roles[role].get("refus", "")).is_empty(): return
	var avant := Offre.demande_du_role(ctx.quote, str(ctx.get("role", "")))
	if avant < 0: avant = int(ctx.quote.get("salary", -1))
	ctx["role"] = role
	_roles_memoire(ctx.app)[str(ctx.player.get("id", ""))] = role
	var apres := Offre.demande_du_role(ctx.quote, role)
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
	var demande := Offre.demande_du_role(ctx.quote, str(ctx.get("role", "")))
	if demande < 0: demande = int(ctx.quote.get("salary", Salary.input_weekly(salaire)))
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

# --- En-tête : le joueur, l'agent, les propositions, la croix -----------------------------------------------------------

static func _entete(toile: Control, parent: Control, ctx: Dictionary, d: Dictionary, w: float) -> void:
	var joueur: Dictionary = ctx.player
	var app: Control = ctx.app
	var bloc := D.rect(parent, Rect2(0, 0, w * .56, 100), Color.TRANSPARENT)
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
	var largeur_nom := minf(_mesure(nom_texte, taille_nom, Charte.TITRE_EXTRA_ITALIQUE) + 8, w * .56 - x - 300)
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
	var agent := D.rect(parent, Rect2(xa, 0, w - xa - 420, 100), Color.TRANSPARENT)
	agent.name = "NegoAgent"
	var pid := str(joueur.get("id", ""))
	var ag := AgentJoueur.de_joueur(app, pid)
	var largeur_agent := w - xa - 420 - 104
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
	# Propositions de la journée : trois pastilles (la discussion en petite fenêtre au clic).
	var etape := D.rect(parent, Rect2(w - 400, 26, 300, 52), Color.TRANSPARENT, Charte.RAYON_PILULE)
	etape.name = "OffreEtape"
	# Mot calé contre les pastilles, à sa largeur réelle : « Discussion close » n'est jamais coupé à 1280.
	var mot := "Discussion close" if d.retrait else "Propositions"
	var lm := _mesure(mot.to_upper(), _ft(15), Charte.TITRE_GRAS_ITALIQUE) + 12
	_titre(etape, 160 - lm, 34, mot, Pieces.ROUGE if d.retrait else Charte.IVOIRE_2, _ft(15), lm)
	for n in 3:
		var faite := n < int(d.tentatives)
		var en_cours: bool = n == int(d.tentatives) and not d.retrait
		var couleur := Pieces.ROUGE if d.retrait else Charte.IVOIRE if en_cours else Pieces.ORANGE if faite else Charte.IVOIRE_3
		var rond := D.rect(etape, Rect2(170 + n * 44, 7, 38, 38), couleur if en_cours else Charte.PANNEAU_3.lerp(couleur, .3 if faite else 0.0), Charte.RAYON_PILULE, couleur)
		rond.name = "NegoPropo_%d" % (n + 1)
		D.text(rond, 19, 27, str(n + 1), _ft(17), Charte.PANNEAU if en_cours else couleur, 800, 36, HORIZONTAL_ALIGNMENT_CENTER)
	Pieces.rendre_cliquable(etape, Vector2(300, 52), func(): Offre._fenetre_discussion(toile, ctx, d), "OffreEtapeLien", "Propositions", "", Charte.RAYON_PILULE)
	var fermer: Variant = ctx.get("fermer")
	if fermer is Button:
		var b := fermer as Button
		b.text = "✕"
		C.style_bouton_contour(b, 26)
		b.tooltip_text = "Fermer"
		D.place(b, Rect2(w - 64, 24, 58, 58))

# --- Le fil (gauche) ---------------------------------------------------------------------------------------------------

static func _fil(toile: Control, parent: Control, ctx: Dictionary, d: Dictionary, zone: Rect2) -> void:
	var fond := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_PANNEAU)
	fond.name = "NegoFil"
	ctx["salaire_place"] = false
	var joueur: Dictionary = ctx.player
	var ft := _ft(19)
	# Bandeau du contrat actuel : rôle, salaire, échéance, conseil du staff (moteur : conseilStaff).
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
	largeur_bandeau = minf(largeur_bandeau, zone.size.x - 40)
	var bandeau := D.rect(fond, Rect2((zone.size.x - largeur_bandeau) / 2.0, 22, largeur_bandeau, hb + 24), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	bandeau.name = "NegoContratActuel"
	var bx := 16.0
	_titre(bandeau, bx, 12 + hb / 2.0 + _ft(15) * .36, "Contrat actuel", Charte.IVOIRE_2, _ft(15), 200)
	bx += _mesure("CONTRAT ACTUEL", _ft(15), Charte.TITRE_GRAS_ITALIQUE) + 16
	for i in morceaux.size():
		var m: Array = morceaux[i]
		if bx > largeur_bandeau - 60: break
		bx += _tag(bandeau, bx, 12, hb, str(m[0]), m[1], str(m[2]), "NegoActuel_%d" % i, 17) + 10
	# Fil : séparateur, bulles de l'agent et rangées de pastilles, calé en bas (les plus anciennes bulles sortent s'il manque de la place).
	var elements: Array = fil(d, ctx.quote)
	var hb_bulle := maxf(50.0, ft + 26.0)
	var hr := maxf(52.0, ft + 30.0)
	var pas := 14.0
	var haut := 22.0 + hb + 24 + 24
	var dispo := zone.size.y - haut - 24 - 48
	var total := 0.0
	for e: Array in elements: total += (hr if e[0] == "rangee" else hb_bulle) + pas
	while total > dispo and not elements.is_empty():
		var premier: Array = elements[0]
		if premier[0] == "rangee": break
		total -= hb_bulle + pas
		elements.remove_at(0)
	var y := maxf(haut + 48, zone.size.y - 24 - total)
	# Séparateur « Proposition n ».
	var etiquette := "Discussion close" if d.retrait else "Proposition %d" % (int(d.tentatives) + 1)
	var we := _mesure(etiquette.to_upper(), _ft(15), Charte.TITRE_GRAS_ITALIQUE) + 24
	D.line(fond, Vector2(32, y - 30), Vector2((zone.size.x - we) / 2.0, y - 30), Charte.FILET)
	D.line(fond, Vector2((zone.size.x + we) / 2.0, y - 30), Vector2(zone.size.x - 32, y - 30), Charte.FILET)
	_titre(fond, (zone.size.x - we) / 2.0 + 12, y - 30 + _ft(15) * .36, etiquette, Pieces.ROUGE if d.retrait else Charte.IVOIRE_3, _ft(15), we).name = "NegoSeparateur"
	var ag := AgentJoueur.de_joueur(ctx.app, str(joueur.get("id", "")))
	var i := 0
	for e: Array in elements:
		if e[0] == "rangee":
			_rangee(toile, fond, ctx, d, str(e[1]), Rect2(32, y, zone.size.x - 64, hr))
			y += hr + pas
		else:
			_bulle_fil(fond, 32, y, zone.size.x - 64, hb_bulle, str(e[1]), e[2], "NegoBulle_%d" % i, ag, str(e[3]) if e.size() > 3 else "")
			i += 1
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
	var fond := Charte.PANNEAU_3 if couleur == Charte.IVOIRE else Charte.PANNEAU_3.lerp(couleur, .28)
	var bulle := D.rect(parent, Rect2(x + v + 14, y, w, h), fond, Charte.RAYON_CARTE)
	bulle.name = id
	var t := D.text(bulle, 18, h / 2.0 + ft * .36, texte, ft, couleur if couleur != Charte.IVOIRE else Charte.IVOIRE, 600, w - 30 if tendance.is_empty() else w - 36 - triangle, HORIZONTAL_ALIGNMENT_LEFT, true)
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
	var px := maxi(12, C.px(19))
	var w := minf(largeur_max, C.BODY.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / C.density + 32)
	var bx := x if agent else x + largeur_max - w
	var fond := Charte.PANNEAU_3.lerp(couleur, .22) if couleur != Charte.IVOIRE else Charte.PANNEAU_3
	var bulle := D.rect(parent, Rect2(bx, y, w, 44), fond, 14, Color(couleur, .7) if couleur != Charte.IVOIRE else Color.TRANSPARENT)
	bulle.name = id
	D.text(bulle, 16, 29, texte, 19, couleur, 600, w - 24, HORIZONTAL_ALIGNMENT_LEFT, true).name = id + "Texte"
	return 52.0
## Une pastille de réponse : icône, mot, petit chiffre. Renvoie sa largeur (unités).
static func _pilule(parent: Node, x: float, y: float, h: float, texte: String, petit: String, couleur: Color, allumee: bool, id: String, icone: String = "", eteinte: bool = false) -> Panel:
	var ft := _ft(22)
	var fp := _ft(16)
	var gauche := 18.0 + (ft + 8.0 if not icone.is_empty() else 0.0)
	var largeur := gauche + _mesure(texte, ft, Charte.TITRE_EXTRA_ITALIQUE) + (10.0 + _mesure(petit, fp) if not petit.is_empty() else 0.0) + 20
	var teinte := Charte.IVOIRE_3 if eteinte else couleur
	var pilule := D.rect(parent, Rect2(x, y, largeur, h), teinte if allumee else Color.TRANSPARENT, Charte.RAYON_PILULE, Color.TRANSPARENT if allumee else Color(teinte, .55))
	pilule.name = id
	var encre := Charte.PANNEAU if allumee else (Charte.IVOIRE_3 if eteinte else Charte.IVOIRE)
	if not icone.is_empty(): _icone(pilule, Rect2(16, (h - ft) / 2.0, ft, ft), icone, encre if allumee else teinte)
	var mot := _gros(pilule, gauche, h / 2.0 + ft * .36, texte, encre, ft, largeur)
	mot.name = id + "Texte"
	if not petit.is_empty():
		var l := D.text(pilule, gauche + _mesure(texte, ft, Charte.TITRE_EXTRA_ITALIQUE) + 10, h / 2.0 + ft * .36, petit, fp, encre if allumee else Charte.IVOIRE_2, 600, _mesure(petit, fp) + 6, HORIZONTAL_ALIGNMENT_LEFT, true)
		l.name = id + "Petit"
	if eteinte: D.line(pilule, Vector2(14, h / 2.0), Vector2(largeur - 14, h / 2.0), Color(Charte.IVOIRE_3, .9), 2)
	return pilule

## Largeur d'une pastille de réponse (mêmes calculs que _pilule).
static func _largeur_pilule(texte: String, petit: String, icone: String) -> float:
	var ft := _ft(22)
	return 18.0 + (ft + 8.0 if not icone.is_empty() else 0.0) + _mesure(texte, ft, Charte.TITRE_EXTRA_ITALIQUE) + (10.0 + _mesure(petit, _ft(16)) if not petit.is_empty() else 0.0) + 20

## Crans de salaire [rang 0..4, montant hebdomadaire] : la demande exacte au milieu, ±5 % et ±10 % arrondis à un chiffre
## rond dans l'unité affichée. Le montant écrit sur la pastille est celui qui part au moteur.
static func crans(ctx: Dictionary, demande: int) -> Array:
	var rate := Salary.factor(str(ctx.salary.get_meta("salary_period", Salary.period)))
	var minimum := roundi(float(ctx.salary.get_meta("salary_minimum_weekly", 0)))
	var maximum := roundi(float(ctx.salary.get_meta("salary_maximum_weekly", 100000)))
	var centre := demande * rate
	var ecart := centre * .05
	var grain := 10.0 if ecart < 100.0 else 100.0 if ecart < 1000.0 else 1000.0 if ecart < 10000.0 else 10000.0
	var liste: Array = []
	var vus := {}
	for k in [-2, -1, 0, 1, 2]:
		var montant := demande if k == 0 else clampi(roundi(snappedf(centre * (1.0 + k * .05), grain) / rate), minimum, maximum)
		# Deux crans ne montrent jamais le même montant, et aucun cran bas ne dépasse la demande.
		if vus.has(montant) or (k < 0 and montant >= demande) or (k > 0 and montant <= demande): continue
		vus[montant] = true
		liste.append([k + 2, montant])
	return liste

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

## Rangée de tes réponses (alignée à droite) : rôles, crans de salaire autour de la demande, durées.
static func _rangee(toile: Control, parent: Node, ctx: Dictionary, d: Dictionary, genre: String, zone: Rect2) -> void:
	var manque := bool(d.requis) and str(d.choisi).is_empty()
	var ferme: bool = bool(d.retrait) or not ctx.salary.editable
	# [texte, petit, couleur, allumée, id, icône, éteinte, action]
	var pilules: Array = []
	var libelle := ""
	if genre == "role":
		libelle = "Rôle"
		var roles := roles_offre(ctx.quote)
		for role: String in Role.ROLES:
			var info: Dictionary = roles.get(role, {})
			var refus := str(info.get("refus", ""))
			var r := role
			pilules.append([Role.libelle(role), "" if not refus.is_empty() else Salary.exact_amount(info.get("salary", 0)), Pieces.VIOLET, str(d.choisi) == role, "NegoRoleCarte_" + role,
				"check" if str(d.choisi) == role else ROLE_ICONE[role], not refus.is_empty(), (func(): choisir_role(ctx, r)) if refus.is_empty() and not bool(d.retrait) else Callable(), refus, role])
	elif genre == "salaire":
		libelle = "Salaire"
		if d.contre:
			var reprendre: Button = ctx.reuse
			var reprise := func():
				if is_instance_valid(reprendre) and not reprendre.disabled: reprendre.pressed.emit()
			pilules.append(["Contre-offre", Salary.exact_amount(ctx.negotiation.get("salary")), Pieces.ORANGE, false, "OffreContreOffre", "mail", false, reprise, "", ""])
		var crans_poses := crans(ctx, int(d.cible))
		for cran: Array in crans_poses:
			var montant := int(cran[1])
			var allume := int(d.propose) == montant
			# Un cran choisi reste choisi quand le devis s'actualise ; revenir à la demande rend la main au moteur.
			var choisir := func():
				ctx["salaire_personnalise"] = montant != int(d.demande)
				Salary.set_input_weekly(ctx.salary, float(montant))
			pilules.append([Salary.exact_amount(montant), "", Pieces.VIOLET, allume, "NegoSalaireCran_%d" % int(cran[0]), "check" if allume else "",
				false, choisir, "", ""])
	else:
		libelle = "Durée"
		for n in range(int(ctx.years.min_value), int(ctx.years.max_value) + 1):
			var annees := n
			var choisie := int(d.annees) == n
			pilules.append(["%d saison%s" % [n, "s" if n > 1 else ""] if choisie else str(n), G.contract_year(int(d.premiere) + n - 1), Pieces.VIOLET, choisie, "NegoDuree_%d" % n,
				"check" if choisie else "", false, func(): ctx.years.value = annees, "", ""])
	var largeur := 0.0
	for p: Array in pilules: largeur += _largeur_pilule(str(p[0]), str(p[1]), str(p[5])) + 10
	var wl := _mesure(libelle.to_upper(), _ft(17), Charte.TITRE_GRAS_ITALIQUE) + 20
	# Salaire : le champ exact (OfferSalary), pastille au bout de la rangée ; allumé quand le montant n'est sur aucun cran.
	var bout := zone.end.x
	if genre == "salaire" and not ferme:
		var libre := not pilules.any(func(p: Array): return bool(p[3]))
		var ft := _ft(22)
		var texte_champ := "%d %s" % [int(ctx.salary.value), ctx.salary.suffix]
		var wchamp := maxf(150.0, _mesure(texte_champ, ft, Charte.TITRE_EXTRA_ITALIQUE) + 52.0)
		bout -= wchamp + 10
		var decalage := Vector2.ZERO
		var n: Node = parent
		while n != null and n != toile:
			if n is Control: decalage += (n as Control).position / C.density
			n = n.get_parent()
		_habiller_champ(ctx.salary, ft, Pieces.VIOLET, libre)
		D.place(ctx.salary, Rect2(decalage + Vector2(bout + 10, zone.position.y), Vector2(wchamp, zone.size.y)))
		ctx["salaire_place"] = true
		# Rangée trop longue (petite fenêtre, contre-offre) : les crans extrêmes partent, jamais la demande ni le cran allumé.
		for rang in [4, 0, 3, 1]:
			if largeur <= bout - zone.position.x - wl: break
			for p: Array in pilules:
				if str(p[4]) == "NegoSalaireCran_%d" % rang and not bool(p[3]):
					largeur -= _largeur_pilule(str(p[0]), str(p[1]), str(p[5])) + 10
					pilules.erase(p)
					break
	var x := maxf(zone.position.x + wl, bout - largeur)
	_titre(parent, x - wl, zone.position.y + zone.size.y / 2.0 + _ft(17) * .36, libelle, Charte.IVOIRE_3, _ft(17), wl).name = "NegoRangee_" + genre
	for p: Array in pilules:
		var w := _largeur_pilule(str(p[0]), str(p[1]), str(p[5]))
		if x + w > bout + 1: break
		var pilule := _pilule(parent, x, zone.position.y, zone.size.y, str(p[0]), str(p[1]), p[2], bool(p[3]), str(p[4]), str(p[5]), bool(p[6]))
		if genre == "role":
			var role := str(p[9])
			var demande := pilule.get_node_or_null(str(p[4]) + "Petit")
			if demande != null: demande.name = "NegoRoleDemande_" + role
			if bool(p[6]):
				(pilule.get_node(str(p[4]) + "Texte") as Control).name = "NegoRoleRefus_" + role
				pilule.tooltip_text = str(p[8])
				pilule.mouse_filter = Control.MOUSE_FILTER_STOP
			if role == str(d.attendu): _icone(pilule, Rect2(w - 22, 4, 16, 16), "flag-solid", Pieces.ORANGE).name = "NegoRoleAttendu"
			if bool(p[3]): pilule.get_child(0).name = "NegoRoleChoisi"
		var action: Callable = p[7]
		if action.is_valid() and not (ferme and genre != "role"):
			var lien_id := ("NegoRole_" + str(p[9])) if genre == "role" else str(p[4]) + "Lien"
			Pieces.rendre_cliquable(pilule, Vector2(w, zone.size.y), action, lien_id, str(p[0]), "", Charte.RAYON_PILULE)
		elif genre == "role" and manque and not bool(p[6]):
			pass
		x += w + 10

# --- Budgets (droite) ----------------------------------------------------------------------------------------------------

static func _budgets(toile: Control, parent: Control, d: Dictionary, zone: Rect2) -> void:
	var hm := minf(150.0, (zone.size.y - 16) / 2.0)
	var masse := D.rect(parent, Rect2(zone.position, Vector2(zone.size.x, hm)), Charte.PANNEAU_2, Charte.RAYON_PANNEAU)
	masse.name = "NegoMasse"
	var w := zone.size.x
	var ajout := int(d.ajout)
	var semaines := int(d.semaines) if int(d.semaines) > 0 else 52
	var plafond := float(d.saison.get("plafondSalarial", 0)) if d.saison.get("plafondSalarial") != null else 0.0
	var repere := plafond / semaines if plafond > 0 else -1.0
	_titre(masse, 22, 40, "Masse salariale " + G.salary_period(true), Charte.IVOIRE_2, _ft(15), w - 220)
	_gros(masse, w - 22, 44, G.salary_amount(d.apres), Charte.IVOIRE, _ft(30), 220, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoMasseApres"
	var total := maxf(maxf(float(d.apres), float(d.masse)) * 1.08, repere * 1.04)
	_barre(masse, Rect2(22, 62, w - 44, 14), [[d.masse, Pieces.BLEU], [maxi(0, ajout), Pieces.VIOLET]], total, repere)
	_tag(masse, 22, hm - 48, 32, "Ce contrat " + ("+" if ajout >= 0 else "−") + Salary.exact_amount(absi(ajout)), Pieces.VIOLET if ajout > 0 else Pieces.VERT, "", "NegoMasseAjout", 14)
	if plafond > 0: D.text(masse, w - 22, hm - 24, "plafond " + G.salary_amount(repere), _ft(15), Charte.IVOIRE_2, 700, 240, HORIZONTAL_ALIGNMENT_RIGHT)
	Pieces.rendre_cliquable(masse, Vector2(w, hm), func(): _fenetre_masse(toile, d), "NegoMasseLien", "Masse salariale", "", Charte.RAYON_PANNEAU)
	var tresor := D.rect(parent, Rect2(zone.position.x, zone.position.y + hm + 16, w, hm), Charte.PANNEAU_2, Charte.RAYON_PANNEAU)
	tresor.name = "NegoTransferts"
	var fee := maxi(0, int(d.fee))
	var cash := float(d.cash) if (d.cash is int or d.cash is float) else 0.0
	_titre(tresor, 22, 40, "Trésorerie", Charte.IVOIRE_2, _ft(15), w - 220)
	_gros(tresor, w - 22, 44, G.euros(cash - fee), Pieces.VERT if cash >= fee else Pieces.ROUGE, _ft(30), 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoTresorerieApres"
	_barre(tresor, Rect2(22, 62, w - 44, 14), [[maxf(0, cash - fee), Pieces.VERT], [fee, Offre.COULEUR_PRIME]], maxf(1.0, cash))
	_tag(tresor, 22, hm - 48, 32, "Prime −" + G.euros(fee), Offre.COULEUR_PRIME, "", "NegoTresoreriePrime", 14)
	D.text(tresor, w - 22, hm - 24, "avant " + G.euros(cash), _ft(15), Charte.IVOIRE_2, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT)
	Pieces.rendre_cliquable(tresor, Vector2(w, hm), func(): Offre._fenetre_budget(toile, d), "NegoTransfertsLien", "Trésorerie", "", Charte.RAYON_PANNEAU)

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

# --- La carte du contrat ---------------------------------------------------------------------------------------------------

## Cadre en pointillé (carte vierge).
static func _pointilles(parent: Control, zone: Rect2, couleur: Color) -> void:
	var c := Control.new()
	c.name = "NegoCartePointilles"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	D.place(c, zone)
	c.draw.connect(func():
		var r := Rect2(Vector2.ONE, c.size - Vector2(2, 2))
		var a := r.position
		var b := Vector2(r.end.x, r.position.y)
		var e := r.end
		var f := Vector2(r.position.x, r.end.y)
		for s: Array in [[a, b], [b, e], [e, f], [f, a]]:
			c.draw_dashed_line(s[0], s[1], couleur, maxf(1.5, C.px(3)), maxf(4.0, C.px(14))))
	c.queue_redraw()

## Ligne (vertical) ou case (compact) de la carte : libellé, état (liseré), valeur posée par l'appelant.
static func _case(parent: Node, zone: Rect2, libelle: String, etat: String, id: String) -> Panel:
	var case := D.rect(parent, zone, Color.TRANSPARENT)
	case.name = id
	case.set_meta("etat", etat)
	D.line(case, Vector2(0, 0), Vector2(zone.size.x, 0), Color(Charte.IVOIRE, .12))
	if etat != "attente" and etat != "": D.rect(case, Rect2(0, 10, 5, zone.size.y - 20), couleur_etat(etat), 2).name = id + "Etat"
	D.text(case, 14, zone.size.y / 2.0 + _ft(17) * .36, libelle, _ft(17), Charte.IVOIRE_2 if etat != "attente" else Charte.IVOIRE_3, 500, zone.size.x * .45, HORIZONTAL_ALIGNMENT_LEFT, true).name = id + "Libelle"
	return case

static func _carte(toile: Control, parent: Control, ctx: Dictionary, d: Dictionary, zone: Rect2, horizontale: bool) -> void:
	var manque := bool(d.requis) and str(d.choisi).is_empty()
	var vierge := manque or bool(d.retrait)
	var carte := D.rect(parent, zone, Charte.PANNEAU_2 if vierge else Charte.PANNEAU_2.lerp(Pieces.VIOLET, .16), Charte.RAYON_PANNEAU, Color.TRANSPARENT if vierge else Color(Pieces.VIOLET, .7))
	carte.name = "NegoCarte"
	if vierge: _pointilles(carte, Rect2(Vector2.ZERO, zone.size), Color(Charte.IVOIRE_3, .8))
	var joueur: Dictionary = ctx.player
	# En-tête : portrait, « Contrat », nom court, rôle choisi.
	var largeur_tete := 400.0 if horizontale else zone.size.x - 48
	var cote := 64.0
	var anneau := D.rect(carte, Rect2(24, 22, cote, cote), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	anneau.clip_contents = true
	var portrait := G.portrait(0, int(cote), joueur)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2.ZERO
	anneau.add_child(portrait)
	D.place(portrait, Rect2(0, 0, cote, cote))
	_titre(carte, 24 + cote + 16, 44, "Contrat", Pieces.VIOLET, _ft(15), 200)
	var mots := str(joueur.get("name", "")).split(" ", false)
	var court := (mots[0].left(1) + ". " + " ".join(mots.slice(1))) if mots.size() > 1 else str(joueur.get("name", ""))
	var nom := _gros(carte, 24 + cote + 16, 80, court.to_upper(), Charte.IVOIRE, _ft(26), largeur_tete - cote - 40 - (0.0 if horizontale else 170.0))
	nom.name = "NegoCarteNom"
	if not str(d.choisi).is_empty():
		var tx := (24.0 + cote + 16) if horizontale else zone.size.x - 24 - _largeur_pilule(Role.libelle(str(d.choisi)), "", "renew") + 10
		_tag(carte, tx, 98 if horizontale else 34, 32, Role.libelle(str(d.choisi)), Role.couleur(str(d.choisi)), str(ROLE_ICONE[str(d.choisi)]), "NegoCarteRole", 15)
	# Cases : rôle, temps de jeu, salaire, durée, prime, écart.
	var cases: Array = []
	var signer_zone: Rect2
	if horizontale:
		var x0 := largeur_tete + 24.0
		var ws := 380.0
		var wg := zone.size.x - x0 - ws - 48
		var wc := wg / 3.0
		var hc := (zone.size.y - 48) / 2.0
		# Grille en colonnes : Rôle / Temps de jeu, Salaire / Durée, Prime / Écart.
		for i in 6: cases.append(Rect2(x0 + floori(i / 2.0) * wc, 24 + (i % 2) * hc, wc - 16, hc))
		signer_zone = Rect2(zone.size.x - ws - 24, (zone.size.y - 96) / 2.0, ws, 96)
	else:
		var hs := 96.0
		var y := 118.0
		var hc := minf(64.0, (zone.size.y - y - hs - 48) / 6.0)
		for i in 6: cases.append(Rect2(24, y + i * hc, zone.size.x - 48, hc))
		signer_zone = Rect2(24, zone.size.y - hs - 24, zone.size.x - 48, hs)
	var choisi := str(d.choisi)
	var vf := _ft(22)
	# Rôle
	var c_role := _case(carte, cases[0], "Rôle", "attente" if manque else str(d.role), "NegoLigneRole")
	var cw: float = (cases[0] as Rect2).size.x
	var ch: float = (cases[0] as Rect2).size.y
	if choisi.is_empty():
		_gros(c_role, cw - 12, ch / 2.0 + vf * .36, "—", Charte.IVOIRE_3, vf, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var avant := Role.role(joueur)
		var wn := _largeur_pilule(Role.libelle(choisi), "", "") - 14
		_tag(c_role, cw - 12 - wn, (ch - 30) / 2.0, 30, Role.libelle(choisi), Role.couleur(choisi), "", "NegoCarteRoleNouveau", 14)
		if not avant.is_empty() and avant != choisi:
			var wa := _largeur_pilule(Role.libelle(avant), "", "") - 14
			_icone(c_role, Rect2(cw - 12 - wn - 30, (ch - 20) / 2.0, 20, 20), "arrow", Charte.IVOIRE_2)
			_tag(c_role, cw - 12 - wn - 40 - wa, (ch - 30) / 2.0, 30, Role.libelle(avant), Role.couleur(avant), "", "NegoCarteRoleAvant", 14)
			(c_role.get_node("NegoCarteRoleAvant") as Control).modulate.a = .6
	# Temps de jeu
	var c_temps := _case(carte, cases[1], "Temps de jeu", "attente" if choisi.is_empty() else "", "NegoLigneTemps")
	_gros(c_temps, cw - 12, ch / 2.0 + vf * .36, str(ROLE_MINUTES.get(choisi, "—")), Charte.IVOIRE if not choisi.is_empty() else Charte.IVOIRE_3, vf, cw * .55, HORIZONTAL_ALIGNMENT_RIGHT)
	# Salaire : le montant qui sera envoyé (la saisie est dans le fil).
	var etat_s := "attente" if manque else str(d.salaire)
	var c_sal := _case(carte, cases[2], "Salaire", etat_s, "NegoLigneSalaire")
	if not manque and not bool(d.retrait):
		_gros(c_sal, cw - 12, ch / 2.0 + vf * .36, Salary.exact(d.propose), couleur_etat(str(d.salaire)), vf, cw * .6, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoLigneSalaireValeur"
	# Durée : « 2 saisons · 2028 » (la durée se choisit dans les pastilles du fil).
	var etat_d := "attente" if manque else str(d.duree)
	var c_dur := _case(carte, cases[3], "Durée", etat_d, "NegoLigneDuree")
	var r_dur: Rect2 = cases[3]
	var saisons := "%d saison%s" % [int(d.annees), "s" if int(d.annees) > 1 else ""]
	var wfin := _mesure(str(d.fin), vf, Charte.TITRE_EXTRA_ITALIQUE) + 16
	var wan := _mesure(saisons + " · ", vf, Charte.TITRE_EXTRA_ITALIQUE) + 8
	# Le champ de la durée reste dans la fenêtre pour le clavier (Tab, flèches) : invisible tant qu'il n'a pas le focus, la
	# souris passe à travers (le texte ouvre la petite fenêtre de la durée).
	var wsaisie := wfin + wan + 24
	var hsaisie := minf(ch - 4, maxf(46.0, 25.0 / C.density))
	ctx.years.suffix = "saison%s" % ("s" if int(d.annees) > 1 else "")
	_habiller_champ(ctx.years, vf, Pieces.VIOLET, false)
	D.place(ctx.years, Rect2(zone.position.x + r_dur.end.x - wsaisie - 4, zone.position.y + r_dur.position.y + (ch - hsaisie) / 2.0, wsaisie, hsaisie))
	ctx.years.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctx.years.get_line_edit().mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctx.years.modulate.a = 1.0 if ctx.years.get_line_edit().has_focus() else 0.0
	# Prime de prolongation (fixe).
	var etat_p := "attente" if manque else str(d.prime)
	var c_prime := _case(carte, cases[4], "Prime" if horizontale else "Prime de prolongation", etat_p, "NegoLignePrime")
	# Écart avec l'agent.
	var c_ecart := _case(carte, cases[5], "Écart avec l’agent", "attente" if manque else str(d.salaire), "NegoTuileEcart")
	ctx.salary.visible = not manque and bool(ctx.get("salaire_place", false))
	ctx.years.visible = not manque
	if manque or bool(d.retrait):
		for c: Control in [c_sal, c_dur, c_prime, c_ecart]:
			_gros(c, cw - 12, ch / 2.0 + vf * .36, "—", Charte.IVOIRE_3, vf, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_gros(c_dur, cw - 12 - (wfin - 16) - 7, ch / 2.0 + vf * .36, saisons + " ·", Charte.IVOIRE, vf, wan, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoLigneDureeValeur"
		var fin_cadre := D.rect(c_dur, Rect2(cw - wfin - 4, (ch - 40) / 2.0, wfin, 40), Color.TRANSPARENT, Charte.RAYON_PILULE)
		fin_cadre.name = "NegoTuileFin"
		_gros(fin_cadre, wfin - 8, 20 + vf * .36, str(d.fin), Charte.IVOIRE, vf, wfin - 8, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoTuileFinValeur"
		Pieces.rendre_cliquable(fin_cadre, Vector2(wfin, 40), func(): Offre._fenetre_duree(toile, d), "NegoTuileFinLien", "Fin du contrat", "", Charte.RAYON_PILULE)
		var wpv := _mesure(G.euros(maxi(0, int(d.fee))), vf, Charte.TITRE_EXTRA_ITALIQUE) + 8
		_gros(c_prime, cw - 12, ch / 2.0 + vf * .36, G.euros(maxi(0, int(d.fee))) if int(d.fee) >= 0 else "—", couleur_etat(etat_p) if etat_p != "ok" else Charte.IVOIRE, vf, wpv, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoLignePrimeValeur"
		_tag(c_prime, cw - 12 - wpv - _largeur_pilule("FIXE", "", "lock") + 4, (ch - 28) / 2.0, 28, "Fixe", Charte.IVOIRE_2, "lock", "NegoLignePrimeFixe", 13)
		var ecart := int(d.propose) - int(d.cible)
		_gros(c_ecart, cw - 12, ch / 2.0 + vf * .36, ("+" if ecart > 0 else "−" if ecart < 0 else "") + Salary.exact_amount(absi(ecart)), couleur_etat(str(d.salaire)), vf, cw * .5, HORIZONTAL_ALIGNMENT_RIGHT).name = "NegoTuileEcartValeur"
		Pieces.rendre_cliquable(c_sal, Vector2(cw, ch), func(): Offre._fenetre_salaire(toile, d), "NegoLigneSalaireLien", "Salaire", "", Charte.RAYON_PETIT)
		Pieces.rendre_cliquable(c_dur, Vector2(cw - wfin - 14, ch), func(): Offre._fenetre_duree(toile, d), "NegoLigneDureeLien", "Durée", "", Charte.RAYON_PETIT)
		Pieces.rendre_cliquable(c_prime, Vector2(cw, ch), func(): Offre._fenetre_budget(toile, d), "NegoLignePrimeLien", "Prime de prolongation", "", Charte.RAYON_PETIT)
		Pieces.rendre_cliquable(c_ecart, Vector2(cw, ch), func(): Offre._fenetre_salaire(toile, d), "NegoTuileEcartLien", "Écart avec l’agent", "", Charte.RAYON_PETIT)
	# Signer : le bouton de validation de la fenêtre, seul aplat doré.
	var signer: Variant = ctx.get("signer")
	if signer is Button:
		var b := signer as Button
		b.text = "Signer"
		C.style_bouton_ivoire_plein(b, _ft(30))
		b.icon = C.icon_texture("check", Charte.PANNEAU)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", C.px(_ft(26)))
		D.place(b, Rect2(zone.position + signer_zone.position, signer_zone.size))

static func _fenetre_masse(toile: Control, d: Dictionary) -> void:
	var tuiles: Array = [[G.salary(d.masse), "Actuelle", Charte.IVOIRE, "lock"], [("+" if int(d.ajout) >= 0 else "−") + Salary.exact(absi(int(d.ajout))), "Ce contrat", Pieces.ORANGE, "people"], [G.salary(d.apres), "Après", Pieces.BLEU, "money"]]
	var marge: Variant = d.saison.get("margePlafond")
	if marge is int or marge is float:
		var semaines := int(d.semaines) if int(d.semaines) > 0 else 52
		var apres := float(marge) - float(d.ajout) * semaines
		tuiles.append([G.euros(apres), "Marge plafond / an", Pieces.VERT if apres >= 0 else Pieces.ROUGE, "shield"])
	Offre._fenetre(toile, "NegoFenetreMasse", "Masse salariale", tuiles, Pieces.BLEU)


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
		AgentJoueur.poser_portrait(contenu, Rect2(28, 84, 64, 64), ag, "NegoAgentAvatar", Pieces.BLEU)
		AgentJoueur.lien_nom(app, page, contenu, Rect2(108, 76, 600, 40), ag, 20, "NegoDispoAgentNom", Pieces.BLEU, str(joueur.get("id", "")))
	_bulle(contenu, 108, 122, 760, str(phrase[0]), phrase[1], true, "NegoDispoPhrase")
	if vue == "clubs":
		_dispo_clubs(page, app, joueur, contenu, prets, clubs)
		Offre._marquer(contenu)
		return
	var lignes := [
		["garde", "Pas disponible", "lock", Charte.IVOIRE, not liste, ""],
		["liste", "Liste des transferts", "money", Pieces.ORANGE, liste, "" if liste or bloque.is_empty() else "Bloqué"],
		["pret", "Prêt", "bus", Offre.COULEUR_PRIME, false, str(prets.motif)],
	]
	var y := 196.0
	for l: Array in lignes:
		var cle := str(l[0])
		var actif := bool(l[4])
		var motif := str(l[5])
		var couleur: Color = l[3] if motif.is_empty() else Charte.IVOIRE_3
		var ligne := D.rect(contenu, Rect2(28, y, 844, 74), Charte.SELECTION if actif else Charte.PANNEAU_2, Charte.RAYON_PETIT, couleur if actif else Color.TRANSPARENT)
		ligne.name = "NegoDispoChoix_" + cle
		D.rect(ligne, Rect2(0, 0, 6, 74), couleur, 3)
		_icone(ligne, Rect2(24, 20, 34, 34), str(l[2]), couleur)
		_gros(ligne, 76, 48, str(l[1]).to_upper(), couleur if l[3] != Charte.IVOIRE else Charte.IVOIRE, 28, 420)
		if cle == "liste": Pieces.pastille(ligne, 470, 20, "Valeur " + G.euros(sale.get("value", 0)), "money", "NegoDispoValeur", "", Offre.COULEUR_PRIME)
		if cle == "pret" and motif.is_empty(): Pieces.pastille(ligne, 470, 20, "%d clubs" % clubs.size(), "bus", "NegoDispoClubs", "", Offre.COULEUR_PRIME)
		if not motif.is_empty(): Pieces.pastille(ligne, 844 - 24 - Pieces.largeur_pastille(motif, "warning"), 20, motif, "warning", "NegoDispoBloque_" + cle, bloque if cle == "liste" else "", Pieces.ROUGE)
		elif actif: _icone(ligne, Rect2(844 - 56, 20, 34, 34), "check", Pieces.VERT).name = "NegoDispoActif"
		if motif.is_empty() and not actif:
			var action := Callable()
			match cle:
				"garde", "liste":
					action = func():
						Fenetre.fermer(page, "NegoDispo")
						load("res://ui/player_sales_view.gd").toggle(app, joueur)
				"pret":
					action = func(): ouvrir_disponibilite(page, app, joueur, "clubs")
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
