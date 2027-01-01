extends RefCounted
## Club › Travail du club › Cellule médicale (refonte du 01/01/2027) : le médecin et ses kinés, l'infirmerie en cartes (ou
## l'infirmerie vide), les joueurs à surveiller, puis tout le groupe en visages cerclés par leur condition.
## Affichage seul : les commandes (suivi, reprise) sont fabriquées par ui/support_view.gd et posées ici.
## Aucun effet chiffré d'un suivi : seulement l'état des joueurs et le conseil du médecin.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Reperes = preload("res://ui/immersive08/reperes.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Semaine = preload("res://ui/immersive08/travail_semaine.gd")
const StaffServices = preload("res://ui/immersive08/staff_services.gd")
const Etat = preload("res://ui/management_state.gd")
const BanqueImages = preload("res://ui/banque_images.gd")

const W := 2248.0
const H := 1136.0
const Y_CARTES := 72.0
const H_CARTES := 168.0
const Y_MILIEU := 256.0
const GAUCHE := 1600.0
const DROITE_X := 1616.0
const TETE := 64.0
const RANG := 108.0
const L_SOIN := 246.0

## Visage cerclé : l'arc dit la condition, la croix dit le blessé.
class Cercle extends Control:
	var part := 1.0
	var couleur := Charte.CONDITION
	var croix := false
	func _draw() -> void:
		var r := size.x * .5
		var e := clampf(size.x * .06, 2.5, maxf(2.5, C.px(7)))
		if part < 1.0: draw_arc(Vector2(r, r), r - e * .5, 0.0, TAU, 48, Charte.PANNEAU_3, e, true)
		draw_arc(Vector2(r, r), r - e * .5, -PI * .5, -PI * .5 + TAU * clampf(part, 0.0, 1.0), 48, couleur, e, true)
		if not croix: return
		var b := size.x * .17
		var centre := Vector2(size.x - b, size.y - b)
		draw_circle(centre, b * 1.25, Charte.PANNEAU)
		draw_circle(centre, b, Charte.PERTE)
		draw_rect(Rect2(centre - Vector2(b * .6, b * .18), Vector2(b * 1.2, b * .36)), Charte.IVOIRE)
		draw_rect(Rect2(centre - Vector2(b * .18, b * .6), Vector2(b * .36, b * 1.2)), Charte.IVOIRE)

## Visage rond dans son cercle entier (le cercle passe devant l'image, jamais coupé).
static func visage(parent: Control, zone: Rect2, p: Dictionary, couleur: Color, part: float = 1.0, croix: bool = false) -> void:
	var retrait := maxf(4.0, zone.size.x * .045)
	Visuel.portrait(parent, zone.grow(-retrait), p, Color.TRANSPARENT, true)
	var cercle := Cercle.new()
	cercle.part = part
	cercle.couleur = couleur
	cercle.croix = croix
	cercle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cercle)
	D.place(cercle, zone)

static func visage_staff(parent: Control, zone: Rect2, p: Dictionary) -> void:
	var image := p.duplicate()
	image.portraitRole = "staff"
	visage(parent, zone, image, Charte.VERT_CLAIR)

## Mêmes seuils que « sous 65 » et « sous 85 » de la semaine.
static func teinte(condition: float) -> Color:
	return Charte.CONDITION if condition >= 85.0 else Charte.INTENSIF if condition >= 65.0 else Charte.PERTE

static func _condition(p: Dictionary) -> float:
	return float(p.get("condition", 100))

static func _charge(p: Dictionary) -> float:
	return float(p.get("physicalLoad", p.get("fatigue", 0)))

static func _blesse(p: Dictionary) -> bool:
	return Etat.indisponibilite(p) == "blesse"

## `pieces` : {retour: Button, ferme: Control ou null, charges: Callable, soins: Callable(joueur suivi) -> Array[Button]}.
static func construire(app: Control, page: Control, data: Dictionary, pieces: Dictionary) -> void:
	var medical: Dictionary = data.medical
	var groupe: Array = app.model.get("squad", [])
	var commotions: Array = medical.get("commotions", [])
	var suivis: Array = medical.players
	var arretes := {}
	for cas: Dictionary in commotions: arretes[str(cas.id)] = true
	for suivi: Dictionary in suivis:
		if int(suivi.injury) > 0: arretes[str(suivi.id)] = true
	var sains := groupe.filter(func(p: Dictionary): return not _blesse(p) and not arretes.has(str(p.id)))
	var surveilles := sains.filter(func(p: Dictionary): return not Etat.watch_reason(p).is_empty())
	_tete(page, data, pieces)
	_medecin(app, page)
	_chiffres(page, data, groupe.size(), sains.size(), surveilles.size(), commotions.size() + suivis.size())
	var n := commotions.size() + suivis.size()
	# Jusqu'à cinq cartes entières ; au-delà, la liste défile et le groupe garde sa première rangée.
	var milieu := clampf(TETE + n * RANG + 8.0, 392.0, TETE + 5 * RANG + 8.0)
	# Personne à surveiller ni antécédent : l'infirmerie prend toute la largeur, pas de colonne de remplissage.
	var antecedents: Array = medical.get("antecedents", [])
	var entames := sains.filter(func(p: Dictionary): return _condition(p) < 85.0 or _charge(p) >= 45.0)
	var gauche := GAUCHE if not entames.is_empty() or not antecedents.is_empty() else W
	if n == 0: _vide(page, Rect2(0, Y_MILIEU, gauche, milieu), sains.size())
	else: _infirmerie(app, page, Rect2(0, Y_MILIEU, gauche, milieu), medical, pieces.soins)
	if gauche < W: _surveiller(app, page, Rect2(DROITE_X, Y_MILIEU, W - DROITE_X, milieu), entames, surveilles, antecedents)
	var y := Y_MILIEU + milieu + 16.0
	_groupe(app, page, Rect2(0, y, W, H - y), groupe, arretes)

static func _panneau(page: Control, zone: Rect2, id: String, titre: String = "") -> Panel:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.clip_contents = true
	if not titre.is_empty(): Kit.titre(p, 24, 44, titre, 28, zone.size.x - 48)
	return p

## Liste qui défile dans un panneau ; rend le contenu, aux dimensions du gabarit.
static func _defile(p: Panel, zone: Rect2, hauteur: float) -> Control:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if hauteur > zone.size.y + 1.0 else ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(s)
	D.place(s, zone)
	var contenu := Control.new()
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	contenu.custom_minimum_size = Vector2(C.px(zone.size.x - 16.0), C.px(hauteur))
	s.add_child(contenu)
	return contenu

static func _tete(page: Control, data: Dictionary, pieces: Dictionary) -> void:
	var retour: Button = pieces.retour
	page.add_child(retour)
	D.place(retour, Rect2(0, 4, 176, 52))
	var debut := maxf(176.0, retour.get_combined_minimum_size().x / C.density) + 24.0
	var titre := Kit.titre_page(page, debut, 46, "Cellule médicale", 40, 460)
	var x := debut + titre.get_theme_font("font").get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x / C.density + 28.0
	if data.get("delegation", {}).get("medical", false):
		x += Reperes.pastille(page, x, 42, "Confié au médecin", Charte.CONDITION, "check", "MedicalConfie").size.x / C.density + 12.0
	var ferme: Control = pieces.ferme
	if ferme != null:
		page.add_child(ferme)
		ferme.position = Vector2(C.px(x), C.px(30) - ferme.get_combined_minimum_size().y / 2.0)
	var charges := Button.new()
	charges.name = "MedicalCharges"
	charges.text = "Régler les charges"
	C.style_bouton_ivoire_plein(charges, 24)
	charges.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	charges.pressed.connect(pieces.charges)
	page.add_child(charges)
	D.place(charges, Rect2(W - 330, 0, 330, 60))

## Le médecin en grand, ses kinés à côté ; chacun ouvre sa fiche.
static func _medecin(app: Control, page: Control) -> void:
	var p := _panneau(page, Rect2(0, Y_CARTES, 1180, H_CARTES), "MedicalMedecin")
	var par := StaffServices.repartition(app) if not StaffServices.projection(app).is_empty() else {}
	var medecins: Array = par.get("doctor", [])
	if medecins.is_empty(): medecins = StaffServices.membres(app).filter(func(m: Dictionary): return str(m.get("role", "")).to_lower().contains("méd"))
	var kines: Array = par.get("physio", [])
	var b := Button.new()
	b.name = "MedicalMedecinFiche"
	Kit.styler_ligne(b, Color.TRANSPARENT, false, Charte.PANNEAU_3, false)
	p.add_child(b)
	D.place(b, Rect2(8, 8, 620, H_CARTES - 16))
	if medecins.is_empty():
		D.rect(b, Rect2(14, 12, 128, 128), Charte.PANNEAU_3, 999, Charte.IVOIRE_3)
		D.text(b, 166, 72, "Médecin à trouver", 34, Charte.IVOIRE, 700, 430)
		D.text(b, 166, 110, "Voir les candidats", 22, Charte.IVOIRE_2, 500, 430, HORIZONTAL_ALIGNMENT_LEFT, true)
		b.pressed.connect(func(): StaffServices._tableau(app, 1))
	else:
		var m: Dictionary = medecins[0]
		StaffServices._lier(app, b, m)
		visage_staff(b, Rect2(14, 8, 136, 136), m)
		D.text(b, 166, 72, Kit.casse(str(m.get("name", ""))), 36, Charte.IVOIRE, 700, 350)
		D.text(b, 166, 110, Semaine._casse(str(m.get("roleLabel", "Médecin"))), 22, Charte.IVOIRE_2, 500, 350, HORIZONTAL_ALIGNMENT_LEFT, true)
		StaffServices._lettre(b, 536, (H_CARTES - 16) / 2.0, m, 60, "MedicalMedecinNiveau")
	var x := 660.0
	for i in mini(3, kines.size()):
		var k: Dictionary = kines[i]
		var bk := Button.new()
		bk.name = "MedicalKine%d" % i
		Kit.styler_ligne(bk, Color.TRANSPARENT, false, Charte.PANNEAU_3, false)
		p.add_child(bk)
		D.place(bk, Rect2(x, 8, 164, H_CARTES - 16))
		StaffServices._lier(app, bk, k)
		visage_staff(bk, Rect2(38, 4, 88, 88), k)
		D.text(bk, 82, 114, Kit.casse(str(k.get("name", "")), true), 20, Charte.IVOIRE, 700, 158, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(bk, 82, 140, "Kiné", 17, Charte.IVOIRE_2, 500, 158, HORIZONTAL_ALIGNMENT_CENTER, true)
		x += 170.0

static func _chiffres(page: Control, data: Dictionary, total: int, prets: int, surveilles: int, suivis: int) -> void:
	var p := _panneau(page, Rect2(1196, Y_CARTES, W - 1196, H_CARTES), "MedicalChiffres")
	var anneau := Semaine.Anneau.new()
	anneau.valeur = float(data.diagnostic.mean)
	anneau.mot = "Condition"
	anneau.couleur = teinte(anneau.valeur)
	anneau.accessibility_name = "Condition du groupe : %d" % roundi(anneau.valeur)
	p.add_child(anneau)
	D.place(anneau, Rect2(28, 34, 260, 100))
	var x := 316.0
	for bloc: Array in [[str(prets), "/ %d" % total, "Sans blessure", Charte.IVOIRE], [str(surveilles), "", "À surveiller", Charte.INTENSIF if surveilles > 0 else Charte.IVOIRE], [str(suivis), "", "À l’infirmerie", Charte.PERTE if suivis > 0 else Charte.IVOIRE]]:
		D.rect(p, Rect2(x - 16, 36, 2, 96), Charte.FILET)
		var valeur := D.text(p, x + 8, 92, bloc[0], 64, bloc[3], 800)
		if not str(bloc[1]).is_empty(): D.text(p, x + 16 + valeur.size.x / C.density, 92, bloc[1], 28, Charte.IVOIRE_2, 600, 90)
		D.text(p, x + 8, 130, str(bloc[2]).to_upper(), 18, Charte.IVOIRE_2, 700, 220)
		x += 246.0

## Infirmerie vide : la salle, et ce que ça veut dire pour le groupe.
static func _vide(page: Control, zone: Rect2, sains: int) -> void:
	var p := _panneau(page, zone, "MedicalVide")
	var photo := D.photo(p, "club-salle-recuperation-bains" if BanqueImages.existe("club-salle-recuperation-bains") else "medical-recovery", Rect2(560, 0, zone.size.x - 560, zone.size.y), .4)
	D.fade_photo_edges(photo)
	photo.modulate = Color(1, 1, 1, .8)
	var rond := D.rect(p, Rect2(56, zone.size.y / 2.0 - 60, 120, 120), Charte.PANNEAU.lerp(Charte.CONDITION, .2), 999)
	var coche := C.icon("check", 64, Charte.CONDITION)
	rond.add_child(coche)
	D.place(coche, Rect2(28, 28, 64, 64))
	Kit.titre_page(p, 210, zone.size.y / 2.0 + 8, "Infirmerie vide", 56, 620)
	D.text(p, 210, zone.size.y / 2.0 + 52, "%d joueurs sans blessure" % sains, 26, Charte.IVOIRE, 500, 560, HORIZONTAL_ALIGNMENT_LEFT, true)

static func _jauge(parent: Control, x: float, centre: float, largeur: float, mot: String, valeur: float, couleur: Color) -> void:
	D.text(parent, x, centre + 7, mot, 18, Charte.IVOIRE_2, 600, 92)
	D.bar(parent, Rect2(x + 94, centre - 5, largeur - 94 - 46, 10), valeur, couleur)
	D.text(parent, x + largeur, centre + 8, str(roundi(valeur)), 22, couleur, 700, 40, HORIZONTAL_ALIGNMENT_RIGHT)

static func _couleur_charge(charge: float) -> Color:
	return Charte.PERTE if charge >= 70.0 else Charte.INTENSIF if charge >= 45.0 else Charte.CONDITION

## Visage cerclé, nom (fiche au clic ; prénom en initiale s'il ne tient pas), puis `detail`. `cote` : diamètre.
static func _identite(app: Control, carte: Control, p: Dictionary, id: String, cote: float, h: float, largeur: float, bord: Color, prefixe: String, detail: String, part: float = 1.0) -> void:
	visage(carte, Rect2(10, (h - cote) / 2.0, cote, cote), p, bord, part)
	var x := cote + 30.0
	var complet := Kit.casse(str(p.get("name", id)))
	if Kit.largeur(complet, 24) > largeur - 56.0: complet = Kit.casse(str(p.get("name", id)), true)
	var nom := Kit.nom(app, carte, Rect2(x, h / 2.0 - 38, largeur - 48, 38), complet, id, "%sNom_%s" % [prefixe, id.replace(":", "_")], Charte.IVOIRE, 24)
	nom.clip_text = true
	D.text(carte, x, h / 2.0 + 28, detail, 20, Charte.IVOIRE_2, 500, largeur, HORIZONTAL_ALIGNMENT_LEFT, true)

static func _age_poste(p: Dictionary) -> String:
	var age: Variant = p.get("age")
	return ("%d ans · " % int(age) if age != null else "") + str(p.get("pos", "")).to_lower()

static func _infirmerie(app: Control, page: Control, zone: Rect2, medical: Dictionary, soins: Callable) -> void:
	var p := _panneau(page, zone, "MedicalInfirmerie", "À l’infirmerie")
	var commotions: Array = medical.get("commotions", [])
	var suivis: Array = medical.players
	var liste := _defile(p, Rect2(12, TETE, zone.size.x - 16, zone.size.y - TETE - 4), (commotions.size() + suivis.size()) * RANG)
	var large := zone.size.x - 32.0
	# Pleine largeur : les noms et les jauges prennent la place libre, les boutons restent à droite.
	var plein := zone.size.x > GAUCHE
	var colonne := 460.0 if plein else 310.0
	var x_jauge := 800.0 if plein else 566.0
	var l_jauge := 420.0 if plein else 212.0
	var y := 0.0
	for c: Dictionary in commotions:
		var carte := _carte(liste, y, large, "Concussion_" + str(c.id).replace(":", "_"))
		_identite(app, carte, Semaine._joueur(app, c.id), str(c.id), 84, RANG - 8, colonne, Charte.PERTE, "Medical", _age_poste(Semaine._joueur(app, c.id)))
		Reperes.pastille(carte, colonne + 130, 58, "Commotion", Charte.PERTE)
		var reste: Variant = c.get("joursRestants")
		var encore := " · encore %d jour%s" % [int(reste), "s" if int(reste) > 1 else ""] if reste != null and int(reste) > 0 else ""
		D.text(carte, x_jauge + 60, 44, "Retour possible le %s%s" % [Semaine._date(c.retour), encore], 26, Charte.IVOIRE, 700, large - x_jauge - 72)
		D.text(carte, x_jauge + 60, 78, _exception(c), 19, Charte.IVOIRE_2, 500, large - x_jauge - 72, HORIZONTAL_ALIGNMENT_LEFT, true)
		carte.accessibility_description = "Commotion du %s · %s" % [Semaine._date(c.date), str(c.motif)]
		y += RANG
	for j: Dictionary in suivis:
		var carte := _carte(liste, y, large, "MedicalSuivi_" + str(j.id).replace(":", "_"))
		var blesse := int(j.injury) > 0
		var bord := Charte.PERTE if blesse else Charte.INTENSIF
		_identite(app, carte, Semaine._joueur(app, j.id), str(j.id), 84, RANG - 8, colonne, bord, "Medical", _age_poste(Semaine._joueur(app, j.id)))
		Reperes.pastille(carte, colonne + 130, 58, "%d sem." % int(j.injury) if blesse else "Reprise", bord)
		_jauge(carte, x_jauge, 34, l_jauge, "Condition", float(j.condition), teinte(float(j.condition)))
		_jauge(carte, x_jauge, 68, l_jauge, "Charge", float(j.fatigue), _couleur_charge(float(j.fatigue)))
		var boutons: Array = soins.call(j)
		var x := large - 12.0 - boutons.size() * (L_SOIN + 8.0) + 8.0
		for b: Button in boutons:
			carte.add_child(b)
			D.place(b, Rect2(x, (RANG - 8 - 52) / 2.0, L_SOIN, 52))
			x += L_SOIN + 8.0
		y += RANG

static func _carte(liste: Control, y: float, largeur: float, id: String) -> Panel:
	var carte := D.rect(liste, Rect2(0, y, largeur, RANG - 8), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = id
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	return carte

static func _exception(c: Dictionary) -> String:
	match str(c.exception):
		"possible": return "Retour à 7 jours possible : demande-le par le courrier du médecin."
		"accordee": return "Le spécialiste est favorable : retour au 7e jour."
		"refusee": return "Le spécialiste n’est pas favorable : 12 jours."
		"non":
			if c.get("antecedent", false) or int(c.get("critere", 0)) == 1: return "Antécédent ou signes évidents : 12 jours, sans exception."
			return "Pas de retour à la normale au contrôle du lendemain : 12 jours, sans exception."
	return ""

## Ceux dont la condition ou la charge alerte ; sinon les plus entamés du moment. Puis les antécédents de commotion.
static func _surveiller(app: Control, page: Control, zone: Rect2, entames: Array, surveilles: Array, antecedents: Array) -> void:
	var gens := (surveilles if not surveilles.is_empty() else entames).duplicate()
	gens.sort_custom(func(a: Dictionary, b: Dictionary): return maxf(_charge(a), 100.0 - _condition(a)) > maxf(_charge(b), 100.0 - _condition(b)))
	if surveilles.is_empty(): gens = gens.slice(0, 3)
	var p := _panneau(page, zone, "MedicalSurveiller", "À surveiller" if not surveilles.is_empty() else "Les plus entamés" if not gens.is_empty() else "Antécédents de commotion")
	var hauteur := gens.size() * RANG + (0.0 if antecedents.is_empty() else 48.0 + antecedents.size() * 64.0)
	var liste := _defile(p, Rect2(12, TETE, zone.size.x - 16, zone.size.y - TETE - 4), hauteur)
	var large := zone.size.x - 32.0
	var y := 0.0
	for j: Dictionary in gens:
		var carte := _carte(liste, y, large, "MedicalRisque_" + str(j.id).replace(":", "_"))
		_identite(app, carte, j, str(j.id), 84, RANG - 8, 250, teinte(_condition(j)), "MedicalRisque", str(j.get("pos", "")).to_lower(), _condition(j) / 100.0)
		_jauge(carte, large - 244, 34, 230, "Condition", _condition(j), teinte(_condition(j)))
		_jauge(carte, large - 244, 68, 230, "Charge", _charge(j), _couleur_charge(_charge(j)))
		y += RANG
	if antecedents.is_empty(): return
	if not gens.is_empty():
		Kit.titre(liste, 12, y + 32, "Antécédents de commotion", 22, large - 24)
		y += 48.0
	for a: Dictionary in antecedents:
		var ligne := Control.new()
		ligne.name = "MedicalAntecedent_" + str(a.id).replace(":", "_")
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		liste.add_child(ligne)
		D.place(ligne, Rect2(0, y, large, 60))
		var j := Semaine._joueur(app, a.id)
		Visuel.portrait(ligne, Rect2(12, 6, 48, 48), j, Color.TRANSPARENT, true)
		D.text(ligne, 76, 38, Kit.casse(str(j.get("name", a.id))), 22, Charte.IVOIRE, 700, 270)
		D.text(ligne, large - 12, 38, "%d · dernière le %s" % [int(a.commotions), Semaine._date(a.derniere)], 20, Charte.IVOIRE_2, 500, 250, HORIZONTAL_ALIGNMENT_RIGHT, true)
		y += 64.0

## Tout le groupe en visages : blessés puis condition croissante. Un clic ouvre la fiche.
static func _groupe(app: Control, page: Control, zone: Rect2, groupe: Array, arretes: Dictionary) -> void:
	var p := _panneau(page, zone, "MedicalGroupe", "L’état du groupe")
	var x := zone.size.x - 24.0
	for repere: Array in [["blessé", Charte.PERTE], ["sous 65", Charte.PERTE], ["sous 85", Charte.INTENSIF], ["en forme", Charte.CONDITION]]:
		var l := Reperes.largeur(str(repere[0]), 19, 600) + 4.0
		D.text(p, x - l, 41, repere[0], 19, Charte.IVOIRE_2, 600, l + 4.0)
		x -= l + 28.0
		if str(repere[0]) == "blessé":
			D.rect(p, Rect2(x, 24, 20, 20), repere[1], 999)
			D.rect(p, Rect2(x + 4, 32, 12, 4), Charte.IVOIRE)
			D.rect(p, Rect2(x + 8, 28, 4, 12), Charte.IVOIRE)
		else: D.rect(p, Rect2(x + 2, 26, 16, 16), repere[1], 999)
		x -= 24.0
	var gens := groupe.duplicate()
	var arrete := func(j: Dictionary) -> bool: return _blesse(j) or arretes.has(str(j.id))
	gens.sort_custom(func(a: Dictionary, b: Dictionary):
		var ba: bool = arrete.call(a)
		var bb: bool = arrete.call(b)
		if ba != bb: return ba
		if _condition(a) != _condition(b): return _condition(a) < _condition(b)
		return str(a.id) < str(b.id))
	var colonnes := clampi(ceili(gens.size() / 3.0), 10, 16)
	var rang := 132.0
	var liste := _defile(p, Rect2(16, TETE - 4, zone.size.x - 24, zone.size.y - TETE), ceilf(float(gens.size()) / colonnes) * rang)
	var large := (zone.size.x - 48.0) / colonnes
	for i in gens.size():
		var j: Dictionary = gens[i]
		var id := str(j.id)
		var malade: bool = arrete.call(j)
		var condition := _condition(j)
		var b := Button.new()
		b.name = "MedicalVisage_" + id.replace(":", "_")
		Kit.styler_ligne(b, Color.TRANSPARENT, false, Charte.PANNEAU_3, false)
		b.accessibility_name = "%s · condition %d%s" % [str(j.get("name", "")), roundi(condition), " · blessé" if malade else ""]
		b.pressed.connect(func(): app.navigation_controller.open_entity({"kind": "player", "id": id}))
		liste.add_child(b)
		D.place(b, Rect2((i % colonnes) * large, floorf(float(i) / colonnes) * rang, large - 4, rang - 4))
		visage(b, Rect2(8, 2, 88, 88), j, teinte(condition), condition / 100.0, malade)
		D.text(b, 102, 56, str(roundi(condition)), 26, teinte(condition), 700, large - 106)
		D.text(b, 8, 116, _patronyme(str(j.get("name", ""))), 20, Charte.IVOIRE, 600, large - 16)

static func _patronyme(nom: String) -> String:
	var court := Kit.casse(nom, true)
	var coupe := court.find(" ")
	return court if coupe < 0 else court.substr(coupe + 1)
