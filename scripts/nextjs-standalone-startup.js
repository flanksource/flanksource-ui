// Container entrypoint. The runtime image has no shell, so the backend URL is
// applied to the build-time routes manifest here before starting the server.
const { readFileSync, writeFileSync } = require("fs");
const { join } = require("path");

const manifestDir = join(__dirname, ".next");
// Empty is the chart's default: rewrites then resolve against the UI's own origin.
const backendURL = process.env.BACKEND_URL || "";

writeFileSync(
  join(manifestDir, "routes-manifest.json"),
  readFileSync(join(manifestDir, "routes-manifest.orig.json"), "utf8")
    .split("/__BACKEND_URL__")
    .join(JSON.stringify(backendURL).slice(1, -1))
);

require("./server.js");
