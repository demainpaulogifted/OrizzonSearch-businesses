"use client";

import Link from "next/link";
import { useActionState, useState } from "react";
import { signIn, signUp } from "@/lib/auth/actions";
import { initialActionState } from "@/lib/validation";
import { createClient } from "@/lib/supabase/client";
import { Button, Card, Field, Input, Spinner } from "@/components/ui";

export function AuthForm({ mode, next }: { mode: "login" | "signup"; next: string }) {
  const action = mode === "login" ? signIn : signUp;
  const [state, formAction, pending] = useActionState(action, initialActionState);
  const [oauthBusy, setOauthBusy] = useState(false);
  const [oauthError, setOauthError] = useState<string | null>(null);

  async function google() {
    setOauthBusy(true);
    setOauthError(null);
    const supabase = createClient();
    const { error } = await supabase.auth.signInWithOAuth({
      provider: "google",
      options: { redirectTo: `${window.location.origin}/auth/callback?next=${encodeURIComponent(next)}` },
    });
    if (error) {
      setOauthError(error.message);
      setOauthBusy(false);
    }
  }

  return (
    <Card className="p-6 md:p-8">
      <h1 className="text-xl font-extrabold text-navy-900">
        {mode === "login" ? "Welcome back" : "Create your account"}
      </h1>
      <p className="mt-1 text-sm text-navy-600">
        {mode === "login"
          ? "Sign in to save businesses, write reviews and manage your listings."
          : "One account for discovery, your businesses and everything else."}
      </p>

      <Button type="button" variant="outline" className="mt-5 w-full" onClick={google} disabled={oauthBusy}>
        {oauthBusy ? <Spinner /> : <GoogleMark />} Continue with Google
      </Button>
      {oauthError && <p role="alert" className="mt-2 text-xs text-red-600">{oauthError}</p>}

      <div className="my-5 flex items-center gap-3 text-xs text-navy-600">
        <span className="h-px flex-1 bg-line" /> or continue with email <span className="h-px flex-1 bg-line" />
      </div>

      <form action={formAction} className="space-y-4">
        <input type="hidden" name="next" value={next} />
        {mode === "signup" && (
          <Field label="Full name" htmlFor="fullName">
            <Input id="fullName" name="fullName" autoComplete="name" required minLength={2} maxLength={120} />
          </Field>
        )}
        <Field label="Email" htmlFor="email">
          <Input id="email" name="email" type="email" autoComplete="email" required />
        </Field>
        <Field label="Password" htmlFor="password">
          <Input id="password" name="password" type="password" required minLength={8} autoComplete={mode === "login" ? "current-password" : "new-password"} />
        </Field>
        {mode === "login" && (
          <p className="-mt-2 text-right text-sm">
            <Link className="font-semibold text-brand-700" href="/forgot-password">Forgot password?</Link>
          </p>
        )}
        {state.error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{state.error}</p>}
        {state.message && <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">{state.message}</p>}
        <Button type="submit" className="w-full" disabled={pending}>
          {pending && <Spinner />} {mode === "login" ? "Sign in" : "Create account"}
        </Button>
      </form>

      <p className="mt-4 text-center text-sm text-navy-600">
        {mode === "login" ? (
          <>New here? <Link className="font-semibold text-brand-700" href={`/signup?next=${encodeURIComponent(next)}`}>Create an account</Link></>
        ) : (
          <>Already have an account? <Link className="font-semibold text-brand-700" href={`/login?next=${encodeURIComponent(next)}`}>Sign in</Link></>
        )}
      </p>
    </Card>
  );
}

function GoogleMark() {
  return (
    <svg className="size-4" viewBox="0 0 24 24" aria-hidden>
      <path fill="#4285F4" d="M23.5 12.3c0-.8-.1-1.6-.2-2.3H12v4.5h6.4a5.5 5.5 0 0 1-2.4 3.6v3h3.9c2.3-2.1 3.6-5.2 3.6-8.8z" />
      <path fill="#34A853" d="M12 24c3.2 0 6-1.1 8-2.9l-3.9-3c-1.1.7-2.5 1.2-4.1 1.2-3.1 0-5.8-2.1-6.7-5H1.3v3.1A12 12 0 0 0 12 24z" />
      <path fill="#FBBC05" d="M5.3 14.3a7.2 7.2 0 0 1 0-4.6V6.6H1.3a12 12 0 0 0 0 10.8l4-3.1z" />
      <path fill="#EA4335" d="M12 4.8c1.8 0 3.3.6 4.6 1.8L20 3.1A12 12 0 0 0 1.3 6.6l4 3.1c.9-2.9 3.6-4.9 6.7-4.9z" />
    </svg>
  );
}