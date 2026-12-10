// Editorial stock photography, not a claim of work performed by this atelier.
const photo=(id:number,width=1000)=>`https://images.pexels.com/photos/${id}/pexels-photo-${id}.jpeg?auto=compress&cs=tinysrgb&w=${width}`;
export const editorial=[
 {id:'editorial-1',titulo:'A beleza do essencial',tecnica:'Natural',imagem_url:photo(34941684,1200)},
 {id:'editorial-2',titulo:'O ritual do cuidado',tecnica:'Cuidado',imagem_url:photo(5238012)},
 {id:'editorial-3',titulo:'Precisão em cada gesto',tecnica:'Cuidado',imagem_url:photo(6135684)},
 {id:'editorial-4',titulo:'Formas delicadas',tecnica:'Arte',imagem_url:photo(35491156)}
];

// Stock references for the services, not photographs of actual Atelier Vera work.
const serviceIds = {classic:6941115,pedicure:34930117,combo:17056221,gel:6135696,shield:34930140,slim:17471377,maintenance:34930151,art:36207029};
const normalized=(name:string)=>name.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
export function servicePhoto(name:string){const n=normalized(name);const id=n.includes('manutenc')?serviceIds.maintenance:n.includes('alongamento')?serviceIds.slim:n.includes('blindagem')?serviceIds.shield:n.includes('art')?serviceIds.art:n.includes('mao e pe')||n.includes('maos e pes')?serviceIds.combo:n.includes('pedicure')?serviceIds.pedicure:n.includes('gel')?serviceIds.gel:serviceIds.classic;return photo(id,640)}
// The optional download script writes these assets before the build. If omitted,
// the browser uses the original CDN URL. Portfolio images are not rewritten.
const localIds=new Set([...Object.values(serviceIds),34941684,5238012,6135684,35491156]);
export function localPhoto(src:string){try{const u=new URL(src);const m=u.pathname.match(/^\/photos\/(\d+)\/pexels-photo-\d+\.jpeg$/);if(u.hostname==='images.pexels.com'&&m&&localIds.has(Number(m[1])))return '/media/vera-'+m[1]+'.jpg'}catch{}return null}
