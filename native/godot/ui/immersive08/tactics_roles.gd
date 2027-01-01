extends RefCounted
## Tireurs et lanceur : consignes individuelles du XV (buteur, buteur de secours, lanceur en touche,
## jeu au pied d'occupation), sous-page de l'écran Composition (tactics_sous_pages.gd, jamais une fenêtre). Le moteur projette `tactics.roles`
## (native/engine/model.cjs, playerRolesView) et reçoit les choix par `set_tactics` avec `roles`.
## Premier choix de chaque liste : « Choix du staff » (celui que le staff juge le meilleur à ce rôle).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Visages = preload("res://ui/immersive08/tactics_visages.gd")
const PersonName = preload("res://ui/person_name.gd")

## Projection des rôles (vide si le moteur ne la donne pas).
static func view(model: Dictionary) -> Dictionary:
	var tactics: Variant = model.get("tactics", {})
	if not tactics is Dictionary: return {}
	var roles: Variant = tactics.get("roles", {})
	return _au_lancer(model, roles) if roles is Dictionary else {}

## La « Touche » du moteur mêle saut et lancer (un deuxième ligne à 88 peut lancer à 27) : la carte du lanceur
## montre le lancer de la fiche, meilleurs lanceurs d'abord. Affichage seul.
static func _au_lancer(model: Dictionary, projete: Dictionary) -> Dictionary:
	var vue: Dictionary = projete.duplicate(true)
	for role: Variant in vue.get("roles", []):
		if not role is Dictionary or str(role.get("id", "")) != "lanceur": continue
		role["attributeLabel"] = "Lancer"
		var lignes: Array = [role.get("staff"), role.get("chosen")]
		lignes.append_array(role.get("candidates", []))
		for p: Variant in lignes:
			if not p is Dictionary: continue
			p.erase("estimation")
			var q: Variant = _joueur(model, str(p.get("id", ""))).get("attributesV2")
			p["value"] = q.get("lineoutThrow") if q is Dictionary else null
		(role.get("candidates", []) as Array).sort_custom(func(a, b): return float(a.get("value") if a.get("value") != null else -1) > float(b.get("value") if b.get("value") != null else -1))
	return vue

static func _name(person: Variant) -> String:
	if not person is Dictionary or person.is_empty(): return "—"
	return PersonName.initial_and_surname(str(person.get("name", "")))

static func _value(person: Variant) -> String:
	if not person is Dictionary or person.get("value") == null: return "—"
	return str(int(person.get("value")))

## Jugement du staff (docs/jugement-staff-20261116.md) : avis du staff quand il s'écarte de la fiche,
## confiance du buteur hors de la normale, sang-froid quand il a été vu sous pression (fourchette).
static func _details(person: Variant) -> String:
	if not person is Dictionary: return ""
	var parts := PackedStringArray()
	var estimation: Variant = person.get("estimation")
	if estimation != null and person.get("value") != null and int(estimation) != int(person.get("value")):
		parts.append("avis du staff %d" % int(estimation))
	var confiance: Variant = person.get("confiance")
	if confiance is Dictionary and str(confiance.get("label", "Normale")) != "Normale":
		parts.append(str(confiance.get("label", "")))
	var sang_froid: Variant = person.get("sangFroid")
	if sang_froid is Dictionary:
		parts.append("sang-froid %d–%d" % [int(sang_froid.get("min", 0)), int(sang_froid.get("max", 0))])
	return "" if parts.is_empty() else " · " + " · ".join(parts)

## Membres du staff qui jugent, « P. Nom (poste) » : vide sans projection.
static func judges(model: Dictionary) -> PackedStringArray:
	var names := PackedStringArray()
	var avis: Variant = view(model).get("avis")
	if not avis is Dictionary: return names
	for key: String in ["arrieres", "avants"]:
		var judge: Variant = avis.get(key)
		if judge is Dictionary and not str(judge.get("name", "")).is_empty():
			var label := "%s (%s)" % [PersonName.initial_and_surname(str(judge.get("name", ""))), str(judge.get("roleLabel", ""))]
			if not names.has(label): names.append(label)
	return names

static func judge_text(model: Dictionary) -> String:
	return " · ".join(judges(model))

## Lignes de l'écran : pour chaque rôle, libellés de la liste (staff d'abord), identifiants
## (chaîne vide = choix du staff) et index retenu.
static func rows(model: Dictionary) -> Array:
	var result: Array = []
	for role: Variant in view(model).get("roles", []):
		if not role is Dictionary: continue
		var attribute := str(role.get("attributeLabel", ""))
		var staff: Variant = role.get("staff")
		var labels: Array = ["Choix du staff · %s (%s %s)%s" % [_name(staff), attribute, _value(staff), _details(staff)]]
		var ids: Array = [""]
		var chosen: Variant = role.get("chosen")
		var chosen_id := str(chosen.get("id", "")) if chosen is Dictionary else ""
		var selected := 0
		for person: Variant in role.get("candidates", []):
			if not person is Dictionary: continue
			labels.append("%s · %s · %s %s%s" % [_name(person), str(person.get("pos", "")), attribute, _value(person), _details(person)])
			ids.append(str(person.get("id", "")))
			if str(person.get("id", "")) == chosen_id: selected = ids.size() - 1
		# Joueur désigné hors du XV (blessé, remplaçant) : gardé dans la liste, signalé.
		if not chosen_id.is_empty() and selected == 0:
			labels.append("%s · hors du XV · %s %s" % [_name(chosen), attribute, _value(chosen)])
			ids.append(chosen_id)
			selected = ids.size() - 1
		result.append({"id": str(role.get("id", "")), "label": str(role.get("label", "")), "labels": labels, "ids": ids, "selected": selected,
			"player": chosen_id if not chosen_id.is_empty() else str(staff.get("id", "")) if staff is Dictionary else "", "outside": not chosen_id.is_empty() and not bool(role.get("inLineup", true))})
	return result

## Charge utile de `set_tactics` pour un choix (consignes d'équipe inchangées).
static func payload(model: Dictionary, role_id: String, player_id: String) -> Dictionary:
	var tactics: Dictionary = model.get("tactics", {}) if model.get("tactics") is Dictionary else {}
	return {"attack": tactics.get("attack", "equilibre"), "defense": tactics.get("defense", "equilibre"), "roles": {role_id: null if player_id.is_empty() else player_id}}

## Mise en garde du staff sur le buteur désigné (texte vide sans alerte).
static func warning(model: Dictionary) -> String:
	var alerte: Variant = view(model).get("alerte")
	if not alerte is Dictionary: return ""
	return "Le staff te met en garde : %s tire à %s au but, %s à %s. Sur une saison, l’écart se paie en points." % [str(alerte.get("name", "")), _value(alerte), str(alerte.get("staffName", "")), str(int(alerte.get("staffValue", 0)))]

## Joueur de l'effectif (visage, maillot) ; vide s'il n'y est pas.
static func _joueur(model: Dictionary, id: String) -> Dictionary:
	for person: Variant in model.get("squad", []):
		if person is Dictionary and str(person.get("id", "")) == id and not id.is_empty(): return person
	return {}

## Numéro porté sur la feuille, 0 hors de la feuille.
static func _numero(model: Dictionary, id: String) -> int:
	var feuille: Variant = model.get("selection")
	if feuille is Dictionary:
		for place: Variant in feuille.get("slots", []):
			if place is Dictionary and str(place.get("playerId", "")) == id: return int(place.get("slot", -1)) + 1
	return 0

## Joueur qui tient le rôle : le désigné, sinon le choix du staff.
static func _tenant(role: Dictionary) -> Dictionary:
	for cle: String in ["chosen", "staff"]:
		if role.get(cle) is Dictionary and not (role[cle] as Dictionary).is_empty(): return role[cle]
	return {}

## Concurrents montrés sous le tenant : [[joueur, identifiant envoyé]]. Le choix du staff d'abord s'il a été écarté (identifiant
## vide : le rôle lui est rendu), puis les meilleurs du XV à cette qualité. Buteur et buteur de secours ne se proposent pas l'un l'autre.
static func rivaux(model: Dictionary, role: Dictionary, n: int) -> Array:
	var liste: Array = []
	var vus: Array = [str(_tenant(role).get("id", ""))]
	if role.get("chosen") is Dictionary and role.get("staff") is Dictionary and str(role.staff.get("id", "")) not in vus:
		liste.append([role.staff, ""])
		vus.append(str(role.staff.id))
	for autre: Variant in view(model).get("roles", []):
		if autre is Dictionary and autre.get("id") != role.get("id") and str(autre.get("id", "")) in ["buteur", "secours"] and str(role.get("id", "")) in ["buteur", "secours"]: vus.append(str(_tenant(autre).get("id", "")))
	for p: Variant in role.get("candidates", []):
		if liste.size() >= n: break
		if p is Dictionary and str(p.get("id", "")) not in vus: liste.append([p, str(p.id)])
	return liste

const LARGE := 550.0
const ECART := 16.0
const HAUT_RIVAL := 92.0

## Quatre concurrents, trois quand une mise en garde prend de la place.
static func _nombre_rivaux(model: Dictionary) -> int:
	return 4 if warning(model).is_empty() else 3

static func _haut_carte(model: Dictionary) -> float:
	return 560.0 + _nombre_rivaux(model) * (HAUT_RIVAL + 8.0)

## Hauteur de la page (unités du gabarit) : le juge, les mises en garde, puis les quatre cartes.
static func hauteur(model: Dictionary) -> float:
	return _haut_cartes(model) + _haut_carte(model)

static func _haut_cartes(model: Dictionary) -> float:
	return 60.0 + (0.0 if warning(model).is_empty() else 76.0) + (0.0 if bool(view(model).get("editable", false)) else 48.0)

## Corps de la page : une grande carte par rôle (le joueur qui le tient, ses concurrents en un clic, tout le XV en liste).
## `on_choice` reçoit la charge utile de `set_tactics`.
static func body(model: Dictionary, on_choice: Callable) -> VBoxContainer:
	var box := C.v(0)
	box.name = "TacticsRolesBody"
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	page.custom_minimum_size = Vector2(C.px(2248), C.px(hauteur(model)))
	box.add_child(page)
	var editable := bool(view(model).get("editable", false))
	var judge := judge_text(model)
	if not judge.is_empty():
		var note := C.h(12)
		note.name = "TacticsRolesJudge"
		note.add_child(C.chip("AVIS DU STAFF", Charte.MORAL))
		note.add_child(C.label(judge, 24, Charte.IVOIRE_2, true, 600))
		page.add_child(note)
		D.place(note, Rect2(0, 0, 2248, 40))
	var y := 60.0
	var text := warning(model)
	if not text.is_empty():
		var bande := D.rect(page, Rect2(0, y, 2248, 60), Charte.VOILE_DORE, Charte.RAYON_PETIT)
		var icone := C.icon("warning", 30, C.ALERT)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bande.add_child(icone)
		D.place(icone, Rect2(20, 15, 30, 30))
		D.text(bande, 66, 39, text, 25, C.ALERT, 700, 2160).name = "TacticsRolesWarning"
		y += 76.0
	if not editable:
		D.text(page, 0, y + 30, "Les tireurs et le lanceur se désignent avant le coup d’envoi.", 25, C.MUTED, 600, 2200)
		y += 48.0
	var bruts: Array = view(model).get("roles", []).filter(func(r: Variant) -> bool: return r is Dictionary)
	var lignes := rows(model)
	for i in lignes.size():
		_carte(model, page, Rect2(i * (LARGE + ECART), y, LARGE, _haut_carte(model)), bruts[i], lignes[i], editable, on_choice)
	return box

static func _carte(model: Dictionary, page: Control, zone: Rect2, role: Dictionary, row: Dictionary, editable: bool, on_choice: Callable) -> void:
	var carte := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "TacticsRoleRow_" + str(row.id)
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	var tenant := _tenant(role)
	var id := str(tenant.get("id", ""))
	var choisi: bool = int(row.selected) != 0
	B.texte(carte, 24, 52, str(row.label), 37, Charte.IVOIRE, 800, LARGE - 48)
	# Qui l'a choisi, puis ce que le staff a vu de lui.
	var x := 24.0
	if row.outside: x += Visages.etiquette(carte, x, 72, "Hors du XV", B.ORANGE) + 8.0
	else: x += Visages.etiquette(carte, x, 72, "Ton choix" if choisi else "Choix du staff", Charte.DORE if choisi else B.VERT) + 8.0
	var confiance: Variant = tenant.get("confiance")
	if confiance is Dictionary and str(confiance.get("label", "Normale")) != "Normale":
		x += Visages.etiquette(carte, x, 72, str(confiance.label), Charte.CONFIANCE) + 8.0
	var sang: Variant = tenant.get("sangFroid")
	if sang is Dictionary:
		var mot := "Sang-froid %d–%d" % [int(sang.get("min", 0)), int(sang.get("max", 0))]
		if x + B.largeur(mot, 24) + 36.0 < LARGE - 16.0: Visages.etiquette(carte, x, 72, mot, Charte.IVOIRE)
	var joueur := _joueur(model, id)
	var valeur: Variant = tenant.get("value")
	var teinte := Charte.couleur_attribut(valeur)
	Visuel.portrait(carte, Rect2(24, 134, 210, 210), joueur, Charte.DORE if choisi else Charte.VERT_CLAIR, true)
	var numero := _numero(model, id)
	if numero > 0 and model.get("club") is Dictionary: Visages.maillot(model, carte, Rect2(252, 130, 118, 118), numero)
	B.texte(carte, 458, 218, _value(tenant), 96, teinte, 900, 160, HORIZONTAL_ALIGNMENT_CENTER).name = "TacticsRoleValeur_" + str(row.id)
	B.texte(carte, 458, 252, str(role.get("attributeLabel", "")), 25, Charte.IVOIRE_2, 700, 176, HORIZONTAL_ALIGNMENT_CENTER)
	D.bar(carte, Rect2(256, 276, 270, 12), float(valeur) if valeur != null else 0.0, teinte)
	var estimation: Variant = tenant.get("estimation")
	if estimation != null and valeur != null and int(estimation) != int(valeur):
		B.texte(carte, 256, 328, "Avis du staff", 25, Charte.IVOIRE_2, 600, 180)
		B.texte(carte, 526, 328, str(int(estimation)), 31, Charte.couleur_attribut(estimation), 800, 80, HORIZONTAL_ALIGNMENT_RIGHT)
	Visages.serrer(B.texte(carte, 24, 394, Kit.casse(str(tenant.get("name", "Personne"))), 39, Charte.IVOIRE, 800, LARGE - 48))
	B.texte(carte, 24, 428, str(tenant.get("pos", "")), 25, Charte.IVOIRE_2, 600, LARGE - 48)
	D.line(carte, Vector2(16, 448), Vector2(LARGE - 16, 448), Color(Charte.FILET, .9), 2)
	var autres := rivaux(model, role, _nombre_rivaux(model))
	for i in autres.size():
		_rival(model, carte, Rect2(16, 464 + i * (HAUT_RIVAL + 8.0), LARGE - 32, HAUT_RIVAL), role, autres[i], i, editable, on_choice)
	var choice := OptionButton.new()
	choice.name = "TacticsRole_" + str(row.id)
	choice.accessibility_name = row.label
	for label: String in row.labels: choice.add_item(label)
	choice.select(int(row.selected))
	choice.disabled = not editable
	load("res://ui/reglages_images.gd").habiller_liste(choice, 0)
	choice.fit_to_longest_item = false
	choice.clip_text = true
	choice.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for look: String in ["normal", "hover", "pressed", "disabled"]: choice.add_theme_stylebox_override(look, C.box(Charte.PANNEAU_3, Charte.FILET, Charte.RAYON_PILULE, 16))
	# Le tenant est déjà en grand au-dessus : la liste fermée dit ce qu'elle ouvre.
	choice.text = "Tout le XV"
	var ids: Array = row.ids
	var role_id: String = row.id
	choice.item_selected.connect(func(index: int): on_choice.call(payload(model, role_id, str(ids[index]))))
	carte.add_child(choice)
	D.place(choice, Rect2(16, zone.size.y - 84, LARGE - 32, 64))

## Concurrent : un clic lui donne le rôle.
static func _rival(model: Dictionary, carte: Control, zone: Rect2, role: Dictionary, rival: Array, i: int, editable: bool, on_choice: Callable) -> void:
	var p: Dictionary = rival[0]
	var role_id := str(role.get("id", ""))
	var envoi := str(rival[1])
	var ligne: Control
	if editable:
		ligne = B.zone_ligne(carte, zone, "TacticsRoleRival_%s_%d" % [role_id, i], "%s · %s" % [str(role.get("label", "")), str(p.get("name", ""))], func(): on_choice.call(payload(model, role_id, envoi)), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	else: ligne = D.rect(carte, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	Visuel.portrait(ligne, Rect2(12, 10, 72, 72), _joueur(model, str(p.get("id", ""))), Charte.FILET, true)
	Visages.serrer(B.texte(ligne, 102, 42, Kit.casse(_name(p)), 29, Charte.IVOIRE, 700, zone.size.x - 220))
	Visages.serrer(B.texte(ligne, 102, 74, "Choix du staff" if envoi.is_empty() else str(p.get("pos", "")), 24, B.VERT if envoi.is_empty() else Charte.IVOIRE_2, 600, zone.size.x - 220))
	var teinte := Charte.couleur_attribut(p.get("value"))
	B.texte(ligne, zone.size.x - 20, 50, _value(p), 40, teinte, 800, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	D.bar(ligne, Rect2(zone.size.x - 100, 66, 80, 7), float(p.get("value")) if p.get("value") != null else 0.0, teinte)
