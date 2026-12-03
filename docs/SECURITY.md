# GIT Security Practices

- Never commit live subscription URLs, HWIDs, API keys, passwords, private keys or proxy node credentials.
- Put live settings in `config/config.local.yaml`, which is gitignored.
- Use a non-empty control API secret and bind administrative services to loopback unless remote access is specifically secured.
- Back up original OpenWrt configurations before any installation.
- Pin downloaded artifacts to verified release versions and check hashes/signatures.
- Treat fetched provider content as untrusted input.
- Replace credentials already shared in public places or screenshots where feasible.
- Do not automatically publish a router management API to the internet.
