import React from 'react';
import {AbsoluteFill, Easing, Img, interpolate, staticFile} from 'remotion';
import {
  Chip,
  Headline,
  Logo,
  Phone,
  Spotlight,
  Tap,
  VoiceCard,
  ramp,
  useSpring,
  useT,
} from './components';
import {C, FONT, scene, wordAt} from './theme';

/** Shows children only around a scene's window, with a short cross-fade. */
const Window: React.FC<{id: string; children: React.ReactNode; tail?: number}> = ({id, children, tail = 0.2}) => {
  const t = useT();
  const s = scene(id);
  if (t < s.start - 0.25 || t > s.end + tail) return null;
  const o = Math.min(ramp(t, s.start - 0.25, s.start), 1 - ramp(t, s.end, s.end + tail));
  return <AbsoluteFill style={{opacity: o}}>{children}</AbsoluteFill>;
};

// Screen rectangles (fractions of the 390×844 screen), measured on the shots.
const PRERUN = {
  toggle: {l: 0.03, t: 0.088, r: 0.97, b: 0.138},
  outdoor: {x: 0.29, y: 0.113},
  indoor: {x: 0.72, y: 0.113},
  start: {l: 0.27, t: 0.19, r: 0.73, b: 0.4},
  startTap: {x: 0.5, y: 0.293},
  tracker: {l: 0.03, t: 0.458, r: 0.97, b: 0.542},
  change: {x: 0.82, y: 0.497},
  zones: {l: 0.06, t: 0.64, r: 0.94, b: 0.703},
  zone2: {x: 0.43, y: 0.67},
};
const LIVE = {
  hold: {l: 0.26, t: 0.9, r: 0.975, b: 0.99},
  holdTap: {x: 0.62, y: 0.945},
};
const SUMMARY = {stats: {l: 0.03, t: 0.53, r: 0.97, b: 0.73}};
const RECOVERY = {top: {l: 0.03, t: 0.155, r: 0.97, b: 0.335}, trend: {l: 0.03, t: 0.495, r: 0.97, b: 0.8}};

// ---------------------------------------------------------------------------

export const Intro: React.FC = () => {
  const t = useT();
  const s = scene('intro');
  const logoIn = useSpring(0.1, {damping: 12, mass: 0.8});
  const zone = useSpring(wordAt('intro', 'zone') - 0.05, {damping: 10, mass: 0.7});
  const coach = useSpring(wordAt('intro', 'coach') - 0.05, {damping: 10, mass: 0.7});
  const lift = ramp(t, wordAt('intro', 'running') - 0.1, wordAt('intro', 'that'), Easing.inOut(Easing.cubic));
  const phone = useSpring(wordAt('intro', 'running'), {damping: 15, mass: 0.9});
  const earbuds = wordAt('intro', 'earbuds');
  return (
    <Window id="intro">
      {/* sound rings from the phone */}
      {[0, 1, 2].map((i) => {
        const k = ((t - earbuds + i * 0.33) % 1 + 1) % 1;
        const on = t > earbuds - 0.2 ? 1 : 0;
        return (
          <div
            key={i}
            style={{
              position: 'absolute',
              left: 540,
              top: 1180,
              width: 900 * k + 500,
              height: 900 * k + 500,
              marginLeft: -(900 * k + 500) / 2,
              marginTop: -(900 * k + 500) / 2,
              borderRadius: '50%',
              border: `4px solid rgba(198,244,50,${on * 0.5 * (1 - k)})`,
            }}
          />
        );
      })}
      <div
        style={{
          position: 'absolute',
          left: 0,
          right: 0,
          top: interpolate(lift, [0, 1], [520, 80]),
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          transform: `scale(${interpolate(lift, [0, 1], [1, 0.55])})`,
          transformOrigin: 'top center',
        }}
      >
        <div style={{transform: `scale(${logoIn}) rotate(${(1 - logoIn) * -40}deg)`}}>
          <Logo size={300} t={t} />
        </div>
        <div
          style={{
            marginTop: 40,
            fontFamily: FONT,
            fontWeight: 900,
            fontSize: 190,
            letterSpacing: -6,
            lineHeight: 0.9,
            textAlign: 'center',
          }}
        >
          <div
            style={{
              color: C.text,
              transform: `scale(${2.2 - 1.2 * zone})`,
              opacity: Math.min(1, zone * 2),
              filter: `blur(${(1 - Math.min(zone, 1)) * 16}px)`,
            }}
          >
            ZONE
          </div>
          <div
            style={{
              color: C.volt,
              transform: `scale(${2.2 - 1.2 * coach})`,
              opacity: Math.min(1, coach * 2),
              filter: `blur(${(1 - Math.min(coach, 1)) * 16}px)`,
              textShadow: '0 0 60px rgba(198,244,50,.35)',
            }}
          >
            COACH
          </div>
        </div>
      </div>
      {t > wordAt('intro', 'running') - 0.1 && (
        <Phone src="01_home" y={interpolate(phone, [0, 1], [2400, 1180])} rotate={(1 - phone) * 12} width={540} />
      )}
      {t > s.end - 0.6 && null}
    </Window>
  );
};

// ---------------------------------------------------------------------------

const HeartIcon: React.FC<{size: number; color: string}> = ({size, color}) => (
  <svg width={size} height={size} viewBox="0 0 24 24">
    <path
      fill={color}
      d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"
    />
  </svg>
);

export const Tracker: React.FC = () => {
  const t = useT();
  const s = scene('tracker');
  const turn = wordAt('tracker', 'turn');
  const heartIn = useSpring(s.start + 0.1, {damping: 11, mass: 0.7});
  const away = ramp(t, turn - 0.2, turn + 0.35);
  const beat = 1 + 0.08 * Math.max(0, Math.sin(t * 9.4)) ** 6;
  const phoneIn = useSpring(turn, {damping: 16, mass: 0.9});
  const devices: [string, string, number, number][] = [
    ['WHOOP', 'whoop', 250, 520],
    ['Garmin', 'garmin', 830, 600],
    ['Polar', 'polar', 220, 1080],
    ['Fitbit', 'fitbit', 860, 1140],
    ['Chest strap', 'chest', 540, 1330],
  ];
  const shareOn = ramp(t, wordAt('tracker', 'sharing') - 0.05, wordAt('tracker', 'sharing') + 0.25);
  const shareIn = useSpring(wordAt('tracker', 'heart'), {damping: 13, mass: 0.6});
  const shareOut = ramp(t, wordAt('tracker', 'pick') - 0.1, wordAt('tracker', 'pick') + 0.15);
  return (
    <Window id="tracker">
      <Headline text="Connect your *tracker" at={s.start + 0.05} until={s.end + 2} />
      <AbsoluteFill style={{opacity: 1 - away, transform: `scale(${1 - 0.3 * away}) translateY(${-200 * away}px)`}}>
        {/* bluetooth arcs */}
        {[0, 1, 2].map((i) => {
          const k = (((t * 0.9 + i / 3) % 1) + 1) % 1;
          const size = 360 + 700 * k;
          return (
            <div
              key={i}
              style={{
                position: 'absolute',
                left: 540 - size / 2,
                top: 900 - size / 2,
                width: size,
                height: size,
                borderRadius: '50%',
                border: `5px solid rgba(198,244,50,${0.45 * (1 - k) * heartIn})`,
              }}
            />
          );
        })}
        <div
          style={{
            position: 'absolute',
            left: 540 - 170,
            top: 900 - 170,
            width: 340,
            height: 340,
            borderRadius: '50%',
            background: C.card,
            border: '3px solid #2B3036',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            transform: `scale(${heartIn * beat})`,
            boxShadow: '0 0 90px rgba(240,90,90,.35)',
          }}
        >
          <HeartIcon size={190} color={C.danger} />
        </div>
        {devices.map(([label, word, x, y]) => (
          <Chip key={label} text={label} at={wordAt('tracker', word) - 0.05} x={x} y={y} big />
        ))}
      </AbsoluteFill>
      {t > turn - 0.1 && (
        <Phone src="04_prerun" y={interpolate(phoneIn, [0, 1], [2500, 1080])} width={540}>
          <Spotlight rect={PRERUN.tracker} at={wordAt('tracker', 'sharing')} until={s.end + 1} />
          <Tap x={PRERUN.change.x} y={PRERUN.change.y} at={wordAt('tracker', 'pick')} />
        </Phone>
      )}
      {/* "Heart-rate sharing" switch, flips on as it's said */}
      <div
        style={{
          position: 'absolute',
          left: 540,
          top: 360,
          transform: `translate(-50%,-50%) scale(${shareIn * (1 - shareOut)})`,
          display: 'flex',
          alignItems: 'center',
          gap: 26,
          padding: '24px 34px',
          borderRadius: 36,
          background: 'rgba(22,25,29,.95)',
          border: '2px solid #2B3036',
          boxShadow: '0 30px 80px rgba(0,0,0,.6)',
          fontFamily: FONT,
          fontWeight: 900,
          fontSize: 46,
          color: C.text,
          whiteSpace: 'nowrap',
        }}
      >
        Heart-rate sharing
        <div
          style={{
            width: 120,
            height: 66,
            borderRadius: 33,
            background: shareOn > 0.5 ? C.volt : '#2B3036',
            position: 'relative',
          }}
        >
          <div
            style={{
              position: 'absolute',
              top: 8,
              left: 8 + 54 * shareOn,
              width: 50,
              height: 50,
              borderRadius: 25,
              background: shareOn > 0.5 ? C.onVolt : C.muted,
            }}
          />
        </div>
      </div>
    </Window>
  );
};

// ---------------------------------------------------------------------------

export const Setup: React.FC = () => {
  const t = useT();
  const s = scene('setup');
  const start = wordAt('setup', 'start');
  const dive = ramp(t, start + 0.35, s.end + 0.15, Easing.in(Easing.cubic));
  return (
    <Window id="setup">
      <Headline text="Pick a *zone. Tap *Start." at={s.start} until={s.end} />
      <div style={{position: 'absolute', inset: 0, transform: `scale(${1 + 2.2 * dive})`, transformOrigin: '540px 760px', filter: `blur(${dive * 8}px)`}}>
        <Phone src="04_prerun" y={1080} width={540}>
          <Spotlight rect={PRERUN.toggle} at={wordAt('setup', 'outdoor') - 0.1} until={wordAt('setup', 'pick') - 0.1} />
          <Tap x={PRERUN.indoor.x} y={PRERUN.indoor.y} at={wordAt('setup', 'indoor')} />
          <Tap x={PRERUN.outdoor.x} y={PRERUN.outdoor.y} at={wordAt('setup', 'indoor') + 0.4} />
          <Spotlight rect={PRERUN.zones} at={wordAt('setup', 'heart')} until={wordAt('setup', 'and') - 0.05} radius={18} />
          <Tap x={PRERUN.zone2.x} y={PRERUN.zone2.y} at={wordAt('setup', 'zone')} />
          <Spotlight rect={PRERUN.start} at={wordAt('setup', 'tap') - 0.1} radius={400} />
          <Tap x={PRERUN.startTap.x} y={PRERUN.startTap.y} at={start} />
        </Phone>
      </div>
    </Window>
  );
};

// ---------------------------------------------------------------------------

export const Coach: React.FC = () => {
  const t = useT();
  const s = scene('coach');
  const pocket = useSpring(wordAt('coach', 'away') - 0.15, {damping: 15, mass: 0.9});
  const enter = useSpring(s.start - 0.1, {damping: 14, mass: 0.6});
  const back = wordAt('coach', 'back');
  const km = wordAt('coach', 'kilometre');
  return (
    <Window id="coach">
      <Headline text="Phone away. *Coach on." at={s.start} until={s.end} />
      <Phone
        src="live_above"
        y={interpolate(pocket, [0, 1], [1080, 1420])}
        rotate={-7 * pocket}
        scale={(0.7 + 0.3 * enter) * (1 - 0.1 * pocket)}
        width={540}
        next={{src: 'live_in', mix: ramp(t, back - 0.15, back + 0.15)}}
      />
      {/* earbud sound waves */}
      {[0, 1, 2].map((i) => {
        const k = (((t * 1.1 + i / 3) % 1) + 1) % 1;
        return (
          <div
            key={i}
            style={{
              position: 'absolute',
              left: 540 - (300 + 500 * k) / 2,
              top: 640 - (300 + 500 * k) / 2,
              width: 300 + 500 * k,
              height: 300 + 500 * k,
              borderRadius: '50%',
              border: `4px solid rgba(198,244,50,${0.35 * (1 - k) * pocket})`,
            }}
          />
        );
      })}
      <VoiceCard text="Ease off a little" icon="🎧" tone="#F5A524" at={wordAt('coach', 'ease') - 0.1} until={back - 0.25} x={540} y={640} />
      <VoiceCard text="Back in the zone" icon="✅" tone={C.zone3} at={back - 0.1} until={km - 0.5} x={540} y={640} />
      <VoiceCard text="Kilometre 1 · 5:29" icon="🏁" at={km - 0.35} until={s.end - 0.05} x={540} y={640} />
    </Window>
  );
};

// ---------------------------------------------------------------------------

export const Finish: React.FC = () => {
  const t = useT();
  const s = scene('finish');
  const hold = wordAt('finish', 'hold');
  const holdEnd = wordAt('finish', 'and') - 0.15;
  const fill = ramp(t, hold, holdEnd, Easing.linear);
  const toSummary = ramp(t, holdEnd, holdEnd + 0.3);
  const scroll = ramp(t, wordAt('finish', 'time') - 0.15, wordAt('finish', 'time') + 0.35);
  return (
    <Window id="finish">
      <Headline text="Hold to *finish" at={s.start} until={s.end} />
      <Phone src="live_in" y={1080} width={540} next={{src: '08_summary', mix: toSummary}}>
        {toSummary < 1 && (
          <>
            {/* hold progress over the button */}
            <div
              style={{
                position: 'absolute',
                left: `${LIVE.hold.l * 100}%`,
                top: `${LIVE.hold.t * 100}%`,
                width: `${(LIVE.hold.r - LIVE.hold.l) * 100 * fill}%`,
                height: `${(LIVE.hold.b - LIVE.hold.t) * 100}%`,
                borderRadius: 22,
                background: 'rgba(240,90,90,.75)',
                opacity: 1 - toSummary,
              }}
            />
            <Spotlight rect={LIVE.hold} at={hold - 0.15} until={holdEnd} radius={24} />
            <Tap x={LIVE.holdTap.x} y={LIVE.holdTap.y} at={hold} />
          </>
        )}
        {scroll > 0 && (
          <div style={{position: 'absolute', inset: 0, transform: `translateY(${(1 - scroll) * 100}%)`}}>
            <Img src={staticFile('screens/08_summary_scrolled.png')} style={{width: '100%', height: '100%'}} />
          </div>
        )}
        <Spotlight rect={SUMMARY.stats} at={wordAt('finish', 'pace') - 0.1} until={wordAt('finish', 'time') - 0.2} radius={30} />
      </Phone>
    </Window>
  );
};

// ---------------------------------------------------------------------------

const Counter: React.FC<{from: number; to: number; at: number; dur: number; label: string; color: string}> = ({
  from,
  to,
  at,
  dur,
  label,
  color,
}) => {
  const t = useT();
  const p = ramp(t, at, at + dur, Easing.out(Easing.cubic));
  const v = Math.round(from + (to - from) * p);
  const pop = useSpring(at - 0.15, {damping: 12, mass: 0.6});
  return (
    <div style={{textAlign: 'center', transform: `scale(${pop})`}}>
      <div style={{fontSize: 34, fontWeight: 700, letterSpacing: 3, color: C.muted}}>{label}</div>
      <div style={{fontSize: 140, fontWeight: 900, letterSpacing: -4, color, lineHeight: 1}}>
        {v === 0 ? '0' : `−${Math.abs(v)}`}
        <span style={{fontSize: 46, color: C.muted, marginLeft: 8}}>bpm</span>
      </div>
    </div>
  );
};

export const Recovery: React.FC = () => {
  const t = useT();
  const s = scene('recovery');
  const drop = wordAt('recovery', 'drops');
  const cardIn = useSpring(wordAt('recovery', 'the'), {damping: 14, mass: 0.7});
  const fitter = useSpring(wordAt('recovery', 'fitter'), {damping: 10, mass: 0.6});
  return (
    <Window id="recovery">
      <Headline text="Recovery *test" at={s.start} until={s.end} />
      <Phone src="05_recovery" y={1080} width={540} scale={1 - 0.08 * cardIn}>
        <Spotlight rect={RECOVERY.trend} at={wordAt('recovery', 'faster')} until={s.end + 1} radius={30} />
      </Phone>
      <div
        style={{
          position: 'absolute',
          left: 70,
          right: 70,
          top: 360,
          padding: '34px 30px',
          borderRadius: 44,
          background: 'rgba(22,25,29,.95)',
          border: '2px solid #2B3036',
          boxShadow: '0 40px 100px rgba(0,0,0,.7)',
          display: 'flex',
          justifyContent: 'space-around',
          fontFamily: FONT,
          transform: `translateY(${(1 - cardIn) * -80}px) scale(${0.85 + 0.15 * cardIn})`,
          opacity: Math.min(1, cardIn * 1.5),
        }}
      >
        <Counter from={0} to={-25} at={drop - 0.3} dur={0.9} label="1 MIN" color={C.volt} />
        <Counter from={0} to={-40} at={drop} dur={0.9} label="2 MIN" color={C.zone2} />
      </div>
      <div
        style={{
          position: 'absolute',
          left: 540,
          top: 690,
          transform: `translate(-50%,-50%) scale(${fitter}) rotate(${(1 - fitter) * 10 - 3}deg)`,
          padding: '16px 34px',
          borderRadius: 999,
          background: C.volt,
          color: C.onVolt,
          fontFamily: FONT,
          fontWeight: 900,
          fontSize: 44,
          whiteSpace: 'nowrap',
          boxShadow: '0 20px 60px rgba(198,244,50,.35)',
        }}
      >
        Bigger drop = fitter ↑
      </div>
    </Window>
  );
};

// ---------------------------------------------------------------------------

/** The same park loop the app's sample data uses. */
const LOOP: [number, number][] = Array.from({length: 241}, (_, i) => {
  const a = (i / 240) * Math.PI * 2;
  return [380 * Math.cos(a) + 90 * Math.cos(3 * a), -(250 * Math.sin(a) + 60 * Math.sin(2 * a))];
});
const LOOP_D = LOOP.map(([x, y], i) => `${i ? 'L' : 'M'}${(x * 1.05).toFixed(1)} ${(y * 1.05).toFixed(1)}`).join(' ');
const at = (p: number): [number, number] => {
  const f = (((p % 1) + 1) % 1) * 240;
  const i = Math.floor(f);
  const k = f - i;
  const [x1, y1] = LOOP[i];
  const [x2, y2] = LOOP[Math.min(i + 1, 240)];
  return [(x1 + (x2 - x1) * k) * 1.05, (y1 + (y2 - y1) * k) * 1.05];
};

const Dot: React.FC<{p: number; color: string; label: string; ghost?: boolean}> = ({p, color, label, ghost}) => {
  const [x, y] = at(p);
  return (
    <g transform={`translate(${x} ${y})`}>
      <circle r={ghost ? 26 : 30} fill={color} opacity={ghost ? 0.45 : 1} />
      {!ghost && <circle r={46} fill="none" stroke={color} strokeWidth={4} opacity={0.4} />}
      <text
        y={ghost ? 80 : -58}
        textAnchor="middle"
        fontFamily={FONT}
        fontWeight={900}
        fontSize={38}
        fill={ghost ? C.muted : C.volt}
      >
        {label}
      </text>
    </g>
  );
};

export const Ghost: React.FC = () => {
  const t = useT();
  const s = scene('ghost');
  const draw = ramp(t, s.start, wordAt('ghost', 'again'), Easing.inOut(Easing.quad));
  const race = wordAt('ghost', 'race');
  const run = Math.max(0, t - race + 0.4);
  const you = 0.1 + run * 0.16;
  const ghost = you - 0.075 - 0.006 * run;
  const dots = ramp(t, race - 0.5, race - 0.2);
  const badge = useSpring(wordAt('ghost', 'self'), {damping: 11, mass: 0.6});
  const [bx, by] = at(you);
  return (
    <Window id="ghost">
      <Headline text="Race your *past self" at={s.start} until={s.end} />
      <svg width={1080} height={1920} style={{position: 'absolute', inset: 0}}>
        <g transform="translate(540 950)">
          <path d={LOOP_D} fill="none" stroke="#2B3036" strokeWidth={34} strokeLinejoin="round" />
          <path
            d={LOOP_D}
            fill="none"
            stroke={C.volt}
            strokeWidth={14}
            strokeLinejoin="round"
            strokeLinecap="round"
            pathLength={1}
            strokeDasharray={1}
            strokeDashoffset={1 - draw}
            style={{filter: 'drop-shadow(0 0 18px rgba(198,244,50,.6))'}}
          />
          <g opacity={dots}>
            <Dot p={ghost} color="#C9CED4" label="GHOST" ghost />
            <Dot p={you} color={C.volt} label="YOU" />
          </g>
        </g>
      </svg>
      <div
        style={{
          position: 'absolute',
          left: 540 + bx,
          top: 950 + by + 110,
          transform: `translate(-50%,0) scale(${badge})`,
          padding: '14px 30px',
          borderRadius: 999,
          background: C.card,
          border: `3px solid ${C.volt}`,
          fontFamily: FONT,
          fontWeight: 900,
          fontSize: 46,
          color: C.volt,
          whiteSpace: 'nowrap',
        }}
      >
        +7s ahead
      </div>
    </Window>
  );
};

// ---------------------------------------------------------------------------

export const Outro: React.FC = () => {
  const t = useT();
  const s = scene('outro');
  const happy = wordAt('outro', 'happy');
  const ask = ramp(t, happy - 0.3, happy);
  const logo = useSpring(happy - 0.1, {damping: 11, mass: 0.8});
  const card = (label: string, sub: string, icon: string, word: string, x: number) => {
    const p = useSpring(wordAt('outro', word) - 0.1, {damping: 11, mass: 0.6});
    return (
      <div
        style={{
          position: 'absolute',
          left: x,
          top: 900,
          width: 400,
          transform: `translate(-50%,-50%) scale(${p}) rotate(${(1 - p) * 8}deg)`,
          padding: '40px 20px',
          borderRadius: 44,
          background: C.card,
          border: `3px solid ${C.volt}`,
          textAlign: 'center',
          fontFamily: FONT,
          boxShadow: '0 30px 80px rgba(0,0,0,.6)',
        }}
      >
        <div style={{fontSize: 110}}>{icon}</div>
        <div style={{fontSize: 52, fontWeight: 900, color: C.text, marginTop: 10}}>{label}</div>
        <div style={{fontSize: 32, fontWeight: 500, color: C.muted, marginTop: 6}}>{sub}</div>
      </div>
    );
  };
  return (
    <Window id="outro" tail={0.01}>
      <AbsoluteFill style={{opacity: 1 - ask, transform: `scale(${1 - 0.1 * ask})`}}>
        <Headline text="Something off? *Tell us" at={s.start} until={happy} />
        {card('Your tracker', 'e.g. WHOOP 5.0', '⌚', 'tracker', 300)}
        <div
          style={{
            position: 'absolute',
            left: 540,
            top: 900,
            transform: 'translate(-50%,-50%)',
            fontFamily: FONT,
            fontWeight: 900,
            fontSize: 90,
            color: C.volt,
            opacity: ramp(t, wordAt('outro', 'and', 0) - 0.1, wordAt('outro', 'and', 0) + 0.1),
          }}
        >
          +
        </div>
        {card('Your phone', 'e.g. Galaxy S24', '📱', 'phone', 780)}
      </AbsoluteFill>
      <AbsoluteFill style={{alignItems: 'center', justifyContent: 'center', opacity: ask}}>
        <div style={{transform: `scale(${logo})`, marginTop: -200}}>
          <Logo size={280} t={t} />
        </div>
        <div
          style={{
            marginTop: 50,
            fontFamily: FONT,
            fontWeight: 900,
            fontSize: 120,
            letterSpacing: -4,
            color: C.text,
            transform: `scale(${0.8 + 0.2 * logo})`,
            textAlign: 'center',
            lineHeight: 1,
          }}
        >
          Happy <span style={{color: C.volt}}>running!</span>
        </div>
        <div style={{marginTop: 34, fontFamily: FONT, fontWeight: 700, fontSize: 40, color: C.muted, letterSpacing: 6}}>
          ZONE COACH · BETA
        </div>
      </AbsoluteFill>
    </Window>
  );
};
