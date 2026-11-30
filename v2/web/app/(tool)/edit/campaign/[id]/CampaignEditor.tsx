'use client'

import Link from 'next/link'
import { useRouter } from 'next/navigation'
import { useActionState, useState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { ImageUpload, Thumb } from '@/components/ImageUpload'
import type { Campaign, Photo } from '@/lib/content'
import { addPhotos, deletePhoto, saveCampaign, type EditState } from '../../actions'

export const slugify = (t: string) =>
  t.toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 80)

export function CampaignEditor({ campaign: c, photos }: { campaign: Campaign | null; photos: Photo[] }) {
  const router = useRouter()
  const [state, action, pending] = useActionState<EditState, FormData>(saveCampaign, {})
  const [slug, setSlug] = useState(c?.slug ?? '')
  const [slugTouched, setSlugTouched] = useState(Boolean(c))
  const [cover, setCover] = useState(c?.cover_path ?? '')
  const [photoMsg, setPhotoMsg] = useState<EditState>({})
  const completed = Boolean(c?.completed_at)

  return (
    <div className="grid gap-6">
      <form action={action} className="grid gap-5">
        <input type="hidden" name="id" value={c?.id ?? ''} />
        <input type="hidden" name="cover_path" value={cover} />

        <section className="grid gap-4 rounded-xl bg-sheet p-4">
          <Field label="Campaign name">
            <input
              name="title" required minLength={3} maxLength={120} defaultValue={c?.title} className={inputClass}
              onChange={(e) => { if (!slugTouched) setSlug(slugify(e.target.value)) }}
            />
          </Field>
          <Field label="Link name" hint={`The link will be /campaigns/${slug || '…'}. Best not to change it after publishing.`}>
            <input
              name="slug" required pattern="[a-z0-9]+(-[a-z0-9]+)*" placeholder="winter-clothes-2026" value={slug}
              onChange={(e) => { setSlugTouched(true); setSlug(e.target.value.toLowerCase()) }} className={`${inputClass} tabular`}
            />
          </Field>
          <Field label="Short summary" hint="10 to 280 characters. Shown on the home page and when shared.">
            <textarea name="summary" required minLength={10} maxLength={280} rows={3} defaultValue={c?.summary} className={`${inputClass} py-2`} />
          </Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Starts"><input name="starts_on" type="date" required defaultValue={c?.starts_on} className={inputClass} /></Field>
            <Field label="Ends"><input name="ends_on" type="date" required defaultValue={c?.ends_on} className={inputClass} /></Field>
          </div>
          <Field label="Place"><input name="location" required defaultValue={c?.location} className={inputClass} /></Field>
        </section>

        <section className="grid gap-3 rounded-xl bg-sheet p-4">
          <h2 className="text-lg font-bold">How to take part (up to 3)</h2>
          {[0, 1, 2].map((i) => (
            <fieldset key={i} className="grid gap-2 border-t border-line pt-3 first-of-type:border-0 first-of-type:pt-0">
              <legend className="sr-only">Way {i + 1}</legend>
              <input name={`way_title_${i}`} placeholder={['e.g. Donate clothes or blankets', 'e.g. Volunteer', 'e.g. Give money'][i]} defaultValue={c?.ways[i]?.title} className={inputClass} />
              <textarea name={`way_detail_${i}`} rows={2} placeholder="Where, when and how" defaultValue={c?.ways[i]?.detail} className={`${inputClass} py-2`} />
              <input name={`way_link_${i}`} type="url" placeholder="Optional link, e.g. a Google Form" defaultValue={c?.ways[i]?.link} className={inputClass} />
            </fieldset>
          ))}
        </section>

        <section className="grid gap-3 rounded-xl bg-sheet p-4">
          <h2 className="text-lg font-bold">Cover photo</h2>
          {cover && <div className="w-40"><Thumb path={cover} /></div>}
          <ImageUpload folder="campaigns" label={cover ? 'Change cover photo' : 'Add a cover photo'} onUploaded={(p) => setCover(p[0])} />
        </section>

        {c && (
          <section className="grid gap-3 rounded-xl border-2 border-go bg-sheet p-4">
            <h2 className="text-lg font-bold">When it ends: results</h2>
            <p className="text-[15px] text-muted">When you complete the campaign, the same link shows these results, photos and thanks instead of the dates.</p>
            {[0, 1, 2].map((i) => (
              <div key={i} className="grid grid-cols-[6rem_1fr] gap-2">
                <input name={`result_value_${i}`} placeholder="650" defaultValue={c.results[i]?.value} className={`${inputClass} tabular`} aria-label={`Result ${i + 1}: number`} />
                <input name={`result_label_${i}`} placeholder="clothes distributed" defaultValue={c.results[i]?.label} className={inputClass} aria-label={`Result ${i + 1}: what`} />
              </div>
            ))}
            <Field label="Thank-you note">
              <textarea name="thanks_note" rows={3} defaultValue={c.thanks_note ?? ''} className={`${inputClass} py-2`} />
            </Field>
            {completed
              ? <Button type="submit" name="intent" value="reopen" disabled={pending}>Reopen as running</Button>
              : <Button tone="go" type="submit" name="intent" value="complete" disabled={pending}>Complete campaign and publish results</Button>}
          </section>
        )}

        <label className="flex items-center gap-3 rounded-xl bg-sheet p-4">
          <input type="checkbox" name="is_published" defaultChecked={c?.is_published ?? false} className="h-6 w-6 accent-[var(--color-club)]" />
          <span className="font-semibold">Publish on the site</span>
        </label>

        {state.error && <Notice tone="blood">{state.error}</Notice>}
        {state.ok && <Notice tone="go">{state.ok}</Notice>}
        <div className="flex flex-wrap items-center gap-3">
          <Button tone="blood" type="submit" name="intent" value="save" disabled={pending} className="flex-1 bg-club hover:bg-[#9a3412]">
            {pending ? 'Saving…' : 'Save'}
          </Button>
          {c?.is_published && <Link href={`/campaigns/${c.slug}`} className="underline underline-offset-4">View on site</Link>}
        </div>
      </form>

      {c && (
        <section className="grid gap-3 rounded-xl bg-sheet p-4">
          <h2 className="text-lg font-bold">Photos ({photos.length})</h2>
          <ImageUpload
            folder="photos" multiple label="Add photos from your phone"
            onUploaded={async (paths) => { setPhotoMsg(await addPhotos(c.id, paths)); router.refresh() }}
          />
          {photoMsg.error && <Notice tone="blood">{photoMsg.error}</Notice>}
          <ul className="grid grid-cols-3 gap-2">
            {photos.map((p) => (
              <li key={p.id} className="grid gap-1">
                <Thumb path={p.path} />
                <button
                  type="button" className="text-sm text-blood underline"
                  onClick={async () => { setPhotoMsg(await deletePhoto(p.id, p.path)); router.refresh() }}
                >
                  Remove
                </button>
              </li>
            ))}
          </ul>
        </section>
      )}
    </div>
  )
}
