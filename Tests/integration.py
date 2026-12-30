"""Use a fresh private database. The user's office is never touched."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import json, os, subprocess, tempfile, time, unicodedata, sqlite3

root = Path(__file__).resolve().parents[1]
def run(*args, fail=False):
    p = subprocess.run([root/'dotctl', *args], env=env, capture_output=True, text=True, timeout=12)
    if fail:
        assert p.returncode and p.stderr, (args,p.stdout)
        return p.stderr
    assert not p.returncode, (args, p.stderr)
    return json.loads(p.stdout)

with tempfile.TemporaryDirectory(prefix='Дот тест ') as home:
    env = dict(os.environ, DOT_HOME=home)
    first = run('list')
    assert all(first[k]==[] for k in ['tasks','projects','employees'])
    run('project','add','site','--name','Сайт')
    run('project','add','site','--name','Копия',fail=True)
    for uid, dep in [('dev','Разработка'), ('ux','Дизайн')]:
        run('employee','add',uid,'--name',uid,'--department',dep)
    key='Мой-01'
    add=['task','add',key,'--title',"Вёрстка 'кабинета'",'--project','site','--employee']
    run(*add,'missing',fail=True)
    assert run('list')['tasks']==[]
    initial=run(*add,'dev')
    assert initial['status']=='todo'
    run(*add,'dev',fail=True)
    add[2]=unicodedata.normalize("NFD",key)
    run(*add,'dev',fail=True)
    run('task','update','unknown','--status','done',fail=True)
    for args in [[],['--status','wrong'],['--project','unknown'],['--employee','unknown'],['--note','  '],['--status','doing','--status','done']]:
        run('task','update',key,*args,fail=True)
    assert run('task','show',key)==initial
    assert len(run('task','history',key))==1
    time.sleep(0.01)
    updated=run('task','update',key,'--status','doing','--employee','ux','--note','Взято в работу')
    assert updated['confirmedAt']>initial['confirmedAt'] and updated['id']==key
    run('task','update',key,'--status','blocked')
    run('task','update',key,'--status','done')
    history=run('task','history',key)
    assert [ev['status'] for ev in history]==['todo','doing','blocked','done']
    assert history[0]['employee']=='dev' and history[1]['employee']=='ux'
    assert all(ev['task']==key for ev in history)
    with ThreadPoolExecutor(max_workers=6) as pool:
        list(pool.map(lambda i: run('task','update',key,'--note',str(i)),range(16)))
    latest=run('task','show',key)
    hist=run('task','history',key)
    assert len(hist)==20 and len(set(ev['note'] for ev in hist[4:]))==16
    assert latest['revision']==hist[-1]['id'] and latest['confirmedAt']==hist[-1]['confirmedAt']
    assert run('list')['tasks']==[latest]
    assert '5 секунд' in run('ping',fail=True)
    assert run('list')['tasks']==[latest] and run('task','history',key)==hist
    with sqlite3.connect(Path(home)/'office.sqlite3') as conn:
        assert conn.execute('PRAGMA integrity_check').fetchone()==('ok',)
        assert not conn.execute('PRAGMA foreign_key_check').fetchall()
    print('OK · одна задача, 20 подтверждений, 16 параллельных записей, отказ без окна, целостность SQLite')
