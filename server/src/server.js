import { createServer as createHTTPServer } from "node:http";
import { randomUUID } from "node:crypto";
import { RequirementSearchError, RequirementSearchService } from "./requirement-search.js";
import { validateSearchRequest } from "./domain.js";

const MAX_REQUEST_BYTES = 32 * 1024;

export function createServer({ searchService = new RequirementSearchService() } = {}) {
  const server = createHTTPServer(async (request, response) => {
    setJSONHeaders(response);
    const requestID = randomUUID();
    const startedAt = Date.now();
    response.setHeader("X-Request-ID", requestID);

    if (request.method === "GET" && request.url === "/health") {
      response.writeHead(200).end(JSON.stringify({ status: "ok" }));
      return;
    }
    if (request.method !== "POST" || request.url !== "/api/requirements/search") {
      sendError(response, 404, "NOT_FOUND", "This endpoint was not found.");
      return;
    }
    if (!request.headers["content-type"]?.toLowerCase().includes("application/json")) {
      sendError(response, 415, "UNSUPPORTED_MEDIA_TYPE", "Send the request as application/json.");
      return;
    }

    let body;
    try { body = await readJSONBody(request); }
    catch (error) {
      const status = error?.status ?? 400;
      sendError(response, status, error?.code ?? "INVALID_JSON", error?.message ?? "The request body is invalid.");
      return;
    }

    const validation = validateSearchRequest(body);
    if (!validation.ok) {
      sendError(response, 400, "INVALID_REQUEST", validation.message);
      logSearch(requestID, 400, "INVALID_REQUEST", startedAt);
      return;
    }

    try {
      const result = await searchService.search(validation.value);
      response.writeHead(200).end(JSON.stringify(result));
      logSearch(requestID, 200, "OK", startedAt);
    } catch (error) {
      if (error instanceof RequirementSearchError) {
        response.writeHead(error.status).end(JSON.stringify({
          error: { code: error.code, message: error.message, ...error.details },
          customCollectionAllowed: error.details.customCollectionAllowed ?? true,
        }));
        logSearch(requestID, error.status, error.code, startedAt);
      } else {
        sendError(response, 500, "INTERNAL_ERROR", "Requirement search could not be completed.");
        logSearch(requestID, 500, "INTERNAL_ERROR", startedAt);
      }
    }
  });

  server.requestTimeout = 30_000;
  server.headersTimeout = 10_000;
  return server;
}

function logSearch(requestID, status, code, startedAt) {
  // Deliberately exclude the search text, retrieved content, and credentials.
  console.info(JSON.stringify({ event: "requirement_search", requestID, status, code, durationMs: Date.now() - startedAt }));
}

async function readJSONBody(request) {
  const declaredLength = Number(request.headers["content-length"]);
  if (Number.isFinite(declaredLength) && declaredLength > MAX_REQUEST_BYTES) {
    const error = new Error("The request body is too large.");
    error.status = 413;
    error.code = "REQUEST_TOO_LARGE";
    throw error;
  }
  const chunks = [];
  let total = 0;
  for await (const chunk of request) {
    total += chunk.length;
    if (total > MAX_REQUEST_BYTES) {
      const error = new Error("The request body is too large.");
      error.status = 413;
      error.code = "REQUEST_TOO_LARGE";
      throw error;
    }
    chunks.push(chunk);
  }
  if (total === 0) throw new Error("Send a JSON request body.");
  try { return JSON.parse(Buffer.concat(chunks).toString("utf8")); }
  catch { throw new Error("The request body is not valid JSON."); }
}

function setJSONHeaders(response) {
  response.setHeader("Content-Type", "application/json; charset=utf-8");
  response.setHeader("Cache-Control", "no-store");
  response.setHeader("X-Content-Type-Options", "nosniff");
}

function sendError(response, status, code, message) {
  response.writeHead(status).end(JSON.stringify({ error: { code, message }, customCollectionAllowed: status >= 400 }));
}
