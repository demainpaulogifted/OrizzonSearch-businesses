"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { CheckCircle2, Eye, EyeOff, ShieldCheck } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { Button, Card, Field, Input, Spinner } from "@/components/ui";
import { OtpInput } from "@/components/auth/otp-input";

type Phase = "loading" | "email" | "code" | "password" | "done";

export function ResetPasswordForm({ email: initialEmail }: { email: string }) {
  const router = useRouter();
  const [phase, setPhase] = useState<Phase>("loading");
  const [email, setEmail] = useState(initialEmail);
  const [code, setCode] = useState("");
  const [pw, setPw] = useState("");
  const [confirm, setConfirm] = useState("");
  const [showPw, setShowPw] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [cooldown, setCooldown] = useState(initialEmail ? 60 : 0);
  const busyRef = useRef(false);

  useEffect(() => {
    const supabase = createClient();
    supabase.auth.getSession().then(({ data }) => {
      setPhase(data.session ? "password" : initialEmail ? "code" : "email");
    });
  }, [initialEmail]);

  useEffect(() => {
    if (cooldown <= 0) return;
    const t = setTimeout(() => setCooldown(cooldown - 1), 1000);
    return () => clearTimeout(t);
  }, [cooldown]);

  useEffect(() => {
    if (phase !== "done") return;
    router.refresh();
    const t = setTimeout(() => router.replace("/account"), 1500);
    return () => clearTimeout(t);
  }, [phase, router]);

  async function sendCode() {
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
    setCooldown(60);
    setCode("");
    setPhase("code");
  }

  const verify = useCallback(async (token: string) => {
    if (busyRef.current || token.length !== 6 || !email) return;
    busyRef.current = true;
    setBusy(true); setError(null);
    const supabase = createClient();
    const { error } = await supabase.auth.verifyOtp({ email, token, type: "recovery" });
    busyRef.current = false;
    setBusy(false);
    if (error) {
      setError(/expired|invalid/i.test(error.message)
        ? "That code is invalid or has expired. Request a new one below."
        : error.message);
      setCode("");
      return;
    }
    setPhase("password");
  }, [email]);

  async function updatePassword() {
    if (busy) return;
    if (pw.length < 8) { setError("Password must be at least 8 characters."); return; }
    if (pw !== confirm) { setError("Passwords do not match."); return; }
    setBusy(true); setError(null);
    const supabase = createClient();
    const { error } = await supabase.auth.updateUser({ password: pw });
    setBusy(false);
    if (error) { setError(error.message); return; }
    setPhase("done");
  }

  return (
    <Card className="p-6 md:p-8">
      <div className="mx-auto flex size-12 items-center justify-center rounded-full bg-brand-50">
        {phase === "done"
          ? <CheckCircle2 className="size-6 text-green-600" aria-hidden />
          : <ShieldCheck className="size-6 text-brand-600" aria-hidden />}
      </div>
      <h1 className="mt-4 text-center text-xl font-extrabold text-navy-900">
        {phase === "password" || phase === "done" ? "Choose a new password" : "Reset your password"}
      </h1>
      <p className="mt-2 text-center text-sm leading-6 text-navy-600">
        {phase === "code" && <>Enter the 6-digit code we sent to <strong className="text-navy-900">{email}</strong>.</>}
        {phase === "email" && "Enter your account email and we will send you a 6-digit reset code."}
        {phase === "password" && "You are verified. Set a strong password you do not use anywhere else."}
        {phase === "done" && "Password updated. Taking you to your account..."}
        {phase === "loading" && "One moment..."}
      </p>

      <div className="mt-6 space-y-4">
        {phase === "loading" && <div className="flex justify-center py-4"><Spinner className="text-brand-600" /></div>}

        {phase === "email" && (
          <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); sendCode(); }}>
            <Field label="Email" htmlFor="email">
              <Input id="email" type="email" autoComplete="email" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@example.com" />
            </Field>
            <Button type="submit" className="w-full" disabled={busy}>{busy && <Spinner />} Send reset code</Button>
          </form>
        )}

        {phase === "code" && (
          <>
            <OtpInput value={code} onChange={setCode} onComplete={verify} disabled={busy} error={Boolean(error)} />
            <Button type="button" className="w-full" disabled={code.length !== 6 || busy} onClick={() => verify(code)}>
              {busy && <Spinner />} Verify code
            </Button>
            <p className="text-center text-xs text-navy-600">The code expires in 15 minutes.</p>
            <p className="text-center text-sm text-navy-600">
              Did not get it?{" "}
              <button type="button" onClick={sendCode} disabled={cooldown > 0 || busy} className="font-semibold text-brand-700 disabled:opacity-50">
                {cooldown > 0 ? `Resend in ${cooldown}s` : "Resend code"}
              </button>
            </p>
          </>
        )}

        {phase === "password" && (
          <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); updatePassword(); }}>
            <Field label="New password" htmlFor="pw">
              <div className="relative">
                <Input id="pw" type={showPw ? "text" : "password"} autoComplete="new-password" required minLength={8} value={pw} onChange={(e) => setPw(e.target.value)} className="pr-10" />
                <button type="button" aria-label={showPw ? "Hide password" : "Show password"} onClick={() => setShowPw(!showPw)} className="absolute inset-y-0 right-0 flex w-10 items-center justify-center text-navy-600">
                  {showPw ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                </button>
              </div>
            </Field>
            <Field label="Confirm new password" htmlFor="confirm">
              <Input id="confirm" type={showPw ? "text" : "password"} autoComplete="new-password" required minLength={8} value={confirm} onChange={(e) => setConfirm(e.target.value)} />
            </Field>
            <Button type="submit" className="w-full" disabled={busy}>{busy && <Spinner />} Update password</Button>
          </form>
        )}

        {phase === "done" && (
          <p role="status" className="rounded-lg bg-green-50 p-3 text-center text-sm text-green-700">
            Your password has been updated successfully.
          </p>
        )}

        {error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error}</p>}
      </div>

      <p className="mt-6 text-center text-sm text-navy-600">
        <Link className="font-semibold text-brand-700" href="/login">Back to sign in</Link>
      </p>
    </Card>
  );
}