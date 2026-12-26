// Рисует здания над бункерами по пикселям: карта высот + материалы -> art/huts.png (4 здания x 7 планет) и art/hut_doors.png.
// Запуск: node tools/huts.js   (после этого Godot --import)
const zlib=require('zlib'),fs=require('fs'),path=require('path');
const W=255,D=180,M=15,TOP=112,CW=W+2*M,CH=TOP+D+18;
const hash=(x,y,s=0)=>{let h=(x*374761393+y*668265263+s*982451653)|0;h=Math.imul(h^(h>>>13),1274126177);return((h^(h>>>16))>>>0)/4294967296};
const sm=t=>t*t*(3-2*t);
const noise=(x,y,s)=>{const a=Math.floor(x),b=Math.floor(y),u=sm(x-a),v=sm(y-b);return (hash(a,b,s)*(1-u)+hash(a+1,b,s)*u)*(1-v)+(hash(a,b+1,s)*(1-u)+hash(a+1,b+1,s)*u)*v};
const fbm=(x,y,s)=>noise(x,y,s)*.55+noise(x*2.1,y*2.1,s+7)*.3+noise(x*4.3,y*4.3,s+13)*.15;
const hex=s=>s.match(/\w{6}/g).map(c=>[0,2,4].map(i=>parseInt(c.substr(i,2),16)));
// палитры от тени к свету
const R={conc:hex('12171d 232b32 3a444a 566062 78807c a3a89d d0d2c0'),pale:hex('141c26 2a3844 48606a 70898e 9bb0ae c7d5cc f0f5e8'),
 metal:hex('10161c 1f2a33 33444e 4c626c 6d858c 9cb1b2 d4e0d8'),rust:hex('1a100e 351c15 5a2c1c 834224 ae5d2e d18646 eeb873'),
 olive:hex('0f1511 1d271b 303d27 485636 65734a 8b9565 bdc08e'),olive2:hex('0d1310 18211a 263124 384532 4f5e42 6f7c58 98a07a'),
 flesh:hex('1a060e 360a18 5c1022 86182c b32c36 d8534a f39a7a'),bone:hex('2a2018 54432f 84704e b29c74 d8c79c f1e6c4 fffbe6'),
 dark:hex('05070a 0a0e12 11171c 1a2228 263037 35424a 4a5a62'),wood:hex('170f0b 2d1c12 48301d 67472b 8a643c b08a57 d6b981'),
 yel:hex('1e1608 4a340c 7d590f b28116 dda92a f6cd55 fff0a8'),sand:hex('1f1810 3c3020 5f4e34 85704c a89266 c9b486 e8d9b0')};
const TURF=[hex('0a1610 12281a 1d3f26 2c5a32 437a40 68a052 a0cc6c'),hex('24303e 41566a 6d8aa0 9cb8c8 c4d9e2 e4f0f4 ffffff'),hex('0b0909 171211 261d1a 3a2b25 54403a 74594c a08070'),hex('120a18 241230 3c1d4e 5a2e70 7f4696 ab68bc d99be0'),hex('090c18 121a34 1e2c58 32488a 5478c0 84b4ea c8f0ff'),hex('071618 0e2c2e 184a48 287068 48a088 88cc9c e8c49a'),hex('18060a 340c12 5c161c 862830 b04840 d87c60 f8c49c')];
const GL={cyan:hex('0c4a5c 1b93ac 55e2f2 c6fdff'),warm:hex('5c2f0c b0661a ffb63c fff0b0'),red:hex('5a0f12 b02420 ff5a3c ffd0a0'),yolk:hex('7a3208 c86a12 ffab30 fff0a0')};
const names=['conc','pale','metal','rust','olive','olive2','flesh','bone','dark','wood','yel','sand','turf'];
class B{
 constructor(pl,sd){this.pl=pl;this.sd=sd;this.h=new Float32Array(W*D);this.m=new Uint8Array(W*D);this.t=new Uint8Array(W*D);this.win=[];this.lamps=[]}
 // f(x,y) -> [высота, материал, узор верха] или null; побеждает более высокое
 put(f,x0=0,y0=0,x1=W,y1=D){for(let y=Math.max(0,y0|0);y<Math.min(D,y1);y++)for(let x=Math.max(0,x0|0);x<Math.min(W,x1);x++){const r=f(x,y);if(r&&r[0]>this.h[y*W+x]){const i=y*W+x;this.h[i]=r[0];this.m[i]=names.indexOf(r[1]);this.t[i]=r[2]||0}}}
 block(x0,y0,x1,y1,h,m,t=0,cut=0,lean=0){this.put((x,y)=>{const a=Math.min(x-x0,x1-1-x),b=Math.min(y-y0,y1-1-y);if(a+b<cut)return null;const e=Math.min(a,b,(a+b-cut)*.7);return[lean?Math.min(h,e*lean+h*.55):h,m,t]},x0,y0,x1,y1)}
 rim(x0,y0,x1,y1,w,h,m,t=0,cut=0){this.put((x,y)=>{const a=Math.min(x-x0,x1-1-x),b=Math.min(y-y0,y1-1-y);if(a+b<cut)return null;return a<w||b<w||a+b<cut+w*1.4?[h,m,t]:null},x0,y0,x1,y1)}
 disc(cx,cy,r,h,m,t=0,ry=r*.72){this.put((x,y)=>((x-cx)/r)**2+((y-cy)/ry)**2<=1?[h,m,t]:null,cx-r,cy-ry,cx+r+1,cy+ry+1)}
 dome(cx,cy,r,z,h,m,t=0,ry=r*.72){this.put((x,y)=>{const q=((x-cx)/r)**2+((y-cy)/ry)**2;return q<=1?[z+h*Math.sqrt(1-q),m,t]:null},cx-r,cy-ry,cx+r+1,cy+ry+1)}
 cone(cx,cy,r,z,h,m){this.put((x,y)=>{const q=Math.hypot((x-cx)/r,(y-cy)/(r*.72));return q<=1?[z+h*(1-q),m,0]:null},cx-r,cy-r,cx+r+1,cy+r+1)}
 line(x0,y0,x1,y1,r,z,m){const l=Math.hypot(x1-x0,y1-y0);for(let k=0;k<=l;k++){const x=x0+(x1-x0)*k/l,y=y0+(y1-y0)*k/l;this.put((a,b)=>{const q=Math.hypot(a-x,(b-y)*1.3);return q<=r?[z+Math.sqrt(Math.max(0,r*r-q*q)),m,k%14<2?9:0]:null},x-r-1,y-r-1,x+r+2,y+r+2)}}
 render(){
  const col=new Float32Array(CW*CH*4),dp=new Float32Array(CW*CH).fill(-1),hz=new Float32Array(CW*CH),glow=new Uint8Array(CW*CH);
  const H=(x,y)=>x<0||y<0||x>=W||y>=D?0:this.h[y*W+x];
  const set=(sx,sy,c,y,z,g)=>{if(sy<0||sy>=CH)return;const i=sy*CW+sx;col[i*4]=c[0];col[i*4+1]=c[1];col[i*4+2]=c[2];col[i*4+3]=255;dp[i]=y;hz[i]=z;glow[i]=g?1:0};
  const ramp=(m,v,x,y)=>{const p=names[m]=='turf'?TURF[this.pl]:R[names[m]];const d=((x+y*2)%4)/4*.5-.19;return p[Math.max(0,Math.min(6,Math.round(v+d)))]};
  const T=names.indexOf('turf');
  for(let x=0;x<W;x++)for(let y=0;y<D;y++){
   const i=y*W+x,h=this.h[i];if(h<=0)continue;const m=this.m[i],t=this.t[i],sy=Math.round(y+TOP-h);
   // верх: свет слева-сверху, падающая тень от высоких соседей
   const gx=(H(x+2,y)-H(x-2,y))/4,gy=(H(x,y+2)-H(x,y-2))/4;const cl=(v,a)=>Math.max(-a,Math.min(a,v));
   let v=4.1+cl(gx,1.6)*1.05+cl(gy,1.6)*.75;
   let sh=0;for(let k=2;k<30;k+=2)if(H(x-k,y-(k>>1))>h+k*.9+2){sh=1.5;break}v-=sh;
   let ao=0;if(H(x,y-3)>h+5||H(x-3,y)>h+5||H(x+3,y)>h+5)ao=.7;v-=ao;
   const n=fbm(x/17,y/14,this.sd);v+=(n-.5)*1.7+(hash(x,y,this.sd)-.5)*.55;
   let mm=m;const nm=names[m];
   if(t==1){if(x%20==0||y%16==0)v-=1.5;else if(x%20==1||y%16==1)v+=.6}            // плиты
   if(t==2){const k=x%6;v+=k<2?.9:k>3?-1.1:0;if(y%34<2)v-=1.4;if(fbm(x/22,y/30,this.sd+3)>.60)mm=names.indexOf('rust')} // рифлёный лист
   if(t==3){if((x+y)%9<1||(x-y+900)%9<1)v-=1.6}                                      // решётка
   if(t==4){v-=2.2;if(x%7==0)v+=1.4}                                               // жалюзи
   if(t==9)v-=1.6;
   if(nm=='flesh'){v+=(noise(x/4,y/3,this.sd+9)-.5)*2.4;if(Math.abs(noise(x/9,y/8,this.sd+5)-.5)<.035)v+=1.6}
   if(nm=='conc'&&Math.abs(noise(x/15,y/11,this.sd+21)-.5)<.018)v-=1.8;            // трещины
   if(nm!='flesh'&&nm!='bone'&&nm!='turf'&&t!=2&&t!=4&&t!=3){const g=fbm(x/13,y/10,this.sd+31);const e=Math.min(x,W-x,y,D-y)<9?.09:0;if(g+e>(nm=='metal'||nm=='pale'?.70:.63)){mm=T;v+=.1+(hash(x,y>>1,3)-.5)*1.6-.7}}
   if(t>=20){const g=[GL.cyan,GL.warm,GL.red,GL.yolk][t-20];const e=cl(gx+gy*.7,2);set(x+M,sy,g[Math.max(0,Math.min(3,Math.round(1.7+e*.8+(hash(x>>1,y>>1,5)-.5)*.8)))],y,h,1)}
   else set(x+M,sy,ramp(mm,v,x,y),y,h,0);
   // передняя стена
   const hn=H(x,y+1),drop=Math.round(h-hn);
   if(drop>=1){const steep=drop>4;for(let k=1;k<=drop;k++){const z=h-k;
     if(!steep){if(t>=20){const g=[GL.cyan,GL.warm,GL.red,GL.yolk][t-20];set(x+M,sy+k,g[1],y,z,1)}else set(x+M,sy+k,ramp(mm,v-.55,x,y+k),y,z,0);continue}
     let w=2.35+cl((H(x+2,y)-H(x-2,y))/4,1)*.8+(z/70)*.7+(fbm(x/13,z/9,this.sd+40)-.5)*1.5+(hash(x,z|0,8)-.5)*.5;let wm=m;
     if(nm=='conc'||nm=='olive'||nm=='olive2'){const r=Math.floor(z/6),o=(r&1)*6;if(z%6<1)w-=1.1;else if((x+o)%12==0)w-=1;else if(hash(Math.floor((x+o)/12),r,this.sd)>.8)w+=.8;if(fbm(x/9,z/9,this.sd+50)>.66)wm=names.indexOf('rust')}
     if(nm=='pale'||nm=='metal'){if(x%16==0)w-=1.3;else if(x%16==1)w+=.8;if((z|0)%18==0)w-=1;if(x%16==4&&(z|0)%18==14)w+=1.6;if(fbm(x/6,z/22,this.sd+51)>.70)wm=names.indexOf('rust')}
     if(nm=='flesh')w+=(noise(x/4,z/4,this.sd+9)-.5)*2.6;
     if(nm=='wood'&&x%5==0)w-=1.4;
     if(k<=2)w+=1.7;if(z<4)w-=1.2;if(k==3)w-=.8;
     // мох свисает с края
     if(mm==T&&k<3+hash(x,1,this.sd)*9){wm=T;w+=.5}
     if(z<3+hash(x>>1,2,this.sd)*7&&nm!='flesh'&&hash(x>>2,4,this.sd)>.35){wm=T;w=2+hash(x,z|0,6)*2.4}
     let c=ramp(wm,w,x,z|0),g=0;
     for(const q of this.win)if(x>=q.x&&x<q.x+q.w&&z>=q.z&&z<q.z+q.h&&y>=q.y0&&y<=q.y1){const a=x-q.x,b=z-q.z;
       if(q.k=='slit')c=R.dark[a==0||b<1?3:(b>=q.h-1?0:1)];
       else if(a==0||b<1||a==q.w-1||b>=q.h-1)c=R.dark[b<1?5:2];
       else if(q.k=='stripe')c=(((a+b)>>2)&1)?R.yel[4]:R.dark[1];
       else if(q.k=='shut')c=R.metal[(b|0)%4==0?1:3+(hash(a>>3,b>>2,q.x)>.7?1:0)];
       else if(a%8==0||(q.h>9&&(b|0)==(q.h>>1)))c=R.dark[2];
       else{const G=GL[q.k];g=1;c=G[Math.min(3,1+((a+b*1.3|0)%9<3?1:0)+(hash(a>>3,q.x,2)>.6?1:0))];if(hash(a>>3,q.x,9)>.82){c=R.dark[1];g=0}}}
     set(x+M,sy+k,c,y,z,g)}}
  }
  // контуры: тёмный там, где начинается то, что ближе; светлая кромка по верхнему краю
  const out=Buffer.alloc(CW*CH*4);
  for(let y=0;y<CH;y++)for(let x=0;x<CW;x++){const i=y*CW+x;let c=[col[i*4],col[i*4+1],col[i*4+2]],a=col[i*4+3];
   const A=(dx,dy)=>{const X=x+dx,Y=y+dy;return X<0||Y<0||X>=CW||Y>=CH?-1:dp[Y*CW+X]};
   if(a>0&&!glow[i]){
    const d=dp[i],up=A(0,-1),dn=A(0,1),l=A(-1,0),r=A(1,0);
    if((dn>d+7)||(l>d+9)||(r>d+9))c=c.map(v=>v*.38);
    else if(up>=0&&up<d-7||up<0)c=c.map((v,k)=>Math.min(255,v*1.22+[16,22,26][k]));
    else if(l<0||r<0)c=c.map(v=>v*.55);
    // отсвет окон
    let g=0;for(const[u,w]of[[-2,0],[2,0],[0,2],[0,-2],[1,3],[-1,3]]){const j=(y+w)*CW+x+u;if(j>0&&j<glow.length&&glow[j])g++}
    if(g)c=c.map((v,k)=>Math.min(255,v+g*6));
   }
   out[i*4]=c[0];out[i*4+1]=c[1];out[i*4+2]=c[2];out[i*4+3]=a}
  // бурьян и обломки у подножия
  const base=TOP+D;const P=TURF[this.pl];
  const px=(x,y,c)=>{if(x<0||y<0||x>=CW||y>=CH)return;const i=(y*CW+x)*4;out[i]=c[0];out[i+1]=c[1];out[i+2]=c[2];out[i+3]=255};
  for(let x=M-4;x<M+W+4;x++){const g=fbm(x/12,3,this.sd+60);if(g>.50){const n=2+hash(x,7,this.sd)*9*(g-.2);for(let k=0;k<n;k++)px(x+(k>4?((x&1)?1:-1):0),base+2-k,P[Math.min(5,1+(k*.45|0)+(x%3==0?1:0))])}}
  for(let j=0;j<16;j++){const x=(hash(j,1,this.sd)*(W+10)|0)+M-6,s=2+hash(j,2,this.sd)*4|0,y=base+3+(hash(j,3,this.sd)*7|0);for(let b=0;b<s;b++)for(let a=0;a<s+2;a++)if(!((a==0||a==s+1)&&b==0))px(x+a,y+b-s,R.conc[b==0?5:b==s-1?1:3])}
  return out}
}
function vent(b,x,y,z,w=18,d=14,h=9){b.block(x,y,x+w,y+d,z+h,'metal',4);b.rim(x,y,x+w,y+d,2,z+h+1,'metal')}
function crate(b,x,y,z,s=13){b.block(x,y,x+s,y+s*.75,z+s*.8,'wood');b.rim(x,y,x+s,y+s*.75,2,z+s*.8+1,'wood')}
function barrel(b,x,y,z,m='rust'){b.disc(x,y,6,z+13,m);b.disc(x,y,4,z+12,m,9)}
function bags(b,x0,x1,y,z,rows=2){for(let r=0;r<rows;r++)for(let x=x0+(r&1)*5;x<x1;x+=11)b.dome(x+5,y,6.4,z+r*5,5,'sand',0,4.5)}
const HUT=[
 // склад: рифлёный свод на бетонном цоколе, сбоку плоская пристройка
 b=>{b.block(0,0,W,D,36,'conc',1,10);b.rim(0,0,W,D,6,42,'conc',0,10);
  b.put((x,y)=>{const u=(x-84)/74;return Math.abs(u)<1&&y>12&&y<D-3?[42+40*Math.sqrt(1-u*u),(y%52<4||y>D-9)?'conc':'metal',(y%52<4||y>D-9)?0:2]:null});
  for(const y of[40,104]){b.disc(84,y,11,96,'metal');b.disc(84,y,7,101,'metal',4)}
  b.block(182,26,236,70,56,'conc',1);b.rim(182,26,236,70,4,60,'conc');vent(b,192,36,56,30,20,7);
  b.block(176,92,238,138,40,'dark',3);b.rim(174,90,240,140,3,45,'metal');
  crate(b,182,146,36);crate(b,197,150,36,11);crate(b,184,144,46,10);barrel(b,222,154,36);barrel(b,233,158,36,'yel');
  b.line(170,20,170,170,2.6,42,'rust');b.line(170,80,240,80,2.4,42,'rust');
  b.disc(18,24,8,78,'rust');b.disc(18,24,5,79,'dark',9);
  b.win.push({x:36,w:96,z:44,h:13,k:'shut',y0:150,y1:D},{x:36,w:96,z:58,h:5,k:'stripe',y0:150,y1:D});
  for(const x of[52,72,92])b.win.push({x,w:14,z:66,h:8,k:'warm',y0:150,y1:D});
  for(const x of[14,42,188,216])b.win.push({x,w:22,z:18,h:11,k:'warm',y0:D-3,y1:D})},
 // лаборатория: два яруса панелей, гранёный стеклянный купол, баки и тарелка
 b=>{b.block(0,0,W,D,32,'pale',1,22);b.rim(0,0,W,D,5,36,'pale',0,22);
  b.block(38,16,217,146,50,'pale',1,30);b.rim(38,16,217,146,4,54,'metal',0,30);
  const cx=127,cy=80,r=60,ry=46;b.disc(cx,cy,r+6,57,'metal',0,ry+5);
  b.put((x,y)=>{const u=(x-cx)/r,v=(y-cy)/ry,q=u*u+v*v;if(q>1)return null;const z=Math.sqrt(1-q),a=Math.atan2(v,u)/(Math.PI*2)*12+24.25,e=Math.asin(z)/1.571*4;const fa=Math.abs(a-Math.round(a))*Math.sqrt(q)*32,fe=Math.abs(e-Math.round(e))*18;
   const h=57+42*z;if(z>.93)return[h+2,'metal',0];if(fa<1.6||(fe<1.4&&q>.05))return[h+1.2,'metal',0];const c=Math.floor(a)*7+Math.floor(e)*13;return[h,'metal',hash(c,3,1)>.42?20:4]});
  b.disc(cx,cy,5,110,'metal');b.disc(cx,cy,3,112,'metal',22);
  for(const[x,y]of[[24,56],[24,92],[231,56],[231,92]]){b.disc(x,y,15,50,'pale',0,11);b.dome(x,y,15,50,8,'pale',0,11);b.disc(x,y,16,38,'metal',0,12)}
  b.line(24,118,24,150,2.5,36,'metal');b.line(24,118,46,118,2.5,36,'metal');b.line(231,118,231,150,2.5,36,'metal');
  for(const x of[58,96,136,174]){b.put((X,Y)=>X>=x&&X<x+24&&Y>=150&&Y<168?[38+(168-Y)*.55,(X-x)%8==0||(Y-150)%6==0||X==x+23?'pale':'dark',0]:null)}
  b.disc(206,128,3,76,'metal');b.put((x,y)=>{const q=((x-206)/14)**2+((y-126)/9)**2;return q<=1?[70+q*9,'pale',0]:null});b.disc(206,126,2,86,'metal',22);
  for(const x of[30,60,176,206])b.win.push({x,w:24,z:15,h:9,k:'cyan',y0:D-3,y1:D});
  for(let x=70;x<180;x+=20)b.win.push({x,w:14,z:39,h:7,k:'cyan',y0:138,y1:146})},
 // казарма: скошенные стены, парапет с мешками, башня и бронеколпак
 b=>{b.block(0,0,W,D,40,'olive',1,16,1.6);b.put((x,y)=>{const a=Math.min(x-8,W-9-x),y1=Math.min(y-8,D-9-y);if(a<0||y1<0||a+y1<12)return null;const e=Math.min(a,y1);if(e>7)return null;return[(Math.floor((x+y*(a<7&&y1>7?1:0))/13)%2)?53:46,'conc',0]});
  b.block(20,14,84,66,66,'olive2',1);b.rim(20,14,84,66,5,80,'olive');b.block(20,14,84,66,72,'dark',3);
  b.disc(52,40,2,110,'metal');b.put((x,y)=>x>=53&&x<77&&y==40?[108-(x-53)*.1+Math.sin(x/4)*1.2,'flesh',0]:null);
  b.disc(170,74,40,52,'conc',0,29);b.dome(170,74,31,52,24,'metal',0,23);b.disc(170,74,8,80,'metal',9);
  b.line(176,92,190,142,3.4,62,'metal');b.line(162,92,176,142,3.4,62,'metal');b.block(158,84,186,99,72,'metal');
  bags(b,16,112,163,41,2);bags(b,142,232,163,41,2);
  crate(b,100,30,40);crate(b,116,34,40,11);barrel(b,108,58,40,'olive');barrel(b,121,60,40,'rust');vent(b,28,92,40,34,18,8);vent(b,28,120,40,34,18,8);
  b.line(222,24,222,120,2.2,42,'metal');b.disc(232,30,2.2,100,'metal');b.disc(232,30,2.8,103,'metal',22);
  b.put((x,y)=>{const n=fbm(x/16,y/12,77);return x>84&&x<150&&y>100&&y<158&&n>.50&&((x+y)%5<3)?[49+noise(x/9,y/9,4)*4,'olive2',0]:null});
  for(const x of[24,62,166,204])b.win.push({x,w:28,z:20,h:6,k:'slit',y0:D-14,y1:D});for(const x of[30,56])b.win.push({x,w:18,z:52,h:9,k:'warm',y0:60,y1:70})},
 // гнездо: разбитый бетон, из пролома лезет плоть
 b=>{const cr=(x,y)=>fbm(x/19,y/15,5);
  b.put((x,y)=>{const a=Math.min(x,W-1-x)+Math.min(y,D-1-y);if(a<14)return null;const e=Math.min(x,W-1-x,y,D-1-y);const n=cr(x,y);let h=e<8?46-(n>.52?14+hash(x>>3,y>>3,2)*14:0):(n>.60?16:36);return[h,'conc',e<8?0:1]});
  const lump=(x,y,r,z,h)=>b.put((X,Y)=>{const k=1+(noise(X/7,Y/6,x)-.5)*.35,q=(((X-x)/r)**2+((Y-y)/(r*.72))**2)*k;return q<=1?[z+h*Math.sqrt(1-q),'flesh',0]:null},x-r*1.3,y-r,x+r*1.3,y+r);
  lump(127,82,66,26,58);lump(80,104,34,24,36);lump(176,108,38,24,40);lump(110,46,30,24,40);lump(158,44,26,24,34);lump(30,150,24,10,34);lump(224,140,26,12,38);lump(212,34,22,30,26);lump(36,52,20,30,24);
  for(let i=0;i<24;i++){const a=i*2.4,r=.25+.7*((i*7)%24)/24,x=127+Math.cos(a)*58*r,y=82+Math.sin(a)*40*r;b.cone(x,y,5+hash(i,1,1)*3,b.h[(y|0)*W+(x|0)]-3,16+hash(i,2,1)*16,'bone')}
  for(const[x,y,r]of[[66,120,9],[92,126,7],[186,126,10],[206,118,7],[160,132,6],[124,132,8],[30,158,7],[226,152,8]]){b.dome(x,y,r+2,b.h[y*W+x]-2,6,'flesh');b.dome(x,y,r,b.h[y*W+x]-3,r*1.15,'flesh',23)}
  for(const[x0,x1]of[[44,30],[88,96],[150,140],[186,200],[236,228]])b.line(x0,120,x1,D-4,4.2,40,'flesh');
  // щупальца стекают по стене
  b.put((x,y)=>{for(const c of[20,52,92,168,206,238]){const d=Math.abs(x-c-Math.sin(y/5+c)*2);if(y>D-8&&d<4)return[47,'flesh',0]}return null});
  for(const x of[64,184])b.win.push({x,w:24,z:16,h:11,k:'red',y0:D-3,y1:D})}
];
function png(w,h,buf){const raw=Buffer.alloc((w*4+1)*h);for(let y=0;y<h;y++)buf.copy(raw,y*(w*4+1)+1,y*w*4,(y+1)*w*4);
 const T=[];for(let n=0;n<256;n++){let c=n;for(let k=0;k<8;k++)c=c&1?0xedb88320^(c>>>1):c>>>1;T[n]=c>>>0}
 const crc=b=>{let c=~0;for(const v of b)c=T[(c^v)&255]^(c>>>8);return(~c)>>>0};
 const ch=(t,d)=>{const o=Buffer.alloc(d.length+12);o.writeUInt32BE(d.length,0);o.write(t,4);d.copy(o,8);o.writeUInt32BE(crc(o.subarray(4,8+d.length)),8+d.length);return o};
 const ih=Buffer.alloc(13);ih.writeUInt32BE(w,0);ih.writeUInt32BE(h,4);ih[8]=8;ih[9]=6;
 return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',ih),ch('IDAT',zlib.deflateSync(raw,{level:9})),ch('IEND',Buffer.alloc(0))])}
const S=Buffer.alloc(CW*4*CH*TURF.length*4);
for(let p=0;p<TURF.length;p++)for(let t=0;t<4;t++){const b=new B(p,t*11+3);HUT[t](b);const o=b.render();for(let y=0;y<CH;y++)o.copy(S,((p*CH+y)*CW*4+t*CW)*4,y*CW*4,(y+1)*CW*4)}
const A=path.join(__dirname,'..','art');fs.writeFileSync(path.join(A,'huts.png'),png(CW*4,CH*TURF.length,S));
// дверь: портал с тамбуром, створка отъехала вбок
const dw=84,dh=74,DO=Buffer.alloc(dw*4*dh*4);
['conc','pale','olive','conc'].forEach((m,t)=>{const p=(x,y,c)=>{if(x<0||y<0||x>=dw||y>=dh)return;const i=(y*dw*4+x+t*dw)*4;DO[i]=c[0];DO[i+1]=c[1];DO[i+2]=c[2];DO[i+3]=255};
 const L=[GL.warm,GL.cyan,GL.warm,GL.red][t];
 for(let y=4;y<66;y++)for(let x=8;x<76;x++){const e=Math.min(x-8,75-x);if(y<8&&e<4-(y-4))continue;let v=y<18?4.6:2.6;v+=(fbm(x/8,y/8,t)-.5)*2;if(y>=18&&(y-18)%7==0)v-=1;if(y==17)v=6;if(y==18||y==19)v=1;if(e==0)v-=1.5;
   const n=t==3&&fbm(x/9,y/9,8)>.55?'flesh':m;p(x,y,R[n][Math.max(0,Math.min(6,Math.round(v+((x+y)%2)*.3)))])}
 for(let x=14;x<70;x++)for(let y=20;y<25;y++)p(x,y,((x+y)>>2)&1?R.yel[y==20?5:4]:R.dark[1]);
 for(let y=27;y<66;y++)for(let x=20;x<60;x++){const e=Math.min(x-20,59-x,y-27);let c;if(e<2)c=R.metal[e?2:4];else{const q=(y-29)/37;c=e<4?R.dark[0]:[0,1,2].map(k=>Math.round(R.dark[1][k]*(1-q*.45)+L[1][k]*q*.45));if(y>58&&(y%3==0))c=R.dark[3]}p(x,y,c)}
 for(let y=27;y<66;y++)for(let x=57;x<72;x++){const e=Math.min(x-57,71-x,y-27,65-y);p(x,y,R.metal[e==0?1:e==1?5:(y%12==3?2:3)])}
 for(let a=0;a<24;a++)p(64+Math.round(Math.cos(a/24*6.283)*4),46+Math.round(Math.sin(a/24*6.283)*4),R.yel[a>12?5:3]);p(64,46,R.yel[5]);
 for(const x of[13,68])for(let y=9;y<15;y++)for(let k=0;k<5;k++)p(x+k-1,y,L[y==9||k==0?1:(k==2?3:2)]);
 for(let y=66;y<71;y++)for(let x=16;x<66;x++)p(x,y,R[m][y==66?5:(x%9==0?1:3)])});
fs.writeFileSync(path.join(A,'hut_doors.png'),png(dw*4,dh,DO));
if(process.argv[2]){/* просмотр: первая планета крупно */const Z=2,o=Buffer.alloc(CW*2*Z*CH*2*Z*4);for(let y=0;y<CH*2*Z;y++)for(let x=0;x<CW*2*Z;x++){const X=(x/Z|0),Y=(y/Z|0),t=(X/CW|0)+2*(Y/CH|0),i=((Y%CH)*CW*4+t*CW+X%CW)*4,j=(y*CW*2*Z+x)*4;const a=S[i+3]?1:0;for(let k=0;k<3;k++)o[j+k]=a?S[i+k]:[24,46,30][k];o[j+3]=255}fs.writeFileSync(process.argv[2],png(CW*2*Z,CH*2*Z,o))}
console.log(CW,CH,'foot',TOP+D);
