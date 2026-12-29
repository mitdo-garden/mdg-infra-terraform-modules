#!/usr/bin/env bash
# Creates the secrets that do not exist yet where the values are kept, with a placeholder. Never changes an existing one.
# Then waits until none of them has the placeholder any more. Never prints a value.
# Input: ROLE_ARN SOURCE_REGION SECRETS_PATH SECRETS (names) PLACEHOLDER WAIT_MINUTES, and AWS credentials that may assume ROLE_ARN.
set -euo pipefail

credentials="$(aws sts assume-role --region "$SOURCE_REGION" --role-arn "$ROLE_ARN" --role-session-name create-secrets \
  --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)"
read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<<"$credentials"
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
unset AWS_PROFILE

for name in $SECRETS; do
  if error="$(aws ssm put-parameter --region "$SOURCE_REGION" --type SecureString \
    --name "$SECRETS_PATH/$name" --value "$PLACEHOLDER" 2>&1 >/dev/null)"; then
    echo "Created $SECRETS_PATH/$name without a value"
  elif [[ "$error" != *ParameterAlreadyExists* ]]; then
    echo "$error" >&2
    exit 1
  fi
done

account="$(cut -d: -f5 <<<"$ROLE_ARN")"
deadline=$((SECONDS + WAIT_MINUTES * 60))
shown=""

while true; do
  missing=""
  for name in $SECRETS; do
    # the AWS CLI compares the value itself and returns only true or false
    empty="$(aws ssm get-parameter --region "$SOURCE_REGION" --name "$SECRETS_PATH/$name" --with-decryption \
      --query "Parameter.Value == '$PLACEHOLDER'" --output text)"
    [ "$empty" = False ] || missing+=" $name"
  done
  [ -n "$missing" ] || { echo "All secrets in $SECRETS_PATH have a value."; exit 0; }

  if [ "$missing" != "$shown" ]; then
    echo "WAITING FOR SECRETS (up to $WAIT_MINUTES minutes). In account $account, edit each one and enter its value:"
    echo "https://$SOURCE_REGION.console.aws.amazon.com/systems-manager/parameters?region=$SOURCE_REGION"
    for name in $missing; do echo "  $SECRETS_PATH/$name"; done
    shown="$missing"
  fi
  if [ "$SECONDS" -ge "$deadline" ]; then
    echo "Timed out. Enter the values, then choose \"Re-run failed jobs\" in GitHub."
    exit 1
  fi
  sleep "${POLL_SECONDS:-10}"
done
