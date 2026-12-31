/* 19 + 8 existing scenario numbers, not new requirement IDs. Run from any directory. */
const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
const code=fs.readFileSync(path.join(__dirname,'FDS_G2_Mock_v0.8.1.html'),'utf8').split('<script>').pop().split('</script>')[0];
const helper=`
function go(a,id='',x={}){act(a,id,x);render()}
function ev(id,tab){go('event',id);if(tab)go('tab',tab);return event(id)}
function has(...v){v.forEach(x=>assert(root.innerHTML.includes(x),'missing: '+x))}
function form(name,x){go('form',name);go('save','',{reason:'원천 확인',...x})}
function normalCase(){ev('A-103');go('create','',{reason:'원천 확인',separate:'별도 조사 목적'});let id=s.id;form('담당 지정',{owner:names[0]});assert.equal(getCase(id).status,'등록');form('조사 착수',{});form('판단 기록',{attempt:'A-103',ev:src[2],verdict:'정상 확인'});form('종결 검토',{ev:src[2]});assert.equal(getCase(id).status,'종결');return id}
function correct(){go('case','C-01');form('판단 기록',{attempt:'A-102',ev:src[0],verdict:'정상 확인'});form('판단 기록',{attempt:'A-102',ev:src[2],verdict:'부정 확인'});assert.equal(getCase('C-01').facts['A-102'],'정상 확인');assert(getCase('C-01').pending)}
function policy(){go('nav','policy');go('section','허용·위험 목록');go('adminSave8','list',{entry8:'신규',kind8:'위험',ref8:'REF-03',start8:'2026-12-31',end8:'2027-01-01',reason:'원천 확인'});assert(L().admin8.pending)}
`;
const scenarios=[
['01','',`let d=ev('A-107','인증·인가');assert.equal(d.http,'200');assert.equal(d.auth,'실패');assert.equal(d.result,'거부');has('HTTP 응답','실패','실제 업무 결과')`],
['02','미수행 건 지표 제외의 동적 모집단 계산 미검증',`let d=ev('A-107','인증·인가');assert.equal(d.auth,'실패');[d.func,d.obj,d.next].forEach(x=>assert.equal(x,'미수행'));has('미수행')`],
['03','',`let d=ev('A-101','인증·인가');assert.equal(d.obj,'실패');assert.equal(d.result,'거부');assert.equal(d.subject,'MER-01');assert.equal(d.target,'MER-02');assert(d.note.includes('침해 성공 미판정'));has('MER-01','MER-02','객체 인가')`],
['04','',`let d=ev('A-104','인증·인가');assert.equal(d.func,'실패');assert.equal(d.result,'미수행');has('기능 인가','실제 업무 결과','미수행')`],
['05','종류별 적격 모집단 및 수취인 개별 원장 동적 계산 미검증',`ev('A-109');has('4회 조회 · 3개 계정');assert.equal(logs['A-109'].length,4);ev('A-103');has('3명 · 300,000원')`],
['06','',`ev('A-102');assert.equal(logs['A-102'].length,4);assert.equal(new Set(logs['A-102'].map(x=>x[0])).size,3);has('재전송','제외')`],
['07','',`normalCase();assert(event('A-103'));assert(!unread7(event('A-103')));go('nav','events');has('A-103')`],
['08','',`let d=ev('A-109');has('같은 IP를 여러 사람이');assert.equal(d.result,'성공')`],
['09','',`let d=ev('A-105','Rule 근거');assert.equal(d.complete,'평가 불가');assert(d.note.includes('기대 범위 미확인'));has('평가 불가');go('nav','ops');go('batch','기대 불명');has('누락 판단 불가')`],
['10','',`let d=ev('A-110','Rule 근거');assert.equal(d.complete,'부분 평가');assert(riskP(d).includes('잠정'));has('평가 불가','부분 평가')`],
['11','보완 판정은 고정 예시이며 복구 실행 미검증',`ev('A-106');has('최초 판단과 보완 이력','발생','수신','평가','원 판단 유지');assert(logs['A-106'][0][2]>logs['A-106'][1][2])`],
['12','수동 등록의 동일 증적·별개 목적 분리 및 기존 조사 연결 확인 필요',`go('nav','cases');go('manual8');go('manualSave8','',{manualRef8:'E-MAN-01',reason:'원천 확인'});assert.equal(s.page,'case');assert(!ds().some(d=>d.id==='E-MAN-01'));has('독립 승인 명세');let first=s.id;go('nav','cases');go('manual8');go('manualSave8','',{manualRef8:'E-MAN-01',reason:'별도 대상 조사',separate:'별도 조사 목적'});assert(!s.error && s.id!==first,'D-12: 별개 목적 수동 조사 등록이 일괄 거부됨')`],
['13','직접 API는 실제 서버가 없는 Mock 범위 외; G4 인계',`go('service','DEMO-B');go('event','A-101');assert(!event('A-101'));assert(!root.innerHTML.includes('A-101'));go('fault','권한 없음');has('조회할 수 없습니다')`],
['14','승인 가능자 전원 부재 시나리오 미검증',`policy();go('adminApprove8');assert(L().admin8.pending);go('user',names[1]);go('adminApprove8');assert(L().admin8.ready);assert(!L().entries8.some(x=>x.ref==='REF-03'));go('adminApply8');assert(L().entries8.some(x=>x.ref==='REF-03'));assert(auditList().some(x=>x.kind==='모의 적용'))`],
['15','',`policy();go('user',names[1]);go('adminApprove8');go('fault','필수 감사 실패');go('adminApply8');assert(L().admin8.ready);assert(!L().entries8.some(x=>x.ref==='REF-03'))`],
['16','검색 입력만 실행; 다른 입력·오류·감사·내보내기 전 경로 미검증',`go('nav','events');go('filter','',{searchTerm:'OTP_KEY_SECRET'});assert(s.error);assert(!root.innerHTML.includes('OTP_KEY_SECRET'));assert(!JSON.stringify(s.filters).includes('OTP_KEY_SECRET'))`],
['17','',`let d=ev('A-101','Rule 근거');assert.equal(d.op,'MEDIUM');assert.equal(d.complete,'부분 평가');assert(d.rules.some(x=>x[2]==='HIGH'&&x[3]==='Shadow'));has('Shadow','Alert')`],
['18','',`ev('A-107','합성 대응');has('결정','접수 미확인','자동 재요청 보류','실제 차단·지급 보류 요청은 전송하지 않습니다')`],
['19','모집단 중복 제거 및 독립 라벨의 동적 집계 미검증',`go('nav','stats');has('미판정');go('cohort6','',{cohort6:'부정 분모 0'});has('미측정')`],
['추가01','',`ev('A-103');go('create','',{reason:'원천 확인'});let other=s.id;let closed=normalCase();assert.notEqual(other,closed);assert(event('A-103'));assert.equal(getCase(other).status,'등록');assert.equal(getCase(closed).status,'종결')`],
['추가02','',`assert.equal(ev('A-101').complete,'부분 평가');assert.equal(event('A-101').op,'MEDIUM');assert.equal(ev('A-105').complete,'평가 불가');assert.equal(event('A-105').risk,'미확정');go('metric','partial');assert(list7(s.filters).some(d=>d.id==='A-101'));assert(list7(s.filters).some(d=>d.id==='A-105'))`],
['추가03','',`ev('A-102');assert.equal(new Set(logs['A-102'].map(x=>x[0])).size,3);correct();go('user',names[1]);go('approve');assert.equal(getCase('C-01').facts['A-102'],'부정 확인');assert.notEqual(getCase('C-01').facts['A-104'],'부정 확인');ev('A-102');go('create','',{reason:'별도 대상 조사',separate:'별도 조사 목적'});let other=s.id;form('담당 지정',{owner:names[0]});form('조사 착수',{});form('판단 기록',{attempt:'A-102',ev:src[2]});assert(s.error);assert.equal(getCase(other).facts['A-102'],'미판정');form('경과 추가',{attempt:'A-102',ev:src[0],memo7:'추가 확인 필요',dept7:'사업 담당'});assert(getCase(other).history.some(h=>h.includes('추가 확인 필요')));form('판단 기록',{attempt:'A-102',ev:src[2],verdict:'정상 확인'});has('다른 조사와 판단이 다릅니다');assert.equal(getCase('C-01').facts['A-102'],'부정 확인')`],
['추가04','실제 승인자 부재 미검증',`ev('A-103');go('create','',{reason:'원천 확인'});let id=s.id;form('담당 지정',{owner:names[0]});assert.equal(getCase(id).status,'등록');correct();go('approve');assert(getCase('C-01').pending);go('user',names[1]);go('fault','필수 감사 실패');go('approve');assert(getCase('C-01').pending);go('fault','정상');go('approve');assert.equal(getCase('C-01').facts['A-102'],'부정 확인')`],
['추가05','검증 불일치·미지원 및 독립 승인 시도의 실집계 미검증',`assert.equal(ev('A-106').result,'성공');assert.equal(ev('A-110').result,'실패');assert.equal(ev('A-105').result,'미확인');assert(logs['A-106'].filter(e=>e[0]==='E4').length>1);assert.equal(event('A-110').won,480000)`],
['추가06','',`assert.equal(ev('A-109').result,'성공');assert.equal(ev('A-104').result,'미수행');assert.equal(event('A-104').mode,'Shadow');assert(!event('A-104').tid);go('service','DEMO-B');assert(!event('A-104'));assert(!root.innerHTML.includes('A-104'))`],
['추가07','독립 추가 지급 요청과 당시 참조 대체 금지의 재연산 미검증',`assert.equal(ev('A-108').result,'미확인');has('당시 대상 불명','재전송','제외');assert(logs['A-108'].some(e=>e[0]==='P1-1'&&e[4].includes('400원 성공')))`],
['추가08','복구 보완은 고정 예시; 실제 복구 상태 전이 미검증',`go('nav','ops');go('batch','정상 0건');has('정상 무거래');go('batch','기대 불명');has('누락 판단 불가');go('batch','비교 전용');has('E3 미수신');go('batch','보완 허용');has('대사 일치');ev('A-106');has('최초 판단과 보완 이력','소급 조치 없음')`]
];
let totals={PASS:0,PARTIAL:0,FAIL:0};
for(const [id,lim,body] of scenarios){
 let root={innerHTML:''};let context={root,document:{getElementById:()=>root,addEventListener(){},querySelectorAll:()=>[]},console,assert,window:{scrollTo(){}}};
 try{vm.runInNewContext(code.replace(/\}\)\(\);\s*$/,helper+'\n{'+body+'}\n})();'),context);let status=lim?'PARTIAL':'PASS';totals[status]++;console.log(id+' '+status+(lim?' | '+lim:''))}
 catch(e){totals.FAIL++;console.log(id+' FAIL | '+e.message)}
}
console.log(JSON.stringify(totals));if(totals.FAIL)process.exitCode=1;
