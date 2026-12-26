'use strict';
// These synthetic fixtures exercise validation only. They are never Windows proof.
const test=require('node:test'),assert=require('node:assert/strict'),path=require('node:path');
const {spawnSync}=require('node:child_process');
const python=process.env.PYTHON||(process.platform==='win32'?'python':'python3');
const prelude=String.raw`
import importlib.util, pathlib, tempfile, zipfile, json, hashlib, stat, copy, atexit, shutil
spec=importlib.util.spec_from_file_location('windows_package', ${JSON.stringify(path.resolve(__dirname,'../ci/windows-package.py'))})
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
tmp=pathlib.Path(tempfile.mkdtemp(prefix='windows-package-unit-'))
atexit.register(shutil.rmtree,tmp,ignore_errors=True)
commit='a'*40; tree='b'*40; prefix='RugbyLegacy27-PrototypeGodot'
files={'RugbyLegacy27.exe':b'MZ-unit-fixture-not-an-executable','runtime/node.exe':b'unit-runtime', 'engine/worker.cjs':b'unit-worker','Licences/notice.txt':b'unit-notice'}
manifest={'sourceCommit':commit,'sourceTree':tree,'files':{p:{'sha256':hashlib.sha256(v).hexdigest(),'bytes':len(v)} for p,v in files.items()}}
def archive(entries=None, doc=None):
    dest=tmp/'fixture.zip'
    with zipfile.ZipFile(dest,'w') as z:
        for name,data in (entries or [(prefix+'/'+p,v) for p,v in files.items()]):z.writestr(name,data)
        z.writestr(prefix+'/manifest-build.json',json.dumps(doc or manifest))
    return dest
def refused(fn, reason=None):
    try:fn()
    except (ValueError, OSError, KeyError) as error:
        if reason:assert reason.lower() in str(error).lower(),str(error)
    else:raise AssertionError('Hostile or partial fixture was accepted')
exe='C:/QA Relocated/game/RugbyLegacy27.exe'
qa={'passed':True,'mode':'fresh','checks':50,'failures':[],'native_display':'headless','executable':exe,'data_dir':'C:/QA Evidence/private/PrototypeGodot','season':2,'pid':10,'engine_pid':11,'coach':{'starts':0,'ends':0,'voice_available':True,'voice_muted':True,'player_present':True},'layout':[]}
literal={'id':'unit-question','season':1,'week':1,'club':29,'answerId':'r4','questionText':'Exact unit question?','answerText':'Exact selected unit reply.','journalist':{'id':'unit-journalist','name':'Unit Reporter','outlet':'Unit Paper'}}
qa['coach']['observation']='From QA startup through coach destruction'
qa.update(journey={'day_advances':210,'matches_started':30,'matches_finished':30,'weeks_closed':30,'meeting_commands':20,'interseason_reached':True,'season_two_reached':True},systems={'passed':True},native06={'passed':True},press_literals=[{'expected':copy.deepcopy(literal),'archived':copy.deepcopy(literal)} for _ in range(2)])
def driver_ack(mode):
 chain=['res://windows_qa/windows-resume.gd']
 if mode=='graphics-smoke':chain.insert(0,'res://windows_qa/windows-graphics-smoke.gd')
 return {'schema':'oval-windows-driver-v1','mode':mode,'script_chain':chain,'entry_scene':'res://windows_qa/entry.tscn','pid':10,'executable':exe,'data_dir':qa['data_dir'],'exported':True}
capture_names=['01-reception-2560.png','02-effectif-2560.png','03-calendrier-2560.png','04-finances-2560.png','05-runtime-info-2560.png']
def graphics_runtime():
 return {'renderer':'gl_compatibility','adapter':'ANGLE unit adapter','vendor':'Unit vendor','api_version':'OpenGL ES 3.0 ANGLE unit','argv':[],'max_fps':10,'vsync_mode':0}
def graphics_process():
 return {'systemRoot':'C:/Windows','argv':['--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--disable-vsync','--max-fps','10'],'loadedModules':[{'name':name,'path':'C:/Windows/System32/'+name,'sha256':'f'*64} for name in ('d3d11.dll','dxgi.dll')]}
def resume_report():
 r=copy.deepcopy(qa)
 r.update(mode='resume',driver_ack=driver_ack('resume'),native_display='Windows',platform='Windows',audio_driver='Dummy',runtime_info=graphics_runtime(),graphics={'passed':True,'window':[2560,1440],'captures':[{'path':'C:/QA Evidence/resume/'+name,'sha256':'e'*64} for name in capture_names]},before={'state_matches':True,'citations_match':True,'profile_bytes_match':True,'rng_file_unchanged':True,'press_literals_match':True,'seed_loaded':123},save_probe={'state_matches':True,'rng_matches_loaded':True,'seed_saved':123},first_mutations=[{'command':'save'}])
 return r
`;
function check(name,body){test(name,()=>{const r=spawnSync(python,['-c',prelude+'\n'+body],{encoding:'utf8',timeout:15000});assert.equal(r.status,0,(r.stdout||'')+(r.stderr||''));});}
check('official manifest maps every archived file and source commit',`r=m.verify_archive(archive(),commit);assert r['manifest']['sourceTree']==tree;assert r['files']==len(files)`);
check('archive refuses QA override even when listed honestly in the manifest',`data=b'[application]\\nrun/main_loop_type="WindowsGraphicsSmoke"\\n';files['override.cfg']=data;manifest['files']['override.cfg']={'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data)};refused(lambda:m.verify_archive(archive(),commit),'override')`);
for(const bad of ['../escape','/absolute','C:/drive','runtime/../escape','runtime\\node.exe','runtime/NUL.txt','runtime/node.exe.','runtime/node.exe:ads']){
 check('archive refuses Windows path '+bad,`refused(lambda:m.verify_archive(archive([(prefix+'/good',b'x'),(${JSON.stringify(bad)},b'x')]),commit))`);
}
check('archive refuses casefold duplicates',`entries=[(prefix+'/'+p,v) for p,v in files.items()]+[(prefix+'/RUNTIME/Node.exe',b'x')];refused(lambda:m.verify_archive(archive(entries),commit),'duplicate')`);
check('archive refuses symbolic links',`z=archive();
with zipfile.ZipFile(z,'a') as out:
 i=zipfile.ZipInfo(prefix+'/link');i.create_system=3;i.external_attr=(stat.S_IFLNK|0o777)<<16;out.writestr(i,'runtime/node.exe')
refused(lambda:m.verify_archive(z,commit),'link')`);
check('archive refuses omitted, extra and SHA-forged files',`for kind in ['missing','extra','sha']:
 entries=[(prefix+'/'+p,v) for p,v in files.items()]
 if kind=='missing':entries.pop()
 if kind=='extra':entries.append((prefix+'/unexpected.dll',b'x'))
 if kind=='sha':entries[0]=(entries[0][0],b'forged')
 refused(lambda:m.verify_archive(archive(entries),commit))`);
check('archive refuses wrong or missing source provenance',`for field in ['sourceCommit','sourceTree']:
 doc=copy.deepcopy(manifest);doc[field]='invalid';refused(lambda:m.verify_archive(archive(doc=doc),commit))
refused(lambda:m.verify_archive(archive(),'c'*40),'source')`);
check('safe extraction and exact tree verification reject modified files',`z=archive();receipt=m.verify_archive(z,commit);root=m.extract_archive(z,tmp/'extracted',commit);m.verify_tree(root,receipt['manifest'],{});(root/'runtime/node.exe').write_bytes(b'changed');refused(lambda:m.verify_tree(root,receipt['manifest'],{}),'sha')`);
check('QA extras require explicit digest and cannot overwrite a manifest file',`r=m.verify_archive(archive(),commit);root=m.extract_archive(tmp/'fixture.zip',tmp/'game',commit);extra=root/'opengl32.dll';extra.write_bytes(b'QA-only');refused(lambda:m.verify_tree(root,r['manifest'],{}));allowed={'opengl32.dll':{'bytes':7,'sha256':hashlib.sha256(b'QA-only').hexdigest()}};m.verify_tree(root,r['manifest'],allowed);refused(lambda:m.verify_tree(root,r['manifest'],{'runtime/node.exe':allowed['opengl32.dll']}),'overwrite')`);
check('fresh QA requires correct executable, successful checks and season two',`m.validate_qa_report(qa,exe,'fresh')
for key,value in [('executable','C:/wrong.exe'),('passed',False),('season',1),('failures',['failed']),('checks',0),('mode','resume')]:
 bad=copy.deepcopy(qa);bad[key]=value;refused(lambda:m.validate_qa_report(bad,exe,'fresh'))`);
check('fresh receipt refuses early season-two success without actual season and literal quote evidence',`for key in ['journey','press_literals','systems','native06']:
 bad=copy.deepcopy(qa);bad.pop(key,None);refused(lambda:m.validate_qa_report(bad,exe,'fresh'))`);
check('literal quote receipt rejects missing words, changed reply and truncated season',`for kind in ['empty','different','count']:
 bad=copy.deepcopy(qa)
 if kind=='empty':bad['press_literals'][0]['expected']['answerText']='';bad['press_literals'][0]['archived']['answerText']=''
 if kind=='different':bad['press_literals'][0]['archived']['answerText']='Catalogue reconstruction'
 if kind=='count':bad['journey']['matches_finished']=1
 refused(lambda:m.validate_qa_report(bad,exe,'fresh'))`);
check('resume cannot substitute fresh or headless for graphical proof',`refused(lambda:m.validate_qa_report(qa,exe,'resume'))
bad=copy.deepcopy(qa);bad['mode']='resume';refused(lambda:m.validate_qa_report(bad,exe,'resume'),'graphics')`);
check('guide audio activity after the voice is cut, or missing packaged recordings, invalidates QA',`for key,value in [('starts',1),('ends',1),('voice_muted',False),('voice_available',False),('player_present',False)]:
 bad=copy.deepcopy(qa);bad['coach'][key]=value;refused(lambda:m.validate_qa_report(bad,exe,'fresh'),'audio')`);
check('an early voice snapshot cannot substitute full-lifetime observation',`bad=copy.deepcopy(qa);bad['coach'].pop('observation',None);refused(lambda:m.validate_qa_report(bad,exe,'fresh'),'observation')`);
check('process proof requires the packaged node, hash, parent and clean shutdown',`node='C:/QA Relocated/game/runtime/node.exe';sha='d'*64;p={'executable':exe,'pid':10,'nodeExecutable':node,'nodePid':11,'nodeParentPid':10,'nodeSha256':sha,'exitCode':0,'shutdown':True};m.validate_process(p,exe,node,sha)
for key,value in [('executable','C:/editor.exe'),('nodeExecutable','C:/host/node.exe'),('nodeSha256','e'*64),('nodeParentPid',9),('shutdown',False),('exitCode',1)]:
 bad=copy.deepcopy(p);bad[key]=value;refused(lambda:m.validate_process(bad,exe,node,sha))`);
check('synthetic diagnostics can never be promoted to native Windows receipt',`refused(lambda:m.validate_windows_report({'passed':True,'proof':'diagnostic'},commit,exe,require_native=True))`);
check('Mesa QA copy requires notices, hashes and no game overwrite',`r=m.verify_archive(archive(),commit);root=m.extract_archive(tmp/'fixture.zip',tmp/'game',commit);mesa=tmp/'mesa';(mesa/'x64').mkdir(parents=True);(mesa/'x64/opengl32.dll').write_bytes(b'unit-dll');(mesa/'license.txt').write_bytes(b'unit-notice');rec={'version':'26.2.6','qaOnly':True,'source':{'sha256':'f'*64},'requiredDlls':['x64/opengl32.dll'],'files':{'x64/opengl32.dll':{'sha256':hashlib.sha256(b'unit-dll').hexdigest(),'bytes':8}},'licenses':[{'path':'license.txt','sha256':hashlib.sha256(b'unit-notice').hexdigest(),'bytes':11}]};(mesa/'mesa-receipt.json').write_text(json.dumps(rec));installed=m.install_mesa(mesa,root,r['manifest']);m.verify_tree(root,r['manifest'],installed['extras']);refused(lambda:m.install_mesa(mesa,root,r['manifest']),'overwrite');(root/'opengl32.dll').unlink();rec['licenses']=[];(mesa/'mesa-receipt.json').write_text(json.dumps(rec));refused(lambda:m.install_mesa(mesa,root,r['manifest']),'notices')`);
check('native PNG validation checks actual pixels and dimensions',String.raw`import zlib, struct
def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
def png(width,height,detail):
 rows=b''.join(b'\0'+bytes([(y%255 if detail else 0),40,100])*width for y in range(height))
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',width,height,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(rows))+chunk(b'IEND',b'')
p=tmp/'capture.png';p.write_bytes(png(2560,1440,True));assert m.png_proof(p)['variance']>2
p.write_bytes(png(2560,1440,False));refused(lambda:m.png_proof(p),'uniform')
p.write_bytes(png(1280,720,True));refused(lambda:m.png_proof(p),'2560')`);
check('manifest rejects duplicate JSON keys rather than accepting the last value',`z=tmp/'duplicate-json.zip'
with zipfile.ZipFile(z,'w') as out:
 for name,data in files.items():out.writestr(prefix+'/'+name,data)
 raw='{"sourceCommit":"'+'c'*40+'","sourceCommit":"'+commit+'","sourceTree":"'+tree+'","files":'+json.dumps(manifest['files'])+'}'
 out.writestr(prefix+'/manifest-build.json',raw)
refused(lambda:m.verify_archive(z,commit),'duplicate')`);
check('resume distinguishes pure loading from the explicitly declared RNG save probe',`r=resume_report();m.validate_qa_report(r,exe,'resume')
for change in ['seed','undeclared','initial','missing-screen','repeated-screen']:
 bad=copy.deepcopy(r)
 if change=='seed':bad['save_probe']['seed_saved']=124
 if change=='undeclared':bad['first_mutations']=[]
 if change=='initial':bad['before']['profile_bytes_match']=False
 if change=='missing-screen':bad['graphics']['captures'].pop()
 if change=='repeated-screen':bad['graphics']['captures'][-1]=copy.deepcopy(bad['graphics']['captures'][0])
 refused(lambda:m.validate_qa_report(bad,exe,'resume'))`);
check('short graphics cannot masquerade as full Windows receipt',`refused(lambda:m.validate_windows_report({'passed':True,'scope':'graphics-smoke-only'},commit,exe),'not a full')`);
check('embedded driver ACK binds mode, script inheritance and exact process before acceptance',`ack=driver_ack('resume');m.validate_driver_ack(ack,exe,'resume',10,qa['data_dir'])
for key,value in [('schema','other'),('mode','graphics-smoke'),('script_chain',['C:/external.gd']),('entry_scene','res://main.tscn'),('pid',12),('executable','C:/editor.exe'),('data_dir','C:/wrong'),('exported',False)]:
 bad=copy.deepcopy(ack);bad[key]=value;refused(lambda:m.validate_driver_ack(bad,exe,'resume',10,qa['data_dir']),'ACK')
refused(lambda:m.validate_driver_ack({},exe,'resume',10,qa['data_dir']),'ACK')`);
check('graphical runtime binds selected driver to actual API, load cap and system modules',`r={'platform':'Windows','native_display':'Windows','runtime_info':graphics_runtime()};p=graphics_process();m.validate_graphics_runtime(r,p,exe,'opengl3_angle',verify_files=False)
for change in ['requested','observed','fps','vsync','argv','missing-dxgi','hash','module-path','mesa-loaded','headless']:
 bad=copy.deepcopy(r);proc=copy.deepcopy(p);driver='opengl3_angle'
 if change=='requested':driver='opengl3'
 if change=='observed':bad['runtime_info'].update(adapter='Native unit renderer',api_version='OpenGL 4.6 unit')
 if change=='fps':bad['runtime_info']['max_fps']=60
 if change=='vsync':bad['runtime_info']['vsync_mode']=1
 if change=='argv':proc['argv']=[]
 if change=='missing-dxgi':proc['loadedModules'].pop()
 if change=='hash':proc['loadedModules'][0]['sha256']='wrong'
 if change=='module-path':proc['loadedModules'][0]['path']='C:/QA Relocated/game/d3d11.dll'
 if change=='mesa-loaded':proc['loadedModules'].append({'name':'libgallium_wgl.dll','path':'C:/QA Relocated/game/libgallium_wgl.dll','sha256':'f'*64})
 if change=='headless':bad['native_display']='headless'
 refused(lambda:m.validate_graphics_runtime(bad,proc,exe,driver,verify_files=False))
native=copy.deepcopy(r);native['runtime_info'].update(adapter='llvmpipe unit',vendor='Mesa',api_version='OpenGL 4.6 Mesa unit');proc=graphics_process();proc['argv'][3]='opengl3';proc['loadedModules']=[{'name':name,'path':'C:/QA Relocated/game/'+name,'sha256':'f'*64} for name in ('opengl32.dll','libgallium_wgl.dll')];m.validate_graphics_runtime(native,proc,exe,'opengl3',verify_files=False)
proc['loadedModules'][0]['path']='C:/Windows/System32/opengl32.dll';refused(lambda:m.validate_graphics_runtime(native,proc,exe,'opengl3',verify_files=False))`);
check('clean ANGLE installation refuses Mesa records and all extra DLLs',`clean={'selectedGraphicsDriver':'opengl3_angle','qaExtras':{'override.cfg':{'sha256':'e'*64,'bytes':100}}};assert m.validate_graphics_installation(clean,{})=='opengl3_angle'
for change in ['mesa-record','mesa-dll','unrelated-dll','missing-driver']:
 bad=copy.deepcopy(clean)
 if change=='mesa-record':bad['mesa']={'receipt':{'source':{'sha256':'a'*64}}}
 if change=='mesa-dll':bad['qaExtras']['opengl32.dll']={'sha256':'f'*64,'bytes':1,'source':'x64/opengl32.dll'}
 if change=='unrelated-dll':bad['qaExtras']['d3d11.dll']={'sha256':'f'*64,'bytes':1,'source':'other'}
 if change=='missing-driver':bad.pop('selectedGraphicsDriver')
 refused(lambda:m.validate_graphics_installation(bad,{}))`);
check('native module evidence rehashes real bytes instead of accepting any hex digest',`r={'platform':'Windows','native_display':'Windows','runtime_info':graphics_runtime()};p=graphics_process();system=tmp/'Windows';(system/'System32').mkdir(parents=True);p['systemRoot']=str(system)
for row in p['loadedModules']:
 file=system/'System32'/row['name'];file.write_bytes(b'Diagnostic DLL fixture, never executed');row.update(path=str(file),sha256=m.digest(file))
m.validate_graphics_runtime(r,p,exe,'opengl3_angle');p['loadedModules'][0]['sha256']='0'*64;refused(lambda:m.validate_graphics_runtime(r,p,exe,'opengl3_angle'),'hash')`);
check('Windows absolute paths follow one explicit rule under Python 3.12 and 3.13',`assert m.windows_absolute('C:/QA Evidence/x') and m.windows_absolute('C:\\\\Windows\\\\System32') and m.windows_absolute('\\\\\\\\srv\\\\share\\\\x');assert not m.windows_absolute('/tmp/x') and not m.windows_absolute('\\\\x') and not m.windows_absolute('C:') and not m.windows_absolute('C:rel') and not m.windows_absolute('rel/x');import os;assert m.evidence_module_path('C:/x/d3d11.dll',False);assert not m.evidence_module_path('/tmp/d3d11.dll',False);assert m.evidence_module_path('/tmp/d3d11.dll',True)==(os.name!='nt')`);
check('full diagnostic receipt applies ANGLE and module guards while retaining pure profile checks',`from unittest.mock import patch
receipt=m.verify_archive(archive(),commit);root=m.extract_archive(tmp/'fixture.zip',tmp/'full-game',commit);exe=str(root/'RugbyLegacy27.exe');node=str(root/'runtime/node.exe');node_sha=manifest['files']['runtime/node.exe']['sha256']
override=root/'override.cfg';override.write_text('[application]\\nrun/main_loop_type="WindowsReceiptResume"\\n');extras={'override.cfg':{'sha256':m.digest(override),'bytes':override.stat().st_size}}
tree_receipt=m.verify_tree(root,manifest,extras);fresh=copy.deepcopy(qa);fresh['executable']=exe;resume=resume_report();resume['executable']=exe;resume['runtime_info']['engine']={'major':4,'minor':7,'patch':2}
identity={'executable':exe,'exeSha256':manifest['files']['RugbyLegacy27.exe']['sha256'],'pid':10,'nodeExecutable':node,'nodePid':11,'nodeParentPid':10,'nodeSha256':node_sha,'exitCode':0,'shutdown':True}
graphical={**identity,**graphics_process(),'driverAck':driver_ack('resume')}
full={'platform':'Windows','sourceCommit':commit,'sourceTree':tree,'selectedGraphicsDriver':'opengl3_angle','package':{'path':str(tmp/'fixture.zip'),'shaBefore':receipt['zipSha256'],'shaAfter':receipt['zipSha256'],'manifestSha256':receipt['manifestSha256']},'qaExtras':extras,'manifestBefore':tree_receipt,'manifestAfter':tree_receipt,'tools':{'receipt':{'pins':{'node-runtime':{'sha256':node_sha},'mesa-archive':{'sha256':'a'*64}}}},'fresh':fresh,'resume':resume,'process':{'fresh':identity,'resume':graphical}}
with patch.object(m,'png_proof',side_effect=lambda path:{'path':path,'sha256':'e'*64,'width':2560,'height':1440,'variance':10}):
 result=m.validate_windows_report(copy.deepcopy(full),commit,exe,require_native=False);assert result['proof']=='diagnostic' and result['passed'] is False
 for change in ['selected-driver','modules','mesa-record','profile']:
  bad=copy.deepcopy(full)
  if change=='selected-driver':bad['selectedGraphicsDriver']='opengl3'
  if change=='modules':bad['process']['resume']['loadedModules']=[]
  if change=='mesa-record':bad['mesa']={'receipt':{'source':{'sha256':'a'*64}}}
  if change=='profile':bad['resume']['before']['profile_bytes_match']=False
  refused(lambda:m.validate_windows_report(bad,commit,exe,require_native=False))`);
check('graphics scope requires actual driver, modules and PNG proof without promoting unit fixtures',`from unittest.mock import patch
node='C:/QA Relocated/game/runtime/node.exe';sha=manifest['files']['runtime/node.exe']['sha256'];image={'path':'unit-image','sha256':'e'*64}
r={'mode':'graphics-smoke','scope':'graphics-smoke-only','driver_ack':driver_ack('graphics-smoke'),'data_dir':qa['data_dir'],'passed':True,'exported':True,'checks':10,'failures':[],'platform':'Windows','native_display':'Windows','audio_driver':'Dummy','executable':exe,'pid':10,'engine_pid':11,'coach':{'starts':0,'ends':0,'voice_available':True,'voice_muted':False,'player_present':True},'runtime_info':graphics_runtime(),'graphics':{'passed':True,'window':[2560,1440],'captures':[image,image]}}
p={**graphics_process(),'executable':exe,'pid':10,'driverAck':driver_ack('graphics-smoke'),'nodeExecutable':node,'nodePid':11,'nodeParentPid':10,'nodeSha256':sha,'exeSha256':manifest['files']['RugbyLegacy27.exe']['sha256'],'exitCode':0,'shutdown':True}
with patch.object(m,'png_proof',return_value=image):
 result=m.validate_graphics_probe(copy.deepcopy(r),p,manifest,exe,'opengl3_angle',require_native=False);assert result['proof']=='diagnostic' and result['passed'] is False
 for change in ['headless','driver','modules','pixels','unexpected-angle-fallback','ack','voice']:
  bad=copy.deepcopy(r);proc=copy.deepcopy(p)
  if change=='headless':bad['native_display']='headless'
  if change=='driver':proc['argv']=[]
  if change=='modules':proc['loadedModules']=[]
  if change=='pixels':bad['graphics']['captures'][0]={'path':'changed','sha256':'0'*64}
  if change=='unexpected-angle-fallback':proc['argv']=['--rendering-driver','opengl3']
  if change=='ack':proc['driverAck']['pid']=15
  if change=='voice':bad['coach']['player_present']=False
  requested='opengl3' if change=='unexpected-angle-fallback' else 'opengl3_angle'
  refused(lambda:m.validate_graphics_probe(bad,proc,manifest,exe,requested,require_native=False))`);
