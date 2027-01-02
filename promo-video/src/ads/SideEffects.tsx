import type React from "react";
import { loadFont } from "@remotion/google-fonts/Poppins";
import { AbsoluteFill, Audio, Easing, Img, interpolate, Sequence, staticFile, useCurrentFrame } from "remotion";
import { Full, Phone } from "../gameplay/GameplayReel";

/**
 * «Do you suffer from honesty?»: the game sold like a pill — pastel calm, a serious voice, side effects at full speed.
 * 30 fps; the joke lives in how polite everything stays. Music: tools/side_effects_score.py (same seconds).
 */
const { fontFamily: FONT } = loadFont("normal", { weights: ["500", "700", "800"], subsets: ["latin"] });
const S = (sec: number) => Math.round(sec * 30);
export const SIDE_FRAMES = S(30);
const C = { ink: "#15324a", soft: "#4f7189", mint: "#1f9d8f", red: "#e23d4d", white: "#ffffff", gold: "#f0b43c" };
const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
const SOFT = Easing.bezier(0.22, 1, 0.36, 1);
const rise = (f: number, sec: number, d = 0.6) => interpolate(f, [S(sec), S(sec + d)], [0, 1], { ...clamp, easing: SOFT });

/** Out-of-focus morning in a clinic that does not exist. */
const Calm: React.FC<{ a?: string; b?: string; sad?: boolean }> = ({ a = "#dff3fb", b = "#bfe6e0", sad }) => {
  const f = useCurrentFrame();
  return (
    <AbsoluteFill style={{ background: sad ? "linear-gradient(#c9d2d8, #9eacb5)" : `linear-gradient(${a}, ${b})`, overflow: "hidden" }}>
      {[...Array(9)].map((_, i) => (
        <div key={i} style={{ position: "absolute", left: ((i * 397) % 1150) - 150 + Math.sin(f / 50 + i) * 26, top: ((i * 613) % 1900) - 100 + Math.cos(f / 60 + i * 2) * 30, width: 180 + (i % 4) * 90, height: 180 + (i % 4) * 90, borderRadius: "50%", background: sad ? "rgba(255,255,255,.12)" : "rgba(255,255,255,.42)", filter: "blur(8px)" }} />
      ))}
    </AbsoluteFill>
  );
};

const Say: React.FC<{ at: number; y: number; size: number; color?: string; weight?: 500 | 700 | 800; out?: number; children: React.ReactNode }> = ({ at, y, size, color = C.ink, weight = 800, out = 99, children }) => {
  const f = useCurrentFrame(), p = at <= 0 ? 1 : rise(f, at);
  if (f >= S(out)) return null;
  return <div style={{ position: "absolute", left: 60, right: 60, top: y, textAlign: "center", fontFamily: FONT, fontWeight: weight, fontSize: size, lineHeight: 1.08, letterSpacing: -size * 0.02, color, opacity: p, transform: `translateY(${(1 - p) * 46}px)` }}>{children}</div>;
};
/** The line every such ad has at the bottom. */
const Small: React.FC<{ children: string; color?: string }> = ({ children, color = C.soft }) => <div style={{ position: "absolute", left: 90, right: 90, top: 1560, textAlign: "center", fontFamily: FONT, fontWeight: 500, fontSize: 36, color }}>{children}</div>;
const Pill: React.FC<{ at: number; y: number; bg?: string; children: string; size?: number }> = ({ at, y, bg = C.mint, children, size = 50 }) => {
  const p = rise(useCurrentFrame(), at);
  return <div style={{ position: "absolute", left: 0, right: 0, top: y, display: "flex", justifyContent: "center", opacity: p, transform: `scale(${0.8 + 0.2 * p})` }}><div style={{ fontFamily: FONT, fontWeight: 800, fontSize: size, color: C.white, background: bg, borderRadius: 99, padding: `${size * 0.32}px ${size * 0.9}px`, whiteSpace: "nowrap" }}>{children}</div></div>;
};

const Person: React.FC<{ src: string; x?: number; w?: number; bottom?: number; filter?: string; flip?: boolean; children?: React.ReactNode }> = ({ src, x = 540, w = 1000, bottom = 0, filter, flip, children }) => {
  const f = useCurrentFrame();
  return (
    <div style={{ position: "absolute", left: x - w / 2, bottom, width: w, height: w * 1.25, filter: `${filter ?? ""} drop-shadow(0 20px 50px rgba(20,50,70,.35))`, transform: `scale(${1 + f * 0.0005}) scaleX(${flip ? -1 : 1})`, transformOrigin: "50% 100%" }}>
      <Img src={staticFile(`noir/${src}.webp`)} style={{ width: "100%" }} />
      {children}
    </div>
  );
};
const Bubble: React.FC<{ at: number; x: number; y: number; w: number; tail: number; children: string }> = ({ at, x, y, w, tail, children }) => {
  const p = interpolate(useCurrentFrame(), [S(at), S(at) + 9], [0, 1], { ...clamp, easing: Easing.out(Easing.back(1.8)) });
  return (
    <div style={{ position: "absolute", left: x, top: y, width: w, transform: `scale(${p})`, transformOrigin: `${tail}px 120%`, filter: "drop-shadow(0 12px 24px rgba(20,50,70,.28))" }}>
      <div style={{ background: C.white, borderRadius: 46, padding: "30px 40px", fontFamily: FONT, fontWeight: 800, fontSize: 64, lineHeight: 1.1, color: C.ink, textAlign: "center" }}>{children}</div>
      <div style={{ position: "absolute", left: tail - 28, bottom: -44, borderLeft: "28px solid transparent", borderRight: "28px solid transparent", borderTop: `48px solid ${C.white}` }} />
    </div>
  );
};

// ------------------------------------------------------------------ scenes (seconds are local)

/** Drawn over fedora.webp, in its pixels. */
const Shades = () => (
  <svg viewBox="0 0 1122 1402" style={{ position: "absolute", inset: 0 }}><g transform="rotate(5 700 500)"><path d="M560 455 L690 452 Q694 540 628 540 Q566 536 560 455Z M716 452 L812 454 Q812 532 762 536 Q716 532 716 452Z" fill="#0d1016" /><path d="M470 462 L812 452" stroke="#0d1016" strokeWidth="16" /><path d="M585 515 L630 468 M740 512 L772 470" stroke="#fff" strokeWidth="10" opacity=".8" /></g></svg>
);
const SAD = "grayscale(.85) brightness(.95)";
const Ask = () => (
  <><Calm sad /><Person src="fedora" filter={SAD} w={960} />
    <Say at={0} y={230} size={92} weight={700}>Do you suffer from</Say><Say at={0.5} y={335} size={176} color={C.red}>honesty?</Say></>
);
const Frank = () => {
  const f = useCurrentFrame(), k = interpolate(f, [S(1.9), S(1.9) + 5], [0, 1], clamp);
  return (
    <><Calm sad /><Person src="fedora" filter={SAD} w={960} />
      <Say at={0} y={230} size={80} weight={700}>This is Frank.</Say><Say at={0.5} y={345} size={70} weight={700}>He told his boss the truth.</Say>
      {k > 0 && <div style={{ position: "absolute", left: 540, top: 720, transform: `translate(-50%,-50%) rotate(-9deg) scale(${2.2 - 1.2 * k})`, opacity: k, fontFamily: FONT, fontWeight: 800, fontSize: 210, color: C.red, border: `18px solid ${C.red}`, borderRadius: 34, padding: "0 50px", lineHeight: 1.2, background: "rgba(255,255,255,.82)" }}>ONCE.</div>}</>
  );
};

/** A box of pills, only it is a deck. */
const Product = () => {
  const f = useCurrentFrame(), p = rise(f, 0, 0.9), sway = Math.sin(f / 22) * 9;
  return (
    <><Calm /><div style={{ position: "absolute", left: 540 - 620, top: 900 - 620, width: 1240, height: 1240, borderRadius: "50%", background: "radial-gradient(#fff, rgba(255,255,255,0) 68%)" }} />
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, height: 760, perspective: 1600, transform: `translateY(${(1 - p) * 500}px)` }}>
        {[-1, 0, 1].map((i) => <Img key={i} src={staticFile("noir/casino.png")} style={{ position: "absolute", left: 540 - 130, top: -120 * rise(f, 0.9) + Math.abs(i) * 26, width: 260, borderRadius: 24, transform: `rotate(${i * 13}deg)` }} />)}
        <div style={{ position: "absolute", left: 250, top: 90, width: 580, height: 640, transformStyle: "preserve-3d", transform: `rotateY(${-16 + sway}deg)` }}>
          <div style={{ position: "absolute", left: 575, top: 0, width: 150, height: 640, background: "#c9dfe4", transformOrigin: "0 50%", transform: "rotateY(90deg)", borderRadius: 6 }} />
          <div style={{ position: "absolute", inset: 0, background: C.white, borderRadius: 14, boxShadow: "0 50px 90px rgba(20,60,80,.3)", overflow: "hidden", fontFamily: FONT, color: C.ink }}>
            <div style={{ height: 150, background: C.mint, color: C.white, fontWeight: 700, fontSize: 37, whiteSpace: "nowrap", padding: "48px 40px" }}>for the chronically honest</div>
            <Img src={staticFile("noir/logo_fan.svg")} style={{ position: "absolute", right: 40, top: 180, width: 190 }} />
            <div style={{ position: "absolute", left: 42, top: 340, fontWeight: 800, fontSize: 88, letterSpacing: -3 }}>BluffCards</div>
            <div style={{ position: "absolute", left: 44, top: 458, fontWeight: 500, fontSize: 38, color: C.soft }}>52 cards · zero remorse</div>
            <div style={{ position: "absolute", left: 0, right: 0, bottom: 0, height: 74, background: `repeating-linear-gradient(115deg, ${C.red} 0 40px, #f15a67 40px 80px)` }} />
          </div>
        </div>
      </div>
      <Say at={0} y={230} size={80} weight={700}>Ask your friends about</Say><Say at={0.5} y={325} size={150} color={C.mint}>BluffCards</Say><Small>Not a medicine. Not even slightly.</Small></>
  );
};

const HowTo = () => {
  const f = useCurrentFrame(), t = f / 30;
  return (
    <><Calm /><Phone take="lie" src={[[0, 60], [2.6, 138], [3.2, 183], [6, 262], [6.05, 420], [9, 500]]} y={1290} s={0.66} ry={interpolate(t, [0, 4.2], [-16, 12])} rx={4} glow="#1f9d8f" />
      <Say at={0} y={220} size={82} out={2.1}>Take 3 cards.<br />Say they are kings.</Say><Say at={2.1} y={220} size={82}>Your friends may<br />check only <span style={{ color: C.red }}>one</span>.</Say></>
  );
};

const Better = () => (
  <><Calm a="#fff3d6" b="#ffd9a8" /><Person src="masha" x={800} w={760} /><Person src="fedora" x={290} w={800}>
    <Shades />
  </Person>
    <Say at={0} y={215} size={84}>Frank, one week later:</Say><Bubble at={0.7} x={60} y={430} w={620} tail={300}>I love your haircut, boss.</Bubble><Pill at={2} y={1480} bg={C.red}>He does not.</Pill></>
);

const EFFECTS = ["calling everything “three kings”", "not trusting your own grandma", "tomato to the face", "shouting BLUFF! at weddings", "a suspiciously calm face", "friends asking for a rematch"];
const Effects = () => {
  const f = useCurrentFrame();
  return (
    <><Full take="throws" src={[[0, 54], [13.2, 330]]} cam={[[0, 540, 820, 1.02], [13, 540, 800, 1.12]]} />
      <AbsoluteFill style={{ background: "linear-gradient(transparent 36%, rgba(235,248,250,.97) 47%)" }} />
      <div style={{ position: "absolute", left: 70, right: 70, top: 905, fontFamily: FONT, color: C.ink }}>
        <div style={{ fontWeight: 800, fontSize: 66, letterSpacing: -2, marginBottom: 16, color: C.red }}>Side effects may include:</div>
        {EFFECTS.map((e, i) => { const p = rise(f, 0.5 + i * 0.8, 0.25); return <div key={e} style={{ fontWeight: 700, fontSize: 51, lineHeight: 1.42, whiteSpace: "nowrap", letterSpacing: -1.5, opacity: p, transform: `translateX(${(1 - p) * 160}px)` }}><span style={{ color: C.mint }}>+ </span>{e}</div>; })}
      </div></>
  );
};

const Kitten = () => {
  const f = useCurrentFrame();
  return (
    <><Calm a="#ffe3ea" b="#ffc4d2" /><Img src={staticFile("assets/kitten.png")} style={{ position: "absolute", left: 40, bottom: 0, width: 1080, transform: `translateX(${Math.sin(f * 1.9) * 5}px)` }} />
      <Say at={0} y={230} size={92}>Do not use<br />if you are a <span style={{ color: C.red }}>kitten</span>.</Say><Say at={0.8} y={470} size={54} weight={500} color="#a14a62">They cannot handle it.</Say></>
  );
};

const End = () => {
  const f = useCurrentFrame(), p = rise(f, 0), beat = 1 + 0.03 * Math.max(0, Math.sin((f / 15) * Math.PI));
  return (
    <><Calm /><Img src={staticFile("noir/logo_fan.svg")} style={{ position: "absolute", left: 540 - 190, top: 240, width: 380, transform: `scale(${p})` }} />
      <Say at={0} y={590} size={170}>BluffCards</Say><Say at={0.6} y={800} size={94} color={C.mint}>Lie responsibly.</Say>
      <div style={{ transform: `scale(${beat})`, position: "absolute", inset: 0, transformOrigin: "540px 1060px" }}><Pill at={1.2} y={1000} size={62} bg={C.red}>Play free in your browser</Pill></div>
      <Say at={1.6} y={1170} size={60} weight={700}>igorion.itch.io/bluffcards</Say><Person src="fedora" w={430}><Shades /></Person><Say at={2.2} y={1268} size={36} weight={500} color={C.soft}>Frank is fine. Or so he says.</Say></>
  );
};

const CUTS: [number, React.FC][] = [[0, Ask], [3, Frank], [6.5, Product], [10, HowTo], [14.2, Better], [18, Effects], [24, Kitten], [26.2, End]];
export const SideEffects: React.FC = () => (
  <AbsoluteFill style={{ background: C.white }}>
    {CUTS.map(([from, Scene], i) => <Sequence key={from} from={S(from)} durationInFrames={S(CUTS[i + 1]?.[0] ?? 30) - S(from)}><Scene /></Sequence>)}
    <Audio src={staticFile("audio/side_effects.wav")} />
  </AbsoluteFill>
);
