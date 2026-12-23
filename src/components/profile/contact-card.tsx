import { Globe, Mail, MapPin, MessageCircle, Phone } from "lucide-react";

type Social = { platform: string; url: string };

export function ContactCard({
  phone, publicPhones, publicEmails, website, whatsapp, address, socials, directorySource, directorySourceUrl,
}: {
  phone: string | null; publicPhones: string[]; publicEmails: string[]; website: string | null;
  whatsapp: string | null; address: string | null; socials: Social[];
  directorySource: string | null; directorySourceUrl: string | null;
}) {
  const phones = [phone, ...publicPhones].filter((p): p is string => !!p).filter((p, i, a) => a.indexOf(p) === i);
  let host: string | null = null;
  if (website) { try { host = new URL(website).host; } catch { host = website.replace(/^https?:\/\//, "").split("/")[0]; } }
  const wa = (whatsapp ?? "").replace(/\D/g, "");
  return (
    <div className="space-y-2 text-sm">
      {phones.map((p) => (
        <a key={p} href={`tel:${p.replace(/[^\d+]/g, "")}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
          <Phone className="size-4 shrink-0 text-primary-600" /> {p}
        </a>
      ))}
      {wa && (
        <a href={`https://wa.me/${wa}`} target="_blank" rel="noopener noreferrer" className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
          <MessageCircle className="size-4 shrink-0 text-emerald-600" /> WhatsApp
        </a>
      )}
      {publicEmails.map((e) => (
        <a key={e} href={`mailto:${e}`} className="flex items-center gap-2 break-all text-navy-700 hover:text-brand-700">
          <Mail className="size-4 shrink-0 text-primary-600" /> {e}
        </a>
      ))}
      {website && host && (
        <a href={website} target="_blank" rel="noopener noreferrer" className="flex items-center gap-2 text-navy-700 hover:text-brand-700">
          <Globe className="size-4 shrink-0 text-primary-600" /> {host}
        </a>
      )}
      {address && (
        <p className="flex items-start gap-2 text-navy-700">
          <MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" /> {address}
        </p>
      )}
      {socials.length > 0 && (
        <div className="flex flex-wrap gap-2 border-t border-line pt-3">
          {socials.map((s, i) => (
            <a key={i} href={s.url} target="_blank" rel="noopener noreferrer"
              className="rounded-lg bg-soft px-2 py-1 text-xs font-semibold capitalize text-navy-700 hover:bg-primary-50 hover:text-primary-700">
              {s.platform}
            </a>
          ))}
        </div>
      )}
      {directorySource && (
        <p className="mt-3 rounded-lg bg-soft p-3 text-xs leading-5 text-navy-600">
          Directory source: {directorySource}. This listing is unclaimed and not independently verified. Contact details may need reconfirmation.
          {directorySourceUrl && <> <a href={directorySourceUrl} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline">View source</a>.</>}
        </p>
      )}
    </div>
  );
}