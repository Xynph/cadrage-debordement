extends RefCounted
## Recruteurs des jeunes : choisir le bassin visé pour la prochaine génération (lot 2 des origines, 22/12/2026 ;
## moteur : native/engine/enfants-pays.cjs, lecture `clubLife.enfantsPays`, commande `bassin_recrutement {bassin}`).
## Centre › Générations : la ligne « Recruteurs · <choix> » du panneau de la génération (`tuile`) ouvre la petite fenêtre
## « Bassin visé » (`fenetre`), posée sous la barre d'onglets : le choix (nom, part des enfants du pays, prix par saison),
## d'où viendront les jeunes (barre des parts, lue dans `parts` : jamais recopiée ici), la trésorerie de fin de saison,
## puis « Tout le pays » et les bassins sur deux colonnes, chacun avec son prix (bassin du club, autres bassins du pays,
## bassins lointains après un filet). Un clic choisit, sans confirmation ; le survol repeint l'aperçu (aucune bulle).
## Carrière d'avant (`enfantsPays` nul) : `actif()` est faux et l'écran ne change pas. Essai : tests/godot-bassin-recrutement.*
const V = preload("res://ui/immersive08/centre_visuel.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")

const MARGE := 28.0                ## même retrait que le titre de la fenêtre ; les lignes (14 + 14) s'y alignent
const NOM_FENETRE := "BassinFenetre"
const C_VISE := Charte.MORAL
const C_CLUB := Charte.VERT_CLAIR
const C_RESTE := Charte.IVOIRE_3
const C_CHOIX := Charte.IVOIRE   ## repère du choix en cours (pas de doré : « Continuer » porte le seul aplat doré de l'écran)
const VOILE := .92               ## l'écran derrière s'efface franchement : ni texte coupé ni aplat de couleur autour
const H_TITRE := 74.0
const T_ETIQUETTE := 19          ## étiquettes en capitales, légende de la barre
const T_NOM := 20
const T_PRIX := 20
const RANGS := {"club": 0, "pays": 1, "lointain": 2}

# --- Données ---------------------------------------------------------------------------------------------------------

static func donnees(app: Control) -> Dictionary:
	var e: Variant = app.model.get("clubLife", {}).get("enfantsPays")
	if e is Dictionary and e.get("bassins") is Array and e.get("parts") is Dictionary and e.get("bassin") is String: return e
	return {}

static func actif(app: Control) -> bool: return not donnees(app).is_empty()

## Bassin visé pour la prochaine génération ; "" = tout le pays.
static func vise(d: Dictionary) -> String:
	var v: Variant = d.get("vise")
	return str(v) if v is String else ""

static func _bassin(d: Dictionary, id: String) -> Dictionary:
	for b: Dictionary in d.get("bassins", []):
		if str(b.id) == id: return b
	return {}

static func nom(d: Dictionary, id: String) -> String:
	return "Tout le pays" if id.is_empty() else str(_bassin(d, id).get("nom", id))

## Bassins dans l'ordre de l'écran : celui du club, les autres bassins du pays, puis les lointains (les plus chers).
static func ordre(d: Dictionary) -> Array:
	var o: Array = []
	for rang in 3: o.append_array((d.bassins as Array).filter(func(b: Dictionary): return int(RANGS.get(str(b.get("palier", "pays")), 1)) == rang))
	return o

static func lointain(d: Dictionary, id: String) -> bool: return str(_bassin(d, id).get("palier", "")) == "lointain"

## Prix par saison du choix `id` (0 : tout le pays) : celui du choix gardé, sinon le prix annoncé du bassin.
static func prix(d: Dictionary, id: String) -> int:
	if id.is_empty(): return 0
	return int(d.get("coutVise", 0)) if id == vise(d) and int(d.get("coutVise", 0)) > 0 else int(_bassin(d, id).get("cout", 0))

static func prix_txt(d: Dictionary, id: String) -> String: return "Gratuit" if prix(d, id) == 0 else V.euros(prix(d, id))

## Parts des jeunes du pays pour le choix `id` : [[libellé, part, couleur]], parts nulles retirées.
static func segments(d: Dictionary, id: String) -> Array:
	var chez_nous := id.is_empty() or id == str(d.bassin)
	var p: Array = d.parts["pays" if id.is_empty() else ("club" if chez_nous else "autre")]
	var s: Array = []
	if chez_nous: s.append(["Notre bassin", int(p[0]) + int(p[1]), C_CLUB])
	else:
		s.append([nom(d, id), int(p[0]), C_VISE])
		s.append(["Notre bassin", int(p[1]), C_CLUB])
	s.append(["Reste du pays", int(p[2]), C_RESTE])
	return s.filter(func(e: Array): return int(e[1]) > 0)

## Part (en %) des jeunes du pays qui viendront du bassin du club : les « enfants du pays » attendus.
static func enfants(d: Dictionary, id: String) -> int:
	for e: Array in segments(d, id):
		if str(e[0]) == "Notre bassin": return int(e[1])
	return 0

## Trésorerie de fin de saison prévue [sans recruteurs, avec le choix `id`] ; vide si la prévision manque. `finPrevue` porte
## déjà la somme engagée du choix en cours (`finance.recruteursJeunes`, absente si rien n'est engagé). Le prix du choix `id`
## n'est retiré que si le moteur le dit (`compte`) : saison qui a déjà payé son bassin, le prochain prix tombe sur la
## saison suivante et rien n'est annoncé ici. Le montant « après » est donc le `finPrevue` que le moteur rendra après le clic.
static func fin(app: Control, d: Dictionary, id: String) -> Array:
	var s: Variant = app.model.get("clubLife", {}).get("clubStrategy", {})
	var f: Variant = s.get("finance", {}) if s is Dictionary else {}
	if not f is Dictionary or not (f.get("finPrevue") is float or f.get("finPrevue") is int): return []
	var engage := float(f.get("recruteursJeunes", 0.0)) if (f.get("recruteursJeunes") is float or f.get("recruteursJeunes") is int) else 0.0
	var libre := float(f.finPrevue) + engage
	var compte: bool = d.get("compte") if d.get("compte") is bool else (engage > 0.0 or vise(d).is_empty())
	return [libre, libre - (float(prix(d, id)) if compte else 0.0)]

static func argent(v: float) -> String:
	var signe := "−" if v < 0.0 else ""
	var x := absf(v)
	if x >= 1000000.0: return signe + ("%.2f" % (x / 1000000.0)).replace(".", ",") + " M€"
	return signe + str(int(round(x / 1000.0))) + " k€"

static func choisir(app: Control, id: String) -> void:
	if app.waiting: return
	app._command("bassin_recrutement", {"bassin": id if not id.is_empty() else null})

static func cle(id: String) -> String: return "pays" if id.is_empty() else id.get_slice(":", 1)

# --- Briques ---------------------------------------------------------------------------------------------------------

## Corps réel (unités) d'un texte de taille `s`, plancher de 12 px compris ; hauteur de sa ligne.
static func corps(s: float) -> float: return maxf(s, _plancher / C.density)
static func fh(s: float) -> float: return corps(s) * 1.25
static func large(t: String, taille: int, graisse: int = 700) -> float:
	var garde := C.plancher
	C.plancher = maxi(garde, _plancher)
	var l := R.largeur(t, taille, graisse) + 6.0
	C.plancher = garde
	return l

## Plancher des corps en pixels de la coque : 12 px RÉELS une fois la toile du Centre mise à l'échelle (0,975 en 1280 × 720).
static var _plancher := 12
static func regler(toile: Control) -> void:
	var e := toile.get_global_transform().get_scale().y if toile.is_inside_tree() else 1.0
	_plancher = maxi(12, ceili(12.0 / maxf(e, .5) - .001))

## Largeur (unités) que prendra `t` dans `place` (0 : sans limite).
static func tenu(t: String, taille: int, graisse: int, place: float) -> float:
	return large(t, taille, graisse) if place <= 0.0 else minf(large(t, taille, graisse), maxf(place, 0.0))

## Texte court sur une ligne, sans infobulle ; jamais coupé, sauf un nom de bassin plus long que sa `place` (unités), qui
## finit par des points de suspension à corps égal (jamais rétréci, jamais sur son voisin).
static func mot(parent: Node, x: float, base: float, t: String, taille: int, couleur: Color, graisse: int = 700, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, id: String = "", place: float = 0.0) -> Label:
	var garde := C.plancher
	C.plancher = maxi(garde, _plancher)
	var entier := large(t, taille, graisse)
	var l_mot := tenu(t, taille, graisse, place)
	var l := D.text(parent, x, base, t, taille, couleur, graisse, l_mot, align)
	C.plancher = garde
	l.tooltip_text = ""
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if l_mot >= entier: l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if not id.is_empty(): l.name = id
	return l

static func _survol(st: Dictionary, b: Control, id: String) -> void:
	var montrer := func(quoi: String):
		var h: Variant = st.get("apercu")
		if h is Control and is_instance_valid(h) and str((h as Control).get_meta("id", "")) != quoi: _peindre(st, h, quoi)
	b.mouse_entered.connect(func(): montrer.call(id))
	b.focus_entered.connect(func(): montrer.call(id))
	b.mouse_exited.connect(func(): montrer.call(vise(st.d)))
	b.focus_exited.connect(func(): montrer.call(vise(st.d)))

static func h_ligne() -> float: return maxf(C.reach(44.0), fh(T_NOM) + 10.0)

static func _prix_large(d: Dictionary) -> float:
	var l := large("Gratuit", T_PRIX)
	for b: Dictionary in d.bassins: l = maxf(l, large(prix_txt(d, str(b.id)), T_PRIX))
	return l

## Mesures de la fenêtre (unités) : la largeur suit les textes (le prix reste près du nom), jamais plus que la toile.
static func mesures(d: Dictionary) -> Dictionary:
	var lp := _prix_large(d)
	var colonne := 14.0 + large("Tout le pays", T_NOM) + 28.0 + lp + 14.0
	var long := ""
	for b: Dictionary in d.bassins:
		var t := str(b.nom)
		if large(t, 30, 800) > large(long, 30, 800): long = t
		colonne = maxf(colonne, 14.0 + large(t, T_NOM) + (12.0 + large("Notre bassin", T_ETIQUETTE) if str(b.id) == str(d.bassin) else 0.0) + 28.0 + lp + 14.0)
	var legende := 0.0
	for t: String in [long, "Notre bassin", "Reste du pays"]: legende += 20.0 + large(t, T_ETIQUETTE, 600) + 4.0 + large("100 %", T_ETIQUETTE, 800) + 22.0
	var l_enfants := maxf(large("ENFANTS DU PAYS", T_ETIQUETTE), large("100 %", 30, 800))
	var l_prix := maxf(large("PAR SAISON", T_ETIQUETTE), large(V.euros(999000), 26, 800))
	var tete := maxf(large("PROCHAINE GÉNÉRATION", T_ETIQUETTE), large(long, 30, 800)) + 40.0 + l_enfants + 48.0 + l_prix
	var w := minf(maxf(2.0 * colonne + 12.0 + 28.0, maxf(legende, tete) + 2.0 * MARGE), V.LARGEUR - 80.0)
	var rangs := ceili(((d.bassins as Array).size() + 1) / 2.0)
	var ha := 10.0 + fh(T_ETIQUETTE) + fh(30) + 8.0 + 14.0 + 10.0 + fh(T_ETIQUETTE) + 10.0 + 6.0 + fh(22) + 8.0
	var h_liste := fh(T_ETIQUETTE) + 4.0 + rangs * (h_ligne() + 4.0) + 10.0
	var x_enfants := w - MARGE - l_prix - 48.0
	return {"w": w, "wc": (w - 28.0 - 12.0) / 2.0, "lp": lp, "x_enfants": x_enfants, "l_tete": x_enfants - l_enfants - 40.0 - MARGE, "ha": ha, "h_liste": h_liste, "haut": H_TITRE + ha + 8.0 + h_liste + 14.0}

## Ligne d'un bassin (ou « Tout le pays », id "") : nom, « Notre bassin » sur celui du club (vert du segment de la barre),
## prix par saison ; un clic choisit. Le choix en cours : ligne sélectionnée de la charte (fond SELECTION, repère crème,
## nom en gras), sans doré.
static func ligne(st: Dictionary, parent: Control, zone: Rect2, id: String) -> Button:
	var d: Dictionary = st.d
	var app: Control = st.app
	var choisi := id == vise(d)
	var w := zone.size.x
	var h := zone.size.y
	var b := V.zone_cliquable(parent, zone, func(): choisir(app, id), "BassinChoix_" + cle(id), nom(d, id), 8)
	b.custom_minimum_size = Vector2.ZERO
	b.set_meta("choisi", choisi)
	if choisi:
		for etat: String in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(etat, V.plat(Charte.SELECTION, Color.TRANSPARENT, 0, 8))
		var repere := D.rect(b, Rect2(0, 5, 5, h - 10), C_CHOIX, 3)
		repere.name = "BassinRepere"
	var base := h / 2.0 + corps(T_NOM) * .36
	var graisse := 700 if choisi else 600
	var t := nom(d, id)
	var notre := id == str(d.bassin)
	var l_notre := 12.0 + large("Notre bassin", T_ETIQUETTE) if notre else 0.0
	var place := w - 14.0 - float(st.lp) - 20.0 - l_notre - 14.0
	var l_nom := tenu(t, T_NOM, graisse, maxf(place, 1.0))   # nom plus long que la colonne (autres pays) : coupé proprement
	mot(b, 14, base, t, T_NOM, Charte.IVOIRE, graisse, HORIZONTAL_ALIGNMENT_LEFT, "", maxf(place, 1.0))
	if notre: mot(b, 14.0 + l_nom + 12.0, base, "Notre bassin", T_ETIQUETTE, C_CLUB, 700, HORIZONTAL_ALIGNMENT_LEFT, "BassinNotre")
	mot(b, w - 14, base, prix_txt(d, id), T_PRIX, Charte.IVOIRE_2 if prix(d, id) == 0 else Charte.INTENSIF, 700, HORIZONTAL_ALIGNMENT_RIGHT, "BassinPrix")
	_survol(st, b, id)
	return b

## Liste des choix sur deux colonnes sous l'en-tête « Par saison » : « Tout le pays », le bassin du club, les autres
## bassins du pays, puis les bassins lointains après un filet.
static func liste(st: Dictionary, parent: Control, zone: Rect2) -> void:
	var d: Dictionary = st.d
	var ids: Array = [""]
	for b: Dictionary in ordre(d): ids.append(str(b.id))
	var h := h_ligne()
	var par_col := ceili(ids.size() / 2.0)
	var wc := float(st.wc)
	for col in 2:
		var x := zone.position.x + col * (wc + 12.0)
		var y := zone.position.y
		if col * par_col >= ids.size(): break
		mot(parent, x + wc - 14.0, y + fh(T_ETIQUETTE) * .76, "PAR SAISON", T_ETIQUETTE, Charte.IVOIRE_3, 700, HORIZONTAL_ALIGNMENT_RIGHT, "BassinEntete%d" % col)
		y += fh(T_ETIQUETTE) + 4.0
		for i in range(col * par_col, mini(ids.size(), (col + 1) * par_col)):
			var id: String = ids[i]
			if i > col * par_col and lointain(d, id) and not lointain(d, ids[i - 1]):
				D.line(parent, Vector2(x + 14.0, y + 3.0), Vector2(x + wc - 14.0, y + 3.0), Charte.FILET).name = "BassinSeparateur"
				y += 10.0
			ligne(st, parent, Rect2(x, y, wc, h), id)
			y += h + 4.0

## Aperçu d'un choix : prochaine génération, nom, part des enfants du pays, prix par saison, barre des parts, trésorerie
## de fin de saison. Repeint sur place au survol d'un autre choix (aucune bulle), puis revient au choix en cours.
static func apercu(st: Dictionary, parent: Control, zone: Rect2, id: String) -> Control:
	var h := Control.new()
	h.name = "BassinApercu"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	D.place(h, zone)
	st.apercu = h
	_peindre(st, h, id)
	return h

static func _peindre(st: Dictionary, h: Control, id: String) -> void:
	for enfant: Node in h.get_children():
		h.remove_child(enfant)
		enfant.queue_free()
	h.set_meta("id", id)
	var d: Dictionary = st.d
	var w := float(st.w)
	var x := MARGE
	var droite := w - MARGE
	var xe := float(st.x_enfants)
	var y := 10.0
	var base := y + fh(T_ETIQUETTE) * .76
	mot(h, x, base, "PROCHAINE GÉNÉRATION", T_ETIQUETTE, Charte.IVOIRE_3)
	mot(h, xe, base, "ENFANTS DU PAYS", T_ETIQUETTE, Charte.IVOIRE_3, 700, HORIZONTAL_ALIGNMENT_RIGHT)
	mot(h, droite, base, "PAR SAISON", T_ETIQUETTE, Charte.IVOIRE_3, 700, HORIZONTAL_ALIGNMENT_RIGHT)
	y += fh(T_ETIQUETTE)
	base = y + fh(30) * .76
	mot(h, x, base, nom(d, id), 30, Charte.IVOIRE, 800, HORIZONTAL_ALIGNMENT_LEFT, "BassinApercuNom", maxf(float(st.l_tete), 1.0))
	mot(h, xe, base, "%d %%" % enfants(d, id), 30, C_CLUB, 800, HORIZONTAL_ALIGNMENT_RIGHT, "BassinEnfants")
	mot(h, droite, base, prix_txt(d, id), 26, Charte.IVOIRE_2 if prix(d, id) == 0 else Charte.INTENSIF, 800, HORIZONTAL_ALIGNMENT_RIGHT, "BassinApercuPrix")
	y += fh(30) + 8.0
	var seg := segments(d, id)
	var dispo := w - 2.0 * MARGE - 4.0 * (seg.size() - 1)
	var cx := x
	for e: Array in seg:
		var sw := dispo * float(e[1]) / 100.0
		D.rect(h, Rect2(cx, y, sw, 14), e[2], 4).name = "BassinSegment"
		cx += sw + 4.0
	y += 14.0 + 10.0
	cx = x
	base = y + fh(T_ETIQUETTE) * .76
	# Légende : le nom du bassin visé (seul libellé de longueur libre) prend la place que lui laissent les autres.
	var reste := w - 2.0 * MARGE + 22.0
	for e: Array in seg: reste -= 20.0 + (large(str(e[0]), T_ETIQUETTE, 600) if e[2] != C_VISE else 0.0) + 4.0 + large("%d %%" % int(e[1]), T_ETIQUETTE, 800) + 22.0
	for i in seg.size():
		var e: Array = seg[i]
		var pct := "%d %%" % int(e[1])
		var l_nom := tenu(str(e[0]), T_ETIQUETTE, 600, maxf(reste, 1.0) if e[2] == C_VISE else 0.0)
		D.rect(h, Rect2(cx, y + fh(T_ETIQUETTE) / 2.0 - 6.0, 12, 12), e[2], Charte.RAYON_PILULE)
		mot(h, cx + 20.0, base, str(e[0]), T_ETIQUETTE, Charte.IVOIRE_2, 600, HORIZONTAL_ALIGNMENT_LEFT, "", l_nom)
		mot(h, cx + 20.0 + l_nom + 4.0, base, pct, T_ETIQUETTE, e[2], 800, HORIZONTAL_ALIGNMENT_LEFT, "BassinPart%d" % i)
		cx += 20.0 + l_nom + 4.0 + large(pct, T_ETIQUETTE, 800) + 22.0
	y += fh(T_ETIQUETTE) + 10.0
	D.line(h, Vector2(x, y), Vector2(droite, y), Charte.FILET)
	y += 6.0
	var f := fin(st.app, d, id)
	if f.is_empty(): return
	base = y + fh(22) * .76
	mot(h, x, base, "TRÉSORERIE FIN DE SAISON", T_ETIQUETTE, Charte.IVOIRE_3, 700, HORIZONTAL_ALIGNMENT_LEFT, "BassinFinEtiquette")
	var apres := argent(float(f[1]))
	var avant := argent(float(f[0]))
	mot(h, droite, base, apres, 22, Charte.IVOIRE, 800, HORIZONTAL_ALIGNMENT_RIGHT, "BassinFin")
	if avant != apres: mot(h, droite - large(apres, 22, 800) - 6.0, base, avant + "  →", T_PRIX, Charte.IVOIRE_3, 600, HORIZONTAL_ALIGNMENT_RIGHT, "BassinFinAvant")

# --- Générations : ligne « Recruteurs » et petite fenêtre ------------------------------------------------------------

static func hauteur_tuile() -> float: return C.reach(52.0) + 10.0

static func tuile(ctx: Dictionary, p: Control, zone: Rect2) -> void:
	regler(p)
	var d := donnees(ctx.app)
	var w := zone.size.x
	var h := zone.size.y
	var b := V.zone_cliquable(p, zone, func(): fenetre(ctx), "BassinOuvrir", "Recruteurs", 12)
	b.add_theme_stylebox_override("normal", V.plat(Charte.PANNEAU_2, Charte.FILET, 1, 12))
	V.icone(b, Rect2(20, h / 2.0 - 13, 26, 26), "search", Charte.IVOIRE_2)
	var base := h / 2.0 + corps(21) * .36
	var choix := nom(d, vise(d))
	var bord := w - 58.0
	# Le libellé reste ; un nom de bassin plus long que la place entre lui et la flèche (autres pays) finit par « … ».
	mot(b, 60, base, "Recruteurs", 21, Charte.IVOIRE_2, 600)
	mot(b, bord, base, choix, 21, Charte.IVOIRE, 700, HORIZONTAL_ALIGNMENT_RIGHT, "BassinTuileChoix", maxf(bord - 60.0 - large("Recruteurs", 21, 600) - 12.0, 1.0))
	V.icone(b, Rect2(w - 44, h / 2.0 - 12, 24, 24), "arrow", Charte.IVOIRE_2)

## Petite fenêtre « Bassin visé » (cadre commun fenetre_visuelle.gd : Échap, ✕ et clic à côté la ferment), centrée sur le
## contenu de l'onglet, sous la barre d'onglets ; voile renforcé et ✕ en contour neutre. `net` : rouverte après un choix,
## sans rejouer le fondu d'entrée, le focus sur le choix.
static func fenetre(ctx: Dictionary, net: bool = false) -> void:
	var d := donnees(ctx.app)
	if d.is_empty(): return
	var page: Control = ctx.page
	var state: Dictionary = ctx.state
	state.bassin_fenetre = true
	regler(page)
	var st := mesures(d)
	st.app = ctx.app
	st.d = d
	var w := float(st.w)
	var haut := float(st.haut)
	var fond := Fenetre.ouvrir(page, NOM_FENETRE, "BASSIN VISÉ", "", w, haut, func(): state.erase("bassin_fenetre"))
	D.place(fond, Rect2((V.LARGEUR - w) / 2.0, maxf(V.Y_CONTENU + 4.0, V.Y_CONTENU + (V.BAS - V.Y_CONTENU - haut) / 2.0), w, haut))
	(fond.get_node(NOM_FENETRE + "Titre") as Label).tooltip_text = ""   # ni bulle au survol
	var calque := fond.get_parent() as Control
	# L'écran quitté ou reconstruit sans la fenêtre (autre onglet) : elle ne se rouvrira pas au retour.
	var oublier := func():
		if not is_instance_valid(page) or not page.is_inside_tree() or page.find_child(NOM_FENETRE, true, false) == null: state.erase("bassin_fenetre")
	calque.tree_exiting.connect(func(): oublier.call_deferred())
	var voile := calque.get_node(NOM_FENETRE + "Voile") as Button
	for etat: String in ["normal", "hover", "pressed"]:
		var sombre := StyleBoxFlat.new()
		sombre.bg_color = Color(Charte.NUIT, VOILE)
		voile.add_theme_stylebox_override(etat, sombre)
	var croix := fond.get_node(NOM_FENETRE + "Fermer") as Button
	croix.flat = false
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		croix.add_theme_stylebox_override(etat, V.plat(Color(Charte.IVOIRE, .08 if etat in ["hover", "pressed"] else 0.0), Charte.IVOIRE if etat == "focus" else Charte.IVOIRE_3, 1, Charte.RAYON_PILULE))
	for etat: String in ["font_hover_color", "font_pressed_color", "font_focus_color"]: croix.add_theme_color_override(etat, Charte.IVOIRE)
	apercu(st, fond, Rect2(0, H_TITRE, w, float(st.ha)), vise(d))
	liste(st, fond, Rect2(14, H_TITRE + float(st.ha) + 8.0, w - 28.0, float(st.h_liste)))
	if net:
		preload("res://ui/fenetre_douce.gd").couper(calque)
		var choisie := fond.find_child("BassinChoix_" + cle(vise(d)), true, false) as Control
		(func(): if is_instance_valid(choisie) and choisie.is_inside_tree(): choisie.grab_focus()).call_deferred()

## Après un choix (l'écran est reconstruit), la fenêtre restée ouverte se rouvre sur le nouvel état.
static func rouvrir(ctx: Dictionary) -> void:
	if not bool(ctx.state.get("bassin_fenetre", false)) or not actif(ctx.app): return
	var page: Control = ctx.page
	(func(): if is_instance_valid(page) and page.is_inside_tree(): fenetre(ctx, true)).call_deferred()
