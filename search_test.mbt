///|
fn example_suite() -> @moonretest.Suite {
  {
    needs: [
      { id: "a", copies: 1, weight: 5, },
      { id: "b", copies: 1, weight: 6, },
      { id: "c", copies: 1, weight: 6, },
    ],
    cases: [
      { id: "first", cost: 3, covers: ["a"], },
      { id: "second", cost: 4, covers: ["b"], },
      { id: "third", cost: 4, covers: ["c"], },
    ],
    mandatory: [],
    excluded: [],
    budget: 8,
  }
}

///|
test "a truncated density trap is feasible and not certified" {
  let s = example_suite()
  let early = @moonretest.select_cases(s, limit=1)
  assert_true(!early.optimal && early.explored == 1 && early.score == 11)
  @moonretest.audit(s, early)
  let p = @moonretest.select_cases(s)
  assert_true(p.optimal && p.selected == ["second", "third"] && p.score == 12)
  @moonretest.audit(s, p)
  let forged = { ..early, optimal: true, }
  let rejected = try {
    @moonretest.audit(s, forged)
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}

///|
test "a large singleton beats the first density choice even with one visit" {
  let s = example_suite()
  let p = @moonretest.select_cases({ ..s, budget: 4, }, limit=1)
  assert_true(p.cost == 4 && p.score == 6)
}

///|
test "cost then cardinality decide ties, regardless of free duplicates" {
  let s : @moonretest.Suite = {
    needs: [
      { id: "x", copies: 1, weight: 2, },
      { id: "y", copies: 1, weight: 2, },
    ],
    cases: [
      { id: "slow", cost: 2, covers: ["x", "y"], },
      { id: "free", cost: 0, covers: ["x"], },
      { id: "also-free", cost: 0, covers: ["x"], },
      { id: "only-y", cost: 1, covers: ["y"], },
      { id: "together", cost: 1, covers: ["x", "y"], },
    ],
    mandatory: [],
    excluded: [],
    budget: 2,
  }
  let p = @moonretest.select_cases(s)
  assert_true(p.selected == ["together"] && p.cost == 1 && p.optimal)
  let q = @moonretest.select_cases({ ..s, mandatory: ["also-free"], budget: 0, })
  assert_true(q.selected == ["also-free"] && q.score == 2)
  @moonretest.audit(s, p)
}

///|
test "512 equivalent costs can be certified at the root including a fractional remainder" {
  let needs : Array[@moonretest.Need] = Array::makei(512, i => {
    id: i.to_string(),
    copies: 1,
    weight: 100,
  })
  let s : @moonretest.Suite = {
    needs,
    cases: needs.map(n => { id: n.id, cost: 2, covers: [n.id], }),
    mandatory: [],
    excluded: [],
    budget: 17,
  }
  let p = @moonretest.select_cases(s, limit=1)
  assert_true(
    p.optimal && p.score == 800 && p.cost == 16 && p.selected.length() == 8,
  )
  @moonretest.audit(s, p)
}

///|
test "all equal free cases do not inflate evidence or 64-bit prefix bounds" {
  let needs : Array[@moonretest.Need] = Array::makei(512, i => {
    id: i.to_string(),
    copies: 1,
    weight: 10000,
  })
  let ids = needs.map(n => n.id)
  let s : @moonretest.Suite = {
    needs,
    cases: ids.map(id => { id, cost: 0, covers: ids, }),
    mandatory: [],
    excluded: [],
    budget: 0,
  }
  let p = @moonretest.select_cases(s, limit=1)
  assert_true(p.optimal && p.score == 5120000 && p.selected == ["0"])
  assert_true(
    p.evidence[511].available == 512 && p.evidence[0].witnesses == ["0"],
  )
}

///|
test "empty, impossible, and fully mandatory selections remain valid" {
  let s = example_suite()
  let empty = @moonretest.select_cases({ ..s, needs: [], cases: [], })
  assert_true(empty.optimal && empty.target == 0 && empty.selected == [])
  let none = @moonretest.select_cases({ ..s, budget: 1, })
  assert_true(none.optimal && none.score == 0 && none.target == 17)
  let locked = @moonretest.select_cases({
    ..s,
    mandatory: ["third", "first"],
    excluded: ["second"],
  })
  assert_true(locked.optimal && locked.selected == ["first", "third"])
  assert_true(
    locked.evidence[1].available == 0 && locked.evidence[1].missing == 1,
  )
}

///|
test "invalid objectives, selections and witnesses cannot be certified" {
  let s = example_suite()
  let p = @moonretest.select_cases(s)
  for
    q in [
      { ..p, selected: ["first", "first"], },
      { ..p, selected: ["no-such-case"], },
      { ..p, evidence: [], },
      { ..p, score: p.score + 1, },
      { ..p, explored: 0, },
    ] {
    let failed = try {
      @moonretest.audit(s, q)
      false
    } catch {
      _ => true
    }
    assert_true(failed)
  }
  for limit in [0, 2000001] {
    let failed = try {
      ignore(@moonretest.select_cases(s, limit~))
      false
    } catch {
      _ => true
    }
    assert_true(failed)
  }
}
