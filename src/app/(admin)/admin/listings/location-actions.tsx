"use client";

import { useState } from "react";
import { approveLocation, rejectLocation, suspendLocation } from "./actions";

export function LocationActions({ locationId, status }: {
  locationId: string;
  status: string;
}) {
  const [busy, setBusy] = useState(false);

  async function run(action: "approve" | "reject" | "suspend") {
    let reason = "";

    if (action === "reject" || action === "suspend") {
      const value = window.prompt(
        action === "reject"
          ? "Enter the rejection reason (at least 5 characters):"
          : "Enter the suspension reason:"
      );

      if (value === null) return;
      reason = value.trim();

      if (reason.length < 5) {
        window.alert("Please provide at least 5 characters.");
        return;
      }
    }

    if (action === "approve" && !window.confirm("Approve and publish this location?")) return;

    setBusy(true);
    try {
      const result =
        action === "approve" ? await approveLocation(locationId) :
        action === "reject" ? await rejectLocation(locationId, reason) :
        await suspendLocation(locationId, reason);

      if (!result.success) {
        window.alert(result.error || "The action failed.");
      } else {
        window.location.reload();
      }
    } catch {
      window.alert("The action failed. Please try again.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="flex flex-wrap justify-end gap-2">
      {status !== "approved" && (
        <button disabled={busy} onClick={() => run("approve")}
          className="rounded-lg bg-green-700 px-3 py-2 text-xs font-semibold text-white disabled:opacity-50">
          Approve
        </button>
      )}
      {status !== "rejected" && (
        <button disabled={busy} onClick={() => run("reject")}
          className="rounded-lg border border-red-200 px-3 py-2 text-xs font-semibold text-red-700 disabled:opacity-50">
          Reject
        </button>
      )}
      {status !== "suspended" && (
        <button disabled={busy} onClick={() => run("suspend")}
          className="rounded-lg border border-amber-200 px-3 py-2 text-xs font-semibold text-amber-700 disabled:opacity-50">
          Suspend
        </button>
      )}
      {busy && <span className="self-center text-xs text-navy-500">Saving…</span>}
    </div>
  );
}
