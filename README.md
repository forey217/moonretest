# MoonRetest

[![CI](https://github.com/forey217/moonretest/actions/workflows/ci.yml/badge.svg)](https://github.com/forey217/moonretest/actions/workflows/ci.yml) · [Mooncakes](https://mooncakes.io/docs/forey217/moonretest@0.2.0) · [MIT](LICENSE) · [变更记录](CHANGELOG.md)

合并代码前只有 10 分钟。登录必须跑，支付要有两条不同测试，哪些用例能留下？MoonRetest 读取已有的覆盖表和耗时，返回可运行的用例 ID、覆盖证据和最优性状态。加入历史耗时后，可以看到哪些风险仍未覆盖、要补多少预算。

## 从仓库运行

使用 [MoonBit](https://www.moonbitlang.com/download/) `moonc 1.0.0-rc3+59b6157b9` 和配套 core。核心库及示例均由 MoonBit 实现，无第三方运行时依赖。JS 后端和命令行示例使用 Node.js 24。

```sh
git clone https://github.com/forey217/moonretest.git
cd moonretest
moon version --all
moon run cmd/demo --target js
```

[演示源码](cmd/demo/main.mbt)先按预设耗时选出 login、wallet、checkout，得 27/27，成本 10。wallet 的历史耗时第 90 百分位变为 7 后，保留 login 和 checkout，得 17/27，成本 6。要保留现有选择并补齐支付覆盖，需要再增加 3 个时间单位。

## 作为依赖使用

在使用方的 MoonBit 模块根目录运行 `moon add forey217/moonretest@0.2.0`。在示例目录的 `moon.pkg` 写入

```moonbit
import {
  "forey217/moonretest",
}

pkgtype(kind: "executable")
```

同目录的 `main.mbt` 可直接运行以下示例。若使用 `cmd/demo` 作为目录，执行 `moon run cmd/demo --target js`。

```moonbit
fn main {
  let suite : @moonretest.Suite = {
    needs: [{ id: "pay", copies: 2, weight: 10 }],
    cases: [
      { id: "wallet", cost: 4, covers: ["pay"] },
      { id: "checkout", cost: 5, covers: ["pay"] },
    ],
    mandatory: [], excluded: [], budget: 6,
  }
  let r = @moonretest.review(suite)
  @moonretest.audit(suite, r.plan)
  println(r.plan.to_json().stringify())
  println(r.gaps[0].extra_budget) // 3
}
```

## 用 JSON 接入 CI

在仓库根目录运行以下命令。`npm run build` 将 MoonBit 编译为本地 JS 模块，脚本只处理文件和终端输入输出。

```sh
npm run build
node scripts/cli.mjs examples/smoke.json
node scripts/cli.mjs examples/timing-review.json
node scripts/cli.mjs examples/incident.json
node scripts/cli.mjs examples/quarantine.json
```

| 请求 | 关键结果 |
|---|---|
| [smoke](examples/smoke.json) | `selected` 包含三项，`score=27`，`optimal=true` |
| [timing-review](examples/timing-review.json) | `plan.score=17`，`score_ceiling=17`，建议补跑 wallet |
| [incident](examples/incident.json) | 退款权重 20，预算 5，只选 core，得 20/27 |
| [quarantine](examples/quarantine.json) | 隔离 flaky 后同步只有一条可用，加入 `"review":true` 会报告 `unavailable=1` |

请求根对象必须含 `input`。下列模式互斥。每种模式都可以带与原始用例 ID 匹配的 `timings`。

| 其他顶层字段 | MoonBit 接口 | 作用 |
|---|---|---|
| 无或 `limit` | `select_cases` | 返回 Plan，默认搜索 50,000 个节点 |
| `review: true`，可加 `limit` | `review` | 返回 Plan、可证明的得分上界、逐项补测建议 |
| `selected: ["login"]` | `evaluate` | 复算给定清单，不运行搜索，`explored=0` |
| `audit: <Plan>` | `audit` | 重建成本及证据，最优声明按原节点预算重放搜索 |

`timings` 是 `[{"id":"wallet","samples":[6,7,6]}]` 这样的记录数组。`suite.with_timings(records)` 复制用例并用从小到大第 `ceil(0.9 × n)` 个值替换耗时，缺记录时沿用原值。每个 ID 只能出现一次，每组 1–512 个整数，单位与预算一致。若必跑项超过预算会报错。复核时使用同样的输入、耗时记录和库版本。`review` 的复核对象是 `result.plan`。

`node scripts/cli.mjs -` 也接受标准输入。成功返回 `{"ok":true,"result":...}`，复核通过时 result 为 true。输入错误返回 `ok=false` 与 `error`，退出码 2。读文件或构建错误退出码 1。数字使用整数记法，重复键、未知字段、冲突选项会被拒绝。请求至多 300 万个 UTF-16 单元。

## 如何理解结果

- 用例成本之和不得超过 `budget`。`mandatory` 必选，`excluded` 禁选。目标得分为 `Σ weight × min(copies, 选中且命中的不同用例数)`。优先最大化得分，再最小化总成本，最后最小化用例数。输出按原用例顺序排列。
- `evidence` 列出每个目标的见证用例、缺少的次数和未禁用的候选总数。`gaps` 保留已有清单，逐项目标选择最便宜的补测组合。`extra_cost` 是新增用时，`extra_budget` 已扣除剩余预算，`unavailable` 是用尽可用候选后仍缺的次数。一个用例可能覆盖多个目标，不能直接把各项成本相加。
- `optimal=false` 表示搜索被截断，仍返回可行选择。最优得分位于 `[plan.score, score_ceiling]`。上下界相同时，耗时和用例数仍可能有优化空间。`audit` 检查可行性和最优性声明，不能证明日志或运行来源真实。
- 目标及测试各至多 512 个。`copies` 为 1–32，`weight` 为 1–10000，`cost` 为 0–1000000，`budget` 为 0–1000000000，`limit` 为 1–2000000。标识符区分大小写，长度 1–128 个 UTF-16 单元，不能为空白。调用方提供覆盖关系，本库不采集覆盖率，也不模拟并发或前置依赖。

## 算法与复核

[搜索](solve.mbt)先保留必跑项，再根据实际新增覆盖动态更新收益，比较全部单用例扩展。分支限界使用[分数背包上界](bounds.mbt)和剩余覆盖次数的较小值。整数交叉乘法比较收益率，64 位前缀和避免密集输入溢出。提前结束时统计尚未搜索的子树上界。最坏时间仍为指数级。

```sh
moon fmt --check
moon check --target js --deny-warn
moon build --target js --release --deny-warn
moon test --target js --deny-warn
npm run verify
```

[CI](.github/workflows/ci.yml)另测 Wasm、Wasm GC、Linux native 和 JS release，校验公开接口与演示。[独立枚举](tests/oracle.test.mjs)核对 400 组小样本和 1,000 组限次搜索，对比三层目标、未搜索上界和补测成本。[边界测试](search_test.mbt)包括 512 个目标和 512 个用例。随机小样本不能替代真实项目负载评估。
