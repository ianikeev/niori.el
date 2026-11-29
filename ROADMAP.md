# ROADMAP

Twelve evaluated work items in four phases. Every phase ends at a
gate: `make compile` silent, `make check` green, the offline boot
(NIORI_NO_NET=1 emacs -Q --batch -l niori-standalone.el
-f niori-standalone-run) exiting 0.

## Phase 0 - Hygiene (gate M0: toolchain trusted)
- [X] Restore the warning-free build
- [X] Ship this roadmap
- [X] Enable own text-scale bindings only when run in the standalone mode
- [X] Fix UI scaling bugs (modeline and header)

## Phase 1 - Data safety (gate M1: no silent data loss)
- [X numeric form fields before coercion
- [X] Make letter buffers safe from erasure
- [ ] Unique filenames for repeated exports
- [ ]  Bound the FHIR client with a timeout
       
## Phase 2 - Capability (gate M2: differentiators visible)
- [ ] A fifth clinical module: body measurements
- [ ] Revision history browser
- [ ] Vendor dependencies for air-gapped machines

## Phase 3 - Release (gate M3: v0.2.0 submitted)
- [ ] FHIR import, closing the loop
- [ ] First package release 0.2.0

## Deferred and rejected
- P1.1 WAL journal mode -- rejected by design: the data directory is
meant to be synced, and a live -wal sidecar on a Syncthing or
network folder is a corruption source, not a performance win.
Reconsider only with a measured need on a single-machine workload.
- pdf-tools -- deferred drop-in upgrade (MELPA-only dependency).
- EmacSQL, exc.el -- rejected; see ARCHITECTURE.md.
  
When an item completes, mark it [x] and keep this file a statement
about the future.
