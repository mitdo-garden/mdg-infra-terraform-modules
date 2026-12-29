#!/usr/bin/env bash
# Waits until every secret in SECRETS (name:version:number ...) has a newer version than that one.
# With number 1 any value will do, except the placeholder. Never prints a value.
# Input: SECRETS_PATH SECRETS WAIT_MINUTES AWS_REGION, and AWS credentials.
set -euo pipefail

region="${AWS_REGION:-${AWS_DEFAULT_REGION:?}}"
deadline=$((SECONDS + WAIT_MINUTES * 60))
shown=""

while true; do
  versions="$(aws ssm get-parameters-by-path --region "$region" --path "$SECRETS_PATH" \
    --query 'Parameters[].[Name,Version]' --output text)"
  missing=""
  for secret in $SECRETS; do
    IFS=: read -r name asked_at number <<<"$secret"
    version="$(awk -v n="$SECRETS_PATH/$name" '$1 == n { print $2 }' <<<"$versions")"
    [ "${version:-0}" -gt "$asked_at" ] && continue
    # the AWS CLI compares the value itself and returns only true or false
    if [ "$number" = 1 ] && [ "$(aws ssm get-parameter --region "$region" --name "$SECRETS_PATH/$name" --with-decryption \
      --query "Parameter.Value != 'not-set'" --output text)" = True ]; then continue; fi
    missing+=" $name"
  done
  [ -n "$missing" ] || { echo "All secrets in $SECRETS_PATH have a value."; exit 0; }

  if [ "$missing" != "$shown" ]; then
    echo "WAITING FOR SECRETS (up to $WAIT_MINUTES minutes). Edit each one and paste its value:"
    echo "https://$region.console.aws.amazon.com/systems-manager/parameters?region=$region"
    for name in $missing; do echo "  $SECRETS_PATH/$name"; done
    shown="$missing"
  fi
  if [ "$SECONDS" -ge "$deadline" ]; then
    echo "Timed out. Paste the values, then choose \"Re-run failed jobs\" in GitHub."
    exit 1
  fi
  sleep "${POLL_SECONDS:-15}"
done
