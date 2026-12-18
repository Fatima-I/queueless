export const APP_NAME = 'NoLine'

// Keep in sync with the preset check in create_queue() (supabase/migrations/001_schema.sql).
export type PresetKey = 'interview' | 'clinic' | 'university' | 'salon' | 'service'

export interface Preset {
  key: PresetKey
  title: string
  visitorLabel: string
  prefix: string
  privacyDefault: boolean
  defaultStations: string[]
  intakeOptions: string[]
  priorityTags: string[]
  description: string
}

export const PRESETS: Record<PresetKey, Preset> = {
  interview: {
    key: 'interview',
    title: 'Walk-In Interviews',
    visitorLabel: 'Candidate',
    prefix: 'C',
    privacyDefault: true,
    defaultStations: ['Panel A', 'Panel B'],
    intakeOptions: ['Frontend', 'Backend', 'UI/UX', 'Data'],
    priorityTags: ['Shortlisted', 'Referral'],
    description: 'Hiring drives and job fairs with multiple interview panels.',
  },
  clinic: {
    key: 'clinic',
    title: 'Clinic / OPD',
    visitorLabel: 'Patient',
    prefix: 'P',
    privacyDefault: true,
    defaultStations: ['Dr. Room 1', 'Lab'],
    intakeOptions: ['New Visit', 'Follow-up', 'Report Check'],
    priorityTags: ['Emergency', 'Senior Citizen'],
    description: 'Outpatient departments, doctor rooms and labs.',
  },
  university: {
    key: 'university',
    title: 'Campus Office / Viva',
    visitorLabel: 'Student',
    prefix: 'S',
    privacyDefault: false,
    defaultStations: ['Advising Desk', 'Room 2'],
    intakeOptions: ['FYP Viva', 'Course Add/Drop', 'Clearance'],
    priorityTags: ['Exam-Day Urgent'],
    description: 'Advising desks, FYP vivas and admin offices.',
  },
  salon: {
    key: 'salon',
    title: 'Salon / Barbershop',
    visitorLabel: 'Client',
    prefix: 'B',
    privacyDefault: false,
    defaultStations: ['Chair 1', 'Chair 2'],
    intakeOptions: ['Haircut', 'Beard Trim', 'Styling'],
    priorityTags: ['Appointment'],
    description: 'Walk-in chairs without a crowded waiting area.',
  },
  service: {
    key: 'service',
    title: 'Service Desk / Gov',
    visitorLabel: 'Visitor',
    prefix: 'V',
    privacyDefault: true,
    defaultStations: ['Window 1', 'Window 2'],
    intakeOptions: ['Renewal', 'New Application', 'Inquiry'],
    priorityTags: ['Senior / Accessibility'],
    description: 'Service windows, help desks and government counters.',
  },
}

export const DEFAULT_PRESET: PresetKey = 'interview'

export function getPreset(key: string | null | undefined): Preset {
  return key && Object.hasOwn(PRESETS, key) ? PRESETS[key as PresetKey] : PRESETS[DEFAULT_PRESET]
}
