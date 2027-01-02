import type React from "react";
import { loadFont } from "@remotion/google-fonts/Anton";
import { AbsoluteFill, Audio, Easing, Freeze, Img, interpolate, OffthreadVideo, random, Sequence, staticFile, useCurrentFrame } from "remotion";

/**
 * Gameplay ad: real table of the game (tools/capture_gameplay.gd), cut to 128.6 BPM (14 frames a beat).
 * Motion language: hard cuts on beats + a short whip blur, ease-out-expo, one wow moment — the flip at beat 10.
 * Music: tools/gameplay_score.py, same beat numbers.
 */
const { fontFamily: ANTON } = loadFont("normal", { weights: ["400"], subsets: ["latin"] });
const B = 14;
export const GAMEPLAY_FRAMES = 52 * B;
const C = { night: "#04100f", cream: "#fff3d9", gold: "#f0bd55", red: "#ff2b3c", ink: "#0a0705" };
const W = 1080, SH = 2340;
const EXPO = Easing.bezier(0.16, 1, 0.3, 1);
type Take = "duel" | "lie" | "throws" | "four" | "halls";
type Key = [beat: number, ...v: number[]];

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
/** Value `i` of beat keys; `eased` for cameras, linear for source frames. */
const at = (f: number, keys: Key[], i = 1, eased = false) =>
  keys.length === 1 ? keys[0][i] : interpolate(f, keys.map((k) => k[0] * B), keys.map((k) => k[i]), { ...clamp, easing: eased ? EXPO : undefined });
const hit = (f: number, b: number, k = 0.3) => (f < b * B ? 0 : Math.exp(-(f - b * B) * k));

/** One frame of a take: the clips hold the 60 fps capture one frame per video frame. */
const Clip: React.FC<{ take: Take; n: number }> = ({ take, n }) => (
  <Freeze frame={Math.round(n)}>
    <OffthreadVideo muted src={staticFile(`gameplay/${take}.mp4`)} style={{ width: W, height: SH, display: "block" }} />
  </Freeze>
);

/** Full-bleed game: `cam` keys = [beat, x, y, zoom] of the point in the middle of the screen. */
export const Full: React.FC<{ take: Take; src: Key[]; cam: Key[]; dim?: number; sat?: number }> = ({ take, src, cam, dim = 1, sat = 1.12 }) => {
  const f = useCurrentFrame();
  const z = at(f, cam, 3, true);
  const x = Math.min(W - 540 / z, Math.max(540 / z, at(f, cam, 1, true)));
  const y = Math.min(SH - 960 / z, Math.max(960 / z, at(f, cam, 2, true)));
  return (
    <AbsoluteFill style={{ overflow: "hidden", background: C.night, filter: `brightness(${dim}) saturate(${sat}) contrast(1.06)` }}>
      <div style={{ position: "absolute", width: W, height: SH, transformOrigin: "0 0", transform: `translate(${540 - x * z}px, ${960 - y * z}px) scale(${z})` }}>
        <Clip take={take} n={at(f, src)} />
      </div>
    </AbsoluteFill>
  );
};

/** The game on a phone in space. */
export const Phone: React.FC<{ take: Take; src: Key[]; x?: number; y?: number; s?: number; rx?: number; ry?: number; rz?: number; glow?: string }> = ({ take, src, x = 540, y = 960, s = 0.62, rx = 0, ry = 0, rz = 0, glow = C.gold }) => {
  const f = useCurrentFrame();
  return (
    <AbsoluteFill style={{ perspective: 2200 }}>
      <div style={{ position: "absolute", left: x - W / 2, top: y - SH / 2, width: W, height: SH, transform: `scale(${s}) rotateX(${rx}deg) rotateY(${ry}deg) rotateZ(${rz}deg)`, transformStyle: "preserve-3d" }}>
        {[...Array(9)].map((_, i) => (
          <div key={i} style={{ position: "absolute", inset: -26, borderRadius: 138, background: i === 8 ? "#15130f" : "#6b5a3a", transform: `translateZ(${-44 + i * 5}px)`, boxShadow: i ? undefined : `0 60px 160px 30px rgba(0,0,0,.75), 0 0 220px 0 ${glow}55` }} />
        ))}
        <div style={{ position: "absolute", inset: 0, borderRadius: 112, overflow: "hidden", background: "#000" }}>
          <Clip take={take} n={at(f, src)} />
          <div style={{ position: "absolute", inset: 0, background: `linear-gradient(${115 + ry}deg, transparent ${38 + ry}%, rgba(255,255,255,.13) ${39 + ry}%, rgba(255,255,255,.03) ${56 + ry}%, transparent ${57 + ry}%)` }} />
        </div>
        <div style={{ position: "absolute", inset: -26, borderRadius: 138, border: "5px solid rgba(255,236,196,.55)" }} />
      </div>
    </AbsoluteFill>
  );
};

/** Slam of one line: big → place in 5 frames. */
const Line: React.FC<{ b: number; y: number; size: number; color?: string; x?: number; rot?: number; out?: number; plate?: string; children: string }> = ({ b, y, size: wish, color = C.cream, x = 540, rot = 0, out = 99, plate, children }) => {
  // Anton is about 0.47 em a letter: the line never leaves the 960 px that every app keeps free.
  const size = Math.min(wish, 960 / (children.length * 0.47 + (plate ? 0.4 : 0)));
  const f = useCurrentFrame();
  const p = interpolate(f, [b * B - 1, b * B + 5], [0, 1], { ...clamp, easing: EXPO });
  if (f < b * B || f >= out * B) return null;
  return (
    <div style={{ position: "absolute", left: x, top: y, transform: `translate(-50%,-50%) rotate(${rot}deg) scale(${(1.55 - 0.55 * p) * (1 + (f - b * B) * 0.0009)})`, fontFamily: ANTON, fontSize: size, lineHeight: 1, whiteSpace: "nowrap", color, letterSpacing: size * 0.004, padding: plate ? `${size * 0.1}px ${size * 0.2}px ${size * 0.13}px` : 0, background: plate, textShadow: plate || color === C.ink ? undefined : `0 ${size * 0.03}px ${size * 0.2}px rgba(0,0,0,.65), 0 ${size * 0.02}px 0 rgba(0,0,0,.5)` }}>
      {children}
    </div>
  );
};

/** Rows of outlined words running behind the phone. */
const Marquee: React.FC<{ text: string; color: string; bg: string; line?: string }> = ({ text, color, bg, line }) => {
  const f = useCurrentFrame();
  return (
    <AbsoluteFill style={{ background: bg, overflow: "hidden" }}>
      <div style={{ position: "absolute", left: -500, top: -260, transform: "rotate(-9deg)" }}>
        {[...Array(9)].map((_, i) => (
          <div key={i} style={{ fontFamily: ANTON, fontSize: 290, lineHeight: 1.06, whiteSpace: "nowrap", color: i % 2 ? "transparent" : color, WebkitTextStroke: `4px ${line ?? color}`, transform: `translateX(${(i % 2 ? -1 : 1) * f * 7 - (i % 2 ? 100 : 700)}px)` }}>{`${text} `.repeat(7)}</div>
        ))}
      </div>
    </AbsoluteFill>
  );
};

const Shade: React.FC<{ css: string }> = ({ css }) => <AbsoluteFill style={{ background: css }} />;
const LOW = "linear-gradient(to top, rgba(2,8,8,.94) 12%, rgba(2,8,8,.55) 32%, transparent 50%)";
const HIGH = "linear-gradient(to bottom, rgba(2,8,8,.92) 10%, rgba(2,8,8,.5) 28%, transparent 42%)";

/** A scene cut in by a whip: five blurred frames along `dir`. */
const Cut: React.FC<React.PropsWithChildren<{ from: number; to: number; dir?: "x" | "y" | "none"; sign?: 1 | -1 }>> = ({ from, to, dir = "x", sign = 1, children }) => (
  <Sequence from={from * B} durationInFrames={(to - from) * B} layout="none">
    <Whip id={`w${from}`} dir={dir} sign={sign}>{children}</Whip>
  </Sequence>
);
const Whip: React.FC<React.PropsWithChildren<{ id: string; dir: "x" | "y" | "none"; sign: number }>> = ({ id, dir, sign, children }) => {
  const f = useCurrentFrame();
  const k = dir === "none" ? 0 : interpolate(f, [0, 6], [1, 0], { ...clamp, easing: Easing.out(Easing.cubic) });
  const move = k * 130 * sign;
  return (
    <AbsoluteFill style={k > 0.01 ? { filter: `url(#${id})`, transform: `translate${dir === "y" ? "Y" : "X"}(${move}px) scale(${1 + k * 0.28})` } : undefined}>
      <svg width={0} height={0} style={{ position: "absolute" }}>
        <filter id={id} x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation={dir === "y" ? `0 ${k * 70}` : `${k * 70} 0`} /></filter>
      </svg>
      {children}
    </AbsoluteFill>
  );
};

const Shake: React.FC<React.PropsWithChildren<{ beats: number[]; amount?: number }>> = ({ beats, amount = 46, children }) => {
  const f = useCurrentFrame();
  const a = beats.reduce((s, b) => s + hit(f, b, 0.28), 0);
  return <AbsoluteFill style={{ transform: `translate(${(random(`x${f}`) - 0.5) * a * amount}px,${(random(`y${f}`) - 0.5) * a * amount}px) scale(${1 + a * 0.07})` }}>{children}</AbsoluteFill>;
};
const Flash: React.FC<{ b: number; color?: string; k?: number; max?: number }> = ({ b, color = "#fff", k = 0.3, max = 0.55 }) => <AbsoluteFill style={{ background: color, opacity: hit(useCurrentFrame(), b, k) * max }} />;

// ------------------------------------------------------------------ scenes (beats are local)

const Claim = () => (
  <>
    <Full take="duel" src={[[0, 62], [2, 88], [4, 128]]} cam={[[0, 870, 560, 2], [1.7, 850, 600, 2.05], [2.3, 540, 1180, 1.42], [4, 540, 1190, 1.5]]} />
    <Shade css={LOW} />
    <Line b={-0.1} y={1400} size={190} out={2}>SHE SAYS:</Line>
    <Line b={2} y={1370} size={150}>SHE SAYS:</Line>
    <Line b={2} y={1560} size={232} color={C.gold}>THREE KINGS</Line>
  </>
);

const Doubt = () => {
  const f = useCurrentFrame();
  return (
    <>
      <Full take="duel" src={[[0, 232], [2, 236], [3, 251], [4, 272]]} cam={[[0, 540, 1190, 1.5], [4, 540, 1150, 1.75]]} dim={0.9} />
      <Shade css={LOW} />
      <Line b={0} y={1470} size={250} out={2}>BELIEVE HER?</Line>
      <Line b={2} y={1390} size={170}>FLIP JUST</Line>
      <Line b={2.5} y={1600} size={270} color={C.gold}>ONE CARD</Line>
      <AbsoluteFill style={{ boxShadow: `inset 0 0 ${180 + 160 * hit(f % B, 0, 0.2)}px rgba(255,43,60,${0.18 + 0.35 * hit(f % B, 0, 0.2)})` }} />
    </>
  );
};

const Reveal = () => (
  <Shake beats={[2]} amount={70}>
    <Full take="duel" src={[[0, 275], [1, 287], [1.85, 300], [2, 313], [5, 372]]} cam={[[0, 540, 1120, 1.9], [1.95, 540, 1060, 2.5], [2.15, 540, 1170, 1.5], [5, 540, 1180, 1.62]]} />
    <Flash b={2} color={C.red} k={0.1} max={0.55} />
    <Shade css={LOW} />
    <Line b={2} y={1510} size={430} color={C.red} rot={-4}>BLUFF!</Line>
    <Flash b={2} k={0.55} />
  </Shake>
);

const Punish = () => {
  const f = useCurrentFrame(), t = f / B;
  return (
    <Shake beats={[2]} amount={34}>
      <Marquee text="LIAR" color="#8f0f1c" bg={C.red} line="#8f0f1c" />
      {t < 2 ? (
        <Phone take="duel" src={[[0, 398], [2, 474]]} y={1060} s={interpolate(t, [0, 2], [0.66, 0.72])} ry={interpolate(t, [0, 2], [-26, -12])} rx={8} rz={4} glow={C.ink} />
      ) : (
        <Full take="duel" src={[[0, 540], [2, 556], [4, 606]]} cam={[[2, 870, 600, 1.9], [4, 870, 560, 2.3]]} />
      )}
      {t >= 2 && <Shade css={LOW} />}
      <Line b={0} y={330} size={200} out={2} plate={C.ink}>SHE TAKES IT ALL</Line>
      <Line b={2} y={1480} size={330} color={C.red} rot={-3}>SPLAT!</Line>
    </Shake>
  );
};

const NowYou = () => (
  <>
    <AbsoluteFill style={{ background: C.gold }} />
    <Line b={0} y={560} size={390} color={C.ink}>NOW</Line>
    <Line b={0.5} y={960} size={390} color={C.ink}>YOU</Line>
    <Line b={1} y={1440} size={440} color={C.cream} plate={C.red} rot={-3}>LIE</Line>
  </>
);

const Choose = () => (
  <>
    <Full take="lie" src={[[0, 59], [0.9, 76], [1, 87], [1.9, 104], [2, 115], [3, 138]]} cam={[[0, 760, 1560, 1.7], [0.9, 760, 1560, 1.75], [1.15, 330, 1560, 1.7], [1.95, 380, 1560, 1.75], [2.2, 540, 1500, 1.28], [3, 540, 1500, 1.32]]} />
    <Shade css={HIGH} />
    <Line b={0} y={430} size={290} color={C.gold} out={1}>1 KING</Line>
    <Line b={1} y={430} size={290} color={C.red} out={2}>+ 1 LIE</Line>
    <Line b={2} y={430} size={290} color={C.red}>+ 2 LIES</Line>
  </>
);

const Say = () => (
  <>
    <Full take="lie" src={[[0, 183], [2, 262]]} cam={[[0, 540, 1400, 1.1], [1, 540, 1120, 1.45], [2, 540, 1120, 1.5]]} />
    <Shade css={LOW} />
    <Line b={0} y={1370} size={150}>YOU SAY:</Line>
    <Line b={0.5} y={1560} size={232} color={C.gold}>THREE KINGS</Line>
  </>
);

const Caught = () => (
  <>
    <Full take="lie" src={[[0, 300], [1, 332], [2, 360]]} cam={[[0, 540, 560, 1.9], [2, 540, 520, 2.3]]} />
    <Shade css={LOW} />
    <Line b={0} y={1490} size={270}>MAX DOUBTS</Line>
  </>
);

const Lucky = () => (
  <Shake beats={[1]} amount={60}>
    <Full take="lie" src={[[0, 414], [0.85, 434], [1, 446], [3, 500]]} cam={[[0, 540, 1060, 2.4], [0.95, 540, 1040, 2.6], [1.15, 540, 1170, 1.5], [3, 540, 1180, 1.6]]} />
    <Flash b={1} color={C.gold} k={0.1} max={0.5} />
    <Shade css={LOW} />
    <Line b={1} y={1370} size={160}>HE FLIPS THE ONLY</Line>
    <Line b={1} y={1590} size={300} color={C.gold}>REAL KING</Line>
    <Flash b={1} k={0.55} />
  </Shake>
);

const MaxTakes = () => {
  const t = useCurrentFrame() / B;
  return (
    <>
      <Marquee text="OOPS" color="#a87416" bg={C.gold} line="#a87416" />
      <Phone take="lie" src={[[0, 532], [1.5, 607], [1.51, 657], [3, 700]]} y={1090} s={interpolate(t, [0, 3], [0.68, 0.76])} ry={interpolate(t, [0, 3], [26, 8])} rx={7} rz={-4} glow={C.ink} />
      <Line b={0} y={330} size={200} plate={C.ink} color={C.gold}>12 CARDS. ALL HIS.</Line>
    </>
  );
};

const THROWS: { word: string; hit: number; x: number }[] = [
  { word: "TOMATO!", hit: 86, x: 865 }, { word: "EGG!", hit: 112, x: 540 }, { word: "BEER!", hit: 146, x: 216 }, { word: "CAKE!", hit: 164, x: 540 }, { word: "KISS?", hit: 242, x: 865 },
];
const Throws = () => (
  <>
    {THROWS.map((t, i) => (
      <Sequence key={t.word} from={i * B} durationInFrames={B} layout="none">
        <Shake beats={[0.2]} amount={50}>
          <Full take="throws" src={[[0, t.hit - 3], [1, t.hit + 20]]} cam={[[0, t.x, 600, 1.9], [1, t.x, 580, 2.25]]} />
          <Shade css={LOW} />
          <Line b={0.2} y={1500} size={360} color={i % 2 ? C.gold : C.cream} rot={i % 2 ? 4 : -4}>{t.word}</Line>
        </Shake>
      </Sequence>
    ))}
  </>
);

const HALLS = [["#0c3a25", 53], ["#123a6b", 181], ["#4a3216", 309], ["#5a1630", 437], ["#33205e", 565]] as const;
const Halls = () => {
  const f = useCurrentFrame(), i = Math.min(4, Math.floor(f / B)), [bg, start] = HALLS[i], k = hit(f % B, 0, 0.3);
  return (
    <>
      <Marquee text="BLUFF" color="rgba(255,255,255,.07)" bg={bg} line="rgba(255,255,255,.2)" />
      <Phone take="halls" src={[[i, start + 20], [i + 1, start + 48]]} y={1130} s={0.7 + k * 0.05} ry={(i % 2 ? 1 : -1) * (13 + k * 14)} rx={5} rz={i % 2 ? 2 : -2} glow="#fff" />
      <Line b={0} y={300} size={200}>4–6 PLAYERS</Line>
      <Line b={2} y={490} size={170} plate={C.red}>EVERYONE LIES</Line>
    </>
  );
};

const Pile = () => (
  <Shake beats={[2]} amount={50}>
    <Full take="four" src={[[0, 56], [2, 137], [3, 160]]} cam={[[0, 540, 1180, 1.2], [1, 540, 1420, 1.3], [2, 540, 1500, 1.35], [3, 540, 1500, 1.45]]} />
    <Shade css={HIGH} />
    <Line b={0} y={360} size={220}>{"JUST DON'T"}</Line>
    <Line b={1} y={590} size={260} color={C.red}>GET CAUGHT</Line>
  </Shake>
);

const End = () => {
  const f = useCurrentFrame(), t = f / B;
  const p = interpolate(f, [0, 12], [0, 1], { ...clamp, easing: EXPO });
  const pulse = 1 + 0.045 * hit(f % B, 0, 0.25);
  return (
    <AbsoluteFill style={{ background: "radial-gradient(circle at 50% 36%, #17605a, #07211f 55%, #030b0b)" }}>
      <Marquee text="BLUFF" color="rgba(255,255,255,.025)" bg="transparent" line="rgba(240,189,85,.11)" />
      <Phone take="throws" src={[[0, 60], [8, 284]]} y={2020 + (1 - p) * 500} s={0.74} rx={26} ry={interpolate(t, [0, 8], [-9, 9])} />
      <Shade css="linear-gradient(to top, rgba(3,11,11,.85), transparent 22%)" />
      <Img src={staticFile("assets/logo_fan.svg")} style={{ position: "absolute", left: 540 - 170, top: 185, width: 330, transform: `scale(${p}) rotate(${(1 - p) * -40}deg)`, filter: "drop-shadow(0 30px 50px rgba(0,0,0,.6))" }} />
      <Line b={0} y={610} size={250}>BLUFFCARDS</Line>
      {t >= 2 && <div style={{ position: "absolute", inset: 0, transformOrigin: "540px 840px", transform: `scale(${pulse})` }}><Line b={2} y={840} size={190} color={C.ink} plate={C.gold}>PLAY FREE</Line></div>}
      <Line b={3} y={1020} size={68}>IN YOUR BROWSER. NO DOWNLOAD.</Line>
      <Line b={4} y={1115} size={68} color={C.gold}>igorion.itch.io/bluffcards</Line>
      <Flash b={0} k={0.4} />
    </AbsoluteFill>
  );
};

export const GameplayReel: React.FC = () => (
  <AbsoluteFill style={{ background: C.night }}>
    <Cut from={0} to={4} dir="none"><Claim /></Cut>
    <Cut from={4} to={8} dir="none"><Doubt /></Cut>
    <Cut from={8} to={13} dir="none"><Reveal /></Cut>
    <Cut from={13} to={17}><Punish /></Cut>
    <Cut from={17} to={19} dir="none"><NowYou /></Cut>
    <Cut from={19} to={22} dir="y"><Choose /></Cut>
    <Cut from={22} to={24} dir="y" sign={-1}><Say /></Cut>
    <Cut from={24} to={26}><Caught /></Cut>
    <Cut from={26} to={28} dir="none"><Lucky /></Cut>
    <Cut from={28} to={31} sign={-1}><MaxTakes /></Cut>
    <Cut from={31} to={36}><Throws /></Cut>
    <Cut from={36} to={41} dir="y"><Halls /></Cut>
    <Cut from={41} to={44} dir="y" sign={-1}><Pile /></Cut>
    <Cut from={44} to={52} dir="none"><End /></Cut>
    <AbsoluteFill style={{ background: "radial-gradient(ellipse at 50% 48%, transparent 62%, rgba(0,0,0,.42))" }} />
    <Audio src={staticFile("audio/gameplay_reel.wav")} />
  </AbsoluteFill>
);
