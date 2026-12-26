extends RefCounted
## Récap de saison : petites fenêtres visuelles (portraits, écussons, chiffres, couleurs ; jamais un bloc de texte)
## ouvertes par un clic sur un écusson, un portrait, une ligne, un chiffre ou une note-lettre. `v` : la vue du récap.

const Charte = preload("res://ui/charte.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const LIBELLES := {"res":"Résultats", "jou":"Joueurs", "rel":"Relève", "fin":"Finances", "sup":"Supporters", "con":"Conseil"}
const BAREME := ["A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D"]

## Tuile chiffre (fond de carte, valeur colorée, légende).
static func tuile(o: Outils, parent: Control, x: float, y: float, w: float, h: float, valeur: String, legende: String, couleur: Color, taille: float = 70.0) -> void:
	legende = Outils.legende(valeur, legende)
	o.aplat(parent, x, y, w, h, Charte.PANNEAU_2, 12, true)
	o.texte(parent, valeur, Outils.ANTON, taille, couleur, x + 16, y + h * 0.5 - o.hauteur(Outils.ANTON, taille) * 0.62, w - 32, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(parent, legende.to_upper(), Outils.BARLOW_GRAS, 21, Charte.GRIS_VERT, x + 12, y + h - 44, w - 24, HORIZONTAL_ALIGNMENT_CENTER, 1)

## Rangée de tuiles [[valeur, légende, couleur], …] centrée dans une fenêtre de largeur w.
static func tuiles(o: Outils, parent: Control, y: float, w: float, liste: Array, h: float = 180.0) -> void:
	if liste.is_empty(): return
	var n := liste.size()
	var tw := minf(250.0, (w - 80.0 - (n - 1) * 20.0) / n)
	var x := (w - (n * tw + (n - 1) * 20.0)) * 0.5
	for t: Array in liste:
		tuile(o, parent, x, y, tw, h, str(t[0]), str(t[1]), t[2], 64.0 if tw >= 200.0 else 52.0)
		x += tw + 20.0

static func chiffres(v: Control, nom: String, titre: String, liste: Array) -> void:
	var w := clampf(160.0 + liste.size() * 270.0, 700.0, 1700.0)
	var construire := func(c: Control) -> void:
		var o: Outils = v.o
		o.texte(c, titre, Outils.ANTON, 46, Charte.CREME, 50, 40, w - 140)
		tuiles(o, c, 150, w, liste)
	v.ouvrir_fenetre(nom, w, 380, construire)

## Club : écusson en grand, sa ligne du classement en tuiles, ses matchs contre nous.
static func club(v: Control, club_data: Dictionary) -> void:
	if club_data.is_empty(): return
	var o: Outils = v.o
	var ligne: Dictionary = {}
	for r: Variant in v.recap.get("standings", []):
		if r is Dictionary and r.get("club") is Dictionary and str(r.club.get("id", "")) == str(club_data.get("id", "")): ligne = r
	var matchs: Array = []
	for r: Variant in v.recap.get("rounds", []):
		if r is Dictionary and r.get("opponent") is Dictionary and str(r.opponent.get("id", "")) == str(club_data.get("id", "")): matchs.append(r)
	for r: Variant in v.recap.get("knockouts", []):
		if r is Dictionary and r.get("opponent") is Dictionary and str(r.opponent.get("id", "")) == str(club_data.get("id", "")): matchs.append(r)
	var h := 300.0 + (210.0 if not ligne.is_empty() else 0.0) + (140.0 if not matchs.is_empty() else 0.0)
	var construire := func(c: Control) -> void:
		o.ecusson(c, 50, 50, 170, club_data)
		o.texte(c, str(club_data.get("name", "")), Outils.ANTON, 60, Charte.CREME, 250, 80, 760)
		if not ligne.is_empty():
			o.texte(c, Outils.rang(ligne.get("rank", 0)) + " · " + str(ligne.get("points", 0)) + " pts", Outils.BARLOW, 32, Charte.GRIS_VERT, 252, 170, 760)
		var y := 260.0
		if not ligne.is_empty():
			tuiles(o, c, y, 1100, [[Outils.rang(ligne.get("rank", 0)), "Rang", Charte.CREME],
				["%d-%d-%d" % [Outils.ent(ligne.get("won", 0)), Outils.ent(ligne.get("drawn", 0)), Outils.ent(ligne.get("lost", 0))], "V-N-D", Charte.CREME],
				[Outils.signe(Outils.ent(ligne.get("diff", 0))), "Diff.", Charte.GAIN if Outils.ent(ligne.get("diff", 0)) >= 0 else Charte.PERTE],
				[str(ligne.get("bonus", 0)), "Bonus", Charte.CONFIANCE], [str(ligne.get("points", 0)), "Points", Charte.CREME]])
			y += 210.0
		var x := 60.0
		for m: Dictionary in matchs.slice(0, 6):
			_mini_match(o, c, x, y, m)
			x += 166.0
	v.ouvrir_fenetre("Club", 1100, h, construire)

static func _mini_match(o: Outils, c: Control, x: float, y: float, m: Dictionary) -> void:
	var score: Array = m.get("score", [0, 0])
	var res := str(m.get("result", "V" if bool(m.get("won", false)) else "D"))
	var teinte := Charte.GAIN if res == "V" else (Charte.GRIS_VERT if res == "N" else Charte.PERTE)
	o.aplat(c, x, y, 150, 120, Charte.PANNEAU_2, 12, true)
	var titre := ("J%d" % int(m.round)) if m.has("round") else str(m.get("label", ""))
	o.texte(c, titre, Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, x + 8, y + 10, 134, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(c, "%d-%d" % [int(score[0]), int(score[1])], Outils.ANTON, 40, teinte, x + 8, y + 40, 134, HORIZONTAL_ALIGNMENT_CENTER)
	o.icone(c, "maison" if bool(m.get("home", false)) else "bus", x + 63, y + 92, 24, Charte.GRIS_VERT)

## Joueur : portrait, poste, âge, et ses chiffres de la saison connus.
static func joueur(v: Control, j: Dictionary) -> void:
	if j.is_empty(): return
	var o: Outils = v.o
	var liste: Array = []
	# Matchs toujours avec leur périmètre, les deux quand les deux sont connus (championnat, toutes compétitions).
	for m: Array in Outils.matchs_connus(j): liste.append([str(m[0]), Outils.legende_matchs(str(m[1])), Charte.CREME])
	if Outils.a(j, "moyenne") or Outils.a(j, "noteMatch"):
		var n := Outils.nb(j.get("moyenne", j.get("noteMatch")))
		liste.append([Outils.virgule(n), "Moyenne", Charte.couleur_note(n)])
	elif j.has("moyenne"): liste.append(["–", "Moyenne", Charte.GRIS_VERT])
	if Outils.a(j, "essais"): liste.append([str(Outils.ent(j.essais)), "Essais", Charte.REPOS])
	if Outils.a(j, "points"): liste.append([str(Outils.ent(j.points)), "Points", Charte.ATTRIBUT_55])
	if Outils.a(j, "count"): liste.append([str(Outils.ent(j.count)), "Blessures", Charte.PERTE])
	if Outils.a(j, "weeks"): liste.append([str(Outils.ent(j.weeks)), "Semaines", Charte.PERTE])
	if Outils.a(j, "ratingStart") and Outils.a(j, "rating"):
		# Lettres du staff (début → fin) et sens d'après les crans de lettre, jamais un chiffre d'estimation.
		var lt := Outils.lettres_saison(j)
		var sens := Outils.fleche_crans(j)
		var texte_lettres := "%s → %s" % [Outils.Notation.texte_lettre(int(lt.debut)), Outils.Notation.texte_lettre(int(lt.fin))] if int(lt.debut) >= 0 and int(lt.fin) >= 0 else "—"
		liste.append([texte_lettres, "Note stable" if sens == "=" else "Note " + sens, Charte.PERTE if sens == "▼" else Charte.GAIN])
	elif Outils.a(j, "rating"): liste.append([Outils.Notation.texte_lettre(int(Outils.lettres_saison(j).fin)), "Note", Charte.CREME])
	var w := clampf(160.0 + liste.size() * 250.0, 1000.0, 1700.0)
	var construire := func(c: Control) -> void:
		o.portrait(c, 56, 56, 190, j, Charte.CREME, 4)
		o.texte(c, Outils.nom_famille(str(j.get("name", ""))), Outils.ANTON, 70, Charte.CREME, 290, 66, w - 380)
		var detail: Array = []
		var prenom := Outils.prenom(str(j.get("name", "")))
		if not prenom.is_empty(): detail.append(prenom)
		if not str(j.get("poste", j.get("pos", ""))).is_empty(): detail.append(str(j.get("poste", j.get("pos", ""))))
		if Outils.a(j, "age"): detail.append("%d ans" % Outils.ent(j.age))
		o.texte(c, " · ".join(detail), Outils.BARLOW, 32, Charte.GRIS_VERT, 292, 170, w - 380)
		if j.get("club") is Dictionary:
			o.ecusson(c, 292, 222, 34, j.club)
			o.texte(c, str(j.club.get("name", "")), Outils.BARLOW, 28, Charte.CREME, 336, 222, w - 430)
		tuiles(o, c, 300, w, liste)
	v.ouvrir_fenetre("Joueur", w, 520 if not liste.is_empty() else 320, construire)

## Liste complète de joueurs (portrait, nom, poste, matchs, moyenne), en colonnes : fenêtre visuelle, sans texte explicatif.
static func liste_joueurs(v: Control, nom: String, titre: String, joueurs: Array, teinte: Color) -> void:
	var o: Outils = v.o
	var n := joueurs.size()
	if n == 0: return
	var colonnes := maxi(1, ceili(n / 10.0))
	var lignes := ceili(float(n) / colonnes)
	var lh := 96.0
	var deux := joueurs.any(func(j: Variant) -> bool: return j is Dictionary and Outils.matchs_connus(j).size() > 1)
	var cw := 940.0 if deux else 800.0
	var li := cw - 20.0
	var w := 100.0 + colonnes * cw
	var h := 190.0 + lignes * lh
	var construire := func(c: Control) -> void:
		o.texte(c, titre, Outils.ANTON, 46, Charte.CREME, 50, 40, w - 340)
		o.etiquette(c, w - 90, 52, "%d" % n, teinte, 24, "gens", 44, true, Outils.BARLOW)
		for i in n:
			var j: Variant = joueurs[i]
			if not j is Dictionary: continue
			var jj: Dictionary = j
			var x := 50.0 + floori(float(i) / lignes) * cw
			var y := 150.0 + (i % lignes) * lh
			var z := o.zone(c, x, y, li, lh - 6.0, func() -> void: joueur(v, jj), "RecapListe_" + str(jj.get("id", "")), 8)
			o.aplat(z, 0, 0, li, lh - 6.0, Charte.PANNEAU_2, 8, true)
			o.portrait(z, 10, 9, 66, jj)
			o.texte(z, str(jj.get("name", "")), Outils.BARLOW, 26, Charte.CREME, 92, 12, (li - 560) if deux else (li - 430))
			var detail: Array = []
			if not str(jj.get("pos", "")).is_empty(): detail.append(str(jj.pos))
			if Outils.a(jj, "age"): detail.append("%d ans" % Outils.ent(jj.age))
			o.texte(z, " · ".join(detail), Outils.DM, 21, Charte.GRIS_VERT, 92, 50, (li - 560) if deux else (li - 430))
			if jj.has("ratingStart") and jj.has("rating") and not jj.has("matchs"):
				# Progression (pas de matchs ici) : lettre de début → lettre de fin et sens.
				var lt := Outils.lettres_saison(jj)
				var sens := Outils.fleche_crans(jj)
				var tc := Charte.PERTE if sens == "▼" else (Charte.GAIN if sens == "▲" else Charte.GRIS_VERT)
				o.texte(z, "%s → %s" % [Outils.Notation.texte_lettre(int(lt.debut)), Outils.Notation.texte_lettre(int(lt.fin))], Outils.BARLOW, 26, Charte.CREME, li - 330, 28, 200, HORIZONTAL_ALIGNMENT_RIGHT)
				o.pilule(z, li - 110, 22, sens, Color(tc, 0.2), tc, 22, "", 40, true, Outils.BARLOW)
			else:
				var mc := Outils.matchs_connus(jj)
				var m_txt := " · ".join(mc.map(func(m: Array) -> String: return Outils.matchs(m[0], str(m[1]), true))) if not mc.is_empty() else Outils.matchs(0, "tout", true)
				o.texte(z, m_txt, Outils.BARLOW, 22, Charte.CREME, (li - 460) if deux else (li - 330), 30, (340.0 if deux else 210.0), HORIZONTAL_ALIGNMENT_RIGHT)
				o.note_match(z, li - 110, 20, jj.get("moyenne"), 90, 42, 26)
	v.ouvrir_fenetre(nom, w, h, construire)

## Note-lettre d'une matière : la lettre en grand, la mention, le staff, et la place sur le barème.
static func note(v: Control, cle: String) -> void:
	var o: Outils = v.o
	var notes: Dictionary = v.recap.get("grades", {}) if v.recap.get("grades") is Dictionary else {}
	var mentions: Dictionary = v.recap.get("mentions", {}) if v.recap.get("mentions") is Dictionary else {}
	var n := str(notes.get(cle, ""))
	if n.is_empty(): return
	var titre := "MENTION GÉNÉRALE" if cle == "gen" else str(LIBELLES.get(cle, cle)).to_upper()
	var construire := func(c: Control) -> void:
		o.lettre(c, 170, 190, 220, n, true)
		o.texte(c, titre, Outils.ANTON, 50, Charte.CREME, 330, 90, 380)
		o.texte(c, str(mentions.get(cle, "")).to_upper(), Outils.ANTON, 50, Outils.couleur_lettre(n), 330, 160, 380)
		if cle != "gen": v.carte_signature(c, 760, 100, 420, 200 if o.k < 0.6 else 150, cle)
		var y := 400.0
		if cle == "gen":
			var x := 120.0
			for m: String in ["res", "jou", "rel", "fin", "sup", "con"]:
				if not notes.has(m): continue
				o.lettre(c, x + 40, y + 20, 74, str(notes[m]))
				o.texte(c, str(LIBELLES[m]).to_upper(), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, x - 30, y + 66, 140, HORIZONTAL_ALIGNMENT_CENTER)
				x += 175.0
		else:
			var x := 95.0
			for b: String in BAREME:
				var actif := b == n
				var d := 92.0 if actif else 66.0
				o.lettre(c, x + 46, y + 40, d, b, actif, Color.TRANSPARENT if actif else Charte.PANNEAU_3)
				x += 106.0
	v.ouvrir_fenetre("Note_" + cle, 1240, 560, construire)

## Journée ou match de phase finale : écussons, score, lieu, place après la journée.
static func match(v: Control, m: Dictionary) -> void:
	var o: Outils = v.o
	var score: Array = m.get("score", [0, 0])
	var res := str(m.get("result", "V" if bool(m.get("won", false)) else "D"))
	var teinte := Charte.GAIN if res == "V" else (Charte.GRIS_VERT if res == "N" else Charte.PERTE)
	var titre := ("JOURNÉE %d" % int(m.round)) if m.has("round") else str(m.get("label", "")).to_upper()
	var nous: Dictionary = v.recap.get("club", {}) if v.recap.get("club") is Dictionary else {}
	var eux: Dictionary = m.get("opponent", {}) if m.get("opponent") is Dictionary else {}
	var dom := bool(m.get("home", false))
	var construire := func(c: Control) -> void:
		o.texte(c, titre, Outils.BARLOW_GRAS, 30, Charte.GRIS_VERT, 60, 44, 900, HORIZONTAL_ALIGNMENT_CENTER, 6)
		o.ecusson(c, 90, 140, 150, nous if dom else eux)
		o.ecusson(c, 860, 140, 150, eux if dom else nous)
		var gauche := int(score[0]) if dom else int(score[1])
		var droite := int(score[1]) if dom else int(score[0])
		o.texte(c, "%d - %d" % [gauche, droite], Outils.ANTON, 130, teinte, 270, 120, 560, HORIZONTAL_ALIGNMENT_CENTER)
		var bas: Array = [str(eux.get("name", ""))]
		bas.append("Neutre" if bool(m.get("neutral", false)) else ("Domicile" if dom else "Extérieur"))
		if m.has("rank"): bas.append(Outils.rang(m.rank) + " après la journée")
		o.texte(c, " · ".join(bas), Outils.BARLOW, 30, Charte.CREME, 60, 340, 980, HORIZONTAL_ALIGNMENT_CENTER)
		var mot_res: String = {"V":"Victoire", "N":"Nul", "D":"Défaite"}.get(res, res)
		o.etiquette(c, 550 - (o.largeur(mot_res, Outils.BARLOW, 26) + 40.0) * 0.5, 410, mot_res, teinte, 26, "", 50, false, Outils.BARLOW)
	v.ouvrir_fenetre("Match", 1100, 520, construire)

## Phases finales : les affiches (écussons, score, lieu), une carte par match, et le bilan.
static func phases(v: Control) -> void:
	var o: Outils = v.o
	var ko: Array = v.recap.get("knockouts", []) if v.recap.get("knockouts") is Array else []
	if ko.is_empty(): return
	var nous: Dictionary = v.recap.get("club", {}) if v.recap.get("club") is Dictionary else {}
	var n := ko.size()
	var cw := 330.0
	var w := maxf(900.0, 100.0 + n * cw + (n - 1) * 20.0)
	var construire := func(c: Control) -> void:
		o.texte(c, "PHASES FINALES", Outils.ANTON, 46, Charte.CREME, 50, 40, w - 140)
		var x := (w - (n * cw + (n - 1) * 20.0)) * 0.5
		for k: Variant in ko:
			if not k is Dictionary: continue
			var m: Dictionary = k
			var s: Array = m.get("score", [0, 0])
			var teinte := Outils.LETTRE_A if bool(m.get("won", false)) else (Charte.CREME if int(s[0]) == int(s[1]) else Charte.PERTE)
			var z := o.zone(c, x, 140, cw, 300, func() -> void: load("res://ui/contextual/recap_saison_fenetres.gd").match(v, m), "RecapAffiche_" + str(m.get("phase", "")))
			o.aplat(z, 0, 0, cw, 300, Charte.PANNEAU_2, 12, true)
			o.texte(z, str(m.get("label", "")).to_upper(), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 10, 18, cw - 20, HORIZONTAL_ALIGNMENT_CENTER, 1)
			o.ecusson(z, cw * 0.5 - 100, 60, 70, nous)
			o.texte(z, "VS", Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, cw * 0.5 - 30, 82, 60, HORIZONTAL_ALIGNMENT_CENTER)
			o.ecusson(z, cw * 0.5 + 30, 60, 70, m.get("opponent", {}) if m.get("opponent") is Dictionary else {})
			o.texte(z, "%d - %d" % [int(s[0]), int(s[1])], Outils.ANTON, 70, teinte, 10, 140, cw - 20, HORIZONTAL_ALIGNMENT_CENTER)
			var lieu := "Neutre" if bool(m.get("neutral", false)) else ("Domicile" if bool(m.get("home", false)) else "Extérieur")
			o.texte(z, lieu, Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 10, 250, cw - 20, HORIZONTAL_ALIGNMENT_CENTER)
			x += cw + 20.0
	v.ouvrir_fenetre("Phases", w, 500, construire)

## Quelques journées (meilleure place, série) : une carte par match (journée, score, lieu), un clic ouvre le match.
static func journees(v: Control, titre: String, tours: Array) -> void:
	var o: Outils = v.o
	var liste: Array = tours.filter(func(t: Variant) -> bool: return t is Dictionary)
	if liste.is_empty(): return
	var n := mini(liste.size(), 12)
	var w := maxf(800.0, 120.0 + n * 166.0)
	var construire := func(c: Control) -> void:
		o.texte(c, titre, Outils.ANTON, 46, Charte.CREME, 50, 40, w - 140)
		var x := (w - (n * 166.0 - 16.0)) * 0.5
		for t: Dictionary in liste.slice(0, n):
			var z := o.zone(c, x, 140, 150, 120, func() -> void: load("res://ui/contextual/recap_saison_fenetres.gd").match(v, t), "RecapJourneeCarte_%d" % Outils.ent(t.get("round", 0)), 12)
			_mini_match(o, z, 0, 0, t)
			x += 166.0
	v.ouvrir_fenetre("Journees", w, 320, construire)
