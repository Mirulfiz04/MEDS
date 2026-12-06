// Throwaway port of lib/services/sensor_filter.dart and the number-crunching of
// insights_calculator.dart (no date labels). Oracle = Dart output files.
use std::collections::{HashMap, HashSet, VecDeque};
use std::time::Instant;

struct Raw { hr: i32, hr_valid: i32, spo2: i32, spo2_valid: i32, ir: i32, red: i32, algo: i32, instant: i32, rate_count: i32, status: String }
struct Out { hr: i32, spo2: i32, quality: &'static str, src: &'static str, hrq: &'static str, source_hr: i32, fixed: i32 }

#[derive(Default)]
struct Filter { hr_h: VecDeque<i32>, spo2_h: VecDeque<i32>, ir_h: VecDeque<i32>, red_h: VecDeque<i32>, hr_disp: i32, spo2_disp: i32, quality: &'static str }
const HR_MIN: i32 = 45; const HR_MAX: i32 = 120;

fn add(q: &mut VecDeque<i32>, v: i32, max: usize) { q.push_back(v); while q.len() > max { q.pop_front(); } }
fn median(v: &mut Vec<i32>) -> i32 { if v.is_empty() { 0 } else { v.sort(); v[v.len() / 2] } }
// Dart: (sum / n).round() -> half away from zero; values are positive here.
fn avg_round(v: &[i32]) -> i32 { (v.iter().map(|&x| x as f64).sum::<f64>() / v.len() as f64).round() as i32 }

impl Filter {
    fn new() -> Self { Filter { quality: "WAITING", ..Default::default() } }
    fn smooth_hr(&self) -> i32 {
        if self.hr_h.is_empty() { return 0; }
        let vals: Vec<i32> = self.hr_h.iter().copied().collect();
        let m = median(&mut vals.clone());
        let clean: Vec<i32> = vals.iter().copied().filter(|v| (v - m).abs() <= 10).collect();
        avg_round(if clean.is_empty() { &vals } else { &clean })
    }
    fn smooth_spo2(&self) -> i32 {
        let v: Vec<i32> = self.spo2_h.iter().copied().filter(|v| *v >= 85 && *v <= 100).collect();
        if v.is_empty() { 0 } else { avg_round(&v) }
    }
    fn calib(hr: i32) -> i32 { if hr <= 0 { 0 } else if hr >= HR_MIN && hr <= HR_MAX { hr } else { 0 } }
    fn fix_double(&self, hr: i32) -> i32 {
        if hr <= 0 { return 0; }
        if hr >= 120 {
            let half = hr / 2;
            let ch = Self::calib(half);
            if self.hr_h.len() >= 2 {
                let recent = self.smooth_hr();
                if ch > 0 && (ch - recent).abs() <= 12 { return half; }
            }
            if self.hr_h.is_empty() && half >= 55 && half <= 95 { return half; }
            return 0;
        }
        hr
    }
    fn hr_stable(&self, c: i32) -> bool {
        if c <= 0 { return false; }
        if self.hr_h.is_empty() { return c >= 50 && c <= 100; }
        let d = (c - self.smooth_hr()).abs();
        if self.hr_h.len() < 4 { d <= 18 } else { d <= 15 }
    }
    fn signal_stable(&self, ir: i32, red: i32) -> bool {
        if ir <= 0 || red <= 0 { return false; }
        if self.ir_h.len() < 5 || self.red_h.len() < 5 { return true; }
        let mi = median(&mut self.ir_h.iter().copied().collect()); let mr = median(&mut self.red_h.iter().copied().collect());
        if mi <= 0 || mr <= 0 { return true; }
        let ic = (ir - mi).abs() as f64 / mi as f64; let rc = (red - mr).abs() as f64 / mr as f64;
        ic <= 0.15 && rc <= 0.15
    }
    fn process(&mut self, r: &Raw) -> Out {
        let (source_hr, src, valid) = if r.hr_valid == 1 && r.hr >= HR_MIN && r.hr <= HR_MAX { (r.hr, "main", true) }
            else if r.algo >= HR_MIN && r.algo <= 160 { (r.algo, "algo_backup", true) }
            else if r.rate_count > 0 && r.instant >= HR_MIN && r.instant <= 160 { (r.instant, "instant_backup", true) }
            else { (0, "none", false) };
        let fixed = self.fix_double(source_hr);
        let cal = Self::calib(fixed);
        let sig_ok = self.signal_stable(r.ir, r.red);
        let accepted = valid && sig_ok && cal >= HR_MIN && cal <= HR_MAX && self.hr_stable(cal);
        if accepted { add(&mut self.hr_h, cal, 10); self.hr_disp = self.smooth_hr(); }
        let spo2_ok = r.spo2_valid == 1 && r.spo2 >= 85 && r.spo2 <= 100;
        if spo2_ok { add(&mut self.spo2_h, r.spo2, 8); self.spo2_disp = self.smooth_spo2(); }
        if r.ir > 0 && r.red > 0 { add(&mut self.ir_h, r.ir, 10); add(&mut self.red_h, r.red, 10); }
        let hrq = if accepted { "stable" } else if self.hr_disp > 0 && source_hr == 0 { "hold_last_hr" }
            else if source_hr == 0 { "no_hr_source" } else if r.hr == 0 && src != "none" { "using_backup" }
            else if !sig_ok { "signal_shift" } else if source_hr >= 120 && fixed == 0 { "spike_filtered" }
            else if cal == 0 { "out_of_range" } else { "filtered_jump" };
        let has_prev = self.hr_disp > 0;
        self.quality = if r.status == "no_finger" { "NO FINGER" } else if accepted { "GOOD" }
            else if has_prev && spo2_ok { "HOLDING HR" } else if has_prev && source_hr == 0 { "HOLDING HR" } else { "BAD SIGNAL" };
        Out { hr: self.hr_disp, spo2: self.spo2_disp, quality: self.quality, src, hrq, source_hr, fixed }
    }
}

fn sensor(dir: &str) {
    let txt = std::fs::read_to_string(format!("{dir}/sensor_in.csv")).unwrap();
    let raws: Vec<Raw> = txt.lines().map(|l| { let p: Vec<&str> = l.split(',').collect(); let n = |i: usize| p[i].parse::<i32>().unwrap();
        Raw { hr: n(0), hr_valid: n(1), spo2: n(2), spo2_valid: n(3), ir: n(4), red: n(5), algo: n(6), instant: n(7), rate_count: n(8), status: p[9].to_string() } }).collect();
    for rep in 0..3 {
        let mut f = Filter::new(); let t = Instant::now(); let mut sink = 0i64;
        for r in &raws { sink += f.process(r).hr as i64; }
        let e = t.elapsed();
        println!("rust SensorFilter rep{rep}: {} readings in {:.3} ms ({:.3} us/reading) sink={sink}", raws.len(), e.as_secs_f64() * 1e3, e.as_secs_f64() * 1e6 / raws.len() as f64);
    }
    let mut f = Filter::new(); let mut s = String::new();
    for r in &raws { let o = f.process(r); s += &format!("{},{},{},{},{},{},{}\n", o.hr, o.spo2, o.quality, o.src, o.hrq, o.source_hr, o.fixed); }
    std::fs::write(format!("{dir}/sensor_rust_out.csv"), s).unwrap();
}

struct Rd { sid: String, emo: String, conf: f64, hr: i32, q: String }
fn insights(dir: &str) {
    let txt = std::fs::read_to_string(format!("{dir}/insights_in.csv")).unwrap();
    let mut sess: Vec<(String, i64, String)> = vec![]; let mut rds: Vec<Rd> = vec![]; let mut w = [0i64; 4];
    for l in txt.lines() { let p: Vec<&str> = l.split(',').collect();
        match p[0] { "S" => sess.push((p[1].into(), p[2].parse().unwrap(), p[3].into())),
            "R" => rds.push(Rd { sid: p[1].into(), emo: p[2].into(), conf: p[3].parse().unwrap(), hr: p[4].parse().unwrap(), q: p[5].into() }),
            _ => for i in 0..4 { w[i] = p[i + 1].parse().unwrap() } } }
    let stressful: HashSet<&str> = ["Angry", "Fear", "Sad", "Disgust"].into();
    let mut last = String::new();
    for rep in 0..5 {
        let t = Instant::now();
        let mut by: HashMap<&str, Vec<&Rd>> = HashMap::new();
        for r in &rds { by.entry(r.sid.as_str()).or_default().push(r); }
        // (stress, hr list, facial emotions)
        let valid = |s: i64, e: i64, incl: bool| -> Vec<(f64, Vec<i32>, Vec<&str>)> {
            let mut out = vec![];
            for (id, st, status) in &sess {
                if status != "completed" { continue; }
                let in_w = *st >= s && if incl { *st <= e } else { *st < e };
                if !in_w { continue; }
                let empty = vec![]; let rs = by.get(id.as_str()).unwrap_or(&empty);
                let facial: Vec<&Rd> = rs.iter().copied().filter(|r| r.conf >= 40.0).collect();
                let hr: Vec<i32> = rs.iter().filter(|r| r.hr > 0 && (r.q == "GOOD" || r.q == "HOLDING HR")).map(|r| r.hr).collect();
                if facial.len() < 3 || hr.is_empty() { continue; }
                let frac = facial.iter().filter(|r| stressful.contains(r.emo.as_str())).count() as f64 / facial.len() as f64;
                out.push((1.0 + frac * 4.0, hr, facial.iter().map(|r| r.emo.as_str()).collect()));
            } out };
        let cur = valid(w[0], w[1], true); let prev = valid(w[2], w[3], false);
        let avg_bpm = |x: &Vec<(f64, Vec<i32>, Vec<&str>)>| { let a: Vec<i32> = x.iter().flat_map(|s| s.1.iter().copied()).collect(); if a.is_empty() { 0.0 } else { a.iter().map(|&v| v as f64).sum::<f64>() / a.len() as f64 } };
        let avg_stress = |x: &Vec<(f64, Vec<i32>, Vec<&str>)>| if x.is_empty() { 0.0 } else { x.iter().map(|s| s.0).sum::<f64>() / x.len() as f64 };
        let delta = |c: f64, p: f64| if p <= 0.0 { 0.0 } else { format!("{:.0}", (c - p) / p * 100.0).parse::<f64>().unwrap() };
        let (cb, pb, cs, ps) = (avg_bpm(&cur), avg_bpm(&prev), avg_stress(&cur), avg_stress(&prev));
        let mut counts: Vec<(String, i32)> = vec![];
        for s in &cur { for e in &s.2 { match counts.iter_mut().find(|c| c.0 == *e) { Some(c) => c.1 += 1, None => counts.push((e.to_string(), 1)) } } }
        let total: i32 = counts.iter().map(|c| c.1).sum();
        counts.sort_by(|a, b| b.1.cmp(&a.1)); // stable, like Dart's List.sort for equal keys? (checked via diff)
        let dist: Vec<String> = counts.iter().map(|c| format!("{}:{}", c.0, c.1)).collect();
        let dt = t.elapsed();
        println!("rust Insights rep{rep}: {} readings in {:.3} ms", rds.len(), dt.as_secs_f64() * 1e3);
        let _ = total;
        last = format!("{} {} {} {} {} {} {} {}\n", cur.len(), counts.iter().map(|c| c.1).sum::<i32>(), cb.round() as i64, delta(cb, pb),
            format!("{:.1}", cs).parse::<f64>().unwrap(), delta(cs, ps), counts[0].0, dist.join(" "));
    }
    // Dart prints doubles like 2.5 / 0.0 ; keep format identical for whole numbers
    std::fs::write(format!("{dir}/insights_rust_out.txt"), last).unwrap();
}
fn main() { let d = std::env::args().nth(1).unwrap_or(".".into()); sensor(&d); insights(&d); }
