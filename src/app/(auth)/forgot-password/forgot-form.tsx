"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { KeyRound } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { Button, ButtonLink, Card, Field, Input, Spinner } from "@/components/ui";

export function ForgotPasswordForm() {
  const [email, setEmail] = useState("");
  const [sent, setSent] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [cooldown, setCooldown] = useState(0);

  useEffect(() => {
    if (cooldown <= 0) return;
    const t = setTimeout(() => setCooldown(cooldown - 1), 1000);
    return () => clearTimeout(t);
  }, [cooldown]);

  async function send() {
    if (busy || cooldown > 0) return;
    if (!/^\S+@\S+\.\S+$/.test(email.trim())) { setError("Enter a valid email address."); return; }
    setBusy(true); setError(null);
    const supabase = createClient();
    const { error } = await supabase.auth.resetPasswordForEmail(email.trim(), {
      redirectTo: `${window.location.origin}/auth/confirm?next=/reset-password`,
    });
    setBusy(false);
    if (error) {
      setError(/rate|seconds|too many/i.test(error.message)
        ? "For security, please wait a minute before requesting again."
        : error.message);
      return;
    }
    setSent(true);
    setCooldown(60);
  }

  return (
    <Card className="p-6 md:p-8">
      <div className="mx-auto flex size-12 items-center justify-center rounded-full bg-brand-50">
        <KeyRound className="size-6 text-brand-600" aria-hidden />
      </div>
      <h1 className="mt-4 text-center text-xl font-extrabold text-navy-900">Reset your password</h1>
      <p className="mt-2 text-center text-sm leading-6 text-navy-600">
        Enter the email you signed up with and we will send you a 6-digit reset code.
      </p>

      {!sent ? (
        <form className="mt-6 space-y-4" onSubmit={(e) => { e.preventDefault(); send(); }}>
          <Field label="Email" htmlFor="email">
            <Input id="email" type="email" autoComplete="email" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@example.com" />
          </Field>
          {error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error}</p>}
          <Button type="submit" className="w-full" disabled={busy}>
            {busy && <Spinner />} Send reset code
          </Button>
        </form>
      ) : (
        <div className="mt-6 space-y-4">
          <p role="status" className="rounded-lg bg-green-50 p-3 text-sm leading-6 text-green-700">
            If an account exists for <strong>{email}</strong>, a reset code is on its way. Check your inbox and spam folder.
          </p>
          {error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error}</p>}
          <ButtonLink href={`/reset-password?email=${encodeURIComponent(email.trim())}`} className="w-full">
            Enter the code
          </ButtonLink>
          <p className="text-center text-sm text-navy-600">
            Did not get it?{" "}
            <button type="button" onClick={send} disabled={cooldown > 0 || busy} className="font-semibold text-brand-700 disabled:opacity-50">
              {cooldown > 0 ? `Resend in ${cooldown}s` : "Resend code"}
            </button>
          </p>
        </div>
      )}

      <p className="mt-6 text-center text-sm text-navy-600">
        Remembered it? <Link className="font-semibold text-brand-700" href="/login">Back to sign in</Link>
      </p>
    </Card>
  );
}