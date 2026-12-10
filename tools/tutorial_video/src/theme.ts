import timeline from './timeline.json';

export const FPS = 30;
export const W = 1080;
export const H = 1920;

export const C = {
  bg: '#0D0F12',
  card: '#16191D',
  cardHigh: '#1F2328',
  volt: '#C6F432',
  onVolt: '#16181B',
  text: '#F2F4F5',
  muted: '#8C939B',
  danger: '#F05A5A',
  zone2: '#4EA8DE',
  zone3: '#2DC08D',
  machine: '#7C7FF2',
};

export const FONT = 'Roboto';

export type Word = {w: string; s: number};
export type Line = {text: string; start: number; end: number; words: Word[]};
export type Scene = {id: string; start: number; end: number; lines: Line[]};

export const TL = timeline as {duration: number; scenes: Scene[]};

export const scene = (id: string): Scene => {
  const s = TL.scenes.find((x) => x.id === id);
  if (!s) throw new Error(`No scene ${id}`);
  return s;
};

const clean = (w: string) => w.toLowerCase().replace(/[^a-z0-9']/g, '');

/** Absolute time (s) the first word starting with [prefix] is spoken in a scene. */
export const wordAt = (id: string, prefix: string, nth = 0): number => {
  let n = 0;
  for (const l of scene(id).lines) {
    for (const w of l.words) {
      if (clean(w.w).startsWith(prefix.toLowerCase()) && n++ === nth) return w.s;
    }
  }
  throw new Error(`No word ${prefix} in ${id}`);
};
