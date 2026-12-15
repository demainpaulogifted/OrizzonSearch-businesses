import { createClient } from '@/lib/supabase/server';
import { ApproveEventButton, RejectEventButton } from './actions-client';

export default async function AdminEventsPage() {
  const supabase = await createClient();
  const { data: events } = await supabase
    .from('events').select('*, businesses(name)')
    .order('created_at', { ascending: false }).limit(100);

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Event Management</h1>
      <div className="bg-white rounded-xl shadow-sm border border-line overflow-hidden">
        <table className="w-full">
          <thead className="bg-navy-50 border-b border-line">
            <tr>
              <th className="text-left p-4 font-semibold text-navy-700">Event</th>
              <th className="text-left p-4 font-semibold text-navy-700">Business</th>
              <th className="text-left p-4 font-semibold text-navy-700">Date</th>
              <th className="text-left p-4 font-semibold text-navy-700">Status</th>
              <th className="text-right p-4 font-semibold text-navy-700">Actions</th>
            </tr>
          </thead>
          <tbody>
            {events?.map(event => {
              const business = event.businesses as any;
              return (
                <tr key={event.id} className="border-b border-line hover:bg-navy-50">
                  <td className="p-4">
                    <p className="font-semibold text-navy-900">{event.title}</p>
                    <p className="text-xs text-navy-600">{event.location}</p>
                  </td>
                  <td className="p-4 text-sm text-navy-900">{business?.name}</td>
                  <td className="p-4 text-sm text-navy-600">{new Date(event.starts_at).toLocaleDateString()}</td>
                  <td className="p-4">
                    <span className="px-2 py-1 rounded text-xs font-semibold">{event.status}</span>
                  </td>
                  <td className="p-4">
                    <div className="flex gap-2 justify-end">
                      {event.status === 'pending_review' && (
                        <>
                          <ApproveEventButton eventId={event.id} />
                          <RejectEventButton eventId={event.id} />
                        </>
                      )}
                    </div>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
