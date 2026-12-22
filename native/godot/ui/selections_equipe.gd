extends RefCounted
## « Mon équipe » du sélectionneur sans club (22/12/2026) : le groupe convoqué rangé par ligne, visages, niveau, condition
## et numéro des titulaires. Hors rassemblement : le XV de la sélection (commande national_xv). Un clic ouvre la fiche.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const Nation = preload("res://ui/selections_nation.gd")
const Rencontres = preload("res://ui/selections_rencontres.gd")

## [titre, familles de postes, numéros du XV]
const LIGNES := [["1RE LIGNE", [0, 1], [1, 2, 3]], ["2E LIGNE", [2], [4, 5]], ["3E LIGNE", [3], [6, 7, 8]],
	["DEMIS", [4, 5], [9, 10]], ["TROIS-QUARTS", [6, 7, 8], [11, 12, 13, 14, 15]]]

static func _iv() -> GDScript: return load("res://ui/international_view.gd")

## Cinq listes de [joueur, numéro du XV ou 0], titulaires d'abord.
static func lignes(app: Control, nid: String) -> Array:
	var international: Dictionary = _iv().international_de(app.model)
	var titulaires: Array = Array(Nation.xv_connu(app, nid).get("players", []))
	var numeros := {}
	for i in titulaires.size():
		if titulaires[i] is Dictionary and not str(titulaires[i].get("id", "")).is_empty(): numeros[str(titulaires[i].id)] = i + 1
	var fiches := {}
	for p: Variant in Array(international.get("squad", [])):
		if p is Dictionary: fiches[str(p.get("id", ""))] = p
	var groupe := {}
	for camp: Variant in Array(international.get("callups", [])):
		if not camp is Dictionary or str(camp.get("nation", "")) != nid: continue
		for p: Variant in Array(camp.get("players", [])):
			if p is Dictionary: groupe[str(p.get("id", ""))] = fiches.get(str(p.get("id", "")), p)
	var sortie: Array = []
	for ligne: Array in LIGNES:
		var rangs: Array = []
		if groupe.is_empty():
			for numero: int in ligne[2]:
				if numero <= titulaires.size() and titulaires[numero - 1] is Dictionary: rangs.append([titulaires[numero - 1], numero])
		else:
			for id: String in groupe:
				if int(groupe[id].get("fam", -1)) in ligne[1]: rangs.append([groupe[id], int(numeros.get(id, 0))])
			rangs.sort_custom(func(a: Array, b: Array): return [a[1] if a[1] > 0 else 99, str(a[0].get("name", ""))] < [b[1] if b[1] > 0 else 99, str(b[0].get("name", ""))])
		sortie.append(rangs)
	return sortie

static func page(app: Control) -> Control:
	var team: Dictionary = _iv().managed_team(app.model)
	var nid := str(team.get("id", ""))
	var couleur := Rencontres.couleur_nation(team, Charte.MORAL)
	var page := C.v(10)
	page.name = "SelectionEquipe"
	C.fill(page, true)
	var rangees := lignes(app, nid)
	for i in LIGNES.size():
		var panneau := SelVue._panneau("SelectionEquipeLigne_%d" % i, 12)
		C.fill(panneau, true)
		page.add_child(panneau)
		var rangee := C.h(10)
		panneau.add_child(rangee)
		var tete := C.v(2)
		tete.custom_minimum_size.x = C.px(236)
		tete.alignment = BoxContainer.ALIGNMENT_CENTER
		rangee.add_child(tete)
		tete.add_child(SelVue._anton(LIGNES[i][0], 34, Charte.IVOIRE))
		tete.add_child(SelVue._anton(str(rangees[i].size()), 40, Charte.IVOIRE_2))
		for rang: Array in rangees[i]: rangee.add_child(_joueur(app, rang[0], rang[1], couleur))
	Visuel.marquer(page)
	if Nation.xv_connu(app, nid).is_empty():
		page.ready.connect(func(): Nation._demander_xv.call_deferred(app.get_instance_id(), page.get_instance_id(), nid), CONNECT_ONE_SHOT)
	return page

static func _joueur(app: Control, p: Dictionary, numero: int, couleur: Color) -> Control:
	var col := C.v(1)
	col.name = "SelectionEquipeJoueur_" + str(p.get("id", "")).validate_node_name()
	col.custom_minimum_size.x = C.px(196)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var maillot: Control = Nation._maillot(app, p, numero, couleur)
	maillot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(maillot)
	var poste := SelVue._texte_ligne(str(p.get("pos", "")), Charte.IVOIRE_2, 18)
	poste.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(poste)
	var faits: Array = []
	if int(p.get("age", 0)) > 0: faits.append("%d ans" % int(p.age))
	if p.get("condition") != null: faits.append("%d %%" % roundi(float(p.condition)))
	if not faits.is_empty():
		var bas := SelVue._texte_ligne(" · ".join(faits), Charte.IVOIRE, 18)
		bas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(bas)
	return col
