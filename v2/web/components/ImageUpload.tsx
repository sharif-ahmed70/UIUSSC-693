'use client'

import { useState } from 'react'
import { supabaseBrowser } from '@/lib/supabase/browser'
import { mediaUrl } from '@/lib/media'
import { bn } from '@/lib/blood/text'

// Shrinks a phone photo to at most 1600px on the long side and re-encodes it as WebP.
async function toWebp(file: File, max = 1600): Promise<Blob> {
  const bitmap = await createImageBitmap(file)
  const scale = Math.min(1, max / Math.max(bitmap.width, bitmap.height))
  const canvas = document.createElement('canvas')
  canvas.width = Math.round(bitmap.width * scale)
  canvas.height = Math.round(bitmap.height * scale)
  canvas.getContext('2d')!.drawImage(bitmap, 0, 0, canvas.width, canvas.height)
  return new Promise((resolve, reject) =>
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error('encode'))), 'image/webp', 0.82),
  )
}

export function ImageUpload({
  folder, multiple = false, label, onUploaded,
}: {
  folder: 'campaigns' | 'updates' | 'photos'
  multiple?: boolean
  label: string
  onUploaded: (paths: string[]) => void | Promise<void>
}) {
  const [status, setStatus] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  async function handle(files: FileList | null) {
    if (!files?.length) return
    setBusy(true)
    const supabase = supabaseBrowser()
    const paths: string[] = []
    try {
      for (const [i, file] of [...files].entries()) {
        setStatus(`ছবি ${bn(i + 1)}/${bn(files.length)} ছোট করে আপলোড হচ্ছে…`)
        const blob = await toWebp(file)
        const path = `${folder}/${crypto.randomUUID()}.webp`
        const { error } = await supabase.storage.from('media').upload(path, blob, { contentType: 'image/webp' })
        if (error) throw error
        paths.push(path)
      }
      await onUploaded(paths)
      setStatus(`${bn(paths.length)}টি ছবি যোগ হয়েছে।`)
    } catch {
      setStatus('ছবি আপলোড হয়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন। শুধু JPG, PNG বা WebP ছবি চলবে।')
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="grid gap-1.5">
      <label className={`grid min-h-12 cursor-pointer place-items-center rounded-lg border-2 border-dashed border-line bg-sheet px-4 text-center font-semibold hover:border-ink ${busy ? 'opacity-60' : ''}`}>
        <input type="file" accept="image/*" multiple={multiple} disabled={busy} className="sr-only" onChange={(e) => handle(e.target.files)} />
        {label}
      </label>
      {status && <p role="status" className="text-sm text-muted">{status}</p>}
    </div>
  )
}

export function Thumb({ path }: { path: string }) {
  // eslint-disable-next-line @next/next/no-img-element
  return <img src={mediaUrl(path)} alt="" className="aspect-square w-full rounded-md object-cover" />
}
