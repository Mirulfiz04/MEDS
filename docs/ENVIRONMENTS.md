# MEDS environments and release process (design, for approval)

Status: **proposal, not implemented yet.** Most items touch files other branches
are still changing (`lib/services/supabase_service.dart`, `ci.yml`, `web.yml`), so
they start after those merge (see §8). The release mechanics that already exist
(signing, tag → GitHub Release) are in [RELEASE.md](RELEASE.md).

Sized for a student/FYP team with a free budget. Each item is marked:

- **[E] Essential:** do it; it prevents real problems (lost data, a broken app for testers, leaked keys).
- **[N] Nice-to-have:** what a big company does; add it if time allows.

Facts this design relies on (checked 2026-11-29): the repo is **public** (so
GitHub Environments with required reviewers and branch protection are free);
`main` has **no branch protection** yet; there is **one** Supabase project
(`vcgbfnuopsiraxhgwtgb`), and its URL and publishable key are hard-coded in
`lib/services/supabase_service.dart`.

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
| **A. Two free projects: `meds-staging` (dev+test+staging) and `meds-prod`** + local `supabase start` for dev **[E, recommended]** | Free | Real isolation of prod; staging matches prod config | Staging pauses if idle (unpause in the dashboard); uses both free slots |
| B. One free project for everything (today) | Free | Nothing to set up | A bug in testing can break or leak real user data. Not acceptable once there are real users |
| C. Supabase Pro + Branching (a preview DB per PR) **[N]** | ~US$25/mo plus per-branch compute | Each PR gets its own DB; closest to big-company practice | Costs money; overkill for an FYP |

Local dev (`supabase start`) needs Docker Desktop. It runs Postgres, Auth and
functions locally from `supabase/migrations`, so developers never touch the
shared project. **[N]** if Docker is a problem; developers then use `meds-staging`.

Schema as code **[E]**: today the schema lives in the `supabase_setup_*.sql`
files, run by hand. Convert them into ordered files under `supabase/migrations/`
(owned by `meds-backend`) so each environment gets the same schema with
`supabase db push`, and there is a record of what ran where.

## 3. App configuration per environment

**[E] Config via `--dart-define-from-file`** (simpler than full flavors, one code path):

```
config/dev.json      config/staging.json      config/prod.json
{ "SUPABASE_URL": "...", "SUPABASE_PUBLISHABLE_KEY": "...", "ENV": "staging" }
```

`supabase_service.dart` reads `String.fromEnvironment('SUPABASE_URL')` etc. and
fails loudly if they're empty. The publishable key is designed to be public, so
these JSON files can be committed. **Secret keys never go here**; they live only
in Edge Function secrets.

Build: `flutter build apk --release --dart-define-from-file=config/staging.json`.

**[E] Android installs side by side:** a Gradle property picks the suffix and label.

| Env | applicationId | Launcher label |
|---|---|---|
| dev | `com.mirulfiz.meds.dev` | MEDS Dev |
| staging | `com.mirulfiz.meds.staging` | MEDS Staging |
| prod | `com.mirulfiz.meds` | MEDS |

Done with `applicationIdSuffix` and `resValue("string", "app_name", ...)`, selected
by `-Penv=staging` (or proper `productFlavors` if more per-env differences appear).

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
- Required checks: `Flutter app (analyze + tests)`, `Training scripts`, `Edge Functions (type check)` (plus the web build once it exists).
- Branch must be up to date before merging.
- Required review: **1 approval if the team has 2+ people.** With a single owner,
  GitHub doesn't let you approve your own PR, so either skip required review or
  allow admin bypass. Otherwise you lock yourself out.

**Database migrations [E]:**
1. Migration file in a PR, run locally or on staging first.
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
| **Crash reporting [E]** | **Sentry** (`sentry_flutter`; Android + web from one SDK) | Free tier (~5k errors/month) | Data goes to Sentry (US/EU region; pick EU or US and list it in the privacy policy as a cross-border transfer). Turn off default PII, and never attach images or audio |
| | Firebase Crashlytics | Free | Android/iOS only (no web); adds the Firebase setup and `google-services.json` |
| Backend logs **[E]** | Supabase dashboard: API, Auth, Postgres and Edge Function logs | Included | Free plan keeps logs only ~1 day, so check them right after each deploy |
| Uptime **[N]** | UptimeRobot / Better Stack free monitor on the web URL and an Edge Function health endpoint | Free | Emails you when prod is down |
| AI cost **[E]** | Claude console usage + spend limit per environment | Included | The spend limit is the real safety net |

Recommendation: Sentry, one project per env (or one project with an `environment` tag).

## 8. Rollout order

| # | Step | When | Effort | Level |
|---|---|---|---|---|
| 1 | Branch protection on `main` + turn on Dependabot | **Now** (GitHub settings only; just make sure the required check names match after the web workflow lands) | 15 min | E |
| 2 | Create the `meds-prod` Supabase project; make the current project `meds-staging` (or the reverse, if real user data already exists in the current one, which stays prod) | Now, with `meds-backend` | 1–2 h | E |
| 3 | Spend-limited Claude key per environment | Now | 15 min | E |
| 4 | GitHub Environments `staging` / `production` with secrets; move the keystore and prod Supabase token into `production` | After `release/signing` merges | 30 min | E |
| 5 | `config/*.json` + `String.fromEnvironment` in `supabase_service.dart`; staging banner | After the web, app and backend branches merge (they touch `supabase_service.dart`) | 2–3 h | E |
| 6 | Android `.dev`/`.staging` suffix + label | After `release/signing` merges | 1 h | E |
| 7 | Schema → `supabase/migrations/`; CI applies them staging → prod | With `meds-backend` | 3–5 h | E |
| 8 | Web hosting per env (Cloudflare Pages) + PR previews | After `web/flutter-web` merges | 2 h | E |
| 9 | Pipeline: `main` → staging, tag → approve → prod (edits `ci.yml`, `web.yml`) | After 4–8 | 3–4 h | E |
| 10 | Sentry | After 5 | 1–2 h | E |
| 11 | Smoke-test checklist; then automated Playwright web smoke test | After 9 | 30 min / 3 h | E / N |
| 12 | Per-env icons, uptime monitors, coverage gate, Supabase Branching | Any time | varies | N |

Decisions needed from the user:
1. Option A for Supabase (2 free projects + local dev)? And does the **current**
   project already hold real user data? If yes, it stays **prod** and a new
   staging project is created instead.
2. Web hosting: Cloudflare Pages (recommended), or GitHub Pages for prod plus previews elsewhere?
3. Team size: is required PR review on (2+ people) or off (solo)?
4. Sentry (web + Android) or Crashlytics (Android only)?
