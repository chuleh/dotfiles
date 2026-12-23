---
name: sec-python
description: Python security guidance — input validation, unsafe deserialization/eval, safe subprocess and SQL usage, path traversal, SSRF/TLS, template injection, secrets, cryptography, and dependency pinning/scanning. Use when writing or reviewing Python code, requirements.txt, pyproject.toml, or scripts that run shell commands or touch databases.
---

# Python Security

## Input Validation
- Validate at trust boundaries (requests, files, queues, CLI args), e.g. with Pydantic; not on every internal call
- Never use `assert` for security checks: `python -O` strips it

## SQL
```python
# GOOD - parameterized
cursor.execute("SELECT * FROM users WHERE id = ?", (user_id,))

# BAD - SQL injection
cursor.execute(f"SELECT * FROM users WHERE id = {user_id}")
```
Placeholders depend on the driver: `?` for sqlite3, `%s` for psycopg. With `%s`, pass values as the second argument, never through the `%` operator. Allowlist user-supplied table and column names; they can't be parameterized.

## Command Execution
```python
# GOOD - no shell, and the value can't be parsed as a separate option
subprocess.run(["kubectl", "get", "pods", f"--namespace={namespace}"], check=True)

# BAD - shell injection
os.system(f"kubectl get pods {namespace}")
subprocess.run(f"kubectl get pods {namespace}", shell=True)
```
- An argument list alone doesn't stop option injection: a bare argument starting with `-` is still read as a flag
- If a shell is unavoidable, quote each value with `shlex.quote`

## Code Execution
- Never use `eval` or `exec` on untrusted input
- `pickle.loads` on untrusted data is remote code execution; use JSON
- Use `yaml.safe_load`, not `yaml.load` with an unsafe loader

## Files
```python
# GOOD - resolve first, then check containment
base = Path(base_dir).resolve()
path = (base / user_path).resolve()
if not path.is_relative_to(base):
    raise ValueError("path escapes base directory")
```
Extract untrusted tar archives with `tar.extractall(dest, filter="data")` on a fully patched Python; the filter has had bypass CVEs.

## Outbound HTTP
- Never set `verify=False`
- Always pass `timeout=` to `requests` calls; there is no default
- For user-supplied URLs, allowlist hosts and don't follow redirects blindly (SSRF)

## Web Apps
- Never use user input as a template (`render_template_string`); pass it as a variable
- Flag `Markup` and `|safe` on user-influenced values; plain Jinja2 needs `autoescape=True` for HTML
- Scope object lookups to the current user, not just by ID (IDOR)
- Never run with `debug=True` in production
- Don't return stack traces or internal errors to users

## Secrets & Cryptography
- Never hardcode credentials or log secrets and PII; use environment variables or a secret manager
- Generate tokens with `secrets`, not `random`; compare them with `hmac.compare_digest`
- Hash passwords with Argon2id (`argon2-cffi`); use PBKDF2 where FIPS requires it
- Use the `cryptography` library, not `pycrypto`; never implement your own crypto

## Dependencies & Checks
Pin transitive dependencies too: commit `uv.lock`, or use `pip-compile --generate-hashes`. Run in CI:
```sh
pip-audit -r requirements.txt
ruff check --select S .
```
With `uv.lock`, export it first and audit that file: `uv export --no-emit-project -o requirements-audit.txt`.
