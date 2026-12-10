import React, {useEffect,useState,type FormEvent} from 'react';
import {createRoot} from 'react-dom/client';
import {createClient,type Session} from '@supabase/supabase-js';
import gsap from 'gsap';
import './style.css';
// Preserve recovery marker before Supabase processes the URL.
const initialHash = new URLSearchParams(location.hash.slice(1));
const initialRecovery = initialHash.get('type') === 'recovery';
const initialAuthError = initialHash.has('error_code') || initialHash.has('error');
const url=import.meta.env.VITE_SUPABASE_URL, key=import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;
const db=url&&key?createClient(url,key):null;
type Service={id:string;nome:string;descricao:string;duracao_min:number;preco:number};
type Request={id:string;nome:string|null;telefone:string|null;status:string;data_preferida:string|null};
const money=(n:number)=>new Intl.NumberFormat('pt-BR',{style:'currency',currency:'BRL'}).format(n);
const contact='https://wa.me/5511924872004';
function Brand(){return <a href="/" className="brand">ATELIER VERA<small>SÃO PAULO • JARDINS</small></a>}
function useServices(){const [services,set]=useState<Service[]>([]);const [error,setError]=useState('');useEffect(()=>{if(!db)return;db.from('servicos').select('id,nome,descricao,duracao_min,preco').eq('ativo',true).order('ordem').then(({data,error})=>{if(error)setError(error.message);else set(data??[])});},[]);return {services,error};}
function Home(){const {services,error}=useServices();useEffect(()=>{if(!matchMedia('(prefers-reduced-motion: reduce)').matches){const ctx=gsap.context(()=>{gsap.from('.reveal',{opacity:0,y:24,duration:.85,stagger:.1,ease:'power3.out'});});return()=>ctx.revert();}},[]);return <><header><Brand/><nav><a href="#servicos">Serviços</a><a href={contact}>Contato</a><a href="/admin">Admin</a></nav></header><main><section className="hero"><div><p className="eyebrow reveal">01 / FILOSOFIA & DESIGN</p><h1 className="reveal">Arquitetura natural para as mãos.</h1><p className="reveal">Precisão, delicadeza e curadoria em cada atendimento.</p><a className="pill reveal" href={contact}>Solicitar sessão →</a></div><div className="art reveal"><svg viewBox="0 0 180 220" aria-label="Estudo geométrico do monograma"><path d="M30 200V90a60 60 0 0 1 120 0v110M52 200V105a38 38 0 0 1 76 0v95M90 62v138" fill="none" stroke="currentColor" strokeWidth="1"/></svg><span>01 / ESTUDO DE FORMA — IMAGEM A DEFINIR</span></div></section><section id="servicos"><p className="eyebrow">02 / TÉCNICAS</p><h2>Menu de serviços</h2>{error&&<p role="alert">{error}</p>}{!services.length&&<p>Catálogo a configurar no banco de dados.</p>}{services.map(s=><article className="service" key={s.id}><div><strong>{s.nome}</strong><p>{s.descricao}</p></div><span>{s.duracao_min} min · {money(s.preco)}</span></article>)}</section></main><footer><Brand/><a href={contact}>WhatsApp</a><a href="https://instagram.com/Asteri_rey">Instagram</a></footer></>}
function Intake(){const token=location.hash.slice(1);const {services,error}=useServices();const [status,set]=useState('Verificando link…');const [valid,setValid]=useState(false);const [busy,setBusy]=useState(false);useEffect(()=>{if(!db){set('Banco não configurado.');return;}if(!/^[a-f0-9]{64}$/.test(token)){set('Link inválido. Solicite outro pelo WhatsApp.');return;}db.rpc('validar_link',{p_token:token}).then(({data,error})=>{setValid(data===true&&!error);set(data===true&&!error?'':'Link indisponível. Solicite outro pelo WhatsApp.');});},[token]);async function submit(e:FormEvent<HTMLFormElement>){e.preventDefault();if(!db||busy)return;const f=new FormData(e.currentTarget);setBusy(true);const {error}=await db.rpc('enviar_solicitacao',{p_token:token,p_nome:f.get('nome'),p_telefone:f.get('telefone'),p_servico:f.get('servico'),p_data:f.get('data'),p_obs:f.get('obs')});setBusy(false);if(error)set(error.message);else{setValid(false);history.replaceState(null,'','/solicitar');set('Solicitação enviada. Aguarde a confirmação pelo WhatsApp.');}}return <><header><Brand/></header><main className="narrow"><p className="eyebrow">03 / PRÉ-ATENDIMENTO</p><h1>Sua próxima sessão.</h1><p role="status">{status}</p>{error&&<p role="alert">{error}</p>}{valid&&<form onSubmit={submit}><label>Nome<input name="nome" required minLength={2} maxLength={100}/></label><label>WhatsApp<input name="telefone" type="tel" required maxLength={20}/></label><label>Técnica<select name="servico" required><option value="">Selecione</option>{services.map(s=><option key={s.id} value={s.id}>{s.nome} — {money(s.preco)}</option>)}</select></label><label>Data de preferência<input name="data" type="date" required/></label><label>Preferências estéticas (opcional)<textarea name="obs" maxLength={500} placeholder="Formato, cor, acabamento. Não informe dados de saúde."/></label><p>Os dados serão usados para organizar seu atendimento. A data é uma preferência, não uma reserva confirmada. Fale com o atelier para solicitar acesso ou exclusão.</p><button disabled={busy||!services.length}>Enviar solicitação →</button></form>}<a href={contact}>Falar com o atelier</a></main></>}
function Admin(){const [session,setSession]=useState<Session|null>(null);const [allowed,setAllowed]=useState(false);const [message,setMessage]=useState('');const [link,setLink]=useState('');const [requests,setRequests]=useState<Request[]>([]);const [busy,setBusy]=useState(false);useEffect(()=>{if(!db)return;db.auth.getSession().then(({data})=>setSession(data.session));const {data}=db.auth.onAuthStateChange((_e,s)=>setSession(s));return()=>data.subscription.unsubscribe();},[]);useEffect(()=>{let active=true;setAllowed(false);setLink('');setRequests([]);if(session&&db){db.rpc('is_admin').then(({data,error})=>{if(active){setAllowed(data===true&&!error);if(error||!data)setMessage('Esta conta não possui acesso administrativo.');}});}return()=>{active=false;};},[session?.user.id]);async function refresh(){if(!db)return;const {data,error}=await db.from('solicitacoes').select('id,nome,telefone,status,data_preferida').order('created_at',{ascending:false}).limit(100);if(error)setMessage(error.message);else setRequests(data??[]);}useEffect(()=>{if(allowed)void refresh();},[allowed]);async function login(e:FormEvent<HTMLFormElement>){e.preventDefault();if(!db)return;const f=new FormData(e.currentTarget);const {error}=await db.auth.signInWithPassword({email:String(f.get('email')).trim(),password:String(f.get('password'))});setMessage(error?(error.code==='invalid_credentials'?'E-mail ou senha incorretos. Use a opção de recuperação abaixo.': 'Não foi possível entrar ('+(error.code||error.status||'conexão')+'). Tente novamente.'):'');}async function requestReset(e:React.MouseEvent<HTMLButtonElement>){if(!db||busy)return;const input=e.currentTarget.form?.elements.namedItem('email') as HTMLInputElement|null;if(!input||!input.reportValidity())return;setBusy(true);try{const {error}=await db.auth.resetPasswordForEmail(input.value.trim(),{redirectTo:location.origin+'/admin'});setMessage(error?'Não foi possível enviar a recuperação. Aguarde e tente novamente.':'Se a conta estiver cadastrada, você receberá um link para criar uma nova senha.');}catch{setMessage('Falha de conexão. Tente novamente.');}finally{setBusy(false);}}async function create(){if(!db||busy)return;setBusy(true);const {data,error}=await db.rpc('criar_link');setBusy(false);if(error)setMessage(error.message);else{setLink(`${location.origin}/solicitar#${data}`);setMessage('Link criado: válido por 72 horas e para um envio.');void refresh();}}return <div className="admin"><aside><Brand/><p>ADMIN PAINEL</p><a href="/admin">Solicitações</a><a href="/">Site público</a>{session&&<button onClick={()=>void db?.auth.signOut()}>Sair</button>}</aside><main><p className="eyebrow">BASE TÉCNICA / 0.1</p><h2>Gestão do atelier</h2>{!db&&<p>Configure as variáveis do Supabase na Netlify.</p>}{!session&&db&&<form onSubmit={login}><label>E-mail<input name="email" type="email" required/></label><label>Senha<input name="password" type="password" required/></label><button>Entrar</button><button className="reset-link" type="button" disabled={busy} onClick={requestReset}>Esqueci minha senha</button></form>}{session&&allowed&&<><section className="panel"><h3>Novo pré-atendimento</h3><button disabled={busy} onClick={()=>void create()}>+ Gerar link</button>{link&&<><label>Link individual<input readOnly value={link} onFocus={e=>e.target.select()}/></label><button onClick={()=>{navigator.clipboard.writeText(link).then(()=>setMessage('Link copiado.')).catch(()=>setMessage('Selecione e copie o link manualmente.'));}}>Copiar link</button> <a className="pill" href={`https://wa.me/?text=${encodeURIComponent('Olá! Preencha sua solicitação de atendimento do Atelier Vera: '+link)}`} target="_blank" rel="noreferrer">Compartilhar no WhatsApp</a></>}</section><section className="panel"><h3>Solicitações recebidas</h3><button onClick={()=>void refresh()}>Atualizar</button><div className="scroll"><table><thead><tr><th>Cliente</th><th>WhatsApp</th><th>Data desejada</th><th>Status</th></tr></thead><tbody>{requests.map(r=><tr key={r.id}><td>{r.nome??'—'}</td><td>{r.telefone??'—'}</td><td>{r.data_preferida??'—'}</td><td>{r.status}</td></tr>)}</tbody></table></div></section></>}<p role="status">{message}</p></main></div>}
function Recovery({ready,failed}:{ready:boolean;failed:boolean}){
  const [busy,setBusy]=useState(false);
  const [message,setMessage]=useState('');
  const [done,setDone]=useState(false);
  async function submit(e:FormEvent<HTMLFormElement>){
    e.preventDefault();if(!db||!ready||busy||done)return;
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
    <p role="status">{message}</p>{done&&<a className="pill" href="/admin">Voltar ao painel</a>}
  </main></div>;
}
function App(){
  const [recovery,setRecovery]=useState(initialRecovery||initialAuthError);
  const [ready,setReady]=useState(false);
  const [failed,setFailed]=useState(initialAuthError||(!db&&initialRecovery));
  useEffect(()=>{
    if(!db)return;
    const {data}=db.auth.onAuthStateChange((event,session)=>{
      if(event==='PASSWORD_RECOVERY'&&session){setRecovery(true);setReady(true);setFailed(false);}
    });
    // Fallback if initialization completed before the subscription: only accept the
    // session matching the access token from this recovery link, not an old session.
    if(initialRecovery&&!initialAuthError){
      db.auth.getSession().then(({data,error})=>{
        if(!error&&data.session&&data.session.access_token===initialHash.get('access_token')){setReady(true);setFailed(false);}
        else if(error||!data.session){setFailed(true);}
      }).catch(()=>setFailed(true));
    }
    return()=>data.subscription.unsubscribe();
  },[]);
  const path=location.pathname.replace(/\/$/,'');
  return recovery?<Recovery ready={ready} failed={failed}/>:path==='/admin'?<Admin/>:path==='/solicitar'?<Intake/>:<Home/>;
}
createRoot(document.getElementById('root')!).render(<App/>);

