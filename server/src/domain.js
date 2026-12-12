export const SEARCH_DOMAINS = new Set([
  "government",
  "university",
  "employer",
  "insurer",
  "healthcare",
  "institution",
]);

export const DOCUMENT_TYPES = Object.freeze({
  aadhaarCard: ["aadhaar card", "aadhaar", "aadhar card", "aadhar"],
  panCard: ["pan card", "permanent account number card"],
  passport: ["passport"],
  voterID: ["voter id", "voter identity card", "elector photo identity card", "epic card"],
  drivingLicence: ["driving licence", "driving license"],
  birthCertificate: ["birth certificate"],
  domicileCertificate: ["domicile certificate", "certificate of domicile", "permanent domicile certificate"],
  incomeCertificate: ["income certificate", "certificate of income", "annual income certificate"],
  casteCertificate: ["caste certificate", "community certificate", "scheduled caste certificate", "scheduled tribe certificate"],
  residenceCertificate: ["residence certificate", "certificate of residence", "permanent resident certificate"],
  ewsCertificate: ["ews certificate", "economically weaker section certificate", "income and asset certificate"],
  rationCard: ["ration card", "public distribution system card"],
  marriageCertificate: ["marriage certificate", "certificate of marriage"],
  deathCertificate: ["death certificate", "certificate of death"],
  characterCertificate: ["character certificate", "conduct certificate", "police clearance certificate"],
  governmentCertificate: ["government-issued certificate", "government certificate"],
  bankStatement: ["bank statement", "bank passbook", "bank account passbook"],
  salarySlip: ["salary slip", "payslip", "pay slip"],
  resume: ["resume", "curriculum vitae", "cv"],
  offerLetter: ["offer letter", "employment offer letter"],
  degreeCertificate: ["degree certificate", "degree certificate"],
  bonafideCertificate: ["bonafide certificate", "bona fide certificate", "study certificate"],
  transferCertificate: ["transfer certificate"],
  migrationCertificate: ["migration certificate"],
  schoolLeavingCertificate: ["school leaving certificate", "school leaving"],
  diplomaCertificate: ["diploma certificate"],
  admissionLetter: ["admission letter", "letter of admission"],
  appointmentLetter: ["appointment letter", "letter of appointment"],
  experienceCertificate: ["experience certificate", "certificate of experience"],
  relievingLetter: ["relieving letter", "letter of relieving"],
  employeeID: ["employee id card", "employee identity card", "staff id card"],
  passbook: ["bank passbook", "passbook"],
  taxReturn: ["tax return", "income tax return", "itr"],
  form16: ["form 16", "tds certificate"],
  loanStatement: ["loan statement", "loan account statement"],
  financialCertificate: ["financial certificate", "proof of funds", "solvency certificate"],
  marksheet: ["marksheet", "mark sheet", "transcript"],
  medicalPrescription: ["medical prescription", "prescription"],
  medicalReport: ["medical report", "laboratory report", "lab report"],
  diagnosticReport: ["diagnostic report", "pathology report", "radiology report"],
  dischargeSummary: ["discharge summary", "discharge report"],
  healthInsuranceDocument: ["health insurance card", "health insurance document", "medical insurance card"],
  insurancePolicy: ["insurance policy", "policy document"],
  claimForm: ["insurance claim form", "claim form"],
  premiumReceipt: ["premium receipt", "insurance premium receipt"],
  coverageCertificate: ["coverage certificate", "certificate of coverage"],
  utilityBill: ["utility bill", "electricity bill", "water bill", "telephone bill", "mobile bill", "gas bill"],
  rentalAgreement: ["rent agreement", "rental agreement", "lease agreement"],
  propertyDocuments: ["property documents", "property deed", "sale deed"],
  ownershipCertificate: ["ownership certificate", "certificate of ownership", "title deed"],
  visa: ["visa", "entry permit"],
  travelInsurance: ["travel insurance", "travel protection policy"],
  flightTicket: ["flight ticket", "boarding pass", "e-ticket"],
  accommodationBooking: ["accommodation booking", "hotel booking", "booking confirmation"],
  taxDocument: ["tax return", "income tax return", "tax assessment", "income tax assessment order"],
});

const GOVERNMENT_SUFFIXES = [
  ".gov.in", ".nic.in", ".gov", ".gov.uk", ".gc.ca", ".gov.au", ".go.jp", ".gouv.fr", ".gov.br",
];
const UNIVERSITY_SUFFIXES = [".edu", ".ac.in", ".edu.au", ".ac.uk", ".edu.ca"];

export function validateSearchRequest(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return { ok: false, message: "Send a JSON object with query, country, and domain." };
  }

  const query = cleanString(value.query, 240);
  const country = cleanString(value.country, 80);
  const domain = cleanString(value.domain, 32).toLowerCase();
  if (!query) return { ok: false, message: "Enter a search query." };
  if (!country) return { ok: false, message: "Enter a country or jurisdiction." };
  if (!SEARCH_DOMAINS.has(domain)) {
    return { ok: false, message: "Choose government, university, employer, insurer, healthcare, or institution for domain." };
  }
  const applicationRoute = cleanString(value.applicationRoute, 32);
  const applicantCategory = cleanString(value.applicantCategory, 32);
  const isIndianPAN = domain === "government" && country.toLowerCase() === "india" && /\bpan\b/iu.test(query);
  const routes = new Set(["new", "correction", "reprint"]);
  const categories = new Set(["individual", "indianEntity", "foreignIndividual", "foreignEntity"]);
  if (isIndianPAN && (!routes.has(applicationRoute) || !categories.has(applicantCategory))) {
    return { ok: false, message: "For a PAN search, select an application route and applicant category before searching." };
  }
  if (applicationRoute && !routes.has(applicationRoute)) return { ok: false, message: "Choose new, correction, or reprint as the application route." };
  if (applicantCategory && !categories.has(applicantCategory)) return { ok: false, message: "Choose a supported applicant category." };
  return { ok: true, value: { query, country, domain, applicationRoute: applicationRoute || null, applicantCategory: applicantCategory || null } };
}

export function isTrustedInstitutionHost(hostname, domain, trustedDomains = []) {
  const host = hostname.toLowerCase().replace(/\.$/, "");
  const configured = trustedDomains.map((item) => item.toLowerCase().replace(/^\./, "").replace(/\.$/, "")).filter(Boolean);
  const explicitlyTrusted = configured.some((entry) => host === entry || host.endsWith(`.${entry}`));
  if (explicitlyTrusted) return { trusted: true, status: "official" };

  const suffixes = domain === "government"
    ? GOVERNMENT_SUFFIXES
    : domain === "university"
      ? UNIVERSITY_SUFFIXES
      : [];
  if (suffixes.some((suffix) => host.endsWith(suffix))) return { trusted: true, status: "official" };
  return { trusted: false, status: "unverified" };
}

export function extractRequirements(text, source) {
  const requirements = [];
  const uncertainties = [];
  const sentences = text
    .split(/\n+|(?<=[.!?;])\s+/u)
    .map((part) => part.replace(/\s+/gu, " ").trim())
    .filter((part) => part.length > 0);

  for (const sentence of sentences) {
    if (containsInstructionLikeText(sentence)) continue;
    const mandatory = mandatoryStatus(sentence);
    const documentTypes = findDocumentTypes(sentence);
    if (documentTypes.length === 0) {
      if (/\b(?:required|must submit|mandatory|supporting documents)\b/iu.test(sentence)) {
        uncertainties.push({ sourceURL: source.url, reason: "A requirement statement was found, but no supported document type could be identified." });
      }
      continue;
    }

    if (mandatory === null) {
      uncertainties.push({ sourceURL: source.url, reason: `The requirement’s mandatory status is unclear: “${truncate(sentence, 280)}”` });
      continue;
    }

    const allowDocumentReuse = /\b(?:same document|one document)\b.{0,120}\b(?:multiple|more than one|two or more) requirements?\b|\bone document may satisfy more than one requirement\b/iu.test(sentence)

    for (const documentType of documentTypes) {
      const name = requirementName(sentence, documentType);
      requirements.push({
        name,
        description: truncate(sentence, 500),
        acceptedDocumentTypes: [documentType],
        allowDocumentReuse,
        mandatory,
        sourceURL: source.url,
        sourceTitle: source.title,
        lastRetrievedAt: source.retrievedAt,
        verificationStatus: "verified",
        sourceStatus: source.trustStatus,
        evidence: truncate(sentence, 500),
      });
    }
  }

  return { requirements: deduplicateRequirements(requirements), uncertainties };
}

export function findConflicts(requirements) {
  const grouped = new Map();
  for (const requirement of requirements) {
    const key = normalizeRequirementName(requirement.name);
    const items = grouped.get(key) ?? [];
    items.push(requirement);
    grouped.set(key, items);
  }

  const conflicts = [];
  for (const [name, items] of grouped) {
    const signatures = new Set(items.map((item) => `${item.mandatory}:${item.allowDocumentReuse === true}:${[...item.acceptedDocumentTypes].sort().join(",")}`));
    if (signatures.size > 1) {
      conflicts.push({
        name: items[0].name,
        reason: "Trusted sources disagree about whether this document is required or which document type is accepted.",
        sources: items.map(({ sourceURL, sourceTitle, evidence }) => ({ sourceURL, sourceTitle, evidence })),
      });
    }
  }
  return conflicts;
}

export function htmlToText(html) {
  const title = html.match(/<title[^>]*>([\s\S]*?)<\/title>/iu)?.[1] ?? "";
  const content = html
    .replace(/<(script|style|noscript|svg|iframe|template)\b[^>]*>[\s\S]*?<\/\1>/giu, " ")
    .replace(/<\/(?:p|li|tr|h[1-6]|section|article|div|br|dd|dt|ul|ol|main)>/giu, "\n")
    .replace(/<br\s*\/?\s*>/giu, "\n")
    .replace(/<[^>]+>/gu, " ");
  return {
    title: decodeEntities(title).replace(/\s+/gu, " ").trim(),
    text: decodeEntities(content).replace(/[\t\f\v ]+/gu, " ").replace(/ *\n */gu, "\n").replace(/\n{2,}/gu, "\n").trim(),
  };
}

export function containsInstructionLikeText(text) {
  return /\b(?:ignore|disregard|override)\s+(?:all\s+|any\s+|the\s+)?(?:previous|prior|above|earlier|system|developer)?\s*instructions\b|\b(?:system prompt|assistant prompt|chatgpt|language model)\b|\b(?:reveal|expose)\s+(?:the\s+)?(?:secret|api key|prompt)\b/iu.test(text);
}

function findDocumentTypes(sentence) {
  const normalized = sentence.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, " ").trim();
  const found = [];
  for (const [type, aliases] of Object.entries(DOCUMENT_TYPES)) {
    if (aliases.some((alias) => ` ${normalized} `.includes(` ${alias.toLowerCase()} `))) found.push(type);
  }
  return found;
}

function mandatoryStatus(sentence) {
  const negated = /\b(?:not required|not mandatory)\b/iu.test(sentence);
  const required = !negated && /\b(?:required|must(?: be)? submit(?:ted)?|shall submit|mandatory|need to submit)\b/iu.test(sentence);
  const optional = /\b(?:optional|not required|not mandatory|may submit|may provide)\b/iu.test(sentence);
  if (required === optional) return null;
  return required;
}

function requirementName(sentence, documentType) {
  if (/\b(?:date of birth|proof of birth)\b/iu.test(sentence) && documentType === "birthCertificate") return "Proof of date of birth";
  if (/\b(?:proof of address|proof of residence|residential address)\b/iu.test(sentence) && ["utilityBill", "rentalAgreement", "aadhaarCard", "bankStatement"].includes(documentType)) return "Proof of residence";
  const label = documentType.replace(/([a-z])([A-Z])/gu, "$1 $2");
  return label.charAt(0).toUpperCase() + label.slice(1);
}

function deduplicateRequirements(requirements) {
  const seen = new Set();
  return requirements.filter((item) => {
    const signature = `${normalizeRequirementName(item.name)}|${item.mandatory}|${item.sourceURL}|${item.acceptedDocumentTypes.join(",")}`;
    if (seen.has(signature)) return false;
    seen.add(signature);
    return true;
  });
}

function normalizeRequirementName(value) {
  return value.toLocaleLowerCase("en").replace(/[^\p{L}\p{N}]+/gu, " ").trim();
}

function cleanString(value, maxLength) {
  if (typeof value !== "string") return "";
  return value.trim().replace(/\s+/gu, " ").slice(0, maxLength);
}

function truncate(value, maxLength) {
  return value.length <= maxLength ? value : `${value.slice(0, maxLength - 1).trimEnd()}…`;
}

function decodeEntities(value) {
  const named = { amp: "&", quot: '"', apos: "'", lt: "<", gt: ">", nbsp: " " };
  return value
    .replace(/&(#x[\da-f]+|#\d+|amp|quot|apos|lt|gt|nbsp);/giu, (entity, key) => {
      if (key[0] !== "#") return named[key.toLowerCase()] ?? entity;
      const code = key[1].toLowerCase() === "x" ? Number.parseInt(key.slice(2), 16) : Number.parseInt(key.slice(1), 10);
      return Number.isFinite(code) && code >= 0 && code <= 0x10ffff && !(code >= 0xd800 && code <= 0xdfff)
        ? String.fromCodePoint(code)
        : entity;
    });
}
