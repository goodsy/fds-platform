// Additional G2-only validation of approved workflow, permissions and UI failure states.
const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
const code=fs.readFileSync(path.join(__dirname,'FDS_G2_Mock_v0.8.2.html'),'utf8').split('<script>').pop().split('</script>')[0];
const helper=`
function go(a,id='',x={}){act(a,id,x);render()}
function has(...v){v.forEach(x=>assert(root.innerHTML.includes(x),'missing: '+x))}
function openManual(){go('nav','cases');go('manual8');go('manualSelect82','',input)}
const input={manualRef8:'E-MAN-01',reason:'원천 확인'};
function snapshot82(){return JSON.stringify({cases:s.cases,audits:s.audits})}
function unchanged82(before){assert.equal(snapshot82(),before);assert(s.error)}
`;
const checks=[
['same evidence warning, no separation, no changes',`openManual();go('manualSave8','',input);let first=s.id;openManual();has(first,'분리 사유','동일 시도의 진행 중 조사');let before=snapshot82();go('manualSave8','',input);unchanged82(before);go('manualSave8','',{...input,separate:'미등록 사유'});unchanged82(before)`],
['separate purpose creates independent case and audit, not detection',`openManual();go('manualSave8','',input);let first=s.id,count=ds().length;openManual();go('manualSave8','',{...input,reason:'별도 대상 조사',separate:'별도 조사 목적'});assert.notEqual(s.id,first);assert.equal(getCase(first).facts['E-MAN-01'],'미판정');assert.equal(getCase(s.id).facts['E-MAN-01'],'미판정');assert.equal(ds().length,count);assert(auditList(s.id).some(a=>a.ref==='E-MAN-01'&&a.reason.includes('별도 조사 목적')))`],
['valid link, duplicate link blocked',`openManual();go('manualLink82','',{...input,target:'C-01'});assert.equal(s.id,'C-01');assert.equal(getCase('C-01').facts['E-MAN-01'],'미판정');assert.equal(getCase('C-01').status,'조사 중');openManual();let before=snapshot82();go('manualLink82','',{...input,target:'C-01'});unchanged82(before)`],
['pending and closed link unavailable',`openManual();let before=snapshot82();go('manualLink82','',{...input,target:'C-04'});unchanged82(before);getCase('C-02').status='종결';openManual();before=snapshot82();go('manualLink82','',{...input,target:'C-02'});unchanged82(before)`],
['invalid evidence, reason, target',`openManual();let before=snapshot82();go('manualSave8','',{...input,manualRef8:'FAKE'});unchanged82(before);go('manualSave8','',{...input,reason:'FAKE'});unchanged82(before);go('manualLink82','',{...input,target:'C-999'});unchanged82(before)`],
['cross service no exposure and no writes',`go('service','DEMO-B');go('nav','cases');go('manual8');has('사용 가능한 독립 증적이 없습니다');assert(!root.innerHTML.includes('E-MAN-01'));let before=snapshot82();go('manualSave8','',input);unchanged82(before);go('manualLink82','',{...input,target:'C-01'});unchanged82(before)`],
['audit failure retains prior cases and logs',`openManual();go('fault','필수 감사 실패');let before=snapshot82();go('manualSave8','',input);unchanged82(before);go('manualLink82','',{...input,target:'C-01'});unchanged82(before);has('감사 상태')`],
['read-only user cannot add/link, actions hidden',`go('user',names[3]);go('nav','cases');assert(!root.innerHTML.includes('＋ 독립 증적 조사'));let before=snapshot82();go('manualSave8','',input);unchanged82(before);go('manualLink82','',{...input,target:'C-01'});unchanged82(before)`],
['denied, expired, lookup failure no data/actions',`for(const fault of ['권한 없음','세션 만료','조회 실패']){go('fault',fault);has('조회할 수 없습니다',fault);assert(!root.innerHTML.includes('A-101'));assert(!root.innerHTML.includes('C-01'));let before=snapshot82();go('manualSave8','',input);unchanged82(before)}`],
['approval unavailable then restored; no self-approval',`go('user',names[1]);go('nav','policy');go('section','허용·위험 목록');go('adminSave8','list',{entry8:'신규',kind8:'위험',ref8:'REF-03',start8:'2026-12-31',end8:'2027-01-01',reason:'원천 확인'});assert(L().admin8.pending);L().roles[names[2]]='감사 조회';render();has('별도 승인 가능한 책임자가 없어 보류');go('adminApprove8');assert(L().admin8.pending);assert(!L().entries8.some(x=>x.ref==='REF-03'));go('user',names[2]);go('adminApprove8');assert(L().admin8.pending);L().roles[names[2]]='조사 책임';go('adminApprove8');assert(L().admin8.ready);go('adminApply8');assert(L().entries8.some(x=>x.ref==='REF-03'))`],
['search empty list and detail back',`go('nav','events');go('filter','',{searchTerm:'NO-MATCH-82'});assert.equal(list7(s.filters).length,0);go('clear');assert(list7(s.filters).length>0);go('event','A-101');has('객체');go('back');assert.equal(s.page,'events')`],
['new rule workflow, invalid and valid simulation, approval and apply',`go('nav','policy');go('new6');let rule={name8:'합성 인증 반복 기준',risk8:'중간',threshold:'3',enabled6:'사용',mode6:'Shadow',period6:'10분',op6:'이상',start7:'2026-12-01',end7:'',reason:'원천 확인',ev:src[0]};let id=L().edit.r.id;go('request6','',rule);assert(s.error&&!L().change.pending);go('simulate6','',rule);assert(L().edit.tested);go('request6','',rule);assert(L().change.pending);assert(!curRule(id));go('user',names[1]);go('approve');assert(L().change.ready&&!curRule(id));go('apply6');assert(curRule(id));assert.equal(curRule(id).name,rule.name8);assert.equal(curRule(id).mode,'Shadow')`]
];
let pass=0,fail=0;
for(const [name,body] of checks){let root={innerHTML:''};try{vm.runInNewContext(code.replace(/\}\)\(\);\s*$/,helper+'\n{'+body+'}\n})();'),{root,document:{getElementById:()=>root,addEventListener(){},querySelectorAll:()=>[]},console,assert,window:{scrollTo(){}}});pass++;console.log('PASS '+name)}catch(e){fail++;console.log('FAIL '+name+' | '+e.message)}}
console.log('TOTAL '+pass+' PASS / '+fail+' FAIL');if(fail)process.exitCode=1;
