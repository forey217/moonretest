# Changelog

## 0.2.0

- Target MoonBit 1.0.0-rc3 and verify public interfaces, release builds and the executable example in CI.
- Add `review` for a certified score ceiling and per-requirement suggestions, and `Suite::with_timings` for nearest-rank p90 costs.
- Prune on cost and coverage, compare marginal gains exactly and consider affordable singletons before searching.
- Keep the original Plan fields. The selected cases for tied optima and node counts can differ between versions. Replay with the solver version and duration data that produced the plan.
- Reject duplicate JSON keys and fractional or exponential number tokens. Use integer literals for costs and limits.

## 0.1.0

Initial bounded multicover solver, external selection scoring, audit and JSON interface.
