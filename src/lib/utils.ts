import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

export function safeNextPath(value: unknown, fallback = "/account"): string {
  return typeof value === "string" && value.startsWith("/") && !value.startsWith("//")
    ? value
    : fallback;
}

export function slugify(input: string): string {
  return input
    .toLowerCase()
    .normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 80);
}

/** Words people type into optional link fields when they have no link. Treated as empty. */
const NO_VALUE_URL_TOKENS = new Set([
  "none", "nil", "null", "n/a", "na", "n.a", "n.a.", "no", "not applicable",
  "no website", "no site", "no facebook", "no instagram", "no twitter",
  "no linkedin", "no whatsapp", "-", "--", "not yet", "none yet", "coming soon",
]);

/** Turn bare domains ("myshop.com") into full https URLs; leave existing http(s) URLs untouched. */
export function normalizeUrl(value: string): string {
  const v = (value ?? "").trim();
  if (!v) return "";
  if (NO_VALUE_URL_TOKENS.has(v.toLowerCase().replace(/\s+/g, " "))) return "";
  if (/^https?:\/\//i.test(v)) return v;
  return `https://${v.replace(/^[a-z][a-z0-9+.-]*:\/\//i, "").replace(/^\/+/, "")}`;
}

/** WhatsApp: accept a phone number (08012345678 / +234...) and build a wa.me link. */
export function normalizeWhatsAppUrl(value: string): string {
  const v = (value ?? "").trim();
  if (!v) return "";
  const digits = v.replace(/[\s().-]/g, "");
  if (/^\+?\d{7,15}$/.test(digits)) return `https://wa.me/${digits.replace(/^\+/, "")}`;
  return normalizeUrl(v);
}

/** True when the value is a usable http(s) URL (used for inline wizard hints). */
export function looksLikeUrl(value: string): boolean {
  try {
    const u = new URL(value);
    return u.protocol === "http:" || u.protocol === "https:";
  } catch {
    return false;
  }
}
