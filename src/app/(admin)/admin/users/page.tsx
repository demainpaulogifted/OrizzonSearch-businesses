import type { Metadata } from "next";
import { PhasePlaceholder } from "@/components/phase-placeholder";

export const metadata: Metadata = { title: "User Management" };

export default function Page() {
  return (
    <PhasePlaceholder
      title="User Management"
      phase={5}
      description="Accounts, roles and permission administration with audit logging."
    />
  );
}
