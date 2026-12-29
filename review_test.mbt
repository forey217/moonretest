///|
test "frontier includes the unvisited root sibling, including after a cutoff" {
  let s = example_suite()
  let short = @moonretest.review(s, limit=2)
  assert_true(short.plan.score == 11 && short.score_ceiling >= 12)
  let exact = @moonretest.review(s)
  assert_true(exact.plan.optimal && exact.score_ceiling == 12)
  assert_true(exact.gaps.length() == 1)
  let gap = exact.gaps[0]
  assert_true(gap.need == "a" && gap.additions == ["first"])
  assert_true(gap.unavailable == 0 && gap.extra_budget == 3)
}

///|
test "a gap can involve both missing cases and an insufficient budget" {
  let s : @moonretest.Suite = {
    needs: [{ id: "sync", copies: 4, weight: 7, }],
    cases: [
      { id: "flaky", cost: 0, covers: ["sync"], },
      { id: "unit", cost: 1, covers: ["sync"], },
      { id: "slow", cost: 6, covers: ["sync"], },
      { id: "medium", cost: 4, covers: ["sync"], },
    ],
    mandatory: ["unit"],
    excluded: ["flaky"],
    budget: 3,
  }
  let result = @moonretest.review(s)
  assert_true(result.plan.score == 7 && result.gaps.length() == 1)
  let gap = result.gaps[0]
  assert_true(gap.additions == ["medium", "slow"] && gap.unavailable == 1)
  assert_true(gap.extra_cost == 10 && gap.extra_budget == 8)
}

///|
test "observed durations use nearest-rank p90 without mutating the source" {
  let s = example_suite()
  let samples = [99, 1, 2, 4, 8, 5, 3, 7, 6, 9]
  let adjusted = s.with_timings([{ id: "first", samples, }])
  assert_true(adjusted.cases[0].cost == 9 && s.cases[0].cost == 3)
  assert_true(adjusted.cases[1].cost == 4 && samples[0] == 99)
  let p = @moonretest.select_cases(adjusted)
  @moonretest.audit(adjusted, p)
  let fixed = { ..s, mandatory: ["first"], }
  let rejected = try {
    ignore(fixed.with_timings([{ id: "first", samples, }]))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}

///|
test "bad timing batches fail atomically" {
  let s = example_suite()
  let invalid : Array[Array[@moonretest.Timing]] = [
    [{ id: "first", samples: [], }],
    [{ id: "other", samples: [1], }],
    [{ id: "first", samples: [1], }, { id: "first", samples: [2], }],
    [{ id: "first", samples: [-1], }],
    [{ id: "first", samples: [1000001], }],
    [{ id: "first", samples: Array::make(513, 1), }],
  ]
  for batch in invalid {
    let failed = try {
      ignore(s.with_timings(batch))
      false
    } catch {
      _ => true
    }
    assert_true(failed)
  }
  assert_true(s.cases[0].cost == 3)
}
