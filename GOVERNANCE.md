# AugLang governance

Augmentation AI stewards the project.
It appoints maintainers, resolves escalations and approves
releases, licensing changes, trademark permissions and the roadmap.
Maintainers review patches, reproduce reports and document decisions.
Contributors may propose changes and participate in design discussions.

## How decisions are made

Open a focused issue with motivation, alternatives and a small example.
For language, ABI, canonical encoding or proof changes include a migration
plan, compatibility analysis and executable examples. Maintainers record
the decision and rationale on the issue. If there is a dispute, summarize
the remaining disagreement and request review by the project steward. A reviewer
with a conflict of interest should disclose it and defer the decision.

## Merging and releases

A maintainer independent of the author reviews each change. Check
contribution rights, tests and documentation before merging. Changes
to proof rules, ownership, native execution or public interfaces require
a second independent review. The steward approves the exact release tree
after a clean audit and records its revision, license, checksums and
known limits. Security reports follow [SECURITY.md](SECURITY.md).

Public releases use [Apache-2.0](LICENSE). The [CLA](CLA.md) permits
separate licensing of covered contributions. Prior public grants stay
in force. The [trademark policy](TRADEMARKS.md) governs branding.
