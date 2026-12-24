import test from 'node:test';
import assert from 'node:assert/strict';
import {notificationPresentation,isAdminMessageResponse} from '../src/services/notificationPresentation.mjs';
const note=data=>({request:{content:{data}}});
test('normal admin push presents normally, SOS remains visible, unrelated notifications unchanged',()=>{
 for(const data of [{dsafarAdminMessage:true},{dsafarSosAlarm:true}]) assert.deepEqual(notificationPresentation(note(data)),{shouldShowBanner:true,shouldShowList:true,shouldPlaySound:true,shouldSetBadge:false});
 assert.equal(notificationPresentation(note({})).shouldShowBanner,false);
 assert.equal(isAdminMessageResponse({notification:note({dsafarAdminMessage:true})}),true);
 assert.equal(isAdminMessageResponse({notification:note({dsafarSosAlarm:true})}),false);
});
