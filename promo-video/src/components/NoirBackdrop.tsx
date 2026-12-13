import type React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { BEAT_FRAMES, PALETTE } from "../theme";

type Props = {
  readonly showCity?: boolean;
  readonly showRays?: boolean;
  readonly spotIntensity?: number;
  readonly redTint?: number;
};

const DUST_MOTES = Array.from({ length: 24 }, (_, i) => ({
  xPct: ((i * 37 + 11) % 94) + 3,
  yPct: ((i * 53 + 17) % 88) + 6,
  size: 2 + (i % 4) * 1.1,
  speedX: ((i % 5) - 2) * 0.25,
  speedY: -0.35 - (i % 4) * 0.14,
  phase: i * 0.85,
}));

export const NoirBackdrop: React.FC<Props> = ({
  showCity = true,
  showRays = true,
  spotIntensity = 1,
  redTint = 0,
}) => {
  const frame = useCurrentFrame();
  const { width, height } = useVideoConfig();
  const isPortrait = height > width;

  // Subtle 120 BPM jazz pulse on the overhead brass lamp
  const beatPhase = (frame % BEAT_FRAMES) / BEAT_FRAMES;
  const beatPulse = Math.exp(-beatPhase * 4.2);
  const cityShiftX = interpolate(frame, [0, 300], [0, -28], {
    extrapolateRight: "extend",
  });
  const rayRotate = interpolate(frame, [0, 600], [-6, 8], {
    extrapolateRight: "extend",
  });

  return (
    <AbsoluteFill
      style={{
        backgroundColor: PALETTE.obsidian,
        overflow: "hidden",
      }}
    >
      {/* Emerald velvet felt gradient */}
      <AbsoluteFill
        style={{
          background:
            "radial-gradient(ellipse 85% 75% at 50% 42%, #134032 0%, #092019 48%, #040B09 100%)",
        }}
      />

      {/* Optional crimson tension glow during Bluff reveal */}
      {redTint > 0 ? (
        <AbsoluteFill
          style={{
            background:
              "radial-gradient(circle at 50% 48%, rgba(217,54,68,0.45) 0%, rgba(110,19,30,0.25) 45%, transparent 78%)",
            opacity: redTint,
          }}
        />
      ) : null}

      {/* Distant Art Deco skyline */}
      {showCity ? (
        <AbsoluteFill
          style={{
            opacity: 0.28,
            justifyContent: "flex-end",
            alignItems: "center",
          }}
        >
          <Img
            src={staticFile("assets/table_city.webp")}
            style={{
              width: isPortrait ? "210%" : "116%",
              height: isPortrait ? "34%" : "42%",
              objectFit: "cover",
              objectPosition: "bottom center",
              translate: `${cityShiftX}px 18px`,
              filter: "saturate(0.9) contrast(1.1)",
            }}
          />
        </AbsoluteFill>
      ) : null}

      {/* Rotating warm light rays */}
      {showRays ? (
        <AbsoluteFill
          style={{
            justifyContent: "center",
            alignItems: "center",
            opacity: (0.14 + beatPulse * 0.05) * spotIntensity,
            mixBlendMode: "screen",
          }}
        >
          <Img
            src={staticFile("assets/rays.svg")}
            style={{
              width: Math.max(width, height) * 1.3,
              height: Math.max(width, height) * 1.3,
              rotate: `${rayRotate}deg`,
              opacity: 0.7,
            }}
          />
        </AbsoluteFill>
      ) : null}

      {/* Overhead smoky amber club lamp glow */}
      <AbsoluteFill
        style={{
          background: `radial-gradient(ellipse ${isPortrait ? "90% 48%" : "62% 52%"} at 50% 12%, rgba(245, 199, 107, ${(0.24 + beatPulse * 0.05) * spotIntensity}) 0%, rgba(226, 184, 94, ${0.07 * spotIntensity}) 42%, transparent 72%)`,
          pointerEvents: "none",
        }}
      />

      {/* Floating golden dust motes */}
      <AbsoluteFill style={{ pointerEvents: "none" }}>
        {DUST_MOTES.map((m, idx) => {
          const x = (m.xPct + frame * m.speedX * 0.06 + 100) % 100;
          const y = (m.yPct + frame * m.speedY * 0.07 + 100) % 100;
          const alpha = 0.18 + 0.24 * Math.sin(frame * 0.07 + m.phase);
          return (
            <div
              key={idx}
              style={{
                position: "absolute",
                left: `${x}%`,
                top: `${y}%`,
                width: m.size,
                height: m.size,
                borderRadius: "50%",
                backgroundColor: PALETTE.goldLight,
                opacity: Math.max(0.04, alpha),
                boxShadow: "0 0 8px rgba(255,241,194,0.65)",
              }}
            />
          );
        })}
      </AbsoluteFill>

      {/* Deep theatrical vignette */}
      <AbsoluteFill
        style={{
          background:
            "radial-gradient(ellipse 84% 80% at 50% 50%, transparent 48%, rgba(2,6,5,0.65) 82%, rgba(1,4,3,0.92) 100%)",
          pointerEvents: "none",
        }}
      />

      {/* Thin Art Deco gold inset frame */}
      <div
        style={{
          position: "absolute",
          inset: isPortrait ? 26 : 30,
          border: "1px solid rgba(226, 184, 94, 0.28)",
          borderRadius: 16,
          boxShadow: "inset 0 0 0 1px rgba(255, 241, 194, 0.06)",
          pointerEvents: "none",
        }}
      />
    </AbsoluteFill>
  );
};
