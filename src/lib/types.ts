import type { PresetKey } from '../config/presets'

// Row types for the public tables in supabase/migrations/001_schema.sql.
// admin_secret (queue_secrets) and display_name (ticket_names) are deliberately not here:
// those tables are only reachable through security definer functions.

export type TicketStatus = 'waiting' | 'called' | 'serving' | 'completed' | 'snoozed' | 'no_show'

export interface QueueLabels {
  visitor: string
  prefix: string
}

export interface Queue {
  id: string
  owner_id: string | null
  slug: string
  org_name: string
  preset_key: PresetKey
  privacy_mode: boolean
  labels: QueueLabels
  intake_options: string[]
  priority_tags: string[]
  avg_service_sec: number
  is_demo: boolean
  created_at: string
}

export interface Station {
  id: string
  queue_id: string
  name: string
  is_active: boolean
  sort_order: number
}

export interface Ticket {
  id: string
  queue_id: string
  station_id: string | null
  token_code: string
  intake_tag: string | null
  priority_level: number
  priority_tag: string | null
  position_order: number
  status: TicketStatus
  called_at: string | null
  served_at: string | null
  completed_at: string | null
  created_at: string
}

/** Row returned by the create_queue RPC. */
export interface CreateQueueResult {
  slug: string
  admin_secret: string
  queue_id: string
}
