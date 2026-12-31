extends RefCounted
## Négociation salariale « donnant-donnant » (maquette B choisie par Léo le 10/12/2026) : prolongation, joueur libre et
## recrue d'un autre club (étape du contrat avec l'agent). Trois colonnes : ce qu'il veut (priorités en étoiles, découvertes
## au fil des échanges ou demandées), la balance (estimation de l'adjoint, échange proposé : tu donnes ⇄ tu demandes, tes
## jetons), les échanges (tours, contre-propositions, répliques de l'agent) et l'accord actuel. Un clic envoie, aucune
## confirmation, aucune phrase d'aide, jamais le minimum de l'agent.
## Moteur : native/engine/nego-donnant.cjs (`clubLife.negoDonnant`), commandes nego_ouvrir, nego_echange, nego_question,
## nego_signer, nego_rompre. Page dédiée de la coque (shell.gd `_dedicated_page`), sur la route d'où on l'ouvre ;
## `management_ui.nego_donnant = {cle, route}` ; `management_ui.nego_classique` garde les anciens écrans (anciennes suites).
## Exemple : `NegoDonnant.ouvrir(app, joueur_id, "renew")`.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Agent = preload("res://ui/agent_joueur.gd")
const Salary = preload("res://ui/salary_display.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const G = preload("res://ui/game_skin.gd")
const Ferme = preload("res://ui/ferme.gd")

const L := 2248.0
const HAUTEUR := 1250.0
const HAUT := 228.0
const COL_G := Rect2(0, HAUT, 620, HAUTEUR - HAUT - 8)
const COL_M := Rect2(640, HAUT, 900, HAUTEUR - HAUT - 8)
const COL_D := Rect2(1560, HAUT, 688, HAUTEUR - HAUT - 8)
const ROLES := {"titulaire": "Titulaire", "rotation": "Rotation", "espoir": "Espoir", "appoint": "Appoint"}
const LIBELLES := {"role": "Rôle promis", "salaire": "Salaire", "saisons": "Durée", "prime": "Prime à la signature", "clause": "Clause de départ",
	"logement": "Logement", "primeMatch": "Prime de match", "primeSelection": "Prime de sélection", "hausse": "Hausse annuelle", "departDescente": "Départ si relégation"}
const HUMEURS := {"ouvert": ["Ouvert", Pieces.VERT], "reserve": ["Réservé", Pieces.ORANGE], "agace": ["Agacé", Pieces.ROUGE], "rompu": ["Rompu", Pieces.ROUGE]}
const ISSUES := {"accepte": ["✓ Accepté", Pieces.VERT], "contre": ["↺ Contre", Pieces.ORANGE], "refuse": ["✕ Refusé", Pieces.ROUGE], "insulte": ["! Agacé", Pieces.ROUGE],
	"rupture": ["✕ Rupture", Pieces.ROUGE], "signe": ["✓ Signé", Pieces.VERT], "fin": ["✕ Rompu", Pieces.ROUGE]}
const CARACTERES := {"Gourmand": Pieces.ORANGE, "Pressé": Pieces.BLEU, "Fidèle à son joueur": Pieces.VERT, "Joueur de poker": Pieces.VIOLET, "Arrangeant": Pieces.TURQUOISE}

# --- Ouverture, lecture ---------------------------------------------------------------------------------------------------

static func vue(app: Control) -> Dictionary:
	var v: Variant = app.model.get("clubLife", {}).get("negoDonnant") if app.model is Dictionary else null
	return v if v is Dictionary else {}

## Vrai quand la négociation donnant-donnant remplace l'ancien écran (carrière Monde, hors anciennes suites).
static func disponible(app: Control) -> bool:
	if app.management_ui.get("nego_classique", false): return false
	# Anciennes suites (ci/suite-tmp.sh) : l'ancienne fenêtre et l'ancien « Contrat avec l'agent ».
	if OS.get_environment("CD_HARNAIS_NEGO_CLASSIQUE") == "1": return false
	return bool(vue(app).get("available", false))

## Ouvre la négociation (prolongation `renew`, recrue `recruit` ; `affaire_id` : achat entre clubs à l'étape du contrat).
static func ouvrir(app: Control, joueur_id: String, kind: String, affaire_id: String = "") -> bool:
	if joueur_id.is_empty() or kind not in ["renew", "recruit"]: return false
	var payload := {"playerId": joueur_id, "kind": kind}
	if not affaire_id.is_empty(): payload["id"] = affaire_id
	app.management_ui["nego_donnant"] = {"cle": kind + ":" + joueur_id, "route": str(app.route)}
	var parti: bool = app._command("nego_ouvrir", payload)
	if not parti: app.management_ui.erase("nego_donnant")
	return parti

## Dossier affiché sur la route courante, sinon {}.
static func actuelle(app: Control) -> Dictionary:
	var etat: Variant = app.management_ui.get("nego_donnant")
	if not etat is Dictionary or str(etat.get("route", "")) != str(app.route): return {}
	var d: Variant = vue(app).get("dossiers", {}).get(str(etat.get("cle", "")))
	return d if d is Dictionary else {}

static func fermer(app: Control) -> void:
	app.management_ui.erase("nego_donnant")
	app._navigate(str(app.route), true, true)

static func _envoyer(app: Control, commande: String, payload: Dictionary) -> void:
	if bool(app.get("waiting")): return
	app._command(commande, payload)

# --- Brouillon de l'échange (interface seulement) --------------------------------------------------------------------------

static func brouillon(app: Control, d: Dictionary) -> Dictionary:
	var tous: Dictionary = app.management_ui.get("nego_brouillon", {})
	var cle := str(d.get("cle", ""))
	var b: Dictionary = tous.get(cle, {})
	if int(b.get("tour", -1)) != int(d.get("tour", 0)) or str(b.get("statut", "")) != str(d.get("statut", "")):
		b = {"tour": int(d.get("tour", 0)), "statut": str(d.get("statut", "")), "donne": [], "sans": [], "baisse": 0}
		tous[cle] = b
		app.management_ui["nego_brouillon"] = tous
	return b

static func _basculer(app: Control, d: Dictionary, liste: String, sujet: String) -> void:
	var b := brouillon(app, d)
	var l: Array = b[liste]
	if sujet in l: l.erase(sujet)
	else: l.append(sujet)
	app._render(false)

static func _baisse(app: Control, d: Dictionary, delta: int) -> void:
	var b := brouillon(app, d)
	var accord: Dictionary = d.get("accord", {})
	var maxi := maxi(0, int(accord.get("salaire", 0)) - int(d.get("plancher", 0)))
	b["baisse"] = clampi(int(b.baisse) + delta, 0, maxi - maxi % 100)
	app._render(false)

static func payload_echange(d: Dictionary, b: Dictionary) -> Dictionary:
	var demande := {}
	if int(b.get("baisse", 0)) > 0: demande["salaire"] = int(b.baisse)
	if not (b.get("sans", []) as Array).is_empty(): demande["sans"] = (b.sans as Array).duplicate()
	return {"cle": str(d.get("cle", "")), "donne": (b.get("donne", []) as Array).duplicate(), "demande": demande}

static func _proposer(app: Control, d: Dictionary) -> void:
	var b := brouillon(app, d)
	if (b.donne as Array).is_empty() and (b.sans as Array).is_empty() and int(b.baisse) == 0: return
	_envoyer(app, "nego_echange", payload_echange(d, b))

## Estimation de l'adjoint : -1 pour lui, 0 équilibré, 1 pour le club ; null sans adjoint. Valeurs en €/semaine du moteur
## (bruitées selon son niveau), jamais affichées.
static func balance(d: Dictionary, b: Dictionary) -> Variant:
	var e: Variant = d.get("estimation")
	if not e is Dictionary: return null
	var valeurs: Dictionary = e.get("valeurs", {})
	var lui := 0.0
	for s: Variant in b.get("donne", []): lui += float(valeurs.get(str(s), 0))
	var club := float(b.get("baisse", 0)) * float(e.get("euro", 1.0))
	for s: Variant in b.get("sans", []): club += float(valeurs.get("sans:" + str(s), 0))
	var ecart := club - lui
	var echelle := maxf(maxf(lui, club), float(d.get("accord", {}).get("salaire", 1000)) * .03)
	var seuil := float(e.get("seuil", .12))
	if lui == 0.0 and club == 0.0: return 0
	if ecart > echelle * seuil: return 1
	if ecart < -echelle * seuil: return -1
	return 0

# --- Libellés ---------------------------------------------------------------------------------------------------------------

static func valeur(sujet: String, v: Variant, d: Dictionary = {}) -> String:
	match sujet:
		"role": return str(ROLES.get(str(v), str(v)))
		"salaire": return Salary.exact(int(v))
		"saisons": return "%d saison%s" % [int(v), "s" if int(v) > 1 else ""]
		"prime", "clause": return G.euros(int(v))
		"logement": return Salary.exact(int(v))
		"primeMatch": return G.euros(int(v)) + " /match"
		"primeSelection": return G.euros(int(v)) + " /rassemblement"
		"hausse": return "+%d %% /saison" % int(v)
		"departDescente": return "Libre à la descente"
	return str(v)

static func jeton(sujet: String, v: Variant) -> String:
	match sujet:
		"role": return str(ROLES.get(str(v), str(v))) if str(v) != "" else "Rôle promis"
		"saisons": return "%de saison" % int(v) if (v is int or v is float) and int(v) > 0 else "Durée"
		# La prime dit son montant avant qu'on la mette dans la balance.
		"prime": return LF.libelle("prime_signature") + (" " + G.euros(int(v)) if (v is int or v is float) and int(v) > 0 else "")
		"clause": return "Clause de départ"
		"logement": return "Logement"
		"primeMatch": return "Prime de match"
		"primeSelection": return "Prime de sélection"
		"hausse": return "Hausse/saison"
		"departDescente": return "Départ si relégation"
	return str(LIBELLES.get(sujet, sujet))

static func sans(sujet: String) -> String:
	match sujet:
		"departDescente": return "Pas de départ à la descente"
		"clause": return "Sans clause de départ"
		"logement": return "Sans logement"
		"primeMatch": return "Sans prime de match"
		"primeSelection": return "Sans prime de sélection"
		"hausse": return "Sans hausse"
		"prime": return "Sans prime à la signature"
	return "Sans " + jeton(sujet, "")

static func etoiles(n: int) -> String:
	return "★".repeat(clampi(n, 1, 3))

# --- Page ---------------------------------------------------------------------------------------------------------------------

static func build(app: Control, canvas: Control) -> void:
	var d := actuelle(app)
	if d.is_empty(): return
	var page := Control.new()
	page.name = "NegoDonnant"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	canvas.custom_minimum_size.y = maxf(canvas.custom_minimum_size.y, HAUTEUR * C.density)
	D.place(page, Rect2(0, 0, L, HAUTEUR))
	var b := brouillon(app, d)
	var retour := Kit.lien(page, Rect2(0, 4, 0, 38), "← Retour", func(): fermer(app), "NegoDonnantRetour", 20)
	Kit.focus_clavier(retour)
	Kit.touche(page, retour.size.x / C.density + 10, 32, "Échap")
	_bandeau(app, page, d)
	_veut(app, page, d, b)
	_balance(app, page, d, b)
	_echanges(app, page, d, b)

static func _panneau(page: Control, zone: Rect2, titre: String, id: String) -> Panel:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	Kit.titre(p, 24, 52, titre, 24, zone.size.x - 48)
	return p

static func _bandeau(app: Control, page: Control, d: Dictionary) -> void:
	var p := D.rect(page, Rect2(0, 56, L, 156), Charte.BANDEAU, Charte.RAYON_PANNEAU)
	p.name = "NegoDonnantBandeau"
	var j: Dictionary = d.get("joueur", {}) if d.get("joueur") is Dictionary else {}
	var pid := str(d.get("playerId", ""))
	T.visage(app, p, Rect2(22, 18, 120, 120), pid, {"nom": str(j.get("nom", ""))})
	var genre := "Prolongation" if str(d.get("kind", "")) == "renew" else ("Joueur libre" if bool(d.get("libre", false)) else "Recrue")
	var sur := "%s · %s · %d ans" % [genre, str(j.get("poste", "")), int(j.get("age", 0))]
	D.text(p, 166, 50, sur.to_upper(), 18, Charte.OR, 700, 900)
	var nom := Kit.titre_page(p, 166, 104, str(j.get("nom", "")), 40, 1000)
	nom.name = "NegoDonnantJoueur"
	if str(d.get("kind", "")) == "renew" and j.get("actuel") != null:
		var reste := int(j.get("fin", 0)) - int(vue(app).get("context", {}).get("season", 0)) + 1
		T.legende(p, 166, 138, "Actuel %s · encore %d saison%s" % [Salary.format(int(j.actuel)), maxi(reste, 1), "s, celle-ci comprise" if reste > 1 else ""], 900)
	var ag: Dictionary = d.get("agent", {}) if d.get("agent") is Dictionary else {}
	if not ag.is_empty():
		var fiche := Agent.de_joueur(app, pid)
		Agent.poser_portrait(p, Rect2(1250, 18, 120, 120), fiche if not fiche.is_empty() else {"nom": ag.get("nom", "")}, "NegoDonnantAgentPortrait")
		D.text(p, 1392, 56, str(ag.get("nom", "")), 26, Charte.IVOIRE, 700, 460)
		T.legende(p, 1392, 88, str(ag.get("agence", "")), 460)
		var car := str(ag.get("caractere", ""))
		if not car.is_empty(): Pieces.pastille(p, 1392, 104, car.to_upper(), "", "NegoDonnantCaractere", "", CARACTERES.get(car, Charte.IVOIRE))
	var h: Array = HUMEURS.get(str(d.get("humeur", "ouvert")), HUMEURS.ouvert)
	Kit.etiquette(p, 1880, 52, "Humeur", 200)
	Pieces.pastille(p, 1880, 66, "● " + str(h[0]).to_upper(), "", "NegoDonnantHumeur", "", h[1])
	Kit.etiquette(p, 2090, 52, "Tour", 130)
	T.chiffre(p, 2090, 108, "%d/%d" % [int(d.get("tour", 0)), int(d.get("toursMax", 8))], Charte.IVOIRE, 40, 130)

# --- Ce qu'il veut ------------------------------------------------------------------------------------------------------------

static func _veut(app: Control, page: Control, d: Dictionary, b: Dictionary) -> void:
	var p := _panneau(page, COL_G, "Ce qu’il veut", "NegoDonnantVeut")
	var ouvert := str(d.get("statut", "")) == "ouvert"
	var questions := int(d.get("questions", 0))
	var y := 84.0
	for s: Variant in d.get("souhaits", []):
		if not s is Dictionary: continue
		var sujet := str(s.get("sujet", ""))
		var etat := str(s.get("etat", "ouvert"))
		var fini := etat in ["acquis", "lache"]
		var ligne := D.rect(p, Rect2(16, y, COL_G.size.x - 32, 96), Charte.PANNEAU_2 if not fini else Charte.PANNEAU, Charte.RAYON_CARTE)
		ligne.name = "NegoDonnantVeut_" + sujet
		var couleur := Charte.IVOIRE_3 if fini else Charte.IVOIRE
		var texte := valeur(sujet, s.get("valeur"), d)
		if sujet == "clause" and bool(s.get("finSaison", false)): texte += " · fin de saison"
		D.text(ligne, 24, 44, texte, 26, couleur, 700, 380)
		T.legende(ligne, 24, 78, str(LIBELLES.get(sujet, sujet)), 300)
		var x := COL_G.size.x - 52.0
		if fini:
			var mot := "✓ Acquis" if etat == "acquis" else "✓ Lâché"
			var w := Pieces.largeur_pastille(mot.to_upper(), "", 18)
			Pieces.pastille(ligne, x - w, 31, mot.to_upper(), "", "NegoDonnantEtat_" + sujet, "", Pieces.VERT)
			y += 106.0
			continue
		if s.get("etoiles") != null:
			D.text(ligne, x, 60, etoiles(int(s.etoiles)), 30, Charte.OR, 700, 130, HORIZONTAL_ALIGNMENT_RIGHT)
		elif ouvert and questions > 0:
			var w2 := Pieces.largeur_pastille("? DEMANDER", "", 18)
			Pieces.pastille(ligne, x - w2, 31, "? DEMANDER", "", "NegoDonnantDemander_" + sujet, "", Charte.IVOIRE, Charte.PANNEAU_3,
				func(): _envoyer(app, "nego_question", {"cle": str(d.cle), "sujet": sujet}))
		else:
			D.text(ligne, x, 60, "?", 30, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 106.0
		if y > COL_G.size.y - 110: break

# --- La balance ---------------------------------------------------------------------------------------------------------------

static func _balance(app: Control, page: Control, d: Dictionary, b: Dictionary) -> void:
	var p := _panneau(page, COL_M, "La balance", "NegoDonnantBalance")
	var w := COL_M.size.x
	var ouvert := str(d.get("statut", "")) == "ouvert"
	var sens: Variant = balance(d, b)
	# Fléau : penche du côté qui reçoit le plus.
	var angle := 0.0 if sens == null else -6.0 * float(sens)
	var socle := D.text(p, w / 2.0, 330, "▲", 40, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
	socle.name = "NegoDonnantSocle"
	var fleau := D.rect(p, Rect2(110, 290, w - 220, 6), Charte.IVOIRE_2, 3)
	fleau.name = "NegoDonnantFleau"
	fleau.pivot_offset = fleau.size / 2.0
	fleau.rotation_degrees = angle
	var cote_lui := 152.0 - angle * 3.0
	var cote_club := 152.0 + angle * 3.0
	Kit.etiquette(p, 40, cote_lui - 8, "Il reçoit", 360)
	Kit.etiquette(p, w - 40, cote_club - 8, "Le club reçoit", 360, true)
	var x := 40.0
	for s: Variant in b.donne:
		x += Pieces.pastille(p, x, cote_lui + 6, jeton(str(s), _jeton_valeur(d, str(s))), "", "NegoDonnantRecoit_" + str(s), "", Pieces.VERT) + 8
	if (b.donne as Array).is_empty(): T.legende(p, 40, cote_lui + 36, "—", 100)
	var droite := w - 40.0
	var club: Array = []
	if int(b.baisse) > 0: club.append(["▼ " + Salary.exact(int(b.baisse)), "NegoDonnantClubBaisse"])
	for s: Variant in b.sans: club.append([sans(str(s)), "NegoDonnantClubSans_" + str(s)])
	var ligne := cote_club + 6
	for c: Array in club:
		var lw := Pieces.largeur_pastille(str(c[0]), "", 18)
		if droite - lw < w / 2.0 + 10: droite = w - 40.0; ligne += 44
		Pieces.pastille(p, droite - lw, ligne, str(c[0]), "", str(c[1]), "", Pieces.ORANGE)
		droite -= lw + 8
	if club.is_empty(): T.legende(p, w - 40, cote_club + 36, "—", 100, HORIZONTAL_ALIGNMENT_RIGHT)
	# Estimation de l'adjoint : trois mots, celui qui s'applique allumé.
	var mots := [["◀ Pour lui", -1], ["Équilibré", 0], ["Pour le club ▶", 1]]
	var px := 110.0
	for m: Array in mots:
		var actif: bool = sens != null and int(sens) == int(m[1])
		var couleur: Color = (Pieces.VERT if int(m[1]) == 0 else Pieces.ORANGE) if actif else Charte.IVOIRE_3
		px += Pieces.pastille(p, px, 372, str(m[0]).to_upper(), "", "NegoDonnantEstimation_%d" % (int(m[1]) + 1), "", couleur, Charte.PANNEAU_3 if actif else Charte.PANNEAU) + 14
	var e: Variant = d.get("estimation")
	var qui := ("Estimation du staff · " + str(e.get("nom", ""))) if e is Dictionary else ("Sans estimation" if ouvert else "")
	Kit.etiquette(p, 110, 440, qui, w - 220)
	# Échange proposé : tu donnes ⇄ tu demandes, puis tes jetons et ses exigences.
	if not ouvert: return
	var boite := D.rect(p, Rect2(24, 468, w - 48, COL_M.size.y - 492), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	boite.name = "NegoDonnantEchange"
	boite.mouse_filter = Control.MOUSE_FILTER_PASS
	var bw := w - 48.0
	Kit.titre(boite, 24, 44, "Échange proposé", 21, 500)
	Kit.etiquette(boite, 24, 86, "Tu donnes", 380)
	Kit.etiquette(boite, bw / 2.0 + 30, 86, "Tu demandes", 380)
	D.text(boite, bw / 2.0, 140, "⇄", 34, Charte.OR, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
	var gx := 24.0
	var gy := 104.0
	for s: Variant in b.donne:
		var lib := jeton(str(s), _jeton_valeur(d, str(s)))
		var lw2 := Pieces.largeur_pastille(lib + " ✕", "", 18)
		if gx + lw2 > bw / 2.0 - 30: gx = 24.0; gy += 42
		Pieces.pastille(boite, gx, gy, lib + " ✕", "", "NegoDonnantDonne_" + str(s), "", Pieces.VERT, Charte.PANNEAU_3,
			func(): _basculer(app, d, "donne", str(s)))
		gx += lw2 + 8
	# Baisse de salaire demandée : − / + par 100 et 500 €.
	var dx := bw / 2.0 + 30
	var cran := func(x0: float, mot: String, delta: int, id: String) -> float:
		var lw3 := Pieces.largeur_pastille(mot, "", 18)
		Pieces.pastille(boite, x0, 104, mot, "", id, "", Charte.IVOIRE, Charte.PANNEAU_3, (func(): _baisse(app, d, delta)) if ouvert else Callable())
		return lw3 + 10
	dx += cran.call(dx, "−", -100, "NegoDonnantMoins")
	var montant := "▼ " + Salary.exact(int(b.baisse)) if int(b.baisse) > 0 else "Salaire"
	var mw := Pieces.largeur_pastille(montant, "", 18)
	Pieces.pastille(boite, dx, 104, montant, "", "NegoDonnantBaisse", "", Pieces.ORANGE if int(b.baisse) > 0 else Charte.IVOIRE_3)
	dx += mw + 10
	dx += cran.call(dx, "+", 100, "NegoDonnantPlus")
	cran.call(dx, "+500", 500, "NegoDonnantPlus500")
	var sy := 150.0
	var sx := bw / 2.0 + 30
	for s: Variant in b.sans:
		var lib2 := sans(str(s)) + " ✕"
		var lw4 := Pieces.largeur_pastille(lib2, "", 18)
		if sx + lw4 > bw - 20: sx = bw / 2.0 + 30; sy += 42
		Pieces.pastille(boite, sx, sy, lib2, "", "NegoDonnantSans_" + str(s), "", Pieces.ORANGE, Charte.PANNEAU_3, func(): _basculer(app, d, "sans", str(s)))
		sx += lw4 + 8
	D.line(boite, Vector2(24, 250), Vector2(bw - 24, 250), Charte.FILET)
	var connus: Dictionary = d.get("connus", {})
	Kit.etiquette(boite, 24, 292, "À mettre dans la balance", 400)
	var jx := 24.0
	var jy := 306.0
	for j: Variant in d.get("jetons", []):
		if not j is Dictionary or str(j.sujet) in b.donne: continue
		var lib3 := jeton(str(j.sujet), j.get("valeur"))
		if connus.has(str(j.sujet)): lib3 += " " + etoiles(int(connus[str(j.sujet)]))
		var lw5 := Pieces.largeur_pastille(lib3, "", 18)
		if jx + lw5 > bw - 20: jx = 24.0; jy += 44
		Pieces.pastille(boite, jx, jy, lib3, "", "NegoDonnantJeton_" + str(j.sujet), "", Charte.OR, Charte.PANNEAU_3, func(): _basculer(app, d, "donne", str(j.sujet)))
		jx += lw5 + 8
	var restes: Array = (d.get("sans", []) as Array).filter(func(s: Variant) -> bool: return str(s) not in b.sans)
	if not restes.is_empty():
		jy += 70
		Kit.etiquette(boite, 24, jy, "Ses exigences", 400)
		jx = 24.0
		jy += 14
		for s: Variant in restes:
			var lib4 := sans(str(s))
			var lw6 := Pieces.largeur_pastille(lib4, "", 18)
			if jx + lw6 > bw - 20: jx = 24.0; jy += 44
			Pieces.pastille(boite, jx, jy, lib4, "", "NegoDonnantExigence_" + str(s), "", Pieces.ORANGE, Charte.PANNEAU_3, func(): _basculer(app, d, "sans", str(s)))
			jx += lw6 + 8

static func _jeton_valeur(d: Dictionary, sujet: String) -> Variant:
	for j: Variant in d.get("jetons", []):
		if j is Dictionary and str(j.sujet) == sujet: return j.get("valeur")
	return d.get("accord", {}).get(sujet)

# --- Les échanges et l'accord actuel ---------------------------------------------------------------------------------------

static func _resume(e: Dictionary) -> String:
	var gauche: Array = []
	for s: Variant in e.get("donne", []): gauche.append(jeton(str(s), ""))
	var droite: Array = []
	var dem: Dictionary = e.get("demande", {}) if e.get("demande") is Dictionary else {}
	if int(dem.get("salaire", 0)) > 0: droite.append("▼" + Salary.exact_amount(int(dem.salaire)))
	for s: Variant in dem.get("sans", []): droite.append(sans(str(s)))
	if e.get("contre") is Dictionary: droite.append("▼" + Salary.exact_amount(int(e.contre.get("salaire", 0))))
	return "%s ⇄ %s" % [" · ".join(gauche) if not gauche.is_empty() else "—", " · ".join(droite) if not droite.is_empty() else "—"]

static func _echanges(app: Control, page: Control, d: Dictionary, b: Dictionary) -> void:
	var p := _panneau(page, COL_D, "Les échanges", "NegoDonnantEchanges")
	var w := COL_D.size.x
	var statut := str(d.get("statut", ""))
	var liste: Array = (d.get("echanges", []) as Array).duplicate()
	var montres := liste.slice(maxi(0, liste.size() - 3))
	var y := 76.0
	var contre: Variant = d.get("contre")
	for i in montres.size():
		var e: Dictionary = montres[i]
		# Pourquoi il refuse ou contre-propose, ou ce qui le ferait bouger : une seconde ligne sous sa réplique.
		var raison := str(e.get("raison", ""))
		var haut := 138.0 if not raison.is_empty() else 112.0
		var carte := D.rect(p, Rect2(16, y, w - 32, haut), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "NegoDonnantTour_%d" % i
		carte.mouse_filter = Control.MOUSE_FILTER_PASS
		Kit.etiquette(carte, 16, 32, "Tour %d" % int(e.get("tour", 0)), 140)
		if e.has("question"):
			Pieces.pastille(carte, 150, 8, "? " + str(LIBELLES.get(str(e.question), "")).to_upper(), "", "", "", Charte.IVOIRE)
		elif e.has("issue"):
			var iss: Array = ISSUES.get(str(e.issue), ["", Charte.IVOIRE])
			Pieces.pastille(carte, 150, 8, str(iss[0]).to_upper(), "", "NegoDonnantIssue_%d" % i, "", iss[1])
			if e.has("donne"): T.texte(carte, 16, 74, _resume(e), Charte.IVOIRE, 18, w - 70)
		var rep := str(e.get("replique", ""))
		if not rep.is_empty(): T.texte(carte, 18, 102, "« " + rep + " »", Charte.IVOIRE_2, 18, w - 70)
		if not raison.is_empty(): T.texte(carte, 18, 128, "« " + raison + " »", Charte.IVOIRE, 18, w - 70).name = "NegoDonnantRaison_%d" % i
		# Sa contre-proposition : la reprendre en un clic.
		if i == montres.size() - 1 and str(e.get("issue", "")) == "contre" and contre is Dictionary and statut == "ouvert":
			var mot := "Accepter ▼" + Salary.exact_amount(int(contre.get("salaire", 0)))
			var lw := Pieces.largeur_pastille(mot.to_upper(), "", 18)
			Pieces.pastille(carte, w - 50 - lw, 8, mot.to_upper(), "", "NegoDonnantReprendre", "", Pieces.VERT, Charte.PANNEAU_3,
				func(): _envoyer(app, "nego_echange", {"cle": str(d.cle), "donne": (contre.get("donne", []) as Array).duplicate(), "demande": _demande_contre(contre)}))
		y += haut + (10.0 if montres.size() < 3 else 5.0)
	if statut == "ouvert":
		Kit.etiquette(p, 24, y + 24, "Tour %d · en préparation" % (int(d.get("tour", 0)) + 1), w - 48, false, Charte.OR)
	# Accord actuel.
	var a: Dictionary = d.get("accord", {})
	var hy := 548.0
	var carte_a := D.rect(p, Rect2(16, hy, w - 32, 290), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	carte_a.name = "NegoDonnantAccord"
	Kit.titre(carte_a, 16, 38, "Accord actuel", 20, 200)
	# Budget des salaires du conseil : la saison où ce contrat pèse et ce qui restera après signature.
	var restera := Budget.salaries_after(d)
	if restera != "":
		var mot_reste := D.text(carte_a, w - 48, 36, restera, 17, Pieces.ROUGE if d.has("horsSalaires") else Charte.IVOIRE_2, 700, w - 270, HORIZONTAL_ALIGNMENT_RIGHT)
		mot_reste.name = "NegoDonnantSalaires"
	var lignes: Array = [["Salaire", Salary.exact(int(a.get("salaire", 0)))], ["Durée", valeur("saisons", a.get("saisons", 1))], ["Rôle", valeur("role", a.get("role", ""))]]
	var av: Array = []
	for k: String in ["logement", "primeMatch", "primeSelection", "hausse"]:
		if int(a.get(k, 0)) > 0: av.append(jeton(k, a[k]))
	if bool(a.get("departDescente", false)): av.append("Départ si relégation")
	if not av.is_empty(): lignes.append(["Avantages", " · ".join(av)])
	if int(a.get("clause", 0)) > 0: lignes.append(["Clause de départ", G.euros(int(a.clause))])
	if int(a.get("prime", 0)) > 0: lignes.append([LF.libelle("prime_signature"), G.euros(int(a.prime))])
	var ly := 76.0
	for l: Array in lignes.slice(0, 6):
		T.legende(carte_a, 16, ly, str(l[0]), 200)
		var lab := D.text(carte_a, 220, ly, str(l[1]), 20, Charte.IVOIRE, 700, w - 290)
		lab.name = "NegoDonnantAccord_" + str(l[0]).validate_node_name()
		if str(l[0]) == "Salaire" and int(d.get("ouverture", 0)) > int(a.get("salaire", 0)):
			D.text(carte_a, w - 50, ly, "▼" + Salary.exact_amount(int(d.ouverture) - int(a.salaire)), 20, Pieces.VERT, 700, 200, HORIZONTAL_ALIGNMENT_RIGHT)
		ly += 38.0
	# Actions.
	var by := COL_D.size.y - 170.0
	if statut == "ouvert":
		var vide := (b.donne as Array).is_empty() and (b.sans as Array).is_empty() and int(b.baisse) == 0
		var proposer := D.button(p, Rect2(16, by, w - 32, 56), "⇄  Proposer l’échange", func(): _proposer(app, d), true, "", false, Color.TRANSPARENT, "NegoDonnantProposer")
		proposer.disabled = vide or int(d.get("tour", 0)) >= int(d.get("toursMax", 8))
		proposer.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var signer := Kit.bouton_ivoire(p, Rect2(16, by + 68, (w - 44) * .62, 52), "Signer l’accord actuel", func(): _envoyer(app, "nego_signer", {"cle": str(d.cle)}), "NegoDonnantSigner")
		# Au-delà du budget des salaires du conseil : signature fermée, la raison sur la carte de l’accord.
		if d.has("horsSalaires"):
			Ferme.si(signer, true, "budget", "", Ferme.ECRAN)
			Pieces.pastille(carte_a, 16, 252, "Hors budget" if restera != "" else "Hors budget salaires", "lock", "NegoDonnantHorsSalaires", "", Pieces.ROUGE)
			if d.has("manqueSalaires"):
				var salaires := Budget.salaries(app.model)
				var voulu := int(d.manqueSalaires)
				var ferme := Budget.salary_closed(salaires)
				if ferme != "":
					# À la place du bouton de demande, à droite de la pastille (le haut de la carte dit ce qui manque).
					var mot := D.text(carte_a, w - 48, 276, ferme, 17, Pieces.ORANGE, 700, 340, HORIZONTAL_ALIGNMENT_RIGHT)
					mot.name = "NegoDonnantConseilFerme"
				else:
					Kit.bouton_ivoire(carte_a, Rect2(w - 32 - 396, 248, 384, 38), "Demander + %s au conseil" % Salary.exact_amount(voulu), func(): Budget.ask_salaries(app, voulu), "NegoDonnantRallonge")
		var rompre := Kit.bouton_ivoire(p, Rect2(28 + (w - 44) * .62, by + 68, (w - 44) * .38, 52), "Rompre", func(): _envoyer(app, "nego_rompre", {"cle": str(d.cle)}), "NegoDonnantRompre")
		rompre.add_theme_color_override("font_color", Pieces.ROUGE)
	var reponse := Budget.salary_answer(app)
	if reponse != "":
		var conseil := D.text(carte_a, 16, 234 if d.has("horsSalaires") else 270, reponse, 18, Charte.IVOIRE, 700, w - 64)
		conseil.name = "NegoDonnantConseil"
	if statut != "ouvert":
		var mot := "✓ Contrat signé" if statut == "signe" else "✕ Discussions rompues"
		Pieces.pastille(p, 24, by + 10, mot.to_upper(), "", "NegoDonnantFin", "", Pieces.VERT if statut == "signe" else Pieces.ROUGE)
		var fin := Kit.bouton_ivoire(p, Rect2(16, by + 68, w - 32, 52), "← Retour", func(): fermer(app), "NegoDonnantFermer")
		fin.grab_focus.call_deferred()

static func _demande_contre(contre: Dictionary) -> Dictionary:
	var dem := {"salaire": int(contre.get("salaire", 0))}
	if not (contre.get("sans", []) as Array).is_empty(): dem["sans"] = (contre.sans as Array).duplicate()
	return dem
