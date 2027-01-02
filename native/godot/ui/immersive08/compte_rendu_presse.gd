extends RefCounted
## Compte-rendu de la conférence de presse (Léo, 25/11/2026) : même mise en page que l'écran des questions — grand
## titre, cartes de couleur, flèches en grand — dans le gabarit 2248 × 1300 posé sur la photo voilée.
## Haut : cinq grandes cartes (une par domaine) ; dessous, une bande par question (présentation A, choix de Léo du
## 27/12/2026) : journaliste, question, réponse et relation, le joueur concerné à droite avec son moral.
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const C = preload("res://ui/immersive08/components.gd")
const S = preload("res://ui/contextual/skin.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const Fm = preload("res://ui/immersive08/conference_presse.gd")

const DOMAINES := [["morale", "Groupe", true], ["mediaTrust", "Médias", true], ["fanTrust", "Supporters", true], ["boardPressure", "Pression", false], ["trust", "Direction", true]]

static func _ton(valeur: float, bien_si_plus: bool) -> Color:
	if is_zero_approx(valeur): return Charte.IVOIRE_3
	return Charte.GAIN if (valeur > 0) == bien_si_plus else Charte.PERTE

static func _fleche(parent: Control, r: Rect2, valeur: float, bien_si_plus: bool) -> void:
	var f := Fm.fleche(valeur, bien_si_plus, 1)
	f.custom_minimum_size = Vector2.ZERO
	parent.add_child(f)
	D.place(f, r)

## Carte teintée par le sens de l'écart : fond voilé, filet de la couleur.
static func _carte(parent: Control, r: Rect2, ton: Color, nom := "") -> Panel:
	var carte := D.rect(parent, r, Charte.PANNEAU.lerp(ton, .2), Charte.RAYON_CARTE, Color(ton, .55))
	if not nom.is_empty(): carte.name = nom
	return carte

static func construire(view: Control, outcome: Dictionary) -> void:
	var page := Control.new()
	page.name = "PressFmPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.ui.add_child(page)
	D.place(page, Rect2(156, 70, 2248, 1300))
	var contexte: Dictionary = view.data.get("context", {})
	var titre := D.text(page, 0, 64, "CONFÉRENCE D’APRÈS-MATCH" if view.meeting.get("postmatch", false) else "COMPTE RENDU", 64, Charte.IVOIRE, 800, 1400)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	var x := 0.0
	var largeur_titre := Charte.TITRE_FICHE.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / maxf(C.density, .01)
	x = largeur_titre + 40.0
	x += Pieces.pastille(page, x, 26, "Saison %s · semaine %d" % [SeasonLabel.label(contexte.get("season", 0)), int(contexte.get("week", 0)) + 1], "info", "PressSaison", "", Charte.IVOIRE_2) + 10.0
	if outcome.get("delegated", false): Pieces.pastille(page, x, 26, "Gabi a répondu", "star", "PressGabi", "", Charte.DORE)
	var fin := S.button("CONTINUER  →", view.director.close_room, true, true)
	fin.name = "PressReturn"
	fin.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(24)))
	page.add_child(fin)
	D.place(fin, Rect2(1948, 18, 300, 60))
	fin.visible = view.meeting.get("completed", false)

	var y := 110.0
	y = _promesses_en_cours(view, page, y)
	y = _domaines(page, outcome, y)
	var phrase := raison(outcome, view.data.get("history", []).filter(func(f: Dictionary): return view._context_key(f) == view._context))
	if not phrase.is_empty():
		D.text(page, 4, y + 38.0, phrase, 27, Charte.IVOIRE, 600, 2240).name = "PressOutcomeRaison"
		y += 40.0
	var annonce := _annonce_presente(view)
	var bas := _bandes(view, page, outcome, y + 22.0, 1300.0 - (104.0 if annonce else 0.0))
	_annonce(view, page, bas + 14.0)

## Ton des réponses « r0 » à « r4 » (dist/press-conference-interactive.js) : ce que le coach a fait.
const DITS := ["Tu as annoncé la couleur", "Tu as parlé franchement", "Tu as haussé le ton", "Tu es resté prudent", "Tu as plaisanté"]

## Pourquoi du rouge après des réponses bien reçues, en une phrase lue sur les vrais écarts ; "" si rien n'est rouge.
static func raison(outcome: Dictionary, fiches: Array) -> String:
	var delta: Dictionary = outcome.get("delta", {})
	var couts: Array[String] = []
	if float(delta.get("boardPressure", 0)) > 0.0: couts.append("la pression monte")
	if float(delta.get("trust", 0)) < 0.0: couts.append("la direction attend des preuves")
	if float(delta.get("mediaTrust", 0)) < 0.0: couts.append("les journalistes ont moins apprécié")
	if couts.is_empty(): return ""
	var tons := [0, 0, 0, 0, 0]
	for f: Variant in fiches:
		var id := str((f as Dictionary).get("answerId", "")) if f is Dictionary else ""
		if id.begins_with("r") and id.substr(1).is_valid_int() and int(id.substr(1)) < 5: tons[int(id.substr(1))] += 1
	var dit := "Tes réponses ont porté"
	if int(tons.max()) * 2 > fiches.size(): dit = DITS[tons.find(tons.max())]
	if outcome.get("delegated", false): dit = "Gabi a répondu pour toi"
	var gains: Array[String] = []
	if float(delta.get("morale", 0)) > 0.0: gains.append("le groupe")
	if float(delta.get("fanTrust", 0)) > 0.0: gains.append("les supporters")
	var suite := couts[0] if couts.size() == 1 else "%s et %s" % [", ".join(couts.slice(0, -1)), couts[-1]]
	if gains.is_empty(): return "%s : %s." % [dit, suite]
	return "%s : %s %s, mais %s." % [dit, " et ".join(gains), "aiment" if gains.size() > 1 or gains[0] == "les supporters" else "aime", suite]

## Rappel des promesses en cours, en pastilles (couleur = bien partie ou non).
static func _promesses_en_cours(view: Control, page: Control, y: float) -> float:
	var actives: Array = view._promises().get("active", [])
	if actives.is_empty(): return y
	var rangee := Control.new()
	rangee.name = "PressPromiseBanner"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(rangee)
	D.place(rangee, Rect2(0, y, 2248, 34))
	var x := 0.0
	for promesse: Dictionary in actives:
		var progres: Dictionary = promesse.get("progress", {})
		var piste: Variant = progres.get("onTrack")
		var ton: Color = Charte.IVOIRE_2 if piste == null else (Charte.VERT_CLAIR if piste else Charte.DORE)
		x += Pieces.pastille(rangee, x, 0, "%s · %s" % [str(promesse.get("label", "")), str(progres.get("label", ""))], "star", "", "", ton) + 10.0
	return y + 54.0

static func _domaines(page: Control, outcome: Dictionary, y: float) -> float:
	var delta: Dictionary = outcome.get("delta", {})
	var rangee := Control.new()
	rangee.name = "PressOutcomeHeadline"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(rangee)
	D.place(rangee, Rect2(0, y, 2248, 130))
	var apres: Dictionary = outcome.get("after", {})
	var presents := DOMAINES.filter(func(e: Array): return delta.has(e[0]))
	var n := maxi(1, presents.size())
	var l := (2248.0 - 20.0 * (n - 1)) / n
	for k in presents.size():
		var e: Array = presents[k]
		var v := float(delta[e[0]])
		var ton := _ton(v, e[2])
		var carte := _carte(rangee, Rect2(k * (l + 20.0), 0, l, 130), ton, "PressOutcome_" + str(e[0]))
		D.text(carte, 24, 40, str(e[1]).to_upper(), 22, Charte.IVOIRE_2, 700, l - 48.0)
		# Valeur après la conférence si le modèle la donne, sinon le sens en toutes lettres.
		var ecart := "%+d" % roundi(v) if roundi(v) != 0 else "stable"
		if apres.has(e[0]):
			var valeur := D.text(carte, 28, 104, str(roundi(float(apres[e[0]]))), 52, Charte.IVOIRE, 800, 200)
			valeur.add_theme_font_override("font", Charte.TITRE_FICHE)
		else:
			ecart = "stable" if roundi(v) == 0 else ("en hausse" if v > 0 else "en baisse")
		D.text(carte, l - 200.0, 100, ecart, 30, ton, 800, 140, HORIZONTAL_ALIGNMENT_RIGHT)
		_fleche(carte, Rect2(l - 52.0, 76, 26, 21), v, e[2])
	return y + 130.0

static func _annonce_presente(view: Control) -> bool:
	for promesse: Dictionary in view._promises().get("active", []):
		if view._context_key(promesse) == view._context: return true
	return false

## Hauteur (unités du gabarit) que prend le texte d'un paragraphe sur toutes ses lignes ; le paragraphe
## est agrandi d'autant pour que rien ne soit caché.
static func _hauteur_texte(texte: Label) -> float:
	# Lignes comptées d'après la police et la largeur (le compte du Label n'est pas encore à jour à la construction).
	var police := texte.get_theme_font("font")
	var taille := texte.get_theme_font_size("font_size")
	var mesure := police.get_multiline_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, texte.size.x, taille, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	var lignes := maxi(1, roundi(mesure.y / maxf(1.0, police.get_height(taille))))
	var hauteur := float(lignes) * (police.get_height(taille) + texte.get_theme_constant("line_spacing")) / maxf(C.density, .01)
	texte.size.y = hauteur * C.density
	return hauteur

## Joueur visé par chaque déclaration (même ordre), "" si la question n'en montrait aucun. La conférence tout juste
## tenue le dit (`press_room_view._publish`) ; rouverte plus tard, le bilan ne le dit que si chaque question avait son
## propre joueur. Tableau vide : on ne sait pas qui va avec quoi, les joueurs sont listés à part sans être rattachés.
static func _sujets(view: Control, outcome: Dictionary, combien: int) -> Array:
	var ids: Array = (outcome.get("players", []) as Array).map(func(p: Dictionary): return str(p.get("id", "")))
	var garde: Variant = view.app.get_meta("press_sujets", {})
	if garde is Dictionary and garde.get("cle", "") == view._context and garde.get("joueurs", []).size() == combien:
		var joueurs: Array = garde.joueurs
		if ids.all(func(id: String): return id in joueurs): return joueurs
	return ids if ids.size() == combien else []

static func _delta(liste: Array, cle: String, valeur: String) -> Dictionary:
	for e: Dictionary in liste:
		if str(e.get(cle, "")) == valeur: return e
	return {}

## « MORAL +2 ▲ » ou « RELATION +3 ▲ » : libellé, écart, flèche en grand.
static func _ecart(carte: Control, x: float, y: float, quoi: String, v: float, en_ligne := false) -> void:
	var ton := _ton(v, true)
	D.text(carte, x, y + (30.0 if en_ligne else 20.0), quoi.to_upper(), 18, Charte.IVOIRE_3, 700, 130)
	var vx := x + 120.0 if en_ligne else x
	var t := D.text(carte, vx, y + (36.0 if en_ligne else 64.0), "%+d" % roundi(v) if roundi(v) != 0 else "stable", 36, ton, 800, 110)
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	_fleche(carte, Rect2(vx + 130.0, y + (8.0 if en_ligne else 36.0), 40, 32), v, true)

## Carte d'un joueur visé : visage, nom, poste, moral (une seule fois par joueur). {} : question sur le groupe.
static func _carte_joueur(view: Control, parent: Control, r: Rect2, joueur: Dictionary, moral: bool, id_noeud: String) -> void:
	if joueur.is_empty():
		var vide := D.rect(parent, r, Charte.PANNEAU, Charte.RAYON_CARTE)
		Pieces.pastille(vide, 32, r.size.y / 2.0 - 18.0, "Groupe", "people", "", "", Charte.IVOIRE_2)
		return
	var v := float(joueur.get("delta", 0))
	var carte := D.rect(parent, r, Charte.PANNEAU, Charte.RAYON_CARTE)
	if not id_noeud.is_empty(): carte.name = id_noeud
	D.rect(carte, Rect2(0, 12, 6, r.size.y - 24.0), _ton(v, true), 3)
	var p := Fm.joueur(view.app, {"player": {"id": joueur.get("id"), "name": joueur.get("name", "")}})
	var cote := minf(150.0, r.size.y - 40.0)
	Fm.Visuel.portrait(carte, Rect2(32, (r.size.y - cote) / 2.0, cote, cote), p, Charte.IVOIRE, true)
	var x := 32.0 + cote + 30.0
	var haut := (r.size.y - 150.0) / 2.0
	var nom := D.text(carte, x, haut + 48.0, str(p.get("name", "")), 34, Charte.IVOIRE, 800, r.size.x - x - 20.0)
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	D.text(carte, x, haut + 80.0, str(p.get("pos", "")), 19, Charte.IVOIRE_2, 600, r.size.x - x - 20.0)
	if moral: _ecart(carte, x, haut + 102.0, "Moral", v, true)

## Une bande par question : journaliste, question et réponse, relation ; à droite le joueur concerné. Les bandes se
## partagent la hauteur et s'agrandissent avec le texte (jamais coupé) ; trop longues, la page des bandes défile.
static func _bandes(view: Control, page: Control, outcome: Dictionary, y: float, bas: float) -> float:
	var fiches: Array = view.data.get("history", []).filter(func(f: Dictionary): return view._context_key(f) == view._context).slice(0, 4)
	if fiches.is_empty(): return y
	var joueurs: Array = outcome.get("players", [])
	var sujets := _sujets(view, outcome, fiches.size()) if not joueurs.is_empty() else []
	var droite := not joueurs.is_empty()
	var lb := 1581.0 if droite else 2248.0
	var lt := lb - 330.0 - 331.0

	var zone := Control.new()
	zone.name = "PressBandes"
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bandes: Array = []
	var textes: Array = []
	for fiche: Dictionary in fiches:
		var carte := D.rect(zone, Rect2(0, 0, lb, 200), Charte.PANNEAU, Charte.RAYON_CARTE)
		var question: Variant = fiche.get("question", fiche.get("questionText"))
		var reponse: Variant = fiche.get("answer", fiche.get("answerText"))
		var q: Label = null
		var r: Label = null
		var hq := 0.0
		var hr := 0.0
		if question is String:
			q = Fm._para(carte, Rect2(330, 0, lt, 64), question, 21, Charte.IVOIRE_2, 500)
			hq = _hauteur_texte(q)
		if reponse is String:
			r = Fm._para(carte, Rect2(330, 0, lt, 84), ("Gabi : " if fiche.get("delegated", false) else "") + reponse, 27, Charte.IVOIRE, 600)
			hr = _hauteur_texte(r)
		bandes.append(carte)
		textes.append([q, r, hq, hr])

	var n := bandes.size()
	var part := minf(248.0, (bas - y - 14.0 * (n - 1)) / n)
	var cy := 0.0
	var journalistes := {}
	var cites := {}
	var page_haut := bas - y
	page.add_child(zone)
	for k in n:
		var fiche: Dictionary = fiches[k]
		var carte: Panel = bandes[k]
		var t: Array = textes[k]
		var corps: float = t[2] + t[3] + 18.0
		var h := maxf(maxf(184.0, part), corps + 32.0)
		D.place(carte, Rect2(0, cy, lb, h))
		var haut := (h - corps) / 2.0
		if t[0] != null: (t[0] as Label).position.y = haut * C.density
		if t[1] != null: (t[1] as Label).position.y = (haut + t[2] + 18.0) * C.density

		var j: Dictionary = fiche.get("journalist", {})
		var jid := str(j.get("id", ""))
		var echange := _delta(outcome.get("exchanges", []), "journalistId", jid)
		var relation := float(echange.get("delta", 0))
		D.rect(carte, Rect2(0, 14, 6, h - 28.0), _ton(relation, true) if not echange.is_empty() else Charte.DORE, 3)
		var top := (h - 170.0) / 2.0
		var qui := str(j.get("name", "Identité indisponible"))
		Fm._rond(carte, Rect2(32, top, 90, 90), qui, Charte.DORE)
		var nom := D.text(carte, 32, top + 136.0, qui, 30, Charte.IVOIRE, 800, 280)
		nom.add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(carte, 32, top + 166.0, str(j.get("outlet", "")), 19, Charte.IVOIRE_2, 600, 280)
		# La relation d'un journaliste vaut pour toute la conférence : dite une fois, sur sa première question.
		if not echange.is_empty() and not journalistes.has(jid):
			journalistes[jid] = true
			var bloc := D.rect(carte, Rect2(lb - 281.0, h / 2.0 - 40.0, 250, 80), Color.TRANSPARENT)
			bloc.name = "PressOutcomeRelation_" + jid.validate_node_name()
			_ecart(bloc, 0, 0, "Relation", relation)

		if droite and not sujets.is_empty():
			var id := str(sujets[k])
			var joueur := _delta(joueurs, "id", id) if not id.is_empty() else {}
			var premier := not joueur.is_empty() and not cites.has(id)
			cites[id] = true
			_carte_joueur(view, zone, Rect2(1604, cy, 644, h), joueur, premier, "PressOutcomePlayer_" + id.validate_node_name() if premier else "")
		cy += h + 14.0
	if droite and sujets.is_empty():
		# Qui va avec quelle question n'est pas connu : une liste titrée, sans alignement qui le ferait croire.
		D.text(zone, 1604, 24, "JOUEURS", 20, Charte.IVOIRE_3, 700, 300)
		for k in joueurs.size():
			var id := str(joueurs[k].get("id", ""))
			_carte_joueur(view, zone, Rect2(1604, 40.0 + k * 164.0, 644, 154), joueurs[k], true, "PressOutcomePlayer_" + id.validate_node_name())
		cy = maxf(cy, 40.0 + joueurs.size() * 164.0 + 14.0)

	var total := cy - 14.0
	if total <= page_haut + 1.0:
		D.place(zone, Rect2(0, y, 2248, total))
		return y + total
	var defile := ScrollContainer.new()
	defile.name = "PressBandesDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(defile)
	D.place(defile, Rect2(0, y, 2268, page_haut))
	page.remove_child(zone)
	zone.custom_minimum_size = Vector2(2248, total) * C.density
	defile.add_child(zone)
	return bas

## Objectif annoncé avec la dernière réponse : réactions des supporters, médias, direction, pression.
static func _annonce(view: Control, page: Control, y: float) -> void:
	for promesse: Dictionary in view._promises().get("active", []):
		if view._context_key(promesse) != view._context: continue
		var annonce: Dictionary = promesse.get("announce", {})
		var carte := D.rect(page, Rect2(0, y, 2248, 90), Charte.PANNEAU, Charte.RAYON_CARTE, Color(Charte.DORE, .55))
		carte.name = "PressPromiseAnnounced"
		D.text(carte, 24, 40, "« %s »" % str(promesse.get("label", "")), 22, Charte.DORE, 700, 2200)
		var x := 24.0
		for cle: Array in [["fanTrust", "Supporters", true], ["mediaTrust", "Médias", true], ["trust", "Direction", true], ["boardPressure", "Pression", false]]:
			D.text(carte, x, 78, str(cle[1]), 20, Charte.IVOIRE_2, 600, 150)
			_fleche(carte, Rect2(x + 126, 52, 34, 27), float(annonce.get(cle[0], 0)), cle[2])
			x += 250.0
		return
