import {createClient} from '@supabase/supabase-js';
export const initialHash=new URLSearchParams(location.hash.slice(1));
export const db=createClient(import.meta.env.VITE_SUPABASE_URL || 'https://example.supabase.co',import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY || 'not-configured');
export const configured=Boolean(import.meta.env.VITE_SUPABASE_URL&&import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY);
export type Row=Record<string,any>;
export const wa='https://wa.me/5511924872004';
export const ig='https://instagram.com/Asteri_rey';
export const money=(n:number)=>new Intl.NumberFormat('pt-BR',{style:'currency',currency:'BRL'}).format(Number(n)||0);
export const dateKey=(d:Date=new Date())=>new Intl.DateTimeFormat('sv-SE',{timeZone:'America/Sao_Paulo',year:'numeric',month:'2-digit',day:'2-digit'}).format(d);
export const dayLabel=(d:string)=>d?new Intl.DateTimeFormat('pt-BR',{timeZone:'UTC',dateStyle:'long'}).format(new Date(d+'T12:00:00Z')):'—';
export const fmt=(d:string)=>d?new Intl.DateTimeFormat('pt-BR',{timeZone:'America/Sao_Paulo',dateStyle:'short',timeStyle:'short'}).format(new Date(d)):'—';
export const time=(d:string)=>d?new Intl.DateTimeFormat('pt-BR',{timeZone:'America/Sao_Paulo',hour:'2-digit',minute:'2-digit'}).format(new Date(d)):'—';
export const stamp=(day:string,hour:string)=>new Date(day+'T'+hour+':00-03:00').toISOString();
export const statusNames:Record<string,string>={link_criado:'Link enviado',pendente:'Pendente',aprovada:'Aprovada',recusada:'Recusada',cancelada:'Cancelada',confirmado:'Confirmado',em_atendimento:'Em atendimento',concluido:'Concluído',cancelado:'Cancelado',faltou:'Não compareceu',pago:'Pago',estornado:'Estornado'};
export const errText=(e:any)=>e?.code==='23P01'?'Este horário já está ocupado. Escolha outro.':e?.code==='23505'?'Já existe um registro com esses dados.':e?.message||'Não foi possível concluir. Tente novamente.';
export function check<T extends {error:any,data:any}>(r:T){if(r.error)throw r.error;return r.data;}
