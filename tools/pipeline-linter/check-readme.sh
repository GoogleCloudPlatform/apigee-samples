#!/bin/sh
# Copyright 2020,2026 Google LLC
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

# Ensures that every sample directory in this repository has a README.md and
# a metadata.yaml catalog entry (decoupled from a monolithic root README table).

set -e

ERRORS=""

check_sample_dir() {
  dir="$1"
  rel="$2"
  if [ ! -f "$dir/README.md" ]; then
    ERRORS="$ERRORS\n[ERROR] missing README.md in $rel"
  fi
  if [ ! -f "$dir/metadata.yaml" ]; then
    ERRORS="$ERRORS\n[ERROR] missing metadata.yaml in $rel"
  else
    grep -q "^id:" "$dir/metadata.yaml" || ERRORS="$ERRORS\n[ERROR] metadata.yaml missing 'id:' in $rel"
    grep -q "^title:" "$dir/metadata.yaml" || ERRORS="$ERRORS\n[ERROR] metadata.yaml missing 'title:' in $rel"
  fi
}

for file in "$PWD"/*; do
  [ -d "$file" ] || continue
  F=$(basename -- "$file")
  case $F in
  docs | images | site | tools | apihub-plugins) continue ;;
  *) check_sample_dir "$file" "$F" ;;
  esac
done

for sub in azure-apim aws/apigateway azure/apim; do
  if [ -d "$PWD/apihub-plugins/$sub" ]; then
    check_sample_dir "$PWD/apihub-plugins/$sub" "apihub-plugins/$sub"
  fi
done

if [ -n "$ERRORS" ]; then
  printf "%b\n" "$ERRORS" >&2
  exit 1
fi
