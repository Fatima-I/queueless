import { createClient } from '@supabase/supabase-js'

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY

const missing = [
  !supabaseUrl && 'VITE_SUPABASE_URL',
  !supabaseAnonKey && 'VITE_SUPABASE_ANON_KEY',
].filter(Boolean)

if (missing.length > 0) {
  throw new Error(
    `Missing environment variable${missing.length > 1 ? 's' : ''}: ${missing.join(', ')}. ` +
      'Check .env.local in the project root (copy .env.example), then restart the dev server.',
  )
}

export const supabase = createClient(supabaseUrl as string, supabaseAnonKey as string)
