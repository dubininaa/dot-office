"""Regression test. Only a temporary private database is used."""
import json, os, sqlite3, subprocess, tempfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="dot-checklist-test-") as home:
    def run(*args, fail=False):
        result=subprocess.run([str(root/"dotctl"),*args],env=dict(os.environ,DOT_HOME=home),
            capture_output=True,text=True,timeout=15)
        if fail:
            assert result.returncode!=0, args
            return
        assert result.returncode==0,result.stderr
        return json.loads(result.stdout)
    run("project","add","p","--name","Тест")
    run("employee","add","e","--name","Проверка","--department","Тест")
    task=run("task","add","t","--title","Проверить чек-лист","--employee","e","--project","p")
    original=run("task","history","t")
    run("checklist","add","c","--task","t","--group","Общие","--title","Документ")
    run("checklist","add","c2","--task","t","--group","Вуз","--title","Рекомендация","--note","Уточнить")
    run("checklist","update","c","--done","true","--due","2027-01-15")
    items=run("checklist","list","t")
    assert len(items)==2 and items[0]["done"] and items[0]["due"]=="2027-01-15"
    run("checklist","update","c","--due","2027-02-31",fail=True)
    run("checklist","add","c","--task","t","--group","Общие","--title","Дубликат",fail=True)
    assert run("task","show","t")==task and run("task","history","t")==original
    assert run("checklist","list","t")==items
    with sqlite3.connect(Path(home)/"office.sqlite3") as db:
        assert db.execute("PRAGMA integrity_check").fetchone()==("ok",)
        assert not db.execute("PRAGMA foreign_key_check").fetchall()
print("PASS: checklists, persistence, duplicate and date validation, unchanged task and history")
