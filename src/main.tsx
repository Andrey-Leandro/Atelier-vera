import React,{useEffect,useState,type FormEvent} from 'react';
import {createRoot} from 'react-dom/client';
import type {Session} from '@supabase/supabase-js';
import {db,configured,initialHash} from './lib';
import {Brand,Login} from './ui';
import {Home,Intake,Client,Tracking} from './public';
import {Admin} from './admin';
import './style.css';
const initialRecovery=initialHash.get('type')==='recovery';
const initialAuthError=initialHash.has('error_code')||initialHash.has('error');
function Recovery({ready,failed}:{ready:boolean;failed:boolean}){
  const [busy,setBusy]=useState(false);
  const [message,setMessage]=useState('');
  const [done,setDone]=useState(false);
  async function submit(e:FormEvent<HTMLFormElement>){
    e.preventDefault();if(!configured||!ready||busy||done)return;
    const f=new FormData(e.currentTarget);
    const password=String(f.get('password'));
    if(password!==String(f.get('confirm'))){setMessage('As senhas precisam ser iguais.');return;}
    setBusy(true);setMessage('');
    try{
      const {error}=await db.auth.updateUser({password});
      if(error){setMessage('Não foi possível alterar a senha. Solicite um novo link se ele estiver vencido.');return;}
      setDone(true);setMessage('Senha alterada com sucesso.');
      const {error:logoutError}=await db.auth.signOut({scope:'global'});
      if(logoutError){setMessage('Senha alterada. Não foi possível encerrar a sessão automaticamente. Feche a sessão no painel.');}
    }catch{setMessage('Falha de conexão. Verifique se a senha foi alterada antes de tentar novamente.');}
    finally{setBusy(false);}
  }
  return <div className="recovery-page"><header><Brand/></header><main className="narrow"><p className="eyebrow">ATELIER VERA / ACESSO SEGURO</p><h1>Uma nova senha.</h1>
    {!ready&&!failed&&!done&&<p role="status">Validando seu link de recuperação…</p>}
    {failed&&!done&&<><p>Link inválido ou expirado. Solicite outro no painel.</p><a className="pill" href="/admin">Voltar ao login</a></>}
    {ready&&!done&&<form onSubmit={submit}><label>Nova senha<input name="password" type="password" autoComplete="new-password" minLength={12} required/></label><label>Confirme a nova senha<input name="confirm" type="password" autoComplete="new-password" minLength={12} required/></label><p>Use pelo menos 12 caracteres e uma senha exclusiva.</p><button disabled={busy}>{busy?'Salvando…':'Salvar nova senha'}</button></form>}
    <p role="status">{message}</p>{done&&<a className="pill" href="/admin">Voltar ao login</a>}
  </main></div>;
}
function Gate({client=false}:{client?:boolean}){const [session,setSession]=useState<Session|null>(null),[loaded,setLoaded]=useState(false),[allowed,setAllowed]=useState<boolean|null>(null);useEffect(()=>{if(!configured){setLoaded(true);return}const {data}=db.auth.onAuthStateChange((_event,s)=>{setSession(s);setLoaded(true)});db.auth.getSession().then(({data})=>{setSession(data.session);setLoaded(true)});return()=>data.subscription.unsubscribe()},[]);useEffect(()=>{let active=true;setAllowed(null);if(session&&!client)db.rpc('is_admin').then(r=>{if(active)setAllowed(!r.error&&r.data===true)});return()=>{active=false}},[session?.user.id,client]);if(!loaded)return <main className="intake"><Brand/><p role="status">Carregando acesso seguro…</p></main>;if(!session)return <Login client={client}/>;if(client)return <Client key={session.user.id}/>;if(allowed===null)return <main className="intake"><Brand/><p>Verificando autorização…</p></main>;if(!allowed)return <main className="intake"><Brand/><h2>Acesso restrito.</h2><p>Esta conta não possui autorização administrativa.</p><button onClick={()=>void db.auth.signOut()}>Sair</button><a href="/cliente">Área da cliente</a></main>;return <Admin key={session.user.id}/>}
function App(){const [recovery,setRecovery]=useState(initialRecovery||initialAuthError),[ready,setReady]=useState(false),[failed,setFailed]=useState(initialAuthError||(!configured&&initialRecovery));useEffect(()=>{if(!configured)return;const {data}=db.auth.onAuthStateChange((event,session)=>{if(event==='PASSWORD_RECOVERY'&&session){setRecovery(true);setReady(true);setFailed(false)}});if(initialRecovery&&!initialAuthError)db.auth.getSession().then(({data,error})=>{if(!error&&data.session&&data.session.access_token===initialHash.get('access_token')){setReady(true);setFailed(false)}else if(error||!data.session){setFailed(true)}}).catch(()=>setFailed(true));return()=>data.subscription.unsubscribe()},[]);const path=location.pathname.replace(/\/$/,'');return recovery?<Recovery ready={ready} failed={failed}/>:path==='/admin'?<Gate/>:path==='/cliente'?<Gate client/>:path==='/solicitar'?<Intake/>:path==='/acompanhar'?<Tracking/>:path==='/agendar'?<Intake direct/>:<Home/>}
const manifest=document.createElement('link');manifest.rel='manifest';manifest.href=location.pathname.startsWith('/admin')?'/manifest-admin.json':'/manifest-client.json';document.head.appendChild(manifest);
if('serviceWorker' in navigator&&location.protocol==='https:')navigator.serviceWorker.register('/sw.js').catch(()=>{});
createRoot(document.getElementById('root')!).render(<App/>);
