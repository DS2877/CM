// City of Thieves – store art, drawn in code (SVG). Rendered by tools/store/render.js.
// Every scene is a function returning an SVG string. Chunky cartoon style: thick dark
// outlines, bright colors, blocky characters like the game.
"use strict";

const INK = "#1d1a24";
const W = 7; // outline width

function attrs(o) {
  return Object.entries(o || {})
    .filter(([, v]) => v !== undefined && v !== null)
    .map(([k, v]) => `${k}="${v}"`)
    .join(" ");
}
function rect(x, y, w, h, fill, o = {}) {
  return `<rect ${attrs({ x, y, width: w, height: h, rx: o.r ?? 6, fill, stroke: o.stroke ?? INK, "stroke-width": o.sw ?? W, "stroke-linejoin": "round", opacity: o.op, transform: o.t })}/>`;
}
function circle(cx, cy, r, fill, o = {}) {
  return `<circle ${attrs({ cx, cy, r, fill, stroke: o.stroke ?? INK, "stroke-width": o.sw ?? W, opacity: o.op })}/>`;
}
function ellipse(cx, cy, rx, ry, fill, o = {}) {
  return `<ellipse ${attrs({ cx, cy, rx, ry, fill, stroke: o.stroke ?? INK, "stroke-width": o.sw ?? W, opacity: o.op, transform: o.t })}/>`;
}
function path(d, fill, o = {}) {
  return `<path ${attrs({ d, fill, stroke: o.stroke ?? INK, "stroke-width": o.sw ?? W, "stroke-linejoin": "round", "stroke-linecap": "round", opacity: o.op, transform: o.t })}/>`;
}
function g(content, t) {
  return `<g${t ? ` transform="${t}"` : ""}>${content}</g>`;
}
function text(str, x, y, size, fill, o = {}) {
  const family = o.font ?? "Luckiest Guy";
  return `<text ${attrs({
    x, y,
    "font-family": family,
    "font-size": size,
    "font-weight": o.weight,
    fill,
    stroke: o.stroke ?? INK,
    "stroke-width": o.sw ?? size * 0.14,
    "paint-order": "stroke",
    "stroke-linejoin": "round",
    "text-anchor": o.anchor ?? "middle",
    "letter-spacing": o.ls,
    transform: o.t,
    filter: o.filter,
  })}>${str}</text>`;
}
function star(cx, cy, r, fill, o = {}) {
  let d = "";
  for (let i = 0; i < 8; i++) {
    const a = (Math.PI / 4) * i - Math.PI / 2;
    const rr = i % 2 === 0 ? r : r * 0.32;
    d += (i ? "L" : "M") + (cx + Math.cos(a) * rr).toFixed(1) + "," + (cy + Math.sin(a) * rr).toFixed(1);
  }
  return path(d + "Z", fill, { sw: o.sw ?? 3, stroke: o.stroke ?? INK, op: o.op });
}

const DEFS = `
<defs>
  <linearGradient id="gold" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#fff3a0"/><stop offset="0.45" stop-color="#ffcf3a"/><stop offset="1" stop-color="#e08a12"/>
  </linearGradient>
  <linearGradient id="logo" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#fff6b8"/><stop offset="0.5" stop-color="#ffd23f"/><stop offset="1" stop-color="#ff8a1f"/>
  </linearGradient>
  <linearGradient id="dusk" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#2b2366"/><stop offset="0.55" stop-color="#7a3f9a"/><stop offset="0.85" stop-color="#ff8a5c"/><stop offset="1" stop-color="#ffc178"/>
  </linearGradient>
  <linearGradient id="night" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#1b1747"/><stop offset="1" stop-color="#4b2f7d"/>
  </linearGradient>
  <radialGradient id="cone" cx="0" cy="0.5" r="1">
    <stop offset="0" stop-color="#fff6a0" stop-opacity="0.85"/><stop offset="1" stop-color="#ffe14d" stop-opacity="0.25"/>
  </radialGradient>
  <radialGradient id="glow">
    <stop offset="0" stop-color="#fff2a0" stop-opacity="0.95"/><stop offset="1" stop-color="#ffd23f" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="vignette" cx="0.5" cy="0.5" r="0.75">
    <stop offset="0.6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.45"/>
  </radialGradient>
  <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
    <feDropShadow dx="0" dy="10" stdDeviation="8" flood-color="#000" flood-opacity="0.35"/>
  </filter>
</defs>`;

// ---------- Loot (each drawn with its bottom-center at 0,0; returns {svg, h, w}) ----------
const LOOT = {
  tv: () => ({
    w: 170, h: 130,
    svg:
      path("M-30,-130 L-55,-170 M30,-130 L55,-170", "none", { sw: 6 }) +
      rect(-85, -130, 170, 130, "#b9773d", { r: 14 }) +
      rect(-68, -114, 112, 92, "#6fd3ff", { r: 12 }) +
      path("M-50,-100 L-20,-100", "none", { stroke: "#fff", sw: 8 }) +
      circle(64, -98, 9, "#ffd23f", { sw: 4 }) + circle(64, -68, 9, "#ff6b5b", { sw: 4 }),
  }),
  toaster: () => ({
    w: 140, h: 95,
    svg:
      rect(-40, -125, 26, 46, "#e8b46a", { r: 6, sw: 5 }) +
      rect(10, -118, 26, 40, "#e8b46a", { r: 6, sw: 5 }) +
      rect(-70, -95, 140, 95, "#d6dde8", { r: 26 }) +
      rect(-48, -95, 30, 12, INK, { r: 3, sw: 0 }) + rect(4, -95, 30, 12, INK, { r: 3, sw: 0 }) +
      path("M-50,-55 L40,-55", "none", { stroke: "#ffffff", sw: 8, op: 0.8 }),
  }),
  toilet: () => ({
    w: 150, h: 175,
    svg:
      circle(0, -95, 120, "url(#glow)", { sw: 0, stroke: "none" }) +
      rect(-40, -60, 80, 60, "url(#gold)", { r: 10 }) +
      path("M-75,-95 Q-75,-40 0,-40 Q75,-40 75,-95 Z", "url(#gold)") +
      rect(-82, -110, 164, 22, "url(#gold)", { r: 11 }) +
      rect(10, -175, 70, 70, "url(#gold)", { r: 10 }) +
      star(-40, -150, 18, "#fff9d0") + star(70, -30, 12, "#fff9d0"),
  }),
  pig: () => ({
    w: 220, h: 150,
    svg:
      circle(0, -75, 140, "url(#glow)", { sw: 0, stroke: "none" }) +
      rect(-70, -30, 28, 30, "url(#gold)", { r: 6 }) + rect(42, -30, 28, 30, "url(#gold)", { r: 6 }) +
      ellipse(0, -80, 108, 70, "url(#gold)") +
      path("M-60,-140 L-40,-175 L-20,-142 Z", "url(#gold)") +
      ellipse(-96, -80, 28, 24, "#ffb43a") + circle(-104, -82, 4, INK, { sw: 0 }) + circle(-90, -82, 4, INK, { sw: 0 }) +
      circle(-55, -102, 7, INK, { sw: 0 }) +
      rect(-10, -150, 50, 10, INK, { r: 4, sw: 0 }) +
      path("M106,-90 q22,-10 14,12 q-8,14 10,14", "none", { sw: 6 }) +
      star(40, -110, 16, "#fff9d0"),
  }),
  jukebox: () => ({
    w: 150, h: 200,
    svg:
      path("M-75,0 L-75,-130 Q-75,-200 0,-200 Q75,-200 75,-130 L75,0 Z", "#e0384f") +
      path("M-48,-120 Q-48,-170 0,-170 Q48,-170 48,-120 Z", "#ffd84a", { sw: 5 }) +
      rect(-50, -110, 100, 60, "#ffe9a8", { r: 8, sw: 5 }) +
      path("M-38,-95 L38,-95 M-38,-80 L38,-80 M-38,-65 L38,-65", "none", { sw: 4 }) +
      rect(-50, -40, 100, 26, "#7a2030", { r: 6, sw: 5 }),
  }),
  lamp: () => ({
    w: 90, h: 170,
    svg:
      path("M-40,0 L-28,-40 L28,-40 L40,0 Z", "#5a5a6e") +
      path("M-28,-40 L-20,-150 Q0,-178 20,-150 L28,-40 Z", "#ff6fb5") +
      ellipse(-4, -80, 12, 18, "#ffd23f", { sw: 4 }) + ellipse(8, -120, 9, 13, "#ffd23f", { sw: 4 }),
  }),
  safe: () => ({
    w: 160, h: 150,
    svg:
      rect(-80, -150, 160, 150, "#7c8494", { r: 12 }) +
      rect(-64, -134, 128, 118, "#9aa3b4", { r: 8, sw: 5 }) +
      circle(10, -75, 28, "#e6eaf2", { sw: 6 }) + path("M10,-75 L28,-88", "none", { sw: 6 }) +
      rect(-56, -90, 14, 30, "url(#gold)", { r: 4, sw: 4 }),
  }),
  guitar: () => ({
    w: 220, h: 80,
    svg:
      rect(30, -52, 160, 22, "#8a5a32", { r: 6 }) +
      rect(176, -64, 40, 46, "#5a3a20", { r: 8 }) +
      ellipse(-40, -40, 64, 40, "#ff9a3a") + ellipse(10, -40, 42, 32, "#ff9a3a") +
      circle(-10, -40, 13, INK, { sw: 0 }),
  }),
  trophy: () => ({
    w: 110, h: 150,
    svg:
      rect(-40, -26, 80, 26, "#6b4a2a", { r: 5 }) +
      rect(-10, -60, 20, 36, "url(#gold)", { r: 4 }) +
      path("M-48,-145 L48,-145 Q48,-70 0,-62 Q-48,-70 -48,-145 Z", "url(#gold)") +
      path("M-48,-130 q-30,0 -26,28 q4,22 26,20 M48,-130 q30,0 26,28 q-4,22 -26,20", "none", { sw: 7 }),
  }),
  painting: () => ({
    w: 180, h: 140,
    svg:
      rect(-90, -140, 180, 140, "url(#gold)", { r: 6 }) +
      rect(-70, -120, 140, 100, "#8fd7ff", { r: 3, sw: 5 }) +
      path("M-70,-40 L-30,-80 L0,-55 L30,-90 L70,-40 L70,-20 L-70,-20 Z", "#5cc46b", { sw: 4 }) +
      circle(40, -100, 12, "#ffe14d", { sw: 4 }),
  }),
};

// A tower of loot. items bottom first. Each block leans a bit more: a wobbly curve.
function stack(items, lean = 2.5, scale = 1) {
  let out = "";
  let y = 0;
  let angle = 0;
  let x = 0;
  for (let i = 0; i < items.length; i++) {
    const it = LOOT[items[i]]();
    out += g(it.svg, `translate(${x.toFixed(1)},${y.toFixed(1)}) rotate(${angle.toFixed(2)})`);
    const rad = (angle * Math.PI) / 180;
    x += Math.sin(rad) * it.h;
    y -= Math.cos(rad) * it.h;
    angle += lean * (1 + i * 0.25);
  }
  return g(out, `scale(${scale})`);
}

// ---------- Characters (feet at 0,0, about 330 tall) ----------
function thief(o = {}) {
  const skin = "#ffd27a";
  const armL = o.armL ?? -20;
  const armR = o.armR ?? 20;
  const legSwing = o.walk ?? 0;
  return g(
    // legs
    g(rect(-42, -120, 38, 120, "#33384d", { r: 8 }), `rotate(${legSwing},-23,-120)`) +
      g(rect(4, -120, 38, 120, "#33384d", { r: 8 }), `rotate(${-legSwing},23,-120)`) +
      rect(-50, -18, 46, 22, INK, { r: 8, sw: 0 }) + rect(4, -18, 46, 22, INK, { r: 8, sw: 0 }) +
      // back arm
      g(rect(-82, -238, 34, 110, skin, { r: 10 }), `rotate(${armL},-65,-230)`) +
      // striped shirt
      rect(-56, -245, 112, 130, "#f4f1ea", { r: 12 }) +
      path("M-53,-220 L53,-220 M-53,-190 L53,-190 M-53,-160 L53,-160 M-53,-132 L53,-132", "none", { sw: 13 }) +
      rect(-56, -245, 112, 130, "none", { r: 12 }) +
      // front arm
      g(rect(48, -238, 34, 110, skin, { r: 10 }), `rotate(${armR},65,-230)`) +
      // head
      rect(-48, -340, 96, 96, skin, { r: 22 }) +
      // mask band
      rect(-52, -310, 104, 30, INK, { r: 8, sw: 0 }) +
      ellipse(-20, -295, 13, 11, "#fff", { sw: 0 }) + ellipse(20, -295, 13, 11, "#fff", { sw: 0 }) +
      circle(-16 + (o.look ?? 3), -295, 6, INK, { sw: 0 }) + circle(24 + (o.look ?? 3), -295, 6, INK, { sw: 0 }) +
      // grin
      path(o.mouth ?? "M-22,-266 Q0,-250 24,-268", "none", { sw: 6 }) +
      // beanie
      path("M-52,-334 Q-52,-386 0,-388 Q52,-386 52,-334 Z", "#2c2c3a") +
      rect(-56, -344, 112, 20, "#454560", { r: 8 }) +
      circle(0, -392, 14, "#ff5b5b"),
    o.t
  );
}

function guard(o = {}) {
  const uniform = "#3a5fc4";
  const skin = "#ffc9a0";
  return g(
    rect(-44, -120, 40, 120, "#232a45", { r: 8 }) + rect(4, -120, 40, 120, "#232a45", { r: 8 }) +
      g(rect(-92, -246, 36, 112, uniform, { r: 10 }), `rotate(${o.armL ?? -15},-74,-238)`) +
      rect(-66, -256, 132, 144, uniform, { r: 22 }) +
      ellipse(0, -160, 56, 40, "#4c74dc", { sw: 0 }) +
      rect(-66, -256, 132, 144, "none", { r: 22 }) +
      star(-34, -222, 15, "#ffd23f") +
      rect(-66, -138, 132, 18, "#1c2238", { r: 6, sw: 5 }) +
      g(rect(56, -246, 36, 112, uniform, { r: 10 }), `rotate(${o.armR ?? 15},74,-238)`) +
      rect(-46, -350, 92, 96, skin, { r: 22 }) +
      ellipse(-18, -306, 12, o.eyesWide ? 15 : 9, "#fff", { sw: 4 }) + ellipse(18, -306, 12, o.eyesWide ? 15 : 9, "#fff", { sw: 4 }) +
      circle(-16, -305, 5, INK, { sw: 0 }) + circle(20, -305, 5, INK, { sw: 0 }) +
      ellipse(2, -284, 13, 11, "#f09a80", { sw: 5 }) +
      path("M-26,-268 Q-12,-276 0,-268 Q12,-276 28,-268", "#6b4426", { sw: 5 }) +
      rect(-52, -372, 104, 30, "#1c2850", { r: 10 }) +
      path("M-52,-346 L60,-346 L76,-330 L-52,-330 Z", "#1c2850") +
      star(0, -358, 10, "#ffd23f", { sw: 2 }),
    o.t
  );
}

function bubble(str, color, x, y, size = 110) {
  return text(str, x, y, size, color, { sw: size * 0.16 });
}

function van(o = {}) {
  return g(
    rect(-260, -210, 360, 170, "#ff7a2a", { r: 26 }) +
      path("M100,-210 L170,-210 Q215,-210 230,-150 L240,-110 L240,-40 L100,-40 Z", "#ff7a2a") +
      path("M118,-195 L165,-195 Q196,-195 207,-150 L118,-150 Z", "#9fe2ff", { sw: 6 }) +
      rect(-260, -120, 500, 26, "#fff4e0", { r: 0, sw: 0 }) +
      rect(-260, -210, 360, 170, "none", { r: 26 }) +
      rect(-240, -190, 110, 60, "#9fe2ff", { r: 10, sw: 6 }) +
      text("HEIST CO.", -80, -152, 40, "#fff4e0", { sw: 7 }) +
      rect(-272, -60, 40, 26, "#ffd23f", { r: 6, sw: 5 }) + rect(226, -62, 22, 22, "#fff1a0", { r: 6, sw: 5 }) +
      circle(-170, -40, 42, "#2a2a36", { sw: 8 }) + circle(-170, -40, 16, "#b8bfcc", { sw: 5 }) +
      circle(150, -40, 42, "#2a2a36", { sw: 8 }) + circle(150, -40, 16, "#b8bfcc", { sw: 5 }),
    o.t
  );
}

function pawnShop(x, y, w = 560, h = 420) {
  return g(
    rect(0, -h, w, h, "#c46a4a", { r: 4 }) +
      // bricks
      Array.from({ length: 9 }, (_, i) => path(`M8,${-h + 46 * (i + 1)} L${w - 8},${-h + 46 * (i + 1)}`, "none", { stroke: "#a75638", sw: 4 })).join("") +
      rect(30, -h - 40, w - 60, 90, "#2f9b6e", { r: 12 }) +
      text("PAWN SHOP", w / 2, -h + 30, 62, "#ffe27a", { sw: 9 }) +
      rect(w / 2 - 70, -230, 140, 230, "#5a3624", { r: 8 }) +
      circle(w / 2 + 44, -115, 9, "#ffd23f", { sw: 4 }) +
      rect(40, -250, 150, 130, "#ffe39a", { r: 8 }) + path("M115,-250 L115,-120 M40,-185 L190,-185", "none", { sw: 6 }) +
      rect(w - 190, -250, 150, 130, "#ffe39a", { r: 8 }) + path(`M${w - 115},-250 L${w - 115},-120 M${w - 190},-185 L${w - 40},-185`, "none", { sw: 6 }),
    `translate(${x},${y})`
  );
}

function skyline(width, baseY, seed = 1) {
  let s = seed;
  const rnd = () => ((s = (s * 9301 + 49297) % 233280) / 233280);
  let out = "";
  let x = -40;
  while (x < width + 40) {
    const w = 120 + rnd() * 140;
    const h = 220 + rnd() * 380;
    out += rect(x, baseY - h, w, h + 10, "#2a2155", { r: 4, sw: 0 });
    for (let wy = baseY - h + 30; wy < baseY - 30; wy += 48) {
      for (let wx = x + 18; wx < x + w - 30; wx += 40) {
        if (rnd() > 0.45) out += rect(wx, wy, 20, 26, rnd() > 0.3 ? "#ffd77a" : "#ff9f5a", { r: 3, sw: 0, op: 0.9 });
      }
    }
    x += w + 10 + rnd() * 30;
  }
  return out;
}

function background(width, height, groundY) {
  return (
    rect(0, 0, width, height, "url(#dusk)", { r: 0, sw: 0 }) +
    circle(width * 0.82, height * 0.18, 70, "#fff3c4", { sw: 0 }) +
    Array.from({ length: 26 }, (_, i) => star((i * 397) % width, 40 + ((i * 211) % (height * 0.35)), 6 + (i % 3) * 3, "#fff8d6", { sw: 0 })).join("") +
    skyline(width, groundY - 40, 7) +
    rect(0, groundY - 60, width, height - groundY + 60, "#3c3f52", { r: 0, sw: 0 }) +
    rect(0, groundY - 60, width, 46, "#b9ad9c", { r: 0, sw: 0 }) +
    Array.from({ length: 12 }, (_, i) => rect(i * 180 + 20, groundY + 90, 100, 14, "#ffd23f", { r: 4, sw: 0, op: 0.9 })).join("")
  );
}

function cone(x, y, angleDeg, length, spread, color = "url(#cone)") {
  const a = (angleDeg * Math.PI) / 180;
  const s = (spread * Math.PI) / 360;
  const p1 = [x + Math.cos(a - s) * length, y + Math.sin(a - s) * length];
  const p2 = [x + Math.cos(a + s) * length, y + Math.sin(a + s) * length];
  return path(`M${x},${y} L${p1[0].toFixed(0)},${p1[1].toFixed(0)} Q${(x + Math.cos(a) * length * 1.12).toFixed(0)},${(y + Math.sin(a) * length * 1.12).toFixed(0)} ${p2[0].toFixed(0)},${p2[1].toFixed(0)} Z`, color, { stroke: "#ffe14d", sw: 5, op: 0.95 });
}

function logo(x, y, size, rot = -4) {
  return g(
    text("CITY OF", 0, -size * 0.92, size * 0.55, "#ffffff", { sw: size * 0.1, filter: "url(#shadow)" }) +
      text("THIEVES", 0, 0, size, "url(#logo)", { sw: size * 0.13, filter: "url(#shadow)" }),
    `translate(${x},${y}) rotate(${rot})`
  );
}

function banner(str, x, y, size, color = "#ffffff", rot = -3) {
  return text(str, x, y, size, color, { t: `rotate(${rot},${x},${y})`, filter: "url(#shadow)" });
}
// Smaller explanation line: rounded font, readable on a phone
function sub(str, x, y, size, color = "#ffffff", rot = -2) {
  return text(str, x, y, size, color, { font: "Fredoka", weight: 700, sw: size * 0.2, t: `rotate(${rot},${x},${y})`, filter: "url(#shadow)" });
}
// The hook: the loot tower rises from the thief's back
function thiefWithStack(x, y, scale, items, lean, o = {}) {
  return g(
    g(stack(items, lean, o.stackScale ?? 0.85), `translate(${o.dx ?? 14},-232)`) +
      thief({ armL: -168, armR: 168, look: 4, ...o }),
    `translate(${x},${y}) scale(${scale})`
  );
}
function topGuard(x, y) {
  return rect(x - 26, y - 26, 52, 52, "#3a5fc4", { r: 12 }) + rect(x - 20, y - 20, 40, 18, "#1c2850", { r: 6, sw: 4 }) + star(x, y + 8, 9, "#ffd23f", { sw: 2 });
}

function svg(width, height, body) {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">${DEFS}${body}<rect width="${width}" height="${height}" fill="url(#vignette)"/></svg>`;
}

// ---------- Scenes ----------
const SCENES = {
  // Square icon: the thief and a ridiculous tower of loot, Golden Toilet on top
  icon: () => {
    const S = 1024;
    return svg(
      S, S,
      rect(0, 0, S, S, "url(#dusk)", { r: 0, sw: 0 }) +
        circle(800, 190, 90, "#fff3c4", { sw: 0 }) +
        skyline(S, 860, 3) +
        rect(0, 820, S, 220, "#3c3f52", { r: 0, sw: 0 }) +
        thiefWithStack(430, 1000, 1.38, ["safe", "tv", "toaster", "toilet"], 3.4, { look: 5, stackScale: 0.8 })
    );
  },

  // 1) Hero: sneaking out with the loot, Gary looking the wrong way
  hero: () => {
    const Wd = 1920, H = 1080, ground = 900;
    return svg(
      Wd, H,
      background(Wd, H, ground) +
        pawnShop(60, ground - 40, 600, 430) +
        cone(560, ground - 80, 188, 470, 34) +
        guard({ t: `translate(600,${ground + 20}) scale(0.95)`, armR: 30 }) +
        text("?", 600, ground - 380, 110, "#ffe14d") +
        thiefWithStack(1000, ground + 40, 1.0, ["safe", "tv", "pig", "toilet"], 2.6, { walk: 14 }) +
        van({ t: `translate(1590,${ground + 30}) scale(0.95)` }) +
        logo(1500, 330, 175, -4)
    );
  },

  // 2) The stack
  stack: () => {
    const Wd = 1920, H = 1080, ground = 960;
    return svg(
      Wd, H,
      background(Wd, H, ground) +
        thiefWithStack(1180, ground + 30, 0.95, ["safe", "jukebox", "tv", "pig", "painting", "trophy", "toilet"], 3.2, {
          mouth: "M-20,-262 Q0,-276 22,-262",
          look: 0,
          stackScale: 0.8,
        }) +
        banner("STACK IT", 520, 360, 170, "url(#logo)", -6) +
        banner("SKY HIGH!", 540, 530, 170, "url(#logo)", -6) +
        sub("More loot = more cash...", 540, 660, 64, "#ffffff", -4) +
        sub("but slower & easier to spot!", 560, 740, 64, "#ffd0c0", -4) +
        text("$$$", 1640, 330, 140, "#7dff8a", { t: "rotate(10,1640,330)" }) +
        star(1560, 520, 40, "#fff3a0") + star(1780, 200, 30, "#fff3a0")
    );
  },

  // 3) Throw: guards always save the loot first
  throw: () => {
    const Wd = 1920, H = 1080, ground = 930;
    return svg(
      Wd, H,
      rect(0, 0, Wd, H, "#e9d2a6", { r: 0, sw: 0 }) +
        rect(0, 0, Wd, 420, "#f3e4c4", { r: 0, sw: 0 }) +
        rect(0, 420, Wd, 18, "#a9845a", { r: 0, sw: 0 }) +
        Array.from({ length: 11 }, (_, i) => rect(i * 190, 438, 8, H, "#d1b98c", { r: 0, sw: 0 })).join("") +
        rect(120, 200, 300, 240, "#9b6b3f", { r: 6 }) + rect(140, 220, 260, 60, "#7d5532", { r: 4, sw: 4 }) + rect(140, 300, 260, 60, "#7d5532", { r: 4, sw: 4 }) +
        rect(1500, 190, 300, 250, "#9b6b3f", { r: 6 }) + rect(1520, 210, 260, 64, "#7d5532", { r: 4, sw: 4 }) + rect(1520, 290, 260, 64, "#7d5532", { r: 4, sw: 4 }) +
        cone(1290, ground - 300, 168, 420, 40) +
        g(g(stack(["tv", "pig"], 2, 0.8), "translate(14,-232)") + thief({ armL: -168, armR: -125, look: 8, walk: 18 }), `translate(420,${ground + 20}) scale(1.05)`) +
        path("M560,560 Q820,300 1040,560", "none", { stroke: "#ffffff", sw: 10, op: 0.8 }) +
        g(LOOT.toaster().svg, "translate(1060,600) rotate(24)") +
        guard({ t: `translate(1330,${ground + 10}) scale(1.05) rotate(-8)`, armL: -150, armR: -130, eyesWide: true }) +
        bubble("!?", "#7fd4ff", 1330, 400, 140) +
        banner("THROW IT!", 960, 170, 150, "url(#logo)", -3) +
        sub("Guards ALWAYS save the loot first", 960, 280, 64, "#ffffff", -2)
    );
  },

  // 4) Load the van and drive
  van: () => {
    const Wd = 1920, H = 1080, ground = 930;
    return svg(
      Wd, H,
      background(Wd, H, ground) +
        rect(0, 0, Wd, 22, "#ff3b3b", { r: 0, sw: 0 }) + rect(Wd / 2, 0, Wd / 2, 22, "#3b6bff", { r: 0, sw: 0 }) +
        van({ t: `translate(1180,${ground + 40}) scale(1.35)` }) +
        g(LOOT.tv().svg, "translate(820,600) rotate(-14) scale(0.8)") +
        g(LOOT.pig().svg, "translate(980,470) rotate(10) scale(0.75)") +
        g(LOOT.toilet().svg, "translate(1150,420) rotate(-8) scale(0.7)") +
        thiefWithStack(470, ground + 30, 1.05, ["safe", "trophy"], 2, { walk: 10, look: 8 }) +
        text("+$1,240", 1420, 210, 150, "#7dff8a", { t: "rotate(-5,1420,210)", filter: "url(#shadow)" }) +
        banner("LOAD THE VAN...", 520, 200, 110, "#ffffff", -4) +
        banner("DRIVE!", 560, 340, 160, "url(#logo)", -4)
    );
  },

  // 5) Top-down, like the heist camera: sneak past the vision cones
  sneak: () => {
    const Wd = 1920, H = 1080;
    const ox = 110, oy = 90, sc = 14.5; // bank 72 x 56 studs, z up the screen
    const P = (x, z) => [ox + x * sc, oy + (56 - z) * sc];
    const room = (x1, z1, x2, z2, fill, label) => {
      const [ax, ay] = P(x1, z2);
      const w = (x2 - x1) * sc, h = (z2 - z1) * sc;
      return rect(ax, ay, w, h, fill, { r: 0, sw: 0 }) + (label ? text(label, ax + w / 2, ay + h / 2 + 18, 46, "#ffffff", { sw: 7, op: 0.7 }) : "");
    };
    const wall = (x1, z1, x2, z2) => {
      const [ax, ay] = P(x1, z1), [bx, by] = P(x2, z2);
      return path(`M${ax},${ay} L${bx},${by}`, "none", { stroke: INK, sw: 26 }) + path(`M${ax},${ay} L${bx},${by}`, "none", { stroke: "#fbf3e2", sw: 16 });
    };
    const lootDot = (x, z, c, r = 18) => { const [a, b] = P(x, z); return rect(a - r, b - r, r * 2, r * 2, c, { r: 6, sw: 5 }); };
    let walls = "";
    walls += wall(0, 0, 19, 0) + wall(25, 0, 72, 0) + wall(0, 56, 72, 56) + wall(0, 0, 0, 41) + wall(0, 47, 0, 56) + wall(72, 0, 72, 6) + wall(72, 10, 72, 56);
    for (const z of [24, 32]) walls += wall(0, z, 19, z) + wall(25, z, 55, z) + wall(61, z, 72, z);
    walls += wall(44, 0, 44, 24) + wall(44, 32, 44, 56);
    const [gx, gy] = P(32, 10);
    const [tx, ty] = P(12, 10);
    const [vx, vy] = P(22, -5);
    return svg(
      Wd, H,
      rect(0, 0, Wd, H, "#5b8f52", { r: 0, sw: 0 }) +
        rect(0, oy + 60 * sc, Wd, H, "#3c3f52", { r: 0, sw: 0 }) +
        room(0, 0, 44, 24, "#d9bd8e", "SHOP") + room(44, 0, 72, 24, "#a9c3dc", "OFFICE") + room(0, 24, 72, 32, "#bdb3a6") +
        room(0, 32, 44, 56, "#b89b78", "STORAGE") + room(44, 32, 72, 56, "#8d93a6", "VAULT") +
        cone(gx, gy, 205, 22 * sc, 70) +
        walls +
        lootDot(6, 36, "#9aa3b4", 24) + lootDot(14, 50, "#e0384f", 24) + lootDot(30, 44, "#ff9a3a") + lootDot(58, 50, "#ffcf3a", 28) + lootDot(66, 40, "#ffcf3a") +
        lootDot(38, 4, "#6fd3ff") + lootDot(40, 19, "#d6dde8") + lootDot(52, 6, "#ff6fb5") + lootDot(6, 8, "#ffd27a") +
        topGuard(gx, gy) + text("?", gx + 10, gy - 44, 80, "#ffe14d") +
        rect(tx - 30, ty - 24, 60, 48, "#f4f1ea", { r: 12 }) + rect(tx - 24, ty - 70, 48, 48, "#b9773d", { r: 8 }) + rect(tx - 20, ty - 108, 40, 40, "#ffcf3a", { r: 8 }) +
        rect(vx - 70, vy - 40, 140, 80, "#ff7a2a", { r: 20 }) + rect(vx - 50, vy - 28, 40, 56, "#9fe2ff", { r: 8, sw: 5 }) +
        banner("SNEAK PAST", 1530, 380, 120, "url(#logo)", -5) +
        banner("THE GUARDS", 1530, 520, 120, "url(#logo)", -5) +
        sub("Stay out of the yellow!", 1530, 640, 58, "#ffffff", -3) +
        sub("Walls block their view", 1530, 720, 58, "#ffffff", -3)
    );
  },
};

if (typeof module !== "undefined") module.exports = { SCENES };
