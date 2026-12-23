---
name: sec-ruby-rails
description: Ruby on Rails security guidance — XSS, CSRF/strong params, safe ActiveRecord queries, auth/authorization and IDOR, unsafe deserialization/dynamic dispatch, secrets, dependency auditing, and safe command execution. Use when writing or reviewing Ruby/Rails code.
---

# Ruby on Rails Security

Rails defaults are mostly safe. Look for code that opts out of them.

## Requests & Sessions
- Flag `skip_forgery_protection` / `skip_before_action :verify_authenticity_token` on cookie-authenticated endpoints
- Flag `params.permit!`, and permitting `role`, `admin`, or `user_id` from users who shouldn't set them
- Set `config.force_ssl = true` in production (HSTS and `secure` cookies)
- Call `reset_session` on login to prevent session fixation
- Never pass user input straight to `redirect_to`; use `redirect_to(url_from(params[:return_to]) || root_path)`, which rejects other hosts (Rails 7+)

## SQL
```ruby
# GOOD
User.where(email: params[:email])
User.where("created_at > ?", params[:since])

# BAD - SQL injection
User.where("email = '#{params[:email]}'")
User.order(Arel.sql(params[:sort]))
```
Allowlist user-supplied column names and sort directions. Raw strings in `joins`, `group`, `having`, and `find_by_sql` are injectable too.

## XSS
- Flag `raw`, `html_safe`, and `<%==` on anything user-influenced; use `sanitize` if HTML is required
- Never use user input as a template: `render inline: params[:x]` is remote code execution
- Enable a Content Security Policy

## Authentication & Authorization
```ruby
# GOOD - scoped to the owner
current_user.orders.find(params[:id])

# BAD - IDOR: any user can read any order
Order.find(params[:id])
```
- Use `has_secure_password` (needs the `bcrypt` gem) or Devise; never hand-roll hashing
- For role-based rules, use Pundit or CanCanCan, and check every action

## Unsafe Calls on User Input
- `constantize`, `send`, `public_send`: map input through an explicit allowlist
- `Marshal.load`, `YAML.unsafe_load`: use JSON or `YAML.safe_load`
- `Kernel#open`, `URI.open`: command execution and SSRF risk; use `File.open` on validated paths, or an HTTP client with allowlisted hosts

## Command Execution
```ruby
# GOOD - no shell, and the value can't be parsed as a separate option
system("kubectl", "get", "pods", "--namespace=#{namespace}", exception: true)

# BAD - shell injection
system("kubectl get pods #{namespace}")
```
The array form alone doesn't stop option injection: a bare argument starting with `-` is still read as a flag.

## Secrets
- Use Rails encrypted credentials or environment variables; never commit `config/master.key`
- Add tokens and PII to `config.filter_parameters`

## Checks
Run in CI (needs the `brakeman` and `bundler-audit` gems), and commit `Gemfile.lock`:
```sh
bundle exec brakeman
bundle exec bundle-audit check --update
```
