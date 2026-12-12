import { lookup } from "node:dns/promises";
import { isIP } from "node:net";
import {
  extractRequirements,
  findConflicts,
  htmlToText,
  isTrustedInstitutionHost,
  validateSearchRequest,
} from "./domain.js";

const PASSPORT_SEVA_SOURCES = [
  { url: "https://www.passportindia.gov.in/psp/GettingStarted", title: "Passport Seva: Getting Started" },
  { url: "https://www.passportindia.gov.in/psp/ListDocuments", title: "Passport Seva: List of Documents" },
];
const PAN_ROUTE_SOURCES = {
  new: [
    { url: "https://www.incometaxindia.gov.in/en/pan", title: "Income Tax Department: PAN", host: "www.incometaxindia.gov.in" },
    { url: "https://tinpan.proteantech.in/services/pan/pan-index", title: "Protean: PAN applications", host: "tinpan.proteantech.in" },
    { url: "https://www.pan.utiitsl.com/PAN/", title: "UTIITSL: PAN services", host: "www.pan.utiitsl.com" },
  ],
  correction: [
    { url: "https://www.incometaxindia.gov.in/w/how-to-apply-for-pan-correction-", title: "Income Tax Department: PAN correction", host: "www.incometaxindia.gov.in" },
    { url: "https://tinpan.proteantech.in/services/pan/pan-index", title: "Protean: PAN correction", host: "tinpan.proteantech.in" },
    { url: "https://www.pan.utiitsl.com/PAN/", title: "UTIITSL: PAN correction", host: "www.pan.utiitsl.com" },
  ],
  reprint: [
    { url: "https://www.incometaxindia.gov.in/en/pan", title: "Income Tax Department: PAN reprint", host: "www.incometaxindia.gov.in" },
    { url: "https://tinpan.proteantech.in/services/pan/pan-index", title: "Protean: PAN reprint", host: "tinpan.proteantech.in" },
    { url: "https://www.pan.utiitsl.com/PAN_ONLINE/reprintHome.action", title: "UTIITSL: PAN reprint", host: "www.pan.utiitsl.com" },
  ],
};

export class RequirementSearchError extends Error {
  constructor(status, code, message, details = {}) {
    super(message);
    this.name = "RequirementSearchError";
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

export class RequirementSearchService {
  constructor({ env = process.env, searchProvider, fetchPage, clock = () => new Date() } = {}) {
    this.env = env;
    this.searchProvider = searchProvider ?? new BraveSearchProvider({ env, fetchImpl: fetch });
    this.fetchPage = fetchPage ?? ((url, options) => retrieveTrustedPage(url, { env, fetchImpl: fetch, ...options }));
    this.clock = clock;
  }

  async search(input) {
    const validation = validateSearchRequest(input);
    if (!validation.ok) throw new RequirementSearchError(400, "INVALID_REQUEST", validation.message);
    const { query, country, domain, applicationRoute, applicantCategory } = validation.value;
    const routeText = applicationRoute ? `${applicationRoute} PAN application for ${applicantCategory}` : "";
    const searchQuery = [query, routeText].filter(Boolean).join(" ");
    const retrievedAt = this.clock().toISOString();

    let searchResults;
    try {
      searchResults = await this.searchProvider.search({ query: searchQuery, country, domain, applicationRoute, applicantCategory });
    } catch (error) {
      if (error instanceof RequirementSearchError) throw error;
      throw new RequirementSearchError(502, "SEARCH_PROVIDER_FAILED", "The official-site search service could not be reached. Please retry.");
    }
    if (!Array.isArray(searchResults)) {
      throw new RequirementSearchError(502, "SEARCH_PROVIDER_INVALID_RESPONSE", "The search service returned an unreadable response.");
    }

    const candidates = rankCandidates({
      query,
      applicationRoute,
      applicantCategory,
      country,
      domain,
      searchResults,
      trustedDomains: parseTrustedDomains(this.env.TRUSTED_OFFICIAL_DOMAINS),
    }).slice(0, 8);
    const retrievedSources = [];
    const uncertainties = [];
    const allRequirements = [];

    const retrieved = await Promise.all(candidates.slice(0, 8).map(async (candidate) => {
      try {
        const page = await this.fetchPage(candidate.url, { domain, query, country, applicationRoute, applicantCategory });
        if (!page?.text || page.text.trim().length < 80) {
          return { uncertainty: { sourceURL: candidate.url, reason: "The page did not provide enough readable text to verify requirements." } };
        }
        const sourceRetrievedAt = this.clock().toISOString();
        const source = {
          url: page.url ?? candidate.url,
          title: page.title || candidate.title || new URL(candidate.url).hostname,
          host: new URL(page.url ?? candidate.url).hostname,
          retrievedAt: sourceRetrievedAt,
          trustStatus: candidate.trustStatus,
        };
        const extraction = extractRequirements(page.text, source);
        return { source, requirements: extraction.requirements, uncertainties: extraction.uncertainties };
      } catch (error) {
        return { uncertainty: { sourceURL: candidate.url, reason: safeRetrievalReason(error) } };
      }
    }));
    for (const result of retrieved) {
      if (result.source) retrievedSources.push(result.source);
      if (result.requirements) allRequirements.push(...result.requirements);
      if (result.uncertainties) uncertainties.push(...result.uncertainties);
      if (result.uncertainty) uncertainties.push(result.uncertainty);
    }

    const requirements = deduplicateAcrossSources(allRequirements);
    const conflicts = findConflicts(requirements);
    const responseDetails = {
      query,
      country,
      domain,
      applicationRoute,
      applicantCategory,
      retrievedAt,
      sources: retrievedSources,
      requirements,
      uncertainties,
      conflicts,
      customCollectionAllowed: true,
    };

    if (conflicts.length > 0) {
      throw new RequirementSearchError(409, "CONFLICTING_REQUIREMENTS", "Reliable sources disagree. Review them and create a custom checklist if needed.", responseDetails);
    }

    const reliable = requirements.filter((item) => item.verificationStatus === "verified" && item.sourceStatus === "official");
    if (reliable.length === 0) {
      throw new RequirementSearchError(422, "REQUIREMENTS_NOT_VERIFIED", "No readable official source provided enough clear requirements. You can continue with a custom checklist.", responseDetails);
    }

    return { ...responseDetails, requirements: reliable, customCollectionAllowed: false };
  }
}

export class BraveSearchProvider {
  constructor({ env = process.env, fetchImpl = fetch } = {}) {
    this.env = env;
    this.fetchImpl = fetchImpl;
  }

  async search({ query, country, domain, applicationRoute, applicantCategory }) {
    const key = this.env.BRAVE_SEARCH_API_KEY?.trim();
    if (!key) {
      throw new RequirementSearchError(503, "SEARCH_NOT_CONFIGURED", "Online requirement search is not configured. You can create a custom checklist.", { customCollectionAllowed: true });
    }
    const endpoint = new URL(this.env.BRAVE_SEARCH_API_URL || "https://api.search.brave.com/res/v1/web/search");
    const passportSevaSearch = domain === "government" && country.toLowerCase() === "india" && /passport/iu.test(query);
    const panSearch = domain === "government" && country.toLowerCase() === "india" && /\bpan\b/iu.test(query);
    const siteRestriction = passportSevaSearch ? "site:passportindia.gov.in" : panSearch ? "(site:incometaxindia.gov.in OR site:tinpan.proteantech.in OR site:pan.utiitsl.com)" : "";
    const fullQuery = [query, country, domain === "government" ? "official government requirements" : `official ${domain} requirements`, applicationRoute, applicantCategory, siteRestriction]
      .filter(Boolean)
      .join(" ");
    endpoint.searchParams.set("q", fullQuery);
    endpoint.searchParams.set("count", "10");
    endpoint.searchParams.set("country", countryToBraveCode(country));

    let response;
    try {
      response = await withTransientRetries(() => this.fetchImpl(endpoint, {
        method: "GET",
        headers: { "X-Subscription-Token": key, Accept: "application/json" },
        signal: AbortSignal.timeout(timeoutFrom(this.env)),
      }));
    } catch (error) {
      throw new RequirementSearchError(502, "SEARCH_PROVIDER_FAILED", "The official-site search service could not be reached. Please retry.");
    }
    if (!response.ok) {
      if (response.status === 401 || response.status === 403) {
        throw new RequirementSearchError(502, "SEARCH_INVALID_CREDENTIALS", "The server-side search provider rejected its credentials. Check BRAVE_SEARCH_API_KEY in the backend environment.");
      }
      if (response.status === 429) {
        throw new RequirementSearchError(503, "SEARCH_RATE_LIMITED", "The search provider is temporarily rate-limiting requests. Please retry shortly.");
      }
      throw new RequirementSearchError(502, "SEARCH_PROVIDER_FAILED", "The official-site search service returned an error. Please retry.");
    }
    let payload;
    try { payload = await response.json(); }
    catch { throw new RequirementSearchError(502, "SEARCH_PROVIDER_INVALID_RESPONSE", "The search service returned an unreadable response."); }
    return Array.isArray(payload?.web?.results) ? payload.web.results : [];
  }
}

export function rankCandidates({ query, country, domain, applicationRoute, applicantCategory, searchResults, trustedDomains = [] }) {
  const passportSevaQuery = domain === "government" && country.toLowerCase() === "india" && /passport/iu.test(query);
  const candidates = new Map();

  if (passportSevaQuery) {
    for (const [passportSevaOrder, source] of PASSPORT_SEVA_SOURCES.entries()) {
      candidates.set(source.url, { ...source, trustStatus: "official", passportSevaPreferred: true, passportSevaOrder });
    }
  }

  const panQuery = domain === "government" && country.toLowerCase() === "india" && /\bpan\b/iu.test(query);
  if (panQuery && PAN_ROUTE_SOURCES[applicationRoute]) {
    for (const [routeOrder, source] of PAN_ROUTE_SOURCES[applicationRoute].entries()) {
      candidates.set(source.url, { ...source, trustStatus: "official", panPreferred: true, routeOrder });
    }
  }

  for (const [resultIndex, result] of searchResults.entries()) {
    if (typeof result?.url !== "string") continue;
    let url;
    try { url = new URL(result.url); } catch { continue; }
    const trust = isTrustedInstitutionHost(url.hostname, domain, trustedDomains);
    if (!trust.trusted || !isSafeCandidateURL(url)) continue;
    const existing = candidates.get(url.toString());
    candidates.set(url.toString(), {
      url: url.toString(),
      title: typeof result.title === "string" ? result.title.slice(0, 180) : "",
      trustStatus: trust.status,
      passportSevaPreferred: existing?.passportSevaPreferred ?? false,
      passportSevaOrder: existing?.passportSevaOrder,
      panPreferred: existing?.panPreferred ?? false,
      routeOrder: existing?.routeOrder,
      resultIndex,
    });
  }

  return [...candidates.values()].sort((left, right) => {
    if (left.passportSevaPreferred !== right.passportSevaPreferred) return left.passportSevaPreferred ? -1 : 1;
    if (left.panPreferred !== right.panPreferred) return left.panPreferred ? -1 : 1;
    if (left.passportSevaOrder !== undefined || right.passportSevaOrder !== undefined) {
      return (left.passportSevaOrder ?? Number.MAX_SAFE_INTEGER) - (right.passportSevaOrder ?? Number.MAX_SAFE_INTEGER);
    }
    if (left.routeOrder !== undefined || right.routeOrder !== undefined) return (left.routeOrder ?? Number.MAX_SAFE_INTEGER) - (right.routeOrder ?? Number.MAX_SAFE_INTEGER);
    return (left.resultIndex ?? -1) - (right.resultIndex ?? -1);
  });
}

export async function retrieveTrustedPage(rawURL, { env = process.env, fetchImpl = fetch, dnsLookup = lookup, domain = "government", query = "", country = "" } = {}) {
  let currentURL = new URL(rawURL);
  const panPage = domain === "government" && country.toLowerCase() === "india" && /\bpan\b/iu.test(query);
  const allowedHosts = [...parseTrustedDomains(env.TRUSTED_OFFICIAL_DOMAINS), ...(panPage ? ["incometaxindia.gov.in", "tinpan.proteantech.in", "pan.utiitsl.com"] : [])];
  for (let redirectCount = 0; redirectCount <= 3; redirectCount += 1) {
    if (!isSafeCandidateURL(currentURL)) throw new Error("Unsafe source URL was rejected.");
    const trust = isTrustedInstitutionHost(currentURL.hostname, domain, allowedHosts);
    if (!trust.trusted) throw new Error("Source host is not an approved official or institutional domain.");
    await assertPublicHost(currentURL.hostname, dnsLookup);

    const response = await withTransientRetries(() => fetchImpl(currentURL, {
      method: "GET",
      redirect: "manual",
      headers: { Accept: "text/html,application/xhtml+xml,text/plain;q=0.9", "User-Agent": "DoculetRequirementResearch/1.0" },
      signal: AbortSignal.timeout(timeoutFrom(env)),
    }));
    if ([301, 302, 303, 307, 308].includes(response.status)) {
      if (redirectCount === 3) throw new Error("Source redirected too many times.");
      const location = response.headers.get("location");
      if (!location) throw new Error("Source redirect had no destination.");
      currentURL = new URL(location, currentURL);
      continue;
    }
    if (!response.ok) throw new Error(`Source page returned HTTP ${response.status}.`);
    const type = response.headers.get("content-type")?.toLowerCase() ?? "";
    if (!(type.includes("text/html") || type.includes("application/xhtml+xml") || type.includes("text/plain"))) {
      throw new Error("The source is not a readable HTML or text page.");
    }
    const html = await readLimitedBody(response, 2_000_000);
    const parsed = type.includes("text/plain") ? { title: "", text: html } : htmlToText(html);
    return { url: currentURL.toString(), title: parsed.title, text: parsed.text };
  }
  throw new Error("Could not retrieve source page.");
}

async function assertPublicHost(hostname, dnsLookup) {
  if (isIP(hostname) || hostname === "localhost" || hostname.endsWith(".localhost")) throw new Error("Private network source rejected.");
  let addresses;
  try { addresses = await dnsLookup(hostname, { all: true, verbatim: true }); }
  catch { throw new Error("Source host could not be resolved."); }
  if (!addresses.length || addresses.some(({ address }) => isPrivateAddress(address))) throw new Error("Private network source rejected.");
}

function isPrivateAddress(address) {
  if (isIP(address) === 4) {
    const parts = address.split(".").map(Number);
    return parts[0] === 0 || parts[0] === 10 || parts[0] === 127 || parts[0] >= 224
      || (parts[0] === 169 && parts[1] === 254)
      || (parts[0] === 100 && parts[1] >= 64 && parts[1] <= 127)
      || (parts[0] === 172 && parts[1] >= 16 && parts[1] <= 31)
      || (parts[0] === 192 && parts[1] === 168);
  }
  const value = address.toLowerCase();
  return value === "::" || value === "::1" || value.startsWith("fc") || value.startsWith("fd")
    || /^fe[89ab]/u.test(value) || value.startsWith("::ffff:127.") || value.startsWith("::ffff:10.");
}

async function readLimitedBody(response, maxBytes) {
  const declared = Number(response.headers.get("content-length"));
  if (Number.isFinite(declared) && declared > maxBytes) throw new Error("Source page exceeded the size limit.");
  if (!response.body) return "";
  const reader = response.body.getReader();
  const chunks = [];
  let total = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel();
      throw new Error("Source page exceeded the size limit.");
    }
    chunks.push(value);
  }
  const joined = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) { joined.set(chunk, offset); offset += chunk.byteLength; }
  return new TextDecoder().decode(joined);
}

function deduplicateAcrossSources(requirements) {
  const seen = new Set();
  return requirements.filter((item) => {
    const key = `${item.name.toLowerCase()}|${item.mandatory}|${item.sourceURL}|${item.acceptedDocumentTypes.join(",")}`;
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
}

function isSafeCandidateURL(url) {
  return url.protocol === "https:" && !url.username && !url.password && (!url.port || url.port === "443")
    && !isIP(url.hostname) && url.hostname !== "localhost" && !url.hostname.endsWith(".localhost");
}

function parseTrustedDomains(raw) {
  const publicSuffixes = new Set(["com", "org", "net", "edu", "gov", "in", "co.in", "gov.in", "ac.in", "edu.au", "gov.uk"]);
  return (raw ?? "").split(",").map((value) => value.trim().toLowerCase()).filter((value) => {
    const host = value.replace(/^https?:\/\//u, "").split("/")[0].replace(/^\./u, "");
    return host.includes(".") && !publicSuffixes.has(host) && /^[a-z0-9.-]+$/u.test(host);
  });
}

function timeoutFrom(env) {
  const value = Number.parseInt(env.UPSTREAM_TIMEOUT_MS ?? "12000", 10);
  return Number.isInteger(value) && value >= 1000 && value <= 30000 ? value : 12000;
}

function countryToBraveCode(country) {
  const known = { india: "IN", "united states": "US", "united kingdom": "GB", canada: "CA", australia: "AU" };
  return known[country.toLowerCase()] ?? "ALL";
}

function safeRetrievalReason(error) {
  const message = error instanceof Error ? error.message : "Source retrieval failed.";
  return message.slice(0, 220);
}

async function withTransientRetries(operation, maxAttempts = 3) {
  let lastError;
  for (let attempt = 0; attempt < maxAttempts; attempt += 1) {
    try {
      const response = await operation();
      if (!(response.status === 429 || response.status >= 500) || attempt === maxAttempts - 1) return response;
      lastError = new Error(`Upstream returned HTTP ${response.status}.`);
    } catch (error) {
      lastError = error;
      if (attempt === maxAttempts - 1) throw error;
    }
    await new Promise((resolve) => setTimeout(resolve, 250 * (2 ** attempt)));
  }
  throw lastError;
}
