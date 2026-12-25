// Run only against local emulators. No production credentials or hosts.
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
async function user(){
 const response=await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-slotly-local-only',{
  method:'POST',headers:{'Content-Type':'application/json'},
  body:JSON.stringify({email:randomUUID()+'@example.org',password:randomUUID(),returnSecureToken:true})});
 assert.equal(response.status,200);
 return response.json();
}
const a=await user(),b=await user();
const root='http://127.0.0.1:8080/v1/projects/demo-slotly/databases/(default)/documents/users/'+a.localId;
const profile={name:{stringValue:'Test'},phone:{stringValue:'+77000000000'}};
const booking={...profile,id:{stringValue:'123'},service:{stringValue:'loft'},start:{timestampValue:new Date(Date.now()+86400000).toISOString()},cancelled:{booleanValue:false}};
async function check(who,path,fields,code){
 const response=await fetch(root+path,{method:fields?'PATCH':'GET',
 headers:{'Content-Type':'application/json',...(who?{Authorization:'Bearer '+who.idToken}:{})},
 body:fields?JSON.stringify({fields}):undefined});
 assert.equal(response.status,code,await response.text());
 console.log('OK',code,who===a?'owner':who?'other':'anonymous',path||'profile',fields?'write':'read');
}
await check(a,'',profile,200);
await check(a,'',null,200);
await check(a,'',{...profile,admin:{booleanValue:true}},403);
await check(a,'/bookings/123',booking,200);
for(const who of [null,b]){
 await check(who,'',null,403);
 await check(who,'',profile,403);
 await check(who,'/bookings/123',null,403);
 await check(who,'/bookings/123',{...booking,cancelled:{booleanValue:true}},403);
}
await check(a,'/bookings/123',{...booking,cancelled:{booleanValue:true}},200);
await check(a,'/bookings/123',booking,403);
