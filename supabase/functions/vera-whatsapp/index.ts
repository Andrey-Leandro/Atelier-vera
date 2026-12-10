// Deploy separately via Supabase Edge Functions. Secrets belong in the server, never VITE_*.
import {createClient} from 'npm:@supabase/supabase-js@2';
const secret=(key:string)=>Deno.env.get(key)||'';
const respond=(status:number,body:object)=>new Response(JSON.stringify(body),{status,headers:{'Content-Type':'application/json'}});
Deno.serve(async(req)=>{
 const workerSecret=secret('VERA_WORKER_SECRET');
 if(req.method!=='POST'||!workerSecret||req.headers.get('x-vera-worker')!==workerSecret)return respond(401,{ok:false});
 const token=secret('WHATSAPP_ACCESS_TOKEN'),phoneId=secret('WHATSAPP_PHONE_NUMBER_ID'),adminPhone=secret('VERA_ADMIN_PHONE'),version=secret('WHATSAPP_GRAPH_VERSION'),newTemplate=secret('VERA_NEW_TEMPLATE'),confirmTemplate=secret('VERA_CONFIRM_TEMPLATE');
 if(!token||!/^\d+$/.test(phoneId)||!/^55\d{10,11}$/.test(adminPhone)||!/^v\d+\.\d+$/.test(version)||!newTemplate||!confirmTemplate)return respond(503,{ok:false,reason:'configuration'});
 const db=createClient(secret('SUPABASE_URL'),secret('SUPABASE_SERVICE_ROLE_KEY'),{auth:{persistSession:false}});
 const {data,error}=await db.rpc('vera_claim_messages');if(error)return respond(500,{ok:false,reason:'queue'});
 let accepted=0,failed=0,uncertain=0;
 for(const job of data||[]){
  let status='uncertain',providerId:string|null=null;
  try{
   const recipient=job.event==='new_request'?adminPhone:job.recipient;
   const template=job.event==='new_request'?newTemplate:confirmTemplate;
   const result=await fetch(`https://graph.facebook.com/${version}/${phoneId}/messages`,{method:'POST',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},body:JSON.stringify({messaging_product:'whatsapp',to:recipient,type:'template',template:{name:template,language:{code:'pt_BR'},components:[{type:'body',parameters:job.params.map((value:unknown)=>({type:'text',text:String(value??'—').replace(/\s+/g,' ').trim()||'—'}))}]}}),signal:AbortSignal.timeout(8000)});
   const payload=await result.json().catch(()=>null);
   if(result.ok&&payload?.messages?.[0]?.id){status='accepted';providerId=payload.messages[0].id;}
   else if(result.status>=400&&result.status<500&&payload?.error){status='failed';}
  }catch{ /* ambiguous transport failure: manual review, no automatic duplicate */ }
  const saved=await db.from('vera_message_queue').update({status,provider_id:providerId,processed_at:new Date().toISOString()}).eq('id',job.id).eq('status','processing');
  if(saved.error){uncertain++;continue;}
  if(status==='accepted')accepted++;else if(status==='failed')failed++;else uncertain++;
 }
 return respond(200,{ok:true,accepted,failed,uncertain});
});
