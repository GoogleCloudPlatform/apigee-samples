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

  var FORMAT_LABELS = {
    "aft-yaml": "AFT YAML",
    "xml-proxy": "XML Proxy",
    "xml-sharedflow": "XML Shared Flow",
    "java-callout": "Java Callout",
    "apihub-plugin": "API hub Plugin",
    "agent-skills": "Agent Skills",
    "cicd-config": "CI/CD Config",
    "cli-script": "CLI / API Script",
    networking: "Networking",
  };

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

  function internalLink(href, text, className) {
    var a = document.createElement("a");
    a.href = href;
    a.textContent = text;
    if (className) {
      a.className = className;
    }
    return a;
  }

  function externalLink(href, text, className) {
    var a = internalLink(href, text, className);
    a.target = "_blank";
    a.rel = "noopener noreferrer";
    return a;
  }

  function formatLabel(fmt) {
    return FORMAT_LABELS[fmt] || fmt;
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

  function samplePageHref(sample) {
    return "./" + encodeURIComponent(sample.id) + "/";
  }

  function initExplorer() {
    var mount = document.getElementById("apigee-sample-explorer");
    if (!mount || mount.dataset.initialized === "true") {
      return;
    }
    mount.dataset.initialized = "true";

    var catalogUrl = mount.dataset.catalogUrl || "../assets/catalog.json";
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

    var lensLabel = el("label", "", "Practitioner Track");
    var lensSelect = document.createElement("select");
    lensSelect.appendChild(el("option", "", "All tracks")).value = "";
    Object.keys(catalog.lenses || {}).forEach(function (key) {
      var opt = el("option", "", catalog.lenses[key].title);
      opt.value = key;
      lensSelect.appendChild(opt);
    });
    lensLabel.appendChild(lensSelect);
    controls.appendChild(lensLabel);

    var formatLabelEl = el("label", "", "Format");
    var formatSelect = document.createElement("select");
    formatSelect.appendChild(el("option", "", "All formats")).value = "";
    Object.keys(FORMAT_LABELS).forEach(function (key) {
      var opt = el("option", "", FORMAT_LABELS[key]);
      opt.value = key;
      formatSelect.appendChild(opt);
    });
    formatLabelEl.appendChild(formatSelect);
    controls.appendChild(formatLabelEl);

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
    depLabel.appendChild(document.createTextNode("Show superseded samples"));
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

    // Hydrate initial filters from URL query parameters (?track=security&format=aft-yaml&q=jwt)
    var initialParams = new URLSearchParams(window.location.search);
    var initialTrack = initialParams.get("track") || initialParams.get("lens") || "";
    if (initialTrack && catalog.lenses && catalog.lenses[initialTrack]) {
      lensSelect.value = initialTrack;
    }
    var initialFormat = initialParams.get("format") || "";
    if (initialFormat && FORMAT_LABELS[initialFormat]) {
      formatSelect.value = initialFormat;
    }
    var initialPlatform = initialParams.get("platform") || "";
    if (initialPlatform === "both" || initialPlatform === "x-only") {
      platformSelect.value = initialPlatform;
    }
    if (initialParams.get("q")) {
      searchInput.value = initialParams.get("q");
    }
    if (initialParams.get("deprecated") === "1" || initialParams.get("deprecated") === "true") {
      depCheck.checked = true;
    }

    function syncUrl() {
      var params = new URLSearchParams();
      if (lensSelect.value) {
        params.set("track", lensSelect.value);
      }
      if (formatSelect.value) {
        params.set("format", formatSelect.value);
      }
      if (platformSelect.value) {
        params.set("platform", platformSelect.value);
      }
      if (searchInput.value.trim()) {
        params.set("q", searchInput.value.trim());
      }
      if (depCheck.checked) {
        params.set("deprecated", "1");
      }
      var qs = params.toString();
      var nextUrl = window.location.pathname + (qs ? "?" + qs : "") + window.location.hash;
      if (window.history && window.history.replaceState) {
        window.history.replaceState(null, "", nextUrl);
      }
    }

    function update() {
      var query = searchInput.value.trim().toLowerCase();
      var lens = lensSelect.value;
      var fmt = formatSelect.value;
      var plat = platformSelect.value;
      var showDep = depCheck.checked;

      syncUrl();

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
            formatLabel(s.format),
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

      var totalVisiblePool = showDep ? catalog.total_samples : catalog.active_samples;
      summaryEl.textContent =
        "Showing " + matches.length + " of " + totalVisiblePool + " samples.";
      grid.textContent = "";

      matches.forEach(function (s) {
        var pageHref = samplePageHref(s);
        var card = el(
          "article",
          "apigee-sample-card" + (s.status === "deprecated" ? " is-deprecated" : "")
        );
        var h3 = el("h3");
        h3.appendChild(internalLink(pageHref, s.title));
        card.appendChild(h3);

        var badges = el("div", "apigee-badge-row");
        badges.appendChild(
          el(
            "span",
            s.format === "aft-yaml" ? "apigee-badge is-primary" : "apigee-badge",
            formatLabel(s.format)
          )
        );
        badges.appendChild(
          el("span", platformBadgeClass(s.platforms), platformLabel(s.platforms))
        );
        if (s.status === "deprecated") {
          badges.appendChild(
            el(
              "span",
              "apigee-badge is-warn",
              s.superseded_by ? "Superseded by " + s.superseded_by : "Superseded"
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
        links.appendChild(internalLink(pageHref, "Read guide", "apigee-card-primary-link"));
        links.appendChild(externalLink(s.github_url, "GitHub source", "apigee-card-muted-link"));
        if (s.video_url) {
          links.appendChild(externalLink(s.video_url, "Video walkthrough", "apigee-card-muted-link"));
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
