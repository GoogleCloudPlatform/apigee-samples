/**
 * Copyright 2026 Google LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import functions from "@google-cloud/functions-framework";

// Register an HTTP function with the Functions Framework that executes
// when an HTTP request arrives at the deployed function endpoint.
functions.http("hello-sample", (_req, res) => {
  const stamp = `[${new Date().toISOString()}]`;
  res.header("content-type", "text/plain; charset=utf-8").send(`${stamp} Hello, World!\n`);
});
