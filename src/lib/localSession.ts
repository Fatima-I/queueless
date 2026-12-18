export interface VisitorSession {
  slug: string
  ticket_id: string
}

const STORAGE_KEY = 'noline.visitorSession'

export function getVisitorSession(): VisitorSession | null {
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    if (!raw) return null
    const parsed: unknown = JSON.parse(raw)
    if (
      typeof parsed === 'object' &&
      parsed !== null &&
      typeof (parsed as VisitorSession).slug === 'string' &&
      typeof (parsed as VisitorSession).ticket_id === 'string'
    ) {
      return { slug: (parsed as VisitorSession).slug, ticket_id: (parsed as VisitorSession).ticket_id }
    }
    return null
  } catch {
    return null
  }
}

export function setVisitorSession(session: VisitorSession): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(session))
  } catch {
    // Storage can be unavailable (private mode, quota); the visitor flow still works for this page view.
  }
}

export function clearVisitorSession(): void {
  try {
    localStorage.removeItem(STORAGE_KEY)
  } catch {
    // Storage unavailable: nothing to clear.
  }
}
