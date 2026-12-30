# Run with the dotctl executable as argument; creates isolated disposable database.
import json,os,subprocess,sys,tempfile
cli=os.path.abspath(sys.argv[1])
with tempfile.TemporaryDirectory() as d:
 env=dict(os.environ,DOT_HOME=d)
 def call(*args,ok=True):
  r=subprocess.run([cli,*args],env=env,capture_output=True,text=True)
  assert (r.returncode==0)==ok,(args,r.stderr)
  return json.loads(r.stdout) if ok else None
 call('project','add','p','--name','Test')
 call('employee','add','a','--name','Researcher','--department','Test')
 call('employee','add','b','--name','Strategist','--department','Test')
 item={'title':'Article','source':'Author','date':'2026-12-28','kind':'Study','insight':'Evidence','angle':'Idea','url':'https://example.com/a'}
 def save(id,emp,day,items):
  return call('report','save',id,'--employee',emp,'--project','p','--date',day,'--title','Issue','--summary','Details','--items',json.dumps(items))
 save('a-old','a','2026-12-22',[item])
 save('a-new','a','2026-12-29',[item])
 save('b-new','b','2026-12-29',[])
 assert [x['id'] for x in call('report','list','a')]==['a-new','a-old']
 assert len(call('list')['reports'])==3
 save('a-new','a','2026-12-29',[dict(item,angle='Updated angle')])
 assert call('report','show','a-new')['items'][0]['angle']=='Updated angle'
 assert len(call('report','list','a'))==2
 call('report','save','a-new','--employee','b','--project','p','--date','2026-12-29','--title','Conflict','--summary','','--items','[]',ok=False)
 call('report','save','bad','--employee','a','--project','p','--date','2026-12-29','--title','Bad','--summary','','--items',json.dumps([dict(item,url='javascript:alert(1)')]),ok=False)
 assert len(call('list')['reports'])==3
 print('PASS: distinct release history, correct ownership, idempotent update, safe links, empty issue')
