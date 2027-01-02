# Versioned database

Use the database operations in [db_versions.aug](../examples/foundation/db_versions.aug).
A snapshot preserves its committed view. Zero denotes an absent key.
For a multi-key update, start a transaction and supply each expected
version with db_put_if_version and commit. Transaction::get reads staged
values first. Dropping the transaction aborts it. db_cas performs the same
operation for one key. A version mismatch aborts the whole write set.
Disjoint writes may both commit. Applications that need serializable
cross-key invariants must include a common guard key in their write sets.

File writers coordinate through an exclusive advisory file lock and compare
the expected commit sequence while holding it. A new commit is one envelope
with a length, header CRC-32, ordered frames and a 32-byte BLAKE3 checksum.
The logical commit root and existing framing checks are verified on read.
Commit syncs the file and, on Unix, the containing directory. Durability
assumes a local filesystem that implements locks and fsync correctly. After
an I/O error, reopen to determine whether the write became durable. Do not
replace or rename a live WAL. Memory databases have process lifetime.

Upgraded readers accept committed version-one frames and mixed logs.
Read-only verification rejects incomplete tails without editing the file.
Writable recovery truncates an interrupted append to the last complete
commit. A checksum mismatch in a complete envelope returns a corruption
error and preserves the file for inspection. Each new transaction is
limited to 256 MiB. Older binaries cannot read the new envelope format.


## Native clients

The scalar record interface supports a named schema with one Int field, value.
Native AugLang clients can declare these functions using extern fn with the
corresponding effects. The example uses value matching; db_snapshot_length,
db_snapshot_byte and db_root_word also expose complete values and digests
through scalar calls. These externs run through the C11 native backend.

    auglang build examples/foundation/db_versions.aug --fn main -o sample
    ./sample

The example prints 6 after validating a stale CAS, an unchanged snapshot,
a multi-key update and a schema-bound integer.
