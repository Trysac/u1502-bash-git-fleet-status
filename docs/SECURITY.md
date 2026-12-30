# Security

- The script must not modify the repositories it inspects.
- No network access and no secrets are needed.
- Input paths are quoted everywhere; no `eval`.

## Gates

- **Semgrep CE** runs only the factory's rules in `.semgrep/factory-rules.yml` (every rule is ERROR). Registry
  rules are never used. `nosemgrep` comments are ignored, so a finding is fixed in the code.
- **OSV-Scanner** reads `osv-scanner.toml` and reports known vulnerabilities in the repository.
- Both are skipped locally when not installed and fail in CI (`FABRICA_CI=1`).

To report a vulnerability, see [SECURITY.md](../SECURITY.md).
