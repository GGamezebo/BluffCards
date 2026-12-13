import type React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { NoirBackdrop } from "../components/NoirBackdrop";
import { PlayingCard } from "../components/PlayingCard";
import {
  EASE_LUXURY,
  EASE_OUT_EXPO,
  GOLD_TEXT_STYLE,
  PALETTE,
  SANS_FONT,
  SERIF_FONT,
} from "../theme";

export const Scene3RevealClimax: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const isPortrait = height > width;

  // Phase A (0..75): Suspense zoom + 3D flip at frame 55..75 (beat 16.0s!)
  const tensionZoom = interpolate(frame, [0, 56], [0.95, 1.15], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_LUXURY,
  });

  // Micro-tremble right before flip (frames 36..56)
  const tremble =
    frame >= 36 && frame < 58
      ? Math.sin(frame * 2.7) * interpolate(frame, [36, 56], [1, 5])
      : 0;

  // Dramatic 3D card flip across frames 56..76
  const flipProgress = interpolate(frame, [56, 76], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_OUT_EXPO,
  });

  // Phase B (75..155): BLUFF SLAM!
  const bluffHit = spring({
    frame: Math.max(0, frame - 75),
    fps,
    config: { damping: 12, stiffness: 260 },
  });

  // Camera impact recoil on frame 75..92
  const impactShakeX =
    frame >= 75 && frame < 94
      ? Math.sin((frame - 75) * 2.5) * Math.exp(-(frame - 75) * 0.22) * 18
      : 0;
  const impactShakeY =
    frame >= 75 && frame < 94
      ? Math.cos((frame - 75) * 3.1) * Math.exp(-(frame - 75) * 0.22) * 12
      : 0;

  // Crimson shockwave ring
  const shockScale = interpolate(frame, [75, 118], [0.3, 2.5], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_OUT_EXPO,
  });
  const shockOpacity = interpolate(frame, [75, 118], [0.85, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const redTint = interpolate(frame, [74, 82, 145, 165], [0, 0.9, 0.55, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Phase C (155..240): 4-of-a-kind minus mechanic!
  const phaseC = interpolate(frame, [150, 170], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_LUXURY,
  });

  const cardW = isPortrait ? 250 : 250;
  const cardH = Math.round(cardW * 1.4);

  return (
    <AbsoluteFill
      style={{
        translate: `${impactShakeX}px ${impactShakeY}px`,
      }}
    >
      <NoirBackdrop showCity={false} showRays spotIntensity={1.15} redTint={redTint} />

      {/* Crimson Shockwave on Bluff Reveal */}
      {frame >= 75 && frame <= 122 ? (
        <AbsoluteFill
          style={{
            justifyContent: "center",
            alignItems: "center",
            pointerEvents: "none",
          }}
        >
          <div
            style={{
              width: 480,
              height: 480,
              borderRadius: "50%",
              border: `6px solid ${PALETTE.crimson}`,
              boxShadow: `0 0 60px ${PALETTE.crimson}`,
              scale: `${shockScale}`,
              opacity: shockOpacity,
            }}
          />
        </AbsoluteFill>
      ) : null}

      {/* Phase A & B: Single Card Flip + БЛЕФ! Stamp */}
      {phaseC < 0.98 ? (
        <AbsoluteFill
          style={{
            justifyContent: "center",
            alignItems: "center",
            opacity: 1 - phaseC,
          }}
        >
          {/* Top suspense label */}
          {frame < 75 ? (
            <div
              style={{
                position: "absolute",
                top: isPortrait ? 220 : 90,
                padding: "10px 30px",
                borderRadius: 999,
                backgroundColor: "rgba(4,10,8,0.8)",
                border: "1px solid rgba(226,184,94,0.4)",
              }}
            >
              <span
                style={{
                  fontFamily: SANS_FONT,
                  fontWeight: 700,
                  fontSize: isPortrait ? 28 : 24,
                  letterSpacing: "0.22em",
                  color: PALETTE.goldLight,
                }}
              >
                ЗАЯВЛЕНО: КОРОЛЬ · ВСКРЫВАЕМ…
              </span>
            </div>
          ) : null}

          {/* Hero Flipping Card (K? -> 2♣) */}
          <div
            style={{
              scale: `${frame < 75 ? tensionZoom : 1.04}`,
              translate: `${tremble}px ${isPortrait ? 10 : 18}px`,
            }}
          >
            <PlayingCard
              width={cardW}
              height={cardH}
              flipProgress={flipProgress}
              claimLabel="К"
              rank="2"
              suit="club"
              highlighted
              glowColor={frame >= 75 ? PALETTE.crimson : PALETTE.goldLight}
            />
          </div>

          {/* BLUFF STAMP! */}
          {frame >= 75 ? (
            <div
              style={{
                position: "absolute",
                top: isPortrait ? 260 : 80,
                padding: "12px 48px",
                borderRadius: 14,
                border: `5px solid ${PALETTE.crimson}`,
                backgroundColor: "rgba(18, 4, 7, 0.9)",
                boxShadow:
                  "0 20px 60px rgba(0,0,0,0.85), 0 0 40px rgba(217,54,68,0.55)",
                rotate: "-5deg",
                scale: `${interpolate(bluffHit, [0, 1], [1.9, 1])}`,
                opacity: bluffHit,
              }}
            >
              <span
                style={{
                  fontFamily: SERIF_FONT,
                  fontWeight: 800,
                  fontSize: isPortrait ? 92 : 84,
                  letterSpacing: "0.08em",
                  color: "#FF5C6C",
                  textShadow: "0 4px 20px rgba(217,54,68,0.8)",
                }}
              >
                БЛЕФ!
              </span>
            </div>
          ) : null}

          {/* Outcome caption */}
          {frame >= 78 ? (
            <div
              style={{
                position: "absolute",
                bottom: isPortrait ? 240 : 66,
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                gap: 10,
                padding: "16px 40px",
                borderRadius: 18,
                backgroundColor: "rgba(4, 10, 8, 0.82)",
                border: "1px solid rgba(226, 184, 94, 0.35)",
                boxShadow: "0 16px 42px rgba(0,0,0,0.75)",
                opacity: interpolate(frame, [78, 88], [0, 1], {
                  extrapolateLeft: "clamp",
                  extrapolateRight: "clamp",
                }),
              }}
            >
              <span
                style={{
                  fontFamily: SERIF_FONT,
                  fontWeight: 800,
                  fontSize: isPortrait ? 58 : 56,
                  textAlign: "center",
                  ...GOLD_TEXT_STYLE,
                }}
              >
                Стопку забирает Маша
              </span>
              <span
                style={{
                  fontFamily: SANS_FONT,
                  fontWeight: 700,
                  fontSize: isPortrait ? 28 : 26,
                  color: PALETTE.ivory,
                  letterSpacing: "0.14em",
                }}
              >
                +9 КАРТ В РУКУ · ОДНА ОШИБКА РЕШАЕТ ВСЁ
              </span>
            </div>
          ) : null}
        </AbsoluteFill>
      ) : null}

      {/* Phase C: 4 of a Kind -> -1 Point */}
      {phaseC > 0.02 ? (
        <AbsoluteFill
          style={{
            justifyContent: "center",
            alignItems: "center",
            opacity: phaseC,
            paddingLeft: 80,
            paddingRight: 80,
          }}
        >
          <div
            style={{
              display: "flex",
              gap: isPortrait ? -34 : 18,
              marginBottom: isPortrait ? 56 : 44,
              translate: `0px ${isPortrait ? -40 : -30}px`,
            }}
          >
            {(["spade", "heart", "club", "diamond"] as const).map((suit, i) => {
              const s = spring({
                frame: Math.max(0, frame - (158 + i * 5)),
                fps,
                config: { damping: 16, stiffness: 180 },
              });
              const fanRot = (i - 1.5) * 8;
              return (
                <div
                  key={suit}
                  style={{
                    scale: `${0.75 + 0.25 * s}`,
                    opacity: s,
                    rotate: `${fanRot}deg`,
                    translate: `0px ${Math.abs(i - 1.5) * 10}px`,
                  }}
                >
                  <PlayingCard
                    width={isPortrait ? 165 : 175}
                    height={isPortrait ? 231 : 245}
                    faceUp
                    rank="Д"
                    suit={suit}
                    highlighted
                    glowColor={PALETTE.goldMain}
                  />
                </div>
              );
            })}
          </div>

          <div
            style={{
              position: "absolute",
              bottom: isPortrait ? 240 : 86,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 12,
            }}
          >
            <div
              style={{
                padding: "8px 26px",
                borderRadius: 999,
                backgroundColor: "rgba(217, 54, 68, 0.2)",
                border: `1.5px solid ${PALETTE.crimson}`,
              }}
            >
              <span
                style={{
                  fontFamily: SANS_FONT,
                  fontWeight: 800,
                  fontSize: isPortrait ? 28 : 26,
                  color: "#FF7582",
                  letterSpacing: "0.14em",
                }}
              >
                ЧЕТВЁРКА ОДНОГО НОМИНАЛА → −1 ОЧКО
              </span>
            </div>
            <span
              style={{
                fontFamily: SERIF_FONT,
                fontWeight: 800,
                fontSize: isPortrait ? 60 : 62,
                textAlign: "center",
                ...GOLD_TEXT_STYLE,
              }}
            >
              Переводи блеф. Сбрасывай руку.
            </span>
          </div>
        </AbsoluteFill>
      ) : null}
    </AbsoluteFill>
  );
};
