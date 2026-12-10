#!/bin/bash
set -euo pipefail

# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

if [ -z "${APIGEE_HOST:-}" ]; then
  echo "No APIGEE_HOST variable set" >&2
  exit 1
fi

if [ -z "${API_KEY:-}" ]; then
  echo "No API_KEY variable set" >&2
  exit 1
fi

BASE_URL="https://$APIGEE_HOST/v1/samples/llm-proxy-mode/v1/chat/completions"
TMP_BODY="$(mktemp)"
TMP_HDR="$(mktemp)"
trap 'rm -f "$TMP_BODY" "$TMP_HDR"' EXIT

RUN_SUFFIX="$(date +%s)"
USER_A="alice-$RUN_SUFFIX"
USER_B="bob-$RUN_SUFFIX"
USER_BURST="burst-$RUN_SUFFIX"

post_chat() {
  local key="$1"
  local user_id="$2"
  local prompt="$3"
  local payload
  payload=$(jq -n --arg prompt "$prompt" '{model:"gpt-4o-mini",messages:[{role:"user",content:$prompt}]}')
  local headers=(-H "Content-Type: application/json" -H "x-user-id: $user_id")
  if [ -n "$key" ]; then
    headers+=(-H "x-apikey: $key")
  fi
  local status
  status=$(curl -sS -D "$TMP_HDR" -o "$TMP_BODY" -w "%{http_code}" -X POST "$BASE_URL" "${headers[@]}" -d "$payload" 2>/dev/null || true)
  echo "${status:-000}"
}

echo "1. Verify missing API key returns 401 in OpenAI error format..."
STATUS=$(post_chat "" "$USER_A" "Hello")
if [ "$STATUS" != "401" ]; then
  echo "FAIL: Expected 401 without API key, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
jq -e '.error.type == "authentication_error" and .error.code == "invalid_api_key"' "$TMP_BODY" >/dev/null
echo "   PASS (HTTP 401 with OpenAI authentication_error envelope)"

echo "2. Verify short prompt succeeds (200) for $USER_A..."
STATUS=$(post_chat "$API_KEY" "$USER_A" "Hi")
if [ "$STATUS" != "200" ]; then
  echo "FAIL: Expected 200 for short prompt, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
jq -e '.choices[0].message.content' "$TMP_BODY" >/dev/null
echo "   PASS (HTTP 200)"

echo "3. Verify PromptTokenLimit blocks an oversized prompt (429 in OpenAI format)..."
LONG_PROMPT="Explain distributed consensus algorithms including Paxos Raft Byzantine fault tolerance state machine replication leader election log compaction snapshotting network partitions split brain mitigation linearizability serializability and quorum intersection in extensive mathematical detail across fifty distinct technical terms."
STATUS=$(post_chat "$API_KEY" "$USER_BURST" "$LONG_PROMPT")
if [ "$STATUS" != "429" ]; then
  echo "FAIL: Expected 429 from PromptTokenLimit, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
jq -e '.error.type == "rate_limit_error" and .error.code == "rate_limit_exceeded" and (.error.message | contains("Prompt token rate limit exceeded"))' "$TMP_BODY" >/dev/null
echo "   PASS (HTTP 429 with OpenAI rate_limit_error envelope from PromptTokenLimit)"

echo "4. Verify per-user LLMTokenQuota exhausts $USER_A (50 tokens/min, 30 tokens/call -> 429)..."
HIT_QUOTA=false
for i in 1 2 3; do
  STATUS=$(post_chat "$API_KEY" "$USER_A" "Ping")
  if [ "$STATUS" = "429" ]; then
    HIT_QUOTA=true
    break
  elif [ "$STATUS" != "200" ]; then
    echo "FAIL: Unexpected status $STATUS on call $i for $USER_A: $(cat "$TMP_BODY")" >&2
    exit 1
  fi
done
if [ "$HIT_QUOTA" != "true" ]; then
  echo "FAIL: Expected 429 per-user LLMTokenQuota violation for $USER_A." >&2
  exit 1
fi
jq -e '.error.type == "rate_limit_error" and .error.code == "rate_limit_exceeded" and (.error.message | contains("Per-user LLM token quota exceeded"))' "$TMP_BODY" >/dev/null
echo "   PASS (HTTP 429 with OpenAI rate_limit_error envelope from LLMTokenQuota)"

echo "5. Verify per-user quota isolation ($USER_B still receives 200)..."
STATUS=$(post_chat "$API_KEY" "$USER_B" "Hello from another user")
if [ "$STATUS" != "200" ]; then
  echo "FAIL: Expected 200 for $USER_B while $USER_A is throttled, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (HTTP 200 for $USER_B)"

echo "All llm-proxy-mode-and-prompt-limits tests passed."
