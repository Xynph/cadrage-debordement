extends "res://ui/immersive08/office_bureau_socle.gd"
## « Frise de la saison » : bandeau compact sous l'en-tête du Bureau (maquette B choisie par Léo le 14/12/2026), toujours
## visible. Journée en cours et prochain match, une pastille par journée (V / N / D, la lettre est toujours écrite), puis
## les phases finales de la ligue, la fenêtre des mutations et le « 1er juillet · N contrats ». Tout vient de `model.frise`
## (moteur, lecture seule : native/engine/frise-saison.cjs) ; une donnée absente = rien de dessiné. Aucun doré : celui de l'écran
## est « Préparation » (règle : un seul aplat doré par écran). Un seul clic : le bandeau ouvre le Calendrier.

const Defi = preload("res://ui/immersive08/office_defi.gd")
const VOILE_N := Color("2d2a20")
const VOILE_D := Color("2d2321")
const VOILE_SARCELLE := Color("182f2e")
const PAD := 28.0
const ECART := 24.0

## Hauteur du bandeau (unités) : 42 px réels en 1280 × 720, jamais sous les deux lignes du prochain match.
static func frise_h() -> float:
	return atteinte(maxf(86.0, lh(31) + lh(25) + 14.0) + (lh(19) + 6.0 if Defi.variante == "C" and Defi.present else 0.0))

## Nom court de la compétition, comme le Calendrier (« Coupe Élite ») ; jamais l'identifiant interne.
static func _nom_competition(model: Dictionary, id: String) -> String:
	var nom := CompetitionTag.texte(id, model, true)
	if nom == id or nom == "Compétition": nom = World.name_for(model, id)
	return nom

static func visible(model: Dictionary) -> bool:
	return model.get("frise") is Dictionary

static func _haut_ligne(cy: float, u: float, poids: int) -> float:
	return cy - lh(u, poids) / 2.0 + asc(u, poids)

static func _fr(iso: String) -> String:
	return date_breve(iso)

static func _etiquette(card: Control, x_droit: float, cy: float, texte: String, fond: Color, couleur: Color, id: String) -> float:
	var h := lh(25) + 10.0
	var w := lw(texte, 25) + 28.0
	var x := x_droit - w
	var plaque := D.rect(card, Rect2(x, cy - h / 2.0, w, h), fond, maxi(3, C.px(12)))
	plaque.name = id
	_t(card, x + w / 2.0, cy - lh(25) / 2.0 + asc(25), texte, 25, couleur, 700, w, HORIZONTAL_ALIGNMENT_CENTER)
	return x

static func _pastille_journee(card: Control, x: float, cy: float, w: float, h: float, journee: Dictionary, avec_chiffre: bool) -> void:
	var etat := str(journee.get("etat", "avenir"))
	var fond := Charte.PANNEAU_3
	var couleur := Charte.IVOIRE_3
	var texte := str(int(journee.get("n", 0))) if avec_chiffre else ""
	var bord := Color.TRANSPARENT
	match etat:
		"V": fond = Charte.VOILE_VERT; couleur = Charte.GAIN; texte = "V"
		"N": fond = VOILE_N; couleur = Charte.INTENSIF; texte = "N"
		"D": fond = VOILE_D; couleur = Charte.PERTE; texte = "D"
		"prochain": fond = Charte.SELECTION; couleur = Charte.IVOIRE; bord = Charte.IVOIRE
	var plaque := D.rect(card, Rect2(x, cy - h / 2.0, w, h), fond, maxi(2, C.px(6)), bord)
	plaque.name = "OfficeFriseJournee%d" % int(journee.get("n", 0))
	plaque.set_meta("etat", etat)
	if not texte.is_empty(): _t(card, x + w / 2.0, cy - lh(25, 800) / 2.0 + asc(25, 800), texte, 25, couleur, 800, w, HORIZONTAL_ALIGNMENT_CENTER)

## Pastille à texte (phase finale, coupe) : `prochain` = cernée de crème, comme la journée à venir.
static func _pastille_texte(card: Control, x: float, cy: float, w: float, h: float, texte: String, etat: String, fin: bool, nom: String) -> void:
	var vert := (fin and etat != "hors" and etat != "perdu") or etat == "joue"
	var fond := Charte.VOILE_VERT if vert else Charte.PANNEAU_3
	var couleur := Charte.VERT_CLAIR if vert else Charte.GRIS_VERT
	var bord := Color.TRANSPARENT
	match etat:
		"prochain": fond = Charte.SELECTION; couleur = Charte.IVOIRE; bord = Charte.IVOIRE
		"courant": couleur = Charte.IVOIRE
		# Phase perdue : même aspect qu'une journée perdue (jetons existants).
		"perdu": fond = VOILE_D; couleur = Charte.PERTE
		"hors": couleur = Charte.IVOIRE_3
	var plaque := D.rect(card, Rect2(x, cy - h / 2.0, w, h), fond, maxi(3, C.px(12)), bord)
	plaque.name = nom
	plaque.set_meta("etat", etat)
	_t(card, x + w / 2.0, cy - lh(25) / 2.0 + asc(25), texte, 25, couleur, 700, w, HORIZONTAL_ALIGNMENT_CENTER)

static func frise(page: Control, app: Control, r: Rect2) -> void:
	var f: Variant = app.model.get("frise")
	if not f is Dictionary: return
	var card := Panel.new()
	card.name = "OfficeFrise"
	card.add_theme_stylebox_override("panel", Charte.style_panneau(PANNEAU_BUREAU, maxi(3, C.px(20)), 0))
	page.add_child(card)
	D.place(card, r)
	var w := r.size.x
	var cy := (r.size.y - (lh(19) + 6.0 if Defi.variante == "C" and Defi.present else 0.0)) / 2.0
	_ligne(card, Rect2(0, 0, w, r.size.y), func(): app._navigate("Calendrier"), "OfficeFriseOuvrir", "")
	# Gauche : la journée à venir (en crème : l'unique aplat doré de l'écran reste « Préparation »), puis adversaire, lieu, date et heure.
	var x := PAD
	var prochain: Variant = f.get("prochain")
	if prochain is Dictionary and not prochain.is_empty():
		var u := 49.0 if int(prochain.get("journee", 0)) > 0 else 34.0
		var libelle := str(prochain.get("libelle", ""))
		var en_ligue := bool(prochain.get("enLigue", true))
		# Coupe, barrage d'accession… : pas de gros libellé (le nom de la compétition est écrit une seule fois, dans la pastille
		# cernée du milieu) ; la place revient aux pastilles des journées.
		if en_ligue:
			_t(card, x, _haut_ligne(cy, u, 800), libelle, u, Charte.IVOIRE, 800, lw(libelle, u, 800) + 2.0)
			x += lw(libelle, u, 800) + 16.0
		var ligne1 := "%s · %s" % [str(prochain.get("adversaire", "")), str(prochain.get("lieu", ""))]
		var ligne2 := _fr(str(prochain.get("date", "")))
		if not str(prochain.get("heure", "")).is_empty(): ligne2 += " · " + str(prochain.heure)
		var h1 := lh(31)
		var h2 := lh(25, 600)
		var haut := cy - (h1 + h2) / 2.0 - 2.0
		var l1 := _t(card, x, haut + asc(31), ligne1, 31, Charte.IVOIRE, 700, lw(ligne1, 31) + 2.0)
		l1.name = "OfficeFriseProchain"
		_t(card, x, haut + h1 + asc(25, 600) - 8.0, ligne2, 25, Charte.IVOIRE_2, 600, lw(ligne2, 25, 600) + 2.0)
		x += maxf(lw(ligne1, 31), lw(ligne2, 25, 600)) + ECART
	# Droite : le 1er juillet puis le mercato, calés sur le bord. Le mercato s'efface si les journées perdraient leurs numéros.
	var droite := w - PAD
	var contrats: Variant = f.get("contrats")
	if contrats is Dictionary and not str(contrats.get("date", "")).is_empty():
		var n := int(contrats.get("nombre", 0))
		droite = _etiquette(card, droite, cy, "1er juillet · %d contrat%s" % [n, "s" if n > 1 else ""], Charte.PANNEAU_3, Charte.GRIS_VERT, "OfficeFriseContrats") - 12.0
	var mercato: Variant = f.get("mercato")
	var largeur_mercato := 0.0
	var texte_mercato := ""
	if mercato is Dictionary and not str(mercato.get("date", "")).is_empty():
		texte_mercato = ("Mercato · fin %s" if bool(mercato.get("ouvert", false)) else "Mercato %s") % _fr(str(mercato.date))
		largeur_mercato = lw(texte_mercato, 25) + 28.0 + ECART
	# Milieu : une pastille par journée, la coupe quand c'est elle le prochain match, puis les phases finales de la ligue.
	var phases: Array = f.get("phases", []) if f.get("phases") is Array else []
	var journees: Array = f.get("journees", []) if f.get("journees") is Array else []
	var hauteur_p := lh(25, 800) + 6.0
	# Éléments du rail après les journées, dans l'ordre du temps : phases finales de la ligue, la coupe (ou autre) à sa date.
	var elements: Array[Dictionary] = []
	var total := 0.0
	for i in phases.size():
		elements.append({"texte": str(phases[i].libelle), "etat": str(phases[i].get("etat", "avenir")), "fin": i == phases.size() - 1, "nom": "OfficeFrisePhase%d" % i})
	var autre: Variant = f.get("autre")
	if autre is Dictionary and not autre.is_empty():
		var id_autre := str(autre.get("competitionId", ""))
		var etape_autre := str(autre.get("court", autre.get("libelle", "")))
		# Compétition qui est elle-même un barrage (étape vide) : son nom entier (« Barrage d’accession »), jamais le « Barrage » court
		# qu'on confondrait avec les « Barrages » de la ligue.
		var texte_autre := etape_autre if bool(autre.get("memeLigue", false)) else (World.name_for(app.model, id_autre) if etape_autre.is_empty() else "%s · %s" % [_nom_competition(app.model, id_autre), etape_autre])
		# Avant la première phase de la ligue qui tombe après cette rencontre, sinon après toutes (ordre du temps).
		var rang := elements.size()
		for i in phases.size():
			var date_phase := str(phases[i].get("date", ""))
			if not date_phase.is_empty() and date_phase > str(autre.get("date", "")):
				rang = i
				break
		elements.insert(rang, {"texte": texte_autre, "etat": "prochain", "fin": false, "nom": "OfficeFriseCoupe"})
	for e: Dictionary in elements:
		e["largeur"] = lw(str(e.texte), 25) + 20.0
		total += float(e.largeur) + 4.0
	var n_j := journees.size()
	var plancher_pastille := lw("00", 25, 800) + 2.0 + 4.0
	var reste := droite - x - (largeur_mercato if largeur_mercato > 0.0 else 0.0) - (total + 16.0 if not elements.is_empty() else 0.0)
	var avec_mercato := largeur_mercato > 0.0 and (n_j == 0 or reste >= plancher_pastille * n_j)
	if avec_mercato:
		droite = _etiquette(card, droite, cy, texte_mercato, VOILE_SARCELLE, Charte.REPOS, "OfficeFriseMercato") - ECART
	var rail := droite - x
	var dispo := rail - (total + 16.0 if not elements.is_empty() else 0.0)
	if n_j > 0 and dispo > 0.0:
		var pas := 4.0
		var pw := (dispo - pas * (n_j - 1)) / n_j
		var avec_chiffre := pw >= lw("00", 25, 800) + 2.0
		for i in n_j: _pastille_journee(card, x + i * (pw + pas), cy, pw, hauteur_p, journees[i], avec_chiffre)
		# Défi du conseil (variante C) : accolade sous les journées du défi.
		var defi_c: Dictionary = Defi.defi(app.model)
		if Defi.variante == "C" and not defi_c.is_empty():
			var d0 := int(defi_c.get("journeeDebut", 0))
			var d1 := int(defi_c.get("journeeFin", 0))
			var i0 := -1
			var i1 := -1
			for i in n_j:
				var nj := int(journees[i].get("n", 0))
				if nj >= d0 and nj <= d1:
					if i0 < 0: i0 = i
					i1 = i
			if i0 >= 0: Defi.accolade(card, x + i0 * (pw + pas), x + i1 * (pw + pas) + pw, cy + hauteur_p / 2.0 + 3.0, defi_c)
		x += dispo + 16.0
	elif not elements.is_empty():
		x = droite - total
	for e: Dictionary in elements:
		_pastille_texte(card, x, cy, float(e.largeur), hauteur_p, str(e.texte), str(e.etat), bool(e.fin), str(e.nom))
		x += float(e.largeur) + 4.0
