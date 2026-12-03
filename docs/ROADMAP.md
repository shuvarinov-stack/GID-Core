# GIT development roadmap

## Stage 1 — Repository foundation
- [x] Establish a private GitHub repository
- [x] Add project description, secret-safe configuration template and roadmap
- [ ] Import or fork upstream Mihomo code with its license and full attribution

## Stage 2 — Core build and testing
- [x] Pin upstream Mihomo v1.19.34 and verify tag commit in CI
- [x] Successful ARM64/AMD64 build (CI run 47011194166)
- [ ] Verify new config and API smoke tests in CI (added, results pending)
- [ ] Test rollback and upgrades on a spare OpenWrt router

## Stage 3 — Router integration
- [x] Standalone test service and installer scripts added; physical router verification pending
- [ ] Firewall, DNS and transparent interception integration
- [ ] Auto-start, safe recovery and logs
- [ ] Avoid breaking the router's management access

## Stage 4 — GIT dashboard
- [x] Russian-language UI prototype added
- [ ] Provider management without exposing URLs or tokens
- [x] Group status, test and automatic-selection reset implemented in UI; integration verification pending
- [ ] Update and backup workflows

## Stage 5 — Distribution
- [ ] Package signing and checksum verification
- [ ] License compliance and upstream attribution audit
- [ ] Release notes, tested hardware matrix and rollback instructions

Important: a successful health-check HTTP response does not prove that every destination is accessible. Fallback prioritizes available nodes according to the policy and may switch back when a preferred node recovers.

## Fallback behavior identified in upstream v1.19.34

Manual selection is reflected in the `fixed` field. The `DELETE /proxies/{name}` endpoint clears it for applicable automatic groups. Group delay testing also clears fixation for selectable non-Selector groups. If all checks fail, upstream Fallback.findAliveProxy returns the first proxy; empty-fallback only applies to an empty group. GIT currently preserves this core behavior. A separately reviewed core change and targeted tests are needed before promising fail-closed behavior when every server is unhealthy.
