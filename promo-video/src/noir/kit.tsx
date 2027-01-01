import type React from "react";
import { loadFont } from "@remotion/google-fonts/PlayfairDisplay";
import { AbsoluteFill, Easing, Img, interpolate, random, staticFile, useCurrentFrame } from "remotion";

const opts = { weights: ["900"] as "900"[], subsets: ["latin"] as "latin"[] };
export const { fontFamily: SERIF } = loadFont("normal", opts);
loadFont("italic", opts);

export const BEAT = 15;
export const C = { night: "#05080a", ink: "#0b0907", teal: "#0f3b3b", tealHi: "#1e6a66", gold: "#d9b366", goldHi: "#f8e8b0", cream: "#f8eed6", paper: "#e7d6b1", claret: "#a3162a", red: "#d8202f" };
export const art = (n: string) => staticFile(`noir/${n}`);

/** Art moves "on twos" (15 fps) like hand-made comic animation, the camera stays at 30. */
export const useTwos = () => Math.floor(useCurrentFrame() / 2) * 2;
/** 0→1 with overshoot, starting at beat `b` of the scene. */
export const pop = (f: number, b: number, d = 8) =>
  interpolate(f, [b * BEAT, b * BEAT + d], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.out(Easing.back(2.2)) });
export const ease = (f: number, a: number, b: number, from = 0, to = 1, e = Easing.bezier(0.16, 1, 0.3, 1)) =>
  interpolate(f, [a * BEAT, b * BEAT], [from, to], { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: e });
/** Camera punch: 1 at the hit, fading fast. */
export const punch = (f: number, b: number, k = 0.35) => (f < b * BEAT ? 0 : Math.exp(-(f - b * BEAT) * k));

export const Shake: React.FC<React.PropsWithChildren<{ amount: number; zoom?: number }>> = ({ amount, zoom = 1, children }) => {
  const f = useCurrentFrame();
  return (
    <AbsoluteFill style={{ transform: `translate(${(random(`x${f}`) - 0.5) * amount}px, ${(random(`y${f}`) - 0.5) * amount}px) scale(${zoom})` }}>{children}</AbsoluteFill>
  );
};

/** A picture placed so that its point (cx, cy) sits at (x, y) of the parent, `s` = screen px per picture px. */
export const Pic: React.FC<{ src: string; iw: number; ih: number; cx: number; cy: number; x: number; y: number; s: number; rot?: number; flip?: boolean; tint?: string; style?: React.CSSProperties }> = ({ src, iw, ih, cx, cy, x, y, s, rot = 0, flip, tint, style }) => {
  const box: React.CSSProperties = { position: "absolute", left: x - cx * s, top: y - cy * s, width: iw * s, height: ih * s, maxWidth: "none", transformOrigin: `${cx * s}px ${cy * s}px`, transform: `rotate(${rot}deg) scaleX(${flip ? -1 : 1})`, ...style };
  const url = `url(${art(src)})`;
  return tint ? <div style={{ ...box, background: tint, WebkitMaskImage: url, maskImage: url, WebkitMaskSize: "100% 100%", maskSize: "100% 100%" }} /> : <Img src={art(src)} style={box} />;
};
/** Cut-out with misprinted colour plates behind it. */
export const Plates: React.FC<React.ComponentProps<typeof Pic> & { off: number; a?: string; b?: string }> = ({ off, a = C.red, b = C.tealHi, ...p }) => (
  <>
    <Pic {...p} x={p.x - off} y={p.y + off * 0.35} tint={a} />
    <Pic {...p} x={p.x + off} y={p.y - off * 0.25} tint={b} />
    <Pic {...p} />
  </>
);

export const Dots: React.FC<{ size?: number; color?: string; angle?: number; mask?: string; opacity?: number; blend?: React.CSSProperties["mixBlendMode"] }> = ({ size = 18, color = C.ink, angle = 25, mask = "linear-gradient(to top, black, transparent 60%)", opacity = 0.55, blend = "multiply" }) => (
  <AbsoluteFill style={{ WebkitMaskImage: mask, maskImage: mask, opacity, mixBlendMode: blend }}>
    <div style={{ position: "absolute", inset: -700, transform: `rotate(${angle}deg)`, backgroundImage: `radial-gradient(circle, ${color} 34%, transparent 38%)`, backgroundSize: `${size}px ${size}px` }} />
  </AbsoluteFill>
);
export const Rays: React.FC<{ a: string; b: string; x?: number; y?: number; rot?: number; n?: number }> = ({ a, b, x = 540, y = 960, rot = 0, n = 18 }) => (
  <AbsoluteFill style={{ background: `repeating-conic-gradient(from ${rot}deg at ${x}px ${y}px, ${a} 0deg ${180 / n}deg, ${b} ${180 / n}deg ${360 / n}deg)` }} />
);
export const SpeedLines: React.FC<{ seed: string; n?: number; color?: string; x?: number; y?: number; r?: number; opacity?: number }> = ({ seed, n = 46, color = C.ink, x = 540, y = 900, r = 520, opacity = 1 }) => (
  <svg width={1080} height={1920} style={{ position: "absolute", inset: 0, opacity }}>
    {Array.from({ length: n }, (_, i) => {
      const a = ((i + random(`${seed}a${i}`)) / n) * Math.PI * 2, w = 0.006 + random(`${seed}w${i}`) * 0.022, q = r * (0.9 + random(`${seed}r${i}`) * 0.6);
      const p = (an: number, d: number) => `${x + Math.cos(an) * d},${y + Math.sin(an) * d}`;
      return <polygon key={i} points={`${p(a, q)} ${p(a - w, 2400)} ${p(a + w, 2400)}`} fill={color} />;
    })}
  </svg>
);

/** Panel with an inked border cut by a polygon. */
export const Panel: React.FC<React.PropsWithChildren<{ pts: [number, number][]; bg?: string; style?: React.CSSProperties; line?: string }>> = ({ pts, bg = C.night, children, style, line = C.cream }) => (
  <AbsoluteFill style={style}>
    <AbsoluteFill style={{ clipPath: `polygon(${pts.map(([x, y]) => `${x}px ${y}px`).join(",")})`, background: bg }}>{children}</AbsoluteFill>
    <svg width={1080} height={1920} style={{ position: "absolute", inset: 0, overflow: "visible" }}>
      <polygon points={pts.map((p) => p.join(",")).join(" ")} fill="none" stroke={C.ink} strokeWidth={26} strokeLinejoin="round" />
      <polygon points={pts.map((p) => p.join(",")).join(" ")} fill="none" stroke={line} strokeWidth={9} strokeLinejoin="round" />
    </svg>
  </AbsoluteFill>
);

export const Word: React.FC<{ children: React.ReactNode; y: number; x?: number; size: number; color?: string; rot?: number; p?: number; italic?: boolean; shadow?: string; stroke?: number; style?: React.CSSProperties }> = ({ children, y, x = 540, size, color = C.cream, rot = 0, p = 1, italic, shadow = C.ink, stroke = 0.09, style }) => (
  <div style={{ position: "absolute", left: x, top: y, whiteSpace: "nowrap", transform: `translate(-50%,-50%) rotate(${rot}deg) scale(${p <= 0 ? 0 : 1.7 - 0.7 * p})`, opacity: p <= 0 ? 0 : Math.min(1, p * 2), fontFamily: SERIF, fontWeight: 900, fontStyle: italic ? "italic" : "normal", fontSize: size, fontVariantNumeric: "lining-nums", lineHeight: 1, letterSpacing: -size * 0.012, color, WebkitTextStroke: `${size * stroke}px ${shadow}`, paintOrder: "stroke fill", textShadow: `${size * 0.05}px ${size * 0.065}px 0 ${shadow}`, ...style }}>{children}</div>
);

export const Balloon: React.FC<{ x: number; y: number; w: number; h: number; tail: [number, number]; text: string; size: number; p: number; rot?: number }> = ({ x, y, w, h, tail, text, size, p, rot = -3 }) => {
  const a = Math.atan2(tail[1] - y, tail[0] - x), px = -Math.sin(a) * 42, py = Math.cos(a) * 42;
  const shape = (d: number) => (
    <>
      <ellipse cx={x + d} cy={y + d} rx={w / 2} ry={h / 2} />
      <polygon points={`${x + px + d},${y + py + d} ${tail[0] + d},${tail[1] + d} ${x - px + d},${y - py + d}`} />
    </>
  );
  return (
    <AbsoluteFill style={{ transformOrigin: `${tail[0]}px ${tail[1]}px`, transform: `scale(${Math.max(0, p)}) rotate(${rot}deg)` }}>
      <svg width={1080} height={1920} style={{ position: "absolute", overflow: "visible" }}>
        <g fill={C.ink} stroke={C.ink} strokeWidth={20} strokeLinejoin="round">{shape(14)}{shape(0)}</g>
        <g fill={C.cream}>{shape(0)}</g>
      </svg>
      <div style={{ position: "absolute", left: x, top: y, transform: "translate(-50%,-54%)", fontFamily: SERIF, fontWeight: 900, fontStyle: "italic", fontSize: size, color: C.ink, whiteSpace: "nowrap" }}>{text}</div>
    </AbsoluteFill>
  );
};

/** One playing card, `turn` 0 = back, 1 = face. */
export const Card: React.FC<{ x: number; y: number; w: number; rot?: number; turn?: number; back?: string; rank?: string; suit?: "club" | "heart" | "spade" | "diamond"; glow?: string; dim?: number; lift?: number }> = ({ x, y, w, rot = 0, turn = 0, back = "casino.png", rank = "4", suit = "club", glow, dim = 0, lift = 0 }) => {
  const h = w * 1.4, a = turn * 180, face = a > 90, col = suit === "heart" || suit === "diamond" ? "#a82a22" : "#17120d";
  const Suit = ({ s, style }: { s: number; style?: React.CSSProperties }) => <div style={{ width: s, height: s, background: col, WebkitMask: `url(${staticFile(`assets/${suit}.svg`)}) center/contain no-repeat`, ...style }} />;
  const corner = <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: w * 0.01, fontFamily: SERIF, fontWeight: 900, fontSize: w * 0.25, lineHeight: 1, color: col, fontVariantNumeric: "lining-nums" }}>{rank}<Suit s={w * 0.15} /></div>;
  return (
    <div style={{ position: "absolute", left: x - w / 2, top: y - h / 2 - lift, width: w, height: h, transform: `rotate(${rot}deg) perspective(${w * 5}px) rotateY(${face ? a - 180 : a}deg)`, filter: `drop-shadow(${w * 0.03}px ${w * 0.05 + lift * 0.5}px ${w * 0.03 + lift * 0.25}px rgba(0,0,0,.7)) brightness(${1 - dim})` }}>
      {face ? (
        <div style={{ position: "absolute", inset: 0, borderRadius: w * 0.093, background: "radial-gradient(circle at 45% 40%, #f6e6c2, #e3c894 80%, #cda968)", border: `${w * 0.012}px solid #8b6a35`, boxShadow: glow ? `0 0 ${w * 0.25}px ${w * 0.04}px ${glow}` : undefined }}>
          <div style={{ position: "absolute", left: w * 0.06, top: w * 0.05 }}>{corner}</div>
          <div style={{ position: "absolute", right: w * 0.06, bottom: w * 0.05, transform: "rotate(180deg)" }}>{corner}</div>
          <Suit s={w * 0.5} style={{ position: "absolute", left: w * 0.24, top: h * 0.33 }} />
        </div>
      ) : (
        <Img src={art(back)} style={{ width: "100%", height: "100%", borderRadius: w * 0.09, boxShadow: glow ? `0 0 ${w * 0.25}px ${w * 0.04}px ${glow}` : undefined }} />
      )}
    </div>
  );
};

export const Burst: React.FC<{ x: number; y: number; r: number; color: string; seed: string; n?: number; stroke?: string; p?: number }> = ({ x, y, r, color, seed, n = 15, stroke = C.ink, p = 1 }) => {
  const pts = Array.from({ length: n * 2 }, (_, i) => { const a = (i / (n * 2)) * Math.PI * 2, d = r * p * (i % 2 ? 0.62 + random(`${seed}i${i}`) * 0.1 : 0.86 + random(`${seed}o${i}`) * 0.3); return `${x + Math.cos(a) * d * 1.05},${y + Math.sin(a) * d * 0.8}`; }).join(" ");
  return <svg width={1080} height={1920} style={{ position: "absolute", inset: 0, overflow: "visible" }}><polygon points={pts} transform="translate(16,20)" fill={C.ink} /><polygon points={pts} fill={color} stroke={stroke} strokeWidth={14} strokeLinejoin="round" /></svg>;
};

/** Paper grain and vignette over everything. */
export const Finish: React.FC = () => {
  const k = Math.floor(useCurrentFrame() / 3);
  return (
    <AbsoluteFill style={{ pointerEvents: "none" }}>
      <AbsoluteFill style={{ background: "radial-gradient(ellipse at 50% 46%, transparent 55%, rgba(0,0,0,.5))" }} />
      <svg width={1080} height={1920} style={{ position: "absolute", opacity: 0.16, mixBlendMode: "overlay" }}><filter id={`g${k % 4}`}><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="2" seed={k % 4} /><feColorMatrix type="saturate" values="0" /></filter><rect width="1080" height="1920" filter={`url(#g${k % 4})`} /></svg>
    </AbsoluteFill>
  );
};
