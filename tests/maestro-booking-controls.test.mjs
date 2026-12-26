import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const source=fs.readFileSync('App.js','utf8');
const cmds = name => fs.readFileSync('qa/maestro/flows/'+name+'.yaml','utf8').trim().split('\n').slice(2).map(x=>JSON.parse(x.slice(2)));
test('Personal stops keep the existing two-stop guard and occur next to route fields before the vehicle grid',()=>{
  assert.ok(source.indexOf('renderFields(routeFields)') < source.indexOf('dsafar-personal-add-stop'));
  assert.ok(source.indexOf('dsafar-personal-add-stop') < source.indexOf('Use my current location as pickup'));
  assert.match(source,/\(form\.stops \|\| \[\]\)\.length < 2 \? <Button testID="dsafar-personal-add-stop"/);
  assert.match(source,/testID=\{`dsafar-personal-stop-\$\{index\+1\}`\}/);
  const steps=cmds('book-06');
  assert.equal(steps.filter(x=>x.tapOn?.id==='dsafar-personal-add-stop').length,2);
  assert.ok(steps.some(x=>x.assertVisible?.id==='dsafar-personal-stop-2'));
  assert.ok(steps.some(x=>x.assertNotVisible?.id==='dsafar-personal-add-stop'));
});
test('Both taxi modes exercise actual selectable trip tabs and return controls by stable ID',()=>{
  for(const id of ['dsafar-round-trip','dsafar-one-way','dsafar-return-date','dsafar-return-time']) assert.ok(source.includes(id));
  for(const name of ['book-02','book-09']){
    const steps=cmds(name);
    assert.ok(steps.some(x=>x.tapOn?.id==='dsafar-round-trip'));
    assert.ok(steps.some(x=>x.assertVisible?.id==='dsafar-return-date'));
  }
  assert.ok(cmds('book-02').some(x=>x.assertVisible?.id==='dsafar-return-time'));
  assert.ok(cmds('book-09').some(x=>x.assertNotVisible?.id==='dsafar-return-date'));
});
