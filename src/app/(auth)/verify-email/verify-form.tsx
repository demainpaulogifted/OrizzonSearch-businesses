"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { MailCheck } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { Button, Card, Field, Input, Spinner } from "@/components/ui";
import { OtpInput } from "@/components/auth/otp-input";

export function VerifyEmailForm({ email: initialEmail, next }: { email: string; next: string }) {
  const router = useRouter();
  const [email, setEmail] = useState(initialEmail);
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [cooldown, setCooldown] = useState(initialEmail ? 60 : 0);
  const busyRef = useRef(false);

  useEffect(() => {
    if (cooldown <= 0) return;
    const t = setTimeout(() => setCooldown(cooldown - 1), 1000);
    return () => clearTimeout(t);
  }, [cooldown]);

  const verify = useCallback(async (token: string) => {
    if (busyRef.current || token.length !== 6 || !email) return;
    busyRef.current = true;
    setBusy(true); setError(null); setNotice(null);
    const supabase = createClient();
    const { error } = await supabase.auth.verifyOtp({ email, token, type: "signup" });
    if (error) {
      setError(/expired|invalid/i.test(error.message)
        ? "That code is invalid or has expired. Request a new one below."
        : error.message);
      setCode("");
      busyRef.current = false;
      setBusy(false);
      return;
    }
    setDone(true);
    router.refresh();
    router.replace(next);
  }, [email, next, router]);

  async function resend() {
    if (cooldown > 0 || busy) return;
    if (!/^\S+@\S+\.\S+$/.test(email)) { setError("Enter a valid email address."); return; }
    setBusy(true); setError(null); setNotice(null);
    const supabase = createClient();
    const { error } = await supabase.auth.resend({
      type: "signup",
      email,
      options: { emailRedirectTo: `${window.location.origin}/auth/confirm?next=${encodeURIComponent(next)}` },
    });
    setBusy(false);
    if (error) { setError(error.message); return; }
    setNotice("A new code is on its way. Check your inbox and spam folder.");
    setCooldown(60);
    setCode("");
  }

  return (
    <Card className="p-6 md:p-8">
      <div className="mx-auto flex size-12 items-center justify-center rounded-full bg-brand-50">
        <MailCheck className="size-6 text-brand-600" aria-hidden />
      </div>
      <h1 className="mt-4 text-center text-xl font-extrabold text-navy-900">Verify your email</h1>
      <p className="mt-2 text-center text-sm leading-6 text-navy-600">
        {initialEmail
          ? <>We sent a 6-digit code to <strong className="text-navy-900">{email}</strong>. Enter it below to activate your account.</>
          : "Enter your email and we will send you a 6-digit verification code."}
      </p>

      <div className="mt-6 space-y-4">
        {!initialEmail && (
          <Field label="Email" htmlFor="email">
            <Input id="email" type="email" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@example.com" />
          </Field>
        )}

        <OtpInput value={code} onChange={setCode} onComplete={verify} disabled={busy || done} error={Boolean(error)} />

        {error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error}</p>}
        {notice && <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">{notice}</p>}
        {done && <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">Email verified. Taking you to your account...</p>}

        <Button type="button" className="w-full" disabled={code.length !== 6 || busy || done} onClick={() => verify(code)}>
          {busy && <Spinner />} Verify email
        </Button>

        <p className="text-center text-xs text-navy-600">For your security, the code expires in 15 minutes.</p>

        <p className="text-center text-sm text-navy-600">
          Did not get the code?{" "}
          <button type="button" onClick={resend} disabled={cooldown > 0 || busy} className="font-semibold text-brand-700 disabled:opacity-50">
            {cooldown > 0 ? `Resend in ${cooldown}s` : "Resend code"}
          </button>
        </p>
      </div>

      <p className="mt-6 text-center text-sm text-navy-600">
        Wrong email? <Link className="font-semibold text-brand-700" href="/signup">Sign up again</Link>
        {" · "}
        <Link className="font-semibold text-brand-700" href="/login">Sign in</Link>
      </p>
    </Card>
  );
}