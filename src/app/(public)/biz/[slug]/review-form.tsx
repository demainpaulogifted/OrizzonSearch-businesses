"use client";
import { useActionState, useEffect } from "react";
import { submitReview } from "@/lib/customer/actions";
import { initialActionState } from "@/lib/validation";
import { Button, Field, Input, Spinner, Textarea } from "@/components/ui";
import { useToast } from "@/components/toast";

export function ReviewForm({ businessId }: { businessId: string }) {
  const [state, action, pending] = useActionState(submitReview, initialActionState);
  const { push } = useToast();
  useEffect(() => {
    if (state.ok && state.message) push(state.message, "success");
    if (state.error) push(state.error, "error");
  }, [state, push]);
  return (
    <form id="write-review" action={action} className="space-y-3 rounded-xl border border-line bg-soft p-4">
      <input type="hidden" name="businessId" value={businessId} />
      <p className="text-sm font-extrabold text-navy-900">Write a review</p>
      <Field label="Rating (1-5)" htmlFor="rating"><Input id="rating" name="rating" type="number" min={1} max={5} defaultValue={5} required /></Field>
      <Field label="Title (optional)" htmlFor="title"><Input id="title" name="title" maxLength={120} /></Field>
      <Field label="Your experience" htmlFor="body"><Textarea id="body" name="body" rows={4} minLength={10} maxLength={2000} required /></Field>
      <Button type="submit" disabled={pending}>{pending && <Spinner />} Submit review</Button>
    </form>
  );
}