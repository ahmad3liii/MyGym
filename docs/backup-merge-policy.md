# LIFTRIQ Backup, Restore, and Merge Policy

## Product decisions
- Exactly one local profile per installation.
- Backup can be restored in either **Replace** or **Merge** mode.
- Ask for confirmation before every restore operation.
- Backup includes structured records and referenced images/videos/files.
- No artificial media quota is imposed by LIFTRIQ; actual capacity is limited by free device storage and operating-system constraints. Compress media on import where suitable, retain quality settings, and expose storage usage.

## Identity and duplicate handling
All mergeable records have UUIDs. Filenames and human-readable labels are never used as identity.

| Situation | Action |
|---|---|
| UUID exists only in current data | Keep current record |
| UUID exists only in imported data | Insert imported record |
| UUID exists in both and canonical content matches | Keep one; count as duplicate skipped |
| UUID exists in both and content differs | Keep the record with newer `updatedAt` (UTC) |
| Same UUID and same `updatedAt`, different content | Use newer backup manifest export time as deterministic tie-breaker; report conflict |
| Imported or current record is a tombstone | Apply deletion against an older live record |

If two conflicting records have identical entity timestamp and identical backup export timestamp, preserve a conflict item in the import report and do not silently discard either version. The UI can request a user decision in a later refinement; initial implementation must remain deterministic and loss-averse.

## Soft deletion
A hard delete would allow a stale backup to reintroduce a deleted record. Therefore, mergeable deletions are represented by `deletedAt` tombstones. Tombstone retention rules must be documented before any future cleanup job is introduced.

## Atomicity and recovery
1. Select the backup and request its password if encrypted.
2. Inspect archive safely; validate format/schema versions, manifest, hashes, record counts, and media paths.
3. Decompress into a temporary staging location; reject path traversal and unsafe entries.
4. Create and verify a recovery snapshot of current database and media references.
5. Run merge/replace using a transaction or staged swap with rollback handling.
6. Verify referential integrity and media references.
7. Commit and show a detailed summary.
8. On any failure, restore the previous consistent state and show actionable error information.

## Media strategy
- Store media files under app-managed documents/support directories, not inside SQLite BLOB columns.
- Store UUID, relative path, MIME type, media kind, creation time, original dimensions/duration, compressed dimensions/bitrate, file size, and content hash in metadata.
- Use content hashes to verify copied media and avoid duplicate binary payloads where safe.
- Create thumbnails for large images/videos where appropriate.
- Never delete the only copy of a media asset until the new archive/database state has been verified.

## Security
- Use a vetted authenticated-encryption implementation and a secure password key-derivation function; do not implement cryptography manually.
- Do not log passwords, derived keys, or backup contents.
- Warn users that forgetting the backup password may make an encrypted backup unrecoverable.
