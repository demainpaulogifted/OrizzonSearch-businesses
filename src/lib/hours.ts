export type HourRow = { weekday: number; opens_at: string | null; closes_at: string | null; is_closed: boolean };

export function hoursAre247(hours: HourRow[]) {
  return hours.length === 7 && hours.every((h) =>
    !h.is_closed && !!h.opens_at && !!h.closes_at &&
    h.opens_at.slice(0, 5) === "00:00" && h.closes_at.slice(0, 5) === "23:59");
}