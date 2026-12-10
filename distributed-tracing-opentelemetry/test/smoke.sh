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

for var in PROJECT APIGEE_ENV APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "Required environment variable not set: $var" >&2
    exit 1
  fi
done

for cmd in curl jq od tr; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

if [ -z "${APIKEY:-}" ]; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if command -v apigeecli >/dev/null 2>&1; then
    APIKEY=$(apigeecli apps get -n "distributed-tracing-app" -o "$PROJECT" -t "$TOKEN" --disable-check 2>/dev/null | jq -r 'if type == "array" then first(.[0].credentials[]?.consumerKey) // empty else empty end')
  fi
fi

if [ -z "${APIKEY:-}" ]; then
  echo "Required environment variable not set: APIKEY" >&2
  exit 1
fi

PROXY_NAME="distributed-tracing-opentelemetry"
BASE_URL="https://${APIGEE_HOST%/}/v1/samples/${PROXY_NAME}"
APIGEE_ENV_URL="https://apigee.googleapis.com/v1/organizations/$PROJECT/environments/$APIGEE_ENV"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running distributed-tracing-opentelemetry tests against $BASE_URL"

# 1. Verify environment traceConfig uses OPEN_TELEMETRY_CLOUD_TRACE + OTLP + OTEL semantics.
TRACE_CFG="$TMP_DIR/trace-config.json"
STATUS=$(curl -sS -o "$TRACE_CFG" -w "%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "${APIGEE_ENV_URL}/traceConfig" 2>"$TMP_DIR/err" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "200" ]; then
  echo "FAIL [trace-config]: expected HTTP 200, got $STATUS" >&2
  cat "$TRACE_CFG" >&2
  exit 1
fi
if ! jq -e '.exporter == "OPEN_TELEMETRY_CLOUD_TRACE" and .traceProtocol == "OTLP" and .spanSemantics == "OTEL"' "$TRACE_CFG" >/dev/null; then
  echo "FAIL [trace-config]: unexpected environment traceConfig" >&2
  cat "$TRACE_CFG" >&2
  exit 1
fi
echo "PASS [trace-config]: environment configured for OPEN_TELEMETRY_CLOUD_TRACE (OTLP + OTEL)"

# 2. Verify per-proxy traceConfig override exists for distributed-tracing-opentelemetry.
OVERRIDES_FILE="$TMP_DIR/overrides.json"
STATUS=$(curl -sS -o "$OVERRIDES_FILE" -w "%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "${APIGEE_ENV_URL}/traceConfig/overrides" 2>"$TMP_DIR/err" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "200" ] || ! jq -e --arg proxy "$PROXY_NAME" '.traceConfigOverrides // [] | any(.apiProxy == $proxy and .samplingConfig.sampler == "PROBABILITY")' "$OVERRIDES_FILE" >/dev/null; then
  echo "FAIL [trace-override]: missing per-proxy trace override for $PROXY_NAME" >&2
  cat "$OVERRIDES_FILE" >&2
  exit 1
fi
echo "PASS [trace-override]: per-proxy sampling override active for $PROXY_NAME"

# 3. Missing API key must fail closed with HTTP 401 and sanitized security headers.
HEADERS_FILE="$TMP_DIR/unauth.headers"
BODY_FILE="$TMP_DIR/unauth.body"
STATUS=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  "${BASE_URL}/echo" 2>"$TMP_DIR/err" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "401" ]; then
  echo "FAIL [auth]: expected HTTP 401 without API key, got $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^x-content-type-options:.*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [auth]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [auth]: HTTP 401 fail-closed with sanitized security headers"

# 4. Send traced request with W3C traceparent, tracestate, baggage, and custom headers.
TRACE_ID=$(od -An -tx1 -N16 /dev/urandom | tr -d ' \n')
PARENT_SPAN_ID=$(od -An -tx1 -N8 /dev/urandom | tr -d ' \n')
TRACEPARENT="00-${TRACE_ID}-${PARENT_SPAN_ID}-01"
CORR_ID="corr-${PARENT_SPAN_ID}"

HEADERS_FILE="$TMP_DIR/traced.headers"
BODY_FILE="$TMP_DIR/traced.body"
STATUS=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "x-apikey: $APIKEY" \
  -H "traceparent: $TRACEPARENT" \
  -H "tracestate: apigee-sample=v1" \
  -H "baggage: tenant=acme" \
  -H "x-service-tier: enterprise" \
  -H "x-correlation-id: $CORR_ID" \
  "${BASE_URL}/echo" 2>"$TMP_DIR/err" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "200" ]; then
  echo "FAIL [traced-request]: expected HTTP 200, got $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

if ! grep -qi '^x-trace-capture-request:.*true' "$HEADERS_FILE" || ! grep -qi '^x-trace-capture-response:.*true' "$HEADERS_FILE"; then
  echo "FAIL [trace-capture-headers]: expected X-Trace-Capture-Request and X-Trace-Capture-Response true" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi

if jq -e '.headers | to_entries | any((.key | ascii_downcase) == "x-apikey")' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [strip-auth]: x-apikey header leaked to upstream target" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

OUTBOUND_TP=$(jq -r '.headers | to_entries | map(select((.key | ascii_downcase) == "traceparent")) | first | .value // empty' "$BODY_FILE")
if [ -z "$OUTBOUND_TP" ]; then
  echo "FAIL [w3c-propagation]: outbound traceparent header not echoed by backend" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
OUTBOUND_TRACE_ID=$(echo "$OUTBOUND_TP" | cut -d'-' -f2)
OUTBOUND_SPAN_ID=$(echo "$OUTBOUND_TP" | cut -d'-' -f3)
if [ "$OUTBOUND_TRACE_ID" != "$TRACE_ID" ]; then
  echo "FAIL [w3c-propagation]: expected outbound trace ID $TRACE_ID, got $OUTBOUND_TRACE_ID ($OUTBOUND_TP)" >&2
  exit 1
fi
if [ "$OUTBOUND_SPAN_ID" = "$PARENT_SPAN_ID" ]; then
  echo "FAIL [w3c-propagation]: expected Apigee to mint a new child span ID, but outbound span ID matched inbound ($PARENT_SPAN_ID)" >&2
  exit 1
fi
echo "PASS [w3c-propagation]: traceparent propagated with same trace ID ($TRACE_ID) and child span ID ($OUTBOUND_SPAN_ID); x-apikey stripped"

# 5. Poll Cloud Trace API to verify exported OTel spans and custom TraceCapture attributes.
# On a project's first-ever OTLP export, Cloud Trace auto-provisions the _Trace bucket
# asynchronously, so if _Trace is still initializing we re-send one traced request once ready.
TRACE_FILE="$TMP_DIR/cloud-trace.json"
FOUND_TRACE=false
RESENT_AFTER_INIT=false
for attempt in $(seq 1 24); do
  STATUS=$(curl -sS -o "$TRACE_FILE" -w "%{http_code}" \
    -H "Authorization: Bearer $TOKEN" \
    "https://cloudtrace.googleapis.com/v1/projects/${PROJECT}/traces/${TRACE_ID}" 2>"$TMP_DIR/err" || true)
  STATUS="${STATUS:-000}"
  if [ "$STATUS" = "200" ] && jq -e --arg tier "enterprise" --arg corr "$CORR_ID" \
    '((.spans // []) | any((.labels["sample.service_tier"] == $tier) and (.labels["sample.correlation_id"] == $corr))) and ((.spans // []) | any(.labels["sample.target_status"] == "200"))' "$TRACE_FILE" >/dev/null 2>&1; then
    FOUND_TRACE=true
    break
  fi
  if [ "$RESENT_AFTER_INIT" != "true" ] && [ "$attempt" -eq 6 ] && grep -q '_Trace bucket not found' "$TRACE_FILE" 2>/dev/null; then
    echo "INFO [cloud-trace-export]: _Trace bucket initializing for project ${PROJECT}; sending a follow-up traced request..."
    TRACE_ID=$(od -An -tx1 -N16 /dev/urandom | tr -d ' \n')
    PARENT_SPAN_ID=$(od -An -tx1 -N8 /dev/urandom | tr -d ' \n')
    TRACEPARENT="00-${TRACE_ID}-${PARENT_SPAN_ID}-01"
    CORR_ID="corr-${PARENT_SPAN_ID}"
    curl -fsS -o /dev/null \
      -H "x-apikey: $APIKEY" \
      -H "traceparent: $TRACEPARENT" \
      -H "tracestate: apigee-sample=v1" \
      -H "baggage: tenant=acme" \
      -H "x-service-tier: enterprise" \
      -H "x-correlation-id: $CORR_ID" \
      "${BASE_URL}/echo"
    RESENT_AFTER_INIT=true
  fi
  sleep 2
done

if [ "$FOUND_TRACE" != "true" ]; then
  echo "FAIL [cloud-trace-export]: trace $TRACE_ID with TraceCapture attributes did not appear in Cloud Trace after waiting" >&2
  cat "$TRACE_FILE" >&2 || true
  exit 1
fi

SPAN_COUNT=$(jq '.spans | length' "$TRACE_FILE")
echo "PASS [cloud-trace-export]: Cloud Trace ingested $SPAN_COUNT span(s) for trace $TRACE_ID with request and response TraceCapture attributes (sample.service_tier=enterprise, sample.correlation_id=$CORR_ID, sample.target_status=200)"

echo "All distributed-tracing-opentelemetry tests passed!"
