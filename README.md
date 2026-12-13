# MoonRetest

回归测试太慢，删掉最长的用例又可能让关键功能只剩一条覆盖。MoonRetest 接受团队已有的测试覆盖关系、耗时和优先级，输出可交给 CI 的用例 ID 列表，并逐项列出覆盖它的测试。它不会自动测量代码覆盖率。

| 示例 | 约束 | 输出 |
|---|---|---|
| [smoke](examples/smoke.json) | 登录必跑，支付需要两条不同测试，预算 10 | login、wallet、checkout，得分 27/27，耗时 10 |
| [incident](examples/incident.json) | 只有 5 个时间单位，退款比列表和邮件更重要 | 只选 core，用时 4，得分 20/27，列出两项缺口 |
| [quarantine](examples/quarantine.json) | flaky 已隔离，同步仍要求两次覆盖 | 同步只有一条可用，剩余预算无法弥补 |

## 选择规则

输入的 needs 为目标，copies 指需要的不同用例数，weight 为每个有效覆盖名额的权重。cases 中 cost 与 budget 取相同时间单位。重复覆盖同一目标不能冒充多次。mandatory 必选，excluded 禁用。必选冲突或已超预算会报错。

`select_cases(suite, limit=50000)` 先最大化各目标 weight × min(copies, 已选覆盖数) 之和，再最小化总时长，最后最小化用例数。顺序按原始列表输出，平局按固定搜索顺序决定。先用收益与成本比构造可行方案，再用剩余可达覆盖上界剪枝。最坏时间为指数级。limit 为访问节点数，触顶且搜索未完成时 optimal=false，仍返回有效方案。最高 200 万节点。

用 `evaluate(suite, ids)` 或 JSON 顶层 selected 复算现有清单，explored=0。audit 重建成本及证据，遇到最优声明会重放搜索。available 统计未隔离的全部候选，忽略预算。目标及测试各至多 512 个，copies 1–32，weight 1–10000，cost 0–1000000，budget 0–1000000000。未建模并行调度及测试依赖。

## 安装与复核

MoonBit 0.10.15，Node.js 24。没有第三方运行时依赖，核心算法、输入校验和结果核算由 MoonBit 实现。MIT 许可。

```sh
moon add forey217/moonretest@0.1.0
```

在使用方的 moon.pkg 导入 `"forey217/moonretest"`。完整的 MoonBit 调用见 [api_test.mbt](api_test.mbt)。在本仓库根目录运行

```sh
moon test --target js --deny-warn
npm run verify
node scripts/cli.mjs examples/smoke.json
```

CLI 也可以用 `-` 从标准输入读取。成功返回 ok 与 result。把原始 input 和 result 的内容分别放进同一请求的 input、audit 字段即可复核，成功返回 true。失败返回 ok=false 和 error，进程退出码 2。所有数字使用整数，标识符区分大小写，长度为 1–128 个 UTF-16 单元。请求上限 300 万个 UTF-16 单元。

[独立校验](tests/oracle.test.mjs)在 Node 中从定义穷举 400 组固定种子小样本和三个示例的所有候选解，对比目标值。另测字段拼错、小数、伪造结果和非法输入。小规模对照不构成任意规模性能保证。
