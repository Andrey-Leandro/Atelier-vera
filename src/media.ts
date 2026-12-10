// Editorial stock photography, not a claim of work performed by this atelier.
const photo=(id:number,width=1000)=>`https://images.pexels.com/photos/${id}/pexels-photo-${id}.jpeg?auto=compress&cs=tinysrgb&w=${width}`;
export const editorial=[
 {id:'editorial-1',titulo:'A beleza do essencial',tecnica:'Natural',imagem_url:photo(34941684,1200)},
 {id:'editorial-2',titulo:'O ritual do cuidado',tecnica:'Cuidado',imagem_url:photo(5238012)},
 {id:'editorial-3',titulo:'Precisão em cada gesto',tecnica:'Cuidado',imagem_url:photo(6135684)},
 {id:'editorial-4',titulo:'Formas delicadas',tecnica:'Arte',imagem_url:photo(35491156)}
];
