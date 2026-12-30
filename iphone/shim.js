/* Gives the calendar page the functions it uses in the Android app. App.swift fills in window.SAVED before the page loads. */
{
const saved=window.SAVED||{},tell=m=>window.webkit.messageHandlers.app.postMessage(m);
const keep=(name,text)=>{saved[name]=text;tell({do:'save',name,text})};
const rol=(x,n)=>x<<n|x>>>32-n;
function sha1(bytes){
  const n=bytes.length,m=new Uint8Array((n+8>>6)+1<<6),v=new DataView(m.buffer);
  m.set(bytes);m[n]=128;v.setUint32(m.length-4,n*8);
  let h=[0x67452301,0xefcdab89,0x98badcfe,0x10325476,0xc3d2e1f0];
  for(let o=0;o<m.length;o+=64){
    const w=[];let[a,b,c,d,e]=h;
    for(let i=0;i<80;i++){
      w[i]=i<16?v.getInt32(o+i*4):rol(w[i-3]^w[i-8]^w[i-14]^w[i-16],1);
      const f=i<20?(b&c|~b&d)+0x5a827999:i<40?(b^c^d)+0x6ed9eba1:i<60?(b&c|b&d|c&d)+0x8f1bbcdc:(b^c^d)+0xca62c1d6;
      const t=rol(a,5)+f+e+w[i]|0;e=d;d=c;c=rol(b,30);b=a;a=t;
    }
    h=[h[0]+a|0,h[1]+b|0,h[2]+c|0,h[3]+d|0,h[4]+e|0];
  }
  const out=new Uint8Array(20),d=new DataView(out.buffer);h.forEach((x,i)=>d.setInt32(i*4,x));return out;
}
function hmac(k,msg){
  if(k.length>64)k=sha1(k);
  const pad=x=>Uint8Array.from({length:64},(_,i)=>(k[i]||0)^x);
  return sha1([...pad(0x5c),...sha1([...pad(0x36),...msg])]);
}
function base32(s){
  const out=[];let bits=0,have=0;
  for(const c of s.toUpperCase()){const v='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'.indexOf(c);if(v<0)continue;
    bits=bits<<5|v;have+=5;if(have>=8){have-=8;out.push(bits>>have&255);bits&=(1<<have)-1}}
  return out;
}
window.AndroidApp={
  load:()=>saved.events||'null',save:t=>keep('events',t),
  loadKey:()=>saved.key||'null',saveKey:t=>keep('key',t),
  loadSchool:()=>saved.school||'null',saveSchool:t=>keep('school',t),
  otp(secret,millis){   // the six-digit, 30-second code (TOTP) that WebUntis expects for an app key
    const c=new Uint8Array(8);new DataView(c.buffer).setBigUint64(0,BigInt(Math.floor(millis/30000)));
    const h=hmac(base32(secret),c),o=h[19]&15;
    return((h[o]&127)<<24|h[o+1]<<16|h[o+2]<<8|h[o+3])%1e6;
  },
  http:(id,url,body)=>tell({do:'http',id,url,body})
};
}
