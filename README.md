# GIT Core

**GIT** is an independent OpenWrt-oriented project built around the upstream [Mihomo](https://github.com/MetaCubeX/mihomo) proxy engine.

> Status: project scaffold only. This repository does **not** yet contain a forked or compiled Mihomo binary, an installer, or a functioning firmware image.

## Goals

- Support OpenWrt routers such as Cudy TR3000 and GL.iNet GL-MT3000, subject to architecture testing.
- Provide separate AI, YouTube, general, and torrent traffic policies.
- Validate outbound server availability and fail over when appropriate.
- Develop a Russian-language management dashboard with safe defaults.
- Avoid putting subscription URLs, access tokens, HWIDs or admin passwords into version control.

## Layout

- `config/config.example.yaml` — Mihomo configuration template with placeholder provider details.
- `docs/ROADMAP.md` — implementation stages and acceptance criteria.
- `docs/SECURITY.md` — safe credential handling.
- `.gitignore` — excludes local private configuration and build output.

## Local development

1. Install Git and a current Go toolchain appropriate to the upstream Mihomo release.
2. Clone the [official Mihomo repository](https://github.com/MetaCubeX/mihomo) separately for upstream source review.
3. Copy `config/config.example.yaml` to an ignored local file, replace the placeholders locally and validate it with your Mihomo build.
4. Never deploy an untested build to your primary router. Make a backup and test on a spare device first.

## Upstream attribution and licensing

Mihomo is an upstream third-party project, not original GIT code. When importing, modifying or distributing upstream components, retain their copyright notices and comply with the applicable upstream licenses, including source-code obligations for GPL-licensed components. Do not remove upstream attribution or claim authorship of the original project.
