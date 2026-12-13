import { loadFont as loadPlayfair } from "@remotion/google-fonts/PlayfairDisplay";
import { loadFont as loadMontserrat } from "@remotion/google-fonts/Montserrat";
import { Easing } from "remotion";

export const { fontFamily: SERIF_FONT } = loadPlayfair("normal", {
  weights: ["600", "700", "800"],
  subsets: ["cyrillic", "latin"],
});

export const { fontFamily: SANS_FONT } = loadMontserrat("normal", {
  weights: ["500", "600", "700", "800"],
  subsets: ["cyrillic", "latin"],
});

export const FPS = 30;
export const BPM = 120;
export const BEAT_FRAMES = 15; // (60 / 120) * 30
export const BAR_FRAMES = 60;  // 4 beats = 2.0s
export const TOTAL_FRAMES = 960; // 16 bars = 32.0s

// BluffCards "Закрытый клуб" palette
export const PALETTE = {
  obsidian: "#040A08",
  feltDark: "#071813",
  feltMid: "#0D2D23",
  feltLight: "#144233",
  goldLight: "#FFF1C2",
  goldMain: "#E2B85E",
  goldMuted: "#B98C40",
  goldDark: "#7D541D",
  ivory: "#F6EBCF",
  ivoryDeep: "#DCC497",
  crimson: "#D93644",
  crimsonDark: "#6E131E",
  emeraldTruth: "#2FD18B",
  ink: "#14100C",
  navyCard: "#1A2D4A",
} as const;

// Motion language: Noir Velvet Snap (calm-luxury eases + decisive beat snaps)
export const EASE_LUXURY = Easing.bezier(0.22, 1, 0.36, 1);
export const EASE_OUT_EXPO = Easing.bezier(0.16, 1, 0.3, 1);
export const EASE_IN_OUT = Easing.bezier(0.65, 0, 0.35, 1);

export const GOLD_TEXT_STYLE = {
  backgroundImage:
    "linear-gradient(175deg, #FFF5D2 0%, #E7BE67 45%, #B88435 78%, #F2D28B 100%)",
  WebkitBackgroundClip: "text",
  WebkitTextFillColor: "transparent",
  filter: "drop-shadow(0 6px 24px rgba(0,0,0,0.75))",
} as const;
