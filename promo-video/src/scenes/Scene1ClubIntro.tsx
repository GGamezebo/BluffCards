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

export const Scene1ClubIntro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const isPortrait = height > width;

  const heroScale = interpolate(frame, [0, 180], [1.09, 1.0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_LUXURY,
  });
  const heroOpacity = interpolate(frame, [0, 22], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const eyebrowSpring = spring({
    frame: Math.max(0, frame - 22),
    fps,
    config: { damping: 24, stiffness: 110 },
  });
  const titleSpring = spring({
    frame: Math.max(0, frame - 45),
    fps,
    config: { damping: 22, stiffness: 95 },
  });
  const subSpring = spring({
    frame: Math.max(0, frame - 90),
    fps,
    config: { damping: 24, stiffness: 100 },
  });

  return (
    <AbsoluteFill>
      <NoirBackdrop showCity showRays spotIntensity={1.05} />

      {/* Framed Noir Trio Artwork */}
      <AbsoluteFill
        style={{
          justifyContent: isPortrait ? "flex-start" : "center",
          alignItems: "center",
          paddingTop: isPortrait ? 140 : 0,
        }}
      >
        <div
          style={{
            width: isPortrait ? 920 : 1480,
            height: isPortrait ? 780 : 540,
            borderRadius: 24,
            overflow: "hidden",
            position: "relative",
            border: "2px solid rgba(226, 184, 94, 0.55)",
            boxShadow:
              "0 35px 90px rgba(0,0,0,0.85), 0 0 60px rgba(226,184,94,0.16)",
            opacity: heroOpacity,
            translate: isPortrait ? "0px 0px" : "0px -95px",
          }}
        >
          <Img
            src={staticFile("assets/hero.webp")}
            style={{
              width: "100%",
              height: "100%",
              objectFit: "cover",
              objectPosition: "50% 25%",
              scale: `${heroScale}`,
              filter: "contrast(1.06) saturate(1.05)",
            }}
          />
          {/* Moody gradient bottom fade for crisp typography */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              background:
                "linear-gradient(180deg, rgba(4,10,8,0.18) 0%, rgba(4,10,8,0.08) 45%, rgba(4,10,8,0.86) 100%)",
            }}
          />
        </div>
      </AbsoluteFill>

      {/* Typography Block */}
      <AbsoluteFill
        style={{
          justifyContent: "flex-end",
          alignItems: "center",
          paddingBottom: isPortrait ? 250 : 88,
          paddingLeft: 80,
          paddingRight: 80,
        }}
      >
        {/* Eyebrow with Art Deco crest */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 12,
            opacity: eyebrowSpring,
            translate: `0px ${(1 - eyebrowSpring) * 26}px`,
            marginBottom: 18,
          }}
        >
          <Img
            src={staticFile("assets/crest.svg")}
            style={{ width: isPortrait ? 240 : 280, height: "auto" }}
          />
          <span
            style={{
              fontFamily: SANS_FONT,
              fontWeight: 700,
              fontSize: isPortrait ? 26 : 24,
              letterSpacing: "0.34em",
              color: PALETTE.goldMain,
              textTransform: "uppercase",
            }}
          >
            Закрытый карточный клуб
          </span>
        </div>

        {/* Main Hero Quote */}
        <h1
          style={{
            margin: 0,
            fontFamily: SERIF_FONT,
            fontWeight: 800,
            fontSize: isPortrait ? 86 : 94,
            lineHeight: 1.04,
            textAlign: "center",
            opacity: titleSpring,
            translate: `0px ${(1 - titleSpring) * 34}px`,
            ...GOLD_TEXT_STYLE,
          }}
        >
          У каждого своя правда.
        </h1>

        {/* Sub-tagline */}
        <div
          style={{
            marginTop: 26,
            padding: "12px 30px",
            borderRadius: 999,
            backgroundColor: "rgba(7, 24, 19, 0.85)",
            border: "1px solid rgba(226, 184, 94, 0.42)",
            boxShadow: "0 12px 32px rgba(0,0,0,0.65)",
            opacity: subSpring,
            translate: `0px ${(1 - subSpring) * 22}px`,
          }}
        >
          <span
            style={{
              fontFamily: SANS_FONT,
              fontWeight: 600,
              fontSize: isPortrait ? 26 : 24,
              letterSpacing: "0.14em",
              color: PALETTE.ivory,
            }}
          >
            БЛЕФ · ИНТРИГА · БОЛЬШИЕ СТАВКИ
          </span>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
