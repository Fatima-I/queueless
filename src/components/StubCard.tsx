// STUB helper: used only by the placeholder pages until the real screens are built.
import { useParams } from 'react-router-dom'

export function StubCard({ route }: { route: string }) {
  const params = useParams()
  const entries = Object.entries(params)

  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <div className="w-full max-w-md rounded-2xl border border-border bg-white p-8 shadow-sm">
        <p className="text-xs font-semibold tracking-widest text-primary uppercase">Stub</p>
        <h1 className="mt-2 font-mono text-2xl font-semibold">{route}</h1>
        {entries.length > 0 && (
          <dl className="mt-4 space-y-1 text-sm">
            {entries.map(([key, value]) => (
              <div key={key} className="flex gap-2">
                <dt className="text-slate-500">{key}:</dt>
                <dd className="font-medium">{value}</dd>
              </div>
            ))}
          </dl>
        )}
      </div>
    </main>
  )
}
