import { CalendarCheck, Sparkles } from "lucide-react";

export function AtAGlance({ foundedYear, highlights }: { foundedYear: number | null; highlights: string[] }) {
  const items = [...(foundedYear ? [`Founded ${foundedYear}`] : []), ...highlights];
  if (!items.length) return null;
  return (
    <section aria-label="At a glance">
      <h2 className="mb-2 text-sm font-extrabold text-navy-900">At a glance</h2>
      <div className="flex flex-wrap gap-2">
        {items.map((h, i) => (
          <span key={i} className="inline-flex items-center gap-1.5 rounded-full bg-soft px-3 py-1.5 text-xs font-semibold text-navy-700">
            {i === 0 && foundedYear ? <CalendarCheck className="size-3.5 text-primary-600" /> : <Sparkles className="size-3.5 text-primary-600" />}
            {h}
          </span>
        ))}
      </div>
    </section>
  );
}