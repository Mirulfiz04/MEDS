# Contributing to MEDS

Thanks for helping. MEDS is a student wellness project, so small, clear
changes are easiest to review.

## Report a bug or suggest something

Open an issue at <https://github.com/Mirulfiz04/MEDS/issues/new>. Search
first in case it already exists. Include the steps, what you expected, what
happened, and your phone model and Android version.

Don't put passwords, keys, or personal health details in an issue. If you
find a security or privacy problem, don't post it publicly: message the
maintainer instead.

## Set up

See [Developer setup in the README](README.md#developer-setup). You need
Flutter 3.38.3, Java 17 and the Android SDK.

## Make a change

1. Branch from `main`.
2. Keep the change focused: one fix or feature per pull request.
3. Run `flutter analyze` and `flutter test`. If you touched the backend, also
   run `cd supabase/tests && npm install && npm test`.
4. Open a pull request and say what changed and how you checked it.
5. CI must be green before merging.

Pushes to `main` redeploy the Edge Functions and the website, so don't merge
unfinished work.

## Rules of thumb

- Don't commit secrets. API keys live in Supabase secrets, never in the app.
- Don't change database security (RLS) rules without describing why in the PR.
- Update the docs when behaviour changes. See the table in the README.

## License

By contributing, you agree your work is released under the [MIT License](LICENSE).
