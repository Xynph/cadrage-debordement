extends RefCounted

const Vestiaire = preload("res://ui/contextual/locker_view.gd")

## Colonne NOTE de la ligne réellement affichée, avec la pastille ou le tiret.
static func _note(vue: Control, numero: int) -> String:
	var ligne := vue.find_child("Participant_%d" % numero, true, false)
	if ligne == null: return ""
	var nom := ligne.find_child("ParticipantName", true, false)
	if nom == null: return ""
	var cellule := nom.get_parent().get_child(-2)
	var textes := cellule.find_children("*", "Label", true, false)
	return str(textes[0].text) if textes.size() == 1 else ""

static func verifier(suite: SceneTree, model: Dictionary) -> void:
	var donnees := model.duplicate(true)
	var live: Dictionary = donnees.live
	suite.check(not live.lineup.is_empty() and not live.reserves.is_empty(), "Vestiaire · titulaire et remplaçant sur la feuille Monde")
	if live.lineup.is_empty() or live.reserves.is_empty(): return
	var titulaire := str(live.lineup[0].id)
	var reserve := str(live.reserves[0].id)
	var numero := int(live.numeros[reserve])
	# Une note historique connue, une note du jour pour le titulaire et aucune pour le remplaçant.
	donnees.clubLife.matchNotes.joueurs[reserve] = {"forme": [8.2]}
	live.direct.notes = {}
	live.direct.notes[titulaire] = {"note": 7.3}
	var causerie := {"phase": "pre", "participants": [
		{"id": titulaire, "number": 1, "group": "forwards"},
		{"id": reserve, "number": numero, "group": "forwards"}]}
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	suite.root.add_child(viewport)
	var vue := Vestiaire.new()
	vue.director = suite.app.find_child("ContextualDirector", true, false)
	viewport.add_child(vue)
	vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vue.update_frame(donnees, causerie)
	suite.check(_note(vue, numero) == "8,2", "Avant-match · dernière note connue du remplaçant")
	for phase: String in ["half", "post"]:
		causerie.phase = phase
		vue.update_frame(donnees, causerie)
		suite.check(_note(vue, numero) == "—", "%s · le joueur resté sur le banc est sans note" % phase)
		suite.check(_note(vue, 1) == "7,3", "%s · note du jour du titulaire" % phase)

	var ligne := vue.find_child("Participant_%d" % numero, true, false) as Button
	suite.check(ligne != null, "Vestiaire · ligne du remplaçant accessible")
	if ligne != null: ligne.pressed.emit()
	var ouvrir := vue.find_child("TalkPlayerFullSheet", true, false) as Button
	suite.check(ouvrir != null, "Vestiaire · la petite fenêtre propose la fiche complète")
	if ouvrir != null: ouvrir.pressed.emit()
	suite.check(vue.find_child("TalkPlayerSheetCanvas", true, false) != null, "Vestiaire · fiche complète ouverte avant redimensionnement")
	# La page peut être refaite pendant l’attente : viser le bouton « Retour » affiché à cette image.
	var premier_retour := vue.find_child("TalkPlayerSheetBack", true, false) as Button
	for image in 8:
		if premier_retour != null and premier_retour.has_focus(): break
		await suite.process_frame
		premier_retour = vue.find_child("TalkPlayerSheetBack", true, false) as Button
	suite.check(premier_retour != null and premier_retour.has_focus(), "Vestiaire · Retour reçoit le focus à l'ouverture")
	var ancienne_ui := vue.ui.get_instance_id()
	viewport.size = Vector2i(1920, 1080)
	for image in 8:
		if vue.ui.get_instance_id() != ancienne_ui: break
		await suite.process_frame
	suite.check(vue.ui.get_instance_id() != ancienne_ui, "Vestiaire · la salle a été reconstruite à la nouvelle taille")
	var page := vue.find_child("TalkPlayerSheet", true, false) as Control
	suite.check(page != null and str(page.get_meta("player_id", "")) == reserve and page.find_child("TalkPlayerSheetCanvas", true, false) != null, "Vestiaire · la même fiche complète reste ouverte")
	var retour := vue.find_child("TalkPlayerSheetBack", true, false) as Button
	for image in 8:
		if retour != null and retour.has_focus(): break
		await suite.process_frame
		retour = vue.find_child("TalkPlayerSheetBack", true, false) as Button
	suite.check(retour != null and retour.has_focus(), "Vestiaire · Retour au vestiaire conserve le focus clavier")
	if retour != null: retour.pressed.emit()
	for image in 8:
		if vue.find_child("TalkPlayerSheet", true, false) == null: break
		await suite.process_frame
	suite.check(vue.find_child("TalkPlayerSheet", true, false) == null and vue.find_child("TalkList", true, false) != null, "Retour · la fiche se ferme sur la causerie")
	viewport.queue_free()
