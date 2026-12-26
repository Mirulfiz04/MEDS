// Generates MEDS app-open + loader Lottie JSON (light/dark) and the MP4 compositions.
// Run: node media/app-open/build.mjs   (output next to this file)
import { writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const dir = dirname(fileURLToPath(import.meta.url));

const FR = 60;
const f = (s) => Math.round(s * FR);
const EASE = { o: { x: [0], y: [0] }, i: { x: [0.2], y: [1] } }; // cubic-bezier(0,0,.2,1) ease-out
const LIN = { o: { x: [0], y: [0] }, i: { x: [1], y: [1] } };
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255).concat(1);
// animated scalar/vector from [[seconds, value], ...]
const anim = (pts, ease = EASE) => ({
  a: 1,
  k: pts.map(([t, v], n) => {
    const s = Array.isArray(v) ? v : [v];
    return n < pts.length - 1 ? { t: f(t), s, ...ease } : { t: f(t), s };
  }),
});
const st = (v) => ({ a: 0, k: v });
const tr = (extra = {}) => ({
  ty: "tr", p: st([0, 0]), a: st([0, 0]), s: st([100, 100]), r: st(0), o: st(100), sk: st(0), sa: st(0), ...extra,
});
const rc = (x, y, w, h, r) => ({ ty: "rc", p: st([x, y]), s: st([w, h]), r: st(r) });
const fl = (c) => ({ ty: "fl", c: st(hex(c)), o: st(100), r: 1 });
const layer = (ind, nm, ks, shapes, op) => ({ ddd: 0, ind, ty: 4, nm, sr: 1, ks, ao: 0, shapes, ip: 0, op, st: 0, bm: 0 });
const ks = (o = st(100), s = st([100, 100, 100]), p = st([0, 0, 0])) => ({ o, r: st(0), p, a: st([0, 0, 0]), s });

// Spec pulse path shifted -10 px in x so it is centred in the square (spec x range 96..164 is off-centre for a square at x=120)
const PULSE = [[96, 194], [112, 194], [120, 174], [132, 214], [142, 186], [148, 194], [164, 194]].map(([x, y]) => [x - 10, y]);
const path = () => ({ ty: "sh", ks: st({ c: false, v: PULSE, i: PULSE.map(() => [0, 0]), o: PULSE.map(() => [0, 0]) }) });
const stroke = (c) => ({ ty: "st", c: st(hex(c)), o: st(100), w: st(5), lc: 2, lj: 2 });

const THEMES = {
  light: { bg: "#F5F7FA", sq: "#6A5AE0", pulse: "#FFFFFF", text: "#1B2333", muted: "#5B6779", seg: "#D5DBE6", fill: "#6A5AE0" },
  dark: { bg: "#0F1220", sq: "#A99FF7", pulse: "#15162A", text: "#F2F4FA", muted: "#A5AFC4", seg: "#25244A", fill: "#A99FF7" },
};
const SEG_X0 = 120 - (6 * 20 + 5 * 6) / 2; // 6 segments 20 wide, 6 gap, centred; this is the left edge
const segX = (i) => SEG_X0 + i * 26;

function splash(name, t) {
  const OP = f(2.3);
  const square = layer(1, "square", ks(anim([[0, 0], [0.5, 100]]), anim([[0, [92, 92, 100]], [0.5, [100, 100, 100]]]), st([120, 194, 0])),
    [{ ty: "gr", it: [rc(0, 0, 88, 88, 24), fl(t.sq), tr()] }], OP);
  const pulse = layer(2, "pulse", ks(), [{
    ty: "gr", it: [path(), stroke(t.pulse), { ty: "tm", s: st(0), e: anim([[0.25, 0], [1.15, 100]]), o: st(0), m: 1 }, tr()],
  }], OP);
  const segBase = [], segFill = [];
  for (let i = 0; i < 6; i++) {
    const cx = segX(i) + 10, t0 = 1.5 + i * 0.12;
    segBase.push({ ty: "gr", it: [rc(cx, 440, 20, 5, 2.5), fl(t.seg), tr()] });
    segFill.push({ ty: "gr", it: [rc(cx, 440, 20, 5, 2.5), fl(t.fill), tr({ o: anim([[t0, 0], [t0 + 0.12, 100]]) })] });
  }
  const segs = layer(3, "segments", ks(), [...segBase, ...segFill], OP);
  return { v: "5.7.0", fr: FR, ip: 0, op: OP, w: 240, h: 480, nm: `meds-app-open-${name}`, ddd: 0, assets: [], layers: [square, pulse, segs] };
}

function loader(color) {
  const OP = f(1.2); // 72 frames, seamless: draw in, then wipe out
  const lyr = layer(1, "pulse", ks(st(100), st([100, 100, 100]), st([-72, -162, 0])), [{
    ty: "gr", it: [path(), stroke(color), { ty: "tm", s: anim([[0, 0], [0.6, 0], [1.2, 100]], LIN), e: anim([[0, 0], [0.6, 100], [1.2, 100]], LIN), o: st(0), m: 1 }, tr()],
  }], OP);
  return { v: "5.7.0", fr: FR, ip: 0, op: OP, w: 96, h: 64, nm: "meds-loader", ddd: 0, assets: [], layers: [lyr] };
}

const out = (n, o) => writeFileSync(join(dir, n), JSON.stringify(o));
out("meds-app-open-light.json", splash("light", THEMES.light));
out("meds-app-open-dark.json", splash("dark", THEMES.dark));
out("meds-loader-light.json", loader(THEMES.light.sq));
out("meds-loader-dark.json", loader(THEMES.dark.sq));

// MP4 compositions (HyperFrames), same timeline, text included (Lottie carries shapes only; text is native in the app)
for (const [name, t] of Object.entries(THEMES)) {
  const pts = PULSE.map(([x, y]) => `${x},${y}`).join(" ");
  const segs = [0, 1, 2, 3, 4, 5].map((i) =>
    `<rect x="${segX(i)}" y="437.5" width="20" height="5" rx="2.5" fill="${t.seg}"/><rect class="sf" x="${segX(i)}" y="437.5" width="20" height="5" rx="2.5" fill="${t.fill}" opacity="0"/>`).join("");
  const html = `<!doctype html><html lang="en"><head><meta charset="UTF-8"/><meta name="viewport" content="width=720, height=1440"/>
<script src="https://cdn.jsdelivr.net/npm/gsap@3.14.2/dist/gsap.min.js"></script>
<style>*{margin:0;padding:0;box-sizing:border-box}html,body{width:720px;height:1440px;overflow:hidden;background:${t.bg}}
#root{position:relative;width:720px;height:1440px;background:${t.bg};font-family:"IBM Plex Sans","Segoe UI",system-ui,sans-serif}
#stage{position:absolute;left:0;top:0;width:240px;height:480px;transform:scale(3);transform-origin:0 0}
.sq{position:absolute;left:76px;top:150px;width:88px;height:88px;border-radius:24px;background:${t.sq};opacity:0}
.t{position:absolute;left:0;width:240px;text-align:center;opacity:0}
svg{position:absolute;left:0;top:0}</style></head><body>
<div id="root" data-composition-id="main" data-start="0" data-duration="2.6" data-width="720" data-height="1440">
<div id="stage" class="clip" data-start="0" data-duration="2.6">
<div class="sq" id="sq"></div>
<svg width="240" height="480" viewBox="0 0 240 480"><polyline id="p" points="${pts}" fill="none" stroke="${t.pulse}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" pathLength="1" stroke-dasharray="1" stroke-dashoffset="1"/>${segs}</svg>
<div class="t" id="n" style="top:262px;font-size:28px;font-weight:500;color:${t.text}">MEDS</div>
<div class="t" id="g" style="top:304px;font-size:12px;color:${t.muted}">Understand how you feel, and why.</div>
</div></div>
<script>window.__timelines=window.__timelines||{};const tl=gsap.timeline({paused:true});const E="power2.out";
tl.to("#sq",{opacity:1,duration:.5,ease:E},0).fromTo("#sq",{scale:.92},{scale:1,duration:.5,ease:E},0)
 .to("#p",{strokeDashoffset:0,duration:.9,ease:E},.25)
 .fromTo("#n",{y:6},{y:0,opacity:1,duration:.4,ease:E},1.0)
 .to("#g",{opacity:1,duration:.4,ease:E},1.3);
document.querySelectorAll(".sf").forEach((r,i)=>tl.to(r,{opacity:1,duration:.12,ease:"none"},1.5+i*.12));
tl.to({},{duration:.01},2.59);window.__timelines["main"]=tl;tl.seek(0);</script></body></html>`;
  writeFileSync(join(dir, name === "light" ? "index.html" : "dark.html"), html);
}
console.log("ok");
