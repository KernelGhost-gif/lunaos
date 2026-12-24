# LunaOS Step 4 — composition framework decision

## Decision

**Use direct Rust seL4 object construction for this proof-of-concept.** The pinned `seL4/rust-sel4` source already contains a working `spawn-task` example that creates child CNodes, TCBs, ASID-assigned VSpaces, translation tables, frame mappings and notification capabilities. Step 4 follows that exact pinned construction path, using the same compiler, Cargo lock, seL4 revision and loader stack as Step 2.

This is a narrow prototype decision. It does not establish that every LunaOS boot service should be constructed imperatively in one Rust root task.

## Options compared

| Approach | Strength | Trade-off for this milestone |
|---|---|---|
| Direct Rust root task | Exact dynamic seL4 object creation and capability minting; supports an ORBIT supervisor that creates bounded task instances at runtime | CSpace slot allocation, mapping lifetime, ELF loading, rights, cleanup and fault handling are manual |
| Microkit | Declarative protection-domain memory, channels and notifications; generated static system composition | Best fit for a fixed service graph, not a direct drop-in for dynamic application creation |
| CAmkES | Component interfaces, connectors and generated communication glue | Strong static component-composition model, but adds a new build/tooling path without reducing the current dynamic-launch work |
| CapDL | Declarative kernel-object and capability graph; useful for inspection and static boot composition | Strong for reviewed boot-time authority graphs, but a static object specification is not the future ORBIT runtime task manager |

## Why direct Rust now

1. Step 2 already pins `rust-sel4`, seL4 and the AArch64 target; the separate Step 4 workspace reuses those exact revisions.
2. The pinned upstream `spawn-task` example covers the same task-construction primitives required by this test.
3. The milestone uses a small fixed set of service/probe ELFs and needs actual TCB/VSpace/CNode creation and runtime fault observation.
4. Step 4 is kept under `platform/lunacore/step4/`, leaving the original Step 2 image untouched.

The disadvantage is the continuing security-critical role of the bootstrap. It retains task TCB administration and active mapping capabilities, and its inventory is event-sourced rather than an exhaustive kernel dump. Those limitations are documented.

## Follow-on direction

For the next stable service graph, evaluate CapDL for a reviewed static boot object/capability manifest. Microkit may fit if the trusted service graph becomes fixed and static; CAmkES may fit if typed components/connectors become the principal integration model. Keep dynamic native application launch in a narrow ORBIT supervisor with a bounded object pool.

Any framework combination must be validated on the pinned seL4 target. Neither declarative syntax nor generated glue is itself a security proof.

## References

- [Pinned Rust spawn-task example](https://github.com/seL4/rust-sel4/tree/f631577eb7def6fe6fb57fcaf7b8fd61bf144fcc/crates/examples/root-task/spawn-task)
- [Microkit manual](https://docs.sel4.systems/projects/microkit/manual/latest/)
- [CAmkES documentation](https://docs.sel4.systems/projects/camkes/)
- [CapDL documentation](https://docs.sel4.systems/projects/capdl/)
