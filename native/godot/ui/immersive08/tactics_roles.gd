extends RefCounted
## Tireurs et lanceur : consignes individuelles du XV (buteur, buteur de secours, lanceur en touche,
## jeu au pied d'occupation), sous-page de l'écran Composition (tactics_sous_pages.gd, jamais une fenêtre). Le moteur projette `tactics.roles`
## (native/engine/model.cjs, playerRolesView) et reçoit les choix par `set_tactics` avec `roles`.
## Premier choix de chaque liste : « Choix du staff » (celui que le staff juge le meilleur à ce rôle).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const PersonName = preload("res://ui/person_name.gd")

## Projection des rôles (vide si le moteur ne la donne pas).
static func view(model: Dictionary) -> Dictionary:
	var tactics: Variant = model.get("tactics", {})
	if not tactics is Dictionary: return {}
	var roles: Variant = tactics.get("roles", {})
	return roles if roles is Dictionary else {}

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

static func _portrait(model: Dictionary, id: String) -> Control:
	for person: Variant in model.get("squad", []):
		if person is Dictionary and str(person.get("id", "")) == id and not id.is_empty(): return G.portrait(int(person.get("portraitIndex", 0)), C.px(80), person)
	return C.icon("people", 48, Charte.IVOIRE_3)

## Corps de la page : une carte par rôle (visage du joueur désigné, rôle, liste des candidats). `on_choice` reçoit la charge
## utile de `set_tactics`.
static func body(model: Dictionary, on_choice: Callable) -> VBoxContainer:
	var box := C.v(12)
	box.name = "TacticsRolesBody"
	var editable := bool(view(model).get("editable", false))
	var judge := judge_text(model)
	if not judge.is_empty():
		var note := C.h(12)
		note.name = "TacticsRolesJudge"
		note.add_child(C.chip("AVIS DU STAFF", Charte.MORAL))
		note.add_child(C.label(judge, 21, Charte.IVOIRE_2, true, 600))
		box.add_child(note)
	for row: Dictionary in rows(model):
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PETIT, 12))
		box.add_child(card)
		var line := C.h(24)
		line.name = "TacticsRoleRow_" + row.id
		card.add_child(line)
		var face := _portrait(model, str(row.player))
		face.custom_minimum_size = Vector2(C.px(80), C.px(80))
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(face)
		var caption := C.wrap(row.label, 28, C.IVORY, true, 800)
		caption.custom_minimum_size.x = C.px(330)
		caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(caption)
		var choice := OptionButton.new()
		choice.name = "TacticsRole_" + row.id
		choice.accessibility_name = row.label
		for label: String in row.labels: choice.add_item(label)
		choice.select(int(row.selected))
		choice.disabled = not editable
		load("res://ui/reglages_images.gd").habiller_liste(choice, 0)
		choice.custom_minimum_size.y = maxi(25, C.px(60))
		for look: String in ["normal", "hover", "pressed", "disabled"]: choice.add_theme_stylebox_override(look, C.box(Charte.PANNEAU_3, Charte.FILET, Charte.RAYON_PILULE, 16))
		choice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ids: Array = row.ids
		var role_id: String = row.id
		choice.item_selected.connect(func(index: int): on_choice.call(payload(model, role_id, str(ids[index]))))
		line.add_child(choice)
		if row.outside:
			var hors := C.chip("HORS DU XV", Charte.INTENSIF)
			hors.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(hors)
	var text := warning(model)
	if not text.is_empty():
		var alert := C.wrap(text, 22, C.ALERT, false, 700)
		alert.name = "TacticsRolesWarning"
		box.add_child(alert)
	if not editable:
		box.add_child(C.wrap("Les tireurs et le lanceur se désignent avant le coup d’envoi.", 20, C.MUTED))
	return box
