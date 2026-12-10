import React from 'react';
import {Composition} from 'remotion';
import {Tutorial} from './Tutorial';
import {FPS, H, TL, W} from './theme';

export const Root: React.FC = () => (
  <Composition
    id="Tutorial"
    component={Tutorial}
    width={W}
    height={H}
    fps={FPS}
    durationInFrames={Math.ceil(TL.duration * FPS)}
  />
);
