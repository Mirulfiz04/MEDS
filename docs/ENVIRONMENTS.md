# MEDS environments and release process (design, for approval)

Status: **proposal, not implemented yet.** Most items touch files other branches
are still changing (`lib/services/supabase_service.dart`, `ci.yml`, `web.yml`), so
they start after those merge (see §8). The release mechanics that already exist
(signing, tag → GitHub Release) are in [RELEASE.md](RELEASE.md).

**Deploy gating (#71), where it stands:** `main` is protected and pull requests
build the web app, but every merge to `main` still publishes the website
(`web.yml`, environment `github-pages`) and deploys the Edge Functions
(`ci.yml`, environment `production`) with no approval. The owner chooses one:

| Choice | What the owner does | Code change |
|---|---|---|
| **0. Keep as is** | Nothing | None |
| **1. Approval before each live deploy (recommended)** | Settings → Environments → `production` and `github-pages` → tick **Required reviewers** → add yourself | None. The deploy jobs wait for a click |
| **2. Deploy only from a `v*` tag, with approval** (§5) | Same as 1, plus tell the team | Move both deploys to tag pushes (a small PR) |
| **3. A staging copy first** | Create the `meds-staging` Supabase project and a staging web host (§2, §4) | Larger (§8 rows 5–8) |

Choice 1 costs one click per merge. Turn it on right after a merge, not in the middle of a release.

Sized for a student/FYP team with a free budget. Each item is marked:

- **[E] Essential now:** cheap, and protects what already exists today.
- **[L] Before real users / public launch:** needed once people outside the team depend on the app. Safe to wait until then.
- **[N] Nice-to-have:** what a big company does; add it if time allows.

Facts this design relies on (checked 2026-11-30): the repo is **public** (so
GitHub Environments with required reviewers and branch protection are free);
`main` has **no branch protection** yet; there is **one** Supabase project
(`vcgbfnuopsiraxhgwtgb`), and its URL and publishable key are hard-coded in
`lib/services/supabase_service.dart`; and `web.yml` **publishes the website to
the public GitHub Pages site on every push to `main`**, with no staging step or
approval (pull requests only build it). Likewise `deploy-functions` in
`ci.yml` deploys **all** Edge Functions to the live project on every push to
`main`. Until the pipeline in §5 exists, a bad merge to `main` goes straight to
the live site and backend, which is why branch protection is the first step.

---

## 1. Environments

| Env | Purpose | Who uses it | Data | Backend | App / web |
|---|---|---|---|---|---|
| **dev** | Write and try code | Developers | Fake/seed only | Local `supabase start`, or the shared non-prod project | `flutter run`, app `MEDS Dev` (`.dev`) |
| **test / QA** | Run the QA test plan on a fixed build | QA | Fake test accounts, reset freely | Same non-prod project as staging (see §2) | PR preview web URL, APK artifact from the PR |
| **staging** (pre-prod) | Final check of exactly what will ship; same config as prod | QA, lead, invited evaluators | Fake/demo data only | Non-prod project, same schema and functions as prod | `MEDS Staging` (`.staging`), staging web URL |
| **production** | Real users | Testers/evaluators, the public later | **Only place with real user data** | Prod project | `MEDS` (`com.mirulfiz.meds`), prod web URL |

Rules:
- **[E]** No real user data (faces, voice, heart rate, emails) outside prod. Never copy prod data down; seed non-prod with a script.
- **[E]** No secret is shared between environments: each has its own Supabase keys, Claude key, and email keys.
- **[N]** Separate test and staging backends. Below, test and staging share one project to stay free.

## 2. Backend per environment (coordinate with `meds-backend`)

Each environment needs its own Supabase URL and key, Edge Function secrets
(`ANTHROPIC_API_KEY`, `RESEND_API_KEY`/SendGrid), and its own **Claude key with
its own spend limit** (non-prod: a few dollars; prod: the real budget).

The Supabase free plan allows **2 active projects** per account, and free
projects **pause after ~1 week with no activity**. Options:

| Option | Cost | Pros | Cons |
|---|---|---|---|
| **A. Two free projects: `meds-staging` (dev+test+staging) and `meds-prod`** + local `supabase start` for dev **[L, recommended; becomes [E] the day real users sign up]** | Free | Real isolation of prod; staging matches prod config | Staging pauses if idle (unpause in the dashboard); uses both free slots |
| B. One free project for everything (today) | Free | Nothing to set up | A bug in testing can break or leak real user data. Not acceptable once there are real users |
| C. Supabase Pro + Branching (a preview DB per PR) **[N]** | ~US$25/mo plus per-branch compute | Each PR gets its own DB; closest to big-company practice | Costs money; overkill for an FYP |

**Which project is which:** treat the existing project (`vcgbfnuopsiraxhgwtgb`)
as **production**. Sign-up already stores consent, age group and category, and
the AI and email functions are deployed there, so it likely holds real tester
data (the backend session can't see the live project; the user can confirm in
30 seconds under Authentication → Users and Table Editor row counts). **Don't wipe
or recreate it.** Create `meds-staging` as the new project.

Local dev (`supabase start`) needs Docker Desktop, and **this PC has neither
Docker nor the Supabase CLI**, so it's not possible until Docker is installed
(a user decision). Until then developers use `meds-staging`. A third project for
dev isn't allowed on the free plan. The backend session (branch `backend/review`)
has proposed `supabase/migrations/` (13 ordered files) and a minimal
`supabase/config.toml`; nothing has been applied anywhere yet. Free plan
facts (backend session, Nov 2026): 2 active projects, 500 MB DB each, projects
pause after 1 week idle, **no automatic backups**.

Schema as code **[L]**: today the schema lives in the `supabase_setup_*.sql`
files, run by hand. Convert them into ordered files under `supabase/migrations/`
(owned by `meds-backend`) so each environment gets the same schema with
`supabase db push`, and there is a record of what ran where.

## 3. App configuration per environment

**[L] Config via `--dart-define-from-file`** (simpler than full flavors, one code path; needed as soon as a second Supabase project exists):

```
config/dev.json      config/staging.json      config/prod.json
{ "SUPABASE_URL": "...", "SUPABASE_PUBLISHABLE_KEY": "...", "ENV": "staging" }
```

`supabase_service.dart` reads `String.fromEnvironment('SUPABASE_URL')` etc. and
fails loudly if they're empty. The publishable key is designed to be public, so
these JSON files can be committed. **Secret keys never go here**; they live only
in Edge Function secrets.

Build: `flutter build apk --release --dart-define-from-file=config/staging.json`.

**[L] Android installs side by side:** Gradle `productFlavors` (`dev`, `staging`, `prod`),
built with Flutter's documented `--flavor staging` flag, which combines with `--dart-define-from-file`.

| Env | applicationId | Launcher label |
|---|---|---|
| dev | `com.mirulfiz.meds.dev` | MEDS Dev |
| staging | `com.mirulfiz.meds.staging` | MEDS Staging |
| prod | `com.mirulfiz.meds` | MEDS |

Each flavor sets `applicationIdSuffix` and `resValue("string", "app_name", ...)`.
Flavors change the build commands and CI (`flutter build apk --flavor staging ...`,
and the output folder changes), so do this together with step 8, not on its own.

- **[N]** A different launcher icon per env (an orange "S" badge for staging) so nobody tests on prod by accident.
- **[E]** A small "STAGING" banner in the app when `ENV != prod` (a one-line `Banner` widget).

**Versioning [E]:** semver in `pubspec.yaml` (`1.2.0`); CI sets the build number:
`flutter build ... --build-name=1.2.0 --build-number=${{ github.run_number }}`.
Every build then has a unique, increasing number, which Play requires.
Tags `v1.2.0` mark prod releases; staging builds show `1.2.0-staging+<run>`.

## 4. Web per environment

GitHub Pages serves **one site per repo**, so it can't host staging and prod side by side.

| Option | Cost | Result |
|---|---|---|
| **A. Cloudflare Pages (or Netlify) for everything [recommended]** | Free | Prod on the main URL, staging on a `staging` branch alias, and an automatic **preview URL per PR** for QA |
| B. GitHub Pages for prod + Cloudflare/Netlify for previews/staging | Free | Keeps the current Pages plan, but two hosting setups |
| C. A second repo (`MEDS-staging`) with its own Pages | Free | Clunky: pushing build output to another repo |

Each web environment must be added to its Supabase project's **Auth → URL
Configuration** (site URL and redirect URLs). For PR previews, add the wildcard
pattern for the preview domain to the **staging** project only.

## 5. Git and CI/CD flow

**Branching [E]: trunk-based.** Short-lived branches (`feat/…`, `fix/…`) → PR →
`main`. `main` is always releasable. Releases are tags, with no long-lived
`develop` or `release` branches.

```
feature branch ──PR──▶ CI: analyze, test, build; web preview URL; APK artifact
                         │  review + QA on the preview (test env)
                         ▼
                  merge to main ──▶ auto-deploy to STAGING
                                    (staging web, staging APK, staging DB migrations + functions)
                                    smoke test
                         │
                  git tag v1.2.0 ──▶ GitHub Environment "production" waits for manual approval
                                    ──▶ prod DB migrations, prod functions, prod web,
                                        signed APK/AAB + GitHub Release (→ Play later)
                                    smoke test
```

**GitHub Environments [E]:** `staging` (no approval) and `production` (required
reviewer = the lead/owner, deploys only from `v*` tags). Prod secrets
(`SUPABASE_ACCESS_TOKEN` for prod, the keystore) are stored **only** in the
`production` environment, so a PR or a staging job can never read them.

**Branch protection on `main` [E]:**
- No direct pushes or force-pushes; changes go through PRs.
- Required checks, matched by **exact job name** (a misspelled name makes PRs wait forever): `Flutter app (analyze + tests)`, `Training scripts (self-checks)`, `Supabase Edge Functions (type check)`, `Build iOS (compile check, no signing)`. `web.yml` now builds on pull requests too (`Web app (build)`); add it to this list once it has passed on a PR.
- Branch must be up to date before merging.
- Required review: **1 approval if the team has 2+ people.** With a single owner,
  GitHub doesn't let you approve your own PR, so either skip required review or
  allow admin bypass. Otherwise you lock yourself out.

**Database migrations [E]:**
0. **One-time baseline for prod:** the live DB already ran migration files 1–12 by
   hand (the user must confirm, e.g. that the function `take_rate_limit` exists).
   Mark them applied without running any SQL: `supabase migration repair --status applied <version>`
   for each. After that, `supabase db push` applies only new files. Run the CLI
   as `npx supabase@3.1.0 ...` (the version `ci.yml` already pins).
1. Migration file in a PR. **CI check that needs no Docker:** the backend's
   `cd supabase/tests && npm ci && npm test` (PGlite) builds a fresh DB from all
   migrations twice, runs ~40 security checks, and fails if the migrations drift
   from the `supabase_setup_*.sql` files. Add it as a CI job and a required check.
2. Merge → applied to staging automatically (`supabase db push` against staging).
3. Tag → applied to prod after approval, **before** the new app or web goes live.
4. Write migrations backwards-compatible (add columns/tables; don't rename or
   drop in the same release), so the old app still works while users update.
5. Rollback: a forward "undo" migration, not `DROP` in panic. Before risky
   migrations, take a prod backup (free plan: **no automatic point-in-time
   recovery**, so run `supabase db dump` and keep the file privately, never in the repo).

**Release checklist [E]** (in `docs/RELEASE.md`): version bumped; CHANGELOG/notes;
CI green on `main`; QA test plan passed on staging; migrations reviewed and applied
to staging; spend limits set; tag; approve prod; smoke test; announce.

**Smoke test after each deploy [E]** (5 minutes, by hand at first; **[N]** automate with
Playwright for web): app opens → sign in with a test account → dashboard loads →
start a camera-only session → AI summary returns → sign out. Check the Supabase logs for new errors.

**Rollback [E]:**
- Web: redeploy the previous build (Cloudflare/Netlify have a "rollback" button; for Pages, re-run the previous tag's workflow).
- Android APK: point testers back to the previous GitHub Release. Play: halt the staged rollout and upload a fixed build with a **higher** build number (Play never accepts a lower one).
- Edge Functions: redeploy the previous tag (`git checkout v1.1.0 && supabase functions deploy`).
- DB: forward-fix migration; restore from the dump only as a last resort.

## 6. Quality gates

| Stage | Must pass | Who approves |
|---|---|---|
| PR | `flutter analyze` (add `flutter_lints`; today analyze runs no lints, QA F-09), `flutter test`, Python self-checks, `deno check`, web build, APK build | Reviewer (CI is automatic) |
| PR touching `supabase/`, auth, RLS, or the AI proxy | The above + a security review (RLS policies, no secrets in code, rate limits) | `meds-backend` / lead |
| Staging | Smoke test + QA test plan (`docs/qa/TEST_PLAN.md`) for the changed areas; no new errors in logs | QA |
| Production | Release checklist done; QA sign-off on staging | Lead (GitHub Environment approval) |

**[N]** Code coverage threshold, dependency scanning (Dependabot is free, so turn it on), a performance budget for the web build.

## 7. Observability

| What | Option | Cost | Notes |
|---|---|---|---|
| **Crash reporting [L]** | **Sentry** (`sentry_flutter`; Android + web from one SDK) | Free tier (check current pricing and quota) | Data goes to Sentry (US/EU region; pick EU or US and list it in the privacy policy as a cross-border transfer). Turn off default PII, and never attach images or audio |
| | Firebase Crashlytics | Free | Android/iOS only (no web); adds the Firebase setup and `google-services.json` |
| Backend logs **[E]** | Supabase dashboard: API, Auth, Postgres and Edge Function logs | Included | Free plan keeps logs only ~1 day, so check them right after each deploy |
| Uptime **[N]** | UptimeRobot / Better Stack free monitor on the web URL and an Edge Function health endpoint | Free | Emails you when prod is down |
| AI cost **[E]** | Claude console usage + spend limit per environment | Included | The spend limit is the real safety net |

Recommendation: Sentry, one project per env (or one project with an `environment` tag).

## 8. Rollout order

| # | Step | When | Effort | Level |
|---|---|---|---|---|
| 1 | Branch protection on `main` + turn on Dependabot (GitHub settings only; use the exact check names from §5) | **Now** | 15 min | E |
| 2 | Spend limit on the Claude key in use, and a separate low-limit key for non-prod as soon as one exists | **Now** | 15 min | E |
| 3 | Habit + checklist: `supabase db dump` before any risky migration (kept privately), and the manual smoke test from §5 in `docs/RELEASE.md` | **Now** | 30 min | E |
| 4 | GitHub Environments `staging` / `production`; move the keystore and prod Supabase token from repo secrets into `production` | After `release/signing` merges | 30 min | E |
| 5 | Create the new `meds-staging` Supabase project; the current project stays **prod** (don't recreate it); baseline prod's migrations with `migration repair` (§5) | With `meds-backend`; **[E] as soon as testers hold real data, which is likely already true** | 1–2 h | L → E |
| 6 | `config/*.json` + `String.fromEnvironment` in `supabase_service.dart`; staging banner | After the app and backend branches merge (they touch `supabase_service.dart`) | 2–3 h | L |
| 7 | Schema → `supabase/migrations/` (+ `supabase init`); CI applies them staging → prod | With `meds-backend` | 3–5 h | L |
| 8 | Pipeline: `main` → staging, tag → approve → prod; make `web.yml` build on PRs and deploy only through the `production` environment; Android flavors (§3) | After 4–7 (edits `ci.yml` and `web.yml`) | 4–6 h | L |
| 9 | Web hosting per env (Cloudflare Pages) + PR previews | After 8 | 2 h | L (N if prod-only Pages is enough) |
| 10 | Sentry | After 6 | 1–2 h | L |
| 11 | Automated Playwright smoke test, per-env icons, uptime monitors, coverage gate, Supabase Branching | Any time | varies | N |

Decisions needed from the user:
1. Option A for Supabase (current project = prod, a new free staging project; dev
   on staging until Docker is installed)? Please also check the current project's
   Authentication → Users count: if it has real testers, step 5 is essential now.
2. Web hosting: Cloudflare Pages (recommended), or GitHub Pages for prod plus previews elsewhere?
3. Team size: is required PR review on (2+ people) or off (solo)?
4. Sentry (web + Android) or Crashlytics (Android only)?
