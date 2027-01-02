# Contributing to AugLang

Read [CLA.md](CLA.md) before proposing changes. Use synthetic fixtures.
Start with a failing example, state its expected behavior, then add a
positive test and a rejection case. For code generation changes compare
the evaluator and the target executable, including exit status. Report
toolchain versions, target and unresolved mutations. Keep performance
claims separate from correctness tests.

For a library change include a small importing program and its tests.
For documentation run each changed command with the named binary.
For compiler issues supply a minimal .aug example, diagnostic, version
and expected behavior. See [governance](GOVERNANCE.md) and
[security reporting](SECURITY.md).
