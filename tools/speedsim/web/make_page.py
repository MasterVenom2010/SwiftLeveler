"""Write route_preview.html: every race's speed route as a page you can browse and share."""
import json, sys
routes = json.load(open(sys.argv[1] if len(sys.argv) > 1 else "../routes.json"))
html = r"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Swift Leveler speed routes</title>
<style>
:root{--bg:#0b0d12;--panel:#12151d;--card:#171b25;--hover:#1e2330;--line:#252b38;--text:#e9ecf2;--dim:#9aa3b2;--faint:#6b7486;--gold:#ffd14d;--blue:#59c7ff;--green:#59f08c;--red:#ff6b5e}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:15px/1.45 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
header{padding:28px 24px 8px;max-width:1100px;margin:auto}
.kicker{color:var(--gold);font-size:12px;letter-spacing:.12em;font-weight:600}
h1{margin:4px 0 6px;font-size:28px}
.sub{color:var(--dim);max-width:720px}
.races{display:flex;flex-wrap:wrap;gap:8px;margin:18px 0 4px}
.races button{background:var(--card);border:1px solid var(--line);color:var(--dim);border-radius:999px;padding:7px 14px;font:inherit;cursor:pointer}
.races button.on{background:var(--gold);color:#16130a;border-color:var(--gold);font-weight:600}
.races .fac{font-size:11px;color:var(--faint);align-self:center;margin:0 4px 0 10px;letter-spacing:.1em}
main{max-width:1100px;margin:auto;padding:8px 24px 60px}
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(160px,1fr));gap:10px;margin:14px 0 20px}
.stat{background:var(--card);border-radius:12px;padding:14px 16px}
.stat b{display:block;font-size:24px}.stat span{color:var(--dim);font-size:13px}
.bar{display:flex;height:10px;border-radius:6px;overflow:hidden;margin:6px 0 22px;background:var(--card)}
.bar div{height:100%}
.search{width:100%;background:var(--card);border:1px solid var(--line);border-radius:999px;color:var(--text);padding:10px 16px;font:inherit;margin-bottom:14px}
.sec{background:var(--panel);border-radius:14px;margin:0 0 10px;overflow:hidden;border-left:4px solid var(--gold)}
.sec>summary{list-style:none;cursor:pointer;padding:14px 16px;display:flex;gap:12px;align-items:baseline}
.sec>summary::-webkit-details-marker{display:none}
.sec>summary:hover{background:var(--hover)}
.zone{font-weight:600;font-size:16px}.lv{color:var(--gold);font-size:13px}.meta{margin-left:auto;color:var(--faint);font-size:13px}
.steps{padding:4px 12px 12px}
.step{display:flex;gap:10px;padding:6px 8px;border-radius:8px;align-items:baseline}
.step:hover{background:var(--card)}
.k{font-size:11px;font-weight:700;letter-spacing:.06em;width:62px;flex:none}
.k.pickup{color:var(--gold)}.k.do{color:var(--blue)}.k.turnin{color:var(--green)}
.q{flex:1}.q a{color:inherit;text-decoration:none}.q a:hover{text-decoration:underline}
.l{color:var(--faint);font-size:12px;width:36px;text-align:right}
.hidden{display:none}
footer{color:var(--faint);font-size:13px;max-width:1100px;margin:auto;padding:0 24px 40px}
</style></head><body>
<header>
  <div class="kicker">SWIFT LEVELER</div>
  <h1>Speed routes, 1&ndash;60</h1>
  <div class="sub">The route Swift Leveler plans for every race: each zone, the levels you'll be there, and every quest in order. Built by our route simulator from the game's quest data; in the game it starts at the part for your level.</div>
  <div class="races" id="races"></div>
</header>
<main>
  <div class="stats" id="stats"></div>
  <div class="bar" id="bar" title="Hours in each zone"></div>
  <input class="search" id="q" placeholder="Find a quest or zone...">
  <div id="secs"></div>
</main>
<footer>Times are the simulator's estimate for a player who follows the route closely, including some grinding. Quest links open Wowhead Classic.</footer>
<script>
const R = __DATA__;
const ORDER = ["Human","Dwarf","Gnome","NightElf","Orc","Troll","Tauren","Undead"];
const NAME = {NightElf:"Night Elf"};
let race = new URLSearchParams(location.search).get("race") || "Undead";
if (!R[race]) race = Object.keys(R)[0];
const KIND = {pickup:"PICK UP", do:"DO", turnin:"TURN IN"};
const COLORS = ["#ffd14d","#59c7ff","#59f08c","#ff9f5e","#c48bff","#5ee3d1","#ff6b9a","#b8d65a"];
function h(t){return t<1?Math.round(t*60)+" min":t.toFixed(1)+" h"}
function render(){
  const races = document.getElementById("races"); races.innerHTML = "";
  for (const fac of ["Alliance","Horde"]) {
    const l = document.createElement("span"); l.className="fac"; l.textContent = fac.toUpperCase(); races.appendChild(l);
    for (const r of ORDER) if (R[r] && R[r].faction===fac) {
      const b = document.createElement("button"); b.textContent = NAME[r]||r; b.className = r===race?"on":"";
      b.onclick = () => {race=r; history.replaceState(null,"","?race="+r); render();}; races.appendChild(b);
    }
  }
  const d = R[race], lh = d.levelHours;
  document.getElementById("stats").innerHTML =
    `<div class="stat"><b>${d.hours} h</b><span>to level 60 (estimate)</span></div>`+
    `<div class="stat"><b>${d.quests}</b><span>quests</span></div>`+
    `<div class="stat"><b>${d.sections.length}</b><span>zone sections</span></div>`+
    `<div class="stat"><b>${d.grind} h</b><span>grinding between quests</span></div>`;
  const bar = document.getElementById("bar"); bar.innerHTML="";
  const secs = document.getElementById("secs"); secs.innerHTML="";
  d.sections.forEach((s,i)=>{
    const next = d.sections[i+1];
    const end = next ? next.i-1 : d.steps.length;
    const t0 = lh[s.from] ?? 0, t1 = next ? (lh[next.from] ?? t0) : d.hours;
    const dur = Math.max(0, t1 - t0);
    const c = document.createElement("div"); c.style.flex = Math.max(dur,0.05); c.style.background = COLORS[i%COLORS.length]; c.title = s.zone+": "+h(dur); bar.appendChild(c);
    const el = document.createElement("details"); el.className="sec"; el.style.borderLeftColor = COLORS[i%COLORS.length];
    el.innerHTML = `<summary><span class="zone">${s.zone}</span><span class="lv">levels ${s.from}&ndash;${s.to}</span><span class="meta">${end-s.i+1} steps &middot; ~${h(dur)}</span></summary>`;
    const list = document.createElement("div"); list.className="steps";
    for (let k=s.i-1;k<end;k++){
      const [kind,q,L,name] = d.steps[k];
      const row = document.createElement("div"); row.className="step";
      row.dataset.text = ((name||"")+" "+s.zone).toLowerCase();
      row.innerHTML = `<span class="k ${kind}">${KIND[kind]||kind}</span><span class="q"><a href="https://www.wowhead.com/classic/quest=${q}" target="_blank" rel="noopener">${name||("Quest "+q)}</a></span><span class="l">${L}</span>`;
      list.appendChild(row);
    }
    el.appendChild(list); secs.appendChild(el);
  });
  filter();
}
function filter(){
  const t = document.getElementById("q").value.trim().toLowerCase();
  document.querySelectorAll(".sec").forEach(sec=>{
    let any=false;
    sec.querySelectorAll(".step").forEach(r=>{const ok=!t||r.dataset.text.includes(t); r.classList.toggle("hidden",!ok); any=any||ok;});
    sec.classList.toggle("hidden",!any); if(t&&any) sec.open=true;
  });
}
document.getElementById("q").addEventListener("input", filter);
render();
</script></body></html>"""
open("route_preview.html", "w").write(html.replace("__DATA__", json.dumps(routes, separators=(",", ":"))))
print("route_preview.html", sum(len(r["steps"]) for r in routes.values()), "steps")
