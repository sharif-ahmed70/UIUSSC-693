'use client'

import { useState } from 'react'
import { Button, Field, GroupLabel, Notice, inputClass } from '@/components/ui'
import { bn } from '@/lib/blood/text'
import { pause, reportMisuse, saveDetails, setConsent, withdraw, type DonorState, type DonorView } from './actions'

const questionBn: Record<string, string> = {
  wrong_number: 'একজন জানিয়েছেন নম্বরটি ভুল। নম্বরটি ঠিক আছে কি না দেখে সংরক্ষণ করুন।',
  recent_donation_confirm: 'একজন জানিয়েছেন আপনি সম্প্রতি রক্ত দিয়েছেন। শেষ রক্তদানের তারিখটি ঠিক করে দিন।',
  area_review: 'কয়েকটি রিকোয়েস্টে আপনি এলাকায় আসতে পারেননি। এলাকার তালিকা একবার দেখে নিন।',
  still_there_check: 'কয়েকবার কল ধরা যায়নি। নম্বরটি এখনও ঠিক আছে কি না নিশ্চিত করুন।',
  do_not_call: 'জানানো হয়েছে আপনি আর কল চান না। ভুল হলে নিচে আবার সম্মতি দিন, নইলে কিছু করতে হবে না।',
}

export function DonorPortal({ token, initial, areas }: { token: string; initial: DonorView; areas: { id: string; name_bn: string }[] }) {
  const [view, setView] = useState<DonorView>(initial)
  const [msg, setMsg] = useState<DonorState>({})
  const [withdrawn, setWithdrawn] = useState(false)
  const [saving, setSaving] = useState(false)
  const [confirmWithdraw, setConfirmWithdraw] = useState(false)
  const [misuse, setMisuse] = useState('')
  const v = view

  // Every action returns the fresh donor view (or an error); one place applies it.
  const run = async (p: Promise<DonorState>) => {
    const next = await p
    if (next.view) setView(next.view)
    if (next.withdrawn) setWithdrawn(true)
    setMsg({ error: next.error, ok: next.ok })
  }

  if (withdrawn) {
    return (
      <section className="grid gap-4">
        <h1 className="text-2xl font-bold">আপনার নম্বর মুছে ফেলা হয়েছে</h1>
        <p>এখন থেকে কেউ আপনার নম্বর পাবেন না, আর পরের কোনো তালিকা থেকেও এটা আবার যোগ হবে না। এতদিন পাশে থাকার জন্য ধন্যবাদ।</p>
      </section>
    )
  }

  const paused = v.paused_until && new Date(v.paused_until) > new Date()

  return (
    <section className="grid gap-6">
      <div className="flex items-center gap-4">
        <GroupLabel group={v.blood_group} size="lg" />
        <div>
          <h1 className="text-2xl font-bold">{v.first_name}, আপনার ডোনার তথ্য</h1>
          <p className="text-muted">
            {v.status === 'active' && !paused ? 'আপনি এখন কলের তালিকায় আছেন।' : 'আপনি এখন কলের তালিকায় নেই।'}
          </p>
        </div>
      </div>

      <p className="rounded-xl bg-sheet p-4 text-[15px]">
        গত ৩০ দিনে {bn(v.shared_last_30_days)} জন যাচাইকৃত শিক্ষার্থী রক্তের প্রয়োজনে আপনার নম্বর পেয়েছেন।
        নম্বর শুধু একটি নির্দিষ্ট রিকোয়েস্টের জন্য, একবারে একজনকে দেখানো হয়।
      </p>

      {v.questions.map((q) => questionBn[q] && <Notice key={q}>{questionBn[q]}</Notice>)}
      {msg.error && <Notice tone="blood">{msg.error}</Notice>}
      {msg.ok && <Notice tone="go">{msg.ok}</Notice>}

      <form
        className="grid gap-4 rounded-xl bg-sheet p-4"
        onSubmit={async (e) => {
          e.preventDefault()
          setSaving(true)
          await run(saveDetails(token, {}, new FormData(e.currentTarget)))
          setSaving(false)
        }}
      >
        <h2 className="text-lg font-bold">তথ্য ঠিক করুন</h2>
        <Field label="নাম (শুধু প্রথম নাম দেখানো হয়)">
          <input name="first_name" required defaultValue={v.first_name} className={inputClass} />
        </Field>
        <Field label="ফোন নম্বর" hint={`এখন আছে: ${v.phone_masked ?? 'নেই'}। একই নম্বর আবার লিখলেও নিশ্চিত হয়ে যাবে।`}>
          <input name="phone" required inputMode="tel" placeholder="01XXXXXXXXX" className={`${inputClass} tabular`} />
        </Field>
        <fieldset className="grid gap-2">
          <legend className="mb-1 font-semibold">কোন কোন এলাকায় গিয়ে রক্ত দিতে পারবেন?</legend>
          <div className="grid grid-cols-2 gap-2">
            {areas.map((a) => (
              <label key={a.id} className="flex items-center gap-2 rounded-lg border border-line px-3 py-2">
                <input type="checkbox" name="areas" value={a.id} defaultChecked={v.areas.includes(a.id)} className="h-5 w-5 accent-[var(--color-blood)]" />
                {a.name_bn}
              </label>
            ))}
          </div>
        </fieldset>
        <Field label="শেষ কবে রক্ত দিয়েছেন?" hint="মনে না থাকলে ফাঁকা রাখুন। শেষ রক্তদানের পর ১২০ দিন কেউ আপনাকে কল করবেন না।">
          <input name="last_donation_date" type="date" defaultValue={v.last_donation_date ?? ''} className={inputClass} />
        </Field>
        <Button tone="blood" type="submit" disabled={saving}>সংরক্ষণ করুন</Button>
      </form>

      <section className="grid gap-3 rounded-xl bg-sheet p-4">
        <h2 className="text-lg font-bold">কল পাওয়া</h2>
        {v.consent_direct_share ? (
          <>
            <p className="text-[15px]">যাচাইকৃত UIU শিক্ষার্থীরা রক্তের প্রয়োজনে সরাসরি আপনার নম্বর দেখতে পারবেন।</p>
            <div className="flex flex-wrap gap-2">
              {paused ? (
                <Button onClick={() => run(pause(token, 0))}>বিরতি শেষ করুন</Button>
              ) : (
                <>
                  <Button onClick={() => run(pause(token, 7))}>১ সপ্তাহ বিরতি</Button>
                  <Button onClick={() => run(pause(token, 30))}>১ মাস বিরতি</Button>
                  <Button onClick={() => run(pause(token, null))}>নিজে চালু না করা পর্যন্ত বিরতি</Button>
                </>
              )}
            </div>
            <Button tone="quiet" className="justify-self-start" onClick={() => run(setConsent(token, false))}>কল পাওয়া বন্ধ করুন</Button>
          </>
        ) : (
          <>
            <p className="text-[15px]">আপনি এখনও সম্মতি দেননি, তাই কেউ আপনার নম্বর পাবেন না।</p>
            <Button tone="go" onClick={() => run(setConsent(token, true))}>
              সম্মতি দিচ্ছি: যাচাইকৃত শিক্ষার্থীরা আমার নম্বর দেখতে পারবেন
            </Button>
          </>
        )}
      </section>

      <section className="grid gap-3 rounded-xl bg-sheet p-4">
        <h2 className="text-lg font-bold">অপ্রয়োজনে কল পেয়েছেন?</h2>
        <textarea
          value={misuse} onChange={(e) => setMisuse(e.target.value)} rows={3} maxLength={500}
          className="w-full rounded-lg border border-line p-2"
          placeholder="কী হয়েছিল, সংক্ষেপে লিখুন। ব্লাড টিম দেখবে।"
        />
        <Button disabled={!misuse.trim()} onClick={async () => { await run(reportMisuse(token, misuse)); setMisuse('') }}>
          রিপোর্ট পাঠান
        </Button>
      </section>

      <section className="grid gap-3">
        {confirmWithdraw ? (
          <div className="grid gap-2 rounded-xl border-2 border-blood bg-sheet p-4">
            <p>আপনার নম্বর, এলাকা আর তথ্য স্থায়ীভাবে মুছে যাবে। ফিরিয়ে আনা যাবে না। মুছে ফেলবেন?</p>
            <div className="flex gap-2">
              <Button tone="blood" onClick={() => run(withdraw(token))}>হ্যাঁ, মুছে ফেলুন</Button>
              <Button onClick={() => setConfirmWithdraw(false)}>না</Button>
            </div>
          </div>
        ) : (
          <Button tone="quiet" className="justify-self-start text-blood" onClick={() => setConfirmWithdraw(true)}>
            তালিকা থেকে আমার নাম আর নম্বর মুছে ফেলুন
          </Button>
        )}
      </section>
    </section>
  )
}
