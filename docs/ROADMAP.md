# GIT development roadmap

## Stage 1 — Repository foundation (current)
- [x] Establish a private GitHub repository
- [x] Add project description, secret-safe configuration template and roadmap
- [ ] Import or fork upstream Mihomo code with its license and full attribution

## Stage 2 — Core build and testing
- [ ] Pin a reviewed upstream Mihomo revision
- [ ] Set up repeatable builds for OpenWrt target architectures
- [ ] Run config validation and smoke tests
- [ ] Test rollback and upgrades on a spare OpenWrt router

## Stage 3 — Router integration
- [ ] Service management and lifecycle scripts
- [ ] Firewall, DNS and transparent interception integration
- [ ] Auto-start, safe recovery and logs
- [ ] Avoid breaking the router's management access

## Stage 4 — GIT dashboard
- [ ] Russian-language UI
- [ ] Provider management without exposing URLs or tokens
- [ ] AI / YouTube / General / Torrent status
- [ ] Update and backup workflows

## Stage 5 — Distribution
- [ ] Package signing and checksum verification
- [ ] License compliance and upstream attribution audit
- [ ] Release notes, tested hardware matrix and rollback instructions

Important: a successful health-check HTTP response does not prove that every destination is accessible. Fallback prioritizes available nodes according to the policy and may switch back when a preferred node recovers.
