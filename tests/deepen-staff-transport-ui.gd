extends SceneTree
const Career = preload("res://ui/staff_career_view.gd")
class Transport extends Node:
	signal model_changed(model: Dictionary)
	signal command_failed(message: String)
	var last_response_ok := false
class Host extends Control:
	var management_ui := {}
	var model := {"clubLife":{"staffEmployment":{}}}
	var waiting := false
	var last_command := ""
	var bridge: Transport
	var synchronous_failure := false
	var envois := 0
	var charge: Dictionary = {}
	func _clear_dialogs() -> void:
		for child in get_children():
			if child is Window: remove_child(child); child.queue_free()
	func _prepare_dialog(dialog: AcceptDialog,width: int) -> void: dialog.size=Vector2i(width,540)
	func _command(command: String,_payload: Dictionary) -> bool:
		last_command=command; waiting=true; envois+=1; charge=_payload.duplicate(true)
		if synchronous_failure: waiting=false; bridge.command_failed.emit("Processus arrêté");return false
		return true
var failures: Array[String]=[]
func check(value: bool,text: String) -> void:
	if not value:failures.append(text);printerr("FAIL: "+text)
func _initialize() -> void:call_deferred("run")
## Le contrat est une sous-page du Staff depuis le 19/11/2026 (jamais de fenêtre) : on construit la page elle-même, neuve à chaque
## ouverture comme le fait la navigation ; « fermer » la retire.
func contrat(app: Host,person: Dictionary,data: Dictionary,renew: bool) -> void:
	var ancienne := app.get_node_or_null("PageContrat")
	if ancienne != null: app.remove_child(ancienne);ancienne.free()
	var page:=VBoxContainer.new();page.name="PageContrat";app.add_child(page)
	Career.contrat_page(app,page,person,data,renew,func():
		if is_instance_valid(page) and page.get_parent()!=null: page.get_parent().remove_child(page);page.queue_free())
## Comme la coque (main_moteur.gd) : chaque réponse ou refus est transmis au suivi des contrats.
func reponse(app: Host,model: Dictionary) -> void:
	app.waiting=false;Career.contract_response(app,app.last_command,true,model)
func echec(app: Host,coupure: bool=false) -> void:
	app.waiting=false;Career.contract_response(app,app.last_command,false,app.model,coupure)
func submit(app: Host,person: Dictionary,data: Dictionary,renew: bool,years: int) -> void:
	var avant:=app.envois
	contrat(app,person,data,renew)
	var field: OptionButton=app.find_child("StaffContractYears",true,false)
	for i in field.item_count:
		if int(field.get_item_metadata(i))==years:field.select(i);field.item_selected.emit(i)
	var button: Button=app.find_child("StaffContractConfirm",true,false)
	check(not button.disabled,"Le contrat de %s peut être confirmé" % person.id)
	button.pressed.emit();await process_frame
	check(app.envois==avant+1,"La signature de %s est réellement envoyée" % person.id)
	var paye: bool=app.model.clubLife.staffEmployment.get("enabled",false)
	var attendue: String=("staff_employment_renew" if renew else "staff_employment_hire") if paye else ("staff_renew" if renew else "staff_hire")
	# Contrat du moteur (staff-employment.cjs) : exactement ces champs et ces types, aucun autre.
	var cle:="staffId" if renew else "candidateId"
	var champs:=["confirmed","context",cle,"years"]
	if paye: champs.append("salary")
	champs.sort()
	# Clés en texte, comme le moteur les reçoit (certaines sont posées en StringName).
	var recus: Array=app.charge.keys().map(func(k: Variant) -> String: return str(k))
	recus.sort()
	check(app.last_command==attendue and recus==champs and typeof(app.charge.confirmed)==TYPE_BOOL and app.charge.confirmed and app.charge.context==data.context
		and typeof(app.charge.years)==TYPE_INT and app.charge.years==years and typeof(app.charge[cle])==TYPE_STRING and app.charge[cle]==str(person.id)
		and (not paye or (typeof(app.charge.salary)==TYPE_INT and app.charge.salary==500)),
		"La commande %s part confirmée, pour la bonne personne, la durée et le salaire choisis, sans autre champ : %s" % [attendue,str(app.charge)])
func run() -> void:
	var app:=Host.new();app.bridge=Transport.new();app.add_child(app.bridge);root.add_child(app)
	var person: Dictionary={"id":"proof:mentor","name":"Mentor témoin","role":"coach","minYears":1,"maxYears":3}
	var data: Dictionary={"context":{"season":1,"week":0,"club":0}}
	var models:=app.bridge.model_changed.get_connections().size()
	var errors:=app.bridge.command_failed.get_connections().size()
	for attempt in 3:
		await submit(app,person,data,false,2)
		echec(app);app.bridge.command_failed.emit("Processus arrêté")
		check(not app.has_meta("staff_contract_observer"),"Pas de suivi resté après panne "+str(attempt))
		check(app.bridge.model_changed.get_connections().size()==models,"Pas d’observateur modèle accumulé après panne "+str(attempt))
		check(app.bridge.command_failed.get_connections().size()==errors,"Pas d’observateur erreur accumulé après panne "+str(attempt))
	contrat(app,person,data,false)
	var apres_pannes: OptionButton=app.find_child("StaffContractYears",true,false)
	check(int(apres_pannes.get_item_metadata(apres_pannes.selected))==2,"Deux saisons conservées après les trois pannes")
	app._clear_dialogs();await process_frame
	# Coupure sur un brouillon neuf : la signature attend le modèle restauré, sans pouvoir être renvoyée, puis un modèle sans contrat la refuse.
	app.management_ui.erase("staff_contract_drafts")
	await submit(app,person,data,false,2);echec(app,true)
	contrat(app,person,data,false)
	check((app.find_child("StaffContractConfirm",true,false) as Button).disabled,"Signature en attente du modèle restauré : pas de second envoi")
	app._clear_dialogs();await process_frame
	app.last_command="snapshot";app.bridge.last_response_ok=true;reponse(app,{"snapshot":true,"club":{"id":0}})
	check(app.management_ui.staff_contract_drafts.has("proof:mentor:hire"),"Un snapshot de reconnexion ne valide pas une signature")
	check(not app.has_meta("staff_contract_observer"),"Le modèle restauré solde la signature en attente")
	contrat(app,person,data,false)
	var field: OptionButton=app.find_child("StaffContractYears",true,false)
	check(int(field.get_item_metadata(field.selected))==2,"Deux saisons conservées après trois pannes et snapshot")
	var reessai: Button=app.find_child("StaffContractConfirm",true,false)
	check(app.find_child("StaffContractRetryNotice",true,false)!=null and not reessai.disabled,"Après la coupure sans contrat retrouvé, le réessai est annoncé et accessible")
	app._clear_dialogs();await process_frame
	app.synchronous_failure=true;await submit(app,person,data,false,2)
	check(app.bridge.model_changed.get_connections().size()==models and app.bridge.command_failed.get_connections().size()==errors and not app.has_meta("staff_contract_observer"),"Refus synchrone sans observateur résiduel")
	app.synchronous_failure=false
	await submit(app,person,data,false,2)
	app.bridge.last_response_ok=true
	var ack: Dictionary={"meta":{"staffCareerAction":{"command":"staff_hire","staffId":"proof:mentor"}},"clubLife":{"staffCareer":{"context":data.context,"teams":[{"id":0,"members":[{"id":"proof:mentor","clubId":0,"contractEnd":1}]}]}}}
	reponse(app,ack)
	check(app.management_ui.staff_contract_drafts.has("proof:mentor:hire"),"Un accusé avec mauvaise échéance conserve la saisie")
	ack.clubLife.staffCareer.teams[0].members[0].contractEnd=2
	await submit(app,person,data,false,2);ack.clubLife.staffCareer.context={"season":1,"week":1,"club":0};reponse(app,ack)
	check(app.management_ui.staff_contract_drafts.has("proof:mentor:hire"),"Accusé d’un autre contexte conserve la saisie")
	ack.clubLife.staffCareer.context=data.context
	await submit(app,person,data,false,2);ack.meta.staffCareerAction.staffId="proof:other";reponse(app,ack)
	check(app.management_ui.staff_contract_drafts.has("proof:mentor:hire"),"Accusé d’une autre personne conserve la saisie")
	ack.meta.staffCareerAction.staffId="proof:mentor"
	await submit(app,person,data,false,2);reponse(app,ack)
	check(not app.management_ui.staff_contract_drafts.has("proof:mentor:hire"),"Accusé cohérent de la bonne personne efface le brouillon")
	person.minYears=3
	await submit(app,person,data,true,3);ack.meta.staffCareerAction.command="staff_renew";ack.clubLife.staffCareer.teams[0].members[0].contractEnd=3;reponse(app,ack)
	check(not app.management_ui.staff_contract_drafts.has("proof:mentor:renew"),"Prolongation cohérente efface son brouillon")
	person.id="proof:paid";person.minYears=1
	app.model.clubLife.staffEmployment={"enabled":true,"context":data.context,"own":[],"candidates":[{"id":"proof:paid","salary":500}],"remainingCurrentSeason":29,"weeksPerSeason":29}
	var financial: Dictionary={"meta":{"staffEmploymentAction":{"command":"staff_employment_hire"}},"clubLife":{"staffCareer":{"context":data.context,"teams":[{"id":0,"members":[{"id":"proof:paid","clubId":0,"contractEnd":2}]}]},"staffEmployment":{"context":data.context,"own":[{"id":"proof:paid","employed":true,"paidSalary":250,"contractEnd":2}]}}}
	await submit(app,person,data,false,2);reponse(app,financial)
	check(app.management_ui.staff_contract_drafts.has("proof:paid:hire"),"Mauvais salaire financier ne valide pas le devis")
	financial.clubLife.staffEmployment.own[0].paidSalary=500
	await submit(app,person,data,false,2);reponse(app,financial)
	check(not app.management_ui.staff_contract_drafts.has("proof:paid:hire"),"Accusé financier cohérent valide le contrat rémunéré")
	check(app.bridge.model_changed.get_connections().size()==models and app.bridge.command_failed.get_connections().size()==errors and not app.has_meta("staff_contract_observer"),"Aucune connexion conservée après les accusés")
	print("DEEPEN_STAFF_TRANSPORT_UI: "+str(failures.size())+" échec(s)")
	app.free();quit(0 if failures.is_empty() else 1)
