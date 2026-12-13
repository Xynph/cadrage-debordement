'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),{spawnSync}=require('node:child_process');
const {test}=require('node:test');
const godot=process.env.CD_GODOT_EXE||process.env.CD_GODOT_EXECUTABLE;
test('Recrutement : présentations natives des rapports', {skip:!godot&&'SDK Godot absent : réception non exécutée'},()=>{
const root=fs.mkdtempSync(path.join(process.env.TEMP||require('node:os').tmpdir(),'cd-recruitment06-'));
const {context}=require('./monde-harness.cjs'),h=context(10606),decisions=require('../native/engine/decisions.cjs');
h.run(`{const p=managerPool()[0];S.manager.reports=[{id:'report-ui',playerId:p.id,name:'Émile D’Ávila — profil à comparer à nos solutions',pos:p.pos,family:p.fam,age:25,note:72,potential:81,salary:p.salary,price:p.price,grade:'B',season:1,week:0}];S.round=2;}`);
h.run("S.manager.reports.push({...S.manager.reports[0],id:'report-ui2',name:'Zoé — autre rapport daté',note:61,grade:'C'});");
h.prepareNativeProjection();
fs.writeFileSync(path.join(root,'model.json'),h.run('JSON.stringify({decisions:nativeDecisions(),clubLife:{},club:{id:S.club},squad:[],leagues:[],meta:{}})'));
const script=path.join(root,'recruitment.gd');fs.writeFileSync(script,`extends SceneTree
var failures: Array[String] = []
var checks := 0
class App extends Control:
 var model: Dictionary
 var management_ui: Dictionary = {}
 var accent := Color("a72436")
 func _clear_dialogs() -> void:
  for child in get_children():
   if child is AcceptDialog: remove_child(child); child.queue_free()
 func _prepare_dialog(d: AcceptDialog, _width: int) -> void: d.theme = load("res://theme.gd").paper()
func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
 checks += 1
 if not value: failures.append(message); printerr(message)
func settle() -> void:
 for i in 8: await process_frame
func run() -> void:
 var app := App.new()
 app.model = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_RECRUITMENT06_ROOT").path_join("model.json")))
 root.add_child(app); app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 # Accord de Léo via le directeur, 30/11 : la fenêtre « Construire l'effectif » (ScoutTabs en trois sous-onglets, sélecteur
 # ScoutReportPicker) est supprimée avec la page « Besoins, missions et rapports ». Les rapports se lisent un à un, dans le dossier
 # d'observation (même chemin que recruitment_canvas.open_report : dialog RecruitmentReport + scout_report). Mêmes contrôles de carte,
 # de sections, de source datée, de faits / avis / réserves et de largeur ; « sous-onglets » et « sélecteur » n'ont plus d'objet.
 var view = load("res://ui/decision_views.gd")
 var reports: Array = app.model.decisions.recruitment.reports
 check(reports.size() == 2,"Les deux rapports de la fixture sont présents")
 var dossier = func(index: int) -> AcceptDialog:
  app._clear_dialogs()
  var fenetre: Array = view.dialog(app,"Rapport d’observation","RecruitmentReport",920)
  view.scout_report(fenetre[1],reports[index])
  fenetre[0].popup_centered(Vector2i(920,580))
  return fenetre[0]
 var dialog: AcceptDialog = dossier.call(0)
 await settle()
 check(dialog != null,"Dossier d’observation présent")
 if dialog == null: quit(1); return
 check(dialog.find_children("ScoutReport_*","",true,false).size() == 1,"Un rapport présenté à la fois")
 var card: Control = dialog.find_child("ScoutReport_report-ui",true,false)
 check(card != null,"Rapport humain présenté en carte dédiée")
 if card != null:
  for section in ["ScoutObserved", "ScoutEstimates", "ScoutLimits", "ScoutSource", "ScoutFit"]:
   check(card.find_child(section,true,false) != null,"Section de rapport : " + section)
  var source: Label = card.find_child("ScoutSource",true,false)
  check(source.text.contains("Saison 2026-2027") and source.text.contains("suivi 0"),"Source du rapport datée sans inventer une semaine de calendrier")
  var evidence: TabContainer = card.find_child("ScoutEvidenceTabs",true,false)
  check(evidence != null and evidence.get_tab_count() == 3,"Faits, avis et réserves consultables sans empilement")
  for dimensions in [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]:
   root.size = dimensions; await settle()
   check(card.size.x <= dialog.size.x,"Carte contenue dans le dialogue")
  dialog = dossier.call(1); await settle()
  check(dialog.find_child("ScoutReport_report-ui2",true,false) != null,"Autre rapport accessible")
  check(dialog.find_child("ScoutReport_report-ui",true,false) == null,"Rapports non empilés après changement")
  dialog = dossier.call(0); await settle()
  check(dialog.find_child("ScoutReport_report-ui",true,false) != null,"Retour au premier rapport sans perte de données")
 app.queue_free(); await settle()
 print("Recrutement06 headless : ",checks," contrôles ; ",failures.size()," échec(s)")
 quit(0 if failures.is_empty() else 1)
`);
const result=spawnSync(godot,['--headless','--log-file',path.join(root,'godot-engine.log'),'--path',path.resolve(__dirname,'../native/godot'),'--script',script],{encoding:'utf8',windowsHide:true,timeout:60000,env:{...process.env,CD_RECRUITMENT06_ROOT:root}});
const log=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(root,'godot.log'),log);console.log(log);console.log('Preuves headless : '+root);if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);
});
