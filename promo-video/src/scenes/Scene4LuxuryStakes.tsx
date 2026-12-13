import type React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { NoirBackdrop } from "../components/NoirBackdrop";
import {
  EASE_LUXURY,
  GOLD_TEXT_STYLE,
  PALETTE,
  SANS_FONT,
  SERIF_FONT,
} from "../theme";

const HIGH_STAKES_FACES = [
  "assets/portraits/boss.webp",
  "assets/portraits/veil.webp",
  "assets/portraits/fedora.webp",
  "assets/portraits/shades.webp",
] as const;

export const Scene4LuxuryStakes: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const isPortrait = height > width;

  // Smooth split between masked femme fatale (0..60) & golden trophy (60..120)
  const secondBeat = interpolate(frame, [54, 66], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_LUXURY,
  });

  const potValue = Math.round(
    interpolate(frame, [8, 90], [1015, 3000], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: EASE_LUXURY,
    })
  );

  const cardEnter = spring({
    frame,
    fps,
    config: { damping: 20, stiffness: 130 },
  });

  return (
    <AbsoluteFill>
      <NoirBackdrop showCity showRays spotIntensity={1.1} />

      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          paddingLeft: 80,
          paddingRight: 80,
        }}
      >
        {/* Top Chip Counter Pill */}
        <div
          style={{
            position: "absolute",
            top: isPortrait ? 140 : 68,
            display: "flex",
            alignItems: "center",
            gap: 16,
            padding: "12px 32px",
            borderRadius: 999,
            backgroundColor: "rgba(4,10,8,0.86)",
            border: "1.5px solid rgba(226,184,94,0.65)",
            boxShadow: "0 14px 40px rgba(0,0,0,0.7)",
          }}
        >
          <Img src={staticFile("assets/chip.svg")} style={{ width: 38, height: 38 }} />
          <span
            style={{
              fontFamily: SANS_FONT,
              fontWeight: 700,
              fontSize: isPortrait ? 24 : 22,
              letterSpacing: "0.14em",
              color: PALETTE.ivory,
            }}
          >
            КЛУБ ПРОФИ · БАНК
          </span>
          <span
            style={{
              fontFamily: SERIF_FONT,
              fontWeight: 800,
              fontSize: isPortrait ? 38 : 36,
              color: PALETTE.goldLight,
            }}
          >
            {potValue.toLocaleString("ru-RU")}
          </span>
        </div>

        {/* Center Visual Card: Masked Lady -> Golden Trophy */}
        <div
          style={{
            width: isPortrait ? 840 : 1080,
            height: isPortrait ? 780 : 520,
            borderRadius: 24,
            overflow: "hidden",
            position: "relative",
            border: "2px solid rgba(226, 184, 94, 0.58)",
            boxShadow:
              "0 35px 90px rgba(0,0,0,0.85), 0 0 65px rgba(226,184,94,0.2)",
            scale: `${0.94 + 0.06 * cardEnter}`,
          }}
        >
          {/* Beat 1: Masked Femme Fatale */}
          <Img
            src={staticFile("assets/tournaments_door.webp")}
            style={{
              position: "absolute",
              inset: 0,
              width: "100%",
              height: "100%",
              objectFit: "cover",
              opacity: 1 - secondBeat,
              scale: `${interpolate(frame, [0, 60], [1.08, 1.0], {
                extrapolateRight: "clamp",
              })}`,
            }}
          />

          {/* Beat 2: Golden Art Deco Trophy */}
          <Img
            src={staticFile("assets/trophy.webp")}
            style={{
              position: "absolute",
              inset: 0,
              width: "100%",
              height: "100%",
              objectFit: "cover",
              opacity: secondBeat,
              scale: `${interpolate(frame, [55, 120], [1.1, 1.0], {
                extrapolateLeft: "clamp",
                extrapolateRight: "clamp",
              })}`,
            }}
          />

          <div
            style={{
              position: "absolute",
              inset: 0,
              background:
                "linear-gradient(180deg, rgba(4,10,8,0.12) 0%, rgba(4,10,8,0.82) 100%)",
            }}
          />

          {/* Portraits strip floating on lower-left */}
          <div
            style={{
              position: "absolute",
              bottom: 26,
              left: 32,
              display: "flex",
              alignItems: "center",
            }}
          >
            {HIGH_STAKES_FACES.map((src, i) => (
              <div
                key={src}
                style={{
                  width: 78,
                  height: 78,
                  borderRadius: "50%",
                  overflow: "hidden",
                  border: "2px solid #E2B85E",
                  marginLeft: i === 0 ? 0 : -18,
                  boxShadow: "0 8px 20px rgba(0,0,0,0.75)",
                }}
              >
                <Img
                  src={staticFile(src)}
                  style={{ width: "100%", height: "100%", objectFit: "cover" }}
                />
              </div>
            ))}
            <span
              style={{
                marginLeft: 18,
                fontFamily: SANS_FONT,
                fontWeight: 700,
                fontSize: 20,
                letterSpacing: "0.14em",
                color: PALETTE.goldLight,
              }}
            >
              2–10 ИГРОКОВ · НА ВЫЛЕТ
            </span>
          </div>
        </div>

        {/* Bottom Headline */}
        <div
          style={{
            position: "absolute",
            bottom: isPortrait ? 170 : 66,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 10,
          }}
        >
          <h2
            style={{
              margin: 0,
              fontFamily: SERIF_FONT,
              fontWeight: 800,
              fontSize: isPortrait ? 72 : 76,
              textAlign: "center",
              ...GOLD_TEXT_STYLE,
            }}
          >
            {secondBeat < 0.5 ? "Холодный взгляд. Горячий банк." : "Ложь. Роскошь. Джаз."}
          </h2>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
