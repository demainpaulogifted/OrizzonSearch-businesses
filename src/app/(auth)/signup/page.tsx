import type { Metadata } from "next";
import { safeNextPath } from "@/lib/utils";
import { AuthForm } from "../auth-form";

export const metadata: Metadata = { title: "Create account", robots: { index: false, follow: true } };

export default async function SignupPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams;
  return (
    <div className="mx-auto max-w-md px-4 py-10">
      <AuthForm mode="signup" next={safeNextPath(next)} />
    </div>
  );
}