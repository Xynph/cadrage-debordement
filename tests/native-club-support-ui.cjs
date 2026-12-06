'use strict';
// Écran « Travail du club » (soutien) piloté par les vrais contrôles Godot, sur une carrière Monde préparée par Node
// (tests/helpers/support-ui-prepare.cjs : jour du premier match, un joueur blessé, rendez-vous du club réglés).
// Reprise du 15/11 (rouge 3 fois sur 4 avant). Causes traitées :
//  - un blessé injecté hors moteur ouvre son rendez-vous médical à la première commande acceptée (ici la réunion de
//    soutien) : le jeu bloque alors toute navigation et toute commande tant qu'il n'est pas réglé (comportement voulu) ;
//    la préparation le règle maintenant avant de rendre la sauvegarde ;
//  - nouvelle carrière « common » refusée (seul le mode Monde existe) et briefing demandé en pré-saison (aucune rencontre
//    à préparer : il faut être au jour d'un match) ;
//  - devis d'agent : l'engagement affiche les semaines payées du devis (29 en Monde), pas 34 en dur ;
//  - un moteur local arrêté laissait toutes les commandes silencieusement ignorées puis un bouton absent et 120 s
//    d'attente : la préparation tourne dans un processus à part (pas de cumul des moteurs) et le script s'arrête net,
//    avec un message, si le moteur est arrêté ou si le script dépasse 170 s.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXE||process.env.CD_GODOT_EXECUTABLE;if(!godot){console.log('SKIP native-club-support-ui.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE) ; réception native non exécutée.');process.exit(0);}const root=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'cd-support-ui-'));
// Sauvegarde Monde (jour du premier match, un blessé, rendez-vous réglés) préparée dans un processus à part.
const prep=spawnSync(process.execPath,['--max-old-space-size=2000',path.resolve(__dirname,'helpers/support-ui-prepare.cjs'),root],{encoding:'utf8',timeout:420000,maxBuffer:64*1024*1024});
if(prep.status!==0){console.log((prep.stdout||'')+(prep.stderr||''));throw new Error('Préparation de la sauvegarde Monde en échec (code '+prep.status+(prep.signal?', signal '+prep.signal:'')+').');}
const script=path.join(root,'support-reception.gd');fs.writeFileSync(script,`extends SceneTree
var app: Control
var failures: Array[String] = []
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok: failures.append(message); printerr(message)
func settle() -> void:
 for frame in 10: await process_frame
func wait_command() -> void:
 var deadline := Time.get_ticks_msec() + 45000
 while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
 # Un moteur local arrêté refuse toute commande sans jamais « attendre » : sans ce contrôle, la suite des vérifications
 # passerait sur des réponses périmées et le script finirait par planter sur un bouton absent.
 if app.bridge.child_pid <= 0 or app.connection_error:
  failures.append("Moteur local arrêté · " + str(app.last_error)); printerr("Moteur local arrêté · " + str(app.last_error)); quit(1); return
 check(not app.waiting and app.bridge.last_response_ok, "Commande réelle acceptée · " + str(app.last_error))
 await settle()
func command(id: String, payload: Dictionary = {}) -> void:
 app._command(id, payload); await wait_command()
func capture(name: String) -> void:
 if DisplayServer.get_name() == "headless": return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(OS.get_environment("CD_SUPPORT_CAPTURES").path_join(name+".png")) == OK, "Capture "+name)
func open_tab(index: int) -> Node:
 app._navigate("Travail du club"); await settle()
 var page: Node = app.body.find_child("CarnetSupport", true, false)
 check(page != null, "Écran Travail du club")
 if page != null:
  var tabs: TabContainer = page.find_child("SupportTabs", true, false)
  tabs.current_tab = index
 await settle()
 return page
func run() -> void:
 # Garde-fou : un contrôle manquant ne doit pas laisser Godot tourner jusqu'au délai du test.
 create_timer(170.0).timeout.connect(func() -> void:
  printerr("Délai du script dépassé"); quit(3))
 root.size = Vector2i(1280,720)
 app = load("res://main.tscn").instantiate(); root.add_child(app)
 var startup_deadline := Time.get_ticks_msec() + 45000
 while app.model.is_empty() and Time.get_ticks_msec() < startup_deadline: await process_frame
 await settle()
 # Carrière Monde préparée par Node (rendez-vous réglés, un blessé) : aucune nouvelle carrière ici.
 check(app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene") == null, "Départ sans rendez-vous du club en attente")
 # Pas d'« export » : il matérialise toute la sauvegarde Monde (~50 Mo) en texte, côté moteur puis côté Godot, soit
 # plusieurs centaines de Mo de plus sur une machine où le moteur local pèse déjà ~1,5 Go. Un instantané du moteur et
 # l'empreinte du fichier de sauvegarde suffisent à prouver que naviguer et lire des devis ne change rien.
 await command("snapshot")
 var before: int = app.model.hash()
 var disk: String = str(app.model.meta.dataDir).path_join("donnees.json")
 var bytes: String = FileAccess.get_sha256(disk)
 for dimensions in [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]:
  root.size = dimensions
  for index in 3:
   var page: Node = await open_tab(index)
   if page == null: continue
   var tabs: TabContainer = page.find_child("SupportTabs", true, false)
   check(tabs.get_tab_count() == 3 and tabs.size.y >= 250, "Trois onglets et contenu visible")
   check(page.size.x <= app.body.size.x + 2, "Carnet contenu en largeur")
   await capture("support-"+str(index)+"-"+str(dimensions.x))
 await command("snapshot")
 check(app.model.hash() == before and FileAccess.get_sha256(disk) == bytes, "Navigation et devis purs")
 # Décision de Léo (23/11) : aucun chiffre d'effet exact avant d'agir ; flèches et estimation du staff seulement.
 root.size = Vector2i(1280,720)
 var staff_page: Node = await open_tab(0)
 var interdits := ["→", "prévu", "+", "−"]
 var lus := 0
 for prefixe in ["SupportLienCondition_","SupportLienMoral_","SupportLienConfiance_","SupportLienGain_"]:
  for zone: Node in staff_page.find_children(prefixe + "*", "Control", true, false):
   lus += 1
   for enfant: Node in [zone] + zone.find_children("*", "Control", true, false):
    var lu: String = (enfant as Control).tooltip_text + (" " + (enfant as Label).text if enfant is Label else "")
    check(interdits.all(func(m: String): return not lu.contains(m)), "Aucun effet chiffré avant d'agir · " + str(zone.name) + " · " + lu)
 check(lus >= 6, "Jauges et gains du staff lus (" + str(lus) + ")")
 # Règle de Léo : chaque anneau, jauge, chiffre ou pastille ouvre l'écran qui le détaille (vrai clic, jamais de fenêtre).
 root.size = Vector2i(1920,1080)
 var liens := [["SupportLien_Condition","Effectif"],["SupportLien_Moral","Vestiaire"],["SupportLien_Confiance","Stratégie"],["SupportLien_Sous65","Effectif"],["SupportLien_Sous85","Effectif"],["SupportLienCondition_cohesion","Effectif"],["SupportLienMoral_cohesion","Vestiaire"],["SupportLienConfiance_cohesion","Stratégie"],["SupportLienJoueurs_cohesion","Effectif"],["SupportLienPlan_proteger","Préparation"],["SupportLienGain_proteger","Préparation"]]
 for lien: Array in liens:
  var depart: Node = await open_tab(0)
  var zone := depart.find_child(str(lien[0]), true, false) as Control if depart != null else null
  check(zone != null and zone.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "Lecture cliquable · " + str(lien[0]))
  if zone == null: continue
  var clic := InputEventMouseButton.new()
  clic.button_index = MOUSE_BUTTON_LEFT
  clic.pressed = true
  zone.gui_input.emit(clic)
  await settle()
  var fenetres := app.find_children("*", "Window", true, false).filter(func(w): return w.visible)
  check(app.route == str(lien[1]) and fenetres.is_empty(), "%s ouvre %s (écran : %s)" % [lien[0], lien[1], app.route])
  if str(lien[1]) == "Effectif": check(int(app.management_ui.roster.get("immersive_tab", 0)) == 1, str(lien[0]) + " : onglet Condition de l'effectif")
  if str(lien[1]) == "Préparation": check(int(app.management_ui.immersive_training.get("tab", 0)) == 1, str(lien[0]) + " : onglet Groupes de l'entraînement")
 app.management_ui.roster.immersive_tab = 0
 root.size = Vector2i(1280,720)
 var page: Node = await open_tab(0)
 var morale: int = app.model.clubLife.clubSupport.diagnostic.morale
 var meeting: Button = page.find_child("SupportMeeting_cohesion", true, false)
 # Plancher de la peau compacte : 28 px (game_skin.gd, G.button), plus 44 px.
 check(meeting != null and not meeting.disabled and meeting.custom_minimum_size.y >= 28, "Réunion réelle disponible · " + str(meeting != null and meeting.disabled) + " · " + str(meeting.custom_minimum_size if meeting != null else Vector2.ZERO))
 meeting.pressed.emit(); await wait_command()
 check(app.model.clubLife.clubSupport.diagnostic.morale == mini(98,morale+3), "Effet moral du vrai contrôle")
 page = await open_tab(0)
 check(page.find_child("SupportMeeting_cohesion",true,false).disabled,"Réunion verrouillée")
 page.find_child("SupportTraining_proteger",true,false).pressed.emit(); await wait_command()
 page = await open_tab(0)
 page.find_child("SupportBriefing_pack",true,false).pressed.emit(); await wait_command()
 check(app.model.clubLife.clubSupport.briefing.selected == "pack", "Briefing réel enregistré")
 page = await open_tab(1)
 # Aucun chiffre d'effet avant d'agir dans l'onglet Médical : ni « +8 », ni « −12 », ni infobulle chiffrée.
 var chiffre_effet := ""
 var onglet_medical: Control = page.find_child("SupportTabs", true, false).get_tab_control(1)
 for noeud: Node in onglet_medical.find_children("*", "Label", true, false) + onglet_medical.find_children("*", "Button", true, false):
  var texte := str(noeud.get("text")) + " " + str(noeud.get("tooltip_text"))
  for i in texte.length() - 1:
   if (texte[i] == "+" or texte[i] == "−") and texte[i + 1] >= "0" and texte[i + 1] <= "9": chiffre_effet = texte
 check(chiffre_effet.is_empty(), "Onglet Médical : aucun effet chiffré avant d'agir · " + chiffre_effet)
 # La liste médicale contient aussi les joueurs en reprise (sans blessure) : le choix de protocole ne concerne que les blessés.
 var injured: Dictionary = {}
 for candidate: Dictionary in app.model.clubLife.clubSupport.medical.players:
  if int(candidate.injury) > 0: injured = candidate; break
 check(not injured.is_empty(), "Le blessé préparé est présent : parcours médical obligatoire")
 if injured.is_empty():
  check(page.find_children("MedicalProtocol_*", "Button", true, false).is_empty(), "Aucun choix de protocole sans joueur blessé")
 else:
  # Clic direct : le premier suivi de la liste se choisit et se valide d'un seul clic (plus de sélecteur ni de bouton Confirmer).
  var picker: Button = page.find_child("MedicalProtocol_"+str(injured.id).replace(":","_")+"_"+str(app.model.clubLife.clubSupport.medical.protocols[0].key),true,false)
  check(picker != null and page.find_child("MedicalChoose_"+str(injured.id).replace(":","_"),true,false) == null, "Choix de protocole du blessé, sans bouton Confirmer")
  if picker != null:
   picker.pressed.emit(); await wait_command()
   var followed: Array = app.model.clubLife.clubSupport.medical.players.filter(func(x: Dictionary): return x.id == injured.id)
   check(not followed.is_empty() and followed[0].protocol == "prudent", "Protocole du contrôle médical")
 page = await open_tab(2)
 var selected: Dictionary = app.model.clubLife.clubSupport.agents.players[0]
 var q: Dictionary = selected.quotes.filter(func(x:Dictionary):return x.policy=="equilibre")[0]
 var proposal: Button = page.find_child("AgentPropose_"+str(int(q.years))+"_equilibre",true,false)
 check(proposal != null and not proposal.disabled,"Proposition réelle disponible")
 proposal.pressed.emit(); await wait_command()
 page = await open_tab(2)
 page.find_child("AgentConfirm_"+str(q.id).replace(":","_"),true,false).pressed.emit(); await settle()
 var bloc := app.find_child("ClubConfirmation",true,false)
 var texte := ""
 if bloc != null:
  for label in bloc.find_children("*","Label",true,false): texte += (label as Label).text + " "
 check(bloc != null and texte.contains("%d semaines payées par saison" % int(q.paidWeeks)),"Confirmation en place : prime et engagement (semaines payées du devis)")
 var ok := app.find_child("ClubConfirmationOk",true,false) as Button
 var non := app.find_child("ClubConfirmationAnnuler",true,false) as Button
 check(ok != null and non != null and non.text == "Annuler" and app.find_children("*","ConfirmationDialog",true,false).filter(func(d):return d.visible).is_empty(), "Choix en place, en français, sans fenêtre")
 await capture("signature")
 if ok != null: ok.pressed.emit(); await wait_command()
 check(app.model.clubLife.clubSupport.agents.history[0].status == "signed","Signature par la confirmation en place")
 var report := FileAccess.open(OS.get_environment("CD_SUPPORT_CAPTURES").path_join("report.json"),FileAccess.WRITE)
 report.store_string(JSON.stringify({"checks":checks,"failures":failures},"  ")); report.close()
 app.closing=true; app.timer.stop(); app.bridge.stop()
 var deadline := Time.get_ticks_msec()+5000
 while app.bridge.child_pid>0 and Time.get_ticks_msec()<deadline: await process_frame
 app.queue_free(); await settle()
 print("SUPPORT UI ",checks," contrôles ; ",failures.size()," échec(s)")
 quit(0 if failures.is_empty() else 1)
`);
const r=spawnSync(godot,[...(process.env.CD_SUPPORT_GRAPHICS==='1'?[]:['--headless']),'--log-file',path.join(root,'godot-live.log'),'--max-fps','120','--path',path.resolve(__dirname,'../native/godot'),'--script',script],{encoding:'utf8',windowsHide:true,timeout:200000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(root,'PrototypeGodot'),CD_SUPPORT_CAPTURES:root}});const log=(r.stdout||'')+(r.stderr||'');fs.writeFileSync(path.join(root,'godot.log'),log);fs.rmSync(path.join(root,'PrototypeGodot'),{recursive:true,force:true});console.log(log);console.log('Preuves support '+root);if(r.error){fs.rmSync(path.join(root,'PrototypeGodot'),{recursive:true,force:true});try{console.log(fs.readFileSync(path.join(root,'godot-live.log'),'utf8'));}catch{}throw r.error;}assert.equal(r.status,0,log);assert.match(log,/SUPPORT UI \d+ contrôles ; 0 échec\(s\)/);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);
