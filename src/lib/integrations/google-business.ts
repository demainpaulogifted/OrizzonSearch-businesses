import "server-only";

/**
 * Google Business Profile integration architecture (Phase 2).
 *
 * This module defines the contract for Phase 4's full implementation.
 * It does NOT make live Google API calls until the required credentials and scopes
 * are configured by the administrator - that gate is enforced in Phase 4's admin UI.
 *
 * Required scopes (for reference; validate against current Google docs before enabling):
 *  - https://www.googleapis.com/auth/business.manage
 *
 * When credentials are present, the admin settings page (Phase 5) unlocks these functions
 * and they become callable from the vendor workspace via server actions.
 */

export type GoogleBizLink = {
  linked: false;
  reason: "not_configured" | "no_credentials" | "scopes_required";
};

export type GoogleBizSyncResult = {
  synced: false;
  reason: "not_configured" | "no_credentials" | "sync_failed";
};

export function getGoogleBizStatus(): GoogleBizLink {
  return { linked: false, reason: "not_configured" };
}

export async function syncGoogleBizProfile(_businessId: string): Promise<GoogleBizSyncResult> {
  return { synced: false, reason: "not_configured" };
}