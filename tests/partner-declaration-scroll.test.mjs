import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parse } from '@babel/parser';

const source = readFileSync(new URL('../App.js', import.meta.url), 'utf8');
const ast = parse(source, {sourceType:'module', plugins:['jsx']});
function find(node, match) {
  if (!node || typeof node !== 'object') return [];
  if (Array.isArray(node)) return node.flatMap(child => find(child, match));
  return [...(match(node) ? [node] : []), ...Object.entries(node)
    .filter(([key]) => !['loc','start','end','extra'].includes(key))
    .flatMap(([,child]) => find(child,match))];
}
const element = (node,name) => node.type==='JSXElement' && node.openingElement.name.name===name;
const attr = (node,name) => node.openingElement.attributes.find(a=>a.name?.name===name);
const slice = node => source.slice(node.start,node.end);
const declaration = find(ast,node=>node.type==='ConditionalExpression' && slice(node.test)==="page === 'declaration'" && element(node.consequent,'View'))[0].consequent;

test('the shared partner declaration renders all Hindi/English text in the outer page without nested scrolling or truncation',()=>{
  assert.equal(find(declaration,node=>element(node,'ScrollView')).length,0);
  const body=find(declaration,node=>element(node,'Text') && slice(node).includes('declarationDoc?.body_hi'))[0];
  assert.ok(body);
  assert.match(slice(body),/declarationDoc\?\.body_en/);
  for(const key of ['numberOfLines','ellipsizeMode']) assert.equal(attr(body,key),undefined);
  assert.doesNotMatch(slice(declaration),/\bmaxHeight:/);
  const bodyContainer=find(declaration,node=>element(node,'View') && node.children.includes(body))[0];
  assert.ok(bodyContainer);
  assert.doesNotMatch(slice(attr(bodyContainer,'style')),/\bheight:/);
});

test('entering a declaration or switching roles, document version or language starts a fresh outer scroller',()=>{
  const outer=find(ast,node=>element(node,'ScrollView') && attr(node,'ref')?.value?.expression?.name==='mainScrollRef')[0];
  assert.ok(outer);
  const key=slice(attr(outer,'key').value.expression);
  assert.match(key,/page === 'declaration'/);
  for(const name of ['declarationRole','declarationDoc?.version','lang']) assert.ok(key.includes(name));
});

test('existing explicit acceptance and document version safeguards remain',()=>{
  const accept=find(declaration,node=>element(node,'Button') && slice(node).includes('Accept Declaration & Continue'))[0];
  assert.equal(slice(attr(accept,'disabled').value.expression),'!declarationAccepted || busy');
  assert.equal(slice(attr(accept,'onPress').value.expression),'submit');
  assert.ok(source.includes('await acceptMyPartnerDeclaration(declarationRole, lang, declarationDoc.version)'));
  assert.match(slice(declaration),/flex:1[^\n]*मैंने ऊपर दी गई/);
});
