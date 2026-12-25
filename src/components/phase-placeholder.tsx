import { ArrowLeft, Clock } from "lucide-react";
import { Badge, ButtonLink, Card } from "@/components/ui";

export function PhasePlaceholder({ title, description }: { title: string; phase?: number; description: string }) {
  return (
    <div className="mx-auto max-w-3xl px-4 py-10 lg:px-6">
      <Card className="p-6 md:p-10">
        <Badge tone="accent">
          <Clock className="size-3" /> Coming soon
        </Badge>
        <h1 className="mt-3 text-2xl font-extrabold text-navy-900">{title}</h1>
        <p className="mt-2 text-sm leading-6 text-navy-600">{description}</p>
        <p className="mt-4 rounded-lg bg-soft p-3 text-xs text-navy-600">
          We are putting the finishing touches on this page. It will be available soon.
        </p>
        <div className="mt-6 flex flex-wrap gap-2">
          <ButtonLink href="/" variant="outline" size="sm">
            <ArrowLeft className="size-4" /> Back to discovery
          </ButtonLink>
          <ButtonLink href="/dashboard" size="sm">Business workspace</ButtonLink>
        </div>
      </Card>
    </div>
  );
}