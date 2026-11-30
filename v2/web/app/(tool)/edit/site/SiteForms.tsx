'use client'

import { useActionState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import type { Member, Settings } from '@/lib/content'
import { num } from '@/lib/blood/text'
import { addMember, deleteMember, saveSettings, type EditState } from '../actions'

const fields: { key: keyof Settings; label: string; long?: boolean; type?: string }[] = [
  { key: 'tagline', label: 'Home page tagline' },
  { key: 'about', label: 'About the club', long: true },
  { key: 'office', label: 'Address or office' },
  { key: 'contact_email', label: 'Email', type: 'email' },
  { key: 'contact_phone', label: 'Phone' },
  { key: 'facebook_url', label: 'Facebook page link', type: 'url' },
  { key: 'volunteer_form_url', label: 'Volunteer form link', type: 'url' },
  { key: 'donor_form_url', label: 'Blood donor form link', type: 'url' },
]

export function SiteForms({ settings, committee }: {
  settings: Settings
  committee: { years: number[]; year: number | null; members: Member[] }
}) {
  const [saved, save, saving] = useActionState<EditState, FormData>(saveSettings, {})
  const [added, add, adding] = useActionState<EditState, FormData>(addMember, {})
  const year = committee.year ?? new Date().getFullYear()

  return (
    <div className="grid gap-6">
      <form action={save} className="grid gap-4 rounded-xl bg-sheet p-4">
        <h2 className="text-lg font-bold">Site details</h2>
        {fields.map((f) => (
          <Field key={f.key} label={f.label}>
            {f.long
              ? <textarea name={f.key} rows={5} defaultValue={settings[f.key]} className={`${inputClass} py-2`} />
              : <input name={f.key} type={f.type ?? 'text'} defaultValue={settings[f.key]} className={inputClass} />}
          </Field>
        ))}
        {saved.error && <Notice tone="blood">{saved.error}</Notice>}
        {saved.ok && <Notice tone="go">{saved.ok}</Notice>}
        <Button type="submit" disabled={saving} tone="club">Save</Button>
      </form>

      <section className="grid gap-3 rounded-xl bg-sheet p-4">
        <h2 className="text-lg font-bold">Committee {num(year)}</h2>
        {committee.years.length > 1 && (
          <p className="flex flex-wrap gap-2 text-[15px]">
            {committee.years.map((y) => <a key={y} href={`/edit/site?year=${y}`} className="underline">{num(y)}</a>)}
          </p>
        )}
        <ul className="grid gap-2">
          {committee.members.map((m) => (
            <li key={m.id} className="flex items-center justify-between gap-3 border-b border-line pb-2">
              <span><span className="font-semibold">{m.name}</span> <span className="text-muted">{m.position}</span></span>
              <form action={deleteMember}>
                <input type="hidden" name="id" value={m.id} />
                <button className="text-sm text-blood underline" type="submit">Remove</button>
              </form>
            </li>
          ))}
        </ul>
        <form action={add} className="grid gap-2">
          <p className="font-semibold">Add a member</p>
          <div className="grid grid-cols-[6rem_1fr] gap-2">
            <input name="year" type="number" min={2000} max={2100} required defaultValue={year} className={`${inputClass} tabular`} aria-label="Year" />
            <input name="name" required minLength={2} placeholder="Name" className={inputClass} aria-label="Name" />
          </div>
          <div className="grid grid-cols-[1fr_6rem] gap-2">
            <input name="position" required minLength={2} placeholder="Position, e.g. President" className={inputClass} aria-label="Position" />
            <input name="sort" type="number" placeholder="Order" className={`${inputClass} tabular`} aria-label="Order in list" />
          </div>
          {added.error && <Notice tone="blood">{added.error}</Notice>}
          {added.ok && <Notice tone="go">{added.ok}</Notice>}
          <Button type="submit" disabled={adding}>Add</Button>
        </form>
        <p className="text-sm text-muted">For a new committee, add members with the new year. Earlier years stay on the site.</p>
      </section>
    </div>
  )
}
