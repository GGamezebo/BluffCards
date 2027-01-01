import type React from "react";
import { Audio } from "@remotion/media";
import { AbsoluteFill, Easing, Img, interpolate, random, Sequence, staticFile, useCurrentFrame } from "remotion";
import { art, Balloon, BEAT, Burst, C, Card, Dots, ease, Finish, Panel, Pic, Plates, pop, punch, Rays, Shake, SpeedLines, useTwos, Word } from "./kit";

/** BluffCards vertical ad, a living noir comic. 120 BPM, 46 beats; the score is tools/noir_score.py. */
export const NOIR_FRAMES = 46 * BEAT;
const HERO = { src: "hero.webp", iw: 2108, ih: 746 };
const MASHA = { ...HERO, src: "masha_star.webp" };
const MEN = { ...HERO, src: "masha_men.webp" };

const Eyes: React.FC = () => {
  const f = useCurrentFrame(), t = useTwos();
  const rows = [{ cx: 300, cy: 395, s: 2.25, y: 0 }, { cx: 1070, cy: 225, s: 2.5, y: 1 }, { cx: 1900, cy: 372, s: 2.35, y: 2 }];
  const poly: [number, number][][] = [[[24, 24], [1056, 24], [1056, 560], [24, 660]], [[24, 700], [1056, 600], [1056, 1220], [24, 1320]], [[24, 1360], [1056, 1260], [1056, 1896], [24, 1896]]];
  const mid = [310, 960, 1600];
  return (
    <Shake amount={(punch(f, 0) + punch(f, 1) + punch(f, 2)) * 46} zoom={1.02 + f * 0.0006}>
      <AbsoluteFill style={{ background: C.ink }} />
      {rows.map((r, i) => {
        const on = f >= i * BEAT;
        return (
          <Panel key={i} pts={poly[i]} bg={C.teal} line={on ? C.cream : "#3a3428"}>
            <Pic {...HERO} cx={r.cx} cy={r.cy} x={540 + (t - 30) * (i % 2 ? -1.1 : 1.1)} y={mid[i]} s={r.s + punch(f, i, 0.2) * 0.5} style={{ filter: on ? `contrast(1.18) saturate(1.1) brightness(${1 + punch(f, i, 0.3) * 0.8})` : "grayscale(.85) brightness(.3) contrast(1.2)" }} />
            <Dots size={16} mask="linear-gradient(100deg, black, transparent 45%, transparent 65%, black)" />
          </Panel>
        );
      })}
      <Word y={555} x={525} size={158} rot={-5.5} p={pop(f, 0, 5) * 0.999 + 0.001}>EVERYONE</Word>
      <Word y={1190} x={560} size={190} rot={-5.5} p={pop(f, 1, 6)}>HERE IS</Word>
      <Word y={1600} size={270} rot={-5.5} color={C.red} shadow={C.cream} stroke={0.06} p={pop(f, 2, 7)}>LYING.</Word>
    </Shake>
  );
};

const You: React.FC = () => {
  const f = useCurrentFrame(), t = useTwos();
  const m = { src: "magician.webp", iw: 1122, ih: 1402 };
  return (
    <Shake amount={punch(f, 0) * 60} zoom={1 + punch(f, 0, 0.2) * 0.12}>
      <Rays a={C.claret} b="#7d0f20" y={820} rot={t * 0.35} />
      <Dots color="#3c0610" size={22} opacity={0.7} mask="radial-gradient(circle at 50% 42%, transparent 25%, black 75%)" />
      <Plates {...m} cx={600} cy={560} x={560 - t * 0.5} y={820} s={1.42 + f * 0.0022} off={10 + punch(f, 0, 0.12) * 60} a={C.gold} b={C.ink} />
      <Dots size={15} opacity={0.5} mask="linear-gradient(to top, black 12%, transparent 48%)" />
      <Word y={1270} size={170} rot={-4} italic p={pop(f, 0.5)}>So are</Word>
      <Word y={1470} size={330} rot={-4} color={C.goldHi} p={pop(f, 1, 7)}>YOU.</Word>
    </Shake>
  );
};

const Felt: React.FC<{ light?: number; red?: number }> = ({ light = 1, red = 0 }) => (
  <AbsoluteFill style={{ background: C.night }}>
    <AbsoluteFill style={{ background: `radial-gradient(ellipse 760px 900px at 540px 1230px, rgba(46,128,120,${0.95 * light}), rgba(15,59,59,${0.9 * light}) 55%, ${C.night} 100%)` }} />
    <AbsoluteFill style={{ background: `radial-gradient(ellipse 900px 1000px at 540px 1100px, rgba(200,20,40,${red}), transparent 80%)` }} />
    <Dots size={20} color="#04100f" opacity={0.5} mask="linear-gradient(to top, black, transparent 65%)" />
  </AbsoluteFill>
);
const SPOT = [{ x: 250, rot: -11 }, { x: 540, rot: 2 }, { x: 830, rot: 12 }];

const ThreeKings: React.FC = () => {
  const f = useCurrentFrame(), t = useTwos();
  return (
    <Shake amount={[0, 0.5, 1].reduce((s, b) => s + punch(f, b, 0.3) * 34, 0)}>
      <Felt />
      <Panel pts={[[24, 24], [1056, 24], [1056, 860], [24, 1000]]} bg={C.teal}>
        <Rays a="#124a49" b={C.teal} y={500} rot={t * 0.2} />
        <Plates {...MASHA} cx={1060} cy={330} x={560} y={520} s={1.34 + f * 0.0016} off={9} a={C.claret} b={C.ink} />
        <Dots size={15} opacity={0.5} mask="linear-gradient(60deg, black, transparent 40%)" />
      </Panel>
      {SPOT.map((c, i) => {
        const b = i * 0.5, k = ease(f, b - 0.35, b, 0, 1, Easing.in(Easing.quad));
        return f < (b - 0.35) * BEAT && i > 0 ? null : (
          <Card key={i} x={c.x + (1 - k) * 200} y={1450 - (1 - k) * 900} w={330 * (1 + (1 - k) * 0.9)} rot={c.rot + (1 - k) * 70} lift={(1 - k) * 90} />
        );
      })}
      <Balloon x={540} y={1010} w={820} h={260} tail={[640, 700]} text="“Three kings.”" size={118} p={pop(f, 2)} />
    </Shake>
  );
};

const Doubt: React.FC = () => {
  const f = useCurrentFrame(), t = useTwos(), p = ease(f, 0.9, 1.3), q = ease(f, 1.9, 2.25);
  return (
    <Shake amount={(punch(f, 0) + punch(f, 1) + punch(f, 2)) * 34}>
      <Rays a={C.claret} b="#7d0f20" y={1400} rot={t * 0.4} />
      <Panel pts={[[24, 24], [1056, 24], [1056, 820], [24, 1040]]} bg={C.teal}>
        <Pic {...HERO} cx={290} cy={370} x={500 + t * 0.8} y={500} s={1.75 + f * 0.003} style={{ filter: "contrast(1.1)" }} />
        <Dots size={17} mask="linear-gradient(to top right, black, transparent 50%)" />
      </Panel>
      <Panel pts={[[24, 1085], [1056, 865], [1056, 1896], [24, 1896]]} bg={C.teal} style={{ transform: `translateX(${(1 - p) * 1200}px)` }}>
        <Pic {...HERO} cx={1880} cy={380} x={600 - t * 0.8} y={1440} s={1.9 + f * 0.003} style={{ filter: "contrast(1.1)" }} />
        <Dots size={17} mask="linear-gradient(to top left, black, transparent 50%)" />
      </Panel>
      <Balloon x={720} y={200} w={520} h={210} tail={[420, 560]} text="Hmm…" size={120} p={pop(f, 0.15)} rot={3} />
      <Balloon x={350} y={1160} w={560} h={220} tail={[640, 1560]} text="No way." size={118} p={pop(f, 1.2)} />
      <AbsoluteFill style={{ background: C.claret, clipPath: `polygon(0 ${1560 - q * 150}px, 1080px ${1500 - q * 150}px, 1080px 1920px, 0 1920px)`, transform: `translateY(${(1 - q) * 620}px)` }} />
      <Word y={1540} size={158} rot={-3} p={pop(f, 2, 6)}>Believe her?</Word>
    </Shake>
  );
};

const FlipOne: React.FC = () => {
  const f = useCurrentFrame();
  const order = [0, 2, 1, 0, 2, 0, 1, 1], i = Math.min(7, Math.floor(f / (BEAT / 2))), prev = order[Math.max(0, i - 1)];
  const k = interpolate(f % (BEAT / 2), [0, 4], [0, 1], { extrapolateRight: "clamp" });
  const sx = SPOT[prev].x + (SPOT[order[i]].x - SPOT[prev].x) * (i === 0 ? 1 : k);
  return (
    <AbsoluteFill>
      <Felt light={0.55} />
      <AbsoluteFill style={{ background: "linear-gradient(to bottom, rgba(255,240,200,.9), rgba(255,236,190,.12) 90%)", clipPath: `polygon(${sx * 0.4 + 300}px 0, ${sx * 0.4 + 350}px 0, ${sx + 260}px 1700px, ${sx - 260}px 1700px)`, opacity: 0.34 }} />
      {SPOT.map((c, n) => <Card key={n} x={c.x} y={1330} w={330} rot={c.rot} lift={order[i] === n ? 46 * k : 0} dim={order[i] === n ? 0 : 0.6} glow={order[i] === n ? "rgba(248,232,176,.75)" : undefined} />)}
      <Word y={330} size={250} rot={-3} p={pop(f, 0)}>Flip</Word>
      <Word y={590} size={330} rot={-3} color={C.goldHi} p={pop(f, 1)}>ONE</Word>
      <Word y={830} size={190} rot={-3} p={pop(f, 1.5)}>card.</Word>
      <Word y={1650} size={130} rot={-2} italic color={C.gold} p={pop(f, 2.5)}>Just one.</Word>
    </AbsoluteFill>
  );
};

/** 20–25: the heartbeat, the flip, the hit on beat 3 of the scene. */
const Reveal: React.FC = () => {
  const f = useCurrentFrame(), hit = f >= 3 * BEAT, t = useTwos();
  const beat = [0, 0.33, 1, 1.33, 2, 2.33].reduce((s, b) => s + punch(f, b, 0.3), 0);
  const turn = ease(f, 2.1, 3, 0, 1, Easing.bezier(0.6, 0, 0.9, 0.4));
  const w = ease(f, 0, 2.6, 430, 660, Easing.inOut(Easing.quad));
  return (
    <Shake amount={punch(f, 3, 0.12) * 110} zoom={1 + beat * 0.022 + punch(f, 3, 0.2) * 0.16}>
      {hit ? (
        <>
          <Rays a={C.red} b={C.claret} y={820} rot={t * 0.6} />
          <Dots color="#45060f" size={26} opacity={0.75} mask="radial-gradient(circle at 50% 43%, transparent 22%, black 72%)" />
          <SpeedLines seed={`r${Math.floor(f / 3)}`} y={820} r={620} />
        </>
      ) : (
        <AbsoluteFill style={{ background: `radial-gradient(circle at 540px 820px, rgba(36,104,98,${0.75 + beat * 0.2}), ${C.night} 62%)` }} />
      )}
      <Card x={540} y={820} w={hit ? 600 : w} rot={hit ? -6 : ease(f, 0, 3, 2, -6)} turn={turn} rank="4" suit="club" glow={hit ? "rgba(255,240,200,.8)" : "rgba(248,232,176,.35)"} />
      {hit ? (
        <>
          <Burst x={560} y={1480} r={600 * pop(f, 3, 7)} color={C.cream} seed={`b${Math.floor(f / 4)}`} />
          <Word x={535} y={1470} size={222} rot={-7} color={C.red} shadow={C.ink} p={pop(f, 3, 6)}>BLUFF!</Word>
        </>
      ) : (
        <Word y={1480} size={130} italic color={C.cream} p={pop(f, 0.6)}>A king? …</Word>
      )}
      {f >= 3 * BEAT && f < 3 * BEAT + 2 ? <AbsoluteFill style={{ background: "white" }} /> : null}
    </Shake>
  );
};

/** 25–29: a tomato, then the whole pile. */
const Payback: React.FC = () => {
  const f = useCurrentFrame(), t = useTwos(), fly = interpolate(f, [0, 0.7 * BEAT], [0, 1], { extrapolateRight: "clamp" }), splat = f >= 0.7 * BEAT;
  const rain = f - 2 * BEAT, slide = splat ? Math.max(0, f - 14) * 3.2 : 0, m = { src: "masha.webp", iw: 1122, ih: 1402 };
  return (
    <Shake amount={(punch(f, 0.7, 0.2) + punch(f, 2, 0.2)) * 60}>
      <Rays a="#124a49" b={C.teal} y={760} rot={t * 0.3} />
      <Dots color="#062321" size={24} opacity={0.7} mask="radial-gradient(circle at 50% 42%, transparent 30%, black 80%)" />
      <Plates {...m} cx={600} cy={520} x={540} y={760} s={1.3 + punch(f, 0.7, 0.15) * 0.1} rot={splat ? -5 * Math.exp(-(f - 10) * 0.06) * Math.cos(f * 0.5) : 0} off={10 + punch(f, 0.7, 0.15) * 40} a={C.claret} b={C.ink} />
      {!splat ? (
        <Img src={art("throw_0.svg")} style={{ position: "absolute", width: 360, left: 900 - fly * 500 - 90, top: 1700 - fly * 1230 - Math.sin(fly * Math.PI) * 160, transform: `rotate(${f * 40}deg) scale(${1.7 - fly * 0.7})` }} />
      ) : (
        <>
          <Img src={art("stamp_tomato.svg")} style={{ position: "absolute", width: 620, left: 265, top: 330 + slide, transform: `scale(${0.6 + 0.4 * pop(f, 0.7, 5)}, ${0.6 + 0.4 * pop(f, 0.7, 5) + slide * 0.001})`, filter: "drop-shadow(8px 12px 0 rgba(11,9,7,.7))" }} />
          {Array.from({ length: 14 }, (_, i) => { const a = random(`d${i}`) * 6.28, k = f - 10, v = 16 + random(`v${i}`) * 26, r = 12 + random(`s${i}`) * 26; return <div key={i} style={{ position: "absolute", left: 575 + Math.cos(a) * v * k, top: 640 + Math.sin(a) * v * k + k * k * 1.3, width: r, height: r, borderRadius: "50%", background: "#e8402e", border: `4px solid ${C.ink}` }} />; })}
          {f < 2 * BEAT ? <Word y={1480} size={240} rot={-6} color={C.red} shadow={C.cream} stroke={0.07} p={pop(f, 0.7, 5)}>SPLAT!</Word> : null}
        </>
      )}
      {rain >= 0 ? Array.from({ length: 64 }, (_, i) => {
        const d = (i / 64) * 20, k = rain - d; if (k < 0) return null;
        const end = 1940 - Math.floor(i / 5) * 92 + random(`e${i}`) * 60, y = Math.min(end, -260 + k * k * 9 + k * 40);
        return <Card key={i} x={40 + ((i * 7) % 5) * 250 + (random(`x${i}`) - 0.5) * 170} y={y} w={270} rot={(random(`q${i}`) - 0.5) * 90 + (y < end ? k * 9 : 0)} turn={i % 3 === 0 ? 1 : 0} rank={["7", "Q", "9", "10", "J", "A"][i % 6]} suit={(["heart", "club", "diamond", "spade"] as const)[i % 4]} back={i % 2 ? "casino.png" : "art_deco.png"} />;
      }) : null}
      <Word y={200} size={124} rot={-3} p={pop(f, 2.1)}>Take it all,</Word>
      <Word y={370} size={190} rot={-3} italic color={C.goldHi} p={pop(f, 2.6)}>darling.</Word>
    </Shake>
  );
};

const Face: React.FC<{ id: number; x: number; y: number; w: number; bg: string; line?: number }> = ({ id, x, y, w, bg, line = 8 }) => {
  const s = w / 192;
  return <div style={{ position: "absolute", left: x, top: y, width: w, height: 240 * s, background: bg, border: `${line}px solid ${C.ink}`, boxSizing: "border-box", overflow: "hidden" }}><Img src={art("noir_portraits.webp")} style={{ position: "absolute", width: 2304 * s, height: 1440 * s, maxWidth: "none", left: -(id % 12) * 192 * s - line, top: -Math.floor(id / 12) * 240 * s - line }} /></div>;
};
/** 29–34: every suspect of the club. */
const Suspects: React.FC = () => {
  const f = useCurrentFrame(), i = Math.floor(f / 5), ids = [2, 10, 50, 39, 33, 9, 30, 38, 19, 70, 57, 4, 60], grid = f >= 2.5 * BEAT;
  const bgs = [C.claret, C.tealHi, "#c8963c", "#243c60"];
  if (!grid) return (
    <AbsoluteFill style={{ background: C.teal }}>
      <Dots size={26} opacity={0.5} mask="radial-gradient(circle at 50% 45%, transparent 25%, black 80%)" />
      <div style={{ position: "absolute", inset: 0, transform: `rotate(${i % 2 ? 3 : -3}deg) scale(${1.05 + (f % 5) * 0.01})` }}><Face id={ids[i % ids.length]} x={70} y={290} w={940} bg="#c8963c" line={18} /></div>
      <Word y={1590} size={205} rot={-3} p={1}>{["Liar.", "Liar!", "Liar?", "LIAR!"][Math.floor(f / 8) % 4]}</Word>
    </AbsoluteFill>
  );
  return (
    <Shake amount={punch(f, 2.5) * 40} zoom={1.1 - ease(f, 2.5, 5) * 0.1}>
      <AbsoluteFill style={{ background: C.ink }}>
        {Array.from({ length: 96 }, (_, n) => <Face key={n} id={(n * 29) % 72} x={(n % 8) * 135} y={Math.floor(n / 8) * 169 - 40} w={137} bg={bgs[(n * 7 + Math.floor(n / 8)) % 4]} line={4} />)}
        <AbsoluteFill style={{ background: "linear-gradient(transparent 22%, rgba(5,8,10,.9) 38%, rgba(5,8,10,.9) 62%, transparent 78%)" }} />
      </AbsoluteFill>
      <Word y={840} size={215} color={C.goldHi} rot={-3} p={pop(f, 2.6)}>72 faces.</Word>
      <Word y={1075} size={142} rot={-3} p={pop(f, 3.5)}>0 honest ones.</Word>
    </Shake>
  );
};

/** 34–39: the real table of the game. */
const Game: React.FC = () => {
  const f = useCurrentFrame(), t = useTwos(), shot = f < 1.5 * BEAT ? "game_base.jpg" : f < 2.5 * BEAT ? "game_reveal.jpg" : f < 3.5 * BEAT ? "game_take.jpg" : "game_choose.jpg";
  const inn = ease(f, 0, 0.9), w = 760;
  return (
    <AbsoluteFill>
      <Rays a="#c8963c" b={C.gold} y={1050} rot={t * 0.35} />
      <Dots color="#7a5217" size={24} opacity={0.6} mask="radial-gradient(circle at 50% 55%, transparent 30%, black 85%)" />
      <div style={{ position: "absolute", left: 540 - w / 2, top: 400, width: w, height: w * 2, borderRadius: 70, border: `18px solid ${C.ink}`, overflow: "hidden", background: C.night, transform: `translateY(${(1 - inn) * 1700}px) rotate(${-4 + inn * 6 - f * 0.03}deg) scale(${1 + (punch(f, 1.5, 0.25) + punch(f, 2.5, 0.25) + punch(f, 3.5, 0.25)) * 0.04})`, boxShadow: `24px 30px 0 ${C.ink}` }}>
        <Img src={art(shot)} style={{ width: "100%", display: "block" }} />
      </div>
      <Word y={225} size={145} rot={-3} p={pop(f, 0.3)}>{f < 1.5 * BEAT ? "Bluff." : f < 2.5 * BEAT ? "Get caught." : f < 3.5 * BEAT ? "Take the pile." : "Lie again."}</Word>
    </AbsoluteFill>
  );
};

const Logo: React.FC = () => {
  const f = useCurrentFrame(), t = useTwos(), g = pop(f, 0, 10);
  const wink = f > 5 * BEAT;
  return (
    <Shake amount={punch(f, 0) * 40} zoom={1 + punch(f, 5, 0.3) * 0.03}>
      <AbsoluteFill style={{ background: C.night }} />
      <AbsoluteFill style={{ opacity: 0.5 }}><Rays a="#0d3836" b="#071a1b" y={640} rot={t * 0.15} /></AbsoluteFill>
      <Dots color="#020505" size={22} opacity={0.6} mask="linear-gradient(to top, black, transparent 60%)" />
      <div style={{ position: "absolute", left: 0, right: 0, top: 1180, height: 820, overflow: "hidden" }}>
        <Pic {...MEN} cx={1054} cy={746} x={540} y={820 + (1 - ease(f, 0.2, 1.2)) * 500} s={0.62} />
        <Pic {...MASHA} cx={1090} cy={746} x={540} y={820 + (1 - ease(f, 0.5, 1.5)) * 700} s={0.86} />
        <AbsoluteFill style={{ background: `linear-gradient(transparent 55%, ${C.night})` }} />
      </div>
      {[-16, 0, 16].map((a, i) => <Card key={a} x={540 + (i - 1) * 105 * g} y={380 + Math.abs(i - 1) * 16} w={230} rot={a * g} turn={i === 2 ? ease(f, 0.6, 1.2) : 0} rank="A" suit="spade" back={i ? "leather_black.png" : "art_deco.png"} />)}
      <Word y={720} size={188} color={C.gold} p={pop(f, 0, 8)} style={{ WebkitTextStroke: "0", backgroundImage: "linear-gradient(175deg,#fff5d2,#e7be67 45%,#b88435 78%,#f2d28b)", WebkitBackgroundClip: "text", WebkitTextFillColor: "transparent", textShadow: "none", filter: "drop-shadow(0 10px 0 #0b0907)", padding: "20px 20px 40px" }}>BluffCards</Word>
      <Word y={880} size={100} italic p={pop(f, 1)}>Lie with style.</Word>
      <div style={{ position: "absolute", left: 540, top: 1040, transform: `translate(-50%,-50%) scale(${pop(f, 2) * (1 + Math.sin(f * 0.25) * 0.012)})`, background: `linear-gradient(${C.goldHi}, ${C.gold} 55%, #b88435)`, borderRadius: 80, border: `8px solid ${C.ink}`, boxShadow: `0 0 0 4px ${C.gold}, 10px 14px 0 4px ${C.ink}`, padding: "26px 56px 32px", fontFamily: "Georgia, serif", fontWeight: 700, fontSize: 56, color: C.ink, whiteSpace: "nowrap" }}>Play free in your browser</div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 1135, textAlign: "center", fontFamily: "Georgia, serif", fontWeight: 700, fontSize: 56, color: C.goldHi, opacity: ease(f, 2.5, 3.2), textShadow: "0 4px 12px #000" }}>igorion.itch.io/bluffcards</div>
      {wink ? <Balloon x={810} y={1330} w={440} h={170} tail={[620, 1480]} text="“Trust me.”" size={66} p={pop(f, 5)} rot={2} /> : null}
    </Shake>
  );
};

const SCENES: [string, number, number, React.FC][] = [
  ["Everyone is lying", 0, 4, Eyes], ["So are you", 4, 8, You], ["Three kings", 8, 13, ThreeKings], ["Believe her?", 13, 16, Doubt], ["Flip one", 16, 20, FlipOne],
  ["Reveal", 20, 25, Reveal], ["Payback", 25, 29, Payback], ["72 suspects", 29, 34, Suspects], ["Real game", 34, 39, Game], ["Logo", 39, 46, Logo],
];
export const NoirReel: React.FC = () => (
  <AbsoluteFill style={{ background: C.night, overflow: "hidden" }}>
    {SCENES.map(([name, a, b, Scene]) => <Sequence key={name} name={name} from={a * BEAT} durationInFrames={(b - a) * BEAT}><Scene /></Sequence>)}
    <Finish />
    <Audio src={staticFile("audio/noir_reel.wav")} />
  </AbsoluteFill>
);
