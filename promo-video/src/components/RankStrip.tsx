import type React from "react";
import { PALETTE, SANS_FONT } from "../theme";

const RANKS = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "В", "Д", "К", "Т"];

type Props = {
  readonly activeRank?: string;
  readonly deadRanks?: readonly string[];
  readonly compact?: boolean;
};

export const RankStrip: React.FC<Props> = ({
  activeRank = "К",
  deadRanks = ["2", "3"],
  compact = false,
}) => {
  const tileW = compact ? 52 : 62;
  const tileH = compact ? 64 : 74;

  return (
    <div
      style={{
        display: "flex",
        gap: compact ? 8 : 11,
        padding: compact ? "10px 14px" : "12px 18px",
        borderRadius: 14,
        backgroundColor: "rgba(4, 10, 8, 0.78)",
        border: "1px solid rgba(226, 184, 94, 0.32)",
        boxShadow: "0 12px 30px rgba(0,0,0,0.55)",
      }}
    >
      {RANKS.map((r) => {
        const isDead = deadRanks.includes(r);
        const isActive = r === activeRank;
        return (
          <div
            key={r}
            style={{
              width: tileW,
              height: tileH,
              borderRadius: 10,
              display: "flex",
              justifyContent: "center",
              alignItems: "center",
              fontFamily: SANS_FONT,
              fontWeight: 800,
              fontSize: compact ? 22 : 26,
              color: isDead
                ? "rgba(246, 235, 207, 0.22)"
                : isActive
                ? "#2D1905"
                : PALETTE.ink,
              background: isDead
                ? "rgba(20, 32, 28, 0.55)"
                : isActive
                ? "linear-gradient(175deg, #FFF1C2 0%, #E2B85E 55%, #C68E35 100%)"
                : "linear-gradient(175deg, #F8EED6 0%, #DFCA9F 100%)",
              border: isActive
                ? "2px solid #FFF5D2"
                : isDead
                ? "1px solid rgba(226,184,94,0.12)"
                : "1px solid rgba(154,106,40,0.65)",
              boxShadow: isActive
                ? "0 0 22px rgba(245,199,107,0.75)"
                : "0 4px 10px rgba(0,0,0,0.4)",
            }}
          >
            {r}
          </div>
        );
      })}
    </div>
  );
};
