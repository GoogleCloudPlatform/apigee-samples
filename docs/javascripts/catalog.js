/*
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

(function () {
  "use strict";

  function el(tag, className, text) {
    var node = document.createElement(tag);
    if (className) {
      node.className = className;
    }
    if (text !== undefined && text !== null) {
      node.textContent = text;
    }
    return node;
  }

  function link(href, text) {
    var a = document.createElement("a");
    a.href = href;
    a.textContent = text;
    a.target = "_blank";
    a.rel = "noopener noreferrer";
    return a;
  }

  function platformLabel(platforms) {
    if (platforms.apigee_x && platforms.apigee_hybrid) {
      return "Apigee X & Hybrid";
    }
    if (platforms.apigee_x) {
      return "Apigee X only";
    }
    if (platforms.apigee_hybrid) {
      return "Apigee Hybrid only";
    }
    return "Platform-agnostic";
  }

  function platformBadgeClass(platforms) {
    if (platforms.apigee_x && platforms.apigee_hybrid) {
      return "apigee-badge is-success";
    }
    if (platforms.apigee_x && !platforms.apigee_hybrid) {
      return "apigee-badge is-warn";
    }
    return "apigee-badge";
  }

  function cloudShellUrl(sample) {
    var repo = "https://github.com/GoogleCloudPlatform/apigee-samples";
    var params = new URLSearchParams({
      cloudshell_git_repo: repo,
      cloudshell_git_branch: "main",
      cloudshell_workspace: sample.path,
      cloudshell_open_in_editor: "README.md,env.sh",
      cloudshell_print: ".agents/cloudshell-quickstart.txt",
    });
    return "https://shell.cloud.google.com/cloudshell/open?" + params.toString();
  }

  function initExplorer() {
    var mount = document.getElementById("apigee-sample-explorer");
    if (!mount || mount.dataset.initialized === "true") {
      return;
    }
    mount.dataset.initialized = "true";

    var catalogUrl = mount.dataset.catalogUrl || "../../assets/catalog.json";
    fetch(catalogUrl)
      .then(function (resp) {
        if (!resp.ok) {
          throw new Error("Failed to load catalog.json (HTTP " + resp.status + ")");
        }
        return resp.json();
      })
      .then(function (catalog) {
        renderExplorer(mount, catalog);
      })
      .catch(function (err) {
        mount.textContent = "Unable to load sample catalog: " + err.message;
      });
  }

  function renderExplorer(mount, catalog) {
    mount.textContent = "";
    var controls = el("div", "apigee-explorer-controls");

    var searchLabel = el("label", "", "Search");
    var searchInput = document.createElement("input");
    searchInput.type = "search";
    searchInput.placeholder = "Policy, capability, or sample name...";
    searchLabel.appendChild(searchInput);
    controls.appendChild(searchLabel);

    var lensLabel = el("label", "", "Practitioner Lens");
    var lensSelect = document.createElement("select");
    lensSelect.appendChild(el("option", "", "All lenses")).value = "";
    Object.keys(catalog.lenses || {}).forEach(function (key) {
      var opt = el("option", "", catalog.lenses[key].title);
      opt.value = key;
      lensSelect.appendChild(opt);
    });
    lensLabel.appendChild(lensSelect);
    controls.appendChild(lensLabel);

    var formatLabel = el("label", "", "Format");
    var formatSelect = document.createElement("select");
    formatSelect.appendChild(el("option", "", "All formats")).value = "";
    [
      ["aft-yaml", "AFT YAML (gcloud)"],
      ["xml-proxy", "XML Proxy"],
      ["xml-sharedflow", "XML Shared Flow"],
      ["java-callout", "Java Callout"],
      ["apihub-plugin", "API hub Plugin"],
      ["agent-skills", "Agent Skills"],
      ["cicd-config", "CI/CD Config"],
      ["cli-script", "CLI / API Script"],
      ["networking", "Networking"],
    ].forEach(function (pair) {
      var opt = el("option", "", pair[1]);
      opt.value = pair[0];
      formatSelect.appendChild(opt);
    });
    formatLabel.appendChild(formatSelect);
    controls.appendChild(formatLabel);

    var platformLabelEl = el("label", "", "Platform");
    var platformSelect = document.createElement("select");
    [
      ["", "All platforms"],
      ["both", "Apigee X & Hybrid"],
      ["x-only", "Apigee X only"],
    ].forEach(function (pair) {
      var opt = el("option", "", pair[1]);
      opt.value = pair[0];
      platformSelect.appendChild(opt);
    });
    platformLabelEl.appendChild(platformSelect);
    controls.appendChild(platformLabelEl);

    var footer = el("div", "apigee-explorer-footer");
    var depLabel = el("label", "apigee-explorer-toggle");
    var depCheck = document.createElement("input");
    depCheck.type = "checkbox";
    depCheck.checked = false;
    depLabel.appendChild(depCheck);
    depLabel.appendChild(document.createTextNode("Show deprecated v1 samples"));
    footer.appendChild(depLabel);

    var resetBtn = el("button", "apigee-reset-btn", "Reset filters");
    resetBtn.type = "button";
    footer.appendChild(resetBtn);
    controls.appendChild(footer);

    var summaryEl = el("div", "apigee-explorer-summary");
    var grid = el("div", "apigee-sample-grid");

    mount.appendChild(controls);
    mount.appendChild(summaryEl);
    mount.appendChild(grid);

    function update() {
      var query = searchInput.value.trim().toLowerCase();
      var lens = lensSelect.value;
      var fmt = formatSelect.value;
      var plat = platformSelect.value;
      var showDep = depCheck.checked;

      var matches = (catalog.samples || []).filter(function (s) {
        if (!showDep && s.status === "deprecated") {
          return false;
        }
        if (lens && (s.lenses || []).indexOf(lens) === -1) {
          return false;
        }
        if (fmt && s.format !== fmt) {
          return false;
        }
        if (plat === "both" && !(s.platforms.apigee_x && s.platforms.apigee_hybrid)) {
          return false;
        }
        if (plat === "x-only" && !(s.platforms.apigee_x && !s.platforms.apigee_hybrid)) {
          return false;
        }
        if (query) {
          var haystack = [
            s.id,
            s.title,
            s.summary,
            s.format,
            (s.policies || []).join(" "),
            (s.submodules || []).join(" "),
            s.platforms.compatibility_note || "",
          ]
            .join(" ")
            .toLowerCase();
          if (haystack.indexOf(query) === -1) {
            return false;
          }
        }
        return true;
      });

      summaryEl.textContent =
        "Showing " + matches.length + " of " + catalog.samples.length + " samples.";
      grid.textContent = "";

      matches.forEach(function (s) {
        var card = el(
          "article",
          "apigee-sample-card" + (s.status === "deprecated" ? " is-deprecated" : "")
        );
        var h3 = el("h3");
        h3.appendChild(link(s.github_url, s.title));
        card.appendChild(h3);

        var badges = el("div", "apigee-badge-row");
        badges.appendChild(
          el("span", s.format === "aft-yaml" ? "apigee-badge is-primary" : "apigee-badge", s.format)
        );
        badges.appendChild(
          el("span", platformBadgeClass(s.platforms), platformLabel(s.platforms))
        );
        if (s.scope === "advanced-solution") {
          badges.appendChild(el("span", "apigee-badge is-warn", "Advanced solution"));
        }
        if (s.status === "deprecated") {
          badges.appendChild(
            el(
              "span",
              "apigee-badge is-warn",
              s.superseded_by ? "Deprecated -> " + s.superseded_by : "Deprecated"
            )
          );
        }
        card.appendChild(badges);

        card.appendChild(el("p", "", s.summary));

        if (s.policies && s.policies.length > 0) {
          var policyRow = el("div", "apigee-policy-row");
          s.policies.slice(0, 4).forEach(function (pol) {
            policyRow.appendChild(el("span", "apigee-policy-chip", pol));
          });
          if (s.policies.length > 4) {
            policyRow.appendChild(
              el("span", "apigee-policy-chip", "+" + (s.policies.length - 4) + " more")
            );
          }
          card.appendChild(policyRow);
        }

        card.appendChild(el("div", "apigee-card-note", s.platforms.compatibility_note));

        var links = el("div", "apigee-card-links");
        links.appendChild(link(s.github_url, "View on GitHub"));
        links.appendChild(link(cloudShellUrl(s), "Open in Cloud Shell"));
        if (s.video_url) {
          links.appendChild(link(s.video_url, "Video walkthrough"));
        }
        card.appendChild(links);

        grid.appendChild(card);
      });
    }

    resetBtn.addEventListener("click", function () {
      searchInput.value = "";
      lensSelect.value = "";
      formatSelect.value = "";
      platformSelect.value = "";
      depCheck.checked = false;
      update();
    });

    searchInput.addEventListener("input", update);
    lensSelect.addEventListener("change", update);
    formatSelect.addEventListener("change", update);
    platformSelect.addEventListener("change", update);
    depCheck.addEventListener("change", update);
    update();
  }

  if (typeof document$ !== "undefined" && document$.subscribe) {
    document$.subscribe(initExplorer);
  } else {
    document.addEventListener("DOMContentLoaded", initExplorer);
  }
})();
