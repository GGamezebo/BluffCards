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
  PALETTE,
  SANS_FONT,
  SERIF_FONT,
} from "../theme";

export const Scene5LogoOutro: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width, height, durationInFrames } = useVideoConfig();
  const isPortrait = height > width;

  const logoSpring = spring({
    frame: Math.max(0, frame - 8),
    fps,
    config: { damping: 18, stiffness: 120 },
  });

  const titleSpring = spring({
    frame: Math.max(0, frame - 22),
    fps,
    config: { damping: 20, stiffness: 105 },
  });

  const ctaSpring = spring({
    frame: Math.max(0, frame - 48),
    fps,
    config: { damping: 22, stiffness: 110 },
  });

  // Gentle gold shimmer sweep across the title
  const shineX = interpolate(frame, [35, 110], [-30, 130], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // Soft fade to deep club black at very end
  const endFade = interpolate(
    frame,
    [durationInFrames - 20, durationInFrames - 1],
    [1, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    }
  );

  return (
    <AbsoluteFill style={{ opacity: endFade }}>
      <NoirBackdrop showCity showRays spotIntensity={1.15} />

      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          paddingLeft: 80,
          paddingRight: 80,
        }}
      >
        {/* 3-Card Ace of Spades Fan Logo */}
        <div
          style={{
            scale: `${0.72 + 0.28 * logoSpring}`,
            opacity: logoSpring,
            marginBottom: isPortrait ? 38 : 28,
            filter: "drop-shadow(0 24px 55px rgba(0,0,0,0.85))",
          }}
        >
          <Img
            src={staticFile("assets/logo_fan.svg")}
            style={{
              width: isPortrait ? 250 : 230,
              height: "auto",
            }}
          />
        </div>

        {/* Game Title */}
        <div
          style={{
            position: "relative",
            opacity: titleSpring,
            translate: `0px ${(1 - titleSpring) * 26}px`,
          }}
        >
          <h1
            style={{
              margin: 0,
              fontFamily: SERIF_FONT,
              fontWeight: 800,
              fontSize: isPortrait ? 124 : 132,
              lineHeight: 0.96,
              letterSpacing: "0.02em",
              textAlign: "center",
              backgroundImage: `linear-gradient(110deg, #E2B85E 0%, #FFF5D2 ${Math.max(15, shineX - 12)}%, #FFFFFF ${shineX}%, #E7BE67 ${Math.min(85, shineX + 14)}%, #B88435 100%)`,
              WebkitBackgroundClip: "text",
              WebkitTextFillColor: "transparent",
              filter: "drop-shadow(0 6px 24px rgba(0,0,0,0.75))",
            }}
          >
            BluffCards
          </h1>
        </div>

        {/* Crest Divider */}
        <Img
          src={staticFile("assets/crest.svg")}
          style={{
            width: isPortrait ? 320 : 340,
            height: "auto",
            marginTop: 22,
            marginBottom: 22,
            opacity: ctaSpring,
          }}
        />

        {/* Subtitle */}
        <div
          style={{
            fontFamily: SANS_FONT,
            fontWeight: 700,
            fontSize: isPortrait ? 32 : 30,
            letterSpacing: "0.24em",
            color: PALETTE.ivory,
            textAlign: "center",
            opacity: ctaSpring,
            translate: `0px ${(1 - ctaSpring) * 18}px`,
          }}
        >
          ВЕРЮ — НЕ ВЕРЮ · ОДНА КАРТА
        </div>

        {/* Gold CTA Pill */}
        <div
          style={{
            marginTop: isPortrait ? 46 : 36,
            padding: isPortrait ? "20px 56px" : "18px 54px",
            borderRadius: 999,
            background:
              "linear-gradient(180deg, #FFF1C2 0%, #E2B85E 50%, #B37E2E 100%)",
            border: "2px solid #FFF5D2",
            boxShadow:
              "0 18px 50px rgba(0,0,0,0.75), 0 0 36px rgba(226,184,94,0.4)",
            opacity: ctaSpring,
            scale: `${0.9 + 0.1 * ctaSpring}`,
          }}
        >
          <span
            style={{
              fontFamily: SANS_FONT,
              fontWeight: 800,
              fontSize: isPortrait ? 28 : 26,
              letterSpacing: "0.2em",
              color: "#1B1104",
            }}
          >
            БЛЕФУЙ · ПРОВЕРЯЙ · ПОБЕЖДАЙ
          </span>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
