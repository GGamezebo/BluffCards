import type React from "react";
import { Img, interpolate, staticFile } from "remotion";
import { PALETTE, SANS_FONT, SERIF_FONT } from "../theme";

export type Suit = "spade" | "heart" | "diamond" | "club";

type Props = {
  readonly width: number;
  readonly height: number;
  readonly faceUp?: boolean;
  readonly flipProgress?: number; // 0 = back, 1 = face
  readonly rank?: string;
  readonly suit?: Suit;
  readonly claimLabel?: string; // e.g. "K" + "?" shown on face-down bluff packet
  readonly goldBack?: boolean;
  readonly highlighted?: boolean;
  readonly glowColor?: string;
  readonly style?: React.CSSProperties;
};

const SUIT_ASSET: Record<Suit, string> = {
  spade: "assets/spade.svg",
  heart: "assets/heart.svg",
  diamond: "assets/diamond.svg",
  club: "assets/club.svg",
};

const SUIT_COLOR: Record<Suit, string> = {
  spade: "#17120D",
  club: "#17120D",
  heart: "#B91C2C",
  diamond: "#B91C2C",
};

export const PlayingCard: React.FC<Props> = ({
  width,
  height,
  faceUp = false,
  flipProgress,
  rank = "2",
  suit = "club",
  claimLabel,
  goldBack = false,
  highlighted = false,
  glowColor = PALETTE.goldMain,
  style,
}) => {
  const progress = flipProgress !== undefined ? flipProgress : faceUp ? 1 : 0;
  const angle = interpolate(progress, [0, 1], [0, 180], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const isRed = suit === "heart" || suit === "diamond";
  const suitColor = SUIT_COLOR[suit];

  return (
    <div
      style={{
        width,
        height,
        position: "relative",
        perspective: 1200,
        ...style,
      }}
    >
      <div
        style={{
          width: "100%",
          height: "100%",
          position: "relative",
          transformStyle: "preserve-3d",
          transform: `rotateY(${angle}deg)`,
          borderRadius: width * 0.085,
          boxShadow: highlighted
            ? `0 20px 55px rgba(0,0,0,0.78), 0 0 36px ${glowColor}`
            : "0 18px 42px rgba(0,0,0,0.72)",
        }}
      >
        {/* BACK FACE */}
        <div
          style={{
            position: "absolute",
            inset: 0,
            backfaceVisibility: "hidden",
            borderRadius: width * 0.085,
            overflow: "hidden",
            border: highlighted ? `2.5px solid ${glowColor}` : "none",
          }}
        >
          <Img
            src={staticFile(
              goldBack ? "assets/card_gold.svg" : "assets/card_back.svg"
            )}
            style={{ width: "100%", height: "100%", display: "block" }}
          />
          {claimLabel ? (
            <div
              style={{
                position: "absolute",
                inset: 0,
                display: "flex",
                flexDirection: "column",
                justifyContent: "center",
                alignItems: "center",
                background:
                  "radial-gradient(circle, rgba(16,28,48,0.82) 0%, rgba(16,28,48,0.28) 70%)",
              }}
            >
              <span
                style={{
                  fontFamily: SERIF_FONT,
                  fontWeight: 800,
                  fontSize: width * 0.44,
                  lineHeight: 0.95,
                  color: PALETTE.goldLight,
                  textShadow: "0 4px 14px rgba(0,0,0,0.9)",
                }}
              >
                {claimLabel}
              </span>
              <span
                style={{
                  position: "absolute",
                  right: width * 0.13,
                  bottom: height * 0.08,
                  fontFamily: SANS_FONT,
                  fontWeight: 800,
                  fontSize: width * 0.19,
                  color: PALETTE.goldMain,
                }}
              >
                ?
              </span>
            </div>
          ) : null}
        </div>

        {/* FRONT FACE */}
        <div
          style={{
            position: "absolute",
            inset: 0,
            backfaceVisibility: "hidden",
            transform: "rotateY(180deg)",
            borderRadius: width * 0.085,
            overflow: "hidden",
            border: highlighted ? `2.5px solid ${glowColor}` : "none",
          }}
        >
          <Img
            src={staticFile("assets/card_paper.svg")}
            style={{ width: "100%", height: "100%", display: "block" }}
          />
          {/* Top-left rank + suit */}
          <div
            style={{
              position: "absolute",
              left: width * 0.12,
              top: height * 0.08,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: height * 0.015,
            }}
          >
            <span
              style={{
                fontFamily: SERIF_FONT,
                fontWeight: 800,
                fontSize: width * 0.24,
                lineHeight: 0.9,
                color: suitColor,
              }}
            >
              {rank}
            </span>
            <Img
              src={staticFile(SUIT_ASSET[suit])}
              style={{
                width: width * 0.16,
                height: width * 0.16,
                filter: isRed
                  ? "brightness(0) saturate(100%) invert(18%) sepia(84%) saturate(3800%) hue-rotate(344deg) brightness(86%)"
                  : "brightness(0) saturate(100%) invert(6%)",
              }}
            />
          </div>

          {/* Center large suit + rank */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              alignItems: "center",
              gap: height * 0.02,
            }}
          >
            <Img
              src={staticFile(SUIT_ASSET[suit])}
              style={{
                width: width * 0.42,
                height: width * 0.42,
                filter: isRed
                  ? "brightness(0) saturate(100%) invert(18%) sepia(84%) saturate(3800%) hue-rotate(344deg) brightness(86%)"
                  : "brightness(0) saturate(100%) invert(6%)",
              }}
            />
          </div>

          {/* Bottom-right rank + suit */}
          <div
            style={{
              position: "absolute",
              right: width * 0.12,
              bottom: height * 0.08,
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: height * 0.015,
              transform: "rotate(180deg)",
            }}
          >
            <span
              style={{
                fontFamily: SERIF_FONT,
                fontWeight: 800,
                fontSize: width * 0.24,
                lineHeight: 0.9,
                color: suitColor,
              }}
            >
              {rank}
            </span>
            <Img
              src={staticFile(SUIT_ASSET[suit])}
              style={{
                width: width * 0.16,
                height: width * 0.16,
                filter: isRed
                  ? "brightness(0) saturate(100%) invert(18%) sepia(84%) saturate(3800%) hue-rotate(344deg) brightness(86%)"
                  : "brightness(0) saturate(100%) invert(6%)",
              }}
            />
          </div>
        </div>
      </div>
    </div>
  );
};
