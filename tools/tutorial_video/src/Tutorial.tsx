import React, {useEffect, useState} from 'react';
import {AbsoluteFill, Audio, Sequence, continueRender, delayRender, staticFile} from 'remotion';
import {Background, Captions, Flash, ramp, useT} from './components';
import {Coach, Finish, Ghost, Intro, Outro, Recovery, Setup, Tracker} from './scenes';
import {FONT, FPS, TL, scene, wordAt} from './theme';

const FONTS: [string, string][] = [
  ['400', 'roboto-regular.ttf'],
  ['500', 'roboto-medium.ttf'],
  ['700', 'roboto-bold.ttf'],
  ['900', 'roboto-black.ttf'],
];

const useFonts = () => {
  const [handle] = useState(() => delayRender('fonts'));
  useEffect(() => {
    Promise.all(
      FONTS.map(([weight, file]) => {
        const f = new FontFace(FONT, `url(${staticFile(`fonts/${file}`)})`, {weight});
        document.fonts.add(f);
        return f.load();
      }),
    ).then(() => continueRender(handle));
  }, [handle]);
};

/** Where the background glow sits for each scene. */
const GLOW: Record<string, [number, number, number]> = {
  intro: [540, 700, 1.2],
  tracker: [540, 900, 1],
  setup: [540, 800, 0.9],
  coach: [540, 650, 1],
  finish: [540, 1300, 0.7],
  recovery: [540, 600, 0.9],
  ghost: [540, 950, 1.2],
  outro: [540, 900, 1.3],
};

type Sfx = 'whoosh' | 'pop' | 'click' | 'impact';

/** Sound effects, timed to the same words as the animations. */
const sfx = (): [Sfx, number, number][] => {
  const w = wordAt;
  const out: [Sfx, number, number][] = [];
  for (const s of TL.scenes.slice(1)) out.push(['whoosh', s.start - 0.3, 0.35]);
  out.push(['impact', w('intro', 'zone') - 0.05, 0.5], ['impact', w('intro', 'coach') - 0.05, 0.4]);
  for (const k of ['whoop', 'garmin', 'polar', 'fitbit', 'chest']) out.push(['pop', w('tracker', k) - 0.05, 0.35]);
  out.push(['pop', w('tracker', 'heart'), 0.3], ['click', w('tracker', 'sharing'), 0.5]);
  out.push(['click', w('tracker', 'pick'), 0.6]);
  out.push(['click', w('setup', 'indoor'), 0.6], ['click', w('setup', 'indoor') + 0.4, 0.6]);
  out.push(['click', w('setup', 'zone'), 0.6], ['click', w('setup', 'start'), 0.7]);
  out.push(['impact', scene('coach').start, 0.45]);
  for (const [k, n] of [['ease', 0], ['back', 0], ['kilometre', 0]] as const) out.push(['pop', w('coach', k, n) - 0.1, 0.4]);
  out.push(['click', w('finish', 'hold'), 0.6], ['impact', w('finish', 'and') - 0.15, 0.4]);
  out.push(['pop', w('recovery', 'the'), 0.35], ['pop', w('recovery', 'fitter'), 0.4]);
  out.push(['pop', w('ghost', 'self'), 0.4]);
  out.push(['pop', w('outro', 'tracker') - 0.1, 0.4], ['pop', w('outro', 'phone') - 0.1, 0.4]);
  out.push(['impact', w('outro', 'happy') - 0.15, 0.55]);
  return out;
};

export const Tutorial: React.FC = () => {
  useFonts();
  const t = useT();
  // Blend glow between scenes.
  let gx = 540;
  let gy = 800;
  let g = 1;
  for (const s of TL.scenes) {
    const [x, y, k] = GLOW[s.id];
    const w = ramp(t, s.start - 0.4, s.start + 0.2);
    gx += (x - gx) * w;
    gy += (y - gy) * w;
    g += (k - g) * w;
  }
  return (
    <AbsoluteFill>
      <Background glowX={gx} glowY={gy} glow={g} />
      <Intro />
      <Tracker />
      <Setup />
      <Coach />
      <Finish />
      <Recovery />
      <Ghost />
      <Outro />
      <Flash at={scene('coach').start} />
      <Flash at={wordAt('finish', 'and') - 0.15} />
      <Flash at={wordAt('outro', 'happy') - 0.15} />
      <Captions />
      <Audio src={staticFile('voice.wav')} />
      <Audio src={staticFile('sfx/bed.wav')} volume={0.16} />
      {sfx().map(([name, at, vol], i) => (
        <Sequence key={i} from={Math.max(0, Math.round(at * FPS))} durationInFrames={30}>
          <Audio src={staticFile(`sfx/${name}.wav`)} volume={vol} />
        </Sequence>
      ))}
    </AbsoluteFill>
  );
};
