// Client-side fire-and-forget event logger.
// Sends to a server action that records a privacy-preserving hash.
export function recordEventClient(businessId: string, eventType: "call_click" | "website_click" | "direction_click" | "view") {
  const body = new URLSearchParams({ businessId, eventType });
  fetch("/api/analytics", { method: "POST", body, keepalive: true }).catch(() => {});
}