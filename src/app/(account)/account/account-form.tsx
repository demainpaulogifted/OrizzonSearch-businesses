"use client";

import { useActionState, useEffect } from "react";
import { updateProfile } from "@/lib/auth/actions";
import { initialActionState } from "@/lib/validation";
import { useToast } from "@/components/toast";
import { Button, Field, Input, Spinner } from "@/components/ui";

export function AccountForm({ fullName, phone }: { fullName: string; phone: string }) {
  const [state, formAction, pending] = useActionState(updateProfile, initialActionState);
  const { push } = useToast();

  useEffect(() => {
    if (state.ok && state.message) push(state.message, "success");
    if (state.error) push(state.error, "error");
  }, [state, push]);

  return (
    <form action={formAction} className="space-y-4">
      <Field label="Full name" htmlFor="fullName">
        <Input id="fullName" name="fullName" defaultValue={fullName} required minLength={2} maxLength={120} />
      </Field>
      <Field label="Phone (optional)" htmlFor="phone">
        <Input id="phone" name="phone" type="tel" defaultValue={phone} maxLength={30} />
      </Field>
      <Button type="submit" disabled={pending}>{pending && <Spinner />} Save changes</Button>
    </form>
  );
}