extends RefCounted
## Fenêtre d'un Espoir ouverte depuis Centre de formation › Parcours (choix de Léo n° 53, maquette B « Trois blocs ») :
## en-tête (visage, niveau, potentiel, condition), puis « Son plan » (minutes jouées, objectif, charge),
## « Son travail » (spécialisation, accompagnement, mentor), « Son avenir » (contrats posés sur trois saisons, stage
## U20, fidélisation) et « Lui parler » (entretien, ambition). Chaque clic passe par les commandes déjà enregistrées.
## Posée sur toute la coque (menu compris), en pixels de fenêtre : `g` est l'échelle de la maquette (1 à 1920 × 1080),
## relevée à 1280 × 720 pour garder des textes lisibles.
const V = preload("res://ui/immersive08/centre_visuel.gd")
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/carnet_skin.gd")
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const Ferme = preload("res://ui/ferme.gd")
const Choix = preload("res://ui/immersive08/centre_vrais_choix.gd")

const NOM := "CentreVisuelParcours"
const LARGEUR := 1420.0
const HAUTEUR := 710.0
const BLOC := 448.0
## Carrière à vrais choix : hauteur ajoutée pour les qualités visées, le coût du stage et le signe « convoité ».
const PLUS := 112.0

const PLAN := Charte.MORAL
const TRAVAIL := Charte.CONDITION
const AVENIR := Charte.DORE
const PARLER := Charte.CONFIANCE

## Pictogrammes de la maquette (tracés 24 × 24), absents de la banque commune.
const PICTOS := {
	"chemin": '<path d="M5 20c0-6 14-4 14-10S12 4 12 4"/><circle cx="12" cy="4" r="1.5"/><circle cx="5" cy="20" r="1.5"/>',
	"haltere": '<path d="M6 7v10M3 9v6M18 7v10M21 9v6M6 12h12"/>',
	"contrat": '<path d="M6 3h9l4 4v14H6z"/><path d="M14 3v5h5M9 13h7M9 17h5"/>',
	"chrono": '<circle cx="12" cy="13" r="8"/><path d="M12 9v4l3 2M10 2h4"/>',
	"etoile": '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>',
	"eclair": '<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>',
	"coeur": '<path d="M12 20s-7-4.5-7-10a4 4 0 017-2.6A4 4 0 0119 10c0 5.5-7 10-7 10z"/>',
	"ballon": '<ellipse cx="12" cy="12" rx="9" ry="5.5" transform="rotate(-35 12 12)"/><path d="M9 15l6-6M10 11l1 1M12 9l1 1M11 13l1 1"/>',
	"cerveau": '<path d="M9 4a3 3 0 00-3 3 3 3 0 00-2 5 3 3 0 002 5 3 3 0 006 1V5a3 3 0 00-3-1zM15 4a3 3 0 013 3 3 3 0 012 5 3 3 0 01-2 5 3 3 0 01-6 1"/>',
	"trophee": '<path d="M7 4h10v5a5 5 0 01-10 0zM7 6H4v2a3 3 0 003 3M17 6h3v2a3 3 0 01-3 3M12 14v4M8 20h8"/>',
	"avion": '<path d="M3 14l18-7-4 13-4-5-5 3 1-5z"/>',
	"croix": '<path d="M6 6l12 12M18 6L6 18"/>',
	"cadenas": '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 018 0v3"/>',
	"oeil": '<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
	"fatigue": '<rect x="3" y="8" width="16" height="9" rx="2"/><path d="M21 11v3M6 11v3"/>',
	"bulle": '<path d="M4 5h16v11H9l-5 4z"/>',
	"fiche": '<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M8 8h8M8 12h8M8 16h5"/>',
}

static var _pictos: Dictionary = {}

## Contour en tirets (les contrats pro, pas encore signés).
class Tirets extends Control:
	var teinte := Color.WHITE
	var rayon := 10.0
	func _draw() -> void:
		var r := Rect2(Vector2.ONE, size - Vector2(2, 2))
		var k := minf(rayon, r.size.y / 2.0)
		draw_dashed_line(Vector2(r.position.x + k, r.position.y), Vector2(r.end.x - k, r.position.y), teinte, 1.5, 5.0)
		draw_dashed_line(Vector2(r.position.x + k, r.end.y), Vector2(r.end.x - k, r.end.y), teinte, 1.5, 5.0)
		draw_dashed_line(Vector2(r.position.x, r.position.y + k), Vector2(r.position.x, r.end.y - k), teinte, 1.5, 5.0)
		draw_dashed_line(Vector2(r.end.x, r.position.y + k), Vector2(r.end.x, r.end.y - k), teinte, 1.5, 5.0)
		draw_arc(r.position + Vector2(k, k), k, PI, PI * 1.5, 8, teinte, 1.5, true)
		draw_arc(Vector2(r.end.x - k, r.position.y + k), k, PI * 1.5, TAU, 8, teinte, 1.5, true)
		draw_arc(r.end - Vector2(k, k), k, 0.0, PI * .5, 8, teinte, 1.5, true)
		draw_arc(Vector2(r.position.x + k, r.end.y - k), k, PI * .5, PI, 8, teinte, 1.5, true)

# --- Fenêtre --------------------------------------------------------------------------------------------------------

static func ouvrir(ctx: Dictionary, id: String) -> void:
	var data: Dictionary = ctx.data
	var p := V.joueur(data, id)
	if p.is_empty(): return
	var app: Control = ctx.app
	var hote: Control = app.root_content if is_instance_valid(app.root_content) else app
	ctx.state.fenetre = {"kind": "joueur", "id": id}
	var etat: Dictionary = ctx.state
	var arbre := app.get_tree()
	for ancienne: Node in arbre.root.find_children(NOM, "Control", true, false):
		ancienne.name = NOM + "Fermee"
		ancienne.remove_from_group(PetiteFenetre.GROUPE)
		ancienne.queue_free()
	var calque := Control.new()
	calque.name = NOM
	calque.z_index = 20
	calque.set_meta("immersive_style_applied", true)
	hote.add_child(calque)
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fermer := func():
		if is_instance_valid(calque): calque.queue_free()
		etat.erase("fenetre")
	PetiteFenetre.enregistrer(calque, fermer)
	var refermer := func(): PetiteFenetre.fermer_derniere(calque.get_tree())
	var voile := Button.new()
	voile.name = NOM + "Voile"
	voile.focus_mode = Control.FOCUS_NONE
	voile.set_meta("immersive_style_applied", true)
	for e: String in ["normal", "hover", "pressed"]: voile.add_theme_stylebox_override(e, V.plat(Color(0.016, 0.035, 0.039, .8), Color.TRANSPARENT, 0, 0))
	voile.pressed.connect(refermer)
	calque.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ecran := hote.size if hote.size.x > 100 else Vector2(app.get_window().size)
	var choix := Choix.donnees(data)
	var plus := 0.0 if choix.is_empty() else PLUS
	var g := minf(ecran.x / 1920.0, ecran.y / 1080.0)
	if g < .87: g = minf(.87, minf((ecran.x - 24.0) / LARGEUR, (ecran.y - 20.0) / (HAUTEUR + plus)))
	var f := {"ctx": ctx, "p": p, "id": id, "g": g, "actif": not bool(data.get("locked", false)), "choix": choix, "plus": plus}
	var fond := _surface(calque, Rect2(), Charte.NOIR_PANNEAU, Color(Charte.CREME, .12), 22.0 * g)
	fond.name = NOM + "Panneau"
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := fond.get_theme_stylebox("panel") as StyleBoxFlat
	style.shadow_color = Color(0, 0, 0, .65)
	style.shadow_size = int(30 * g)
	fond.size = (Vector2(LARGEUR, HAUTEUR + plus) * g).round()
	fond.position = ((ecran - fond.size) / 2.0).round()
	var croix := _entete(f, fond, refermer)
	_plan(f, _bloc(f, fond, 22.0, PLAN, "chemin", "Son plan"))
	_travail(f, _bloc(f, fond, 22.0 + BLOC + 16.0, TRAVAIL, "haltere", "Son travail"))
	_avenir(f, _bloc(f, fond, 22.0 + (BLOC + 16.0) * 2.0, AVENIR, "contrat", "Son avenir"))
	_parler(f, fond)
	croix.grab_focus.call_deferred()

static func _entete(f: Dictionary, fond: Control, refermer: Callable) -> Button:
	var g: float = f.g
	var p: Dictionary = f.p
	var visage := Rect2(26 * g, 17 * g, 88 * g, 88 * g)
	_visage(fond, visage, p, AVENIR)
	var nom := str(p.name).to_upper()
	var sous := "%s · %s ans" % [p.pos, G.n(p.age)]
	var l_nom := minf(520.0 * g, maxf(_mesure(nom, Charte.TITRE_EXTRA, _corps(f, 34)), _mesure(sous, Charte.TEXTE, _corps(f, 16))))
	var titre := _texte(f, fond, _r(f, 138, 32, 0, 36), nom, Charte.TITRE_EXTRA, 34, Charte.CREME, 0, l_nom + 1.0)
	titre.name = NOM + "Titre"
	_texte(f, fond, _r(f, 138, 68, 0, 22), sous, Charte.TEXTE, 16, Charte.GRIS_VERT, 0, l_nom + 1.0)
	var x := maxf(410.0, 138.0 + l_nom / g + 52.0)
	for note: Array in [["NIVEAU", "rating", V.niveau_txt(p)], ["POTENTIEL", "potential", V.potentiel_txt(p)]]:
		_texte(f, fond, _r(f, x - 20, 26, 90, 16), note[0], Charte.TITRE, 13, Charte.GRIS_VERT, 1)
		var lettre: Dictionary = Notation.lettre_champ(p, str(note[1]), K.owned(p, true))
		var i := int(lettre.haut) if int(lettre.bas) >= 0 else -1
		var large := maxf(46.0 * g, _mesure(str(note[2]), Charte.TITRE_EXTRA, _corps(f, 24)) + 14.0 * g)
		var badge := _surface(fond, Rect2((x + 25) * g - large / 2.0, 50 * g, large, 44 * g), Notation.couleur(i) if i >= 0 else Charte.PANNEAU_3, Color.TRANSPARENT, 9 * g)
		badge.name = NOM + "Note_" + str(note[1])
		_texte(f, badge, Rect2(Vector2.ZERO, badge.size), str(note[2]), Charte.TITRE_EXTRA, 24, Notation.couleur_texte(i) if i >= 0 else Charte.CREME, 1)
		x += 78.0
	_texte(f, fond, _r(f, x - 4, 26, 130, 16), "CONDITION", Charte.TITRE, 13, Charte.GRIS_VERT, 1)
	var cond := int(p.get("condition", 0))
	_texte(f, fond, _r(f, x - 4, 48, 130, 48), "%d %%" % cond, Charte.TITRE_EXTRA, 42, Charte.CONDITION if cond >= 85 else (Charte.INTENSIF if cond >= 60 else Charte.PERTE), 1)
	var id: String = f.id
	var ctx: Dictionary = f.ctx
	var fiche := _bouton(f, fond, _r(f, 1228, 40, 104, 42), NOM + "Fiche", "Fiche", false, true, func(): V.ouvrir_fiche(ctx, id), Color.TRANSPARENT, Color(Charte.CREME, .16), 999.0)
	_rangee_icone(f, fiche, "fiche", "Fiche", 17, Charte.CREME)
	var croix := _bouton(f, fond, _r(f, 1348, 38, 46, 46), NOM + "Fermer", "Fermer", false, true, refermer, Color.TRANSPARENT, Color(Charte.CREME, .16), 999.0)
	_picto(croix, Rect2((croix.size - Vector2(20, 20) * g) / 2.0, Vector2(20, 20) * g), "croix", Charte.CREME)
	_surface(fond, Rect2(0, 120 * g, fond.size.x, 1), Charte.FILET, Color.TRANSPARENT, 0.0)
	# Centre verrouillé (match en cours, saison finie) : dit une fois en tête, toutes les commandes sont grisées.
	if not f.actif: _raison(fond, 1212 * g, 40 * g, 42 * g, Ferme.periode(ctx.app), NOM + "Verrou", true)
	return croix

## Raison écrite une fois (cadenas + mot), calée à droite sur `droite` et centrée sur la bande `y`…`y + h` (pixels).
static func _raison(parent: Control, droite: float, y: float, h: float, cle: String, id: String, entete: bool = false) -> void:
	var r: Control = Ferme.entete(parent, Rect2(), cle, id) if entete else Ferme.etiquette(parent, Rect2(), cle, id)
	var mini := r.get_combined_minimum_size()
	r.size = mini
	r.position = Vector2(droite - mini.x, y + (h - mini.y) / 2.0).round()

static func _bloc(f: Dictionary, fond: Control, x: float, teinte: Color, picto: String, titre: String) -> Panel:
	var g: float = f.g
	var bloc := _surface(fond, _r(f, x, 137, BLOC, 477 + float(f.plus)), Charte.NOIR_PANNEAU.lerp(teinte, .06), Color(teinte, .3), 18 * g)
	bloc.name = NOM + "Bloc_" + titre.validate_node_name()
	_picto(bloc, _r(f, 16, 16, 24, 24), picto, teinte)
	_texte(f, bloc, _r(f, 50, 14, 380, 28), titre.to_upper(), Charte.TITRE_EXTRA, 24, teinte)
	return bloc

static func _legende(f: Dictionary, bloc: Control, y: float, texte: String) -> void:
	_texte(f, bloc, _r(f, 16, y, 300, 18), texte, Charte.TITRE_GRAS, 14, Charte.GRIS_VERT)

# --- Son plan -------------------------------------------------------------------------------------------------------

static func _plan(f: Dictionary, bloc: Control) -> void:
	var g: float = f.g
	var p: Dictionary = f.p
	var data: Dictionary = f.ctx.data
	var a: bool = f.actif
	_legende(f, bloc, 54, "MINUTES JOUÉES")
	var minutes := float(p.get("minutes", 0))
	var joues := V.mille(minutes)
	var l_joues := _mesure(joues, Charte.TITRE_EXTRA, _corps(f, 16))
	var compteur := _texte(f, bloc, Rect2(432 * g - l_joues, 53 * g, l_joues + 1, 20 * g), joues, Charte.TITRE_EXTRA, 16, Charte.CONDITION)
	compteur.name = NOM + "Minutes"
	_picto(bloc, Rect2(432 * g - l_joues - 22 * g, 54 * g, 17 * g, 17 * g), "ballon", Charte.CONDITION)
	_surface(bloc, _r(f, 16, 88, 416, 10), Color(Charte.CREME, .1), Color.TRANSPARENT, 5 * g)
	if minutes > 0: _surface(bloc, _r(f, 16, 88, maxf(10.0, 416.0 * clampf(minutes / 1440.0, 0, 1)), 10), TRAVAIL, Color.TRANSPARENT, 5 * g)
	_legende(f, bloc, 130, "OBJECTIF")
	_segments(f, bloc, 154, 48, "CVObjectif", PLAN, [["minutes", "Temps de jeu", ""], ["progression", "Progression", ""], ["regularite", "Régularité", ""]], V._entree(data.get("plans", []), f.id, "target"), a, _envoi(f, "academy_plan", "target"))
	_legende(f, bloc, 236, "CHARGE")
	var charge := _envoi(f, "academy_load", "load")
	var crans := [["allegee", "Allégée"], ["equilibree", "Équilibrée"], ["intensive", "Intensive"]]
	var plus: float = f.plus
	for i in 3:
		var valeur: String = crans[i][0]
		var choisi := str(p.get("load", "")) == valeur
		var b := _bouton(f, bloc, _r(f, 16 + i * 140.7, 260, 134.6, 172 + plus), "CVCharge_" + valeur, str(crans[i][1]), choisi, a, func(): charge.call(valeur), Color(PLAN, .14) if choisi else Color.TRANSPARENT, Color.TRANSPARENT, 12 * g, true)
		var hauteurs := [40.0, 70.0, 100.0]
		for j in 3:
			var h: float = hauteurs[j]
			_surface(b, Rect2(b.size.x / 2.0 + (j * 22 - 31) * g, (124 + plus - h) * g, 18 * g, h * g), PLAN if choisi and j <= i else Color(Charte.CREME, .26 if j <= i else .1), Color.TRANSPARENT, 3 * g)
		_texte(f, b, Rect2(0, (140 + plus) * g, b.size.x, 18 * g), str(crans[i][1]).to_upper(), Charte.TITRE_GRAS, 14, PLAN if choisi else Charte.GRIS_VERT, 1)

# --- Son travail ----------------------------------------------------------------------------------------------------

static func _travail(f: Dictionary, bloc: Control) -> void:
	var g: float = f.g
	var p: Dictionary = f.p
	var ctx: Dictionary = f.ctx
	var data: Dictionary = ctx.data
	var a: bool = f.actif
	var id: String = f.id
	_legende(f, bloc, 54, "SPÉCIALISATION")
	var specialites := [["puissance", "Puissance", "haltere"], ["vitesse", "Vitesse", "eclair"], ["endurance", "Endurance", "coeur"], ["technique", "Technique", "ballon"]]
	var prix := V.cout(ctx, "mentor", 8000)
	var libre: bool = a and not bool(data.get("weekMentored", false))
	if a and not libre: _raison(bloc, 432 * g, (148 if f.choix.is_empty() else 226) * g, 18 * g, "une_par_semaine", NOM + "AccompagnementFerme")
	var lignes := [["technique", "Technique", "ballon"], ["mental", "Mental", "cerveau"], ["physique", "Physique", "haltere"]]
	if not f.choix.is_empty():
		# Vrais choix : sous chaque choix, les qualités vers lesquelles il pousse la progression (liste du moteur).
		var visees := {}
		for d: Array in specialites: visees[d[0]] = Choix.qualites(data, "specialisation", str(d[0]))
		_segments(f, bloc, 76, 136, "CVSpecialisation", TRAVAIL, specialites, str(p.get("program", "")), a, _envoi(f, "academy_specialize", "kind"), visees)
		_legende(f, bloc, 226, "ACCOMPAGNEMENT")
		var large := (416.0 - 12.0) / 3.0
		for i in 3:
			var valeur: String = lignes[i][0]
			var b := _bouton(f, bloc, _r(f, 16 + i * (large + 6.0), 248, large, 170), "CVAccompagnement_" + valeur, "%s %s" % [lignes[i][1], V.euros(prix)], false, libre, func(): V.envoyer(ctx, "academy_mentor", {"playerId": id, "focus": valeur}, prix, "Accompagnement " + valeur), Color.TRANSPARENT, Color(TRAVAIL, .3), 12 * g)
			_picto(b, Rect2((b.size.x - 20 * g) / 2.0, 9 * g, 20 * g, 20 * g), str(lignes[i][2]), TRAVAIL if libre else Color(TRAVAIL, .4))
			_texte(f, b, Rect2(0, 31 * g, b.size.x, 18 * g), str(lignes[i][1]).to_upper(), Charte.TITRE_GRAS, 15, Charte.CREME if libre else Charte.IVOIRE_3, 1)
			_texte(f, b, Rect2(0, 50 * g, b.size.x, 18 * g), V.euros(prix), Charte.TITRE_EXTRA, 15, AVENIR if libre else Color(AVENIR, .45), 1)
			_qualites(f, b, 76, Choix.qualites(data, "accompagnement", valeur), Charte.IVOIRE_2 if libre else Charte.IVOIRE_3)
		_legende(f, bloc, 430, "MENTOR")
		_mentors(f, bloc, 452)
		return
	_segments(f, bloc, 76, 58, "CVSpecialisation", TRAVAIL, specialites, str(p.get("program", "")), a, _envoi(f, "academy_specialize", "kind"))
	_legende(f, bloc, 148, "ACCOMPAGNEMENT")
	for i in 3:
		var valeur: String = lignes[i][0]
		var b := _bouton(f, bloc, _r(f, 16, 170 + i * 50, 416, 44), "CVAccompagnement_" + valeur, "%s %s" % [lignes[i][1], V.euros(prix)], false, libre, func(): V.envoyer(ctx, "academy_mentor", {"playerId": id, "focus": valeur}, prix, "Accompagnement " + valeur), Color.TRANSPARENT, Color(TRAVAIL, .3), 12 * g)
		_picto(b, _r(f, 14, 13, 18, 18), str(lignes[i][2]), TRAVAIL if libre else Color(TRAVAIL, .4))
		_texte(f, b, _r(f, 42, 0, 220, 44), str(lignes[i][1]).to_upper(), Charte.TITRE_GRAS, 16, Charte.CREME if libre else Charte.IVOIRE_3)
		_texte(f, b, _r(f, 262, 0, 140, 44), V.euros(prix), Charte.TITRE_EXTRA, 16, AVENIR if libre else Color(AVENIR, .45), 2)
	_legende(f, bloc, 326, "MENTOR")
	_mentors(f, bloc)

## Mentors possibles : les professionnels du même poste (23 ans et plus), quatre au plus, le choisi en aplat.
static func _mentors(f: Dictionary, bloc: Control, haut: float = 348.0) -> void:
	var g: float = f.g
	var p: Dictionary = f.p
	var ctx: Dictionary = f.ctx
	var id: String = f.id
	var seniors: Array = ctx.data.get("seniors", []).filter(func(s: Dictionary): return s.pos == p.pos and int(s.age) >= 23)
	var actuel := str(p.get("mentor", ""))
	for i in range(4, seniors.size()):
		if str(seniors[i].id) == actuel:
			seniors.push_front(seniors.pop_at(i))
			break
	seniors = seniors.slice(0, 4)
	if seniors.is_empty():
		var vide := _surface(bloc, _r(f, 16, haut, 416, 56), Color(TRAVAIL, .06), Color.TRANSPARENT, 14 * g)
		_texte(f, vide, Rect2(Vector2.ZERO, vide.size), "—", Charte.TITRE_EXTRA, 20, Charte.IVOIRE_3, 1)
		return
	var grille := seniors.size() > 2
	for i in seniors.size():
		var s: Dictionary = seniors[i]
		var sid := str(s.id)
		var choisi := actuel == sid
		var zone := Rect2(16 + (i % 2) * 211, haut + (i / 2) * 62, 205, 56) if grille else Rect2(16, haut + i * 62, 416, 56)
		var b := _bouton(f, bloc, _r(f, zone.position.x, zone.position.y, zone.size.x, zone.size.y), "CVMentor_" + sid.validate_node_name(), str(s.name), choisi, f.actif, func(): V.envoyer(ctx, "academy_pair", {"playerId": id, "seniorId": sid}), Color(TRAVAIL, .18 if choisi else .07), TRAVAIL if choisi else Color.TRANSPARENT, 14 * g)
		var cote := (34.0 if grille else 44.0) * g
		_visage(b, Rect2(10 * g, (b.size.y - cote) / 2.0, cote, cote), s, TRAVAIL)
		var mots := str(s.name).split(" ", false)
		var court := str(s.name) if mots.size() < 2 else "%s. %s" % [mots[0].left(1), " ".join(mots.slice(1))]
		var x := 10 * g + cote + 10 * g
		var lettre: Dictionary = Notation.lettre_champ(s, "rating", K.owned(s, true))
		var rang := int(lettre.haut) if int(lettre.bas) >= 0 else -1
		var note := V.niveau_txt(s)
		var l_note := maxf(28.0 * g, _mesure(note, Charte.TITRE_EXTRA, _corps(f, 16)) + 10.0 * g)
		var badge := _surface(b, Rect2(b.size.x - l_note - 10 * g, (b.size.y - 28 * g) / 2.0, l_note, 28 * g), Notation.couleur(rang) if rang >= 0 else Charte.PANNEAU_3, Color.TRANSPARENT, 6 * g)
		_texte(f, badge, Rect2(Vector2.ZERO, badge.size), note, Charte.TITRE_EXTRA, 16, Notation.couleur_texte(rang) if rang >= 0 else Charte.CREME, 1)
		var reste := badge.position.x - x - 6 * g
		_texte(f, b, Rect2(x, 7 * g, reste, 22 * g), court, Charte.TITRE_EXTRA, 18, Charte.CREME)
		_texte(f, b, Rect2(x, 30 * g, reste, 18 * g), "%s ans" % G.n(s.age) if grille else "%s · %s ans" % [s.pos, G.n(s.age)], Charte.TEXTE, 13, Charte.GRIS_VERT)

# --- Son avenir -----------------------------------------------------------------------------------------------------

static func _avenir(f: Dictionary, bloc: Control) -> void:
	var g: float = f.g
	var p: Dictionary = f.p
	var ctx: Dictionary = f.ctx
	var data: Dictionary = ctx.data
	var a: bool = f.actif
	var id: String = f.id
	var saison := int(data.get("context", {}).get("season", 1))
	for i in 3:
		var annees := SeasonLabel.label(saison + i)
		if annees.length() == 9: annees = annees.left(5) + annees.right(2)
		_texte(f, bloc, _r(f, 16 + i * 140, 52, 136, 16), annees, Charte.TITRE_GRAS, 13, Charte.IVOIRE_3, 1)
	# À 15 ans (moteur : sansContrat) : barres grisées, sans montant.
	var sans: bool = p.get("sansContrat", false)
	_legende(f, bloc, 78, "CONTRAT ESPOIR · À 16 ANS" if sans else "CONTRAT ESPOIR")
	var signe: Dictionary = {}
	for e: Dictionary in data.get("engagements", []):
		if str(e.get("id", "")) == id: signe = e
	var couvert := int(signe.get("expires", saison - 1)) - saison + 1
	for an in [1, 2, 3]:
		var frais := int(p.contractFees[an - 1]) if p.get("contractFees") is Array and p.contractFees.size() >= an else 0
		var en_cours: bool = couvert == an
		# Engagement en cours : « Signé », jamais une somme qui se lirait comme le prix de la durée restante.
		var montant := "SIGNÉ" if en_cours else "" if sans else V.euros(frais)
		var zone := _r(f, 16, 100 + (an - 1) * 40, 136.0 + (an - 1) * 140.0, 36)
		# Une durée déjà couverte par l'engagement en cours ne se signe plus (le moteur la refuse).
		var libre: bool = a and not sans and an > couvert
		var b := _bouton(f, bloc, zone, "CVEngagement_%d" % an, "Contrat Espoir %d an%s %s" % [an, "s" if an > 1 else "", montant], en_cours, libre, func(): V.envoyer(ctx, "academy_contract", {"playerId": id, "years": an}, frais, "Contrat Espoir"), AVENIR if en_cours else Color.TRANSPARENT, AVENIR if en_cours else Color(AVENIR, .4), 10 * g)
		var encre := Charte.ENCRE if en_cours else (Charte.CREME if libre else Charte.IVOIRE_3)
		# Jeune suivi par un autre club : cadenas sur les durées qui courent au-delà de la saison (elles le protègent).
		var protege: bool = an >= 2 and not Choix.etat(data, id).is_empty()
		if protege: b.set_meta("protege", true)
		_contrat(f, b, an, [montant], encre, Charte.ENCRE if en_cours else (AVENIR if libre else Color(AVENIR, .45)), protege)
	_legende(f, bloc, 230, "PREMIER CONTRAT PRO")
	var pro: bool = a and not sans and bool(data.get("promotionAvailable", false))
	if a and not pro: _raison(bloc, 432 * g, 230 * g, 18 * g, "trop_jeune" if sans else "complet", NOM + "ProFerme")
	for an in [1, 2, 3]:
		var salaire := int(p.promotionSalary[an - 1]) if p.get("promotionSalary") is Array and p.promotionSalary.size() >= an else 0
		var zone := _r(f, 16, 252 + (an - 1) * 40, 136.0 + (an - 1) * 140.0, 36)
		var montants := ["", ""] if sans else [G.salary(salaire), G.salary_amount(salaire)]
		var b := _bouton(f, bloc, zone, "CVPro_%d" % an, "Premier contrat pro %d an%s %s" % [an, "s" if an > 1 else "", montants[0]], false, pro, func():
			preload("res://ui/academy_pathways_view.gd")._send(ctx.app, data, "academy_promote", {"playerId": id, "years": an}, "Premier contrat professionnel", "%s · %s · %d saison(s)" % [p.name, G.salary(salaire), an]), Color.TRANSPARENT, Color.TRANSPARENT, 10 * g)
		var tirets := Tirets.new()
		tirets.teinte = Color(AVENIR, .55 if pro else .3)
		tirets.rayon = 10 * g
		tirets.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tirets)
		tirets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_contrat(f, b, an, montants, Charte.CREME if pro else Charte.IVOIRE_3, AVENIR if pro else Color(AVENIR, .45))
	_autres(f, bloc)

## Durée à gauche, montant à droite ; à l'étroit (barre d'un an) le montant le plus court.
static func _contrat(f: Dictionary, barre: Button, an: int, montants: Array, encre: Color, teinte: Color, cadenas: bool = false) -> void:
	var g: float = f.g
	var duree := "%d AN%s" % [an, "S" if an > 1 else ""]
	var l_duree := _mesure(duree, Charte.TITRE_GRAS, _corps(f, 15))
	_texte(f, barre, Rect2(10 * g, 0, l_duree + 1, barre.size.y), duree, Charte.TITRE_GRAS, 15, encre)
	if cadenas:
		var signe := _picto(barre, Rect2(10 * g + l_duree + 8 * g, (barre.size.y - 16 * g) / 2.0, 16 * g, 16 * g), "cadenas", teinte)
		signe.name = "Cadenas"
		l_duree += 24 * g
	var place := barre.size.x - l_duree - 28 * g
	var montant: String = montants[0]
	if _mesure(montant, Charte.TITRE_EXTRA, _corps(f, 15)) > place: montant = montants[montants.size() - 1]
	_texte(f, barre, Rect2(barre.size.x - 9 * g - place, 0, place, barre.size.y), montant, Charte.TITRE_EXTRA, 15, teinte, 2)

static func _autres(f: Dictionary, bloc: Control) -> void:
	var g: float = f.g
	var p: Dictionary = f.p
	var ctx: Dictionary = f.ctx
	var data: Dictionary = ctx.data
	var a: bool = f.actif
	var id: String = f.id
	var offre: Dictionary = {}
	for o: Dictionary in data.get("offers", []):
		if str(o.id) == id and not o.get("clubs", []).is_empty(): offre = o
	var stages: Array = data.get("stagesU20", [])
	var fait := stages.has(id)
	var libre: bool = a and not fait and stages.size() < 5 and int(p.age) <= 20 and int(p.get("injury", 0)) <= 0
	if not f.choix.is_empty():
		_autres_choix(f, bloc, offre, fait, libre)
		return
	var large := 202.0 if not offre.is_empty() else 416.0
	var u20 := _bouton(f, bloc, _r(f, 16, 392, large, 40), "CVAutres_u20", "Stage U20", fait, libre, func(): V.envoyer(ctx, "academy_u20", {"playerId": id}), Color(AVENIR, .16) if fait else Color.TRANSPARENT, Color(AVENIR, .4), 10 * g)
	_picto(u20, _r(f, 10, 12, 16, 16), "etoile", AVENIR if libre or fait else Color(AVENIR, .4))
	_texte(f, u20, Rect2(32 * g, 0, u20.size.x - 88 * g, u20.size.y), "STAGE U20", Charte.TITRE_GRAS, 15, Charte.CREME if libre or fait else Charte.IVOIRE_3)
	if a and not libre and not fait:
		# Stage fermé pour ce jeune : le mot de la raison à la place de l'interrupteur.
		_raison(u20, u20.size.x - 10 * g, 0, u20.size.y, "blesse" if int(p.get("injury", 0)) > 0 else "trop_age" if int(p.age) > 20 else "complet", NOM + "StageFerme")
	else:
		var rail := _surface(u20, Rect2(u20.size.x - 52 * g, (u20.size.y - 22 * g) / 2.0, 42 * g, 22 * g), AVENIR if fait else Color(Charte.CREME, .14 if libre else .07), Color.TRANSPARENT, 11 * g)
		_surface(rail, Rect2((23 if fait else 3) * g, 3 * g, 16 * g, 16 * g), Charte.ENCRE if fait else (Charte.GRIS_VERT if libre else Charte.IVOIRE_3), Color.TRANSPARENT, 8 * g)
	if offre.is_empty(): return
	var garde := bool(offre.get("retained", false))
	var frais := int(offre.fee)
	var club: Variant = offre.clubs[0].clubId
	var b := _bouton(f, bloc, _r(f, 230, 392, 202, 40), "CVAutres_fideliser", "Fidéliser %s" % V.euros(frais), garde, a and not garde, func(): V.envoyer(ctx, "academy_retain", {"playerId": id, "clubId": club}, frais, "Fidéliser"), AVENIR if garde else Color.TRANSPARENT, Color(AVENIR, .4), 10 * g)
	var encre := Charte.ENCRE if garde else (Charte.CREME if a else Charte.IVOIRE_3)
	_picto(b, _r(f, 10, 12, 16, 16), "cadenas", Charte.ENCRE if garde else AVENIR)
	_texte(f, b, Rect2(32 * g, 0, 96 * g, b.size.y), "FIDÉLISER", Charte.TITRE_GRAS, 15, encre)
	_texte(f, b, Rect2(128 * g, 0, b.size.x - 137 * g, b.size.y), V.euros(frais), Charte.TITRE_EXTRA, 15, Charte.ENCRE if garde else AVENIR, 2)

## Vrais choix : le signe « convoité » (œil, club nommé si le courrier l'a annoncé) ou « protégé » (cadenas) à côté
## de « Fidéliser », puis le stage U20 et, dessous, ce qu'il coûte et rapporte (condition chiffrée, tendances).
static func _autres_choix(f: Dictionary, bloc: Control, offre: Dictionary, fait: bool, libre: bool) -> void:
	var g: float = f.g
	var ctx: Dictionary = f.ctx
	var data: Dictionary = ctx.data
	var a: bool = f.actif
	var id: String = f.id
	var y := 392.0
	var etat := Choix.etat(data, id)
	if not etat.is_empty():
		var teinte := Choix.teinte(etat)
		var signe := _surface(bloc, _r(f, 16, y, 206, 40), Color(teinte, .1), Color(teinte, .45), 10 * g)
		signe.name = NOM + "Convoite"
		signe.set_meta("etat", etat)
		_picto(signe, _r(f, 10, 11, 18, 18), "oeil" if etat == "convoite" else "cadenas", teinte)
		_texte(f, signe, Rect2(36 * g, 0, signe.size.x - 44 * g, signe.size.y), "CONVOITÉ" if etat == "convoite" else "PROTÉGÉ", Charte.TITRE_GRAS, 16, teinte)
	if not offre.is_empty():
		var garde := bool(offre.get("retained", false))
		var frais := int(offre.fee)
		var club: Variant = offre.clubs[0].clubId
		var b := _bouton(f, bloc, _r(f, 230, y, 202, 40), "CVAutres_fideliser", "Fidéliser %s" % V.euros(frais), garde, a and not garde, func(): V.envoyer(ctx, "academy_retain", {"playerId": id, "clubId": club}, frais, "Fidéliser"), AVENIR if garde else Color.TRANSPARENT, Color(AVENIR, .4), 10 * g)
		var encre := Charte.ENCRE if garde else (Charte.CREME if a else Charte.IVOIRE_3)
		_picto(b, _r(f, 10, 12, 16, 16), "cadenas", Charte.ENCRE if garde else AVENIR)
		_texte(f, b, Rect2(32 * g, 0, 96 * g, b.size.y), "FIDÉLISER", Charte.TITRE_GRAS, 15, encre)
		_texte(f, b, Rect2(128 * g, 0, b.size.x - 137 * g, b.size.y), V.euros(frais), Charte.TITRE_EXTRA, 15, Charte.ENCRE if garde else AVENIR, 2)
	if not etat.is_empty() or not offre.is_empty(): y += 46.0
	var rival := Choix.club(data, id)
	if etat == "convoite" and not rival.is_empty():
		var nom := str(rival.get("clubName", ""))
		var fiche: Dictionary = {}
		for liste: Array in [ctx.app.model.get("league", []), ctx.app.model.get("meta", {}).get("catalogue", [])]:
			for c: Variant in liste:
				if fiche.is_empty() and c is Dictionary and c.has("id") and int(c.id) == int(rival.clubId): fiche = c
		var blason: Control = G.crest(fiche if not fiche.is_empty() else {"id": rival.clubId, "name": nom, "abbr": "", "color": "#556070", "color2": "#f2ecdc"}, int(26 * g))
		blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blason.tooltip_text = ""
		bloc.add_child(blason)
		blason.position = Vector2(24 * g, (y + 1) * g)
		blason.size = Vector2(26, 26) * g
		var l := _texte(f, bloc, _r(f, 60, y, 372, 28), nom.to_upper(), Charte.TITRE_GRAS, 16, Choix.CONVOITE)
		l.name = NOM + "ConvoiteClub"
		y += 36.0
	var u20 := _bouton(f, bloc, _r(f, 16, y, 416, 40), "CVAutres_u20", "Stage U20", fait, libre, func(): V.envoyer(ctx, "academy_u20", {"playerId": id}), Color(AVENIR, .16) if fait else Color.TRANSPARENT, Color(AVENIR, .4), 10 * g)
	_picto(u20, _r(f, 10, 12, 16, 16), "etoile", AVENIR if libre or fait else Color(AVENIR, .4))
	_texte(f, u20, Rect2(32 * g, 0, u20.size.x - 88 * g, u20.size.y), "STAGE U20", Charte.TITRE_GRAS, 15, Charte.CREME if libre or fait else Charte.IVOIRE_3)
	var rail := _surface(u20, Rect2(u20.size.x - 52 * g, (u20.size.y - 22 * g) / 2.0, 42 * g, 22 * g), AVENIR if fait else Color(Charte.CREME, .14 if libre else .07), Color.TRANSPARENT, 11 * g)
	_surface(rail, Rect2((23 if fait else 3) * g, 3 * g, 16 * g, 16 * g), Charte.ENCRE if fait else (Charte.GRIS_VERT if libre else Charte.IVOIRE_3), Color.TRANSPARENT, 8 * g)
	# Coût et gain du stage, tels que le moteur les applique : condition chiffrée, fatigue et expérience en tendance.
	var stage: Dictionary = f.choix.get("stage", {})
	var cout := Control.new()
	cout.name = NOM + "StageCout"
	cout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cout.set_meta("stage", stage)
	bloc.add_child(cout)
	cout.position = Vector2(16, y + 44) * g
	cout.size = Vector2(416, 26) * g
	var net := libre or fait
	var pieces := [["coeur", "CONDITION", "−%d" % int(stage.get("condition", 0)), Choix.COUT], ["fatigue", "FATIGUE", "▲▲", Choix.COUT], ["etoile", "EXPÉRIENCE", "▲", Charte.GAIN]]
	var corps := _corps(f, 14)
	var largeurs: Array = []
	var total := 0.0
	for piece: Array in pieces:
		var l := 20 * g + _mesure(str(piece[1]), Charte.TITRE_GRAS, corps) + 6 * g + _mesure(str(piece[2]), Charte.TITRE_EXTRA, corps)
		largeurs.append(l)
		total += l
	var ecart := maxf(8.0 * g, (cout.size.x - total) / 2.0)
	var x := 0.0
	for i in 3:
		var piece: Array = pieces[i]
		var teinte: Color = piece[3]
		if not net: teinte.a = .55
		_picto(cout, Rect2(x, (cout.size.y - 15 * g) / 2.0, 15 * g, 15 * g), str(piece[0]), Charte.GRIS_VERT)
		var l_mot := _mesure(str(piece[1]), Charte.TITRE_GRAS, corps)
		_texte(f, cout, Rect2(x + 20 * g, 0, l_mot + 1, cout.size.y), str(piece[1]), Charte.TITRE_GRAS, 14, Charte.GRIS_VERT)
		var valeur := _texte(f, cout, Rect2(x + 20 * g + l_mot + 6 * g, 0, _mesure(str(piece[2]), Charte.TITRE_EXTRA, corps) + 1, cout.size.y), str(piece[2]), Charte.TITRE_EXTRA, 14, teinte)
		valeur.name = "Valeur_%s" % str(piece[1]).to_lower()
		x += float(largeurs[i]) + ecart

## Liste des qualités visées, une par ligne, centrée dans un bouton de choix.
static func _qualites(f: Dictionary, bouton: Button, haut: float, noms: Array, encre: Color) -> void:
	var g: float = f.g
	bouton.set_meta("qualites", noms)
	for k in noms.size():
		var l := _texte(f, bouton, Rect2(2, (haut + k * 15.0) * g, bouton.size.x - 4, 15 * g), str(noms[k]), Charte.TITRE, 13.5, encre, 1)
		l.name = "Qualite_%d" % k

# --- Lui parler -----------------------------------------------------------------------------------------------------

static func _parler(f: Dictionary, fond: Control) -> void:
	var g: float = f.g
	var p: Dictionary = f.p
	var a: bool = f.actif
	var bande := _surface(fond, _r(f, 22, 628 + float(f.plus), 1376, 64), Charte.NOIR_PANNEAU.lerp(PARLER, .09), Color(PARLER, .3), 18 * g)
	bande.name = NOM + "Parler"
	_picto(bande, _r(f, 16, 21, 22, 22), "bulle", PARLER)
	var titre := _mesure("LUI PARLER", Charte.TITRE_EXTRA, _corps(f, 22))
	_texte(f, bande, Rect2(46 * g, 0, titre + 1, bande.size.y), "LUI PARLER", Charte.TITRE_EXTRA, 22, PARLER)
	var entretien := [["minutes", "Minutes", "chrono"], ["promouvoir", "Promotion", "trophee"], ["preter", "Prêt", "avion"], ["refuser", "Refus", "croix"]]
	var ambition := [["accompagner", "Accompagner", ""], ["patienter", "Patienter", ""], ["professionnel", "Passer pro", ""], ["pret", "Prêt", ""]]
	var corps := _corps(f, 15)
	# Largeur des pastilles : marges resserrées, puis sans pictogramme, si la bande est trop courte.
	var libelles := 0.0
	for e: Array in entretien + ambition: libelles += _mesure(str(e[1]).to_upper(), Charte.TITRE_GRAS, corps)
	var intitules := _mesure("ENTRETIEN", Charte.TITRE_GRAS, _corps(f, 14)) + _mesure("AMBITION", Charte.TITRE_GRAS, _corps(f, 14))
	var disponible := bande.size.x - 46 * g - titre - intitules - 16 * g
	var pictos := true
	var marge := (disponible - libelles - 4 * 21 * g - 6 * 8 * g - 2 * 10 * g - 2 * 18 * g) / 16.0
	if marge < 6.0:
		pictos = false
		marge = (disponible - libelles - 6 * 6 * g - 2 * 8 * g - 2 * 12 * g) / 16.0
	marge = clampf(marge, 3.0, 14 * g)
	var x := 46 * g + titre
	var ambition_donnee: Variant = p.get("ambition")
	var groupes := [["ENTRETIEN", "CVEntretien", entretien, V._entree(f.ctx.data.get("promises", []), f.id, "answer"), a, _envoi(f, "academy_interview", "answer")],
		# Une réponse à l'ambition par saison (le moteur la garde) : la réponse reste en aplat, les autres se figent.
		["AMBITION", "CVAmbition", ambition, str(ambition_donnee) if ambition_donnee != null else "", a and ambition_donnee == null, _envoi(f, "academy_ambition", "decision")]]
	for i in 2:
		var gr: Array = groupes[i]
		x += (18 if pictos else 12) * g
		var li := _mesure(str(gr[0]), Charte.TITRE_GRAS, _corps(f, 14))
		_texte(f, bande, Rect2(x, 0, li + 1, bande.size.y), str(gr[0]), Charte.TITRE_GRAS, 14, Charte.GRIS_VERT)
		x += li + (10 if pictos else 8) * g
		for e: Array in gr[2]:
			var valeur: String = e[0]
			var choisi := str(gr[3]) == valeur
			var avec := pictos and not str(e[2]).is_empty()
			var l := _mesure(str(e[1]).to_upper(), Charte.TITRE_GRAS, corps) + marge * 2.0 + (21 * g if avec else 0.0)
			var envoi: Callable = gr[5]
			var plein := choisi and i == 1
			var b := _bouton(f, bande, Rect2(x, 13 * g, l, 38 * g), "%s_%s" % [gr[1], valeur], str(e[1]), choisi, gr[4], func(): envoi.call(valeur), PARLER if plein else Color(PARLER, .22 if choisi else 0.0), PARLER if choisi else Color(PARLER, .4), 999.0)
			var encre := Charte.ENCRE if plein else (PARLER.lightened(.2) if bool(gr[4]) or choisi else Color(PARLER, .45))
			var tx := marge
			if avec:
				_picto(b, Rect2(marge, (b.size.y - 15 * g) / 2.0, 15 * g, 15 * g), str(e[2]), encre)
				tx += 21 * g
			_texte(f, b, Rect2(tx, 0, l - tx - marge + 1, b.size.y), str(e[1]).to_upper(), Charte.TITRE_GRAS, 15, encre)
			x += l + (8 if pictos else 6) * g

# --- Pièces ---------------------------------------------------------------------------------------------------------

static func _envoi(f: Dictionary, commande: String, cle: String) -> Callable:
	var ctx: Dictionary = f.ctx
	var id: String = f.id
	return func(v: Variant): V.envoyer(ctx, commande, {"playerId": id, cle: v})

## Boutons côte à côte (icône au-dessus du mot, ou mot seul) : `defs` = [valeur, libellé, pictogramme].
static func _segments(f: Dictionary, bloc: Control, y: float, h: float, id: String, teinte: Color, defs: Array, courant: String, actif: bool, envoi: Callable, listes: Dictionary = {}) -> void:
	var g: float = f.g
	var n := defs.size()
	var large := (416.0 - 6.0 * (n - 1)) / n
	# Même taille pour toute la rangée ; si un mot ne tient pas à 12 px, des boutons d'icônes seules.
	var corps := _corps(f, 13 if h > 50 else 14)
	# Avec une liste dessous (qualités visées), l'icône et le mot gardent la hauteur d'un bouton simple.
	var h_tete := b_tete(h, listes) * g
	var tient := false
	while true:
		tient = true
		for d: Array in defs:
			if _mesure(str(d[1]).to_upper(), Charte.TITRE_GRAS, corps) > large * g - 4.0: tient = false
		if tient or corps <= 12: break
		corps -= 1
	for i in n:
		var d: Array = defs[i]
		var valeur: String = d[0]
		var choisi := courant == valeur
		var b := _bouton(f, bloc, _r(f, 16 + i * (large + 6.0), y, large, h), "%s_%s" % [id, valeur], str(d[1]), choisi, actif, func(): envoi.call(valeur), teinte if choisi else Color.TRANSPARENT, teinte if choisi else Color(teinte, .35), 12 * g)
		var encre := Charte.ENCRE if choisi else (Charte.CREME if actif else Charte.IVOIRE_3)
		var picto := str(d[2])
		var mot := tient or picto.is_empty()
		if not picto.is_empty(): _picto(b, Rect2((b.size.x - 20 * g) / 2.0, (9 * g if mot else (h_tete - 20 * g) / 2.0), 20 * g, 20 * g), picto, encre)
		if mot:
			var zone := Rect2(0, h_tete - 23 * g, b.size.x, 18 * g) if not picto.is_empty() else Rect2(0, 0, b.size.x, h_tete)
			_texte(f, b, zone, str(d[1]).to_upper(), Charte.TITRE_GRAS, corps / g, encre, 1)
		if listes.has(valeur): _qualites(f, b, 58, listes[valeur], Charte.ENCRE if choisi else (Charte.IVOIRE_2 if actif else Charte.IVOIRE_3))

static func b_tete(h: float, listes: Dictionary) -> float:
	return h if listes.is_empty() else 58.0

static func _r(f: Dictionary, x: float, y: float, w: float, h: float) -> Rect2:
	var g: float = f.g
	return Rect2(x * g, y * g, w * g, h * g)

static func _corps(f: Dictionary, taille: float) -> int:
	return maxi(12, roundi(taille * float(f.g)))

static func _mesure(texte: String, police: Font, corps: int) -> float:
	return ceilf(police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x)

## Texte centré en hauteur dans `zone` (pixels) ; la taille baisse jusqu'à 12 px s'il le faut pour tenir.
static func _texte(f: Dictionary, parent: Control, zone: Rect2, texte: String, police: Font, taille: float, couleur: Color, alignement: int = 0, largeur: float = 0.0) -> Label:
	if largeur > 0.0: zone.size.x = largeur
	var corps := _corps(f, taille)
	while corps > 12 and _mesure(texte, police, corps) > zone.size.x: corps -= 1
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", corps)
	l.add_theme_color_override("font_color", couleur)
	l.horizontal_alignment = alignement as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("immersive_style_applied", true)
	parent.add_child(l)
	var haut := maxf(zone.size.y, l.get_combined_minimum_size().y)
	l.position = Vector2(zone.position.x, zone.position.y - (haut - zone.size.y) / 2.0)
	l.size = Vector2(zone.size.x, haut)
	return l

## Visage rond (portrait commun du Centre) cerclé : l'anneau est posé par-dessus l'image.
static func _visage(parent: Control, zone: Rect2, joueur: Dictionary, teinte: Color) -> void:
	V.portrait(parent, Rect2(zone.position / C.density, zone.size / C.density), joueur, Color.TRANSPARENT, true)
	_surface(parent, zone, Color.TRANSPARENT, teinte, ceilf(zone.size.x / 2.0), 2)

static func _surface(parent: Control, zone: Rect2, fond: Color, bord: Color, rayon: float, epaisseur: int = 1) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_meta("immersive_style_applied", true)
	p.add_theme_stylebox_override("panel", _style(fond, bord, rayon, epaisseur))
	parent.add_child(p)
	p.position = zone.position
	p.size = zone.size
	return p

static func _style(fond: Color, bord: Color, rayon: float, epaisseur: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(epaisseur if bord.a > 0.0 else 0)
	s.set_corner_radius_all(int(minf(rayon, 999.0)))
	s.anti_aliasing = true
	return s

## Bouton de la fenêtre ; le choix actif porte « · choisi » dans son nom accessible. `nu` : survol seul, sans fond propre.
static func _bouton(f: Dictionary, parent: Control, zone: Rect2, id: String, aide: String, choisi: bool, actif: bool, action: Callable, fond: Color, bord: Color, rayon: float, nu: bool = false) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if actif else Control.CURSOR_ARROW
	b.accessibility_name = aide + (" · choisi" if choisi else "")
	Ferme.si(b, not actif, "ferme", "", Ferme.ECRAN)
	b.set_meta("immersive_style_applied", true)
	var survol := fond.lerp(Charte.CREME, .1) if fond.a > .5 else Color(Charte.CREME, .08)
	var eteint := fond if choisi or nu else Color(fond, fond.a * .5)
	var bord_eteint := bord if choisi else Color(bord, bord.a * .5)
	b.add_theme_stylebox_override("normal", _style(fond, bord, rayon))
	b.add_theme_stylebox_override("hover", _style(survol, bord, rayon))
	b.add_theme_stylebox_override("pressed", _style(survol.lerp(Charte.CREME, .06), bord, rayon))
	b.add_theme_stylebox_override("disabled", _style(eteint, bord_eteint, rayon))
	var focus := _style(Color.TRANSPARENT, Charte.CREME, rayon, 2)
	focus.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus", focus)
	parent.add_child(b)
	b.position = zone.position
	b.size = zone.size
	if actif: b.pressed.connect(action)
	return b

static func _picto(parent: Control, zone: Rect2, id: String, couleur: Color) -> TextureRect:
	var cle := id + couleur.to_html()
	if not _pictos.has(cle):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-opacity="%.2f" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [couleur.to_html(false), couleur.a, PICTOS[id]]
		var image := Image.new()
		if image.load_svg_from_string(svg) != OK: return null
		image.generate_mipmaps()
		_pictos[cle] = ImageTexture.create_from_image(image)
	var t := TextureRect.new()
	t.texture = _pictos[cle]
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_meta("immersive_style_applied", true)
	parent.add_child(t)
	t.position = zone.position
	t.size = zone.size
	return t

## Un pictogramme et un mot centrés dans un bouton.
static func _rangee_icone(f: Dictionary, bouton: Button, picto: String, texte: String, taille: float, couleur: Color) -> void:
	var g: float = f.g
	var l := _mesure(texte, Charte.TITRE_GRAS, _corps(f, taille))
	var x := (bouton.size.x - l - 24 * g) / 2.0
	_picto(bouton, Rect2(x, (bouton.size.y - 17 * g) / 2.0, 17 * g, 17 * g), picto, couleur)
	_texte(f, bouton, Rect2(x + 24 * g, 0, l + 1, bouton.size.y), texte, Charte.TITRE_GRAS, taille, couleur)
