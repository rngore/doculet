import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { createServer } from "./server.js";

const here = fileURLToPath(new URL(".", import.meta.url));
try { process.loadEnvFile(resolve(here, "../.env")); }
catch (error) { if (error.code !== "ENOENT") throw error; }

const port = Number.parseInt(process.env.PORT ?? "3000", 10);
const host = process.env.HOST ?? "0.0.0.0";
const server = createServer();
server.listen(port, host, () => {
  process.stdout.write(`Doculet requirements API listening on ${host}:${port}\n`);
});

for (const signal of ["SIGINT", "SIGTERM"]) {
  process.on(signal, () => server.close(() => process.exit(0)));
}
