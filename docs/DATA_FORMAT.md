# Orbit data format (schema v7)

Status. Reflects the current implementation in `app/lib/`. Changes to existing formats or schema tables need a migration and a test vector so existing vaults stay readable.

## Keys

- Master key. 32 random bytes generated on device.
- Recovery phrase. The master key encoded as 24 BIP39 words. Restore encodes the phrase back to the same 32 bytes.
- Derived keys. HKDF-SHA256 with zero salt, info = UTF-8 label, 32-byte output (`deriveOrbitKey`):
  - `metadata` — encrypted operation log messages and part caption envelopes.
  - `snapshot` — encrypted compacted vault snapshots.
  - `filewrap` — wraps per-file and per-bundle 32-byte content keys.
  - `dedup` — keyed HMAC-SHA256 content deduplication hash.
  - `vaultid` — first 16 bytes, lowercase hex (128-bit deterministic vault ID).
  - `thumb` — encrypted on-device thumbnail cache.
  - `database` — raw 32-byte SQLCipher key (64 lowercase hex characters).

## Identifiers

- Vault / Orbit ID. 128-bit value derived from the master key with HKDF-SHA256 label `vaultid`, first 16 bytes, lowercase hex. A new device with only the phrase can address the metadata channel. It is never random for a given phrase.
- Node ID. Random 128-bit value per file or folder.
- Version ID. Random 128-bit value (or `version-<uploadId>` / `bundle-<uploadId>` tokens, `[A-Za-z0-9_-]`, max 64 chars) per file content version.
- Upload ID. Random 128-bit value per upload attempt series. It makes resume idempotent.
- Device ID. Random 128-bit hex value generated per `deviceClockProvider` instance (currently in-memory per app session/provider lifetime rather than persisted across restarts; see `app/lib/main.dart`).

## Content blocks

- Plaintext block size. Stored per file version (`block_size`). App import default (`importBlockSize`) is **256 KiB** (`256 * 1024`).
- Block ciphertext. 24-byte nonce || XChaCha20-Poly1305 ciphertext || 16-byte tag (`cipherBlockOverhead = 40`).
- Nonce derivation. First 24 bytes of `HMAC-SHA256(fileKey, 'orbit-block-nonce-v1' || blockIndex u64 BE)`.
- Associated data. Format version byte (`0x01`), block index as unsigned 64-bit big endian, total blocks as unsigned 64-bit big endian, final flag byte (`0x01`/`0x00`), plaintext length as unsigned 32-bit big endian.
- Empty files. Stored as one sole final empty block (`totalBlocks == 1`). Non-final empty blocks are rejected.
- Parts. A part is a contiguous range of whole blocks (`part_block_count`, stored per file version) uploaded as one Telegram message. New imports use **4 MiB** parts (`importPartBlockCount = 16` blocks at 256 KiB). Reads honor each version's stored `block_size` and `part_block_count` plus each caption's `PartHeader`, so **32 MiB** parts written by 0.33.2 (`128` blocks) remain readable and streamable.

## Bundles

- A bundle holds many small files back to back in one encrypted block stream.
- New queues pack small files (`< 64 KiB`) into up to **16 MiB** encrypted bundle blobs (`bundleThresholdBytes` and `bundleMaxBytes`). Larger bundles written by 0.33.2 (up to 32 MiB) remain readable.
- `bundles` and `bundle_entries` record each bundle's stream geometry and each member version's `(bundle_id, bundle_offset, length)`.
- Reading one file decrypts only the bundle blocks overlapping its entry range (`decryptBundleRange`).

## Message envelope (`PartHeader`)

Each part message carries an encrypted header in its caption prefixed with `o1:` (`partHeaderMarker`).

- Envelope fields (`formatVersion = 1`). `formatVersion`, `vaultId` (32 hex), `uploadId` (32 hex), `fileId` (32 hex), `versionId` (bounded `[A-Za-z0-9_-]`, max 64 chars), `partNumber` (1-based), `partCount`, `blockSize`, `partSize` (ciphertext byte length), `blockCount` (whole blocks in this part).
- The header is encrypted with the `metadata` key and encoded to fit the current Telegram caption limit read at runtime. It contains no file or folder names.
- A channel scan that decrypts these headers rebuilds the file to parts mapping even with no local database.

## Pending local uploads

- While a staged upload has not finished, its local node version points at a placeholder part with `chat_id = 'pending_upload'` and `remote_file_id = 'local-staged:<jobId>'`.
- The ciphertext lives in the app support staging directory (`orbit/<vaultId>/staging/<jobId>.enc`; plaintext staging copies end in `.pending`). Pending-only nodes and versions are left out of snapshots, and restore drops any pending snapshot rows defensively.
- 0.33.2 could leave a pending local node behind when an upload was interrupted. These are readable and streamable from staging, resume through the queue, or are cleaned up when the job is cancelled or its source is missing.

## Metadata channel

- Append-only encrypted operation log. New writes may batch multiple operations in a single `"t":"ops"` envelope; single `"t":"op"` messages remain readable.
- Operations. `create_folder`, `put_version`, `rename`, `move`, `delete_tombstone`, `restore`, `purge`.
- Each operation carries a hybrid logical clock stamp: physical milliseconds, logical counter, and `device_id` as the tiebreak.
- Periodic compacted snapshots. Snapshots hold full node, version, bundle, bundle-entry, and applied op-id state. New snapshots compress with gzip as single-part `OZ\x01\x00` or multi-chunk `OZ\x02\x00` payloads (encrypted per chunk); legacy uncompressed plain-JSON snapshots remain readable on restore.
- Restore. Load the latest snapshot (reassembling chunks if `OZ\x02\x00`), seed the reducer, then replay later operations in clock order.
- Conflicts. Last write wins per field, decided by the hybrid clock.

## Local index

SQLCipher through Drift in WAL mode at **schema version 7**. The database is a cache; Telegram holds the durable copy for Telegram-backed vaults.

Schema history: v2 added `parity_sets` and `parity_shards`; v4 added `nodes.ext`, tie-break composite indexes, and partial indexes; v5 added `node_ocr` and `node_tags`; v6 added `favorites`, `hidden_nodes`, `recent_searches`, and `playback_positions`; v7 added nullable `nodes.category`, `jobs.priority`, and `jobs.staging` (auto-populated on writes and backfilled on upgrade) plus category, job-claim, dedup, remote-file-id, and bundle-entry indexes so vaults created by 0.33.2 open in place.

Tables:
- `nodes`: `id`, `parent_id`, `name`, `kind`, `created_physical`, `created_counter`, `created_device`, `updated_physical`, `updated_counter`, `updated_device`, `deleted_physical`, `deleted_counter`, `deleted_device`, `ext`, `category` (nullable; `-1` folders, `0..4` file categories).
- `file_versions`: `id`, `node_id`, `size`, `block_size`, `part_block_count`, `total_blocks`, `wrapped_file_key` (72 bytes: 24-byte nonce || 32-byte key || 16-byte tag), `dedup_hash`, `created_physical`, `created_counter`, `created_device`.
- `parts`: `id`, `version_id`, `part_number`, `chat_id`, `message_id`, `remote_file_id`, `remote_unique_id`, `offset`, `size`, `block_count`, `bundle_id` (nullable). The local TDLib int32 file id is never the durable reference.
- `bundles`: `id`, `size`, `block_size`, `total_blocks`.
- `bundle_entries`: `version_id`, `bundle_id`, `bundle_offset`, `length`.
- `ops`: `id`, `physical`, `counter`, `device_id`, `kind`, `payload`, `applied_at`.
- `jobs`: `id`, `kind`, `state`, `payload`, `attempts`, `next_run_at`, `created_at`, `updated_at`, `priority` (nullable), `staging` (nullable; `1` while staging, `0` ready).
- `cache_blocks`: `part_id`, `block_index`, `file_path`, `size`, `last_accessed_at`.
- `settings`: `key`, `value`.
- `parity_sets`: `version_id`, `k`, `parity_count`, `shard_size`, `total_size`.
- `parity_shards`: `version_id`, `shard_index`, `path`.
- `node_ocr`: `node_id`, `version_id` (nullable), `text`, `updated_at`.
- `node_tags`: `node_id`, `tag`, `source`, `created_at`.
- `favorites`: `node_id`, `created_at`.
- `hidden_nodes`: `node_id`.
- `recent_searches`: `query`, `used_at`.
- `playback_positions`: `node_id`, `position_ms`, `updated_at`.

Virtual table and indexes:
- `nodes_fts` (FTS5 over `nodes.name`, synced by `nodes_ai`, `nodes_ad`, `nodes_au` triggers).
- Indexes: `nodes_parent_id`, `nodes_name`, `nodes_parent_kind_name`, `nodes_kind_updated`, `nodes_live_kind_ext` (partial where `deleted_physical IS NULL`), `nodes_trashed` (partial where `deleted_physical IS NOT NULL`), `nodes_live_kind_ext_updated`, `file_versions_node_created`, `file_versions_node_created_size`, `nodes_live_kind_cat_updated`, `nodes_live_kind_updated`, `nodes_deleted_physical`, `jobs_claim_order`, `file_versions_dedup_hash`, `parts_version_number`, `parts_remote_file_id`, `bundle_entries_bundle_id`, `node_tags_tag`.

## On-device caches and local gateway

- Encrypted thumbnails are stored outside SQLCipher under `cache/thumbs/<id>.thumb` in current writes. Reads also accept the 0.33.2 sharded layout `cache/thumbs/<id[0..2]>/<id>.thumb`, and cleanup removes both.
- Local gateway persistence uses an append-only WAL (`gateway/index.wal`) compacted into `gateway/index.json` every 500 writes, with crash-truncated tail recovery.

## Streaming

A loopback HTTP server on 127.0.0.1 with a random port and a per-session token serves Range requests.

- Byte range maps to block range.
- Only needed blocks download by part offset and length through the gateway.
- TDLib downloadFile supports offset and limit, but docs guarantee only one contiguous downloaded prefix from the download offset. Each range read downloads its own range and verifies decrypted bytes before serving.
- Ciphertext blocks may cache on disk. Plaintext never caches.
