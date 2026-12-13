///|
test "public multicover and selected baseline" {
  let s : @moonretest.Suite = {
    needs: [{ id: "X", copies: 2, weight: 7, }],
    cases: [
      { id: "a", cost: 1, covers: ["X"], },
      { id: "b", cost: 1, covers: ["X"], },
    ],
    mandatory: [],
    excluded: [],
    budget: 2,
  }
  let p = @moonretest.select_cases(s)
  assert_true(p.optimal && p.score == 14 && p.evidence[0].missing == 0)
  @moonretest.audit(s, p)
  let base = @moonretest.evaluate(s, ["b"])
  assert_true(base.cost == 1 && base.score == 7)
  @moonretest.audit(s, base)
}

///|
test "required test cannot be excluded" {
  let s : @moonretest.Suite = {
    needs: [],
    cases: [{ id: "a", cost: 0, covers: [], }],
    mandatory: ["a"],
    excluded: ["a"],
    budget: 0,
  }
  let failed = try @moonretest.select_cases(s).optimal == false catch {
    _ => true
  }
  assert_true(failed)
}
