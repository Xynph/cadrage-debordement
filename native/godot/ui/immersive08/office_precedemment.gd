extends "res://ui/immersive08/office_bureau_socle.gd"
## Ligne « Précédemment » du Bureau (décision de Léo, 14/12/2026, proposition A) : une seule ligne au-dessus de la rangée
## d'accès, affichée à la reprise d'une carrière, jamais bloquante. Dernier résultat (pastille V / N / D écrite en toutes
## lettres), adversaire et score, compétition, essais ; à droite « N courriers à traiter → » qui mène à la Réception.
## Le résultat vient du moteur (`model.precedemment`, native/engine/precedemment.cjs, lecture seule, lu sur le calendrier) ;
## le compte de courriers est celui du bloc Messages du Bureau (« N à répondre »). Le contenu est figé au premier dessin.
## Elle part dès que la partie avance (`surveiller`) ou au premier « Continuer » ; rien n'est écrit dans la carrière.
## Aucun doré plein : le doré de l'écran reste « Préparation » (ici seulement du texte doré sur voile sombre).

const META_ARMEE := "precedemment_arme"
const META_FIGE := "precedemment_fige"
const VOILE_N := Color("2d2a20")
const VOILE_D := Color("2d2321")
## Le texte posé sur sa ligne de base tombe ~3 px réels trop bas quand le corps est relevé au plancher de 12 px (petite
## fenêtre, mesuré en ligne) : remonté, seulement dans ce cas (unités).
const DECAL := 7.0
## Réservé aux essais de mise en page : impose le nombre de courriers (≥ 0) à la place du compte du Bureau.
static var n_force := -1

static func decal(u: float) -> float:
	return DECAL if C.px(u) < C.plancher else 0.0

## Arme la ligne (reprise d'une carrière ; `date` = jour de la carrière à la reprise) ou la retire.
static func armer(app: Control, actif: bool, date: String = "") -> void:
	if app.has_meta(META_FIGE): app.remove_meta(META_FIGE)
	if actif: app.set_meta(META_ARMEE, date)
	elif app.has_meta(META_ARMEE): app.remove_meta(META_ARMEE)

## Appelée à chaque réponse du moteur : la ligne part dès que la partie avance (jour qui change, match en cours ou
## nouveau résultat), quelle que soit la commande (Continuer, jour suivant, jouer le match…).
static func surveiller(app: Control) -> void:
	if not app.has_meta(META_ARMEE): return
	var meta: Variant = app.model.get("meta")
	var date := str(meta.get("calendarToday", "")) if meta is Dictionary else ""
	var p: Variant = app.model.get("precedemment")
	var signature := JSON.stringify(p.get("dernier")) if p is Dictionary else ""
	var fige: Variant = app.get_meta(META_FIGE) if app.has_meta(META_FIGE) else null
	var change_de_jour := not date.is_empty() and date != str(app.get_meta(META_ARMEE))
	var nouveau_resultat: bool = fige is Dictionary and str(fige.get("signature", "")) != signature
	if change_de_jour or nouveau_resultat or not app._live().is_empty(): armer(app, false)

## Contenu montré : dernier résultat du moteur (FIGÉ au premier dessin : « Précédemment » raconte ce qui s'est passé avant la
## reprise) et courriers à traiter, RECOMPTÉS à chaque dessin avec le bloc Messages du Bureau (« N à répondre » : une réponse
## en Réception baisse les deux ensemble, rien à 0). Vide = rien à montrer.
static func figer(app: Control, a_repondre: int) -> Dictionary:
	var fige: Dictionary = app.get_meta(META_FIGE) if app.has_meta(META_FIGE) else {}
	if fige.is_empty():
		var p: Variant = app.model.get("precedemment")
		if not p is Dictionary: return {}
		var dernier: Variant = p.get("dernier")
		fige = {"dernier": dernier if dernier is Dictionary else {}, "signature": JSON.stringify(dernier), "modeles": p.get("modeles", {}), "titre": str(p.get("titre", "")), "bouge": entrees_bouge(p.get("bouge"))}
		app.set_meta(META_FIGE, fige)
	var montre := fige.duplicate()
	var n := n_force if n_force >= 0 else maxi(0, a_repondre)
	montre["n"] = n
	if (montre.dernier as Dictionary).is_empty() and n <= 0 and (montre.get("bouge", []) as Array).is_empty(): return {}
	return montre

## Vrai si la ligne peut s'afficher : armée, carrière avec club (un sélectionneur sans club n'a pas de « club d'avant »).
static func visible(app: Control) -> bool:
	return app.has_meta(META_ARMEE) and app.model.get("precedemment") is Dictionary and not load("res://ui/international_view.gd").nation_only(app.model)

## Hauteur du ruban seul.
static func ruban_h() -> float:
	return atteinte(maxf(52.0, lh(22) + 20.0))

## Hauteur de la ligne « Ce qui a bougé » (sous le ruban).
static func bouge_h() -> float:
	return atteinte(maxf(46.0, lh(20) + 16.0))

## Hauteur de la carte : le ruban, plus la ligne « Ce qui a bougé » seulement s'il y a au moins une entrée (0 entrée : inchangée).
static func precedemment_h(p: Dictionary = {}) -> float:
	return ruban_h() + (bouge_h() if not entrees_bouge(p.get("bouge")).is_empty() else 0.0)

## Entrées de « Ce qui a bougé » lisibles ({genre, id, texte}), trois au plus, venues du moteur (model.precedemment.bouge).
static func entrees_bouge(brut: Variant) -> Array:
	var sortie: Array = []
	if not brut is Array: return sortie
	for e: Variant in brut:
		if not e is Dictionary: continue
		if str(e.get("texte", "")).strip_edges().is_empty() or str(e.get("id", "")).is_empty(): continue
		sortie.append(e)
		if sortie.size() >= 3: break
	return sortie

static func precedemment(page: Control, app: Control, r: Rect2, p: Dictionary) -> void:
	var card := Panel.new()
	card.name = "OfficePrecedemment"
	card.add_theme_stylebox_override("panel", Charte.style_panneau(PANNEAU_BUREAU, maxi(3, C.px(20)), 0))
	page.add_child(card)
	D.place(card, r)
	var w := r.size.x
	var rh := ruban_h()
	var cy := rh / 2.0
	var u := 22.0
	var base := cy - lh(u) / 2.0 + asc(u) - decal(u)
	var x := 28.0
	var titre := str(p.get("titre", "")).to_upper()
	_t(card, x, cy - lh(19) / 2.0 + asc(19) - decal(19), titre, 19, Charte.DORE, 800, lw(titre, 19, 800) + 2.0).name = "OfficePrecedemmentTitre"
	x += lw(titre, 19, 800) + 20.0
	# Droite d'abord : les courriers à traiter gardent leur place, le reste se serre ou s'efface devant eux.
	var droite := w - 20.0
	var n := int(p.get("n", 0))
	if n > 0:
		var modeles: Variant = p.get("modeles", {}).get("courrier", {})
		var gabarit := str(modeles.get("un" if n == 1 else "plusieurs", "")) if modeles is Dictionary else ""
		var libelle := gabarit.replace("{n}", str(n))
		if not libelle.is_empty():
			var texte := libelle + " →"
			var largeur := lw(texte, 20, 800) + 28.0
			var h := lh(20) + 10.0
			var fond := D.rect(card, Rect2(droite - largeur, cy - h / 2.0, largeur, h), Charte.VOILE_DORE, 999)
			fond.name = "OfficePrecedemmentCourriers"
			_t(card, droite - largeur / 2.0, cy - lh(20, 800) / 2.0 + asc(20, 800) - decal(20), texte, 20, Charte.DORE, 800, largeur - 8.0, HORIZONTAL_ALIGNMENT_CENTER)
			# Aucune bulle au survol (décision de Léo) : le nom accessible suffit.
			_ligne(card, Rect2(droite - largeur, 0, largeur, rh), func(): app._navigate("Réception"), "OfficePrecedemmentOuvrir", libelle).tooltip_text = ""
			droite -= largeur + 20.0
	# Dilemme en marge de revirement : la fenêtre se rouvre d'ici (rien n'oblige à y rester).
	var dilemme: Dictionary = load("res://ui/dilemme_fenetre.gd").attente(app.model)
	if not dilemme.is_empty() and str(dilemme.get("etat", "")) == "grace":
		var texte_d := "Marge · " + str(dilemme.get("titre", "")) + " →"
		var largeur_d := lw(texte_d, 20, 800) + 28.0
		var h_d := lh(20) + 10.0
		if x + largeur_d + 200.0 < droite:
			var fond_d := D.rect(card, Rect2(droite - largeur_d, cy - h_d / 2.0, largeur_d, h_d), Charte.VOILE_DORE, 999)
			fond_d.name = "OfficeDilemme"
			_t(card, droite - largeur_d / 2.0, cy - lh(20, 800) / 2.0 + asc(20, 800) - decal(20), texte_d, 20, Charte.DORE, 800, largeur_d - 8.0, HORIZONTAL_ALIGNMENT_CENTER)
			_ligne(card, Rect2(droite - largeur_d, 0, largeur_d, r.size.y), func(): load("res://ui/dilemme_fenetre.gd").ouvrir(app), "OfficeDilemmeOuvrir", texte_d).tooltip_text = ""
			droite -= largeur_d + 20.0
	var dernier: Variant = p.get("dernier")
	if dernier is Dictionary and not dernier.is_empty():
		var etat := str(dernier.get("issue", ""))
		var mot := str(dernier.get("resultat", ""))
		var fond_pastille := Charte.VOILE_VERT
		var couleur := Charte.GAIN
		if etat == "nul": fond_pastille = VOILE_N; couleur = Charte.INTENSIF
		elif etat == "defaite": fond_pastille = VOILE_D; couleur = Charte.PERTE
		var pw := lw(mot, 20, 800) + 28.0
		var ph := lh(20) + 10.0
		if x + pw < droite:
			var pastille := D.rect(card, Rect2(x, cy - ph / 2.0, pw, ph), fond_pastille, maxi(3, C.px(10)))
			pastille.name = "OfficePrecedemmentResultat"
			pastille.set_meta("issue", etat)
			_t(card, x + pw / 2.0, cy - lh(20, 800) / 2.0 + asc(20, 800) - decal(20), mot, 20, couleur, 800, pw, HORIZONTAL_ALIGNMENT_CENTER)
			x += pw + 18.0
		var principal := ("%s   %s" % [str(dernier.get("adversaire", "")), str(dernier.get("score", ""))]).strip_edges()
		# Une donnée absente (null) ne s'écrit jamais : ni « null » ni « <null> » à l'écran.
		var morceaux: Array = [[principal, Charte.IVOIRE, 800], [dernier.get("competition"), Charte.IVOIRE_2, 600], [dernier.get("essaisTexte"), Charte.IVOIRE_2, 600]]
		for i in morceaux.size():
			if morceaux[i][0] == null: continue
			var texte := str(morceaux[i][0])
			if texte.is_empty(): continue
			var lt := lw(texte, u, int(morceaux[i][2]))
			# Rien de coupé : un morceau qui ne tient plus s'efface (essais, puis compétition) ; le principal se rétrécit seulement s'il est seul.
			if x + lt > droite and i > 0: break
			var etiquette := _t(card, x, base, texte, u, morceaux[i][1], int(morceaux[i][2]), minf(lt, maxf(40.0, droite - x)) + 2.0)
			etiquette.name = "OfficePrecedemmentTexte%d" % i
			x += lt + 22.0
	_bouge(card, app, p, rh, w)

## « Ce qui a bougé » (choix de Léo, 19/12/2026, variante A) : ligne sous le ruban, un visage rond + ▲ / ▼ / ✚ + la phrase du
## moteur par joueur, un clic ouvre sa fiche. Aucune entrée : rien n'est dessiné. Une entrée qui ne tient plus s'efface (jamais coupée).
static func _bouge(card: Control, app: Control, p: Dictionary, rh: float, w: float) -> void:
	var entrees := entrees_bouge(p.get("bouge"))
	if entrees.is_empty(): return
	var hb := bouge_h()
	var cy := rh + hb / 2.0
	var filet := D.rect(card, Rect2(24, rh - 1.0, w - 48.0, 1), Charte.FILET)
	filet.name = "OfficeBougeFilet"
	var titre := "CE QUI A BOUGÉ"
	var u := 20.0
	_t(card, 28.0, cy - lh(17, 800) / 2.0 + asc(17, 800) - decal(17), titre, 17, Charte.IVOIRE_2, 800, lw(titre, 17, 800) + 2.0).name = "OfficeBougeTitre"
	var x := 28.0 + lw(titre, 17, 800) + 28.0
	var face := minf(30.0, hb - 10.0)
	var squad: Array = app.model.get("squad", []) if app.model.get("squad") is Array else []
	for i in entrees.size():
		var e: Dictionary = entrees[i]
		var genre := str(e.get("genre", ""))
		var ton := Charte.GAIN if genre == "progres" else Charte.PERTE
		var signe := "▲" if genre == "progres" else ("▼" if genre == "recul" else "✚")
		var texte := str(e.texte)
		var lt := lw(texte, u, 700)
		var largeur := face + 8.0 + lw(signe, u, 900) + 8.0 + lt
		if x + largeur > w - 24.0: break
		var joueur: Dictionary = {}
		for j: Variant in squad:
			if j is Dictionary and str(j.get("id", "")) == str(e.id): joueur = j; break
		var x0 := x
		var visage := _portrait_cercle(card, Rect2(x, cy - face / 2.0, face, face), joueur)
		visage.name = "OfficeBougeVisage%d" % i
		x += face + 8.0
		var s := _t(card, x, cy - lh(u, 900) / 2.0 + asc(u, 900) - decal(u), signe, u, ton, 900, lw(signe, u, 900) + 2.0)
		s.name = "OfficeBougeSigne%d" % i
		s.set_meta("genre", genre)
		x += lw(signe, u, 900) + 8.0
		var t := _t(card, x, cy - lh(u) / 2.0 + asc(u) - decal(u), texte, u, Charte.IVOIRE, 700, lt + 2.0)
		t.name = "OfficeBougeTexte%d" % i
		x += lt + 36.0
		var id := str(e.id)
		var lien := _ligne(card, Rect2(x0 - 4.0, rh, x - x0 - 28.0, hb), func(): ouvrir_joueur(app, id), "OfficeBougeLien%d" % i, texte)
		lien.tooltip_text = ""
		lien.set_meta("player_id", id)
