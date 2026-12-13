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
import { PlayingCard } from "../components/PlayingCard";
import { RankStrip } from "../components/RankStrip";
import {
  EASE_LUXURY,
  GOLD_TEXT_STYLE,
  PALETTE,
  SANS_FONT,
  SERIF_FONT,
} from "../theme";

const PLAYERS = [
  { name: "Ира", img: "assets/portraits/ira.webp", cards: 5, minuses: 1, active: false },
  { name: "Олег", img: "assets/portraits/oleg.webp", cards: 4, minuses: 0, active: false },
  { name: "Маша", img: "assets/portraits/masha.webp", cards: 3, minuses: 1, active: true },
] as const;

export const Scene2TheBluff: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const isPortrait = height > width;

  // Staggered entrance of the 3 claimed cards ("Три короля")
  const card0 = spring({
    frame: Math.max(0, frame - 24),
    fps,
    config: { damping: 16, stiffness: 180 },
  });
  const card1 = spring({
    frame: Math.max(0, frame - 30),
    fps,
    config: { damping: 16, stiffness: 180 },
  });
  const card2 = spring({
    frame: Math.max(0, frame - 36),
    fps,
    config: { damping: 16, stiffness: 180 },
  });

  const claimBubble = spring({
    frame: Math.max(0, frame - 42),
    fps,
    config: { damping: 20, stiffness: 140 },
  });

  // At f140, highlight the unique rule: ONLY ONE card is checked!
  const focusProgress = interpolate(frame, [135, 168], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: EASE_LUXURY,
  });

  const ruleBadge = spring({
    frame: Math.max(0, frame - 150),
    fps,
    config: { damping: 20, stiffness: 130 },
  });

  const headlineFirst = spring({
    frame: Math.max(0, frame - 52),
    fps,
    config: { damping: 22, stiffness: 120 },
  });

  const headlineSecond = spring({
    frame: Math.max(0, frame - 92),
    fps,
    config: { damping: 22, stiffness: 120 },
  });

  const cardW = isPortrait ? 190 : 205;
  const cardH = Math.round(cardW * 1.4);

  return (
    <AbsoluteFill>
      <NoirBackdrop showCity={false} showRays spotIntensity={0.9} />

      {/* Oval Emerald Club Table Outline */}
      <div
        style={{
          position: "absolute",
          left: isPortrait ? 55 : 160,
          right: isPortrait ? 55 : 160,
          top: isPortrait ? 310 : 205,
          bottom: isPortrait ? 240 : 120,
          borderRadius: 999,
          background:
            "radial-gradient(ellipse at 50% 45%, #164838 0%, #0D2D23 58%, #071913 100%)",
          border: "4px solid rgba(185, 140, 64, 0.55)",
          boxShadow:
            "inset 0 0 80px rgba(0,0,0,0.72), 0 30px 90px rgba(0,0,0,0.8)",
        }}
      />

      {/* Top UI: 13-Rank Strip + Players */}
      <AbsoluteFill
        style={{
          alignItems: "center",
          paddingTop: isPortrait ? 85 : 54,
        }}
      >
        <RankStrip activeRank="К" deadRanks={["2", "3"]} compact={isPortrait} />

        {/* Opponent Portraits Row */}
        <div
          style={{
            display: "flex",
            gap: isPortrait ? 44 : 84,
            marginTop: isPortrait ? 34 : 24,
          }}
        >
          {PLAYERS.map((p, idx) => {
            const enter = spring({
              frame: Math.max(0, frame - idx * 6),
              fps,
              config: { damping: 22, stiffness: 130 },
            });
            return (
              <div
                key={p.name}
                style={{
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: 8,
                  opacity: enter,
                  translate: `0px ${(1 - enter) * 20}px`,
                }}
              >
                <div
                  style={{
                    width: isPortrait ? 116 : 112,
                    height: isPortrait ? 116 : 112,
                    borderRadius: "50%",
                    overflow: "hidden",
                    border: p.active
                      ? "3.5px solid #FFF1C2"
                      : "2px solid rgba(226,184,94,0.5)",
                    boxShadow: p.active
                      ? "0 0 28px rgba(245,199,107,0.72)"
                      : "0 10px 24px rgba(0,0,0,0.65)",
                  }}
                >
                  <Img
                    src={staticFile(p.img)}
                    style={{
                      width: "100%",
                      height: "100%",
                      objectFit: "cover",
                      objectPosition: "center top",
                    }}
                  />
                </div>
                <div
                  style={{
                    padding: "4px 14px",
                    borderRadius: 999,
                    backgroundColor: p.active
                      ? "rgba(185, 140, 64, 0.25)"
                      : "rgba(4, 10, 8, 0.82)",
                    border: p.active
                      ? "1px solid rgba(255, 241, 194, 0.7)"
                      : "1px solid rgba(226, 184, 94, 0.25)",
                    display: "flex",
                    alignItems: "center",
                    gap: 10,
                  }}
                >
                  <span
                    style={{
                      fontFamily: SANS_FONT,
                      fontWeight: 700,
                      fontSize: 18,
                      color: p.active ? PALETTE.goldLight : PALETTE.ivory,
                    }}
                  >
                    {p.name}
                  </span>
                  <span
                    style={{
                      fontFamily: SANS_FONT,
                      fontWeight: 600,
                      fontSize: 16,
                      color: PALETTE.goldMain,
                    }}
                  >
                    {p.cards}к · −{p.minuses}
                  </span>
                </div>
              </div>
            );
          })}
        </div>
      </AbsoluteFill>

      {/* Center Felt: Claim + 3 Face-Down Cards */}
      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          paddingTop: isPortrait ? 150 : 148,
        }}
      >
        {/* Speech Plaque: Маша — "Три короля" */}
        <div
          style={{
            marginBottom: isPortrait ? 46 : 38,
            padding: "12px 34px",
            borderRadius: 999,
            background:
              "linear-gradient(180deg, rgba(20,35,42,0.94) 0%, rgba(5,10,10,0.96) 100%)",
            border: "1.5px solid rgba(226, 184, 94, 0.7)",
            boxShadow: "0 14px 36px rgba(0,0,0,0.7)",
            opacity: claimBubble * interpolate(focusProgress, [0, 0.45], [1, 0], { extrapolateRight: "clamp" }),
            translate: `0px ${-focusProgress * 22}px`,
            scale: `${0.85 + 0.15 * claimBubble}`,
          }}
        >
          <span
            style={{
              fontFamily: SERIF_FONT,
              fontWeight: 700,
              fontSize: isPortrait ? 38 : 34,
              color: PALETTE.goldLight,
            }}
          >
            Маша: «Три короля»
          </span>
        </div>

        {/* 3-Card Packet */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
            gap: isPortrait ? 24 : 30,
            position: "relative",
          }}
        >
          {/* Left card */}
          <div
            style={{
              opacity: interpolate(focusProgress, [0, 1], [1, 0.32]) * card0,
              translate: `${interpolate(card0, [0, 1], [-120, 0])}px ${interpolate(card0, [0, 1], [160, 8])}px`,
              rotate: "-7deg",
            }}
          >
            <PlayingCard width={cardW} height={cardH} claimLabel="К" />
          </div>

          {/* Center card (chosen for check!) */}
          <div
            style={{
              position: "relative",
              opacity: card1,
              translate: `0px ${interpolate(card1, [0, 1], [180, 0]) - focusProgress * 32}px`,
              scale: `${1 + focusProgress * 0.14}`,
              zIndex: 4,
            }}
          >
            <PlayingCard
              width={cardW}
              height={cardH}
              claimLabel="К"
              highlighted={focusProgress > 0.2}
              glowColor={PALETTE.goldLight}
            />
            {/* Golden selection ring */}
            {focusProgress > 0.05 ? (
              <div
                style={{
                  position: "absolute",
                  inset: -14,
                  borderRadius: cardW * 0.12,
                  border: "2.5px dashed rgba(255, 241, 194, 0.9)",
                  opacity: focusProgress,
                  boxShadow: "0 0 36px rgba(245, 199, 107, 0.55)",
                  pointerEvents: "none",
                }}
              />
            ) : null}
          </div>

          {/* Right card */}
          <div
            style={{
              opacity: interpolate(focusProgress, [0, 1], [1, 0.32]) * card2,
              translate: `${interpolate(card2, [0, 1], [120, 0])}px ${interpolate(card2, [0, 1], [160, 8])}px`,
              rotate: "7deg",
            }}
          >
            <PlayingCard width={cardW} height={cardH} claimLabel="К" />
          </div>
        </div>
      </AbsoluteFill>

      {/* Bottom Dramatic Copy */}
      <AbsoluteFill
        style={{
          justifyContent: "flex-end",
          alignItems: "center",
          paddingBottom: isPortrait ? 140 : 54,
          paddingLeft: 80,
          paddingRight: 80,
        }}
      >
        {focusProgress < 0.35 ? (
          <div
            style={{
              display: "flex",
              flexDirection: isPortrait ? "column" : "row",
              alignItems: "center",
              gap: isPortrait ? 8 : 26,
            }}
          >
            <span
              style={{
                fontFamily: SERIF_FONT,
                fontWeight: 800,
                fontSize: isPortrait ? 64 : 62,
                opacity: headlineFirst,
                translate: `0px ${(1 - headlineFirst) * 20}px`,
                color: PALETTE.ivory,
              }}
            >
              Правда —
            </span>
            <span
              style={{
                fontFamily: SERIF_FONT,
                fontWeight: 800,
                fontSize: isPortrait ? 68 : 66,
                opacity: headlineSecond,
                translate: `0px ${(1 - headlineSecond) * 20}px`,
                ...GOLD_TEXT_STYLE,
              }}
            >
              или идеальный блеф?
            </span>
          </div>
        ) : (
          <div
            style={{
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: 10,
              opacity: ruleBadge,
              translate: `0px ${(1 - ruleBadge) * 24}px`,
            }}
          >
            <span
              style={{
                fontFamily: SANS_FONT,
                fontWeight: 700,
                fontSize: isPortrait ? 24 : 22,
                letterSpacing: "0.24em",
                color: PALETTE.goldMain,
              }}
            >
              УНИКАЛЬНОЕ ПРАВИЛО
            </span>
            <span
              style={{
                fontFamily: SERIF_FONT,
                fontWeight: 800,
                fontSize: isPortrait ? 60 : 62,
                textAlign: "center",
                ...GOLD_TEXT_STYLE,
              }}
            >
              Проверяется ровно ОДНА карта
            </span>
          </div>
        )}
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
