import type React from "react";
import { Audio } from "@remotion/media";
import { Sequence, staticFile, Track } from "remotion";
import { GoldCutFlash } from "./components/NoirOverlays";
import { Scene1ClubIntro } from "./scenes/Scene1ClubIntro";
import { Scene2TheBluff } from "./scenes/Scene2TheBluff";
import { Scene3RevealClimax } from "./scenes/Scene3RevealClimax";
import { Scene4LuxuryStakes } from "./scenes/Scene4LuxuryStakes";
import { Scene5LogoOutro } from "./scenes/Scene5LogoOutro";

export const BluffCardsTrailer: React.FC = () => {
  return (
    <>
      <Track name="Scenes">
        <Sequence name="1. Закрытый клуб" durationInFrames={180}>
          <Scene1ClubIntro />
        </Sequence>
        <Sequence name="2. Три короля?" from={180} durationInFrames={240}>
          <Scene2TheBluff />
        </Sequence>
        <Sequence name="3. Вскрытие и Блеф!" from={420} durationInFrames={240}>
          <Scene3RevealClimax />
        </Sequence>
        <Sequence name="4. Клуб Профи" from={660} durationInFrames={120}>
          <Scene4LuxuryStakes />
        </Sequence>
        <Sequence name="5. BluffCards Финал" from={780} durationInFrames={180}>
          <Scene5LogoOutro />
        </Sequence>
      </Track>

      <Track name="Overlays">
        <Sequence name="Cut Flash 1" from={175} durationInFrames={10}>
          <GoldCutFlash />
        </Sequence>
        <Sequence name="Cut Flash 2" from={415} durationInFrames={10}>
          <GoldCutFlash />
        </Sequence>
        <Sequence name="Cut Flash 3" from={655} durationInFrames={10}>
          <GoldCutFlash />
        </Sequence>
        <Sequence name="Cut Flash 4" from={775} durationInFrames={10}>
          <GoldCutFlash />
        </Sequence>
      </Track>

      <Track name="Music">
        <Audio
          name="Jazz Noir 120 BPM"
          src={staticFile("audio/jazz_noir_120bpm.wav")}
          durationInFrames={960}
          volume={0.9}
        />
      </Track>

      <Track name="SFX">
        <Audio
          name="Card 1"
          src={staticFile("assets/sfx/card.wav")}
          from={204}
          durationInFrames={5}
          volume={0.55}
        />
        <Audio
          name="Card 2"
          src={staticFile("assets/sfx/card.wav")}
          from={210}
          durationInFrames={5}
          volume={0.55}
        />
        <Audio
          name="Card 3"
          src={staticFile("assets/sfx/card.wav")}
          from={216}
          durationInFrames={5}
          volume={0.6}
        />
        <Audio
          name="Lock One Card"
          src={staticFile("assets/sfx/tick.wav")}
          from={330}
          durationInFrames={5}
          volume={0.55}
        />
        <Audio
          name="Card Flip"
          src={staticFile("assets/sfx/card.wav")}
          from={476}
          durationInFrames={6}
          volume={0.75}
        />
        <Audio
          name="Bluff Impact"
          src={staticFile("assets/sfx/chip.wav")}
          from={495}
          durationInFrames={12}
          volume={0.65}
        />
        <Audio
          name="Four Queens Fan"
          src={staticFile("assets/sfx/sheet.wav")}
          from={578}
          durationInFrames={12}
          volume={0.5}
        />
        <Audio
          name="Stakes Chip"
          src={staticFile("assets/sfx/chip.wav")}
          from={660}
          durationInFrames={12}
          volume={0.55}
        />
        <Audio
          name="Outro Reveal"
          src={staticFile("assets/sfx/sheet.wav")}
          from={780}
          durationInFrames={12}
          volume={0.45}
        />
      </Track>
    </>
  );
};
