'use client'

import Link from 'next/link'
import { useActionState, useState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { ImageUpload, Thumb } from '@/components/ImageUpload'
import type { Update } from '@/lib/content'
import { deleteUpdate, saveUpdate, type EditState } from '../../actions'
import { slugify } from '../../campaign/[id]/CampaignEditor'

export function UpdateEditor({ update: u, campaigns, defaultCampaign }: {
  update: Update | null; campaigns: { id: string; title: string }[]; defaultCampaign?: string
}) {
  const [state, action, pending] = useActionState<EditState, FormData>(saveUpdate, {})
  const [slug, setSlug] = useState(u?.slug ?? '')
  const [slugTouched, setSlugTouched] = useState(Boolean(u))
  const [photo, setPhoto] = useState(u?.photo_path ?? '')
  const [confirmDelete, setConfirmDelete] = useState(false)

  return (
    <div className="grid gap-5">
      <form action={action} className="grid gap-5">
        <input type="hidden" name="id" value={u?.id ?? ''} />
        <input type="hidden" name="photo_path" value={photo} />
        <section className="grid gap-4 rounded-xl bg-sheet p-4">
          <fieldset className="flex gap-3">
            <legend className="mb-2 text-sm font-bold">Type</legend>
            {(['news', 'notice'] as const).map((k) => (
              <label key={k} className="flex items-center gap-2 rounded-lg border border-line px-3 py-2">
                <input type="radio" name="kind" value={k} defaultChecked={(u?.kind ?? 'news') === k} className="h-5 w-5 accent-[var(--color-club)]" />
                {k === 'news' ? 'News' : 'Notice'}
              </label>
            ))}
          </fieldset>
          <Field label="Title">
            <input
              name="title" required minLength={3} maxLength={140} defaultValue={u?.title} className={inputClass}
              onChange={(e) => { if (!slugTouched) setSlug(slugify(e.target.value) || `update-${Date.now().toString(36)}`) }}
            />
          </Field>
          <Field label="Link name" hint="Filled in from the title. You can change it.">
            <input
              name="slug" required pattern="[a-z0-9]+(-[a-z0-9]+)*" value={slug}
              onChange={(e) => { setSlugTouched(true); setSlug(e.target.value.toLowerCase()) }} className={`${inputClass} tabular`}
            />
          </Field>
          <Field label="Text">
            <textarea name="body" required rows={6} maxLength={5000} defaultValue={u?.body} className={`${inputClass} py-2`} />
          </Field>
          <Field label="About a campaign?" hint="If you choose one, this also shows on the campaign page.">
            <select name="campaign_id" defaultValue={u?.campaign_id ?? defaultCampaign ?? ''} className={inputClass}>
              <option value="">None</option>
              {campaigns.map((c) => <option key={c.id} value={c.id}>{c.title}</option>)}
            </select>
          </Field>
          <label className="flex items-center gap-3">
            <input type="checkbox" name="is_pinned" defaultChecked={u?.is_pinned} className="h-5 w-5 accent-[var(--color-club)]" />
            Pin to the top
          </label>
        </section>

        <section className="grid gap-3 rounded-xl bg-sheet p-4">
          <h2 className="font-semibold">Photo (optional)</h2>
          {photo && <div className="w-40"><Thumb path={photo} /></div>}
          <ImageUpload folder="updates" label={photo ? 'Change photo' : 'Add a photo'} onUploaded={(p) => setPhoto(p[0])} />
          {photo && <button type="button" className="justify-self-start text-sm text-blood underline" onClick={() => setPhoto('')}>Remove photo</button>}
        </section>

        <label className="flex items-center gap-3 rounded-xl bg-sheet p-4">
          <input type="checkbox" name="is_published" defaultChecked={u?.is_published ?? true} className="h-6 w-6 accent-[var(--color-club)]" />
          <span className="font-semibold">Publish on the site</span>
        </label>

        {state.error && <Notice tone="blood">{state.error}</Notice>}
        {state.ok && <Notice tone="go">{state.ok}</Notice>}
        <div className="flex flex-wrap items-center gap-3">
          <Button tone="blood" type="submit" disabled={pending} className="flex-1 bg-club hover:bg-[#9a3412]">
            {pending ? 'Saving…' : 'Save'}
          </Button>
          {u?.is_published && <Link href={`/updates/${u.slug}`} className="underline underline-offset-4">View on site</Link>}
        </div>
      </form>

      {u && (confirmDelete ? (
        <form action={deleteUpdate} className="grid gap-2 rounded-xl border-2 border-blood bg-sheet p-4">
          <input type="hidden" name="id" value={u.id} />
          <p>This update will be deleted permanently. Delete it?</p>
          <div className="flex gap-2">
            <Button tone="blood" type="submit">Yes, delete</Button>
            <Button type="button" onClick={() => setConfirmDelete(false)}>No</Button>
          </div>
        </form>
      ) : (
        <Button tone="quiet" className="justify-self-start text-blood" onClick={() => setConfirmDelete(true)}>Delete update</Button>
      ))}
    </div>
  )
}
