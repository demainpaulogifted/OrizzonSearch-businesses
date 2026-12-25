import type { Metadata } from "next";
import { safeNextPath } from "@/lib/utils";
import { VerifyEmailForm } from "./verify-form";

export const metadata: Metadata = { title: "Verify your email", robots: { index: false, follow: false } };

export default async function VerifyEmailPage({ searchParams }: { searchParams: Promise<{ email?: string; next?: string }> }) {
  const { email, next } = await searchParams;
  return (
    <div className="mx-auto max-w-md px-4 py-10">
      <VerifyEmailForm email={(email ?? "").trim()} next={safeNextPath(next)} />
    </div>
  );
}