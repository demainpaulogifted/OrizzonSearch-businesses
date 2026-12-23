import { CalendarDays } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";

export async function EventsBlock({ businessId }: { businessId: string }) {
  const supabase = await createClient();
  const { data, error } = await supabase.from("events").select("*").eq("business_id", businessId).limit(5);
  if (error || !data || !data.length) return null;
  return (
    <section aria-label="Events">
      <h2 className="mb-3 text-sm font-extrabold text-navy-900">Events &amp; Promotions</h2>
      <div className="space-y-2">
        {(data as any[]).map((e, i) => {
          const title = e.title ?? e.name ?? "Event";
          const when = e.starts_at ?? e.start_date ?? e.date ?? null;
          return (
            <Card key={e.id ?? i} className="flex items-start gap-3 p-4">
              <CalendarDays className="mt-0.5 size-4 shrink-0 text-primary-600" />
              <div>
                <p className="text-sm font-bold text-navy-900">{title}</p>
                {when && <p className="mt-0.5 text-xs text-navy-500">{new Date(when).toLocaleDateString()}</p>}
                {e.description && <p className="mt-1 line-clamp-2 text-xs text-navy-600">{e.description}</p>}
              </div>
            </Card>
          );
        })}
      </div>
    </section>
  );
}