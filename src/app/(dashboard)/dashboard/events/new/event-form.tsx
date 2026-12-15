"use client";
import { useActionState, useEffect } from "react";
import { createEvent } from "@/lib/events/actions";
import { initialActionState } from "@/lib/validation";
import { Button, Card, Field, Input, Select, Textarea, Spinner } from "@/components/ui";
import { useToast } from "@/components/toast";

export function EventForm({ categories, locations, businesses }: {
  categories: any[]; locations: any[]; businesses: any[];
}) {
  const [state, action, pending] = useActionState(createEvent, initialActionState);
  const { push } = useToast();

  useEffect(() => {
    if (state.ok && state.message) push(state.message, "success");
    if (state.error) push(state.error, "error");
  }, [state, push]);

  const bizName = (id: string) => businesses.find((b) => b.id === id)?.name ?? "";

  return (
    <form action={action} className="space-y-4">
      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Event details</h2>
        <Field label="Event name" htmlFor="name">
          <Input id="name" name="name" required maxLength={140} placeholder="Abuja Business Summit 2026" />
        </Field>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Category" htmlFor="categoryId">
            <Select id="categoryId" name="categoryId" required>
              <option value="">Select category</option>
              {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
            </Select>
          </Field>
          <Field label="Host business location" htmlFor="hostLocationId">
            <Select id="hostLocationId" name="hostLocationId" required>
              <option value="">Select location</option>
              {locations.map((l) => (
                <option key={l.id} value={l.id}>{bizName(l.business_id)} â€” {l.name}</option>
              ))}
            </Select>
          </Field>
        </div>
        <Field label="Description" htmlFor="description">
          <Textarea id="description" name="description" rows={5} maxLength={3000} />
        </Field>
      </Card>

      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Schedule</h2>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Start" htmlFor="startsAt">
            <Input id="startsAt" name="startsAt" type="datetime-local" required />
          </Field>
          <Field label="End" htmlFor="endsAt">
            <Input id="endsAt" name="endsAt" type="datetime-local" required />
          </Field>
        </div>
      </Card>

      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Venue</h2>
        <Field label="Venue name" htmlFor="venueName">
          <Input id="venueName" name="venueName" required maxLength={200} />
        </Field>
        <Field label="Street address" htmlFor="addressLine1">
          <Input id="addressLine1" name="addressLine1" maxLength={200} />
        </Field>
        <div className="grid gap-3 md:grid-cols-3">
          <Field label="City" htmlFor="city"><Input id="city" name="city" maxLength={80} /></Field>
          <Field label="State / region" htmlFor="stateRegion"><Input id="stateRegion" name="stateRegion" maxLength={80} /></Field>
          <Field label="Country" htmlFor="countryCode">
            <Select id="countryCode" name="countryCode">
              <option value="">Select</option>
              <option value="NG">Nigeria</option><option value="GH">Ghana</option>
              <option value="GB">United Kingdom</option><option value="US">United States</option>
            </Select>
          </Field>
        </div>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Latitude (optional)" htmlFor="latitude"><Input id="latitude" name="latitude" type="number" step="any" /></Field>
          <Field label="Longitude (optional)" htmlFor="longitude"><Input id="longitude" name="longitude" type="number" step="any" /></Field>
        </div>
      </Card>

      <Card className="p-5 space-y-4">
        <h2 className="text-sm font-extrabold text-navy-900">Organizer & registration</h2>
        <div className="grid gap-3 md:grid-cols-2">
          <Field label="Organizer name" htmlFor="organizerName"><Input id="organizerName" name="organizerName" maxLength={140} /></Field>
          <Field label="Organizer contact" htmlFor="organizerContact"><Input id="organizerContact" name="organizerContact" maxLength={140} /></Field>
          <Field label="Ticket URL" htmlFor="ticketUrl"><Input id="ticketUrl" name="ticketUrl" type="url" placeholder="https://" /></Field>
          <Field label="Registration URL" htmlFor="registrationUrl"><Input id="registrationUrl" name="registrationUrl" type="url" placeholder="https://" /></Field>
        </div>
      </Card>

      {state.error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{state.error}</p>}
      {state.message && <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">{state.message}</p>}

      <div className="flex justify-end">
        <Button type="submit" disabled={pending}>{pending && <Spinner />} Submit for review</Button>
      </div>
    </form>
  );
}