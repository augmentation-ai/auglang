# Equality saturation and refinement proofs

Run `auglang superopt file.aug` to print optimized AugLang. The CLI flattens
sibling imports. Formatting accepts the result as an ordinary source module.
The optimizer handles single-return pure functions over unqualified Int and
Bool parameters. Other items pass through unchanged.
 
Mark functions with `@prove`. The CLI checks them before building
or running a linked module. Run `auglang prove file.aug > proof.txt` to
record obligations and derivation methods. Run
`auglang prove file.aug --verify proof.txt` to replay the derivation against
the source and compare every receipt byte.
Receipts bind the canonical module hash. Proofs assume callers
respect declared parameter refinements.

The prover checks signed Int operations, affine inequalities, ordered
branches, immutable integer lists, checked indexing, assignments and scalar
helper calls.
Some valid obligations can remain
unproved. Arithmetic or resource limits return an error. Bounded nonlinear
multiplication uses endpoint bounds. Division and remainder check zero and
the minimum signed integer divided by minus one.

Counted while loops in the supported fragment have a known entry, a literal
exclusive upper limit, and one unit increment of the induction variable.
Realtime receipts also record the existing compiler's finite operation count
after bounded repeat_tick expansion. This count measures modeled operations.
Unrecognized control flow and unresolved obligations fail closed.
See examples/foundation/checked_rules.aug for executable examples.
