import React from 'react';
import {
  AbsoluteFill,
  Easing,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
} from 'remotion';
import {C, FONT, FPS, TL} from './theme';

/** Absolute time in seconds. */
export const useT = () => useCurrentFrame() / FPS;

/** 0→1 spring that starts at absolute time [at]. */
export const useSpring = (at: number, cfg = {damping: 14, mass: 0.7}) => {
  const f = useCurrentFrame();
  return spring({frame: f - at * FPS, fps: FPS, config: cfg});
};

/** Linear 0→1 between two absolute times, eased. */
export const ramp = (t: number, a: number, b: number, ease = Easing.inOut(Easing.cubic)) =>
  interpolate(t, [a, b], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: ease,
  });

// ---------------------------------------------------------------------------
// Background: dark with a slow-moving volt glow and a faint grid.

export const Background: React.FC<{glowX: number; glowY: number; glow: number}> = ({
  glowX,
  glowY,
  glow,
}) => {
  const t = useT();
  return (
    <AbsoluteFill style={{background: C.bg, overflow: 'hidden'}}>
      <AbsoluteFill
        style={{
          background: `radial-gradient(900px 900px at ${glowX + 60 * Math.sin(t * 0.7)}px ${
            glowY + 50 * Math.cos(t * 0.5)
          }px, rgba(198,244,50,${0.16 * glow}), transparent 70%)`,
        }}
      />
      <AbsoluteFill
        style={{
          opacity: 0.07,
          backgroundImage:
            'linear-gradient(rgba(255,255,255,.5) 1px, transparent 1px), linear-gradient(90deg, rgba(255,255,255,.5) 1px, transparent 1px)',
          backgroundSize: '90px 90px',
          backgroundPosition: `0 ${(t * 24) % 90}px`,
          maskImage: 'radial-gradient(closest-side, black, transparent)',
        }}
      />
    </AbsoluteFill>
  );
};

// ---------------------------------------------------------------------------
// Phone mockup showing an app screenshot (390×844 logical points).

export const SCREEN_RATIO = 844 / 390;

export type Rect = {l: number; t: number; r: number; b: number};

export const Phone: React.FC<{
  src: string;
  width?: number;
  x?: number;
  y?: number;
  scale?: number;
  rotate?: number;
  opacity?: number;
  /** Second screen cross-faded on top (0..1). */
  next?: {src: string; mix: number; slide?: boolean};
  children?: React.ReactNode;
}> = ({src, width = 560, x = W2, y = 1000, scale = 1, rotate = 0, opacity = 1, next, children}) => {
  const h = width * SCREEN_RATIO;
  const pad = 16;
  return (
    <div
      style={{
        position: 'absolute',
        left: x - width / 2 - pad,
        top: y - h / 2 - pad,
        width: width + pad * 2,
        height: h + pad * 2,
        borderRadius: 78,
        background: '#050607',
        border: '3px solid #2B3036',
        boxShadow: '0 50px 120px rgba(0,0,0,.65), 0 0 0 1px rgba(255,255,255,.04) inset',
        transform: `scale(${scale}) rotate(${rotate}deg)`,
        opacity,
        padding: pad,
      }}
    >
      <div
        style={{
          position: 'relative',
          width,
          height: h,
          borderRadius: 62,
          overflow: 'hidden',
          background: C.bg,
        }}
      >
        <Img src={staticFile(`screens/${src}.png`)} style={{width: '100%', height: '100%'}} />
        {next && next.mix > 0 ? (
          <Img
            src={staticFile(`screens/${next.src}.png`)}
            style={{
              position: 'absolute',
              inset: 0,
              width: '100%',
              height: '100%',
              opacity: next.slide ? 1 : next.mix,
              transform: next.slide ? `translateY(${(1 - next.mix) * 100}%)` : undefined,
            }}
          />
        ) : null}
        {children}
        {/* punch-hole camera */}
        <div
          style={{
            position: 'absolute',
            top: 14,
            left: '50%',
            width: 22,
            height: 22,
            marginLeft: -11,
            borderRadius: 11,
            background: '#000',
          }}
        />
      </div>
    </div>
  );
};

const W2 = 540;

/** Spotlight: dims the screen except [rect] (fractions of the screen), with a volt ring. */
export const Spotlight: React.FC<{rect: Rect; at: number; until?: number; radius?: number}> = ({
  rect,
  at,
  until = 1e9,
  radius = 26,
}) => {
  const t = useT();
  const inP = useSpring(at, {damping: 16, mass: 0.6});
  const out = ramp(t, until, until + 0.25);
  const p = inP * (1 - out);
  if (p <= 0.001) return null;
  const pulse = 1 + 0.04 * Math.sin((t - at) * 7);
  return (
    <div
      style={{
        position: 'absolute',
        left: `${rect.l * 100}%`,
        top: `${rect.t * 100}%`,
        width: `${(rect.r - rect.l) * 100}%`,
        height: `${(rect.b - rect.t) * 100}%`,
        borderRadius: radius,
        boxShadow: `0 0 0 3000px rgba(0,0,0,${0.55 * p}), 0 0 ${40 * p}px rgba(198,244,50,${0.6 * p})`,
        outline: `5px solid rgba(198,244,50,${p})`,
        outlineOffset: 4,
        transform: `scale(${(0.85 + 0.15 * inP) * pulse})`,
      }}
    />
  );
};

/** A finger-tap ripple at a point (fractions of the screen). */
export const Tap: React.FC<{x: number; y: number; at: number}> = ({x, y, at}) => {
  const t = useT() - at;
  if (t < 0 || t > 0.9) return null;
  const r = interpolate(t, [0, 0.9], [20, 160], {easing: Easing.out(Easing.cubic)});
  const o = interpolate(t, [0, 0.15, 0.9], [0, 0.9, 0]);
  const dot = interpolate(t, [0, 0.1, 0.35, 0.5], [0, 1, 1, 0], {extrapolateRight: 'clamp'});
  return (
    <>
      <div
        style={{
          position: 'absolute',
          left: `${x * 100}%`,
          top: `${y * 100}%`,
          width: r * 2,
          height: r * 2,
          marginLeft: -r,
          marginTop: -r,
          borderRadius: '50%',
          border: `6px solid rgba(255,255,255,${o})`,
        }}
      />
      <div
        style={{
          position: 'absolute',
          left: `${x * 100}%`,
          top: `${y * 100}%`,
          width: 70,
          height: 70,
          marginLeft: -35,
          marginTop: -35,
          borderRadius: '50%',
          background: `rgba(255,255,255,${0.55 * dot})`,
        }}
      />
    </>
  );
};

// ---------------------------------------------------------------------------
// Headline at the top: words slam in one by one.

export const Headline: React.FC<{text: string; at: number; until: number; y?: number; size?: number}> = ({
  text,
  at,
  until,
  y = 150,
  size = 92,
}) => {
  const t = useT();
  const f = useCurrentFrame();
  const out = ramp(t, until - 0.25, until);
  const words = text.split(' ');
  return (
    <div
      style={{
        position: 'absolute',
        top: y,
        left: 60,
        right: 60,
        textAlign: 'center',
        fontFamily: FONT,
        fontWeight: 900,
        fontSize: size,
        lineHeight: 1.02,
        letterSpacing: -2,
        color: C.text,
        opacity: 1 - out,
        transform: `translateY(${-40 * out}px)`,
      }}
    >
      {words.map((w, i) => {
        const p = spring({frame: f - (at + i * 0.07) * FPS, fps: FPS, config: {damping: 12, mass: 0.6}});
        const volt = w.startsWith('*');
        return (
          <span
            key={i}
            style={{
              display: 'inline-block',
              marginRight: '0.22em',
              color: volt ? C.volt : C.text,
              opacity: Math.min(1, p * 1.4),
              transform: `translateY(${(1 - p) * 70}px) scale(${0.6 + 0.4 * p})`,
              filter: `blur(${(1 - Math.min(1, p)) * 10}px)`,
            }}
          >
            {volt ? w.slice(1) : w}
          </span>
        );
      })}
    </div>
  );
};

// ---------------------------------------------------------------------------
// Word-by-word captions for the narration.

export const Captions: React.FC = () => {
  const t = useT();
  const f = useCurrentFrame();
  const lines = TL.scenes.flatMap((s) => s.lines);
  const line = lines.find((l) => t >= l.start - 0.05 && t <= l.end + 0.25);
  if (!line) return null;
  // Show at most ~5 words at a time: chunk by the spoken position.
  const chunks: typeof line.words[] = [];
  let cur: typeof line.words = [];
  for (const w of line.words) {
    cur.push(w);
    if (cur.length >= 5 || /[,.!?]$/.test(w.w)) {
      chunks.push(cur);
      cur = [];
    }
  }
  if (cur.length) chunks.push(cur);
  let chunk = chunks[0];
  for (const c of chunks) if (t >= c[0].s - 0.05) chunk = c;
  const fade = ramp(t, line.end + 0.05, line.end + 0.25);
  return (
    <div
      style={{
        position: 'absolute',
        left: 50,
        right: 50,
        bottom: 150,
        display: 'flex',
        justifyContent: 'center',
        opacity: 1 - fade,
      }}
    >
      <div
        style={{
          display: 'flex',
          flexWrap: 'wrap',
          justifyContent: 'center',
          gap: '0 18px',
          padding: '22px 34px',
          borderRadius: 34,
          background: 'rgba(10,12,14,.78)',
          border: '1px solid rgba(255,255,255,.08)',
          boxShadow: '0 20px 60px rgba(0,0,0,.5)',
          fontFamily: FONT,
          fontWeight: 900,
          fontSize: 66,
          lineHeight: 1.12,
          letterSpacing: -0.5,
        }}
      >
        {chunk.map((w, i) => {
          const p = spring({frame: f - w.s * FPS, fps: FPS, config: {damping: 11, mass: 0.5}});
          const next = chunk[i + 1]?.s ?? line.end;
          const active = t >= w.s && t < next;
          return (
            <span
              key={`${w.s}`}
              style={{
                color: active ? C.volt : C.text,
                opacity: t < w.s - 0.02 ? 0.28 : 1,
                transform: `scale(${t < w.s ? 0.92 : 0.92 + 0.08 * Math.min(p, 1.08)}) translateY(${
                  active ? -4 : 0
                }px)`,
                display: 'inline-block',
                textShadow: active ? '0 0 30px rgba(198,244,50,.45)' : 'none',
              }}
            >
              {w.w}
            </span>
          );
        })}
      </div>
    </div>
  );
};

// ---------------------------------------------------------------------------
// Logo (the launcher icon, redrawn as vectors so it scales).

export const Logo: React.FC<{size: number; t?: number}> = ({size, t = 0}) => {
  const wobble = 6 * Math.sin(t * 5);
  return (
    <svg width={size} height={size} viewBox="0 0 192 192">
      <rect x="8" y="8" width="176" height="176" rx="44" fill="#121417" stroke="#2B3036" strokeWidth="3" />
      {[30, 52, 140, 162].map((cx) => (
        <circle key={cx} cx={cx} cy={96} r={8} fill="#3A4047" />
      ))}
      <rect x={68 + wobble * 0.3} y="84" width="52" height="24" rx="12" fill={C.volt} />
      <rect x={100 + wobble} y="58" width="7" height="76" rx="3.5" fill="#F2F4F5" />
    </svg>
  );
};

// ---------------------------------------------------------------------------
// A floating "what the coach says" card with a live waveform.

export const VoiceCard: React.FC<{
  text: string;
  at: number;
  until: number;
  x: number;
  y: number;
  tone?: string;
  icon?: string;
}> = ({text, at, until, x, y, tone = C.volt, icon = '🎧'}) => {
  const t = useT();
  const p = useSpring(at, {damping: 13, mass: 0.7});
  const out = ramp(t, until, until + 0.3);
  if (t < at - 0.1 || out >= 1) return null;
  return (
    <div
      style={{
        position: 'absolute',
        left: x,
        top: y,
        transform: `translate(-50%, -50%) scale(${(0.6 + 0.4 * p) * (1 - 0.2 * out)}) rotate(${(1 - p) * -8}deg)`,
        opacity: Math.min(1, p * 1.5) * (1 - out),
        display: 'flex',
        alignItems: 'center',
        gap: 22,
        padding: '26px 36px',
        borderRadius: 40,
        background: 'rgba(22,25,29,.92)',
        border: `3px solid ${tone}`,
        boxShadow: `0 30px 80px rgba(0,0,0,.6), 0 0 50px ${tone}55`,
        fontFamily: FONT,
        whiteSpace: 'nowrap',
      }}
    >
      <span style={{fontSize: 54}}>{icon}</span>
      <div>
        <div style={{fontSize: 26, fontWeight: 700, color: C.muted, letterSpacing: 2}}>ZONE COACH SAYS</div>
        <div style={{fontSize: 50, fontWeight: 900, color: C.text, marginTop: 4}}>{text}</div>
      </div>
      <div style={{display: 'flex', gap: 6, alignItems: 'center', height: 60, marginLeft: 6}}>
        {[0, 1, 2, 3, 4].map((i) => (
          <div
            key={i}
            style={{
              width: 8,
              borderRadius: 4,
              background: tone,
              height: 14 + 40 * Math.abs(Math.sin((t - at) * 9 + i * 1.3)) * (1 - out),
            }}
          />
        ))}
      </div>
    </div>
  );
};

/** Pill chip used for device names etc. */
export const Chip: React.FC<{text: string; at: number; x: number; y: number; big?: boolean}> = ({
  text,
  at,
  x,
  y,
  big,
}) => {
  const p = useSpring(at, {damping: 10, mass: 0.6});
  const t = useT();
  if (t < at - 0.05) return null;
  const float = 8 * Math.sin((t - at) * 2.2 + x);
  return (
    <div
      style={{
        position: 'absolute',
        left: x,
        top: y + float,
        transform: `translate(-50%, -50%) scale(${p})`,
        padding: big ? '22px 40px' : '18px 34px',
        borderRadius: 999,
        background: C.cardHigh,
        border: `2px solid rgba(198,244,50,.6)`,
        color: C.text,
        fontFamily: FONT,
        fontWeight: 900,
        fontSize: big ? 56 : 48,
        boxShadow: '0 18px 50px rgba(0,0,0,.5)',
        whiteSpace: 'nowrap',
      }}
    >
      {text}
    </div>
  );
};

/** Flash wipe used between scenes. */
export const Flash: React.FC<{at: number}> = ({at}) => {
  const t = useT();
  const o = interpolate(t, [at - 0.08, at, at + 0.22], [0, 0.85, 0], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  if (o <= 0) return null;
  return <AbsoluteFill style={{background: C.volt, opacity: o, mixBlendMode: 'screen'}} />;
};
