extends RefCounted
## Récap de saison : socle commun des sept écrans (lecture du récap, bilans, colonne de bulletin). Chaque écran est
## un fichier `recap_saison_ecran_*.gd` qui hérite de celui-ci ; `v` : la vue (recap_saison_view.gd) ; `p` : la page,
## en unités de la maquette (2560 × 1440).

const Charte = preload("res://ui/charte.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const Fenetres = preload("res://ui/contextual/recap_saison_fenetres.gd")
const Trace = preload("res://ui/contextual/recap_saison_trace.gd")

static func _d(r: Dictionary, cle: String) -> Dictionary:
	return r.get(cle, {}) if r.get(cle) is Dictionary else {}

static func _a(r: Dictionary, cle: String) -> Array:
	return r.get(cle, []) if r.get(cle) is Array else []

static func couleur_resultat(res: String) -> Color:
	return Charte.GAIN if res == "V" else (Charte.GRIS_VERT if res == "N" else Charte.PERTE)

## « 17-1-8 » en couleurs (V vert, N gris, D rouge) ; renvoie la largeur posée.
static func bilan(o: Outils, p: Control, x: float, y: float, v_: int, n_: int, d_: int, base: Font, taille: float) -> float:
	var x0 := x
	var morceaux := [[str(v_), Charte.GAIN], ["-", Charte.GRIS_VERT], [str(n_), Charte.GRIS_VERT], ["-", Charte.GRIS_VERT], [str(d_), Charte.PERTE]]
	for m: Array in morceaux:
		o.texte(p, str(m[0]), base, taille, m[1], x, y)
		x += o.largeur(str(m[0]), base, taille) + 2.0
	return x - x0

## Bilan toutes compétitions : saison régulière + phases finales.
static func total(r: Dictionary) -> Dictionary:
	var rec := _d(r, "record")
	var tout := _d(rec, "overall")
	if not tout.is_empty():
		var g := {}
		for k: String in ["won", "drawn", "lost", "pf", "pa", "tries", "homeMatches"]: g[k] = Outils.ent(tout.get(k, 0))
		g["played"] = g.won + g.drawn + g.lost
		return g
	var t := {"won":Outils.ent(rec.get("won", 0)), "drawn":Outils.ent(rec.get("drawn", 0)), "lost":Outils.ent(rec.get("lost", 0)), "pf":Outils.ent(rec.get("pf", 0)), "pa":Outils.ent(rec.get("pa", 0))}
	for k: Variant in _a(r, "knockouts"):
		if not k is Dictionary: continue
		var s: Array = k.get("score", [0, 0])
		t.pf += int(s[0])
		t.pa += int(s[1])
		if int(s[0]) == int(s[1]): t.drawn += 1
		elif bool(k.get("won", false)): t.won += 1
		else: t.lost += 1
	t["played"] = t.won + t.drawn + t.lost
	return t

static func _droite(v: Control, p: Control, cle: String, titre: String) -> Control:
	var d: Panel = v.o.aplat(p, 1408, 100, 1152, 1236, Charte.PANNEAU, 0, true)
	d.name = "RecapBulletin"
	v.bulletin(d, cle, titre)
	return d

static func _poste_age(j: Dictionary) -> String:
	var morceaux: Array = []
	if not str(j.get("pos", "")).is_empty(): morceaux.append(str(j.pos))
	if Outils.a(j, "age"): morceaux.append("%d ans" % Outils.ent(j.age))
	return " · ".join(morceaux)

static func _ids_xv(v: Control) -> Dictionary:
	var ids := {}
	for j: Variant in v.xv_joueurs():
		if j is Dictionary: ids[str(j.get("id", ""))] = true
	return ids

static func _titre_section(o: Outils, d: Control, y: float, txt: String) -> void:
	o.texte(d, txt, Outils.ANTON, 38, Charte.CREME, 44, y)
