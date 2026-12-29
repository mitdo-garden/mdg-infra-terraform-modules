#!/usr/bin/env bash
# Creates the secrets that do not exist yet where the values are kept, with a placeholder. Never changes an existing one.
# Input: ROLE_ARN SOURCE_REGION SECRETS_PATH SECRETS (names) PLACEHOLDER, and AWS credentials that may assume ROLE_ARN.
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
