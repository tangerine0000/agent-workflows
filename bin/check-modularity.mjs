#!/usr/bin/env node
import { spawnSync } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const script = path.resolve(__dirname, "..", "scripts", "check_modularity.py");
const py = process.env.PYTHON || "python3";

const res = spawnSync(py, [script, ...process.argv.slice(2)], {
  stdio: "inherit",
});

process.exit(res.status ?? 1);
