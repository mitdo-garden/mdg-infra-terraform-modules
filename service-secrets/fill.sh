#!/usr/bin/env bash
# Adds the names that the secret does not have yet, with a placeholder. Never changes a value that is there.
# Then waits until no name has the placeholder any more. Never prints a value.
# Input: ROLE_ARN SOURCE_REGION SECRET_NAME SECRETS (names) WAIT_MINUTES, and AWS credentials that may assume ROLE_ARN.
set -euo pipefail

credentials="$(aws sts assume-role --region "$SOURCE_REGION" --role-arn "$ROLE_ARN" --role-session-name fill-secrets \
  --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)"
read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<<"$credentials"
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
unset AWS_PROFILE

account="$(cut -d: -f5 <<<"$ROLE_ARN")"
errors="$(mktemp)"
trap 'rm -f "$errors"' EXIT

read_values() {
  if values="$(aws secretsmanager get-secret-value --region "$SOURCE_REGION" --secret-id "$SECRET_NAME" \
    --query SecretString --output text 2>"$errors")"; then return; fi
  grep -q ResourceNotFoundException "$errors" || { cat "$errors" >&2; exit 1; }
  values='{}' # a new secret has no value yet
}

read_values
jq -e 'type == "object"' >/dev/null 2>&1 <<<"$values" ||
  { echo "$SECRET_NAME is not a list of names and values (JSON). Correct it in Secrets Manager first."; exit 1; }

filled="$(jq -c --arg names "$SECRETS" '($names | split(" ") | map({(.): "not-set"}) | add) + .' <<<"$values")"
if ! jq -e --argjson new "$filled" '. == $new' >/dev/null <<<"$values"; then
  printf '%s' "$filled" | aws secretsmanager put-secret-value --region "$SOURCE_REGION" --secret-id "$SECRET_NAME" \
    --secret-string file:///dev/stdin >/dev/null
  echo "Added the missing names to $SECRET_NAME"
fi

deadline=$((SECONDS + WAIT_MINUTES * 60))
shown=""
while true; do
  read_values
  missing="$(jq -r --arg names "$SECRETS" \
    '. as $v | $names | split(" ")[] | select(($v[.] // "") as $x | $x == "" or $x == "not-set")' <<<"$values" 2>/dev/null)" ||
    missing="(the value is not valid JSON any more)"
  [ -n "$missing" ] || { echo "$SECRET_NAME has all its values."; exit 0; }

  if [ "$missing" != "$shown" ]; then
    echo "WAITING FOR SECRETS (up to $WAIT_MINUTES minutes). In account $account, open $SECRET_NAME, choose \"Retrieve secret value\" and Edit:"
    echo "https://$SOURCE_REGION.console.aws.amazon.com/secretsmanager/secret?name=$SECRET_NAME&region=$SOURCE_REGION"
    while read -r line; do echo "  $line"; done <<<"$missing"
    shown="$missing"
  fi
  if [ "$SECONDS" -ge "$deadline" ]; then
    echo "Timed out. Enter the values, then choose \"Re-run failed jobs\" in GitHub."
    exit 1
  fi
  sleep "${POLL_SECONDS:-10}"
done
