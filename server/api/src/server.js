import app from "./app.js";
import { pool } from "./db.js";

const port = Number(process.env.PORT || 8080);
const host = process.env.HOST || "127.0.0.1";

if (process.env.NODE_ENV === "production" &&
    (!process.env.DYNAST_SERVICE_KEY || process.env.DYNAST_SERVICE_KEY.length < 48)) {
  throw new Error("DYNAST_SERVICE_KEY must be configured with at least 48 characters");
}

const server = app.listen(port, host, () => {
  console.log(`Dynast API listening on ${host}:${port}`);
});

async function shutdown() {
  server.close(async () => {
    await pool.end();
    process.exit(0);
  });
  setTimeout(() => process.exit(1), 10000).unref();
}

process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);
