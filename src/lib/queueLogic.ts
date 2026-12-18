// Pure queue rules (spec section 6). No imports, no side effects.
// Functions take the minimal ticket shape they need so they work with full Ticket rows too.

export interface OrderableTicket {
  id: string
  status: string
  priority_level: number
  position_order: number
}

export const CHECK_IN_WINDOW_SEC = 120
export const MIN_SERVICE_SEC = 30
export const MAX_SERVICE_SEC = 1800

/** Waiting and snoozed tickets only, by priority_level DESC then position_order ASC. */
export function sortWaiting<T extends OrderableTicket>(tickets: readonly T[]): T[] {
  return tickets
    .filter((t) => t.status === 'waiting' || t.status === 'snoozed')
    .sort((a, b) => b.priority_level - a.priority_level || a.position_order - b.position_order)
}

export function calcEtaMinutes(peopleAhead: number, activeStations: number, avgServiceSec: number): number {
  return Math.ceil((peopleAhead / Math.max(activeStations, 1)) * (avgServiceSec / 60))
}

function toMs(value: string | number | Date): number {
  return value instanceof Date ? value.getTime() : typeof value === 'number' ? value : Date.parse(value)
}

/** Exponential moving average of service time; a single duration is clamped to 30..1800 s. */
export function nextAvgServiceSec(
  oldAvg: number,
  servedAt: string | number | Date,
  completedAt: string | number | Date,
): number {
  const durationSec = (toMs(completedAt) - toMs(servedAt)) / 1000
  const clamped = Math.min(MAX_SERVICE_SEC, Math.max(MIN_SERVICE_SEC, Number.isFinite(durationSec) ? durationSec : MIN_SERVICE_SEC))
  return Math.round(0.7 * oldAvg + 0.3 * clamped)
}

/**
 * New position_order for a snoozed ticket: midway between the 2nd and 3rd tickets behind it.
 * With fewer than 3 behind, it goes to the end (last.position_order + 10).
 * "Behind" means after currentTicketId in sortedWaiting; if the current ticket is not in the list
 * (e.g. it is 'called'), every ticket in the list counts as behind it.
 */
export function snoozePosition<T extends OrderableTicket>(sortedWaiting: readonly T[], currentTicketId: string): number {
  const index = sortedWaiting.findIndex((t) => t.id === currentTicketId)
  const behind = index === -1 ? sortedWaiting : sortedWaiting.slice(index + 1)

  if (behind.length >= 3) {
    return (behind[1].position_order + behind[2].position_order) / 2
  }

  const others = sortedWaiting.filter((t) => t.id !== currentTicketId)
  const last = others[others.length - 1] ?? sortedWaiting[index]
  return last ? last.position_order + 10 : 10
}

export function checkInSecondsLeft(calledAt: string | number | Date, now: string | number | Date = Date.now()): number {
  const elapsedSec = (toMs(now) - toMs(calledAt)) / 1000
  if (!Number.isFinite(elapsedSec)) return 0
  return Math.max(0, Math.ceil(CHECK_IN_WINDOW_SEC - elapsedSec))
}
