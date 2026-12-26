// Option A (purple) with a visual on every data screen. Run: node visual.mjs
// Labels and thresholds copied from lib/: models/session_analytics.dart (stress),
// screens/home_screen.dart (60-100 bpm), screens/live_session_screen.dart (resting -12..+22).
import { writeFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const CLI = process.env.FIGCRAFT_CLI ?? 'E:\\ArtCraft\\FigCraft\\figcraft-cli.exe';
const A = { accent: '#6A5AE0', strong: '#4F3FC4', tint: '#ECE9FC' };
const C = { bg: '#F5F7FA', surface: '#FFFFFF', sunken: '#EBEEF4', line: '#D5DBE6', ink: '#1B2333', muted: '#5B6779' };
const LEVEL = { Low: ['●', '#0E7490', '#DFF3F8'], Moderate: ['◆', '#92400E', '#FDF0D8'], Elevated: ['▲', '#B42318', '#FDE8E6'] };
const level = pct => pct < 25 ? 'Low' : pct < 50 ? 'Moderate' : 'Elevated';
const EMO = [['Neutral', 46, '#8A94A6'], ['Happy', 22, '#009E73'], ['Sad', 18, '#0072B2'], ['Angry', 9, '#D55E00'], ['Fear', 5, '#CC79A7']];
const HARD = EMO.filter(e => ['Angry', 'Fear', 'Sad', 'Disgust'].includes(e[0])).reduce((s, e) => s + e[1], 0);
// day, min, avg, max bpm, % sad/angry/fear/disgust, main emotion, minutes
const S = [['23 Nov', 66, 72, 81, 14, 'Neutral', 10], ['25 Nov', 68, 74, 83, 18, 'Neutral', 9], ['27 Nov', 65, 71, 80, 12, 'Happy', 11],
  ['29 Nov', 70, 78, 88, 22, 'Neutral', 8], ['1 Dec', 76, 84, 95, 27, 'Neutral', 12], ['3 Dec', 78, 86, 97, 30, 'Neutral', 10], ['Today', 80, 88, 98, HARD, 'Neutral', 12]];
const MINUTES = [80, 84, 88, 96, 98, 91, 86, 81];
const REST = 72;
if (EMO.reduce((s, e) => s + e[1], 0) !== 100 || level(HARD) !== 'Moderate' || MINUTES.reduce((a, b) => a + b) / 8 !== S[6][2]) throw new Error('sample data drifted');

if (level(24) !== 'Low' || level(25) !== 'Moderate' || level(50) !== 'Elevated' || level(56) !== 'Elevated' || level(52) !== 'Elevated') throw new Error('stress cut-offs changed');

const frame = (props, children = [], extra = {}) => ({ type: 'frame', ...extra, props: { fill: 'none', clip: false, ...props }, children });
const col = (p, ch) => frame({ layout: 'vertical', sizingH: 'fill', sizingV: 'hug', gap: 8, ...p }, ch);
const row = (p, ch) => frame({ layout: 'horizontal', sizingH: 'fill', sizingV: 'hug', gap: 8, crossAlign: 'center', ...p }, ch);
const T = (s, size = 15, color = C.ink, weight = 400, p = {}) => ({ type: 'text', text: s, props: { fontFamily: 'Inter', fontSize: size, fontWeight: weight, fill: color, ...p } });
const P = (s, size, color, weight) => T(s, size, color, weight, { sizingH: 'fill', textAutoResize: 'height' });
const rect = (x, y, w, h, fill, p = {}) => ({ type: 'rectangle', x, y, width: Math.max(w, 1), height: h, props: { fill, ...p } });
const dot = (x, y, d, fill, p = {}) => ({ type: 'ellipse', x, y, width: d, height: d, props: { fill, ...p } });
const at = (node, x, y) => ({ ...node, x, y });
const plot = (w, h, ch) => frame({}, ch, { width: w, height: h });
const gapper = () => frame({ sizingH: 'fill' }, [], { height: 1 });
const card = (ch, p = {}) => col({ fill: C.surface, cornerRadius: 16, padding: 14, ...p }, ch);
const title = (t, takeaway) => col({ gap: 2 }, [T(t, 15, C.ink, 600), P(takeaway, 13, C.muted)]);
const badge = (name, suffix = ' stress') => { const [mark, fg, bg] = LEVEL[name]; return row({ sizingH: 'hug', fill: bg, cornerRadius: 999, padding: [3, 10, 3, 10], gap: 6 }, [T(mark, 10, fg, 700), T(name + suffix, 12, fg, 600)]); };
const button = label => row({ fill: A.accent, cornerRadius: 12, padding: [13, 16, 13, 16], mainAlign: 'center' }, [T(label, 15, '#FFFFFF', 600)]);
const note = () => P('Sample data. A wellness estimate, not a medical result.', 12, C.muted);
const loop = (now) => col({ gap: 6 }, [row({ gap: 4 }, [0, 1, 2, 3, 4, 5].map(i => ({ type: 'rectangle', width: 40, height: 6, props: { fill: i <= now ? A.accent : C.line, cornerRadius: 3, sizingH: 'fill' } }))),
  T(`Step ${now + 1} of 6 · ${['Set up', 'Record', 'Analyse', 'Summarise', 'Trends', 'Next session'][now]}`, 13, A.strong, 600)]);
const nav = on => row({ fill: C.surface, padding: [10, 16, 14, 16], mainAlign: 'spaceBetween', stroke: C.line, strokeSides: [1, 0, 0, 0] },
  ['Home', 'History', 'Record', 'Insights', 'Profile'].map(l => l === 'Record'
    ? row({ sizingH: 'hug', fill: A.accent, cornerRadius: 999, padding: [8, 14, 8, 14] }, [T(l, 12, '#FFFFFF', 600)])
    : col({ sizingH: 'hug', gap: 4, crossAlign: 'center' }, [{ type: 'rectangle', width: 16, height: 3, props: { fill: l === on ? A.accent : 'none' } }, T(l, 12, l === on ? A.strong : C.muted, l === on ? 600 : 400)])));

// A scale with a shaded range and a marker: "where am I?" at a glance.
function range(value, lo, hi, min, max, rangeName, w = 322) {
  const x = v => (v - min) / (max - min) * w;
  return col({ gap: 4 }, [plot(w, 34, [
    rect(0, 14, w, 10, C.sunken, { cornerRadius: 5 }), rect(x(lo), 14, x(hi) - x(lo), 10, '#BFD9E2'),
    rect(x(value) - 2, 8, 4, 22, C.ink, { cornerRadius: 2 }), at(T(`${value} bpm`, 12, C.ink, 700), Math.min(x(value) - 22, w - 52), -8),
  ]), row({ mainAlign: 'spaceBetween' }, [T(String(min), 12, C.muted), T(`Shaded: ${rangeName} ${lo}–${hi}`, 12, C.muted), T(String(max), 12, C.muted)])]);
}
// Three labelled zones with the app's own cut-offs (25% and 50%).
function stressScale(pct, w = 322) {
  const zones = [['Low', 0, 25], ['Moderate', 25, 50], ['Elevated', 50, 100]];
  return plot(w, 46, [
    ...zones.map(([n, a, b]) => rect(a / 100 * w + 1, 14, (b - a) / 100 * w - 2, 12, LEVEL[n][2], { stroke: LEVEL[n][1] })),
    ...zones.map(([n, a]) => at(T(n, 12, LEVEL[n][1], 600), a / 100 * w + 2, 30)),
    rect(pct / 100 * w - 2, 8, 4, 24, C.ink, { cornerRadius: 2 }), at(T(`${pct}%`, 12, C.ink, 700), pct / 100 * w - 10, -8)]);
}
function line(values, w, h, labels, lo = 60, hi = 105) {
  const x = i => 6 + i * (w - 12) / (values.length - 1), y = v => h - (v - lo) / (hi - lo) * h;
  const marks = [...new Set([0, values.indexOf(Math.max(...values)), values.length - 1])];
  return col({ gap: 4 }, [plot(w, h, [
    { type: 'vector', path: `M0 ${y(REST)} L${w} ${y(REST)}`, closed: false, props: { fill: 'none', stroke: C.muted, strokeWeight: 1, dashes: [4, 4] } },
    at(T(`Resting ${REST}`, 12, C.muted), w - 72, y(REST) + 3),
    { type: 'vector', path: values.map((v, i) => `${i ? 'L' : 'M'}${x(i)} ${y(v)}`).join(' '), closed: false, props: { fill: 'none', stroke: A.accent, strokeWeight: 2.5, strokeCap: 'round', strokeJoin: 'round' } },
    ...values.map((v, i) => dot(x(i) - 3, y(v) - 3, 6, A.accent)),
    ...marks.map(i => at(T(String(values[i]), 12, C.ink, 700), Math.min(x(i) - 4, w - 18), y(values[i]) - 20))]),
    row({ mainAlign: 'spaceBetween' }, labels.map(l => T(l, 12, C.muted)))]);
}
const emotions = () => col({ gap: 5 }, EMO.map(([n, v, c]) => row({}, [
  frame({ layout: 'horizontal', sizingH: 'fixed', sizingV: 'hug' }, [T(n, 13)], { width: 60, height: 18 }),
  { type: 'rectangle', width: v * 3.5, height: 12, props: { fill: c, cornerRadius: 4 } }, T(`${v}%`, 13, C.muted)])));
// One session as a row: lowest-to-highest bpm bar with the average marked.
function historyRow([day, min, avg, max, pct, emo, mins], q = { '3 Dec': 'Poor', '29 Nov': 'Fair' }[day] ?? 'Good') {
  const w = 334, x = v => (v - 60) / 45 * w;
  return card([row({}, [T(day, 13, C.ink, 600), T(`${mins} min · mostly ${emo.toLowerCase()}`, 12, C.muted), gapper(), badge(level(pct)), T('›', 18, C.muted)]),
    plot(w, 20, [rect(0, 9, w, 2, C.sunken), rect(x(min), 6, x(max) - x(min), 8, '#C9C2FB', { cornerRadius: 4 }), dot(x(avg) - 5, 5, 10, q === 'Poor' ? C.surface : A.strong, { stroke: A.strong, strokeWeight: 2 })]),
    row({ mainAlign: 'spaceBetween' }, [T(`Low ${min}`, 12, C.muted), T(`Average ${avg} bpm`, 12, C.ink, 600), T(`High ${max}`, 12, C.muted)]), sig(q, q === 'Poor' ? ' · less certain' : '')], { padding: [8, 12, 8, 12], gap: 4, cornerRadius: 12 });
}
function shareBars(w = 322) {
  const h = 90, step = w / S.length, y = p => h - p / 50 * h;
  return col({ gap: 4 }, [plot(w, h + 18, [
    { type: 'vector', path: `M0 ${y(25)} L${w} ${y(25)}`, closed: false, props: { fill: 'none', stroke: C.muted, strokeWeight: 1, dashes: [4, 4] } },
    at(T('25% = Moderate starts', 12, C.muted), 0, y(25) - 18),
    ...S.flatMap((s, i) => [rect(i * step + 8, y(s[4]), step - 16, h - y(s[4]), LEVEL[level(s[4])][1], { cornerRadius: [4, 4, 0, 0] }),
      at(T(`${s[4]}`, 12, C.ink, 600), i * step + 14, y(s[4]) - 17), at(T(i === 6 ? 'Now' : `S${i + 1}`, 12, C.muted), i * step + 12, h + 4)])]),
    row({ gap: 12 }, [badge('Low', ''), badge('Moderate', '')])]);
}

// Bars plus a word, so it never relies on colour.
const sig = (q, extra = '') => { const n = { Good: 3, Fair: 2, Poor: 1 }[q], fg = q === 'Good' ? C.muted : '#92400E';
  return row({ gap: 6, sizingH: 'hug' }, [plot(16, 12, [0, 1, 2].map(i => rect(i * 6, 8 - i * 4, 4, 4 + i * 4, i < n ? fg : C.line))), T(`Heart-rate signal: ${q.toLowerCase()}${extra}`, 12, fg, q === 'Good' ? 400 : 600)]); };

// ---- admin helpers (models/admin_*.dart)
const adminNav = on => row({ fill: C.surface, padding: [12, 14, 16, 14], mainAlign: 'spaceBetween', stroke: C.line, strokeSides: [1, 0, 0, 0] },
  ['Dashboard', 'Sessions', 'Insights', 'Users', 'Settings'].map(l => col({ sizingH: 'hug', gap: 4, crossAlign: 'center' }, [{ type: 'rectangle', width: 16, height: 3, props: { fill: l === on ? A.accent : 'none' } }, T(l, 12, l === on ? A.strong : C.muted, l === on ? 600 : 400)])));
const tile = (label, value, hint) => card([T(label, 12, C.muted, 600), T(value, 24, C.ink, 700), P(hint, 12, C.muted)], { padding: 10, gap: 2, cornerRadius: 12 });
const chip = (text, fg = C.muted, bg = C.sunken) => row({ sizingH: 'hug', fill: bg, cornerRadius: 999, padding: [4, 10, 4, 10] }, [T(text, 12, fg, 600)]);
const WARN = ['#92400E', '#FDF0D8'], RISK = ['#B42318', '#FDE8E6'], INFO = [A.strong, A.tint];
const person = (name, sub1, tag, colors) => card([row({}, [col({ gap: 1 }, [T(name, 13, C.ink, 600), P(sub1, 12, C.muted)]), chip(tag, ...colors), T('›', 18, C.muted)])], { padding: [8, 12, 8, 12], cornerRadius: 12 });
const columns = (data, h, w = 330, color = () => A.accent) => { const max = Math.max(...data.map(d => d[1])), step = w / data.length;
  return plot(w, h + 36, data.flatMap(([l, v], i) => [rect(i * step + 8, 18 + h - v / max * h, step - 16, v / max * h, color(v), { cornerRadius: [4, 4, 0, 0] }),
    at(T(String(v), 12, C.ink, 600), i * step + step / 2 - 7, h - v / max * h), at(T(l, 12, C.muted), i * step + step / 2 - 11, h + 22)])); };
const meterBar = (label, pct, w = 330) => col({ gap: 4 }, [row({}, [T(label, 13), gapper(), T(pct + '%', 13, C.ink, 600)]), plot(w, 10, [rect(0, 0, w, 10, C.sunken, { cornerRadius: 5 }), rect(0, 0, w * pct / 100, 10, A.accent, { cornerRadius: 5 })])]);
const split = (parts, w = 330) => { const total = parts.reduce((t, p) => t + p[1], 0); let x = 0;
  return col({ gap: 6 }, [plot(w, 14, parts.map(([, v, c]) => { const r = rect(x, 0, v / total * w - 2, 14, c, { cornerRadius: 3 }); x += v / total * w; return r; })),
    row({ gap: 14 }, parts.map(([n, v, c]) => row({ sizingH: 'hug', gap: 5 }, [{ type: 'rectangle', width: 10, height: 10, props: { fill: c } }, T(`${n} ${v}`, 12, C.muted)])))]); };

// ---- live session: every input is one signalRow, so a new sensor is one more row.
// Sound is not continuous in the app: it is the on-demand "Are you OK?" check-in.
const signalRow = (name, value, detail, visual, last = false) => col({ gap: 4, padding: [8, 0, 8, 0], ...(last ? {} : { stroke: C.line, strokeSides: [0, 0, 1, 0] }) }, [
  row({ crossAlign: 'baseline' }, [frame({ layout: 'horizontal', sizingH: 'fixed', sizingV: 'hug' }, [T(name, 12, C.muted, 600)], { width: 52, height: 15 }), T(value, 18, C.ink, 700), gapper(), T(detail, 12, C.muted)]), visual]);
const bar = (pct, w = 334, fill = A.accent) => plot(w, 8, [rect(0, 0, w, 8, C.sunken, { cornerRadius: 4 }), rect(0, 0, w * pct, 8, fill, { cornerRadius: 4 })]);
const TIMELINE = [['Neutral', 70], ['Happy', 40], ['Neutral', 60], ['Sad', 35], ['Neutral', 47]]; // seconds, total 252 = 04:12
if (TIMELINE.reduce((t, x) => t + x[1], 0) !== 252) throw new Error('timeline drifted');
const timeline = (w = 334) => { let x = 0; const color = n => EMO.find(e => e[0] === n)[2];
  return col({ gap: 4 }, [plot(w, 18, TIMELINE.map(([n, secs]) => { const r = rect(x, 0, secs / 252 * w - 1, 18, color(n), { cornerRadius: 3 }); x += secs / 252 * w; return r; })),
    row({ mainAlign: 'spaceBetween' }, [T('Start', 12, C.muted), T('Now 04:12', 12, C.muted)]),
    row({ gap: 12 }, ['Neutral', 'Happy', 'Sad'].map(n => row({ sizingH: 'hug', gap: 5 }, [{ type: 'rectangle', width: 10, height: 10, props: { fill: color(n) } }, T(n, 12, C.muted)])))]); };
function liveScreen({ listening, noHeart }) {
  return [[row({}, [T('Recording', 18, C.ink, 600), gapper(), T('04:12', 18, C.ink, 600)]), loop(1),
    col({ fill: '#15162A', cornerRadius: 16, padding: 12, gap: 165 }, [
      row({ sizingH: 'hug', gap: 8 }, [{ type: 'ellipse', width: 12, height: 12, props: { fill: '#A99FF7', stroke: '#C9C2FB', strokeWeight: 3 } }, T('Live', 13, '#FFFFFF', 600)]),
      row({ mainAlign: 'center' }, [T('Camera preview', 12, '#A5AFC4')])]),
    card([row({}, [T('Right now', 15, C.ink, 600), gapper(), chip('Overall: Calm', A.strong, A.tint)]),
      signalRow('Face', 'Neutral', '78% confident', bar(0.78)),
      noHeart ? signalRow('Heart', 'No signal', 'camera continues', P('Heart-rate sensor disconnected. Reconnect it or carry on without.', 13, '#92400E'))
        : signalRow('Heart', '84 bpm', 'your range 60–94', col({ gap: 4 }, [plot(334, 12, [rect(0, 2, 334, 8, C.sunken, { cornerRadius: 4 }), rect(20 / 90 * 334, 2, 34 / 90 * 334, 8, '#BFD9E2'), rect(44 / 90 * 334 - 2, 0, 4, 12, C.ink)]), sig('Good')])),
      listening ? signalRow('Sound', 'Listening…', 'answer out loud', col({ gap: 4 }, [P('"Are you OK?"', 13, C.ink), bar(0.55)]), true)
        : signalRow('Sound', 'Calm', 'asked at 03:40 · 71%', bar(0.71), true)], { padding: [10, 12, 4, 12], gap: 0 }),
    card([title('Your face so far', 'Mostly neutral, with a short sad moment.'), timeline()], { padding: 12 }),
    row({ gap: 8 }, [row({ stroke: A.accent, cornerRadius: 12, padding: [13, 8, 13, 8], mainAlign: 'center' }, [T('Pause', 15, A.strong, 600)]),
      row({ stroke: A.accent, cornerRadius: 12, padding: [13, 8, 13, 8], mainAlign: 'center' }, [T('Voice check-in', 15, A.strong, 600)])]),
    button('End session'), note()]];
}

const screens = {
  home: [[T('Good morning, Aina', 22, C.ink, 600), loop(4),
    card([row({}, [T('Last session · today', 13, C.muted, 600), gapper(), badge('Moderate')]),
      title('Your emotions', `${HARD}% of face readings looked sad, angry or fearful.`), stressScale(HARD)]),
    card([title('Your heart rate', 'Average 88 bpm, inside the typical 60–100 range.'), range(88, 60, 100, 40, 130, 'typical'), sig('Good')]),
    card([title('Average bpm, last 7 sessions', 'Rising for the last 4 sessions.'), line(S.map(s => s[2]), 334, 160, S.map((s, i) => i === 6 ? 'Now' : `S${i + 1}`))]),
    button('Start next session'), note()], nav('Home')],
  details: [[row({ gap: 12 }, [T('‹', 24), T('Today, 9:10 · 12 min', 18, C.ink, 600)]), loop(3),
    card([title('Heart rate during the session', 'Peaked at 98 bpm around minute 7, ended at 81.'), line(MINUTES, 334, 180, ['0 min', '6 min', '12 min']), sig('Good', ' · result reliability good')]),
    card([title('Emotions seen', 'Mostly neutral.'), emotions()]),
    card([row({}, [T('Stress indicator', 15, C.ink, 600), gapper(), badge('Moderate', '')]), stressScale(HARD), P('From emotions only: sad + angry + fear = 32%.', 12, C.muted)]),
    button('See your trend'), note()]],
  history: [[T('History', 22, C.ink, 600), P('Bar = lowest to highest heart rate. Dot = average (hollow = weak signal).', 13, C.muted),
    ...S.slice(2).reverse().map(r => historyRow(r)), note()], nav('History')],
  'history-empty': [[T('History', 22, C.ink, 600), card([title('No sessions yet', 'After your first session, each one appears here like this:'),
      col({ opacity: 0.55 }, [historyRow(['Example', 66, 74, 85, 15, 'Neutral', 10])]),
      button('Record your first session')]),
    card([T('How MEDS works', 15, C.ink, 600), ...[['1', 'Set up', 'Camera on, watch or sensor connected.'], ['2', 'Record', 'Sit facing the camera.'], ['3', 'Analyse', 'MEDS reads your face and heart rate.'], ['4', 'Summarise', 'One result for the session.'], ['5', 'Trends', 'Compare with earlier sessions.'], ['6', 'Next session', 'Record again and repeat.']].map(([n, t, d]) => row({ crossAlign: 'min', gap: 12 }, [row({ sizingH: 'hug', fill: A.accent, cornerRadius: 999, padding: [4, 9, 4, 9] }, [T(n, 13, '#FFFFFF', 700)]), col({ gap: 1 }, [T(t, 13, C.ink, 600), P(d, 13, C.muted)])]))], { gap: 10 })], nav('History')],
  insights: [[T('Insights', 22, C.ink, 600), loop(4),
    card([title('Average heart rate (bpm)', 'Up 16 bpm from your first of these 7 sessions.'), line(S.map(s => s[2]), 334, 220, S.map((s, i) => i === 6 ? 'Now' : `S${i + 1}`))]),
    card([title('Difficult emotions per session (%)', 'Moderate in the last 3 sessions.'), shareBars()]),
    card([T('How to read this', 15, C.ink, 600), P('Difficult emotions means sad, angry, fear or disgust. Under 25% is Low, 25–49% Moderate, 50% or more Elevated.', 13)], { fill: A.tint }),
    note()], nav('Insights')],
  live: liveScreen({}),
  'live-listening': liveScreen({ listening: true, noHeart: true }),
  'admin-dashboard': [[T('Dashboard', 22, C.ink, 600), P('Today · what needs your attention first.', 13, C.muted),
    row({ crossAlign: 'min' }, [tile('Live now', '3', 'sessions recording'), tile('AI alerts', '2', 'summaries failed')]),
    row({ crossAlign: 'min' }, [tile('Users', '24', '20 active'), tile('System health', '96%', 'healthy')]),
    card([title('Sessions per day', 'Busiest on Thursday.'), columns([['Mon', 5], ['Tue', 7], ['Wed', 6], ['Thu', 11], ['Fri', 8], ['Sat', 3], ['Sun', 2]], 70)]),
    T('Recent activity', 15, C.ink, 600),
    person('Aina R.', 'Today 9:10 · 12 min', 'Completed', INFO), person('Daniel T.', 'Today 8:45 · AI summary failed', '! Flagged', WARN), person('Mei L.', 'Started 2 min ago', '● Live', INFO),
    person('Ravi S.', 'Yesterday · 8 min', 'Completed', INFO), note()], adminNav('Dashboard')],
  'admin-sessions': [[T('Sessions', 22, C.ink, 600), row({ gap: 6 }, [chip('All 48', '#FFFFFF', A.accent), chip('Live 3'), chip('Completed 39'), chip('Flagged 4')]),
    split([['Completed', 39, A.accent], ['Review', 2, '#8A94A6'], ['Flagged', 4, '#92400E'], ['Live', 3, '#0E7490']]),
    P('Flagged = cancelled, or the AI summary failed. Review = the summary is still being written.', 12, C.muted),
    person('Mei L.', 'Today 9:31 · recording', '● Live', INFO), person('Aina R.', 'Today 9:10 · 12 min · avg 88 bpm', 'Completed', INFO),
    person('Daniel T.', 'Today 8:45 · AI summary failed', '! Flagged', WARN), person('Farah K.', 'Today 8:02 · cancelled before the end', '! Flagged', WARN), person('Jason W.', 'Today 7:50 · summary being written', '… Review', [C.muted, C.sunken]),
    person('Ravi S.', 'Yesterday · 8 min · avg 74 bpm', 'Completed', INFO), person('Nur A.', 'Yesterday · 11 min · avg 81 bpm', 'Completed', INFO),
    person('Siti M.', 'Monday · 9 min · avg 77 bpm', 'Completed', INFO), person('Aina R.', '3 Dec · 10 min · avg 86 bpm', 'Completed', INFO), note()], adminNav('Sessions')],
  'admin-insights': [[T('Insights', 22, C.ink, 600), P('This week.', 13, C.muted),
    card([title('Average stress per day (%)', 'Moderate on Tue, Thu and Fri. No day reached Elevated.'), columns([['Mon', 22], ['Tue', 25], ['Wed', 24], ['Thu', 41], ['Fri', 33], ['Sat', 20], ['Sun', 18]], 90, 330, v => LEVEL[level(v)][1]), row({ gap: 10 }, [badge('Low', ' 0–24'), badge('Moderate', ' 25+'), badge('Elevated', ' 50+')])]),
    card([title('Follow-through', 'How many sessions finish and get a summary.'), meterBar('Sessions completed', 85), meterBar('Summaries reviewed by AI', 92)]),
    T('People to check', 15, C.ink, 600),
    person('Farah K.', 'Stress 56% · AI estimate: High', '▲ Elevated', RISK), person('Daniel T.', 'Stress 52%', '▲ Elevated', RISK),
    card([T('Why someone is listed', 13, C.ink, 600), P('Stress is Elevated: 50% or more of face readings were sad, angry, fearful or disgusted. Same levels the user sees.', 12, C.ink), P('An AI estimate is shown for context. It does not change the level.', 12, C.ink), P('A prompt to check in, not a diagnosis.', 12, C.muted)], { fill: A.tint, gap: 3 })], adminNav('Insights')],
  'admin-users': [[T('Users', 22, C.ink, 600), card([title('24 users', '20 are active.'), split([['Active', 20, A.accent], ['Inactive', 3, '#8A94A6'], ['Blocked', 1, '#B42318']])]),
    row({ fill: C.surface, stroke: C.line, cornerRadius: 12, padding: [10, 12, 10, 12] }, [T('Search name or email', 13, C.muted)]),
    person('Aina R.', 'Last active today · 7 sessions', 'Active', INFO), person('Daniel T.', 'Last active today · 5 sessions', 'Active', INFO),
    person('Farah K.', 'Last active today · 9 sessions', 'Active', INFO), person('Mei L.', 'Recording now · 4 sessions', 'Active', INFO),
    person('Ravi S.', 'Last active yesterday · 3 sessions', 'Active', INFO), person('Nur A.', 'Last active yesterday · 6 sessions', 'Active', INFO),
    person('Jason W.', 'Last active 3 weeks ago · 1 session', 'Inactive', [C.muted, C.sunken]), person('Siti M.', 'Account blocked', 'Blocked', RISK), note()], adminNav('Users')],
  'admin-user-detail': [[row({ gap: 12 }, [T('‹', 24), T('User details', 18, C.ink, 600)]),
    card([row({}, [col({ gap: 1 }, [T('Aina R.', 18, C.ink, 600), P('Last active today, 9:10', 13, C.muted)]), chip('Active', ...INFO)])]),
    row({ crossAlign: 'min' }, [tile('Sessions', '7', 'in total'), tile('Heart rate', '79', 'average bpm'), tile('Emotion', 'Neutral', 'seen most')]),
    card([title('Completion', '6 of 7 sessions were completed.'), meterBar('Completed', 86)]),
    T('Recent sessions', 15, C.ink, 600),
    person('Today, 9:10', '12 min', 'Completed', INFO), person('3 Dec, 14:20', '10 min', 'Completed', INFO), person('1 Dec, 9:05', '12 min', 'Completed', INFO),
    person('29 Nov, 16:40', '8 min', 'Completed', INFO), person('27 Nov, 11:15', 'Cancelled before the end', '! Flagged', WARN),
    button('View full emotion analytics'), note()]],
  // Groups and row names come from screens/admin/admin_settings_screen.dart. Data Retention, Audit Logs and
  // Backup only open info pages in the app today, so they say so instead of looking like working settings.
  'admin-settings': [[row({}, [T('Settings', 22, C.ink, 600), gapper(), chip('Admin', ...INFO)]),
    card([row({}, [T('System status', 15, C.ink, 600), gapper(), T('Open ›', 13, A.strong, 600)]), row({ gap: 6 }, [chip('● Database OK', ...INFO), chip('● Sign-in OK', ...INFO), chip('● Storage OK', ...INFO)]), row({}, [chip('! AI summaries: 2 failed today', ...WARN)])], { gap: 6 }),
    card([T('Stress levels, same for users and admins', 13, C.ink, 600), row({ gap: 6 }, [badge('Low', ' 0–24'), badge('Moderate', ' 25–49')]), row({}, [badge('Elevated', ' 50 and over')]),
      P('Percent of sad, angry, fearful or disgusted face readings.', 12, C.muted)], { gap: 6 }),
    ...[['Account', [['Profile information'], ['Change password'], ['Two-step sign-in', 'On · this device', INFO]]],
      ['Admin access', [['Roles and permissions', 'In Users'], ['Login sessions', 'Sign out all']]],
      ['Data and records', [['Data retention', 'Info only'], ['Audit logs and backup', 'Coming soon'], ['AI and integrations', 'Claude']]]]
      .flatMap(([g, rows]) => [T(g, 13, C.muted, 600), card(rows.map(([n, tag, colors], i) => row({ padding: [9, 0, 9, 0], ...(i < rows.length - 1 ? { stroke: C.line, strokeSides: [0, 0, 1, 0] } : {}) },
        [T(n, 14, C.ink, 500), gapper(), ...(tag ? [chip(tag, ...(colors ?? []))] : []), T('›', 18, C.muted)])), { gap: 0, padding: [2, 12, 2, 12], cornerRadius: 12 })]),
    row({ fill: '#FDE8E6', cornerRadius: 12, padding: [11, 14, 11, 14], mainAlign: 'center' }, [T('Log out of the admin panel', 14, '#B42318', 600)])], adminNav('Settings')],
};

const cmds = [];
Object.entries(screens).forEach(([name, [body, footer]], i) => {
  cmds.push({ command: 'node.create', as: `s${i}`, params: { type: 'frame', x: i * 430, y: 0, width: 390, height: 844, name,
    props: { fill: C.bg, layout: 'vertical', gap: 0, clip: true, sizingH: 'fixed', sizingV: 'fixed' },
    children: [col({ padding: [20, 16, 12, 16], gap: 10, sizingV: 'fill' }, body), ...(footer ? [footer] : [])] } });
  cmds.push({ command: 'file.export', params: { ids: [{ $ref: `s${i}` }], format: 'png', path: join(here, `V-${name}.png`) } });
});
writeFileSync(join(here, 'visual.json'), JSON.stringify(cmds));
try {
  execFileSync(CLI, ['run', join(here, 'visual.json'), '--no-system-fonts', '--out', join(here, 'A-visual.figcraft')], { stdio: ['ignore', 'pipe', 'pipe'] });
  console.log('ok');
} catch (e) {
  console.log('FAIL', String(e.stdout).split('\n').filter(l => l.includes('"ok":false')).join('\n').slice(0, 800), String(e.stderr).slice(0, 800));
  process.exitCode = 1;
}
