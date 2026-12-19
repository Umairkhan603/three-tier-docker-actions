# Stockroom · three-tier delivery lab

A read-only inventory app demonstrating how to test an immutable release, replace the API without losing a newly inserted record, and roll the API back. The running workflow uses a temporary registry on a GitHub-hosted Ubuntu runner. It makes no AWS calls.

```mermaid
flowchart LR
  Client -->|localhost 8080| NGINX
  NGINX -->|edge network, port 3000| Express
  Express -->|internal storage network| PostgreSQL
  PostgreSQL --> Volume[(data)]
```

## Try it locally

Use Docker with Linux containers, Compose v2 with --wait support, Node 22 and Bash. Run from the repository root in a fresh directory with port 8080 free. Keep the generated password in the same shell for the life of the disposable database.

```bash
(cd api && npm ci --ignore-scripts && npm run lint && npm test)
export DB_PASSWORD="$(openssl rand -hex 20)"
docker build -t lab02-api:local ./api
docker build -t lab02-web:local ./web
docker compose config -q
docker compose up -d --wait
curl -fsS http://127.0.0.1:8080/health
curl -fsS http://127.0.0.1:8080/api/items
```

Open http://127.0.0.1:8080/ and click Refresh. Expect Monitor, Keyboard and USB hub on a fresh volume. Only the loopback web port is published. The API checks database connectivity using SELECT 1. The inventory request separately tests the schema and data.

## Release checks

Pull requests run syntax and HTTP tests with a stub database. Trusted main runs also build web and API images tagged with the commit SHA, push them into a runner-local registry and deploy by digest. **verify.sh is for a fresh, disposable runner only**. It removes the lab volume and registry on exit. Use Actions → Inventory CI → Run workflow with fail_test disabled to repeat. Enabling fail_test deliberately blocks the release job.

The baseline is a separate image revision labelled baseline with the same application code. The release script records the last two healthy image pairs in ignored files. It attempts recovery on failure. On the same prepared host, `bash deploy.sh rollback` switches back to the previous pair. This does not revert database migrations. Serialize releases and keep both digests available.

## EC2 design only

The disabled [workflow example](reference/ec2.yml.example) is outside the Actions directory. Its cloud job is also guarded by false. No AWS account is needed. The design assumes two private ECR repositories with immutable tags, a protected main-only environment with required reviewers, an OIDC role scoped to the environment, repositories and SSM target, and a managed Ubuntu host with Docker Compose, jq, AWS CLI, SSM agent and pull-only ECR access. Place the reviewed compose.yaml, db directory, deploy.sh and reference/host.sh in /opt/lab02 on that host, with a root-only password file at /etc/lab02/db-password. Keep public inbound access closed. Access loopback via an approved SSM tunnel. The example uses an existing host, not a provisioning script. Cloud resources can cost money and are excluded from this lab.

## Troubleshooting and cleanup

- 502 after replacement → inspect `docker compose logs --tail=20 web api` and allow Docker DNS to refresh.
- 503 → check `docker compose ps`, database credentials and the initialized volume. Changing a password variable does not reset an existing database.
- Wrong version → compare the running container's Config.Image with the digest pair in .release.current.
- `docker compose down` retains data. Only for a disposable lab, `docker compose down -v` removes its data too. Never commit passwords or resolved Compose output.

## Evidence · 79fd28e

[Successful rehearsal](https://github.com/Umairkhan603/three-tier-docker-actions/actions/runs/50508926573) verified health, the Monitor row and a fresh persistence marker after API recreation and rollback. [Intentional negative control](https://github.com/Umairkhan603/three-tier-docker-actions/actions/runs/50508921177) failed the test and skipped release as designed.

| Image | SHA-256 digest |
| --- | --- |
| API baseline and rollback | `5ce180d1c4dd20c77fce6d3f03516ac3488d689a7170d9f4b1e9d6726b719da7` |
| API candidate | `ac0b622d0b55eb1f9e7131f9a7cd32bac089947711d319d7de3dd69668836afe` |
| Web | `af1aa19314d79dbb681580084127d69d1f55c1522a65d0c8c5e4b17a67a0d1fa` |
