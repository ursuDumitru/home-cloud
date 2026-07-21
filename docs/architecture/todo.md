# Incremental TODO

Each milestone must produce a small result that can be demonstrated and tested
without requiring later milestones.

## Feature delivery rules

- Each feature must produce one behavior that can be run, demonstrated, and
  tested independently.
- Define only the contracts and ports required by the current feature.
- Keep application rules independent of Axum, SQLx, the filesystem, Flutter, and
  external media tools.
- Connect concrete implementations in a composition root rather than inside use
  cases.
- Give replaceable adapters shared contract tests where practical.
- A feature is complete only when its acceptance test is automated or documented.

## 2. PostgreSQL foundation

- Run PostgreSQL as a replaceable infrastructure dependency.
- Add connection management, migrations, and a dependency-aware readiness check.
- Keep liveness independent from database availability.

Deliverable: a clean database can be created through migrations, and the backend
reports ready only when PostgreSQL is reachable.

## 3. User creation

- Define the user model and the smallest user-repository port.
- Add password hashing behind a port.
- Implement the create-user use case and PostgreSQL adapter.
- Expose user creation through a local administration command, not public signup.

Deliverable: an administrator can create either of the two users, while duplicate
or invalid users are rejected and passwords are never stored directly.

## 4. Login and sessions

- Define the first versioned phone-to-backend request and response contracts.
- Authenticate credentials and issue revocable sessions.
- Refresh and revoke sessions without exposing authentication internals to the
  HTTP layer.

Deliverable: a test client can log in, call a protected endpoint, refresh its
session, and observe rejection after revocation.

## 5. Device registration

- Associate authenticated phones with users.
- Give each device an identity and independently revocable access.
- Keep each user's devices and data isolated.

Deliverable: two phones can be registered, listed, and revoked independently,
and cross-user access tests fail.

## 6. Storage port and local adapter

- Define opaque storage keys and the minimum object-storage port.
- Implement an in-memory adapter for fast tests.
- Implement the local-filesystem adapter for arbitrary byte streams.
- Run the same behavioral contract tests against both adapters.

Deliverable: swapping adapter construction does not change the storage use case,
and stored bytes round-trip without escaping the configured root.

## 7. Asset metadata

- Define a logical media asset, its owner, checksums, storage keys, and essential
  metadata.
- Persist assets through a repository port and PostgreSQL adapter.
- Represent multi-part phone media without coupling it to physical paths.

Deliverable: metadata for one logical image or video asset can be saved and read
without storing media bytes in PostgreSQL.

## 8. Media existence check

- Let an authenticated phone ask whether one local media item is already backed
  up.
- Make the result user- and device-aware.
- Prevent information about another user's library from leaking through duplicate
  checks.

Deliverable: a command-line client receives a stable `missing` or `backed_up`
result for one phone media identifier.

## 9. Basic image upload

- Create an idempotent upload session.
- Stream one complete image into staging storage.
- Verify its size and checksum before promoting it to immutable storage.
- Commit the asset metadata only through the upload use case.

Deliverable: a command-line client uploads one image, retries safely, and reads
back identical bytes and metadata.

## 10. Resumable large-file upload

- Record accepted upload progress durably.
- Resume from a verified offset after network or process interruption.
- Complete large videos without buffering them entirely in memory.

Deliverable: an interrupted multi-gigabyte test upload resumes and creates only
one immutable asset.

## 11. Durable processing jobs

- Define a job-queue port and a PostgreSQL implementation.
- Claim, retry, fail, and recover jobs safely.
- Keep API acceptance of a durable original independent from derived processing.

Deliverable: stopping a worker during processing does not lose the job or make the
original unavailable.

## 12. Media metadata and thumbnails

- Add media-tool adapters for metadata extraction and thumbnail generation.
- Store derived objects separately from immutable originals.
- Record processing results and failures without coupling use cases to a tool.

Deliverable: the worker processes one supported image and one supported video,
and a failed tool invocation can be retried.

## 13. Flutter client skeleton

- Create the shared iOS and Android Flutter application.
- Configure a server connection without embedding private infrastructure values.
- Show backend availability and basic application errors.

Deliverable: the same application build connects to the backend from one Android
phone and one iPhone.

## 14. Mobile authentication

- Add login, secure local session storage, refresh, logout, and revoked-session
  handling.
- Register the phone after authentication.

Deliverable: both mobile platforms can restore a valid session after restart and
return to login after revocation.

## 15. Phone media discovery and local queue

- Request platform media-library permission.
- Discover photos and videos incrementally.
- Keep a durable device-side queue with pending, uploading, completed, and failed
  states.

Deliverable: restarting the phone app does not lose which media still needs to be
checked or uploaded.

## 16. Foreground phone backup

- Connect media discovery, existence checks, uploads, retries, and visible status.
- Preserve originals and never translate phone deletion into cloud deletion.

Deliverable: each phone can back up new photos and videos while the app is open,
without creating duplicates after retries or restarts.

## 17. Android background backup

- Schedule durable work through the Android platform adapter.
- Respect configured network, battery, and charging constraints.
- Recover correctly after app or device restart.

Deliverable: Android uploads queued media under the selected constraints without
requiring the Flutter UI to remain open.

## 18. iOS background backup

- Transfer files through the iOS background-session adapter.
- Reconcile system-managed completion events with the Flutter queue.
- Verify suspension, termination, network loss, and relaunch behavior.

Deliverable: iOS uploads queued media using supported background behavior and
reports the final state after the app resumes.

## 19. Mobile library access

- List backed-up media as a timeline.
- Retrieve thumbnails, metadata, originals, and supported video streams.
- Add albums and basic search only after the core timeline is stable.

Deliverable: an authenticated user can browse and retrieve only their own backed-
up library from the phone app.

## 20. Reliability, recovery, and storage migration

- Add integrity verification, storage-capacity handling, and operational metrics.
- Document and test PostgreSQL backup and restore.
- Prove that the storage port can use a second filesystem or future NAS adapter.
- Add a real backup policy when independent hardware becomes available.

Deliverable: metadata can be restored, media integrity can be checked, and moving
objects to replacement storage does not require changing application use cases.

## 21. Release readiness

- Run end-to-end, authorization, interruption, upgrade, and recovery tests.
- Review dependency, secret, logging, and public-repository security.
- Document installation, configuration, upgrades, limitations, and recovery.

Deliverable: a fresh private server and two phones can install, operate, upgrade,
and recover the documented Home Cloud release.
