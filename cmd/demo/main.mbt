///|
fn main {
  let suite : @moonretest.Suite = {
    needs: [
      { id: "pay", copies: 2, weight: 10, },
      { id: "auth", copies: 1, weight: 4, },
      { id: "search", copies: 1, weight: 3, },
    ],
    cases: [
      { id: "login", cost: 1, covers: ["auth"], },
      { id: "wallet", cost: 4, covers: ["pay"], },
      { id: "checkout", cost: 5, covers: ["pay", "search"], },
    ],
    mandatory: ["login"],
    excluded: [],
    budget: 10,
  }
  let initial = @moonretest.select_cases(suite)
  @moonretest.audit(suite, initial)
  println("Declared durations: " + initial.to_json().stringify())
  let measured = suite.with_timings([
    { id: "wallet", samples: [6, 6, 7, 6, 5, 6, 5, 6, 7, 23], },
  ])
  let report = @moonretest.review(measured)
  @moonretest.audit(measured, report.plan)
  println("Observed durations: " + report.plan.to_json().stringify())
  for gap in report.gaps {
    println(
      "\{gap.need}: extra budget \{gap.extra_budget}, unavailable \{gap.unavailable}",
    )
  }
}
