#!/usr/bin/env bash
# Reference only. SSM runs on a preconfigured EC2 instance with a pull-only role.
set -euo pipefail
cd /opt/lab02
[[ $2 =~ ^[0-9]{12}\.dkr\.ecr\.[a-z0-9-]+\.amazonaws\.com$ ]]
[[ $3 == "$2/lab02-api@"* && $4 == "$2/lab02-web@"* ]]
export DB_PASSWORD
DB_PASSWORD=$(cat /etc/lab02/db-password)
aws ecr get-login-password --region "$1" | docker login --username AWS --password-stdin "$2"
trap 'docker logout "$2" >/dev/null' EXIT
bash deploy.sh "$3" "$4"
