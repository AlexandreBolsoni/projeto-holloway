import fs from "fs";
const out = process.argv[2], urls = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const ERAS = [
 { n:1, title:"Segunda Guerra", date:"1938", tri:"1º trimestre", font:"'Barlow Condensed'", gf:"Barlow+Condensed:wght@500;600;700", num:"'Barlow Condensed'",
   bg:"#1F1C15", ink:"#EFE6CC", mut:"#B5AB8E", line:"#EFE6CC26", acc:"#DDB04E", btn:"#EFE6CC", btnInk:"#1F1C15", r:"0px", br:"2px", sheet:"#1F1C15", bar:"8px", track:"#EFE6CC20", mapf:"sepia(.55) saturate(.95) brightness(1.02)", hanf:"sepia(.45) saturate(.75) brightness(.74)", under:"#1F1C15", ring:"#D9A93F",
   v:"Jaguar Mk I", vt:"Tanque leve", parts:[["Chassi","Leve Rebitado"],["Motor","Gasolina 250 cv"],["Blindagem","Chapa de Aço 25 mm"],["Canhão","37 mm Tiro Rápido"]], say:"O motor sobra para este peso. Dá para subir a blindagem para 80 mm sem perder velocidade.", cost:"$ 18M", stats:[["Ataque","24"],["Defesa","26"],["Velocidade","42 km/h"]], sel:0 },
 { n:2, title:"Guerra Fria", date:"1962", tri:"3º trimestre", font:"Jost", gf:"Jost:wght@400;500;600", num:"Jost",
   bg:"#10211F", ink:"#EDF1EA", mut:"#A6B8B1", line:"#EDF1EA26", acc:"#F0924A", btn:"#F0924A", btnInk:"#14201E", r:"32px", br:"999px", sheet:"#10211F", bar:"4px", track:"#EDF1EA22", mapf:"saturate(.9)", hanf:"saturate(.75) hue-rotate(-8deg)", under:"#10211F", ring:"#F0924A",
   v:"Gavião H-2", vt:"Helicóptero de ataque", parts:[["Fuselagem","Perfil Estreito"],["Rotor","Quadripá de Fibra"],["Motor","Turbinas Gêmeas"],["Missão","Foguetes 70 mm"]], say:"Sobra empuxo no rotor. Mísseis guiados cabem aqui, mas pedem mais pesquisa.", cost:"$ 46M", stats:[["Ataque","58"],["Alcance","410 km"],["Sustentação","52"]], sel:2 },
 { n:3, title:"Guerra Tecnológica", date:"2031", tri:"2º trimestre", font:"Rajdhani", gf:"Rajdhani:wght@500;600;700", num:"Rajdhani",
   bg:"#080C15", ink:"#F1F7FB", mut:"#A3B6CC", line:"#BFE9F826", acc:"#55D3EA", btn:"transparent", btnInk:"#9BEBFA", r:"0px", br:"4px", sheet:"linear-gradient(#080C1500,#080C15E8 26%,#080C15)", bar:"2px", track:"#BFE9F82E", mapf:"brightness(.95) contrast(1.08)", hanf:"brightness(.82) contrast(1.12) saturate(.8)", under:"#080C15", ring:"#55D3EA",
   v:"Harpia X-5", vt:"Caça furtivo", parts:[["Fuselagem","Furtiva 5ª Geração"],["Motor","Turbofan Vetorial"],["Sensores","Radar Furtivo AESA"],["Carga","Baia Interna"]], say:"Projeto equilibrado. O limite agora é a indústria: cada unidade leva dois turnos.", cost:"$ 112M", stats:[["Ataque","86"],["Alcance","2.940 km"],["Furtividade","Alta"]], sel:1 },
];
const S = (p, s=24) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${p}</svg>`;
const I = {
 mapa:`<path d="M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2z"></path><path d="M9 4v14M15 6v14"></path>`,
 pais:`<path d="M5 21V4M5 5c5-3 8 3 14 0v9c-6 3-9-3-14 0"></path>`,
 gab:`<circle cx="9" cy="8" r="3.2"></circle><path d="M3 20c0-4 3-6 6-6s6 2 6 6M16 5.2a3.2 3.2 0 010 5.8M18 14.4c2 .8 3 2.700 3 5.600"></path>`,
 ofi:`<path d="M14.500 6.500a4 4 0 015-1.800l-2.700 2.700 1.800 1.800 2.700-2.700a4 4 0 01-5.300 5L8 19.500a2.100 2.100 0 01-3-3l8-8a4 4 0 011.500-2z"></path>`,
 pause:`<path d="M9 6v12M15 6v12"></path>`, chev:`<path d="M9 6l6 6-6 6"></path>`,
};
const RC = 2 * Math.PI * 29;
const play = '<path d="M9 6.500v11l9-5.500z" fill="currentColor"></path>';
const anel = (e, live) => `<svg width="64" height="64" viewBox="0 0 64 64" fill="none" aria-hidden="true" style="position: absolute; inset: 0"><circle cx="32" cy="32" r="29" stroke="${e.track}" stroke-width="3"></circle><circle${live ? ' class="anel" ref="{{ ring }}"' : ""} cx="32" cy="32" r="29" stroke="${e.acc}" stroke-width="3" stroke-dasharray="${RC.toFixed(1)}" stroke-dashoffset="${(RC * 7 / 12).toFixed(1)}" transform="rotate(-90 32 32)"></circle></svg>`;
const MEIO = "position: relative; width: 64px; height: 64px; border: 0; padding: 0; background: none; display: flex; align-items: center; justify-content: center";
const bolhaSt = e => `position: absolute; left: 44px; top: -34px; width: 44px; height: 44px; box-sizing: border-box; border: 0; border-radius: 50%; padding: 0; background: ${e.acc}; color: ${e.bg}; display: flex; align-items: center; justify-content: center; font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 19px; line-height: 1`;
const tempo = e => `<div data-tempo style="position: relative; width: 64px; height: 64px; margin: 0 8px; flex: none">
<button type="button" onClick="{{ toggle }}" aria-label="{{ timeLabel }}" style="${MEIO}; color: ${e.ink}">${anel(e, 1)}<sc-if value="{{ running }}" hint-placeholder-val="{{ true }}">${S(I.pause, 28)}</sc-if><sc-if value="{{ stopped }}" hint-placeholder-val="{{ false }}">${S(play, 28)}</sc-if></button>
<sc-if value="{{ running }}" hint-placeholder-val="{{ true }}"><button type="button" class="bolha" onClick="{{ faster }}" aria-label="{{ speedLabel }}" style="${bolhaSt(e)}">{{ speed }}</button></sc-if>
</div>`;
const tempoCss = `@media (prefers-reduced-motion: no-preference){@keyframes anel{from{stroke-dashoffset:${RC.toFixed(1)}}to{stroke-dashoffset:0}}.anel{animation:anel 48s linear -20s infinite}@keyframes bolha{from{transform:translate(-26px,34px) scale(.15)}70%{transform:translate(2px,-3px) scale(1.08)}to{transform:none}}.bolha{animation:bolha .38s ease-out}}
`;
const tempoJs = `class Component extends DCLogic {
constructor(props) { super(props); this.state = { running: true, i: 0 }; this.el = null; this.ring = el => { this.el = el; }; }
componentDidUpdate() {
if (!this.el || !this.el.getAnimations) return;
this.el.getAnimations().forEach(a => { a.playbackRate = [1, 5, 10][this.state.i]; if (this.state.running) a.play(); else a.pause(); });
}
renderVals() {
const { running, i } = this.state, speed = ['1x', '5x', '10x'][i];
return {
running, stopped: !running, speed, ring: this.ring,
timeLabel: running ? 'Parar o tempo' : 'Fazer o tempo correr',
speedLabel: 'Velocidade ' + speed + '. Tocar para trocar',
toggle: () => this.setState({ running: !running }),
faster: () => this.setState({ i: (i + 1) % 3 })
};
}
}`;
const file = (e, s) => e.n === 1 && s === "Mapa" ? "Main" : `Era${e.n}${s}`;
const nav = (e, cur, ground) => {
  const it = (s, label, ic) => {
    const on = s === cur, st = `flex: 1; min-height: 56px; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 3px; font-size: 13px; text-decoration: none; background: none; border: 0; padding: 0; font-family: Inter, sans-serif; color: ${on ? e.acc : e.mut}; font-weight: ${on ? 600 : 400}`;
    return `<a href="${s === "Gabinete" ? s : file(e, s)}.dc.html" style="${st}"${on ? ' aria-current="page"' : ""}>${S(I[ic])}<span>${label}</span></a>`;
  };
  return `<nav aria-label="Principal" style="position: absolute; left: 0; right: 0; bottom: 0; height: 96px; box-sizing: border-box; padding: 8px 12px 20px; display: flex; align-items: center; ${ground}">
${it("Mapa","Mapa","mapa")}${it("Pais","País","pais")}
${tempo(e)}
${it("Gabinete","Gabinete","gab")}${it("Oficina","Oficina","ofi")}
</nav>`;
};
const btn = (e, t, extra="") => `<button type="button" style="min-height: 48px; padding: 0 22px; border: ${e.n===3?`1px solid ${e.acc}`:"0"}; border-radius: ${e.br}; background: ${e.btn}; color: ${e.btnInk}; font-family: ${e.font}, sans-serif; font-size: 19px; font-weight: 600; ${extra}">${t}</button>`;
const wrap = (e, title, body) => `<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<title>${title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=${e.gf}&amp;family=Inter:wght@400;500;600&amp;display=swap">
<style>
body{margin:0}
a{color:${e.acc}}a:hover{color:${e.ink}}
${body.includes("data-tempo") ? tempoCss : ""}${body.includes("data-mini") ? miniCss : ""}${/class="p\d"/.test(body) ? poCss : ""}</style>
</helmet>
${body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":390,"height":844}}'>
${body.includes("data-tempo") ? tempoJs : "class Component extends DCLogic {\nrenderVals() { return {}; }\n}"}
</script>
</body>
</html>
`;
const root = (e, inner, bg) => `<div style="position: relative; width: 390px; height: 844px; box-sizing: border-box; overflow: hidden; background: ${bg}; color: ${e.ink}; font-family: Inter, sans-serif; font-size: 15px; line-height: 1.45">\n${inner}\n</div>`;
const H = (e, size, t, tag="h1") => `<${tag} style="margin: 0; font-family: ${e.font}, sans-serif; font-weight: ${e.n===2?500:600}; font-size: ${size}px; line-height: 1.05">${t}</${tag}>`;

// Contador de forças da lateral direita
const F = {
 tropas:'<path d="M12 3C8.700 3 6.500 5.200 6.500 8v1.200h11V8c0-2.800-2.200-5-5.500-5z"></path><path d="M8.200 10.400h7.600c0 2.600-1.600 4.200-3.800 4.200s-3.800-1.600-3.800-4.200z"></path><path d="M4 21c0-3.300 2.700-5.300 5.600-5.600l2.400 2.100 2.400-2.100C17.300 15.700 20 17.700 20 21z"></path>',
 tanques:'<path fill-rule="evenodd" d="M7 6h7l1.800 3H23v2.200h-6.200l.7 1.800H21l1.500 2.500L21 19H3l-1.500-3.500L3 13h3.500L7 6zm-2.200 9.500a1.500 1.500 0 1 0 0 3 1.500 1.500 0 0 0 0-3zm4.800 0a1.500 1.500 0 1 0 0 3 1.500 1.500 0 0 0 0-3zm4.800 0a1.500 1.500 0 1 0 0 3 1.500 1.500 0 0 0 0-3zm4.800 0a1.500 1.500 0 1 0 0 3 1.500 1.500 0 0 0 0-3z"></path>',
 avioes:'<path d="M12 2l2 6.500 8 4v2.200l-8-2.200V18l3 2v2l-5-1.300L7 22v-2l3-2v-5.500l-8 2.200v-2.200l8-4L12 2z"></path>',
 helis:'<path d="M2 3.500h18V5h-8.100v2.100c2.700.2 4.900 1.800 5.800 4.200l.3.700H22V9.500h1.500v6H22V14l-6.300 1.100c-.8 1.500-2.400 2.400-4.200 2.400H7.200c-2.600 0-4.700-2-4.700-4.400C2.500 9.800 5.600 7.200 10.100 7V5H2V3.500zM8.600 8.900c-2.400.5-4 2-4.100 3.900h4.100V8.900zM4 19h1.600l.5-1h1.700l-.5 1h4.900l-.5-1h1.700l.5 1H17c1 0 1.700-.4 2.200-1l1.100 1c-.8 1-1.900 1.500-3.300 1.500H4V19z"></path>',
 navios:'<path d="M9 4h4v3h3l1.500 4H22l-2.500 7H4.500L2 11h4.500L8 7h1V4zm-3 16h12l1.500 2H4.500L6 20z"></path>',
 intel:'<path fill-rule="evenodd" d="M12 5.500C5.500 5.500 2 12 2 12s3.500 6.500 10 6.500S22 12 22 12s-3.500-6.500-10-6.500zM12 8a4 4 0 1 1 0 8 4 4 0 0 1 0-8zm0 2.200a1.800 1.800 0 1 0 0 3.600 1.800 1.800 0 0 0 0-3.600z"></path>',
};
const FN = [["tropas","Tropas"],["tanques","Tanques"],["avioes","Aviões"],["helis","Helicópteros"],["navios","Navios"],["intel","Inteligência"]];
const MT = 6, mp = s => (s / MT * 100).toFixed(2) + "%";
let miniCss = "@media (prefers-reduced-motion: no-preference){@keyframes mg{to{transform:rotate(360deg)}}.mg{animation:mg 1.3s linear infinite}";
[0, 1, 2].forEach(i => { const a = i * 2;
  miniCss += `@keyframes mi${i}{${i ? `0%,${mp(a)}{opacity:0;transform:scale(.7)}` : "0%{opacity:0;transform:scale(.7)}"}${mp(a + .22)},${mp(a + 1.78)}{opacity:1;transform:none}${mp(a + 2)}${i < 2 ? ",100%" : ""}{opacity:0;transform:scale(1.15)}}.mi${i}{animation:mi${i} ${MT}s linear infinite}@keyframes mf${i}{0%,${mp(a + .25)}{clip-path:inset(0 100% 0 0)}${mp(a + 1.6)},100%{clip-path:inset(0 0 0 0)}}.mf${i}{animation:mf${i} ${MT}s linear infinite}`; });
miniCss += "}\n";
const mini = (e, z) => { const w = Math.max(3, z / 26), rr = (z - w) / 2, c = 2 * Math.PI * rr, k = z * .5; return `<div data-mini role="status" aria-label="Carregando" style="position: relative; flex: none; width: ${z}px; height: ${z}px"><svg width="${z}" height="${z}" fill="none" aria-hidden="true" style="position: absolute; inset: 0"><circle cx="${z / 2}" cy="${z / 2}" r="${rr}" stroke="${e.track}" stroke-width="${w}"></circle></svg><svg class="mg" width="${z}" height="${z}" fill="none" aria-hidden="true" style="position: absolute; inset: 0"><circle cx="${z / 2}" cy="${z / 2}" r="${rr}" stroke="${e.acc}" stroke-width="${w}" stroke-dasharray="${(c * .28).toFixed(1)} ${c.toFixed(1)}"></circle></svg>${["tanques", "avioes", "navios"].map((n, i) => `<div class="mi${i}" aria-hidden="true" style="position: absolute; left: ${z / 2 - k / 2}px; top: ${z / 2 - k / 2}px; width: ${k}px; height: ${k}px; opacity: ${i ? 0 : 1}"><svg width="${k}" height="${k}" viewBox="0 0 24 24" fill="none" stroke="${e.mut}" stroke-width="${Math.max(.7, 22 / k).toFixed(2)}" style="position: absolute; inset: 0">${F[n]}</svg><div class="mf${i}" style="position: absolute; inset: 0; clip-path: inset(0 40% 0 0)"><svg width="${k}" height="${k}" viewBox="0 0 24 24" fill="${e.ink}">${F[n]}</svg></div></div>`).join("")}</div>`; };
const RAIL = { 1:["5","24","12","0","6",""], 2:["8","60","42","14","11",""], 3:["8","96","70","38","14",""] };
const LVL = { 1:"20", 2:"45", 3:"62" }, MAKING = { 1:1, 2:3, 3:2 }, OPEN = { 1:"tropas", 2:"helis", 3:"intel" };
// sel vazio: contador solto sobre o mapa. sel preenchido: o painel está aberto ao lado.
const rail = (e, sel) => {
  const box = { 1:`background: ${e.bg}F2; border-left: 3px solid ${e.ink}`, 2:`background: ${e.bg}F0; border-radius: 28px`, 3:`background: ${e.bg}B8; border-left: 1px solid ${e.acc}66` }[e.n];
  const pos = e.n === 2 ? "right: 8px; width: 56px; top: 102px; padding: 8px 0" : "right: 0; width: 60px; top: 108px; padding: 4px 0";
  return `<nav aria-label="Forças" style="position: absolute; ${pos}; box-sizing: border-box; display: flex; flex-direction: column; ${sel ? "" : box}">${FN.map(([k, t], i) => {
    const v = k === "intel" ? LVL[e.n] : RAIL[e.n][i], on = k === sel, mk = i === MAKING[e.n], zero = v === "0";
    const mark = on ? { 1:`background: ${e.acc}; color: ${e.bg}`, 2:`background: ${e.acc}; color: ${e.btnInk}; border-radius: 22px`, 3:`box-shadow: inset 2px 0 0 ${e.acc}; background: ${e.acc}1F; color: ${e.acc}` }[e.n] : `color: ${zero ? e.mut : e.ink}`;
    return `<a href="Era${e.n}Forcas.dc.html" aria-label="${t}: ${k === "intel" ? "nível " : ""}${v}${mk ? ", em produção" : ""}"${on ? ' aria-current="true"' : ""} style="position: relative; height: 58px; ${e.n === 2 ? "margin: 0 5px; " : ""}display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 0; text-decoration: none; ${mark}"><svg width="25" height="25" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">${F[k]}</svg><span style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 19px; line-height: 1">${v}</span>${mk && !on ? `<span aria-hidden="true" style="position: absolute; right: ${e.n === 2 ? 1 : 4}px; top: 5px; width: 8px; height: 8px; border-radius: ${e.n === 2 ? "50%" : "0"}; background: ${e.acc}"></span>` : ""}</a>`;
  }).join("")}</nav>`;
};
const FP = { 1:["1.240","14º do mundo"], 2:["4.860","9º do mundo"], 3:["11.300","7º do mundo"] };
const forcas = e => {
  const tones = { 1:["#EFE6CC","#DDB04E","#7F8E5C"], 2:["#F0924A","#8FC2B4","#EDF1EA"], 3:["#55D3EA","#8C98F6","#F1F7FB"] }[e.n];
  const split = (label, a) => `<div role="img" aria-label="${label}" style="display: flex; gap: 3px; height: 24px; margin-top: 18px">${a.map(([,v],i)=>`<div style="flex: ${v}; background: ${tones[i]}; border-radius: ${e.n===2?"8px":"0"}"></div>`).join("")}</div><div style="display: flex; justify-content: space-between; margin-top: 8px; font-size: 13px; color: ${e.mut}">${a.map(([t,,w],i)=>`<span style="display: flex; align-items: center; gap: 6px"><span aria-hidden="true" style="width: 9px; height: 9px; background: ${tones[i]}; border-radius: ${e.n===2?"50%":"0"}"></span>${t} <span style="color: ${e.ink}; font-weight: 600">${w}</span></span>`).join("")}</div>`;
  const row = (a, b, c) => `<button type="button" style="width: 100%; min-height: 58px; display: flex; align-items: center; gap: 10px; border: 0; border-top: 1px solid ${e.line}; background: none; padding: 0; color: ${e.ink}; font-family: Inter, sans-serif; font-size: 15px; line-height: 1.35; text-align: left"><span style="flex: 1">${a}<br><span style="font-size: 13px; color: ${e.mut}">${b}</span></span><span style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 21px; white-space: nowrap">${c}</span></button>`;
  const big = (n, t) => `<div style="margin-top: 16px; font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 50px; line-height: 1; color: ${e.acc}">${n}</div><div style="margin-top: 4px; color: ${e.mut}">${t}</div>`;
  const C = {
   1:{ t:"Tropas", big:big("97 mil", "soldados na ativa"), mid:split("Terra, mar e ar", [["Terra",60,"60 mil"],["Mar",17.5,"17 mil"],["Ar",19.5,"20 mil"]]), rows:row("Infantaria","4 divisões, 3 na Bolívia","4")+row("Blindada","1 divisão, em casa","1")+row("Forças especiais","Grupo Onça-Pintada","1 mil"), go:"Recrutar divisão", cost:"$ 12M", extra:`<label style="margin-top: 14px; min-height: 48px; display: flex; align-items: center; gap: 12px"><span style="flex: 1">Recrutar sozinho<br><span style="font-size: 13px; color: ${e.mut}">até chegar a 6 divisões</span></span><input type="checkbox" checked style="width: 24px; height: 24px; margin: 0; accent-color: ${e.acc}"></label>` },
   2:{ t:"Helicópteros", big:big("14", "em serviço, mais 3 a caminho"), mid:`<img src="${urls.heli}" alt="Gavião H-2, helicóptero de ataque" style="display: block; width: 280px; height: 172px; object-fit: contain; margin: 6px 0 0 0"><div style="margin-top: 10px; height: 4px; background: ${e.track}; border-radius: 4px"><div style="width: 60%; height: 100%; background: ${e.acc}; border-radius: 4px"></div></div>`, rows:row("Gavião H-2","Ataque","8")+row("Gavião H-1","Transporte","4")+row("Albatroz M-1","Marítimo","2"), go:"Produzir mais", cost:"$ 46M" },
   3:{ t:"Inteligência", big:big("62", "nível, de 100. 2.200 pessoas"), mid:split("Análise, campo e proteção", [["Análise",50,""],["Campo",25,""],["Proteção",25,""]]), rows:row("Argentina","Tropa estimada","70 a 75 mil")+row("Bolívia","Tropa estimada","30 a 40 mil")+row("Paraguai","Tropa estimada","12 a 15 mil")+row("Rússia","Tropa estimada","Sem dado"), go:"Investir", cost:"$ 20M" },
  }[e.n];
  const edge = { 1:`border-right: 3px solid ${e.ink}`, 2:"", 3:`border-right: 1px solid ${e.acc}66` }[e.n];
  const body = `<main style="position: absolute; left: 0; top: 0; bottom: 96px; width: ${e.n === 2 ? 318 : 330}px; box-sizing: border-box; padding: 28px 18px 0 20px; ${edge}">
<div style="display: flex; justify-content: space-between; align-items: center">${H(e, 40, C.t)}<a href="${file(e, "Mapa")}.dc.html" aria-label="Fechar e voltar ao mapa" style="width: 48px; height: 48px; margin-right: -12px; display: flex; align-items: center; justify-content: center; color: ${e.ink}">${S('<path d="M6 6l12 12M18 6L6 18"></path>')}</a></div>
${C.big}
${C.mid}
<div style="margin-top: 24px; border-bottom: 1px solid ${e.line}">${C.rows}</div>
${C.extra || ""}
<div style="position: absolute; left: 20px; right: 18px; bottom: 108px; display: flex; justify-content: space-between; align-items: flex-end"><div><div style="font-size: 13px; color: ${e.mut}">Poder de fogo do país</div><div style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 28px; line-height: 1.1">${FP[e.n][0]}</div></div><span style="font-size: 14px; color: ${e.mut}; padding-bottom: 3px">${FP[e.n][1]}</span></div>
<div style="position: absolute; left: 20px; right: 18px; bottom: 38px">${btn(e, `<span>${C.go}</span><span>${C.cost}</span>`, "width: 100%; min-height: 54px; display: flex; align-items: center; justify-content: space-between;")}</div>
</main>`;
  return wrap(e, `${e.title}: forças`, root(e, body + "\n" + rail(e, OPEN[e.n]) + "\n" + nav(e, "Mapa", `border-top: 1px solid ${e.line}`), e.bg));
};
const mapa = e => {
  const scrim = `<div style="position: absolute; left: 0; right: 0; top: 0; height: 130px; background: linear-gradient(#06090FD0, #06090F00)"></div>`;
  const top = `<div style="position: absolute; left: 20px; right: 20px; top: 24px; display: flex; align-items: flex-start; justify-content: space-between; color: #F6F3EA">
<div style="display: flex; gap: 4px"><a href="Pausa.dc.html" aria-label="Menu do jogo" style="width: 48px; height: 48px; margin: -4px 0 0 -14px; flex: none; display: flex; align-items: center; justify-content: center; color: #F6F3EA">${S('<path d="M4 7h16M4 12h16M4 17h16"></path>', 26)}</a><div><div style="font-family: ${e.font}, sans-serif; font-weight: 600; font-size: 34px; line-height: 1">${e.date}</div><div style="font-size: 14px; margin-top: 4px">${e.tri}</div></div></div>
<a href="Caixa.dc.html" aria-label="Ver caixa e recursos" style="text-decoration: none; background: none; border: 0; padding: 0; min-height: 48px; color: #F6F3EA; text-align: right; font-family: Inter, sans-serif"><span style="display: block; font-family: ${e.font}, sans-serif; font-weight: 600; font-size: 34px; line-height: 1">$ 120M</span><span style="display: block; font-size: 14px; margin-top: 4px">+ $ 8M por turno</span></a>
</div>`;
  const img = `<img src="${urls["map"+e.n]}" alt="Mapa da América do Sul com o Brasil em destaque e a linha da frente dentro da Bolívia" style="position: absolute; left: 0; top: 0; width: 390px; height: 693px; filter: ${e.mapf}">`;
  const lab = (x, y, t, s) => `<div style="position: absolute; left: ${x}px; top: ${y}px; color: #fff; font-family: ${e.font}, sans-serif; font-weight: 600; font-size: ${s}px; line-height: 1.1; text-shadow: 0 1px 4px #000, 0 0 2px #000">${t}</div>`;
  const base = (x, y, k, t) => `<div role="img" aria-label="${t}" style="position: absolute; left: ${x - 11}px; top: ${y - 11}px; width: 22px; height: 22px; box-sizing: border-box; display: flex; align-items: center; justify-content: center; background: ${e.bg}; color: ${e.ink}; border: 1px solid ${e.ink}99; border-radius: ${e.n === 2 ? "50%" : "0"}"><svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">${F[k]}</svg></div>`;
  const bases = base(150, 226, "avioes", "Base aérea de Manaus") + base(234, 338, "tropas", "Quartel de Brasília") + base(262, 390, "navios", "Base naval do Rio de Janeiro") + base(296, 262, "avioes", "Base aérea do Recife") + base(203, 438, "tropas", "Quartel de Porto Alegre");
  const edge = e.n === 1 ? `<div aria-hidden="true" style="position: absolute; left: 0; right: 0; top: 0; height: 9px; border-top: 3px solid ${e.ink}; background: repeating-linear-gradient(90deg, ${e.ink} 0 1px, transparent 1px 13px)"></div>` : "";
  const sheet = `<section style="position: absolute; left: 0; right: 0; bottom: 0; height: ${e.n===3?338:312}px; box-sizing: border-box; padding: ${e.n===3?62:30}px 20px 0; background: ${e.sheet}; border-radius: ${e.r} ${e.r} 0 0">${edge}
<div style="display: flex; align-items: center; justify-content: space-between; gap: 16px"><div>${H(e, 30, "Frente na Bolívia")}<p style="margin: 5px 0 0; color: ${e.mut}">3 divisões avançando</p></div><div style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 46px; line-height: 1; color: ${e.acc}; text-align: right">16%<div style="margin-top: 3px; font-family: Inter, sans-serif; font-weight: 400; font-size: 14px; line-height: 1.45; color: ${e.mut}">ocupado</div></div></div>
<div role="img" aria-label="16% do território ocupado" style="margin-top: 14px; height: ${e.bar}; background: ${e.track}; border-radius: ${e.n===2?"4px":"0"}"><div style="width: 16%; height: 100%; background: ${e.acc}; border-radius: ${e.n===2?"4px":"0"}"></div></div>
<div style="margin-top: 16px; display: flex; align-items: center; gap: 18px">${btn(e, "Reforçar a frente")}<button type="button" style="min-height: 48px; border: 0; background: none; padding: 0; color: ${e.ink}; font-family: Inter, sans-serif; font-size: 15px; text-decoration: underline; text-underline-offset: 4px">Negociar paz</button></div>
</section>`;
  return wrap(e, `${e.title}: mapa`, root(e, [img, scrim, top, bases, lab(186, 278, "Brasil", 26), lab(84, 364, "Bolívia", 16), rail(e, ""), sheet, nav(e, "Mapa", "")].join("\n"), e.under));
};
const pais = e => {
  const pil = [["Indústria",40],["Pesquisa",35],["Saúde",52],["Defesa",38]].map(([a,b]) => `<div style="display: grid; grid-template-columns: 84px minmax(0, 1fr) 30px; gap: 12px; align-items: center; height: 36px"><span>${a}</span><div style="height: ${e.bar}; background: ${e.track}; border-radius: ${e.n===2?"4px":"0"}"><div style="width: ${b}%; height: 100%; background: ${e.ink}; border-radius: ${e.n===2?"4px":"0"}"></div></div><span style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 20px; text-align: right">${b}</span></div>`).join("\n");
  const tones = { 1:["#EFE6CC","#DDB04E","#7F8E5C","#A8604A"], 2:["#F0924A","#8FC2B4","#EDF1EA","#4E7F78"], 3:["#55D3EA","#8C98F6","#F1F7FB","#2F7F97"] }[e.n];
  const b = [["Defesa",30],["Indústria",30],["Saúde",20],["Ciência",20]];
  const bar = `<div role="img" aria-label="Defesa 30, indústria 30, saúde 20 e ciência 20 por cento" style="display: flex; gap: 3px; height: 28px; margin-top: 12px">${b.map(([,v],i)=>`<div style="flex: ${v}; background: ${tones[i]}; border-radius: ${e.n===2?"8px":"0"}"></div>`).join("")}</div>
<div style="display: flex; gap: 3px; margin-top: 7px; font-size: 13px; color: ${e.mut}">${b.map(([a,v])=>`<div style="flex: ${v}">${a}<br><span style="color: ${e.ink}; font-weight: 600">${v}%</span></div>`).join("")}</div>`;
  const row = (a, c, to) => `<a href="${to}.dc.html" style="text-decoration: none; width: 100%; min-height: 50px; display: flex; align-items: center; gap: 10px; border: 0; border-top: 1px solid ${e.line}; background: none; padding: 0; color: ${e.ink}; font-family: Inter, sans-serif; font-size: 16px; text-align: left"><span style="flex: 1">${a}</span><span style="color: ${e.mut}; font-size: 14px">${c}</span>${S(I.chev, 18)}</a>`;
  const body = `<main style="position: absolute; left: 20px; right: 20px; top: 28px">
<div style="display: flex; justify-content: space-between; align-items: flex-end">${H(e, 48, "Brasil")}<span style="color: ${e.mut}; padding-bottom: 5px">Não alinhado</span></div>
<div style="display: flex; gap: 40px; margin-top: 18px"><div><div style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 38px; line-height: 1; color: ${e.acc}">$ 120M</div><div style="color: ${e.mut}; margin-top: 4px">+ $ 8M por turno</div></div><div><div style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 38px; line-height: 1">64%</div><div style="color: ${e.mut}; margin-top: 4px">de aprovação</div></div></div>
<div style="margin-top: 30px">${pil}</div>
<div style="margin-top: 32px; display: flex; justify-content: space-between; align-items: baseline">${H(e, 23, "Orçamento", "h2")}<span style="font-size: 13px; color: ${e.mut}">arraste para ajustar</span></div>
${bar}
<div style="margin-top: 32px; border-bottom: 1px solid ${e.line}">${row("Recursos e mercado","Petróleo baixo", "Recursos")}${row("Megaprojetos","1 em obra", "Obras")}${row("Territórios ocupados",e.n === 3 ? "1" : "Nenhum", "Ocupados")}</div>
</main>`;
  return wrap(e, `${e.title}: país`, root(e, body + "\n" + nav(e, "Pais", `border-top: 1px solid ${e.line}`), e.bg));
};
const ofi = e => {
  const types = ["Tanque","Avião","Helicóptero","Navio"].map((t,i) => `<button type="button" style="min-height: 44px; border: 0; border-bottom: 2px solid ${i===e.sel?e.acc:"transparent"}; background: none; padding: 0; font-family: Inter, sans-serif; font-size: 15px; font-weight: ${i===e.sel?600:400}; color: ${i===e.sel?e.ink:e.mut}"${i===e.sel?' aria-pressed="true"':""}>${t}</button>`).join("");
  const parts = e.parts.map(([a,b]) => `<a href="Pecas.dc.html" style="text-decoration: none; width: 100%; min-height: 46px; display: flex; align-items: center; gap: 10px; border: 0; border-top: 1px solid ${e.line}; background: none; padding: 0; color: ${e.ink}; font-family: Inter, sans-serif; font-size: 15px; text-align: left"><span style="width: 84px; color: ${e.mut}">${a}</span><span style="flex: 1; font-weight: 500">${b}</span>${S(I.chev, 18)}</a>`).join("");
  const fade = `<div style="position: absolute; left: 0; right: 0; top: 200px; height: 80px; background: linear-gradient(${e.bg}00, ${e.bg})"></div>`;
  const body = `<img src="${urls["h"+e.n]}" alt="${e.vt} ${e.v} no hangar" style="position: absolute; left: 0; top: 0; width: 390px; height: 280px; object-fit: cover; object-position: 48% 50%; filter: ${e.hanf}">${fade}
<main style="position: absolute; left: 20px; right: 20px; top: 284px">
<div style="display: flex; justify-content: space-between">${types}</div>
<div style="margin-top: 14px; display: flex; justify-content: space-between; align-items: baseline">${H(e, 34, e.v)}<span style="color: ${e.mut}">${e.vt}</span></div>
<div style="display: flex; justify-content: space-between; margin-top: 10px">${e.stats.map(([a,b])=>`<div><div style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: 24px; line-height: 1.1">${b}</div><div style="font-size: 13px; color: ${e.mut}">${a}</div></div>`).join("")}</div>
<div style="margin-top: 12px; border-bottom: 1px solid ${e.line}">${parts}</div>
<div style="margin-top: 12px; display: flex; align-items: center; gap: 14px"><p style="margin: 0; flex: 1; font-size: 13px; line-height: 1.4">${e.say}</p>${btn(e, `Produzir<br><span style="font-size: 15px">${e.cost}</span>`, "min-height: 56px; line-height: 1.15; flex: none; padding: 0 18px;")}</div>
</main>`;
  return wrap(e, `${e.title}: oficina`, root(e, body + "\n" + nav(e, "Oficina", `border-top: 1px solid ${e.line}`), e.bg));
};
const boards = {}, order = [], notes = {};
const put = (f, x, y, title, src) => { fs.writeFileSync(`${out}/${f}.dc.html`, src); boards[f + ".dc.html"] = { x, y, w: 390, h: 844, title, ...(f === "Atual" ? {} : { is_interactive: true }) }; order.push(f + ".dc.html"); };
ERAS.forEach((e, i) => {
  const y = i * 1200;
  notes["t" + e.n] = { x: 0, y: y - 240, text: `${e.title}, ${e.date}`, kind: "title1", maxW: 1800 };
  put(file(e, "Mapa"), 0, y, `${e.title}: mapa`, mapa(e)); put(file(e, "Pais"), 470, y, `${e.title}: país`, pais(e)); put(file(e, "Oficina"), 940, y, `${e.title}: oficina`, ofi(e)); put(file(e, "Forcas"), 1410, y, `${e.title}: forças`, forcas(e));
});
put("Atual", -560, 0, "Tela atual do jogo", wrap(ERAS[0], "Tela atual do jogo", `<div style="width: 390px; height: 844px; background: #14171c; display: flex; align-items: center"><img src="${urls.atual}" alt="Tela atual do mapa, com barras, cartões e painéis sobrepostos" style="width: 390px; height: 693px; display: block"></div>`));
notes.n1 = { x: -560, y: 900, w: 390, text: "Hoje: 23 botões na mesma tela.\n\nNa proposta: 14, contando os 6 do contador de forças. O resto aparece ao tocar.\n\nNúmeros e nomes são exemplos." };
// ---- Menu iniciar (3 opções) e telas que faltavam ----
const [E1, E2, E3] = ERAS;
const gear = `<circle cx="12" cy="12" r="3.2"></circle><path d="M12 2.800v2.700M12 18.500v2.700M2.800 12h2.700M18.500 12h2.700M5.500 5.500l1.900 1.900M16.600 16.600l1.900 1.900M18.500 5.500l-1.900 1.900M7.400 16.600l-1.900 1.900"></path>`;
const DEST = { "Novo jogo": "NovoJogo", "Desafio da semana": "Desafio", "Legado": "Legado", "Sala de legado": "Legado", "Ajustes": "Ajustes", "Modo Livre, 2026": "NovoLivre" };
const link = (t, st = "") => `<a href="${DEST[t]}.dc.html" style="min-height: 48px; display: flex; align-items: center; text-decoration: none; border: 0; background: none; padding: 0; font-family: Inter, sans-serif; font-size: 16px; text-align: left; ${st}">${t}</a>`;
const go = (t, st) => `<a href="Main.dc.html" style="display: flex; align-items: center; justify-content: center; min-height: 60px; text-decoration: none; ${st}">${t}</a>`;
const gearBtn = c => `<a href="Ajustes.dc.html" aria-label="Ajustes" style="position: absolute; right: 10px; top: 16px; width: 48px; height: 48px; border: 0; padding: 0; background: none; color: ${c}; display: flex; align-items: center; justify-content: center">${S(gear)}</a>`;

// ---- Abrir o jogo: abertura, menu principal e os dois modos ----
const cream = "#F2EAD3", night = E1.bg;
const FAM = "Barlow+Condensed:wght@500;600;700&amp;family=Jost:wght@500;600&amp;family=Rajdhani:wght@600;700";
const wrapM = (e, title, body, css = "") => wrap(e, title, body).replace(`family=${e.gf}`, `family=${FAM}`).replace("</style>", `${css}</style>`);
const V = [["tank", "Tanque"], ["air", "Avião"], ["ship", "Navio"]];
const im = (k, st, alt = "") => `<img src="${urls[k]}" alt="${alt}" style="display: block; object-fit: contain; ${st}">`;
const backArrow = `<path d="M15 6l-6 6 6 6"></path>`;
// topo igual nos dois modos: voltar ao menu principal, nome do modo, ajustes
const topo = (e, ink, t) => `<a href="MenuC.dc.html" style="position: absolute; left: 8px; top: 16px; min-height: 48px; display: flex; align-items: center; gap: 4px; text-decoration: none; color: ${ink}; font-family: ${e.font}, sans-serif; font-weight: 600; font-size: 24px; line-height: 1">${S(backArrow)}<span>${t}</span></a>
${gearBtn(ink)}`;
// prateleira: três miniaturas paradas sobre uma linha, no lugar de botões em texto
const shelf = (e, ink, mut, items, st = "") => `<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); ${st}">${items.map(([pic, t, d, to]) => `<a href="${to}.dc.html" style="min-width: 0; display: flex; flex-direction: column; align-items: center; text-align: center; text-decoration: none; color: ${ink}">
<span aria-hidden="true" style="width: 100%; height: 70px; display: flex; align-items: flex-end; justify-content: center; border-bottom: 2px solid ${e.acc}">${pic.startsWith("<") ? `<span style="display: flex; padding-bottom: 11px; color: ${ink}">${pic}</span>` : im(pic, "width: 106px; height: 65px; margin-bottom: -3px")}</span>
<span style="margin-top: 11px; font-family: ${e.font}, sans-serif; font-weight: 600; font-size: ${e.n === 2 ? 19 : 21}px; line-height: 1.1; white-space: nowrap">${t}</span>
<span style="margin-top: 3px; font-size: 13px; line-height: 1.3; color: ${mut}">${d}</span></a>`).join("")}</div>`;
const cont = (e, t, to, st) => `<a href="${to}.dc.html" style="display: flex; align-items: center; justify-content: center; min-height: 60px; text-decoration: none; margin-top: 18px; font-family: ${e.font}, sans-serif; font-weight: 600; font-size: 24px; ${st}">${t}</a>`;

const BRASA = ["#FFB04A", "#DFF5EE", "#7FE3FF"];
let poCss = "@media (prefers-reduced-motion: no-preference){", seed = 7;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
// partículas: um ponto com muitas sombras custa um elemento só; brasas sobem, neve cai, faíscas correm
const MOVE = [["-420px", "36px"], ["420px", "-46px"], ["-90px", "240px"]];
MOVE.forEach(([y, x], n) => { poCss += `@keyframes p${n}{from{transform:translate(0,0)}to{transform:translate(${x},${y})}}.p${n}{animation:p${n} 7s linear infinite}.q${n}{animation:p${n} 11s linear -4s infinite}`; });
const pts = (n, cls, count, size, blur, op) => `<div class="${cls}${n}" aria-hidden="true" style="position: absolute; left: 0; top: 0; width: ${size}px; height: ${size}px; border-radius: 50%; opacity: ${op}; box-shadow: ${Array.from({ length: count }, () => `${Math.round(rnd() * 620 - 120)}px ${Math.round(rnd() * 1500 - 330)}px ${blur}px ${(rnd() * size * .6 - size * .3).toFixed(1)}px ${BRASA[n]}`).join(", ")}"></div>`;
poCss += "}\n";
const po = n => pts(n, "p", 30, 2.2, 1, .8) + pts(n, "q", 9, 4.5, 5, .45);
const facho = (n, x, y, w, h, d) => `<div class="fc" aria-hidden="true" style="position: absolute; left: ${x}px; top: ${y}px; width: ${w}px; height: ${h}px; background: radial-gradient(closest-side, ${BRASA[n]}40, ${BRASA[n]}00); mix-blend-mode: screen; animation-delay: -${d}s"></div>`;
poCss = poCss.replace(/\}\n$/, "@keyframes fc{from{transform:translateX(-90px);opacity:.5}to{transform:translateX(110px);opacity:1}}.fc{animation:fc 6.5s ease-in-out infinite alternate}@keyframes paira{from{transform:translateY(-4px)}to{transform:translateY(5px)}}.paira{animation:paira 3.4s ease-in-out infinite alternate}}\n");
// Menu A, Modo História: o mapa da partida salva é o próprio menu
const menuA = wrapM(E1, "Menu A: Modo História", root({ ...E1, ink: cream }, `<img src="${urls.b_mbra}" alt="Maquete do Brasil em relevo, com o contorno aceso e luz dourada" style="position: absolute; left: 0; top: 0; width: 390px; height: 844px">
${facho(0, 30, 60, 330, 420, 1)}${po(0)}
<div style="position: absolute; left: 0; right: 0; top: 0; height: 130px; background: linear-gradient(#140B03 30%, #140B0300)"></div>
<div style="position: absolute; left: 0; right: 0; top: 356px; height: 200px; background: linear-gradient(#140B0300, #140B03 88%)"></div>
<div style="position: absolute; left: 0; right: 0; top: 555px; bottom: 0; background: #140B03"></div>
${topo(E1, cream, "Modo História")}
<main style="position: absolute; left: 20px; right: 20px; top: 470px">
${H(E1, 72, "Brasil")}
<p style="margin: 6px 0 0; font-size: 16px; color: #C9C3B0">Segunda Guerra, 1º trimestre de 1938</p>
${cont(E1, "Continuar", "Main", `background: ${cream}; color: #1F1D17; border-radius: 2px`)}
${shelf(E1, cream, "#C9C3B0", [["tank1", "Novo jogo", "Escolher país", "NovoJogo"], ["ship1", "Desafio", "da semana", "Desafio"], ["air1", "Legado", "2 de 10 finais", "Legado"]], "margin-top: 24px")}
</main>`, "#140B03"));

// Menu B, Modo Livre: a mesma identidade do A; mudam só as cores e o fundo
const EL = { ...E2, font: E1.font, num: E1.num };
const menuB = wrapM(E2, "Menu B: Modo Livre", root(EL, `<img src="${urls.b_heli}" alt="Helicóptero de ataque decolando na névoa, com refletores ao fundo" style="position: absolute; left: 0; top: -8px; width: 390px; height: 844px">
${facho(1, 30, 90, 320, 420, 1)}${po(1)}
<div style="position: absolute; left: 0; right: 0; top: 0; height: 130px; background: linear-gradient(${E2.bg} 30%, ${E2.bg}00)"></div>
<div style="position: absolute; left: 0; right: 0; top: 356px; height: 200px; background: linear-gradient(${E2.bg}00, ${E2.bg} 88%)"></div>
<div style="position: absolute; left: 0; right: 0; top: 555px; bottom: 0; background: ${E2.bg}"></div>
${topo(EL, E2.ink, "Modo Livre")}
<main style="position: absolute; left: 20px; right: 20px; top: 470px">
${H({ ...EL, n: 1 }, 72, "Brasil")}
<p style="margin: 6px 0 0; font-size: 16px; color: ${E2.mut}">2026, 1º lugar entre 40 países</p>
${cont(EL, "Continuar", "LivreMapa", `background: ${E2.acc}; color: ${E2.btnInk}; border-radius: 2px`)}
${shelf({ ...EL, n: 1 }, E2.ink, E2.mut, [["tank2", "Novo jogo", "Escolher país", "NovoLivre"], ["ship2", "Partidas", "2 salvas", "Partidas"], ["air2", "Legado", "0 de 8 finais", "Legado"]], "margin-top: 24px")}
</main>`, E2.bg));

// Menu C, principal: três blocos, cada um uma opção, nas cores para onde ele leva
const porta = (e, t, d, mut) => `<span style="display: flex; align-items: center; gap: 12px"><span style="flex: 1"><span style="display: block; font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 48px; line-height: 1; color: ${e.ink}">${t}</span><span style="display: block; margin-top: 5px; font-size: 16px; color: ${mut}">${d}</span></span><span style="display: flex; color: ${e.acc}">${S(I.chev, 32)}</span></span>`;
const menuC = wrapM(E1, "Menu C: principal", root(E1, `<main>
<h1 style="position: absolute; z-index: 1; left: 20px; top: 24px; margin: 0; font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 28px; line-height: 1">Projeto Holloway</h1>
<a href="MenuA.dc.html" style="position: absolute; left: 0; right: 0; top: 0; height: 374px; overflow: hidden; text-decoration: none; color: ${E1.ink}; background: #2B2719; clip-path: polygon(0 0, 100% 0, 100% 322px, 0 374px)">
${im("b_mtank", "position: absolute; left: 0; top: 0; width: 390px; height: 374px")}${facho(0, 60, 0, 280, 300, 0)}${po(0)}
<span aria-hidden="true" style="position: absolute; left: 0; right: 0; top: 0; height: 100px; background: linear-gradient(#1A1005D9, #1A100500)"></span><span aria-hidden="true" style="position: absolute; left: 0; right: 0; top: 200px; height: 174px; background: linear-gradient(#1A100500, #1A1005E6 52%)"></span>
<span style="position: absolute; left: 20px; right: 14px; top: 270px">${porta(E1, "Modo História", "Um país atravessando três eras", "#CFC5A8")}</span></a>
<a href="MenuB.dc.html" style="position: absolute; left: 0; right: 0; top: 328px; height: 346px; overflow: hidden; text-decoration: none; color: ${E2.ink}; background: #12302B; clip-path: polygon(0 52px, 100% 0, 100% 294px, 0 346px)">
<span class="paira" style="position: absolute; left: 0; top: -6px; width: 390px; height: 358px">${im("b_mheli", "width: 390px; height: 358px").replace("contain", "cover")}</span>${facho(1, 40, 0, 300, 260, 2)}${po(1)}
<span aria-hidden="true" style="position: absolute; left: 0; right: 0; top: 170px; height: 176px; background: linear-gradient(#07201B00, #07201BE6 55%)"></span>
<span style="position: absolute; left: 20px; right: 14px; top: 240px">${porta(E2, "Modo Livre", "40 países, sem data para acabar", "#BCCBC5")}</span></a>
<section aria-label="Ajustes e extras" style="position: absolute; left: 0; right: 0; top: 628px; bottom: 0; background: #0C1A2B; clip-path: polygon(0 52px, 100% 0, 100% 100%, 0 100%); overflow: hidden">
${im("b_msea", "position: absolute; left: 0; top: 0; width: 390px; height: 216px")}${po(2)}<div aria-hidden="true" style="position: absolute; inset: 0; background: #0A1626B8"></div>
${shelf({ ...E3, font: E1.font }, E3.ink, E3.mut, [["ship3", "Desafio", "da semana", "Desafio"], [S('<path d="M8.500 3L5 9.500M15.500 3L19 9.500M8.500 3h7M9.800 3l3.400 6.300"></path><circle cx="12" cy="15" r="6"></circle><path d="M12 12l.9 1.900 2.100.3-1.500 1.500.3 2.100-1.800-1-1.800 1 .3-2.100-1.500-1.500 2.100-.3z"></path>', 46), "Sala de legado", "Finais e museu", "Legado"], [S(gear, 46), "Configurações", "Som e imagem", "Ajustes"]], "position: absolute; left: 20px; right: 20px; top: 60px")}
</section>
</main>`, E1.bg));

// Abertura: tanque, avião e navio atravessando as três eras. Cenas renderizadas (tools: boot.py), partículas e luz por cima.
const STEP = 1.35, WIPE = .5, CENAS = 9, FIM = 5, TOT = CENAS * STEP + FIM, pc = s => `${(Math.min(1, Math.max(0, s / TOT)) * 100).toFixed(2)}%`;
const ANOS = ["Segunda Guerra", "Guerra Fria", "Guerra Tecnológica"];
let bootCss = "@media (prefers-reduced-motion: no-preference){";
bootCss += "@keyframes hz{from{transform:translateX(-260px)}to{transform:translateX(260px)}}.hz{animation:hz 5.4s ease-in-out infinite alternate}";
bootCss += `@keyframes zz{from{transform:scale(1)}${pc(CENAS * STEP + WIPE)},to{transform:scale(1.07)}}.zz{animation:zz ${TOT}s linear infinite}`;
// voo: o avião cresce a partir do ponto de fuga (medido na cena 3D) e segue avançando devagar; a chama tremula; o ar risca para trás
const V0 = CENAS * STEP + .25, V1 = V0 + 1.5;
bootCss += `@keyframes voo{0%,${pc(V0)}{transform:scale(.12);animation-timing-function:cubic-bezier(.12,.75,.25,1)}${pc(V1)}{transform:scale(1);animation-timing-function:linear}100%{transform:scale(1.035)}}.voo{animation:voo ${TOT}s linear infinite}@keyframes chama{0%{opacity:.78;transform:scaleX(.96)}35%{opacity:1;transform:scaleX(1.04)}60%{opacity:.86;transform:none}100%{opacity:1;transform:scaleX(1.02)}}.chama{animation:chama .17s linear infinite alternate}@keyframes risco{from{transform:translateX(420px)}to{transform:translateX(-560px)}}`;
const riscos = [[206, 150, .62, 0, .34], [262, 230, .5, .21, .22], [318, 110, .56, .4, .3], [372, 190, .48, .12, .24], [238, 90, .44, .33, .4]].map(([y, w, d, dl, o], i) => { bootCss += `.rs${i}{animation:risco ${d}s linear -${dl}s infinite}`; return `<div class="rs${i}" style="position: absolute; left: ${40 + i * 60}px; top: ${y}px; width: ${w}px; height: 1.5px; background: linear-gradient(90deg, #DCEBFF00, #DCEBFF, #DCEBFF00); opacity: ${o}"></div>`; }).join("");
const cenas = [];
for (let k = 0; k < 10; k++) {
  const t0 = k * STEP, fresh = k % 3 === 0, from = fresh ? "inset(100% 0 0 0)" : "inset(0 100% 0 0)";
  if (k) bootCss += `@keyframes c${k}{0%,${pc(t0)}{clip-path:${from}}${pc(t0 + WIPE)},100%{clip-path:inset(0 0 0 0)}}.c${k}{animation:c${k} ${TOT}s linear infinite}`;
  if (k === 9) break;
  const v = Math.floor(k / 3), n = k % 3;
  cenas.push(`<div${k ? ` class="c${k}"` : ""} aria-hidden="true" style="position: absolute; inset: 0; overflow: hidden; background: #0B0C0E">
<div class="zz" style="position: absolute; inset: 0; transform-origin: 50% 40%">${im("b_" + V[v][0] + (n + 1), "width: 390px; height: 844px")}</div>
<div class="hz" style="position: absolute; left: 45px; top: 60px; width: 300px; height: 560px; background: radial-gradient(closest-side, ${BRASA[n]}38, ${BRASA[n]}00); mix-blend-mode: screen"></div>
${pts(n, "p", 34, 2.4, 1, .85)}${pts(n, "q", 12, 5, 5, .5)}
<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 260px; background: linear-gradient(#0B0C0E00, #0B0C0ED9)"></div>
<div style="position: absolute; left: 0; right: 0; bottom: 92px; text-align: center; font-family: ${E1.font}, sans-serif; font-weight: 700; font-size: 34px; line-height: 1; color: #FFF7E6">${ANOS[n]}</div></div>`);
}
// linha de luz que varre a tela em cada troca de era
let sweep = "0%{opacity:0;transform:translateX(0)}";
for (const k of [1, 2, 4, 5, 7, 8]) { const a = k * STEP; sweep += `${pc(a - .01)}{opacity:0;transform:translateX(0)}${pc(a)}{opacity:1;transform:translateX(0)}${pc(a + WIPE)}{opacity:1;transform:translateX(390px)}${pc(a + WIPE + .01)}{opacity:0;transform:translateX(390px)}`; }
bootCss += `@keyframes sw{${sweep}100%{opacity:0;transform:translateX(0)}}.sw{animation:sw ${TOT}s linear infinite}@keyframes pg{0%{transform:scaleX(0)}${pc(CENAS * STEP)},100%{transform:scaleX(1)}}.pg{animation:pg ${TOT}s linear infinite}}`;
const abertura = wrapM(E1, "Abertura animada", root(E1, `${cenas.join("\n")}
<div class="sw" aria-hidden="true" style="position: absolute; left: -2px; top: 0; bottom: 0; width: 4px; background: #FFF9EA; box-shadow: 0 0 18px 5px #FFF1CCB0, 0 0 70px 26px #FFD98A66; opacity: 0"></div>
<div role="img" aria-label="Progresso da abertura" style="position: absolute; left: 60px; right: 60px; bottom: 58px; height: 3px; background: #FFFFFF38"><div class="pg" style="height: 100%; background: #FFF7E6; transform-origin: left"></div></div>
<main class="c9" style="position: absolute; inset: 0; overflow: hidden; background: #0B0C0E">
${im("b_tbg", "position: absolute; left: 0; top: 0; width: 390px; height: 844px", "Tanque na margem, navio na água e um caça passando baixo atrás do mastro")}
<div aria-hidden="true" style="position: absolute; inset: 0; transform: rotate(-3deg)">${riscos}</div>
<div class="voo" aria-hidden="true" style="position: absolute; left: 0; top: 0; width: 390px; height: 844px; transform-origin: -368px 387px">${im("b_tpl", "position: absolute; left: 0; top: 0; width: 390px; height: 844px")}</div>
<div class="voo" aria-hidden="true" style="position: absolute; left: 0; top: 0; width: 390px; height: 844px; transform-origin: -368px 387px; mix-blend-mode: screen"><div class="chama" style="width: 390px; height: 844px; transform-origin: 124px 317px">${im("b_tfl", "width: 390px; height: 844px")}</div></div>
${im("b_tfg", "position: absolute; left: 0; top: 0; width: 390px; height: 844px")}
${pts(0, "p", 34, 2.4, 1, .85)}${pts(0, "q", 12, 5, 5, .5)}
<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 330px; background: linear-gradient(#0B0C0E00, #0B0C0EE6 70%)"></div>
<h1 style="position: absolute; left: 0; right: 0; top: 662px; margin: 0; text-align: center; font-family: ${E1.font}, sans-serif; font-weight: 700; font-size: 57px; line-height: 1; color: #FFF7E6">Projeto Holloway</h1>
<a href="MenuC.dc.html" style="position: absolute; left: 0; right: 0; top: 726px; min-height: 52px; display: flex; align-items: center; justify-content: center; text-decoration: none; color: #FFC867; font-family: ${E1.font}, sans-serif; font-weight: 700; font-size: 23px">Toque para entrar</a>
</main>`, night), bootCss);

// Carregamento: o veículo se pinta conforme carrega; tanque, depois navio, depois avião
const LT = 6.6, lp = s => `${(s / LT * 100).toFixed(2)}%`;
let loadCss = "@media (prefers-reduced-motion: no-preference){";
[0, 1, 2].forEach(i => { const a = i * 2.2;
  loadCss += `@keyframes l${i}{${i ? `0%,${lp(a)}{opacity:0;transform:translateX(-70px)}` : "0%{opacity:0;transform:translateX(-70px)}"}${lp(a + .3)},${lp(a + 1.9)}{opacity:1;transform:translateX(0)}${lp(a + 2.2)}${i < 2 ? ",100%" : ""}{opacity:0;transform:translateX(90px)}}.l${i}{animation:l${i} ${LT}s linear infinite}`;
  loadCss += `@keyframes f${i}{0%,${lp(a + .3)}{clip-path:inset(0 100% 0 0)}${lp(a + 1.75)},100%{clip-path:inset(0 0 0 0)}}.f${i}{animation:f${i} ${LT}s linear infinite}`; });
loadCss += `@keyframes lb{0%{transform:scaleX(0)}${lp(LT - .4)},100%{transform:scaleX(1)}}.lb{animation:lb ${LT}s linear infinite}}`;
const carrega = (e, w, keys, still = 0) => `<div role="img" aria-label="Carregando" style="position: relative; width: ${w}px; height: ${Math.round(w * .611)}px">${keys.map((k, i) => `<div class="l${i}" style="position: absolute; inset: 0; opacity: ${i === still ? 1 : 0}">${im(k, `position: absolute; inset: 0; width: 100%; height: 100%; filter: brightness(0) invert(1); opacity: .14`)}<div class="f${i}" style="position: absolute; inset: 0; clip-path: inset(0 42% 0 0)">${im(k, "width: 100%; height: 100%")}</div></div>`).join("")}</div>
<div aria-hidden="true" style="width: ${w}px; height: 3px; background: ${e.track}"><div class="lb" style="height: 100%; background: ${e.acc}; transform-origin: left; transform: scaleX(.58)"></div></div>`;
const cenaLoad = ["b_ltank", "b_lship", "b_lair"].map((k, i) => `<div class="lc${i}" style="position: absolute; inset: 0; opacity: ${i ? 0 : 1}">${im(k, "position: absolute; left: 0; top: 0; width: 390px; height: 844px; filter: grayscale(1) brightness(.34)")}<div class="f${i}" style="position: absolute; inset: 0; clip-path: inset(0 42% 0 0)">${im(k, "width: 390px; height: 844px")}</div></div>`).join("");
[0, 1, 2].forEach(i => { const a = i * 2.2; loadCss = loadCss.replace(/\}$/, `@keyframes lc${i}{${i ? `0%,${lp(a - .25)}{opacity:0}${lp(a)}` : "0%"},${lp(a + 1.95)}{opacity:1}${lp(a + 2.2)}${i < 2 ? ",100%" : ""}{opacity:0}}.lc${i}{animation:lc${i} ${LT}s linear infinite}}`); });
const carregando = wrapM(E1, "Carregando", root(E1, `<div role="img" aria-label="Carregando" style="position: absolute; inset: 0; overflow: hidden">${cenaLoad}${po(0)}
<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 330px; background: linear-gradient(#120B0400, #120B04F2 62%)"></div></div>
<main style="position: absolute; left: 30px; right: 30px; top: 626px">
<div aria-hidden="true" style="height: 3px; background: #FFFFFF33"><div class="lb" style="height: 100%; background: ${E1.acc}; transform-origin: left; transform: scaleX(.58)"></div></div>
<div style="margin-top: 22px">${H(E1, 44, "Brasil, 1938")}</div>
<p style="margin: 6px 0 0; font-size: 16px; color: #D9CFB4">Preparando o mapa</p>
</main>
<p style="position: absolute; left: 30px; right: 30px; bottom: 36px; margin: 0; font-size: 16px; color: #D9CFB4">Toda crise grave avisa dois turnos antes. Use esse tempo.</p>`, "#120B04"), loadCss);

// Novo jogo: modo, país e começo na mesma tela
const novo = wrap(E1, "Novo jogo", root({ ...E1, ink: cream }, `<img src="${urls.hero}" alt="Mapa com o Brasil contornado" style="filter: ${E1.mapf}; position: absolute; left: -14px; top: -250px; width: 486px; height: 864px">
<div style="position: absolute; left: 0; right: 0; top: 0; height: 120px; background: linear-gradient(${night} 40%, ${night}00)"></div>
<div style="position: absolute; left: 0; right: 0; top: 410px; height: 205px; background: linear-gradient(${night}00, ${night} 80%)"></div>
<main>
${topo(E1, cream, "Novo jogo").replace("MenuC.dc", "MenuA.dc")}
<div style="position: absolute; left: 20px; right: 20px; top: 512px">
<div style="display: flex; align-items: center; justify-content: space-between">${H(E1, 64, "Brasil")}<div style="display: flex">${["Anterior", "Próximo"].map((t, i) => `<button type="button" aria-label="${t} país" style="width: 48px; height: 48px; border: 0; padding: 0; background: none; color: ${cream}; display: flex; align-items: center; justify-content: center${i ? "" : "; transform: scaleX(-1)"}">${S(I.chev, 28)}</button>`).join("")}</div></div>
<p style="margin: 8px 0 0; color: #C9C3B0">Potência atlântica em ascensão, rica em minério e alimentos. Precisa de indústria e saneamento.</p>
<div style="margin-top: 20px; display: flex; justify-content: space-between">${[["$ 120M", "em caixa"], ["64%", "de aprovação"], ["5", "divisões"], ["Normal", "dificuldade"]].map(([a, b]) => `<div><div style="font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 25px; line-height: 1.1">${a}</div><div style="font-size: 13px; color: #C9C3B0">${b}</div></div>`).join("")}</div>
${go("Começar em 1938", `margin-top: 26px; background: ${cream}; color: #1F1D17; border-radius: 2px; font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 24px`).replace("Main.dc", "Debate.dc")}
</div>
</main>`, night));

// Gabinete
const pastas = [["Defesa", "Gen. Artur Vasconcelos", "Ponta de Lança Blindada", 72, "no combate"], ["Economia", "Dr. Roberto Caldas", "Industrialismo de Base", 70, "na receita"], ["Saúde", "Dra. Sofia Lacerda", "Saneamento Preventivo", 76, "na saúde"], ["Ciência", "Prof. Henrique Bastos", "Balística Aplicada", 70, "na pesquisa"]];
const gab = wrap(E1, "Gabinete", root(E1, `<main style="position: absolute; left: 20px; right: 20px; top: 28px">
<div style="display: flex; justify-content: space-between; align-items: flex-end">${H(E1, 48, "Gabinete")}<span style="color: ${E1.mut}; padding-bottom: 5px">$ 31M por turno</span></div>
<div style="margin-top: 22px; border-bottom: 1px solid ${E1.line}">${pastas.map(([a, n, d, l, q]) => `<button type="button" style="width: 100%; min-height: 142px; box-sizing: border-box; padding: 16px 0; border: 0; border-top: 1px solid ${E1.line}; background: none; color: ${E1.ink}; font-family: Inter, sans-serif; font-size: 15px; text-align: left; display: block">
<span style="display: flex; justify-content: space-between; color: ${E1.mut}"><span>${a}</span><span style="font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 24px; line-height: 1; color: ${E1.acc}">+12% <span style="font-family: Inter, sans-serif; font-weight: 400; font-size: 14px; color: ${E1.mut}">${q}</span></span></span>
<span style="display: block; margin-top: 4px; font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 28px; line-height: 1.1">${n}</span>
<span style="display: block; margin-top: 3px">${d}</span>
<span style="display: flex; align-items: center; gap: 12px; margin-top: 10px; font-size: 13px; color: ${E1.mut}"><span>Lealdade</span><span style="flex: 1; height: 5px; background: ${E1.track}"><span style="display: block; width: ${l}%; height: 100%; background: ${E1.ink}"></span></span><span style="color: ${E1.ink}; font-weight: 600">${l}</span></span></button>`).join("")}</div>
<p style="margin: 14px 0 0; font-size: 14px; color: ${E1.mut}">Toque em uma pasta para ver candidatos.</p>
</main>
${nav(E1, "Gabinete", `border-top: 1px solid ${E1.line}`)}`, E1.bg));

// Crise
const opc = [["Negociar acordo salarial", "Restaura a paz social com dinheiro do Tesouro.", ["− $ 25M", "Aprovação +11", "Indústria +2"]], ["Intervir nas usinas", "O trabalho volta já, mas o ressentimento cresce.", ["Aprovação −8", "Indústria −3", "Lealdade −6"]]];
const crise = wrap(E2, "Crise", root(E2, `<main style="position: absolute; left: 24px; right: 24px; top: 34px">
<div><div style="font-family: Jost, sans-serif; font-weight: 500; font-size: 104px; line-height: .86; letter-spacing: -.03em; color: ${E2.acc}">36%</div><div style="margin-top: 10px; font-size: 16px; color: ${E2.mut}">de aprovação. Abaixo de 38%, as fábricas param.</div><div role="img" aria-label="36%, abaixo do limite de 38%" style="position: relative; margin-top: 16px; height: 6px; background: ${E2.track}; border-radius: 6px"><div style="width: 36%; height: 100%; background: ${E2.acc}; border-radius: 6px"></div><div style="position: absolute; left: 38%; top: -5px; width: 2px; height: 16px; background: ${E2.ink}"></div></div>
<div style="margin-top: 38px">${H(E2, 44, "Greve geral metalúrgica")}</div></div>
<p style="margin: 16px 0 0; font-size: 16px">Operários das usinas estratégicas pararam a produção. Pedem melhores condições e menos impostos.</p>
<div style="margin-top: 28px; border-bottom: 1px solid ${E2.line}">${opc.map(([t, d, f]) => `<button type="button" style="width: 100%; min-height: 128px; box-sizing: border-box; padding: 16px 0; border: 0; border-top: 1px solid ${E2.line}; background: none; color: ${E2.ink}; font-family: Inter, sans-serif; font-size: 15px; text-align: left; display: flex; align-items: center; gap: 12px"><span style="flex: 1"><span style="display: block; font-family: Jost, sans-serif; font-weight: 500; font-size: 24px; line-height: 1.15">${t}</span><span style="display: block; margin-top: 4px; color: ${E2.mut}">${d}</span><span style="display: flex; gap: 16px; margin-top: 8px; font-size: 14px; font-weight: 600">${f.map(x => `<span style="white-space: nowrap; color: ${x.includes("−") ? E2.acc : "#8FC2B4"}">${x}</span>`).join("")}</span></span>${S(I.chev, 20)}</button>`).join("")}</div>
<p style="margin: 14px 0 0; font-size: 14px; color: ${E2.mut}">O aviso foi dado há 2 turnos.</p>
</main>`, E2.bg));

// Relatório do turno
const mud = [["Frente na Bolívia", "16%", "24%"], ["Indústria", "40", "42"], ["Pesquisa", "35", "38"], ["Aprovação", "64%", "61%"]];
const rel = wrap(E3, "Relatório do turno", root(E3, `<main style="position: absolute; left: 20px; right: 20px; top: 34px">
<p style="margin: 0; color: ${E3.mut}">2º trimestre de 2031</p>
<div style="margin-top: 26px; font-family: Rajdhani, sans-serif; font-weight: 600; font-size: 92px; line-height: .86; color: ${E3.acc}">+ $ 8M</div>
<div style="margin-top: 14px">${H(E3, 34, "A frente avançou, mas a aprovação caiu")}</div>
<div style="margin-top: 32px; border-bottom: 1px solid ${E3.line}">${mud.map(([a, x, y]) => `<div style="min-height: 62px; display: flex; align-items: center; border-top: 1px solid ${E3.line}"><span style="flex: 1; font-size: 16px">${a}</span><span style="color: ${E3.mut}; font-family: Rajdhani, sans-serif; font-weight: 600; font-size: 22px">${x}</span><span aria-hidden="true" style="margin: 0 10px; color: ${E3.mut}; display: flex">${S(`<path d="M5 12h13M13 7l5 5-5 5"></path>`, 18)}</span><span style="width: 52px; text-align: right; font-family: Rajdhani, sans-serif; font-weight: 600; font-size: 28px">${y}</span></div>`).join("")}</div>
<div style="margin-top: 30px; display: flex; gap: 14px"><span style="flex: none; color: ${E3.acc}">${S(`<path d="M12 4l9 16H3z"></path><path d="M12 10v4.500M12 17.200v.1"></path>`, 26)}</span><p style="margin: 0; font-size: 16px">O petróleo acaba em 2 turnos. Compre no mercado ou reduza o consumo.</p></div>
<div style="position: absolute; left: 0; right: 0; top: 726px">${go("Seguir para o 3º trimestre", `border: 1px solid ${E3.acc}; border-radius: 4px; color: ${E3.btnInk}; font-family: Rajdhani, sans-serif; font-weight: 600; font-size: 22px`)}</div>
</main>`, E3.bg));

// Ajustes
const sl = (t, v) => `<label style="display: grid; grid-template-columns: 96px minmax(0, 1fr) 44px; align-items: center; gap: 14px; min-height: 54px; font-size: 16px"><span>${t}</span><input type="range" min="0" max="100" value="${v}" style="width: 100%; min-width: 0; margin: 0; accent-color: ${E2.acc}"><span style="text-align: right; font-weight: 600">${v}%</span></label>`;
const linha = (t, c, to) => `<${to ? `a href="${to}.dc.html"` : `button type="button"`} style="text-decoration: none; width: 100%; min-height: 56px; display: flex; align-items: center; gap: 10px; border: 0; border-top: 1px solid ${E2.line}; background: none; padding: 0; color: ${E2.ink}; font-family: Inter, sans-serif; font-size: 16px; text-align: left"><span style="flex: 1">${t}</span><span style="color: ${E2.mut}; font-size: 14px">${c}</span>${S(I.chev, 18)}</${to ? "a" : "button"}>`;
const aju = wrap(E2, "Ajustes", root(E2, `<main style="position: absolute; left: 24px; right: 24px; top: 28px">
${H(E2, 44, "Ajustes")}
<div style="margin-top: 18px; display: flex; align-items: center; justify-content: space-between">${H(E2, 23, "Som", "h2")}<label style="min-height: 48px; display: flex; align-items: center; gap: 12px; color: ${E2.mut}">Ligado<input type="checkbox" checked style="width: 26px; height: 26px; margin: 0; accent-color: ${E2.acc}"></label></div>
<div>${sl("Música", 70)}${sl("Efeitos", 80)}${sl("Vozes", 90)}</div>
<div style="margin-top: 14px">${H(E2, 23, "Imagem", "h2")}<div role="group" aria-label="Qualidade gráfica" style="margin-top: 10px; display: flex; background: ${E2.track}; border-radius: 999px; padding: 4px">${["Automática", "Leve", "Média", "Alta"].map((t, i) => `<button type="button"${i ? "" : ' aria-pressed="true"'} style="flex: ${i ? 1 : 1.5}; min-height: 44px; border: 0; border-radius: 999px; padding: 0; background: ${i ? "transparent" : E2.ink}; color: ${i ? E2.ink : "#14201E"}; font-family: Inter, sans-serif; font-size: 15px; font-weight: ${i ? 400 : 600}">${t}</button>`).join("")}</div><p style="margin: 8px 0 0; font-size: 14px; color: ${E2.mut}">Neste aparelho, a automática usa a média.</p></div>
<div style="margin-top: 20px; border-bottom: 1px solid ${E2.line}"><label style="min-height: 56px; border-top: 1px solid ${E2.line}; display: flex; align-items: center; font-size: 16px"><span style="flex: 1">Dicas do conselheiro</span><input type="checkbox" checked style="width: 26px; height: 26px; margin: 0; accent-color: ${E2.acc}"></label>${linha("Rever as dicas", "")}${linha("Partidas salvas", "2", "Partidas")}${linha("Sobre e privacidade", "", "Sobre")}</div>
</main>
<div style="position: absolute; left: 24px; right: 24px; bottom: 16px">${go("Voltar ao jogo", `background: ${E2.acc}; color: #14201E; border-radius: 999px; font-family: Jost, sans-serif; font-weight: 600; font-size: 21px`)}<a href="MenuC.dc.html" style="min-height: 48px; display: flex; align-items: center; justify-content: center; color: ${E2.ink}; font-size: 16px; text-underline-offset: 4px">Salvar e sair</a></div>`, E2.bg));

const yM = -2960, yT = -1320;
notes.tm = { x: 0, y: yM - 240, text: "Abrir o jogo: abertura, menu principal e os dois modos", kind: "title1", maxW: 3680 };
notes.tt = { x: 0, y: yT - 240, text: "Outras telas", kind: "title1", maxW: 2270 };
put("Abertura", 0, yM, "1. Abertura animada", abertura); put("MenuC", 470, yM, "2. Menu principal (C)", menuC);
put("MenuA", 940, yM, "3. Modo História (A)", menuA); put("MenuB", 1410, yM, "3. Modo Livre (B)", menuB); const PAISES = [["bra", "Brasil"], ["usa", "Estados Unidos"], ["ussr", "União Soviética"], ["deu", "Alemanha"], ["gbr", "Reino Unido"], ["jpn", "Japão"], ["che", "Suíça"], ["irn", "Irã"], ["bol", "Bolívia"]];
const paises = wrapM(E1, "Menu A: um fundo para cada país", root({ ...E1, ink: cream }, `<main style="position: absolute; left: 20px; right: 20px; top: 28px">
${H(E1, 40, "Cada país, um fundo")}
<p style="margin: 6px 0 0; font-size: 16px; color: #D9CFB4">O enquadramento é automático: o país inteiro sempre cabe.</p>
<div style="margin-top: 20px; display: grid; grid-template-columns: repeat(3, 1fr); gap: 16px 10px">${PAISES.map(([k, n]) => `<div><div style="position: relative; height: 172px; overflow: hidden"><img src="${urls["b_m" + k]}" alt="${n} em relevo" style="position: absolute; left: 0; top: -14px; width: 110px; height: 238px"></div><div style="margin-top: 6px; font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 19px; line-height: 1.1">${n}</div></div>`).join("")}</div>
</main>`, "#140B03"));
put("MenuAPaises", 3290, yM, "Menu A: um fundo para cada país", paises);
put("Carregando", 1880, yM, "Carregando: tela cheia", carregando);
put("CarregaQuadro", 2350, yM, "Carregando: só um quadro", ofi(E1).replace(/<img src="[^"]*" alt="Tanque leve[^>]*>/, `<div style="position: absolute; left: 0; top: 0; width: 390px; height: 280px; box-sizing: border-box; padding-top: 58px; display: flex; flex-direction: column; align-items: center; gap: 16px; background: #15130E">${mini(E1, 112)}<div style="color: ${E1.mut}">Montando o tanque</div></div>`).replace("</style>", miniCss + "</style>").replace("<title>Segunda Guerra: oficina", "<title>Carregando só um quadro"));
put("CarregaPop", 2820, yM, "Carregando: pop-up", aju.replace("\n</div>\n</x-dc>", `\n<div style="position: absolute; inset: 0; background: #06100ECC; display: flex; align-items: center; justify-content: center"><section aria-label="Aplicando" style="width: 250px; box-sizing: border-box; padding: 28px 20px 24px; background: #193430; border-radius: 28px; display: flex; flex-direction: column; align-items: center; text-align: center">${mini(E2, 120)}<div style="margin-top: 20px">${H(E2, 25, "Mudando a imagem", "h2")}</div><p style="margin: 6px 0 0; color: ${E2.mut}">Leva alguns segundos</p></section></div>\n</div>\n</x-dc>`).replace("</style>", miniCss + "</style>").replace("<title>Ajustes", "<title>Carregando em pop-up"));
const guia = (id, x, text) => { notes[id] = { x, y: yM + 884, w: 390, text }; };
guia("g0", 0, "Toca enquanto o jogo abre. Tanque, avião e navio passam pelas três eras, e o caça cruza a cena do título. Se o jogo abrir antes, ela pula para o fim.");
guia("g1", 470, "Três blocos, cada um com a cor do lugar para onde leva.\n\n1. Modo História abre o menu A.\n2. Modo Livre abre o menu B.\n3. Desafio da semana, Sala de legado e Configurações.");
guia("g3", 940, "Abre ao tocar em Modo História. Mostra o país da partida salva, em relevo, com as cores da era dela. Cada país tem o seu fundo.\n\nSem partida salva, o botão grande vira Novo jogo.");
guia("g4", 1410, "Abre ao tocar em Modo Livre. Mesmo desenho do Modo História, com outras cores e outro fundo.\n\nO desafio da semana é do Modo História, então aqui entra Partidas.");
guia("g5", 1880, "Para começar um Modo História ou um Modo Livre novo.");
guia("g6", 2350, "Só o quadro que ainda não carregou mostra o círculo. O resto da tela já funciona.");
guia("g7", 2820, "Pop-up para esperas curtas, como mudar a qualidade gráfica. No centro passam os ícones de tanque, avião e navio.");
guia("g8", 3290, "Menu A com cada país do Modo História. Quem escolhe o país escolhe o fundo.");
put("NovoJogo", 0, yT, "Novo jogo", novo); put("Gabinete", 470, yT, "Gabinete, Segunda Guerra", gab); put("Crise", 940, yT, "Crise, Guerra Fria", crise);
put("Relatorio", 1410, yT, "Relatório do turno, Guerra Tecnológica", rel); put("Ajustes", 1880, yT, "Ajustes", aju);
put("AtualMenu", -560, yM, "Menu atual do jogo", wrap(E1, "Menu atual do jogo", `<div style="width: 390px; height: 844px; background: #0c121c; display: flex; align-items: center"><img src="${urls.menu}" alt="Menu atual, com três caixas e sete botões" style="width: 390px; height: 693px; display: block"></div>`));
delete boards["AtualMenu.dc.html"].is_interactive;
notes.n2 = { x: -560, y: yM + 884, w: 390, text: "Hoje: 7 botões com o mesmo peso, em 3 caixas.\n\nNa proposta: 3 blocos no menu principal, e cada modo com o seu menu." };
// ---- Todas as outras telas do jogo ----
const back = `<path d="M15 6l-6 6 6 6"></path>`, xis = `<path d="M6 6l12 12M18 6L6 18"></path>`, lock = `<path d="M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 017 0v3"></path>`, tick = `<path d="M5 12.500l4.500 4.500L19 7.500"></path>`;
const rd = (e, v) => e.n === 2 ? v : "0";
const num = (e, t, size = 22, st = "") => `<span style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: ${size}px; line-height: 1.1; white-space: nowrap; ${st}">${t}</span>`;
const p = (e, t, st = "") => `<p style="margin: 0; font-size: 16px; line-height: 1.5; ${st}">${t}</p>`;
const mut = (e, t, st = "") => p(e, t, `color: ${e.mut}; font-size: 14px; ${st}`);
const meter = (e, v, mark, st = "") => `<div aria-hidden="true" style="position: relative; height: 6px; background: ${e.track}; border-radius: ${rd(e, "6px")}; ${st}"><div style="width: ${v}%; height: 100%; background: ${e.acc}; border-radius: ${rd(e, "6px")}"></div>${mark ? `<div style="position: absolute; left: ${mark}%; top: -5px; width: 2px; height: 16px; background: ${e.ink}"></div>` : ""}</div>`;
const list = (e, items, st = "") => `<div style="border-bottom: 1px solid ${e.line}; ${st}">${items.join("")}</div>`;
// linha tocável: título, detalhe, valor à direita, destino
const li = (e, t, d = "", v = "", o = {}) => {
  const tag = o.to ? "a" : "button", at = o.to ? `href="${o.to}.dc.html"` : `type="button"`;
  return `<${tag} ${at}${o.on ? ` aria-${o.to ? "current" : "pressed"}="true"` : ""} style="width: 100%; box-sizing: border-box; min-height: ${o.h || (d ? 64 : 54)}px; padding: 9px 0; display: flex; align-items: center; gap: 12px; border: 0; border-top: 1px solid ${e.line}; background: none; color: ${o.off ? e.mut : e.ink}; font-family: Inter, sans-serif; font-size: 16px; line-height: 1.35; text-align: left; text-decoration: none">${o.pick !== undefined ? `<span aria-hidden="true" style="flex: none; width: 22px; height: 22px; box-sizing: border-box; border: ${o.on ? `7px solid ${e.acc}` : `2px solid ${e.mut}`}; border-radius: ${e.n === 2 ? "50%" : "0"}"></span>` : ""}${o.ic ? `<span style="flex: none; display: flex; color: ${o.on ? e.acc : e.mut}">${o.ic}</span>` : ""}<span style="flex: 1; min-width: 0"><span style="${o.on ? "font-weight: 600" : ""}">${t}</span>${d ? `<span style="display: block; margin-top: 2px; font-size: 14px; color: ${e.mut}">${d}</span>` : ""}${o.bar !== undefined ? meter(e, o.bar, 0, "margin-top: 9px") : ""}</span>${v ? num(e, v, o.vs || 21, `color: ${o.vc || "inherit"}`) : ""}${o.go ? `<span style="flex: none; display: flex; color: ${e.mut}">${S(I.chev, 18)}</span>` : ""}</${tag}>`;
};
const sw = (e, t, d, on) => `<label style="min-height: 58px; padding: 8px 0; box-sizing: border-box; border-top: 1px solid ${e.line}; display: flex; align-items: center; gap: 12px; font-size: 16px; line-height: 1.35"><span style="flex: 1">${t}${d ? `<span style="display: block; font-size: 14px; color: ${e.mut}">${d}</span>` : ""}</span><input type="checkbox"${on ? " checked" : ""} style="width: 26px; height: 26px; margin: 0; accent-color: ${e.acc}"></label>`;
const act = (e, t, v = "", to = "") => { const st = `box-sizing: border-box; width: 100%; min-height: 58px; padding: 0 22px; display: flex; align-items: center; justify-content: ${v ? "space-between" : "center"}; border: ${e.n === 3 ? `1px solid ${e.acc}` : "0"}; border-radius: ${e.br}; background: ${e.btn}; color: ${e.btnInk}; font-family: ${e.font}, sans-serif; font-size: 21px; font-weight: 600; text-decoration: none`, inn = `<span>${t}</span>${v ? `<span>${v}</span>` : ""}`; return to ? `<a href="${to}.dc.html" style="${st}">${inn}</a>` : `<button type="button" style="${st}">${inn}</button>`; };
const soft = (e, t, to = "", c = "") => { const st = `width: 100%; min-height: 48px; display: flex; align-items: center; justify-content: center; border: 0; background: none; padding: 0; color: ${c || e.ink}; font-family: Inter, sans-serif; font-size: 16px; text-decoration: underline; text-underline-offset: 4px`; return to ? `<a href="${to}.dc.html" style="${st}">${t}</a>` : `<button type="button" style="${st}">${t}</button>`; };
// tela cheia: volta, título, corpo e ação ao alcance do polegar
const tela = (e, title, body, foot = "", o = {}) => wrap(e, title, root(e, `<main style="position: absolute; left: 20px; right: 20px; top: ${o.to ? 12 : 30}px">
${o.to ? `<a href="${o.to}.dc.html" aria-label="Voltar" style="width: 48px; height: 48px; margin-left: -12px; display: flex; align-items: center; justify-content: center; color: ${e.ink}">${S(o.x ? xis : back)}</a>` : ""}
${body}
</main>
${foot ? `<div style="position: absolute; left: 20px; right: 20px; bottom: 24px">${foot}</div>` : ""}${o.nav ? nav(e, o.nav, `border-top: 1px solid ${e.line}`) : ""}`, e.bg));
const head = (e, t, right = "", size = 42) => `<div style="display: flex; justify-content: space-between; align-items: flex-end; gap: 12px">${H(e, size, t)}${right ? `<span style="color: ${e.mut}; padding-bottom: 4px; white-space: nowrap">${right}</span>` : ""}</div>`;
const chips = (e, a, st = "") => `<div role="group" style="display: flex; justify-content: space-between; ${st}">${a.map((t, i) => `<button type="button"${i ? "" : ' aria-pressed="true"'} style="min-height: 46px; border: 0; border-bottom: 2px solid ${i ? "transparent" : e.acc}; background: none; padding: 0; color: ${i ? e.mut : e.ink}; font-family: Inter, sans-serif; font-size: 15px; font-weight: ${i ? 400 : 600}">${t}</button>`).join("")}</div>`;
const huge = (e, n, t, size = 84) => `<div style="font-family: ${e.num}, sans-serif; font-weight: 600; font-size: ${size}px; line-height: .9; color: ${e.acc}">${n}</div><div style="margin-top: 8px; font-size: 16px; color: ${e.mut}">${t}</div>`;
const gain = { 1:"#A5B57C", 2:"#8FC2B4", 3:"#9BEBFA" };
const fx = (e, a) => `<span style="display: flex; gap: 14px; margin-top: 5px; font-size: 14px; font-weight: 600">${a.map(x => `<span style="white-space: nowrap; color: ${x.includes("−") ? { 1:"#E0906F", 2:E2.acc, 3:"#F2A48C" }[e.n] : gain[e.n]}">${x}</span>`).join("")}</span>`;
const T = {};
// --- começar uma partida
T.NovoLivre = ["Modo Livre: escolher país", tela(E3, "Modo Livre", `
<div style="margin-top: 14px">${head(E3, "Escolha seu país", "40 países", 36)}</div>
${chips(E3, ["Todos", "Américas", "Europa", "Ásia", "África"], "margin-top: 12px")}
${list(E3, [["Brasil", "Diplomacia e energia", "$ 145M"], ["Estados Unidos", "Poder global", "$ 420M"], ["China", "Indústria gigante", "$ 390M"], ["Alemanha", "Tecnologia e exportação", "$ 260M"], ["Índia", "População e ciência", "$ 210M"], ["Japão", "Robótica e marinha", "$ 250M"], ["Nigéria", "Petróleo em alta", "$ 90M"]].map(([a, b, c], i) => li(E3, a, b, c, { pick: 1, on: !i })), "margin-top: 10px")}`, act(E3, "Começar com o Brasil", "2026", "LivreMapa"), { to: "MenuB" })];
T.Debate = ["Eleição: debate", tela(E1, "Debate", `<div style="display: flex; justify-content: space-between; color: ${E1.mut}"><span>Debate 1 de 5</span><span>Dia 1 de 14</span></div>
<div style="margin-top: 16px; display: flex; align-items: flex-end; gap: 12px">${num(E1, "47%", 58, `color: ${E1.acc}; line-height: .9`)}<span style="color: ${E1.mut}">dos votos. Precisa de 50%.</span></div>
${meter(E1, 47, 50, "margin-top: 14px")}
<div style="margin-top: 32px">${H(E1, 34, "Hospitais e redes de água")}</div>
${p(E1, "Bairros operários cobram água tratada e postos médicos já no primeiro ano. Qual será seu compromisso?", "margin-top: 10px")}
<div style="margin-top: 24px; border-bottom: 1px solid ${E1.line}">${[["Plano Nacional de Saneamento", "Vira promessa: cumprir até o 4º turno.", "+11%"], ["Expansão por regiões", "Sem risco de quebrar promessa.", "+5%"], ["Conter gastos na saúde", "Desagrada, mas guarda dinheiro.", "−4%"]].map(([a, b, c]) => li(E1, a, b, c, { h: 82, vs: 26, vc: c.includes("−") ? "#E0906F" : E1.acc })).join("")}</div>
${mut(E1, "Saúde baixa causa epidemia. O jogo avisa 2 turnos antes.", "margin-top: 18px")}`, soft(E1, "Pular os debates", "Posse", E1.mut))];
T.Posse = ["Eleição: resultado", tela(E1, "Resultado", `<p style="margin: 40px 0 0; color: ${E1.mut}">Janeiro de 1938</p>
<div style="margin-top: 14px">${huge(E1, "54%", "dos votos. Você venceu.", 132)}</div>
<div style="margin-top: 34px">${H(E1, 34, "O Brasil é seu para governar")}</div>
<div style="margin-top: 30px">${H(E1, 23, "O que você prometeu", "h2")}</div>
${list(E1, [li(E1, "Levar água tratada às cidades", "Saúde acima de 56", "4º turno"), li(E1, "Abrir novas fábricas", "Indústria acima de 45", "6º turno")], "margin-top: 12px")}
${mut(E1, "Cumprir rende aprovação e dinheiro. Quebrar custa aprovação.", "margin-top: 16px")}`, act(E1, "Formar o gabinete", "", "Ministros"))];
T.Ministros = ["Formar o gabinete", tela(E1, "Formar o gabinete", `${head(E1, "Defesa", "Pasta 1 de 4")}
${mut(E1, "Quem comanda as forças armadas?", "margin-top: 6px; font-size: 16px")}
<div style="margin-top: 18px; border-bottom: 1px solid ${E1.line}">${[["Gen. Artur Vasconcelos", "Forte com tanques", ["Combate +12%", "Lealdade 72"], "$ 8M"], ["Mar. Helena Monteiro", "Forte na defesa", ["Combate +8%", "Lealdade 84"], "$ 7M"], ["Brig. Otávio Rezende", "Ataca melhor, trai mais fácil", ["Combate +15%", "Lealdade −54"], "$ 10M"], ["Cel. Beatriz Nogueira", "Barata e popular", ["Combate +6%", "Lealdade 82"], "$ 5,5M"]].map(([a, b, f, c], i) => `<button type="button"${i ? "" : ' aria-pressed="true"'} style="width: 100%; min-height: 112px; padding: 12px 0; display: flex; align-items: center; gap: 14px; border: 0; border-top: 1px solid ${E1.line}; background: none; color: ${E1.ink}; font-family: Inter, sans-serif; font-size: 15px; text-align: left"><span aria-hidden="true" style="flex: none; width: 22px; height: 22px; box-sizing: border-box; border: ${i ? `2px solid ${E1.mut}` : `7px solid ${E1.acc}`}"></span><span style="flex: 1"><span style="display: block; font-family: ${E1.font}, sans-serif; font-weight: 600; font-size: 26px; line-height: 1.1">${a}</span><span style="display: block; margin-top: 3px; color: ${E1.mut}">${b}</span>${fx(E1, f).replace("Lealdade −54", "Lealdade 54").replace(/color: #E0906F">Lealdade 54/, 'color: #E0906F">Lealdade 54')}</span>${num(E1, c, 21)}</button>`).join("")}</div>
${mut(E1, "O salário é pago a cada turno.", "margin-top: 14px")}`, act(E1, "Próxima: Economia", "", "Gabinete"), { to: "Posse" })];
T.Retomada = ["Voltar a uma partida", tela(E2, "Anteriormente", `<p style="margin: 40px 0 0; color: ${E2.mut}">3º trimestre de 1962</p>
<div style="margin-top: 12px">${H(E2, 46, "Anteriormente no Brasil")}</div>
<div style="margin-top: 36px; display: grid; row-gap: 26px">${["Suas tropas tomaram 16% da Bolívia.", "A greve nas usinas acabou, mas a aprovação caiu para 61%.", "O petróleo acaba em 2 turnos."].map((t, i) => `<div style="display: flex; gap: 16px; align-items: baseline">${num(E2, String(i + 1), 30, `color: ${E2.acc}; width: 20px`)}${p(E2, t, "font-size: 19px; line-height: 1.45")}</div>`).join("")}</div>`, act(E2, "Voltar ao comando", "", "Era2Mapa"))];
// --- durante o jogo
const folha = (e, img, sheetH, inner, top = 0) => `<img src="${img}" alt="Mapa da América do Sul" style="position: absolute; left: 0; top: ${top}px; width: 390px; height: 693px; filter: ${e.mapf}"><section style="position: absolute; left: 0; right: 0; bottom: 0; height: ${sheetH}px; box-sizing: border-box; padding: 22px 20px 0; background: ${e.bg}; ${e.n === 1 ? `border-top: 3px solid ${e.ink}` : e.n === 3 ? `border-top: 1px solid ${e.acc}66` : ""}; border-radius: ${e.r} ${e.r} 0 0">${inner}</section>`;
const fecha = (e, to) => `<a href="${to}.dc.html" aria-label="Fechar" style="width: 48px; height: 48px; margin: -6px -12px 0 0; display: flex; align-items: center; justify-content: center; color: ${e.ink}">${S(xis)}</a>`;
T.OutroPais = ["Tocar em outro país", wrap(E1, "Argentina", root(E1, folha(E1, urls.map1, 520, `<div style="display: flex; justify-content: space-between">${H(E1, 40, "Argentina")}${fecha(E1, "Main")}</div>
<div style="display: flex; justify-content: space-between; margin-top: 6px">${[["Amigável", "relação +12"], ["1.080", "poder de fogo"], ["4", "divisões"]].map(([a, b]) => `<div>${num(E1, a, 26)}<div style="font-size: 14px; color: ${E1.mut}">${b}</div></div>`).join("")}</div>
${list(E1, [li(E1, "Negociar um acordo", "Leva 2 turnos", "$ 6M", { go: 1 }), li(E1, "Acordo secreto", "Recursos por fora, com risco de escândalo", "$ 14M", { go: 1 }), li(E1, "Espionar", "Rende pesquisa", "$ 16M", { go: 1 }), li(E1, "Declarar guerra", "A tensão mundial sobe", "", { go: 1 }).replace(`color: ${E1.ink}`, "color: #E0906F")], "margin-top: 18px")}`, -250) + nav(E1, "Mapa", `background: ${E1.bg}; border-top: 1px solid ${E1.line}`), E1.bg))];
T.Recursos = ["Recursos e mercado", tela(E1, "Recursos", `${head(E1, "Recursos", "$ 120M em caixa")}
<div style="margin-top: 20px; border-bottom: 1px solid ${E1.line}">${[["Petróleo", 18, "−6 por turno", "9", "Acaba em 2 turnos", 1], ["Minério", 62, "+4 por turno", "31", "", 0], ["Alimentos", 80, "+7 por turno", "40", "", 0]].map(([a, v, d, n, w, bad]) => `<div style="padding: 16px 0; border-top: 1px solid ${E1.line}"><div style="display: flex; justify-content: space-between; align-items: baseline"><span style="font-size: 17px">${a}</span>${num(E1, n, 30, bad ? "color: #E0906F" : "")}</div>${meter(E1, v, 0, "margin-top: 8px")}<div style="display: flex; justify-content: space-between; margin-top: 8px; font-size: 14px; color: ${E1.mut}"><span>${d}</span><span style="color: #E0906F">${w}</span></div></div>`).join("")}</div>
<div style="margin-top: 26px">${H(E1, 23, "Comprar no mercado", "h2")}</div>
${list(E1, [li(E1, "10 de petróleo", "", "$ 14M", { h: 52, on: 1, pick: 1 }), li(E1, "10 de minério", "", "$ 9M", { h: 52, pick: 1 }), li(E1, "10 de alimentos", "", "$ 7M", { h: 52, pick: 1 })], "margin-top: 10px")}`, act(E1, "Comprar petróleo", "$ 14M"), { to: "Era1Pais" })];
T.Pecas = ["Oficina: trocar peça", tela(E1, "Trocar motor", `${head(E1, "Motor", "Jaguar Mk I")}
<div style="display: flex; justify-content: space-between; margin-top: 16px">${[["24", "ataque"], ["26", "defesa"], ["42 → 55", "km/h"], ["$ 24M", "por unidade"]].map(([a, b]) => `<div>${num(E1, a, 26, a.includes("→") ? `color: ${E1.acc}` : "")}<div style="font-size: 14px; color: ${E1.mut}">${b}</div></div>`).join("")}</div>
${list(E1, [li(E1, "Gasolina 250 cv", "Em uso. Leve e barato", "$ 7M", { pick: 1, h: 78 }), li(E1, "Radial 450 cv", "Mais rápido, gasta mais petróleo", "$ 13M", { pick: 1, on: 1, h: 78 }), li(E1, "V12 Diesel 650 cv", "Falta pesquisar", "35 P&amp;D", { off: 1, ic: S(lock, 22), h: 78 }), li(E1, "V12 Sobrealimentado 900 cv", "Falta pesquisar", "65 P&amp;D", { off: 1, ic: S(lock, 22), h: 78 })], "margin-top: 22px")}
<div style="margin-top: 20px">${H(E1, 23, "Parecer dos engenheiros", "h2")}</div>
${p(E1, "Cabe bem. O chassi ainda aguenta mais 6 toneladas: dá para reforçar a blindagem.", "margin-top: 6px")}`, act(E1, "Usar este motor", "", "Era1Oficina"), { to: "Era1Oficina" })];
T.Obras = ["Megaprojetos", tela(E2, "Megaprojetos", `${head(E2, "Megaprojetos")}
<div style="margin-top: 22px">${mut(E2, "Em obra")}<div style="margin-top: 6px; display: flex; justify-content: space-between; align-items: flex-end">${H(E2, 28, "Hidrelétrica Nacional", "h2")}${num(E2, "6 de 10", 22, `color: ${E2.acc}`)}</div>${meter(E2, 60, 0, "margin-top: 12px")}${mut(E2, "Custa $ 11M por turno. No fim: indústria +8 e petróleo +4.", "margin-top: 10px")}</div>
<div style="margin-top: 32px">${H(E2, 23, "Próximas obras", "h2")}</div>
${list(E2, [li(E2, "Portos e ferrovias", "10 turnos. Comércio rende mais", "$ 20M", { pick: 1, on: 1 }), li(E2, "Saneamento e hospitais", "8 turnos. Saúde +14", "$ 15M", { pick: 1 }), li(E2, "Programa espacial", "14 turnos. Pesquisa +16", "$ 30M", { pick: 1 }), li(E2, "Supercomputação", "Abre em 1980", "", { off: 1, ic: S(lock, 22) })], "margin-top: 10px")}`, act(E2, "Começar a obra", "$ 20M"), { to: "Era2Pais" })];
T.Producao = ["Linha de produção", tela(E2, "Produção", `${head(E2, "Produção", "$ 58M por turno")}
<div style="margin-top: 24px">${H(E2, 23, "Na fábrica", "h2")}</div>
${list(E2, [li(E2, "Gavião H-2", "3 unidades, chegam no próximo turno", "60%", { bar: 60, h: 92 }), li(E2, "Fragata Baía", "1 unidade, chega em 4 turnos", "20%", { bar: 20, h: 92 })], "margin-top: 10px")}
<div style="margin-top: 28px">${H(E2, 23, "Em serviço", "h2")}</div>
${list(E2, [li(E2, "Jaguar Mk IV", "Tanque médio", "42", { go: 1 }), li(E2, "Jaguar Mk I", "Ficou antigo: aposentar ou vender", "18", { go: 1 }), li(E2, "Gavião H-2", "Helicóptero de ataque", "8", { go: 1 })], "margin-top: 10px")}
<div style="margin-top: 0">${sw(E2, "Produzir sozinho", "Mantém a meta sem você pedir", 1).replace(`border-top: 1px solid ${E2.line}; `, "")}</div>`, act(E2, "Novo projeto", "", "Era2Oficina"), { to: "Era2Oficina" })];
T.Caixa = ["Entender o dinheiro", tela(E3, "Caixa", `${huge(E3, "$ 120M", "em caixa. Entram $ 8M por turno.", 76)}
${list(E3, [["Impostos e comércio", "+ $ 74M"], ["Forças armadas", "− $ 31M"], ["Saúde e ciência", "− $ 19M"], ["Gabinete", "− $ 9M"], ["Obras", "− $ 7M"]].map(([a, b]) => `<div style="min-height: 58px; display: flex; align-items: center; justify-content: space-between; border-top: 1px solid ${E3.line}; font-size: 16px"><span>${a}</span>${num(E3, b, 24, b[0] === "+" ? `color: ${E3.acc}` : "")}</div>`), "margin-top: 32px")}
<div style="min-height: 64px; display: flex; align-items: center; justify-content: space-between">${H(E3, 26, "Sobra", "h2")}${num(E3, "+ $ 8M", 32, `color: ${E3.acc}`)}</div>
<div style="margin-top: 18px">${H(E3, 23, "Como melhorar", "h2")}</div>
${p(E3, "Aposentar os 18 tanques antigos economiza $ 4M por turno.", "margin-top: 6px")}`, act(E3, "Ver os tanques", "", "Era3Forcas"), { to: "Era3Mapa" })];
T.Ocupados = ["Territórios ocupados", tela(E3, "Territórios ocupados", `${head(E3, "Ocupados", "1 território")}
<div style="margin-top: 22px; display: flex; justify-content: space-between; align-items: flex-end">${H(E3, 32, "Bolívia", "h2")}<span style="color: ${E3.mut}">desde 2030</span></div>
<div style="display: flex; gap: 34px; margin-top: 12px">${[["38%", "resistência"], ["+6", "minério"], ["+4", "petróleo"]].map(([a, b], i) => `<div>${num(E3, a, 30, i ? "" : `color: ${E3.acc}`)}<div style="font-size: 14px; color: ${E3.mut}">${b}</div></div>`).join("")}</div>
${meter(E3, 38, 60, "margin-top: 14px")}
${mut(E3, "Acima de 60%, começa uma revolta.", "margin-top: 12px")}
<div style="margin-top: 30px">${H(E3, 23, "Como administrar", "h2")}</div>
${list(E3, [li(E3, "Cooperar", "A resistência cai. Rende 30% dos recursos", "", { pick: 1, on: 1, h: 76 }), li(E3, "Extrair", "Rende 70%, mas a resistência sobe", "", { pick: 1, h: 76 }), li(E3, "Devolver o território", "A tensão mundial cai", "", { pick: 1, h: 76 })], "margin-top: 10px")}`, act(E3, "Aplicar", ""), { to: "Era3Pais" })];
// --- sistema
const ic = p => S(p, 40);
T.Pausa = ["Jogo pausado", wrapM(E2, "Jogo pausado", root(E2, `<img src="${urls.map2}" alt="" style="filter: ${E2.mapf} brightness(.62); position: absolute; left: -60px; top: -250px; width: 510px; height: 907px">
<div aria-hidden="true" style="position: absolute; left: 0; right: 0; top: 0; height: 700px; background: linear-gradient(${E2.bg}55, ${E2.bg}40 38%, ${E2.bg} 62%)"></div>
<main style="position: absolute; left: 20px; right: 20px; top: 330px">
<p style="margin: 0; font-size: 16px; color: #C6D3CD">Brasil, 3º trimestre de 1962, semana 5 de 12</p>
<div style="margin-top: 6px">${H(E2, 58, "Jogo pausado")}</div>
<div style="margin-top: 20px; display: flex; justify-content: space-between">${[["$ 120M", "em caixa"], ["64%", "de aprovação"], ["1", "obra em curso"]].map(([a, b]) => `<div>${num(E2, a, 28)}<div style="font-size: 14px; color: ${E2.mut}">${b}</div></div>`).join("")}</div>
${cont(E2, "Continuar", "Era2Mapa", `background: ${E2.acc}; color: ${E2.btnInk}; border-radius: 999px; margin-top: 24px`)}
${shelf(E2, E2.ink, E2.mut, [[ic('<circle cx="12" cy="7.500" r="3.500"></circle><path d="M4.500 20.500c0-4.500 3.300-7 7.500-7s7.500 2.500 7.500 7M9.500 14l2.500 3 2.500-3"></path>'), "Conselheiro", "Pedir ajuda", "Conselheiro"], [ic('<path d="M12 6.500C10 5 7 4.500 3.500 4.500v14c3.500 0 6.500.5 8.500 2 2-1.500 5-2 8.500-2v-14C17 4.500 14 5 12 6.500zM12 6.500v14"></path>'), "Como jogar", "Regras rápidas", "Ajuda"], [ic(gear), "Ajustes", "Som e imagem", "Ajustes"]], "margin-top: 22px")}
<a href="MenuC.dc.html" style="margin-top: 14px; min-height: 48px; display: flex; align-items: center; justify-content: center; color: ${E2.ink}; font-size: 16px; text-underline-offset: 4px">Salvar e sair</a>
</main>`, E2.bg))];
T.Partidas = ["Partidas salvas", tela(E2, "Partidas salvas", `${head(E2, "Partidas salvas")}
<div style="margin-top: 26px">${[["Brasil, 1962", "Modo História, 98 turnos", "Salva hoje"], ["Brasil, 2026", "Modo Livre, 12 turnos", "Salva ontem"]].map(([a, b, c]) => `<div style="padding: 20px 0; border-top: 1px solid ${E2.line}"><div style="display: flex; justify-content: space-between; align-items: baseline">${H(E2, 28, a, "h2")}<span style="font-size: 14px; color: ${E2.mut}">${c}</span></div>${mut(E2, b, "margin-top: 4px")}<div style="display: flex; gap: 28px; margin-top: 6px"><button type="button" style="min-height: 48px; border: 0; background: none; padding: 0; color: ${E2.acc}; font-family: Inter, sans-serif; font-size: 16px; font-weight: 600">Continuar</button><a href="Apagar.dc.html" style="min-height: 48px; display: flex; align-items: center; color: ${E2.ink}; font-size: 16px; text-decoration: none">Apagar</a></div></div>`).join("")}</div>
${mut(E2, "O jogo salva sozinho no fim de cada turno, só neste aparelho.", `padding-top: 18px; border-top: 1px solid ${E2.line}`)}`, "", { to: "Ajustes" })];
T.Apagar = ["Confirmar antes de apagar", tela(E2, "Apagar partida", `<div style="margin-top: 210px; color: ${E2.acc}">${S(`<path d="M12 4l9 16H3z"></path><path d="M12 10v4.500M12 17.200v.1"></path>`, 44)}</div>
<div style="margin-top: 16px">${H(E2, 42, "Apagar Brasil, 1962?")}</div>
${p(E2, "Os 98 turnos dessa partida somem deste aparelho e não dá para recuperar. O Modo Livre e a Sala de legado continuam.", "margin-top: 14px; font-size: 17px")}`, act(E2, "Manter a partida", "", "Partidas") + `<div style="margin-top: 8px">${soft(E2, "Apagar para sempre", "", E2.acc)}</div>`)];
T.Ajuda = ["Como jogar", tela(E2, "Como jogar", `${head(E2, "Como jogar")}
${list(E2, [["Mapa", "Toque em um país para negociar, espionar ou invadir."], ["País", "Divida o dinheiro entre defesa, indústria, saúde e ciência."], ["Gabinete", "Cada ministro dá um bônus e pode perder a lealdade."], ["Oficina", "Monte tanques, aviões, helicópteros e navios."], ["Contador de forças", "Na direita do mapa. Toque para ver e recrutar."], ["Crises", "O jogo avisa 2 turnos antes de cada crise grave."]].map(([a, b]) => li(E2, a, b, "", { go: 1, h: 86 })), "margin-top: 20px")}`, "", { to: "Pausa" })];
T.Sobre = ["Sobre e privacidade", tela(E2, "Sobre", `${H(E2, 48, "Projeto Holloway")}
${mut(E2, "Versão 1.1.1", "margin-top: 8px; font-size: 16px")}
<div style="margin-top: 30px">${H(E2, 23, "Privacidade", "h2")}</div>
${p(E2, "O jogo funciona sem internet, não tem anúncios e não coleta nenhum dado seu.", "margin-top: 6px")}
<div style="margin-top: 26px">${H(E2, 23, "Ficção", "h2")}</div>
${p(E2, "É uma história alternativa. Governos, pessoas e eventos são inventados.", "margin-top: 6px")}
${list(E2, [li(E2, "Política de privacidade", "", "", { go: 1 }), li(E2, "Licenças", "Letras, mapa e programas usados", "", { go: 1 }), li(E2, "Créditos", "", "", { go: 1, to: "Creditos" })], "margin-top: 30px")}`, "", { to: "Ajustes" })];
T.Conselheiro = ["Conselheiro", wrap(E1, "Conselheiro", root(E1, folha(E1, urls.map1, 372, `<div style="display: flex; justify-content: space-between">${H(E1, 30, "Falta gente na frente")}${fecha(E1, "Main")}</div>
${p(E1, "A Bolívia trouxe reforços. Com mais uma divisão, a ofensiva termina em 3 turnos. Sem ela, em 7.", "margin-top: 4px; font-size: 17px")}
${mut(E1, "Conselheiro do Estado-Maior", "margin-top: 12px")}
<div style="margin-top: 16px; display: flex; align-items: center; gap: 18px">${btn(E1, "Reforçar a frente")}<button type="button" style="min-height: 48px; border: 0; background: none; padding: 0; color: ${E1.ink}; font-family: Inter, sans-serif; font-size: 15px; text-decoration: underline; text-underline-offset: 4px">Agora não</button></div>`) + nav(E1, "Mapa", ""), E1.bg))];
// --- modo livre
T.LivreMapa = ["Modo Livre: mapa", mapa({ ...E3, date: "2026", tri: "1º trimestre" }).replace(urls.map3, urls.map4).replace(" e a linha da frente dentro da Bolívia", "").replace("<title>Guerra Tecnológica: mapa", "<title>Modo Livre: mapa").replace("Frente na Bolívia", "2 propostas").replace("3 divisões avançando", "Argentina e França esperam resposta").replace(/<div style="font-family: Rajdhani, sans-serif; font-weight: 600; font-size: 46px[\s\S]*?ocupado<\/div><\/div>/, "").replace(/<div role="img" aria-label="16% do território[\s\S]*?<\/div><\/div>/, `<div style="margin-top: 14px; display: flex; justify-content: space-between; font-size: 14px; color: ${E3.mut}">${[["64%", "legitimidade"], ["12", "tensão mundial"], ["1º", "de 40 países"]].map(([a, b]) => `<div>${num(E3, a, 24, `color: ${E3.ink}`)}<br>${b}</div>`).join("")}</div>`).replace(/<button type="button"([^>]*)>Reforçar a frente<\/button>/, '<a href="Propostas.dc.html"$1>Ver propostas</a>').replace("min-height: 48px; padding: 0 22px;", "text-decoration: none; display: flex; align-items: center; min-height: 48px; padding: 0 22px;").replace(/<button type="button"([^>]*)>Negociar paz<\/button>/, '<a href="Bastidores.dc.html"$1>Bastidores</a>').replace("min-height: 48px; border: 0; background: none; padding: 0;", "display: flex; align-items: center; min-height: 48px; border: 0; background: none; padding: 0;").replace("height: 338px", "height: 370px")];
T.Propostas = ["Modo Livre: propostas", tela(E3, "Propostas", `${head(E3, "Propostas", "2 esperando")}
<div style="margin-top: 20px; border-bottom: 1px solid ${E3.line}">${[["Argentina", "Acordo de comércio", "Trocar alimentos por minério durante 8 turnos.", ["Minério +4", "Alimentos −3"]], ["França", "Pacto de não agressão", "Nenhum dos dois ataca o outro até 2030.", ["Tensão menor", "Relação +10"]]].map(([a, b, c, f]) => `<section style="padding: 20px 0; border-top: 1px solid ${E3.line}"><p style="margin: 0; color: ${E3.mut}">${a}</p><div style="margin-top: 4px">${H(E3, 28, b, "h2")}</div>${p(E3, c, "margin-top: 6px")}${fx(E3, f)}<div style="margin-top: 14px; display: flex; align-items: center; gap: 22px">${btn(E3, "Aceitar", "min-width: 130px;")}<button type="button" style="min-height: 48px; border: 0; background: none; padding: 0; color: ${E3.ink}; font-family: Inter, sans-serif; font-size: 16px; text-decoration: underline; text-underline-offset: 4px">Recusar</button></div></section>`).join("")}</div>
${mut(E3, "Propostas sem resposta vencem no fim do turno.", "margin-top: 16px")}`, "", { to: "LivreMapa" })];
T.Bastidores = ["Modo Livre: bastidores", tela(E3, "Bastidores", `${head(E3, "Bastidores", "$ 120M em caixa")}
<div style="margin-top: 20px; display: grid; grid-template-columns: minmax(0, 1fr) 24px minmax(0, 1fr); align-items: center; gap: 10px">${["Espanha", "", "Marrocos"].map((t, i) => i === 1 ? `<span aria-hidden="true" style="display: flex; color: ${E3.mut}">${S(`<path d="M4 9h15M15 5l4 4M20 15H5M9 19l-4-4"></path>`, 22)}</span>` : `<button type="button" style="min-height: 56px; border: 0; border-bottom: 1px solid ${E3.acc}; background: none; padding: 0; text-align: left; color: ${E3.ink}; font-family: ${E3.font}, sans-serif; font-weight: 600; font-size: 26px">${t}</button>`).join("")}</div>
<div style="margin-top: 16px; display: flex; justify-content: space-between; font-size: 15px"><span style="color: ${E3.mut}">Tensão entre os dois</span>${num(E3, "42 de 100", 20)}</div>${meter(E3, 42, 0, "margin-top: 6px")}
${list(E3, [li(E3, "Conversa de aproximação", "Tensão −10, sem risco", "$ 10M", { pick: 1, on: 1 }), li(E3, "Mediação de paz", "Tensão −18, sem risco", "$ 16M", { pick: 1 }), li(E3, "Sussurro diplomático", "Aumenta o atrito, risco baixo", "$ 14M", { pick: 1 }), li(E3, "Apoio militar escondido", "Se descobrirem, sua imagem cai", "$ 30M", { pick: 1 })], "margin-top: 24px")}`, act(E3, "Aproximar os dois", "$ 10M"), { to: "LivreMapa" })];
T.Evento = ["Modo Livre: evento", tela(E3, "Evento", `<p style="margin: 40px 0 0; color: ${E3.mut}">Tecnologia</p>
<div style="margin-top: 8px">${H(E3, 44, "Cúpula mundial dos chips")}</div>
${p(E3, "Empresas da Ásia e da Europa querem instalar fábricas no seu país, em troca de incentivos agora.", "margin-top: 16px; font-size: 17px")}
<div style="margin-top: 40px; border-bottom: 1px solid ${E3.line}">${[["Bancar o polo de chips", ["− $ 28M", "Pesquisa +18", "Indústria +3"]], ["Parceria menor", ["+ $ 10M", "Pesquisa +8"]]].map(([t, f]) => `<button type="button" style="width: 100%; min-height: 104px; padding: 16px 0; border: 0; border-top: 1px solid ${E3.line}; background: none; color: ${E3.ink}; text-align: left; font-family: Inter, sans-serif; display: flex; align-items: center; gap: 12px"><span style="flex: 1"><span style="display: block; font-family: ${E3.font}, sans-serif; font-weight: 600; font-size: 26px; line-height: 1.15">${t}</span>${fx(E3, f)}</span>${S(I.chev, 20)}</button>`).join("")}</div>`)];
// --- fim de jogo
T.Final = ["Final da história", tela(E3, "Final", `<p style="margin: 20px 0 0; color: ${E3.acc}; font-weight: 600">Vitória científica</p>
<div style="margin-top: 8px">${H(E3, 50, "Vanguarda Tecnológica")}</div>
<img src="${urls.jet}" alt="Harpia X-5, o avião símbolo da partida" style="display: block; width: 330px; height: 207px; margin: 8px auto 0">
${p(E3, "A oficina e os cientistas do Brasil viraram o padrão do mundo.", "margin-top: 6px; font-size: 17px")}
<div style="display: flex; justify-content: space-between; margin-top: 26px; padding-top: 18px; border-top: 1px solid ${E3.line}">${[["812", "pontos"], ["1º", "do mundo"], ["376", "turnos"]].map(([a, b], i) => `<div>${num(E3, a, 38, i ? "" : `color: ${E3.acc}`)}<div style="font-size: 14px; color: ${E3.mut}">${b}</div></div>`).join("")}</div>
${mut(E3, "Veículo mais marcante: Harpia X-5", "margin-top: 18px")}`, act(E3, "Continuar jogando", "", "Era3Mapa") + `<div style="margin-top: 8px">${soft(E3, "Voltar ao menu", "MenuC")}</div>`)];
const EN = { ...E3, bg: "#000000", ink: "#F2EFE8", mut: "#A7A39B", line: "#F2EFE826", acc: "#E8A15A" };
T.Creditos = ["Fim nuclear e créditos", tela(EN, "Créditos", `<div style="margin-top: 128px; text-align: center">${H(EN, 40, "O Último Dia")}${mut(EN, "Uma potência lançou. Todas responderam.<br>Não sobrou ninguém para contar esta história.", "margin-top: 14px; font-size: 16px")}
<div style="margin: 58px auto 0; width: 1px; height: 54px; background: ${EN.line}"></div>
<div style="margin-top: 44px">${mut(EN, "Projeto Holloway")}${H(EN, 24, "Criado por [seu nome]", "h2")}</div>
<div style="margin-top: 34px">${mut(EN, "Você governou")}${H(EN, 28, "Brasil, 1938 a 2031", "h2")}</div>
<div style="margin-top: 34px">${mut(EN, "Obrigado por jogar")}</div></div>`, soft(EN, "Voltar ao menu", "MenuC"))];
T.Legado = ["Sala de legado", tela(E2, "Sala de legado", `${head(E2, "Sala de legado")}
${chips(E2, ["Finais", "Dossiês", "Museu", "Partidas"], "margin-top: 12px")}
<div style="margin-top: 22px; display: flex; align-items: flex-end; gap: 12px">${num(E2, "2 de 10", 44, `color: ${E2.acc}; line-height: .95`)}<span style="color: ${E2.mut}">finais da história</span></div>
${list(E2, [li(E2, "Vanguarda Tecnológica", "Melhor partida: 812 pontos", "", { ic: S(tick, 22), on: 1, h: 72 }), li(E2, "Sobrevivente da História", "Melhor partida: 344 pontos", "", { ic: S(tick, 22), on: 1, h: 72 }), li(E2, "Arquiteto da Nova Ordem", "E se você só vencesse conversando?", "", { ic: S(lock, 22), off: 1, h: 72 }), li(E2, "Hegemonia Global", "E se ninguém alcançasse você?", "", { ic: S(lock, 22), off: 1, h: 72 }), li(E2, "Império de Ferro", "E se a força bastasse?", "", { ic: S(lock, 22), off: 1, h: 72 }), li(E2, "O Último Dia", "E se alguém apertasse o botão?", "", { ic: S(lock, 22), off: 1, h: 72 })], "margin-top: 22px")}
${mut(E2, "O Modo Livre tem mais 8 finais.", "margin-top: 16px")}`, "", { to: "MenuA" })];
T.Desafio = ["Desafio da semana", tela(E2, "Desafio da semana", `<p style="margin: 0; color: ${E2.mut}">Desafio da semana, termina em 5 dias</p>
<div style="margin-top: 8px">${H(E2, 44, "Crise dos Mísseis Oceânicos")}</div>
${p(E2, "A Guerra Fria chegou ao limite. Atravesse 12 turnos sem deixar a guerra nuclear começar.", "margin-top: 14px; font-size: 17px")}
${list(E2, [["País", "Brasil"], ["Ano", "1962"], ["Duração", "12 turnos"], ["Regra especial", "Petróleo acaba mais rápido"], ["Para vencer", "Aprovação acima de 50%"]].map(([a, b]) => `<div style="min-height: 52px; display: flex; align-items: center; justify-content: space-between; gap: 12px; border-top: 1px solid ${E2.line}"><span style="color: ${E2.mut}">${a}</span><span style="font-size: 16px; font-weight: 500; text-align: right">${b}</span></div>`), "margin-top: 28px")}
<div style="margin-top: 28px; display: flex; align-items: flex-end; gap: 12px">${num(E2, "418", 44, `color: ${E2.acc}; line-height: .95`)}<span style="color: ${E2.mut}">seu recorde na semana</span></div>
<div style="margin-top: 6px"><button type="button" style="min-height: 48px; border: 0; background: none; padding: 0; color: ${E2.ink}; font-family: Inter, sans-serif; font-size: 15px; text-decoration: underline; text-underline-offset: 4px">Copiar código para desafiar alguém</button></div>`, act(E2, "Começar o desafio", "", "Era2Mapa"), { to: "MenuA" })];
const est = (v, t, d) => `<div style="display: flex; align-items: center; gap: 40px; min-height: 126px; border-top: 1px solid ${E1.line}"><div role="img" aria-label="${t}" style="position: relative; flex: none; width: 64px; height: 64px; margin: 20px 0 0 4px"><div style="${MEIO}; color: ${E1.ink}">${anel(E1)}${S(v ? I.pause : play, 28)}</div>${v ? `<div style="${bolhaSt(E1)}">${v}</div>` : ""}</div><div style="flex: 1; padding-top: 14px">${H(E1, 27, t, "h2")}${mut(E1, d, "margin-top: 5px; font-size: 15px")}</div></div>`;
put("Tempo", 1880, 0, "Tempo e menu: como funciona", wrap(E1, "Botão do tempo", root(E1, `<main style="position: absolute; left: 20px; right: 20px; top: 30px">${H(E1, 42, "Botão do tempo")}
<div style="margin-top: 26px; border-bottom: 1px solid ${E1.line}">${est("1x", "Correndo", "A partida já abre assim. O anel mostra as semanas do trimestre.")}${est("5x", "Toque na bolha", "O tempo passa cinco vezes mais rápido.")}${est("10x", "Outro toque", "Velocidade máxima. Mais um toque volta para 1x.")}${est("", "Toque no meio", "O tempo para e a bolha some. Você continua no mapa e pode mexer em tudo.")}<div style="display: flex; align-items: center; gap: 40px; min-height: 112px; border-top: 1px solid ${E1.line}"><div role="img" aria-label="Botão de menu" style="flex: none; width: 64px; margin-left: 4px; display: flex; justify-content: center">${S('<path d="M4 7h16M4 12h16M4 17h16"></path>', 32)}</div><div style="flex: 1">${H(E1, 27, "Menu do jogo", "h2")}${mut(E1, "Fica no topo do mapa. Abre o Jogo pausado, com Ajustes e Salvar e sair.", "margin-top: 5px; font-size: 15px")}</div></div></div>
${mut(E1, "Crises e propostas param o tempo sozinhas.", "margin-top: 18px; font-size: 15px")}</main>`, E1.bg)));
delete boards["Tempo.dc.html"].is_interactive;
const LINHAS = [["Começar uma partida", ["NovoLivre", "Debate", "Posse", "Ministros", "Retomada"]], ["Durante o jogo", ["OutroPais", "Recursos", "Pecas", "Obras", "Producao", "Caixa", "Ocupados"]], ["Pausa e sistema", ["Pausa", "Partidas", "Apagar", "Ajuda", "Sobre", "Conselheiro"]], ["Modo Livre", ["LivreMapa", "Propostas", "Bastidores", "Evento"]], ["Fim de jogo e legado", ["Final", "Creditos", "Legado", "Desafio"]]];
LINHAS.forEach(([t, a], i) => { const y = 3600 + i * 1200; notes["l" + i] = { x: 0, y: y - 240, text: t, kind: "title1", maxW: a.length * 470 - 80 }; a.forEach((f, j) => put(f, j * 470, y, T[f][0], T[f][1])); });

fs.writeFileSync(`${out}/canvas.json`, JSON.stringify({ v:3, createdOnFiles:{ v:1, at:"2026-12-29T15:50:00Z" }, title:"Projeto Holloway: novo layout", launch:{ view:"canvas" }, pages:[], boards, order, notes, designSystems:[] }, null, 1));
console.log(order.join(" "));
