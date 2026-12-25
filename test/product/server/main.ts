import { existsSync, readFileSync } from "node:fs";
import { createServer } from "node:http";
import { DatabaseSync } from "node:sqlite";
import { parse } from "yaml";

const db = new DatabaseSync("/data/test.db");
db.exec("CREATE TABLE t (n INTEGER)");
const state = {
  user: process.getuid!(),
  yaml: parse("a: 1").a,
  web: readFileSync("dist/web/index.html", "utf8"),
  buildTools: existsSync("node_modules/clsx"),
  tests: existsSync("server/main.test.ts"),
};
createServer((req, res) => res.end(req.url === "/healthz" ? "ok" : JSON.stringify(state))).listen(Number(process.env.PORT));
