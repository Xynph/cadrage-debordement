extends RefCounted
## Fenêtre « Ton diplôme » (Carrière › Synthèse, clic sur la ligne DIPLÔME ; décision de Léo du 31/12/2026) : les quatre diplômes en
## échelle, puis le suivant à demander au président (prix payé par le club, durée, cours, chances), la formation en cours, ou « plus
## rien à passer ». Tout vient du moteur (`clubLife.diplomesManager`, native/engine/diplomes-manager.cjs) ; une seule commande,
## `diplome_demander`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Ferme = preload("res://ui/ferme.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const NOM := "DiplomeFenetre"
const COMMANDE := "diplome_demander"
## Fenêtre à rouvrir après la réponse du président (management_ui).
const ROUVRIR := "diplome_rouvrir"
const LARGEUR := 1240.0
## [valeur, nom] du moteur, dans l'ordre.
const NIVEAUX := [["initial", "Brevet fédéral"], ["confirme", "Diplôme national"], ["avance", "Diplôme supérieur"], ["elite", "Diplôme haut niveau"]]
const MOIS := ["janv.", "févr.", "mars", "avril", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

static func donnees(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife")
	var d: Variant = vie.get("diplomesManager") if vie is Dictionary else null
	return d if d is Dictionary else {}

static func nom(niveau: Variant) -> String:
	for n: Array in NIVEAUX:
		if n[0] == str(niveau): return n[1]
	return "—"

static func rang(niveau: Variant) -> int:
	for k in NIVEAUX.size():
		if NIVEAUX[k][0] == str(niveau): return k
	return -1

static func jour(date: String) -> String:
	var p := date.split("-")
	if p.size() != 3: return date
	return "%s %s %s" % ["1er" if int(p[2]) == 1 else str(int(p[2])), MOIS[int(p[1]) - 1], p[0]]

static func _texte(parent: Control, x: float, y: float, texte: String, taille: int, couleur: Color, largeur: float, id := "") -> Label:
	var l := D.text(parent, x, y, texte, taille, couleur, 600, largeur, HORIZONTAL_ALIGNMENT_LEFT, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not id.is_empty(): l.name = id
	return l

static func ouvrir(app: Control, page: Control) -> void:
	var d := donnees(app)
	if d.is_empty(): return
	var obtenus: Array = d.get("obtenus", [])
	var fond := Fenetre.ouvrir(page, NOM, "TON DIPLÔME", "star", LARGEUR, 560.0 + (46.0 if not obtenus.is_empty() else 0.0))
	_echelle(fond, d)
	if d.get("formation") is Dictionary: _en_cours(fond, d.formation)
	elif d.get("suivant") is Dictionary: _suivant(app, page, fond, d)
	else:
		var tete := _titre(fond, 250, "Le plus haut diplôme")
		tete.name = "DiplomeMaximum"
		_texte(fond, 32, 300, "Tu l’as. Il n’y a plus rien à passer.", 26, Charte.IVOIRE_2, LARGEUR - 64)
	if not obtenus.is_empty():
		var mots: Array[String] = []
		for o: Dictionary in obtenus: mots.append("%s, %s" % [str(o.nom), jour(str(o.date))])
		_texte(fond, 32, 576, "Passés en route : " + " · ".join(mots), 21, Charte.IVOIRE_3, LARGEUR - 64, "DiplomeObtenus")

static func _titre(fond: Control, y: float, texte: String) -> Label:
	var l := D.text(fond, 32, y, texte, 40, Charte.IVOIRE, 700, LARGEUR - 64)
	l.add_theme_font_override("font", Charte.TITRE_FICHE)
	return l

## Les quatre diplômes, du premier au dernier : passés, actuel, en cours, à venir.
static func _echelle(fond: Control, d: Dictionary) -> void:
	var ici := rang(d.get("niveau"))
	var cible := rang(d.formation.cible) if d.get("formation") is Dictionary else -1
	var l := (LARGEUR - 64 - 3 * 14) / 4.0
	for k in NIVEAUX.size():
		var couleur: Color = Charte.INTENSIF if k == ici else (Charte.GAIN if k < ici else (Charte.MORAL if k == cible else Charte.IVOIRE_3))
		var case := D.rect(fond, Rect2(32 + k * (l + 14), 92, l, 92), Charte.PANNEAU_2.lerp(couleur, .2) if k <= ici or k == cible else Charte.PANNEAU_2, 14)
		case.name = "DiplomeNiveau_" + str(NIVEAUX[k][0])
		var n := D.text(case, 16, 40, NIVEAUX[k][1], 25, Charte.IVOIRE if k <= ici or k == cible else Charte.IVOIRE_2, 700, l - 28)
		D.fit_title(n, l - 28, 34, 1, 20)
		_texte(case, 16, 74, "Ton diplôme" if k == ici else ("Acquis" if k < ici else ("En formation" if k == cible else "À passer")), 20, couleur, l - 28)

static func _pastilles(fond: Control, y: float, mots: Array) -> void:
	var x := 32.0
	for m: Array in mots:
		var p := R.pastille(fond, x, y, m[0], m[1], m[2], m[3], 22)
		x += p.size.x / C.density + 12.0

static func _suivant(app: Control, page: Control, fond: Control, d: Dictionary) -> void:
	var s: Dictionary = d.suivant
	_titre(fond, 250, "Le suivant : %s" % str(s.nom).to_lower())
	_pastilles(fond, 306, [[G.euros(int(s.cout)) + " payés par le club", Charte.INTENSIF, "money", "DiplomeCout"], ["%d semaines" % int(s.semaines), Charte.MORAL, "calendar", "DiplomeDuree"],
		["%d cours" % int(s.seances), Charte.REPOS, "clock", "DiplomeCours"], ["Examen : %d %%, puis rattrapage" % int(s.reussite), Charte.CONFIANCE, "check", "DiplomeExamen"]])
	_texte(fond, 32, 360, "Les semaines de cours, ton adjoint dirige l’entraînement et le groupe progresse un peu moins.", 22, Charte.IVOIRE_2, LARGEUR - 64)
	_texte(fond, 32, 394, "Ensuite, tes séances font progresser le groupe un peu plus : +%d %%." % int(s.progression), 22, Charte.IVOIRE_2, LARGEUR - 64)
	var bloque: Variant = d.get("bloque")
	var b := D.button(fond, Rect2(32, 430, 420, 62), "Demander au président", func():
		app.management_ui[ROUVRIR] = true
		Fenetre.fermer(page, NOM)
		app._command(COMMANDE, {"cible": str(s.cible), "confirmed": true}), true, "", false, Color("176e49"), "DiplomeDemander")
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if bloque != null: Ferme.si(b, true, "trop_tot" if d.get("refus") == null else "refus_club", str(bloque))
	var mot := str(bloque) if bloque != null else "Il accepte ou refuse, et te dit pourquoi."
	if d.get("refus") != null and bloque != null: mot = "Refusé : %s. %s" % [str(d.refus), str(bloque).trim_prefix("Le président a déjà répondu. ")]
	# Deux lignes au plus, centrées en hauteur sur le bouton.
	var l := _texte(fond, 476, 468, mot, 22, Charte.IVOIRE if bloque != null else Charte.IVOIRE_3, LARGEUR - 508, "DiplomeMot")
	D.fit_title(l, LARGEUR - 508, 66, 2, 20)
	l.position.y = C.px(461) - l.size.y / 2.0

static func _en_cours(fond: Control, f: Dictionary) -> void:
	var seances: Array = f.get("seances", [])
	var suivies := int(f.get("suivies", 0))
	_titre(fond, 250, "En formation : %s" % str(f.nom).to_lower())
	var mots: Array = [["Cours %d / %d" % [suivies, seances.size()], Charte.REPOS, "clock", "DiplomeCoursFaits"]]
	if suivies < seances.size(): mots.append(["Prochain cours : " + jour(str(seances[suivies])), Charte.MORAL, "calendar", "DiplomeProchain"])
	mots.append([("Rattrapage : " if bool(f.get("rattrapage", false)) else "Examen : ") + jour(str(f.fin)), Charte.INTENSIF, "flag", "DiplomeDateExamen"])
	_pastilles(fond, 306, mots)
	D.rect(fond, Rect2(32, 356, LARGEUR - 64, 12), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	if suivies > 0: D.rect(fond, Rect2(32, 356, (LARGEUR - 64) * suivies / maxf(1.0, seances.size()), 12), Charte.REPOS, Charte.RAYON_PILULE)
	_texte(fond, 32, 414, "Les semaines de cours, ton adjoint dirige l’entraînement et le groupe progresse un peu moins.", 22, Charte.IVOIRE_2, LARGEUR - 64)
