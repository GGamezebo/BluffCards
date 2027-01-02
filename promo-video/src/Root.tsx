import { Composition, Folder } from "remotion";
import { BluffCardsTrailer } from "./BluffCardsTrailer";
import { Scene1ClubIntro } from "./scenes/Scene1ClubIntro";
import { Scene2TheBluff } from "./scenes/Scene2TheBluff";
import { Scene3RevealClimax } from "./scenes/Scene3RevealClimax";
import { Scene4LuxuryStakes } from "./scenes/Scene4LuxuryStakes";
import { Scene5LogoOutro } from "./scenes/Scene5LogoOutro";
import { NOIR_FRAMES, NoirReel } from "./noir/NoirReel";
import { GAMEPLAY_FRAMES, GameplayReel } from "./gameplay/GameplayReel";
import { SIDE_FRAMES, SideEffects } from "./ads/SideEffects";
import { FPS, TOTAL_FRAMES } from "./theme";

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="BluffCardsTrailer"
        component={BluffCardsTrailer}
        durationInFrames={TOTAL_FRAMES}
        fps={FPS}
        width={1920}
        height={1080}
      />
      <Composition
        id="BluffCardsShorts"
        component={BluffCardsTrailer}
        durationInFrames={TOTAL_FRAMES}
        fps={FPS}
        width={1080}
        height={1920}
      />
      <Composition
        id="NoirReel"
        component={NoirReel}
        durationInFrames={NOIR_FRAMES}
        fps={FPS}
        width={1080}
        height={1920}
      />
      <Composition
        id="GameplayReel"
        component={GameplayReel}
        durationInFrames={GAMEPLAY_FRAMES}
        fps={FPS}
        width={1080}
        height={1920}
      />
      <Composition
        id="SideEffects"
        component={SideEffects}
        durationInFrames={SIDE_FRAMES}
        fps={FPS}
        width={1080}
        height={1920}
      />
      <Folder name="Scenes">
        <Composition
          id="Scene1ClubIntro"
          component={Scene1ClubIntro}
          durationInFrames={180}
          fps={FPS}
          width={1920}
          height={1080}
        />
        <Composition
          id="Scene2TheBluff"
          component={Scene2TheBluff}
          durationInFrames={240}
          fps={FPS}
          width={1920}
          height={1080}
        />
        <Composition
          id="Scene3RevealClimax"
          component={Scene3RevealClimax}
          durationInFrames={240}
          fps={FPS}
          width={1920}
          height={1080}
        />
        <Composition
          id="Scene4LuxuryStakes"
          component={Scene4LuxuryStakes}
          durationInFrames={120}
          fps={FPS}
          width={1920}
          height={1080}
        />
        <Composition
          id="Scene5LogoOutro"
          component={Scene5LogoOutro}
          durationInFrames={180}
          fps={FPS}
          width={1920}
          height={1080}
        />
      </Folder>
    </>
  );
};
