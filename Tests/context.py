"""Public regression test on a fresh isolated database."""
import json,os,subprocess,tempfile,sqlite3
from pathlib import Path
root=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as home:
    def run(*a,fail=False):
        r=subprocess.run([root/'dotctl',*a],env=dict(os.environ,DOT_HOME=home),capture_output=True,text=True,timeout=12)
        if fail:
            assert r.returncode != 0,(a,r.stdout)
            return
        assert r.returncode==0,r.stderr
        return json.loads(r.stdout)
    snap=run("list")
    assert all(not snap[k] for k in ("employees","projects","tasks","checklist","projectContexts"))
    run("employee","add","chief","--name","Руководитель","--department","Управление")
    run("employee","add","writer","--name","Редактор","--department","Редакция")
    run("project","add","site","--name","Сайт","--employee","writer")
    run("project","context-set","site","--source","Пример","--summary","Цель","--links",'[{"label":"Источник","url":"https://example.com/"}]')
    run("project","note","site","--notes","Заметка")
    run("project","context-set","site","--summary","Обновлённая цель")
    ctx=run("project","context","site")
    assert ctx["summary"]=="Обновлённая цель" and ctx["notes"]=="Заметка"
    run("task","add","t","--title","Проверка","--project","site","--employee","writer")
    history=run("task","history","t")
    run("task","plan","t","--priority","high","--due","2027-01-05")
    assert run("task","history","t")==history
    run("message","list",fail=True)
    assert "messages" not in run("list")
    with sqlite3.connect(Path(home)/"office.sqlite3") as c:
        assert c.execute("PRAGMA integrity_check").fetchone()==("ok",)
        assert not c.execute("SELECT 1 FROM sqlite_master WHERE name='office_messages'").fetchall()
print("PASS: clean startup, context and notes, priority/date, no message API")
